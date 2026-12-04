import Lean.Data.Json
import Std.Data.HashMap

/-!
# The oracle: layers 1–3 of the specification, on values

A value is a dimension (exponents by base dimension, sorted, no zeros) and an exact rational in the base unit.
`evaluate` gives the outcome the specification assigns to a case under a profile's choices: a value, a reason, a sign,
shares, or `refused`. Nothing here depends on any library or representation, and nothing is random.
-/

open Lean

namespace Spec

/-- Exponents by base dimension: sorted by name, without zeros. -/
abbrev Dim := List (String × Int)

def Dim.norm (d : List (String × Int)) : Dim :=
  let merged := d.foldl (fun (acc : List (String × Int)) (k, v) =>
    match acc.find? (·.1 == k) with
    | some _ => acc.map fun (k', v') => if k' == k then (k', v' + v) else (k', v')
    | none => acc ++ [(k, v)]) []
  (merged.filter (·.2 != 0)).mergeSort (fun a b => decide (a.1 ≤ b.1))

def Dim.mul (a b : Dim) (s : Int := 1) : Dim := Dim.norm (a ++ b.map fun (k, v) => (k, s * v))

def Dim.pow (a : Dim) (n : Int) : Dim := Dim.norm (a.map fun (k, v) => (k, v * n))

def Dim.text (d : Dim) : String :=
  if d.isEmpty then "1" else "·".intercalate (d.map fun (k, v) => if v == 1 then k else s!"{k}^{v}")

def Dim.parse (t : String) : Dim :=
  if t == "1" then [] else Dim.norm ((t.splitOn "·").map fun part =>
    match part.splitOn "^" with
    | [k, e] => (k, e.toInt!)
    | _ => (part, 1))

/-- `10^e` as a rational, for any integer `e`. -/
def pow10 (e : Int) : Rat :=
  if e ≥ 0 then (((10 : Int) ^ e.toNat : Int) : Rat) else 1 / (((10 : Int) ^ (-e).toNat : Int) : Rat)

/-- A rational to an integer power. -/
def ratPow (x : Rat) : Int → Rat
  | .ofNat n => (List.replicate n x).foldl (· * ·) 1
  | .negSucc n => 1 / (List.replicate (n + 1) x).foldl (· * ·) 1

/-- A decimal text (`-2.5`, `1e-900`, `1.5e3`) or a fraction (`1/3`) as a rational. -/
def parseRat (t : String) : Option Rat := do
  if let [p, q] := t.splitOn "/" then
    let a ← p.toInt?
    let b ← q.toInt?
    if b == 0 then none else pure ((a : Rat) / (b : Rat))
  else
    let (mant, ex) := match t.splitOn "e" with
      | [m, e] => (m, e.toInt?)
      | _ => match t.splitOn "E" with
        | [m, e] => (m, e.toInt?)
        | _ => (t, some 0)
    let ex ← ex
    let neg := mant.startsWith "-"
    let body := if neg || mant.startsWith "+" then (mant.drop 1).toString else mant
    let (whole, frac) := match body.splitOn "." with
      | [w, f] => (w, f)
      | _ => (body, "")
    let digits := whole ++ frac
    if digits.isEmpty || !digits.all Char.isDigit then none
    let n := digits.toNat!
    let v := (n : Rat) * pow10 (ex - frac.length)
    pure (if neg then -v else v)

/-- Whether a rational has a finite decimal form: its denominator has no prime factor but 2 and 5. -/
def isDecimal (v : Rat) : Bool :=
  let rec strip (d : Nat) (p : Nat) (fuel : Nat) : Nat :=
    match fuel with
    | 0 => d
    | fuel + 1 => if d % p == 0 && d > 1 then strip (d / p) p fuel else d
  strip (strip v.den 2 v.den.log2.succ) 5 v.den.log2.succ == 1

def ratText (v : Rat) : String := if v.den == 1 then toString v.num else s!"{v.num}/{v.den}"

def floorRat (x : Rat) : Int := x.num / (x.den : Int)

/-- `x` rounded to an integer by a mode. -/
def roundMode (x : Rat) (mode : String) : Int :=
  let fl := floorRat x
  if x == (fl : Rat) then fl else
  let ce := fl + 1
  match mode with
  | "floor" => fl
  | "ceil" => ce
  | "to-zero" => if x > 0 then fl else ce
  | "from-zero" => if x > 0 then ce else fl
  | _ =>
    let diff := x - (fl : Rat)
    if diff < (1 : Rat) / 2 then fl
    else if diff > (1 : Rat) / 2 then ce
    else match mode with
      | "half-ceil" => ce
      | "half-floor" => fl
      | "half-to-zero" => if x > 0 then fl else ce
      | "half-from-zero" => if x > 0 then ce else fl
      | "half-even" => if fl % 2 == 0 then fl else ce
      | _ => if fl % 2 != 0 then fl else ce

/-- The vocabulary: each symbol's dimension and factor to the base unit. -/
abbrev Units := Std.HashMap String (Dim × Rat)

/-- The vocabulary with what the capabilities add: each symbol's kind of quantity (`kinds`), and the origin of a
point unit in its base unit (`affine-points`: °C at 273.15 K). -/
structure Voc where
  units : Units
  kinds : Std.HashMap String String := {}
  origins : Std.HashMap String Rat := {}

def unitsOf (voc : Json) : Except String Units := do
  let entries ← (← voc.getObjVal? "vocabulary").getArr?
  let mut us : Units := (({} : Units).insert "" ([], 1)).insert "1" ([], 1)
  for e in entries do
    let dimText ← (← e.getObjVal? "dimension").getStr?
    let dim := Dim.parse dimText
    if dim == [(dimText, 1)] then us := us.insert dimText (dim, 1)
    for u in ← (← e.getObjVal? "units").getArr? do
      let pair ← u.getArr?
      let sym ← pair[0]!.getStr?
      let f ← match pair[1]! with
        | .str s => match parseRat s with | some r => pure r | none => throw s!"factor {s}"
        | j => do let e ← j.getInt?; pure (pow10 e)
      us := us.insert sym (dim, f)
  pure us

/-- The vocabulary and its capability files: `kinds` maps a symbol to its kind, `points` a point symbol to its
dimension, factor and origin. -/
def vocOf (voc kinds points : Json) : Except String Voc := do
  let mut us ← unitsOf voc
  let mut ks : Std.HashMap String String := {}
  if let .ok (.obj kv) := kinds.getObjVal? "kinds" then
    for (k, v) in kv.toList do
      let syms ← v.getArr?
      for sy in syms do ks := ks.insert (← sy.getStr?) k
  let mut os : Std.HashMap String Rat := {}
  if let .ok (.obj kv) := points.getObjVal? "points" then
    for (sym, e) in kv.toList do
      let d := Dim.parse ((e.getObjValAs? String "dimension").toOption.getD "1")
      let some f := ((e.getObjValAs? String "factor").toOption.getD "1") |> parseRat | throw s!"factor of {sym}"
      let some o := (e.getObjValAs? String "origin").toOption.bind parseRat | throw s!"origin of {sym}"
      us := us.insert sym (d, f)
      os := os.insert sym o
  pure { units := us, kinds := ks, origins := os }

/-- One symbol, or a symbol to an integer power (`m^3`, `s^-2`). -/
def symbolOf (us : Units) (t : String) : Except String (Dim × Rat) :=
  match t.splitOn "^" with
  | [n, e] => do
    let some (d, f) := us.get? n | throw s!"unknown unit {n}"
    let some k := e.toInt? | throw s!"unknown unit {t}"
    pure (Dim.pow d k, ratPow f k)
  | _ => match us.get? t with | some x => pure x | none => throw s!"unknown unit {t}"

def unitOf (us : Units) (u : String) : Except String (Dim × Rat) :=
  match u.splitOn "/" with
  | [n, d] => do
    let (nd, nf) ← symbolOf us n
    let (dd, df) ← symbolOf us d
    pure (Dim.mul nd dd (-1), nf / df)
  | _ => symbolOf us u

def valJson (d : Dim) (v : Rat) : Json := Json.mkObj [("dimension", d.text), ("value", ratText v)]

def pointJson (d : Dim) (v : Rat) : Json := Json.mkObj [("dimension", d.text), ("point", true), ("value", ratText v)]

def str? (j : Json) (k : String) : Option String := (j.getObjValAs? String k).toOption

/-- The levels: a declared partial support, never the theory's answer (spec/capabilities.json). -/
def levels : List String := ["decimal-amounts", "decimal-in-base", "dimensions-only", "linear-only"]

def converted (us : Units) (level : Option String) (d : Dim) (v : Rat) (u : String) : Except String Json := do
  let (ud, uf) ← unitOf us u
  if ud != d then return "refused"
  pure (if level == some "decimal-amounts" && !isDecimal (v / uf) then "non-terminating" else valJson d v)

def roundedIn (us : Units) (d : Dim) (v : Rat) (u : String) (s : Nat) (m : String) : Except String Json := do
  let (ud, uf) ← if u.isEmpty then pure ([], 1) else unitOf us u
  if ud != d then return "refused"
  let n := roundMode (v / uf * pow10 s) m
  pure (valJson d ((n : Rat) * pow10 (-(s : Int)) * uf))

/-- A quotient or an inverse with no unit to convert into: exact, but at the level `decimal-in-base`. -/
def quotient (level : Option String) (d : Dim) (v : Rat) : Json :=
  if level == some "decimal-in-base" && !isDecimal v then "non-terminating" else valJson d v

def largestRemainder (size : Nat) (ws : List Nat) : List Nat :=
  let total := ws.foldl (· + ·) 0
  let floors := ws.map fun w => size * w / total
  let rests := ws.map fun w => size * w % total
  let left := size - floors.foldl (· + ·) 0
  let order := ((List.range ws.length).mergeSort fun i j =>
    decide (rests[i]! > rests[j]! ∨ (rests[i]! == rests[j]! ∧ i ≤ j))).take left
  (List.range ws.length).map fun i => floors[i]! + (if order.contains i then 1 else 0)

/-- Reasons in one order: refused (dimensions, kinds, points) > out-of-domain (parameters) > division-by-zero >
non-terminating > out-of-range. All-zero weights and zero parts are parameters: out-of-domain. -/
def allocation (x q : Dim × Rat) (ratios : List Nat) : Json :=
  if x.1 != q.1 then "refused"
  else if q.2 ≤ 0 then "out-of-domain"
  else if ratios.foldl (· + ·) 0 == 0 then "out-of-domain"
  else
    let n := x.2 / q.2
    if n.den != 1 then "out-of-domain"
    else
      let sign : Rat := if n < 0 then -1 else 1
      Json.arr ((largestRemainder n.num.natAbs ratios).map fun (s : Nat) => valJson x.1 (sign * ((s : Int) : Rat) * q.2)).toArray

/-- The rounding modes; a rounding with no mode, or another, is malformed. -/
def modes : List String := ["ceil", "floor", "to-zero", "from-zero", "half-ceil", "half-floor", "half-to-zero",
  "half-from-zero", "half-even", "half-odd"]

/-- The unit symbol an argument is written in, when it is written with one. -/
partial def symbolWritten (a : Json) : Option String :=
  match a with
  | .str t => match t.splitOn " " with | _ :: rest => if rest.isEmpty then none else some (" ".intercalate rest) | [] => none
  | j => match str? j "of" with
    | some t => symbolWritten (.str t)
    | none => if (str? j "op").isSome then none else str? j "unit"

mutual
/-- An argument's value: a text `amount symbol`; `{of, in}`, that quantity in another unit (the same value);
`{digits, exponent, unit}`, built; `{op, args, n}`, an expression, whose reason, when it has no value, is the
whole case's (thrown as `reason:<r>`). A point unit's value is its thermodynamic coordinate: factor × amount + origin. -/
partial def value (voc : Voc) (a : Json) : Except String (Dim × Rat) := do
  let us := voc.units
  match a with
  | .str t =>
    let (amount, sym) := match t.splitOn " " with
      | [x] => (x, "")
      | x :: rest => (x, " ".intercalate rest)
      | [] => ("", "")
    let (d, f) ← unitOf us sym
    let some v := parseRat amount | throw s!"not an amount: {amount}"
    pure (d, v * f + (voc.origins.get? sym).getD 0)
  | j =>
    if (str? j "op").isSome then
      let out ← evaluate voc none j
      if let some r := out.getStr?.toOption then throw s!"reason:{r}"
      let some dt := str? out "dimension" | throw s!"an expression without a value: {out.compress}"
      let some v := (str? out "value").bind parseRat | throw "a malformed value"
      pure (Dim.parse dt, v)
    else if let some t := str? j "of" then
      -- a writing exists only where the amount in that unit is a decimal
      let (d, v) ← value voc (.str t)
      let some f := (str? j "in").bind parseRat | throw "no unit factor"
      if !isDecimal (v / f) then throw s!"no writing: {t} has no decimal amount in units of {(str? j "in").getD ""}"
      pure (d, v)
    else
      let some u := str? j "unit" | throw s!"a malformed argument: {j.compress}"
      let some ds := str? j "digits" | throw "no digits"
      let .ok e := j.getObjValAs? Int "exponent" | throw "no exponent"
      let (d, f) ← unitOf us u
      -- zero is zero at every exponent: no power of ten is computed for it
      if ds.toInt! == 0 then return (d, (voc.origins.get? u).getD 0)
      pure (d, (ds.toInt! : Rat) * pow10 e * f + (voc.origins.get? u).getD 0)

/-- The outcome of a case: the theory's, or with `level`, the outcome at that declared partial support. -/
partial def evaluate (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let us := voc.units
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let u := str? c "unit"
  if ["round", "convertRounded", "divideRounded"].contains op then
    match str? c "mode" with
    | none => throw "malformed: a rounding with no mode"
    | some m => if !modes.contains m then throw s!"malformed: no rounding mode {m}"
  let mode := (str? c "mode").getD ""
  let scale := (c.getObjValAs? Nat "scale").toOption.getD 0
  -- points (affine-points) and kinds, from the units written
  let syms := args.toList.map symbolWritten
  let isPoint := syms.map fun s => match s with | some s => voc.origins.contains s | none => false
  if isPoint.any id && level == some "linear-only" then return "unsupported"
  let kinds := if level == some "dimensions-only" then [] else syms.map fun s => s.bind (voc.kinds.get? ·)
  let kindsDiffer := match kinds.filterMap id with | k :: ks => ks.any (· != k) | [] => false
  let xs ← match args.toList.mapM (value voc) with
    | .ok xs => pure xs
    | .error e => if e.startsWith "reason:" then return Json.str (e.drop 7).toString else throw e
  if op == "sumAll" && xs.isEmpty then
    -- the empty sum is the zero of its grade: with no dimension given, it has none
    match u with
    | some u => let (d, _) ← unitOf us u; return valJson d 0
    | none => return "out-of-domain"
  let some x := xs[0]? | throw "no argument"
  let y := xs[1]?.getD ([], 0)
  let px := isPoint[0]?.getD false
  let py := isPoint[1]?.getD false
  let sameKind := ["sum", "subtract", "compare", "min", "max", "ratio", "round", "allocate", "sumAll"]
  if kindsDiffer && sameKind.contains op then return "refused"
  if isPoint.any id then
    -- an affine space: point - point a difference, point ± difference a point; no other operation on points
    match op with
    | "sum" => return (if x.1 != y.1 || (px && py) then "refused" else pointJson x.1 (x.2 + y.2))
    | "subtract" =>
      if x.1 != y.1 || (!px && py) then return "refused"
      return (if px && py then valJson x.1 (x.2 - y.2) else pointJson x.1 (x.2 - y.2))
    | "compare" => return (if x.1 != y.1 || px != py then "refused" else
        toJson (if x.2 > y.2 then (1 : Int) else if x.2 < y.2 then -1 else 0))
    | "min" => return (if x.1 != y.1 || px != py then "refused" else pointJson x.1 (if x.2 ≤ y.2 then x.2 else y.2))
    | "max" => return (if x.1 != y.1 || px != py then "refused" else pointJson x.1 (if x.2 ≥ y.2 then x.2 else y.2))
    | _ => return "refused"
  match op with
  | "sum" => pure (if x.1 == y.1 then valJson x.1 (x.2 + y.2) else "refused")
  | "subtract" => pure (if x.1 == y.1 then valJson x.1 (x.2 - y.2) else "refused")
  | "multiply" => pure (valJson (Dim.mul x.1 y.1) (x.2 * y.2))
  | "divide" =>
    let d := Dim.mul x.1 y.1 (-1)
    if let some u := u then
      let (ud, _) ← unitOf us u
      if ud != d then return "refused"
    if y.2 == 0 then return "division-by-zero"
    let v := x.2 / y.2
    match u with | some u => converted us level d v u | none => pure (quotient level d v)
  | "pow" =>
    let .ok n := c.getObjValAs? Int "n" | throw "no n"
    let d := Dim.pow x.1 n
    if let some u := u then
      let (ud, _) ← unitOf us u
      if ud != d then return "refused"
    if x.2 == 0 && n < 0 then return "division-by-zero"
    let v := ratPow x.2 n
    match u with
    | some u => converted us level d v u
    | none => pure (if n < 0 then quotient level d v else valJson d v)
  | "divideRounded" =>
    let d := Dim.mul x.1 y.1 (-1)
    let (ud, _) ← if (u.getD "").isEmpty then pure (([] : Dim), (1 : Rat)) else unitOf us (u.getD "")
    if ud != d then return "refused"
    if y.2 == 0 then return "division-by-zero"
    roundedIn us d (x.2 / y.2) (u.getD "") scale mode
  | "convert" => converted us level x.1 x.2 (u.getD "")
  | "convertRounded" => roundedIn us x.1 x.2 (u.getD "") scale mode
  | "compare" => pure (if x.1 != y.1 then "refused" else
      toJson (if x.2 > y.2 then (1 : Int) else if x.2 < y.2 then -1 else 0))
  | "min" => pure (if x.1 != y.1 then "refused" else valJson x.1 (if x.2 ≤ y.2 then x.2 else y.2))
  | "max" => pure (if x.1 != y.1 then "refused" else valJson x.1 (if x.2 ≥ y.2 then x.2 else y.2))
  | "ratio" =>
    if x.1 != y.1 then return "refused"
    if y.2 == 0 then return "division-by-zero"
    let r := x.2 / y.2
    pure (if level == some "decimal-amounts" && !isDecimal r then "non-terminating" else valJson [] r)
  | "round" =>
    if x.1 != y.1 then return "refused"
    if y.2 ≤ 0 then return "out-of-domain"
    pure (valJson x.1 ((roundMode (x.2 / y.2) mode : Rat) * y.2))
  | "allocate" =>
    let .ok rs := c.getObjValAs? (List Nat) "ratios" | throw "no ratios"
    pure (allocation x y rs)
  | "split" =>
    let .ok n := c.getObjValAs? Nat "parts" | throw "no parts"
    pure (allocation x y (List.replicate n 1))
  | "roundTrip" =>
    -- written with a codec and read back: the same value (an observer codec may refuse instead: `refusable`)
    pure (valJson x.1 x.2)
  | "sumAll" =>
    if !xs.all (·.1 == x.1) then return "refused"
    pure (valJson x.1 (xs.foldl (fun s z => s + z.2) 0))
  | _ => throw s!"unknown operation {op}"
end

/-- The levels at which a case's outcome differs from the theory's, with the outcome accepted there. -/
def levelsOf (voc : Voc) (c : Json) (theory : Json) : List (String × Json) :=
  levels.filterMap fun l => match evaluate voc (some l) c with
    | .ok o => if o != theory then some (l, o) else none
    | .error _ => none

end Spec
