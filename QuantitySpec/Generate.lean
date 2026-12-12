import QuantitySpec.Oracle
import QuantitySpec.Read
import QuantitySpec.Write
import QuantitySpec.Limits
import QuantitySpec.Properties

/-!
# The generator: a profile's operation suite, deterministically

`generate <profile.json> <out.jsonl>` reads `spec/` and a profile and writes the suite the profile selects, one case
per line. The same inputs give the same bytes: the order is the order of the files and of the strategies, and every
sampled element comes from a splitmix64 generator seeded by the profile's seed and the seed's name.

Every expectation comes from the oracle. The generator also checks the specification against itself: an orbit case
must have its seed's outcome, and the sides of a law must have one outcome; otherwise it stops and names the case.
-/

open Lean Spec

namespace Spec.Generate

def readJson (p : System.FilePath) : IO Json := do
  match Json.parse (← IO.FS.readFile p) with
  | .ok j => pure j
  | .error e => throw (IO.userError s!"{p}: {e}")

def readLines (p : System.FilePath) : IO (Array Json) := do
  if !(← p.pathExists) then return #[]
  let mut out := #[]
  for line in (← IO.FS.readFile p).splitOn "\n" do
    if line.all Char.isWhitespace then continue
    match Json.parse line with
    | .ok j => out := out.push j
    | .error e => throw (IO.userError s!"{p}: {e}")
  pure out

def ok {α} (what : String) : Except String α → IO α
  | .ok a => pure a
  | .error e => throw (IO.userError s!"{what}: {e}")

/-- splitmix64: a deterministic stream of 64-bit words. -/
structure Rng where
  state : UInt64

def Rng.next (r : Rng) : UInt64 × Rng :=
  let s := r.state + 0x9e3779b97f4a7c15
  let z := (s ^^^ (s >>> 30)) * 0xbf58476d1ce4e5b9
  let z := (z ^^^ (z >>> 27)) * 0x94d049bb133111eb
  (z ^^^ (z >>> 31), ⟨s⟩)

/-- A rational as the dataset writes a unit factor: `p` or `p/q`. -/
def factorText (t : Rat) : String := ratText t

/-- A rational with a finite decimal form, as a decimal; none past `limit` digits. -/
def decimalText (v : Rat) (limit : Nat := 30) : Option String := Id.run do
  if !isDecimal v then return none
  let mut k : Nat := 0
  while (v * pow10 (k : Int)).den != 1 do k := k + 1
  let n := (v * pow10 (k : Int)).num
  let digits := (toString n.natAbs).pushn '0' 0
  let digits := "".pushn '0' ((k + 1) - digits.length) ++ digits
  if digits.length > limit then return none
  let whole := (digits.take (digits.length - k)).toString
  let frac := (digits.drop (digits.length - k)).toString
  let t := if k == 0 then whole else
    let f := (frac.toList.reverse.dropWhile (· == '0')).reverse
    if f.isEmpty then whole else whole ++ "." ++ String.ofList f
  pure (some ((if n < 0 then "-" else "") ++ t))

def argText : Json → String
  | .str t => t
  | j => match str? j "of", str? j "in" with
    | some t, some f => s!"{t} in units of {f}"
    | _, _ => j.compress

/-- A boundary value as text: a writing, or digits and an exponent. -/
def valueText : Json → String
  | .str t => t
  | j => match str? j "digits", (j.getObjValAs? Int "exponent").toOption, str? j "unit" with
    | some d, some e, some u => s!"{d}e{e} {u}"
    | _, _, _ => j.compress

/-- A template with `$v` replaced by a value, whole, and `{v}` in text by its writing. -/
partial def place (v : Json) : Json → Json
  | .str "$v" => v
  | .str s => .str (s.replace "{v}" (valueText v))
  | .arr xs => .arr (xs.map (place v))
  | .obj kvs => Json.mkObj (kvs.toList.map fun (k, x) => (k, place v x))
  | j => j

partial def substitute (vars : List (String × String)) : Json → Json
  | .str s => match vars.find? (fun (k, _) => s == "$" ++ k), vars.find? (fun (k, _) => s == "#" ++ k) with
    | some (_, v), _ => .str v
    -- `#k`: the value as a number when it is an integer (a scale, an exponent), else as text (`1/2`)
    | none, some (_, v) => match v.toInt? with | some i => toJson i | none => .str v
    | none, none => .str (vars.foldl (fun acc (k, v) => acc.replace ("{" ++ k ++ "}") v) s)
  | .arr xs => .arr (xs.map (substitute vars))
  | .obj kvs => Json.mkObj (kvs.toList.map fun (k, v) => (k, substitute vars v))
  | j => j

/-- The operations an argument's expressions use. -/
partial def opsOf : Json → List String
  | .arr xs => xs.toList.flatMap opsOf
  | j@(.obj _) =>
    (match str? j "op" with | some o => [o] | none => []) ++
      (match j.getObjVal? "args" with | .ok a => opsOf a | .error _ => [])
  | _ => []

structure Ctx where
  units : Voc
  ordered : Array (String × Dim × Rat)
  ops : Option (List String)
  generators : List (String × String)
  samples : Nat
  seed : UInt64

def rationalOps : List String := ["divide", "pow", "ratio", "convert", "divideRounded"]

/-- A case's features: the operations, the extras of where it comes from, and those its operation implies (every
`normalise` is normalisation, every `roundTrip` codecs, every `sequence` state machines), each once. -/
def features (op : String) (extra : List String) : Json :=
  let implied := match op with
    | "normalise" => ["normalisation"] | "roundTrip" => ["codecs"] | "sequence" => ["state-machines"] | _ => []
  toJson ((["operations"] ++ (if rationalOps.contains op then ["rational"] else []) ++ extra ++ implied).eraseDups)

def selected (ctx : Ctx) (c : Json) : Bool :=
  match ctx.ops with
  | none => true
  | some ops => ((str? c "op").toList ++ opsOf (c.getObjValD "args")).all ops.contains

/-- The quantity `text` in the unit of factor `t` × base, when its amount there is a decimal. -/
def inUnit (ctx : Ctx) (a : Json) (t : String) : Option Json := do
  let .str text := a | none
  if t == "1" then none
  let tv ← parseRat t
  let (_, v) ← (value ctx.units none a).toOption
  if isDecimal (v / tv) then some (Json.mkObj [("of", text), ("in", t)]) else none

def trailingZeros : Json → Option Json
  | .str t =>
    let (amount, rest) := match t.splitOn " " with | x :: r => (x, r) | [] => ("", [])
    if amount.any (fun c => c == 'e' || c == '/') then none
    else some (.str (" ".intercalate ((if amount.any (· == '.') then amount ++ "000" else amount ++ ".000") :: rest)))
  | _ => none

/-- Other writings of a quantity's value, in other symbols of its dimension, in vocabulary order. -/
def rewritings (ctx : Ctx) : Json → List Json
  | .str t =>
    let sym := match t.splitOn " " with | _ :: r => " ".intercalate r | [] => ""
    match value ctx.units none (.str t) with
    | .error _ => []
    | .ok (d, v) => ctx.ordered.toList.filterMap fun (other, od, f) =>
      -- another symbol of the same dimension and the same kind (or none): J → kJ, never J → N·m
      if od != d || other == sym || other.isEmpty || ctx.units.kinds.get? other != ctx.units.kinds.get? sym then none
      else (decimalText (v / f)).map fun a => .str s!"{a} {other}"
  | _ => []

def ratOf (t : String) : Rat := (parseRat t).getD 1

/-- `@dN`: N digits, deterministic (the first nonzero), for the cost families; `@dN.k`: another stream `k`. Any
other text as is. -/
def sizedDigits (t : String) : String := Id.run do
  if !t.startsWith "@d" then return t
  let (n, k) := match (t.drop 2).toString.splitOn "." with
    | [n, k] => (n.toNat!, k.toNat!)
    | [n] => (n.toNat!, 0)
    | _ => (0, 0)
  let mut x : Nat := 1234567 + 7919 * k
  let mut out := ""
  for i in [0:n] do
    x := (x * 1103515245 + 12345) % 2147483648
    let d := (x / 65536) % 10
    out := out.push (Char.ofNat (48 + (if i == 0 && d == 0 then 7 else d)))
  return out

/-- Every word `@dN` of every text of a case, expanded (`@d1000 m` → a 1000-digit amount in m). -/
partial def expandSized : Json → Json
  | .str t => if contains t "@d" then .str (" ".intercalate ((t.splitOn " ").map sizedDigits)) else .str t
  | .arr xs => .arr (xs.map expandSized)
  | .obj kv => Json.mkObj (kv.toList.map fun (k, v) => (k, expandSized v))
  | j => j

/-- Two files of units with factors in ℚ(π), as one. -/
def mergeUnits (a b : Json) : Json :=
  match a.getObjValD "units", b.getObjValD "units" with
  | .obj x, .obj y => Json.mkObj [("units", Json.mkObj (x.toList ++ y.toList))]
  | _, _ => a

/-- A date written anywhere in an argument. -/
partial def hasDate : Json → Bool
  | .str t => (dateOf t).isSome
  | .arr xs => xs.any hasDate
  | .obj kv => kv.toList.any fun (_, v) => hasDate v
  | _ => false

/-- An argument whose value a change of unit or of symbol keeps, with its meaning: no point, date, level, gain,
calendar month or π (a kind is kept by rewriting within it) (those have their own groups, or none). -/
def plainArg (u : Voc) (a : Json) : Bool :=
  let special (s : String) := u.origins.contains s || u.levelUnits.contains s || u.gains.contains s ||
    u.symbolic.contains s || u.calendar.contains s
  !mentions special a && !contains a.compress "π" && !hasDate a

def product (t u : String) : String := factorText (ratOf t * ratOf u)

/-- The strategies of groups.json: (strategy, the element on each of `n` arguments). -/
def elements (ctx : Ctx) (n : Nat) (rng : Rng) : List (String × List String) × Rng := Id.run do
  let gens := ctx.generators
  let ts := gens.map (·.1)
  let mut out := ts.map fun t => ("generators", List.replicate n t)
  out := out ++ ts.map fun t => ("inverses", List.replicate n (factorText (1 / ratOf t)))
  let pairs := (gens.zipIdx.flatMap fun ((t, c), i) =>
    (gens.drop (i + 1)).filterMap fun (u, c') => if c != c' then some (product t u) else none).take 4
  out := out ++ pairs.map fun p => ("products", List.replicate n p)
  if n > 1 then
    out := out ++ ts.map fun t => ("off-diagonal", t :: List.replicate (n - 1) "1")
    out := out ++ (ts.take 3).map fun t => ("off-diagonal", List.replicate (n - 1) "1" ++ [t])
    out := out ++ [("off-diagonal", (List.range n).map fun i => ts[i % ts.length]!)]
  -- sampled: each argument acted on by a product of the generators, exponents -2..2
  let mut r := rng
  for _ in [0:ctx.samples] do
    let mut elems := []
    for _ in [0:n] do
      let mut e : Rat := 1
      for t in ts do
        let (w, r') := r.next
        r := r'
        e := e * ratPow (ratOf t) ((w % 5).toNat - 2 : Int)
      elems := elems ++ [factorText e]
    out := out ++ [("sampled", elems)]
  pure (out, r)

def withFields (c : Json) (fields : List (String × Json)) : Json :=
  fields.foldl (fun acc (k, v) => acc.setObjVal! k v) c

/-- `2^k` as a rational, for any integer `k`. -/
def pow2 (k : Int) : Rat := if k ≥ 0 then ((2 ^ k.toNat : Nat) : Rat) else 1 / ((2 ^ k.natAbs : Nat) : Rat)

/-- `⌊x⌋` and `⌈x⌉` of a rational. -/
def floorQ (x : Rat) : Int := x.num / (x.den : Int)
def ceilQ (x : Rat) : Int := -floorQ (-x)

/-- Whether the decimal `sig · 10^z` (sig > 0, not a multiple of 10) is what a binary64 reader gives back: it rounds
(half to even) to a normal double `d`, and it is `d`'s shortest decimal, the nearest to `d` of its length (the writing
of ECMAScript Number::toString, of Ryū, of Java's and Python's repr). Exact, on rationals. -/
def roundTrips (sig : Nat) (z : Int) : Bool := Id.run do
  let p10 (k : Int) : Rat := if k ≥ 0 then ((10 ^ k.toNat : Nat) : Rat) else 1 / ((10 ^ k.natAbs : Nat) : Rat)
  let a : Rat := (sig : Rat) * p10 z
  -- e2 = ⌊log₂ a⌋, by the lengths of the terms, corrected
  let mut e2 : Int := (Nat.log2 a.num.natAbs : Int) - Nat.log2 a.den
  if pow2 e2 > a then e2 := e2 - 1
  if pow2 (e2 + 1) ≤ a then e2 := e2 + 1
  if e2 < -1022 || e2 > 1023 then return false
  let ulp := pow2 (e2 - 52)
  let t := a / ulp
  let fl := floorQ t
  let r := t - fl
  let mut m : Int := if r > 1/2 || (r == 1/2 && fl % 2 == 1) then fl + 1 else fl
  let mut u := ulp
  if m == 2 ^ 53 then
    m := 2 ^ 52
    u := ulp * 2
    if e2 + 1 > 1023 then return false
  let d : Rat := (m : Rat) * u
  -- the doubles rounding to d: [d − below/2, d + u/2], inclusive when m is even
  let below := if m == 2 ^ 52 then u / 2 else u
  let lo := d - below / 2
  let hi := d + u / 2
  let inside (x : Rat) : Bool := if m % 2 == 0 then lo ≤ x && x ≤ hi else lo < x && x < hi
  -- shortest: no decimal with fewer significant digits (a multiple of 10^(z+1)) rounds to d
  let q := p10 (z + 1)
  let c := (ceilQ (lo / q) : Rat) * q
  if inside c || inside (c + q) then return false
  -- nearest of its length: no other multiple of 10^z inside is strictly nearer to d, nor as near (a tie)
  let step := p10 z
  for x in [a - step, a + step] do
    if inside x && (x - d).abs ≤ (a - d).abs then return false
  return true

/-- The first JSON number in `j` that a binary64 reader does not give back as its own writing, if any. -/
partial def inexactNumber (j : Json) : Option JsonNumber :=
  match j with
  | .num n =>
    -- n = mantissa · 10^-exponent: its significant digits, trailing zeros moved into the power of ten
    let rec strip (m : Nat) (z : Int) (fuel : Nat) : Nat × Int :=
      match fuel with
      | 0 => (m, z)
      | f + 1 => if m % 10 == 0 then strip (m / 10) (z + 1) f else (m, z)
    let m := n.mantissa.natAbs
    if m == 0 then none else
    let (sig, z) := strip m (-(n.exponent : Int)) 400
    if roundTrips sig z then none else some n
  | .arr a => a.toList.findSome? inexactNumber
  | .obj kv => kv.toArray.toList.findSome? (fun (_, v) => inexactNumber v)
  | _ => none

/-- `xs.map f`, by `tasks` parallel tasks, task `i` mapping the elements at `i`, `i + tasks`, … (the costly cases come
together: striding spreads them over the cores), put back in order: the same array. -/
def parMap {α β} [Inhabited α] [Inhabited β] (f : α → β) (xs : Array α) (tasks : Nat := 64) : Array β :=
  let parts : Array (Task (Array β)) := (Array.range tasks).map fun i =>
    Task.spawn fun _ => Id.run do
      let mut r : Array β := #[]
      let mut k := i
      while k < xs.size do
        r := r.push (f xs[k]!)
        k := k + tasks
      return r
  let got := parts.map Task.get
  (Array.range xs.size).map fun k => got[k % tasks]![k / tasks]!

def main (args : List String) : IO UInt32 := do
  let (profilePath, outPath) ← match args with
    | [p, o] => pure (p, o)
    | [p, "--agree", _] => pure (p, "--agree")
    | [p, "--agree", _, _] => pure (p, "--agree")
    | _ => do
    IO.eprintln "usage: generate <profile.json> <out.jsonl> | --findings | --agree <cases.jsonl>"
    return 2
  let spec : System.FilePath := "spec"
  let profile ← readJson profilePath
  let voc ← readJson (spec / "vocabulary" / "si.json")
  let units ← ok "vocabulary" (vocOf voc (← readJson (spec / "vocabulary" / "kinds.json")) (← readJson (spec / "vocabulary" / "points.json"))
    (mergeUnits (← readJson (spec / "vocabulary" / "angles.json")) (← readJson (spec / "vocabulary" / "constants.json"))) (← readJson (spec / "vocabulary" / "levels.json"))
    (← readJson (spec / "vocabulary" / "currencies.json")) (← readJson (spec / "vocabulary" / "calendar.json")))
  -- texts read under the codecs (D66)
  let codecsJ ← ok "codecs" (codecsOf (← readJson (spec / "codecs.json")) (← readJson (spec / "codec-rules.json")))
  let optionsJ ← readJson (spec / "options.json")
  let readings := optionsJ.getObjValD "readings"
  let mergeKeys := match readings.getObjValD "lenient" with | .obj kv => kv.toList.map (·.1) | _ => []
  let units := { units with reader := Read.readCase units codecsJ readings, encoder := Write.encodeCase units codecsJ readings, codecs := codecsJ, merger := Write.mergeCodecsCase optionsJ codecsJ mergeKeys }
  let mut ordered := #[]
  for e in ← ok "vocabulary" ((← ok "vocabulary" (voc.getObjVal? "vocabulary")).getArr?) do
    let d := Dim.parse ((str? e "dimension").getD "1")
    for u in ← ok "units" ((e.getObjValD "units").getArr?) do
      let pair ← ok "unit" u.getArr?
      let sym ← ok "symbol" pair[0]!.getStr?
      if let some (_, f) := units.units.get? sym then ordered := ordered.push (sym, d, f)
  let groups ← readJson (spec / "groups.json")
  let gens ← ok "generators" (((groups.getObjValD "groups").getObjValD "split").getObjValD "generators").getArr?
  let generators := gens.toList.map fun g => ((str? g "t").getD "1", (str? g "class").getD "")
  let gen := profile.getObjValD "generation"
  let ctx : Ctx := {
    units, ordered, generators
    ops := ← ok "profile operations" (field? profile "operations")
    samples := (← ok "generation samples" (field? gen "samples")).getD 0
    seed := ((← ok "generation seed" (field? gen "seed")).getD (0 : Nat)).toUInt64 }
  -- the oracle's time by operation (count, nanoseconds), and by property: reported on stderr when SPEC_TIMING is set,
  -- so that a slow path is seen before a gate times out; the suites written do not depend on it
  let timing ← IO.mkRef ({} : Std.HashMap String (Nat × Nat))
  let timed {α} (key : String) (f : Unit → α) : IO α := do
    let t0 ← IO.monoNanosNow
    let r ← IO.lazyPure f
    let t1 ← IO.monoNanosNow
    timing.modify fun m => let (n, ns) := m.getD key (0, 0); m.insert key (n + 1, ns + (t1 - t0))
    pure r
  let eval (c : Json) : IO Json := do
    ok s!"case {(str? c "about").getD "?"}" (← timed s!"op {(str? c "op").getD "?"}" fun _ => evaluateCase ctx.units none c)
  -- `--findings`: the captured tests (spec/findings), test-first: a pending one not met is reported, a binding one
  -- not met fails; a malformed case must be rejected
  -- `--agree <file> [level]`: another dataset's cases (one JSON a line, this format), each evaluated by the oracle,
  -- at a level if given: the outcome it states must be the oracle's; prints each disagreement, fails on any
  if outPath == "--agree" then
    let some (other : String) := args[2]? | throw (IO.userError "--agree <cases.jsonl>")
    if !(← System.FilePath.pathExists other) then throw (IO.userError s!"--agree: no such file {other}")
    let mut n := 0
    let mut differ : Array String := #[]
    for c in ← readLines (System.FilePath.mk other) do
      n := n + 1
      let got := match evaluateCase ctx.units args[3]? c with | .ok j => j.compress | .error e => s!"rejected ({e})"
      if got != (c.getObjValD "expect").compress then
        differ := differ.push s!"  {(str? c "about").getD ""}: oracle {got}, stated {(c.getObjValD "expect").compress}"
    IO.println s!"agree {other}: {n - differ.size} of {n}"
    for l in differ.toList.take 40 do IO.println l
    -- nothing compared is no agreement
    if n == 0 then IO.println "  no case read"
    return (if differ.isEmpty && n > 0 then 0 else 1)
  if outPath == "--findings" then
    let mut met := 0
    let mut pending : Array String := #[]
    let mut broken : Array String := #[]
    let tests := (← readLines (spec / "findings" / "review.jsonl")) ++ (← readLines (spec / "findings" / "capabilities.jsonl"))
    for r in tests do
      let c := r.getObjValD "case"
      let id := (str? r "id").getD ""
      let got := evaluateCase ctx.units none c
      let malformed := str? r "kind" == some "malformed"
      -- the levels a test declares must be exactly those where the oracle's partial outcome differs
      let wantLevels := match r.getObjValD "levels" with | .obj kv => kv.toList | _ => []
      let gotLevels := match got with
        | .ok o => levelsOf ctx.units c o
        | .error _ => if malformed then levelsOf ctx.units c (Json.str "malformed") else []
      let levelsMet := wantLevels.all (fun l => gotLevels.contains l) && gotLevels.all (fun l => wantLevels.contains l)
      let isMet := if malformed then got.toOption.isNone && r.getObjValD "expect" == Json.str "malformed" && levelsMet
        else got.toOption == some (r.getObjValD "expect") && levelsMet
      if !levelsMet then
        IO.println s!"  levels {id}: declared {(Json.mkObj wantLevels).compress}, oracle {(Json.mkObj gotLevels).compress}"
      if isMet then met := met + 1; continue
      let gotText := match got with | .ok j => j.compress | .error e => s!"rejected ({e})"
      let line := s!"{id} {(str? c "about").getD ""}: oracle {gotText}, want {if malformed then "rejected" else (r.getObjValD "expect").compress}"
      if str? r "status" == some "binding" then broken := broken.push line else pending := pending.push line
    IO.println s!"findings: {met} of {tests.size} met, {pending.size} pending, {broken.size} binding broken"
    -- every cited source has a test or an anchor of its own: its worked examples are captured, not only cited
    let sources ← readJson (spec / "anchors" / "sources.json")
    let gda : System.FilePath := ".cache" / "gda" / "anchors.jsonl"
    let mut anchors ← readLines (spec / "anchors" / "operations.jsonl")
    if ← gda.pathExists then anchors := anchors ++ (← readLines gda)
    let cited := (anchors ++ tests).toList.filterMap (str? · "source")
    let .obj kv := sources.getObjValD "sources" | throw (IO.userError "sources.json: no sources")
    let uncaptured := kv.toList.filterMap fun (k, _) => if cited.contains k then none else some k
    IO.println s!"sources: {kv.size - uncaptured.length} of {kv.size} with a test or an anchor"
    for k in uncaptured do IO.println s!"  uncaptured {k}"
    for l in pending do IO.println s!"  pending {l}"
    for l in broken do IO.println s!"  BROKEN {l}"
    -- the cost families, timed on the oracle itself: the growth exponent between the smallest and the largest size,
    -- each timing repeated until it takes 50 ms, against the bound (+0.5 for constants and caches)
    let mut slow : Array String := #[]
    for f in ← ok "families" (((← readJson (spec / "seeds" / "families.json")).getObjValD "families").getArr?) do
      let .ok cost := f.getObjVal? "cost" | continue
      -- the operation's bound and the reading's (a change of base): a whole case is bounded by the larger
      let opBound := (← ok "cost bound" (field? cost "bound")).getD (2 : Float)
      let read := (← ok "cost read" (field? cost "read")).getD (0 : Float)
      let bound := if read > opBound then read else opBound
      let sizes := ((f.getObjValD "vary").getObjValD "n").getArr?.toOption.getD #[]
      let mut times : Array (Float × Float) := #[]
      for n in sizes do
        let nt := (n.getStr?.toOption).getD "0"
        let c := withFields (expandSized (substitute [("n", nt)] (f.getObjValD "template"))) [("op", f.getObjValD "op")]
        let mut reps : Nat := 1
        let mut dt : Float := 0
        repeat
          let t0 ← IO.monoNanosNow
          let mut used : Nat := 0
          for i in [0:reps] do
            -- each repetition a distinct case (an ignored field), its result used: nothing hoisted or dropped
            match evaluateCase ctx.units none (withFields c [("rep", toJson i)]) with
            | .ok j => used := used + j.compress.length
            | .error e => used := used + e.length
          let t1 ← IO.monoNanosNow
          if used == 0 then IO.println "  (no result)"
          dt := (t1 - t0).toFloat / reps.toFloat
          if (t1 - t0) > 50000000 || reps > 100000 then break
          reps := reps * 4
        times := times.push (nt.toNat!.toFloat, dt)
      if let (some a, some b) := (times[0]?, times.back?) then
        let k := Float.log (b.2 / a.2) / Float.log (b.1 / a.1)
        IO.println s!"cost {(str? f "name").getD ""}: n^{(k * 100).round / 100} (bound n^{bound})"
        if k > bound + 0.5 then slow := slow.push ((str? f "name").getD "")
    if !slow.isEmpty then IO.println s!"  beyond the bound: {slow}"
    return (if broken.isEmpty && uncaptured.isEmpty && slow.isEmpty then 0 else 1)
  let mut out : Array Json := #[]
  -- seeds: explicit, then the families expanded
  -- the operations on quantities, then those on dimensions, units and outcomes (spec/seeds/dimensions.jsonl)
  let mut seeds ← readLines (spec / "seeds" / "operations.jsonl")
  seeds := seeds ++ (← readLines (spec / "seeds" / "dimensions.jsonl"))
  -- vocabularies declared from their definitions (text.md TV1, TV2, TV4, TV6)
  seeds := seeds ++ (← readLines (spec / "seeds" / "declarations.jsonl"))
  -- texts read under codecs (text.md 5, D66): units-golden's decode texts, folded in (text plan step 7)
  seeds := seeds ++ (← readLines (spec / "seeds" / "reads.jsonl"))
  seeds := seeds ++ (← readLines (spec / "seeds" / "encodes.jsonl"))
  let families ← readJson (spec / "seeds" / "families.json")
  -- the components the profile selects: the specification's families, then those of each representation it names
  -- (spec/representations.json); a representation's seeds carry its name as a feature and go through every orbit
  let reps := (← ok "profile representations" (field? profile "representations")).getD ([] : List String)
  let catalogue ← readJson (spec / "representations.json")
  let mut allFamilies : Array (Json × Option String) :=
    (← ok "families" ((families.getObjValD "families").getArr?)).map (·, none)
  for r in reps do
    let entry := (catalogue.getObjValD "representations").getObjValD r
    if entry == .null then throw (IO.userError s!"unknown representation {r}")
    for f in ← ok "families" ((entry.getObjValD "families").getArr?) do allFamilies := allFamilies.push (f, some r)
  let mut fromRep : Std.HashMap String String := {}
  let mut classOf : Std.HashMap String String := {}
  let mut malformedCases : Array Json := #[]
  for (f, rep?) in allFamilies do
    let .obj vary := f.getObjValD "vary" | throw (IO.userError "a family without vary")
    let mut combos : List (List (String × String)) := [[]]
    for (k, vs) in vary.toList do
      let vs ← ok "vary" (vs.getArrVal? 0 *> vs.getArr?)
      combos := combos.flatMap fun combo => vs.toList.map fun v => combo ++ [(k, sizedDigits ((v.getStr?.toOption).getD ""))]
    for combo in combos do
      let t := expandSized (substitute combo (f.getObjValD "template"))
      -- a combination whose arguments have no writing is not a case
      let tc := withFields t ([("op", substitute combo (f.getObjValD "op"))] ++
        (match f.getObjVal? "cost" with | .ok j => [("cost", substitute combo j)] | .error _ => []))
      if f.getObjValD "malformed" == Json.bool true then
        -- a malformed family: every combination must be rejected; a case of its own, with no orbit
        if (evaluateCase units none tc).toOption.isSome then
          throw (IO.userError s!"family {(str? f "name").getD ""}: a malformed case has an outcome: {tc.compress}")
        malformedCases := malformedCases.push (withFields tc [("about", substitute combo (f.getObjValD "about")),
          ("expect", "malformed"), ("features", features ((str? tc "op").getD "") ["malformed", s!"class:{(str? f "class").getD ""}"])])
        continue
      if (evaluateCase units none tc).toOption.isNone then continue
      let about := substitute combo (f.getObjValD "about")
      if let some r := rep? then fromRep := fromRep.insert ((about.getStr?.toOption).getD "") r
      if let some cl := str? f "class" then classOf := classOf.insert ((about.getStr?.toOption).getD "") cl
      seeds := seeds.push (withFields tc [("about", about)])
  -- boundary classes: each value in each template, a seed of its class
  let mut boundaryOf : Std.HashMap String String := {}
  let boundaries ← readJson (spec / "seeds" / "boundaries.json")
  for cls in ← ok "classes" ((boundaries.getObjValD "classes").getArr?) do
    let name := (str? cls "name").getD ""
    for v in ← ok "values" ((cls.getObjValD "values").getArr?) do
      for t in ← ok "templates" ((boundaries.getObjValD "templates").getArr?) do
        let c := place v t
        let about := (str? c "about").getD ""
        boundaryOf := boundaryOf.insert about name
        seeds := seeds.push c
  -- anchors: known results from the field, each checked against the oracle whatever the profile; a disagreement
  -- stops the build (fix the oracle, or dispute the anchor with its source), then the anchor is a seed like any other
  let mut anchorOf : Std.HashMap String String := {}
  -- the decTest anchors are fetched, never committed (tools/fetch-gda.sh); disputed ones are skipped, with the
  -- argument in spec/anchors/disputes.jsonl
  let gdaPath : System.FilePath := ".cache" / "gda" / "anchors.jsonl"
  unless ← gdaPath.pathExists do
    throw (IO.userError s!"{gdaPath} is missing: run tools/fetch-gda.sh")
  -- a dispute is checked too: it names an anchor that exists, states the field's answer (expect), which the oracle
  -- must give, and which the anchor's own expectation is not (else the dispute is stale)
  let disputes := (← readLines (spec / "anchors" / "disputes.jsonl")).toList
  let disputed := disputes.filterMap (str? · "id")
  let fieldAnchors := (← readLines (spec / "anchors" / "operations.jsonl")) ++ (← readLines gdaPath)
  for dsp in disputes do
    let id := (str? dsp "id").getD ""
    let some r := fieldAnchors.find? (str? · "id" == some id)
      | throw (IO.userError s!"dispute {id}: no such anchor")
    let some answer := (dsp.getObjVal? "expect").toOption
      | throw (IO.userError s!"dispute {id}: no expect, the field's answer it argues for")
    let got ← eval (r.getObjValD "case")
    if got != answer then
      throw (IO.userError s!"dispute {id}: oracle {got.compress}, the dispute's answer {answer.compress}")
    if got == r.getObjValD "expect" then
      throw (IO.userError s!"dispute {id}: the oracle now agrees with the anchor; the dispute is stale, withdraw it")
  let mut fieldCases : Array Json := #[]
  for (path, expand) in [(spec / "anchors" / "operations.jsonl", true), (gdaPath, false)] do
    for r in ← readLines path do
      let id := (str? r "id").getD ""
      if disputed.contains id then continue
      let c := r.getObjValD "case"
      let got ← eval c
      if got != r.getObjValD "expect" then
        throw (IO.userError s!"anchor {id} ({(str? r "source").getD ""}) {(str? c "about").getD ""}: oracle {got.compress}, the field {(r.getObjValD "expect").compress}")
      if expand then
        let about := s!"{id}: {(str? c "about").getD ""}"
        anchorOf := anchorOf.insert about id
        seeds := seeds.push (withFields c [("about", Json.str about)])
      else if selected ctx c then
        fieldCases := fieldCases.push (withFields c [("expect", got), ("anchor", Json.str id),
          ("features", features ((str? c "op").getD "") ["anchors", s!"anchors:{(str? r "source").getD ""}"])])
  -- each seed with its expectation, then its orbit; the expectations evaluated first, in parallel (each is pure),
  -- read in order (unless SPEC_TIMING times them by operation)
  let timingOps := (← IO.getEnv "SPEC_TIMING").isSome
  let seedOut : Array (Except String Json) := if timingOps then #[] else
    parMap (fun s => if selected ctx s then evaluateCase ctx.units none s else .ok Json.null) seeds
  -- the orbits' cases, in their place in the suite: evaluated after the loop, in parallel, then checked in order
  let mut orbitJobs : Array (Nat × Json × Json × List (String × Json)) := #[]
  for (s, si) in seeds.toList.zipIdx do
    if !selected ctx s then continue
    let op := (str? s "op").getD ""
    let about := (str? s "about").getD ""
    let expect ← if timingOps then eval s else ok s!"case {(str? s "about").getD "?"}" seedOut[si]!
    let repFeature := (fromRep.get? about).toList.map (s!"representation:{·}") ++
      (boundaryOf.get? about).toList.map (s!"boundary:{·}") ++ (anchorOf.get? about).toList.map (fun _ => "anchors") ++
      (classOf.get? about).toList.map (s!"class:{·}") ++ (if op == "normalise" then ["normalisation"] else [])
    -- a round trip: the codec as a morphism; it may refuse (a declared observer), so its orbits form no group
    let codecFields : List (String × Json) := if op == "roundTrip" then [("refusable", Json.bool true)] else []
    let codecFeature := if op == "roundTrip" then ["codecs"] else if op != "read" && op != "encode" then [] else
      "codecs" :: ((codecsJ.getObjValD ((str? s "codec").getD "")).getObjValD "features" |>.getArr?.toOption.getD #[]).toList.filterMap (·.getStr?.toOption)
    let anchorField : List (String × Json) := (anchorOf.get? about).toList.map (fun id => ("anchor", Json.str id))
    out := out.push (withFields s ([("expect", expect), ("features", features op (repFeature ++ codecFeature))] ++ codecFields ++ anchorField))
    let args := (← ok "args" ((s.getObjValD "args").getArr?)).toList
    -- orbits only where the groups act: plain quantities, and no writing that names a unit of its own; an encode's
    -- text is a function of the value (D78), so its orbit writes alike
    let orbitable := args.all (plainArg ctx.units) && !op.startsWith "level" && op != "plusMonths" && op != "declare" && op != "merge" && op != "read" && !dimOps.contains op &&
      (str? s "write").isNone && (op != "write" || str? s "policy" == some "compact") &&
      (s.getObjVal? "cost").toOption.isNone
    if !orbitable then continue
    let mut seen : List (List Json) := [args]
    -- each seed draws from its own stream, the profile's seed and the seed's name: adding a seed redraws no other
    let named : UInt64 := about.toUTF8.foldl (fun h b => (h ^^^ b.toUInt64) * 0x100000001b3) 0xcbf29ce484222325
    let (els, _) := elements ctx args.length ⟨ctx.seed ^^^ named⟩
    let mut variants : List (String × List String × List Json) := els.map fun (strategy, ts) =>
      (strategy, ts, (args.zip ts).map fun (a, t) => (inUnit ctx a t).getD a)
    variants := variants ++ [("digits", args.map fun _ => "zeros", args.map fun a => (trailingZeros a).getD a)]
    if op == "sumAll" && args.length > 1 then variants := variants ++ [("order", ["reverse"], args.reverse)]
    let options := args.map (rewritings ctx)
    for i in [0:2] do
      variants := variants ++ [("vocabulary", args.map fun _ => "symbol",
        (args.zip options).map fun (a, o) => if o.isEmpty then a else o[min i (o.length - 1)]!)]
    -- an encode has one argument: one rewriting of each kind finds a writing that depends on it (D78), a change of
    -- unit, of trailing zeros, of symbol; products and inverses find obligations cancelling across arguments
    if op == "encode" then
      variants := ["generators", "digits", "vocabulary"].filterMap fun k => variants.find? (·.1 == k)
    for (strategy, ts, vargs) in variants do
      if seen.contains vargs then continue
      seen := seen ++ [vargs]
      let v := withFields s (([
        ("about", Json.str s!"{about}, {strategy}: {" and ".intercalate (vargs.map argText)}"),
        ("args", Json.arr vargs.toArray),
        ("orbit", Json.mkObj [("strategy", strategy), ("elements", toJson ts)])] : List (String × Json)) ++
        -- a round trip's orbit is no group: its writings differ by construction
        (if op == "roundTrip" then [] else [("group", Json.str about)]))
      orbitJobs := orbitJobs.push (out.size, v, expect,
        [("features", features op (["value-normal"] ++ repFeature ++ codecFeature))] ++ codecFields)
      out := out.push Json.null
  let orbitOut : Array (Except String Json) := if timingOps then #[] else
    parMap (fun (_, v, _, _) => evaluateCase ctx.units none v) orbitJobs
  for ((at_, v, expect, fields), k) in orbitJobs.toList.zipIdx do
    let e ← if timingOps then eval v else ok s!"case {(str? v "about").getD "?"}" orbitOut[k]!
    if e != expect then
      throw (IO.userError s!"not invariant: {(str? v "about").getD ""}: {e.compress}, its seed {expect.compress}")
    out := out.set! at_ (withFields v ([("expect", e)] ++ fields))
  out := out ++ fieldCases ++ malformedCases.filter (selected ctx)
  -- state machines: random command sequences on the model, each with its outcomes; conservation after every step
  if ctx.ops.isNone || (ctx.ops.getD []).contains "sequence" then
    let machines ← readJson (spec / "seeds" / "sequences.json")
    let mut r : Rng := ⟨ctx.seed + 77⟩
    for m in ← ok "machines" ((machines.getObjValD "machines").getArr?) do
      let model := (str? m "model").getD ""
      let strs (k : String) : Array String := ((m.getObjValD k).getArr?.toOption.getD #[]).filterMap (·.getStr?.toOption)
      let accounts := strs "accounts"
      let amounts := strs "amounts"
      let quanta := strs "quanta"
      let modesM := strs "modes"
      let count := (← ok "sequence count" (field? m "count")).getD (0 : Nat)
      let length := (← ok "sequence length" (field? m "length")).getD (0 : Nat)
      for i in [0:count] do
        let mut steps : Array Json := #[]
        for _ in [0:length] do
          let (w, r1) := r.next
          r := r1
          let pick (xs : Array String) (k : Nat) : String := xs[(w.toNat / k) % (max xs.size 1)]!
          let step : Json := match model with
            | "ledger" => match w.toNat % 5 with
              | 0 | 1 =>
                -- a posting, balanced unless the draw says otherwise
                let a := pick accounts 7
                let b := pick accounts 11
                let x := pick amounts 13
                let y := if w.toNat % 7 == 0 then pick amounts 17 else (if x.startsWith "-" then (x.drop 1).toString else "-" ++ x)
                Json.mkObj [("post", Json.arr #[Json.arr #[Json.str a, Json.str x], Json.arr #[Json.str b, Json.str y]])]
              | 2 => Json.mkObj [("balance", Json.str (pick accounts 19))]
              | 3 => Json.mkObj [("allocate", Json.mkObj [("from", Json.str (pick accounts 23)),
                  ("to", Json.arr #[Json.str (pick accounts 29), Json.str (pick accounts 31)]),
                  ("ratios", toJson [1 + (w.toNat / 37) % 3, 1 + (w.toNat / 41) % 3]), ("quantum", Json.str (pick quanta 43))])]
              | _ => Json.mkObj [("round", Json.mkObj [("account", Json.str (pick accounts 47)), ("quantum", Json.str (pick quanta 53)),
                  ("mode", Json.str (pick modesM 59)), ("into", "rounding")])]
            | _ => match w.toNat % 4 with
              | 0 | 1 => Json.mkObj [("add", Json.str (pick amounts 7))]
              | 2 => Json.mkObj [("total", true)]
              | _ => Json.mkObj [("reset", true)]
          steps := steps.push step
          if model == "ledger" then steps := steps.push (Json.mkObj [("trial", true)])
        let c := Json.mkObj [("about", Json.str s!"{model} sequence {i + 1}"), ("op", "sequence"), ("model", Json.str model),
          ("steps", Json.arr steps)]
        let got ← eval c
        if let .arr outs := got then
          for (st, o) in steps.toList.zip outs.toList do
            if (st.getObjVal? "trial").isOk && o != Json.str "balanced" then
              throw (IO.userError s!"conservation fails: {model} sequence {i + 1}")
        out := out.push (withFields c [("expect", got), ("levels", Json.mkObj (levelsOf ctx.units c got)),
          ("features", features "sequence" ["state-machines", "class:sequences", s!"model:{model}"])])
  -- the binding tests (spec/findings): each a case of the suites, with its generation class
  for f in ["review.jsonl", "capabilities.jsonl"] do
    for r in ← readLines (spec / "findings" / f) do
      if str? r "status" != some "binding" then continue
      let c := r.getObjValD "case"
      if !selected ctx c then continue
      let cls := (str? (r.getObjValD "generation") "class").getD ""
      if str? r "kind" == some "malformed" then
        out := out.push (withFields c [("expect", "malformed"), ("finding", r.getObjValD "id"),
          ("features", features ((str? c "op").getD "") ["malformed", "findings", s!"class:{cls}", s!"capability:{(str? r "capability").getD ""}"])])
        continue
      let got ← eval c
      out := out.push (withFields c [("expect", got), ("finding", r.getObjValD "id"),
        ("features", features ((str? c "op").getD "") ["findings", s!"class:{cls}", s!"capability:{(str? r "capability").getD ""}"])])
  -- laws: each instance, each law, its sides one group with one outcome
  let laws ← readJson (spec / "laws.json")
  for inst in ← ok "instances" ((laws.getObjValD "instances").getArr?) do
    let .obj kv := inst | throw (IO.userError "an instance is not an object")
    let vars := (kv.toList.filter (·.1 != "at")).map fun (k, v) => (k, (v.getStr?.toOption).getD "")
    let edge : List String := if (kv.get? "at").isSome then ["class:laws-at-zero"] else []
    for law in ← ok "laws" ((laws.getObjValD "laws").getArr?) do
      -- conditions: `x~z` the same dimension, `v≠0` non-zero, `v>0` positive
      let conds : List String := match law.getObjValD "requires" with
        | .str r => [r]
        | .arr rs => rs.toList.filterMap (·.getStr?.toOption)
        | _ => []
      let val (k : String) : Option (Dim × Rat) := (vars.lookup k).bind fun t => (value ctx.units none (.str t)).toOption
      let holds (r : String) : Bool := match r.splitOn "~", r.splitOn "≠0", r.splitOn ">0" with
        | [a, b], _, _ => match val a, val b with | some x, some z => x.1 == z.1 | _, _ => false
        | _, [a, ""], _ => match val a with | some x => x.2 != 0 | none => false
        | _, _, [a, ""] => match val a with | some x => x.2 > 0 | none => false
        | _, _, _ => false
      if !conds.all holds then continue
      let name := (str? (substitute vars (law.getObjValD "about")) "").getD
        ((substitute vars (law.getObjValD "about")).getStr?.toOption.getD "")
      let sides ← ok "sides" ((substitute vars (law.getObjValD "sides")).getArr?)
      let cases := sides.toList.zipIdx.map fun (side, i) =>
        let fields : List (String × Json) := [("about", Json.str (if i == 0 then name else s!"{name}, side {i + 1}")),
          ("op", Json.str "sumAll"), ("args", Json.arr #[side])]
        Json.mkObj (fields ++ (if i == 0 then [] else [("group", Json.str name)]))
      -- a group needs its first case: a profile that leaves out an operation of the first side leaves out the whole law
      if !(cases.head?.map (selected ctx)).getD false then continue
      let mut first : Option Json := none
      for (c, i) in cases.zipIdx do
        if !selected ctx c then continue
        let e ← eval c
        if let some f := first then
          if e != f then throw (IO.userError s!"law fails: {name}, side {i + 1}: {e.compress}, side 1 {f.compress}")
        else first := some e
        out := out.push (withFields c [("expect", e), ("features", features "sumAll" (["composition"] ++ edge ++
          (if ((str? law "name").getD "").startsWith "rounding" then ["class:rounding-symmetries"] else [])))])
  -- limits: a value or out-of-range, alike in each group of writings; the value, when it is one, stated (`limit`)
  ok "spec/probes.json" (Limits.catalogueCheck (← readJson (spec / "probes.json")))
  -- each codec is valid exactly as its options make one on the vocabulary (D64): the flag is checked, not trusted
  let readingKeys := match ((← readJson (spec / "options.json")).getObjValD "readings").getObjValD "lenient" with
    | .obj kv => kv.toList.map (·.1) | _ => []
  let optionKeys := match (← readJson (spec / "options.json")).getObjValD "notation" with
    | .obj kv => kv.toList.map (·.1) | _ => []
  match ← ok "codecs" (codecsOf (← readJson (spec / "codecs.json")) (← readJson (spec / "codec-rules.json"))) with
  | .obj kv =>
    for (name, cdc) in kv.toList do
      if name == "about" then continue
      -- on its own vocabulary where it has one (D74); over a definition no vocabulary declares, none (D75)
      let problem ← match cdc.getObjValD "vocabulary" with
        | .null => pure (codecProblem units.units readingKeys (cdc.getObjValD "options") optionKeys)
        | defn => match ← ok s!"codec {name}" (declared defn) with
          | some (_, ts, _) =>
            pure (codecProblem (ts.foldl (fun (m : Units) (t, u) => m.insert t u) {}) readingKeys (cdc.getObjValD "options")
              optionKeys)
          | none => pure (some "a codec over a definition no vocabulary declares")
      let flagged := (cdc.getObjValD "valid") != Json.bool false
      if flagged != problem.isNone then
        throw (IO.userError s!"codec {name}: valid is {flagged}, but {problem.getD "its options make a codec"}")
  | _ => throw (IO.userError "spec/codecs.json: not a record")
  let limitOf (c : Json) : IO Json := do
    let l ← ok s!"limit {(str? c "about").getD "?"}" (Limits.limitOutcome ctx.units c)
    ok s!"limit {(str? c "about").getD "?"}" (Limits.agrees ctx.units c l)
    pure l
  -- the limit cases, each writing of each group; their normal forms computed in parallel (each is pure), checked in
  -- order
  let mut limitCases : Array (String × Nat × Json) := #[]
  for g in ← readLines (spec / "seeds" / "limits.jsonl") do
    let about := (str? g "about").getD ""
    for (w, i) in (← ok "writings" ((g.getObjValD "writings").getArr?)).toList.zipIdx do
      let c := withFields (Json.mkObj [("about", if i == 0 then about else s!"{about}, written {i}"),
        ("op", g.getObjValD "op"), ("args", w)]) ((["n", "unit", "scale", "mode", "text", "base", "dimension", "exponents", "factor"].filterMap fun k =>
          if (g.getObjVal? k).isOk then some (k, g.getObjValD k) else none) ++
        (if i == 0 then [] else [("group", Json.str about)]))
      limitCases := limitCases.push (about, i, c)
  let limits : Array (Except String Json × Except String Unit) := parMap (fun (_, _, c) =>
    let l := Limits.limitOutcome ctx.units c
    (l, match l with | .ok v => Limits.agrees ctx.units c v | .error _ => .ok ())) limitCases
  let mut groupFirst : Option Json := none
  for ((about, i, c), (lo, agreed)) in limitCases.toList.zip limits.toList do
    if i == 0 then groupFirst := none
    -- every writing of the group has one value: the normal form is checked here
    let l ← ok s!"limit {(str? c "about").getD "?"}" lo
    ok s!"limit {(str? c "about").getD "?"}" agreed
    if let some f := groupFirst then
      if f != l then throw (IO.userError s!"limit {about}: writing {i} has {l.compress}, writing 0 {f.compress}")
    else groupFirst := some l
    if !selected ctx c then continue
    out := out.push (withFields c [("expect", "value-or-out-of-range"), ("limit", l),
      ("features", features ((str? c "op").getD "") ["limits", "class:range"])])
  -- regressions: every breaking sample ever found, never removed
  for r in ← readLines (spec / "regressions" / "operations.jsonl") do
    let c := r.getObjValD "case"
    if !selected ctx c then continue
    let e ← match (str? r "expect") with
      | some "value-or-out-of-range" => pure (Json.str "value-or-out-of-range")
      | _ => eval c
    let l ← if e == Json.str "value-or-out-of-range" then (some ·) <$> limitOf c else pure none
    out := out.push (withFields c ([("expect", e), ("regression", r.getObjValD "id")] ++ l.toList.map (("limit", ·)) ++ [
      ("features", features ((str? c "op").getD "") ["regressions"])]))
  -- each case with the levels where another outcome is accepted (a declared partial support)
  -- each case is pure and evaluated alone: spread over tasks, put back in order (the suite is the same bytes)
  let withLevels (c : Json) : Json :=
    if c.getObjValD "expect" == Json.str "value-or-out-of-range" then c else
    match levelsOf ctx.units c (c.getObjValD "expect") with
    | [] => c
    | ls => withFields c [("levels", Json.mkObj ls)]
  if (← IO.getEnv "SPEC_TIMING").isSome then
    -- timed case by case, in order: the costliest cases are named
    let mut costs : Array (Nat × String) := #[]
    let mut leveled : Array Json := #[]
    for c in out do
      let t0 ← IO.monoNanosNow
      let r ← IO.lazyPure fun _ => withLevels c
      let t1 ← IO.monoNanosNow
      leveled := leveled.push r
      costs := costs.push (t1 - t0, (str? c "about").getD "?")
    for (ns, about) in (costs.qsort (fun a b => a.1 > b.1)).toList.take 10 do
      IO.eprintln s!"time {profilePath}: levels of {about.take 100}: {ns / 1000000} ms"
    out := leveled
  else out := parMap withLevels out
  -- `about` names a case in results: one case per name. A case reached twice (a seed that is also a test, a
  -- regression or an anchor) is one case with its tags joined; two different cases under one name stop the build
  let tags := ["finding", "regression", "anchor", "features"]
  let untagged (c : Json) : Json := match c with
    | .obj kv => .obj (tags.foldl (fun m k => m.erase k) kv)
    | j => j
  let mut index : Std.HashMap String Nat := {}
  let mut merged : Array Json := #[]
  -- the tests whose case the suite holds from elsewhere too (a seed, a family, a law, an anchor): `generated`
  -- a case is its operation, arguments and parameters: its name, outcome and tags aside
  let caseKey (c : Json) : String := match c with
    | .obj kv => (Json.obj (["about", "expect", "features", "levels", "finding", "regression", "anchor", "group",
        "orbit", "refusable", "requires"].foldl (fun m k => m.erase k) kv)).compress
    | j => j.compress
  let mut plain : Std.HashSet String := {}
  let mut generatedIds : Std.HashSet String := {}
  for c in out do
    if (c.getObjVal? "finding").toOption.isNone then plain := plain.insert (caseKey c)
  for c in out do
    if let some fid := str? c "finding" then
      if plain.contains (caseKey c) then generatedIds := generatedIds.insert fid
  if (str? profile "profile").getD "" |>.splitOn ":exact:" |>.length |> (· > 1) then
    let mut wrong : Array String := #[]
    for f in ["review.jsonl", "capabilities.jsonl"] do
      for r in ← readLines (spec / "findings" / f) do
        if str? r "status" != some "binding" then continue
        let id := (str? r "id").getD ""
        let flag := (← ok s!"{id} generation.generated" (field? (r.getObjValD "generation") "generated")).getD (false : Bool)
        if flag != generatedIds.contains id then wrong := wrong.push s!"{id}={!flag}"
    unless wrong.isEmpty do
      throw (IO.userError s!"generation.generated, wrong for (id=the suite's answer): {" ".intercalate wrong.toList}")
  for c in out do
    let about := (str? c "about").getD ""
    match index.get? about with
    | none => index := index.insert about merged.size; merged := merged.push c
    | some i =>
      let first := merged[i]!
      if untagged first != untagged c then
        throw (IO.userError s!"two different cases named {about}: {(untagged first).compress} and {(untagged c).compress}")
      let fs := (first.getObjValD "features").getArr?.toOption.getD #[]
      let more := ((c.getObjValD "features").getArr?.toOption.getD #[]).filter (!fs.contains ·)
      let mut joined := withFields first [("features", Json.arr (fs ++ more))]
      for k in ["finding", "regression", "anchor"] do
        if (first.getObjVal? k).toOption.isNone then
          if let some v := (c.getObjVal? k).toOption then joined := withFields joined [(k, v)]
      merged := merged.set! i joined
  out := merged
  -- the properties of spec/properties.json, each by its checker (QuantitySpec/Properties.lean): no violation; its
  -- support and whether it caught its planted error, written beside the suite for Docs to sum over every suite
  let catalogue := (← readJson (spec / "properties.json")).getObjValD "properties"
  let reps ← readJson (spec / "representations.json")
  let mut summary : List (String × Json) := []
  for (id, p) in Properties.registry do
    let env : Properties.Env := { voc := ctx.units, entry := catalogue.getObjValD id, profile, reps }
    let profileReps ← ok "profile representations" (field? (α := List String) profile "representations")
    ok s!"property {id}" (env.validate (profileReps.getD []))
    let v ← timed s!"property {id}" fun _ => p.check env out
    unless v.violations.isEmpty do
      IO.FS.writeFile ((outPath.dropEnd 6).toString ++ s!".{id}.violations") (String.join (v.violations.toList.map (· ++ "\n")))
      throw (IO.userError s!"property {id}: {v.violations.size} violations, the first: {" | ".intercalate (v.violations.toList.take 5)}")
    let caught : Json := match ← timed s!"planted {id}" fun _ => Properties.caught p env out with
      | some b => Json.bool b
      | none => Json.null
    summary := summary ++ [(id, Json.mkObj [("support", toJson v.support), ("caught", caught)])]
  IO.FS.writeFile ((outPath.dropEnd 6).toString ++ ".properties.json") ((Json.mkObj summary).pretty ++ "\n")
  -- every JSON number means its own writing to every reader (D53: a host number is its shortest decimal): read as the
  -- nearest binary64 and written back shortest, it gives its own writing; another is written as its decimal text
  for c in out do
    if let some n := inexactNumber c then
      throw (IO.userError s!"case {(str? c "about").getD "?"}: the JSON number {n} is not read exactly by a binary64 reader: write it as its decimal text")
  IO.FS.writeFile outPath (String.join (out.toList.map fun c => c.compress ++ "\n"))
  IO.println s!"{out.size} cases"
  if (← IO.getEnv "SPEC_TIMING").isSome then
    let rows := (← timing.get).toList.toArray.qsort (fun a b => a.2.2 > b.2.2)
    for (key, n, ns) in rows.toList.take 15 do
      IO.eprintln s!"time {profilePath}: {key}: {ns / 1000000} ms over {n} ({ns / 1000 / (max n 1)} µs each)"
  return 0

end Spec.Generate

def main (args : List String) : IO UInt32 := Spec.Generate.main args
