import QuantitySpec.Oracle
import QuantitySpec.Probes
open Lean

/-!
# The value of a limit case

A limit case is answered with a value or `out-of-range` (D47): its value may lie past any range a library holds.
When a library answers with a value, it must be the value: this module states it. A value past the range is held as
`q · 10^e`, `q` rational and `e` an integer, never expanded; it is written in one normal form, `q`'s denominator
coprime to 10 and its numerator not a multiple of 10. A value whose numerator or denominator passes a thousand digits
is stated by its probes (`Spec.Probes`): its sign, order, leading digits, 2- and 5-adic valuations and unit parts,
lengths, and residues modulo the case's two published primes; a rounding to more decimals than an exact alignment may
take is held as `k·B = A·10^T − ρ` and probed without building `k`.
-/

namespace Spec.Limits

/-- A value `q · 10^e`. -/
structure Far where
  q : Rat
  e : Int

/-- The digits an exact alignment may take: past them the value is not stated (the seed is not a limit case). -/
def alignBound : Nat := 10000000

/-- The decimal digits of `n`, by comparisons with powers of ten (a decimal text of a million digits is slow to build):
from a lower bound on `⌊log₁₀ n⌋` (the binary length times 0.30102 < log₁₀ 2), raised while `10^(k+1) ≤ n`. -/
def digitCount (n : Nat) : Nat := Id.run do
  if n < 10 then return 1
  let mut k := Nat.log2 n * 30102 / 100000
  let mut p := 10 ^ (k + 1)
  -- 10^k ≤ n holds from the start: 10^k ≤ 2^log2(n) ≤ n
  while p ≤ n do
    p := p * 10
    k := k + 1
  return k + 1

/-- The trailing zeros of a positive `n`, by halving a candidate count: `n % 10^k == 0` at each step. -/
def trailingZeros (n : Nat) : Nat := Id.run do
  -- most numerators end in another digit: one small division, no digit count, no large power
  if n == 0 || n % 10 != 0 then return 0
  let mut lo := 0
  let mut hi := digitCount n
  -- invariant: 10^lo divides n, 10^hi does not (or hi is the digit count)
  while lo + 1 < hi do
    let mid := (lo + hi) / 2
    if n % 10 ^ mid == 0 then lo := mid else hi := mid
  return (if n % 10 ^ hi == 0 then hi else lo)

def twoFive (d : Nat) : Nat × Nat := (Probes.val 2 d, Probes.val 5 d)

/-- The normal form: zero is `0 · 10^0`; else the denominator coprime to 10 and the numerator not a multiple of 10. -/
def Far.norm (x : Far) : Far := Id.run do
  if x.q == 0 then return ⟨0, 0⟩
  let (a, b) := twoFive x.q.den
  let c := max a b
  let q := x.q * (((10 : Int) ^ c : Int) : Rat)
  let z := trailingZeros q.num.natAbs
  pure ⟨q / (((10 : Int) ^ z : Int) : Rat), x.e - c + z⟩

def ofRat (v : Rat) : Far := Far.norm ⟨v, 0⟩

def Far.mul (x y : Far) : Far := Far.norm ⟨x.q * y.q, x.e + y.e⟩
def Far.neg (x : Far) : Far := ⟨-x.q, x.e⟩

/-- Two values aligned on the smaller exponent: refused (an error) when the alignment would pass `alignBound`. -/
def Far.add (x y : Far) : Except String Far := do
  if x.q == 0 then return y
  if y.q == 0 then return x
  let m := min x.e y.e
  let gap := (max x.e y.e - m).toNat
  if gap > alignBound then throw s!"a limit value past {alignBound} digits of alignment: not stated"
  pure (Far.norm ⟨x.q * pow10 (x.e - m) + y.q * pow10 (y.e - m), m⟩)

/-- The sign of a value. -/
def Far.sign (x : Far) : Int := if x.q > 0 then 1 else if x.q < 0 then -1 else 0

/-- The order of two values: by their magnitudes' decimal bounds when far apart, else exactly. -/
def Far.compare (x y : Far) : Except String Int := do
  let sx := x.sign
  let sy := y.sign
  if sx != sy then return (if sx > sy then 1 else -1)
  if sx == 0 then return 0
  -- |q · 10^e| lies in [10^(e + n − d − 1), 10^(e + n − d + 1)), n and d the digit counts of q's terms
  let mag (z : Far) : Int := z.e + digitCount z.q.num.natAbs - digitCount z.q.den
  if mag x + 2 < mag y then return -sx
  if mag y + 2 < mag x then return sx
  pure (← x.add y.neg).sign

/-- `q^n`, by squaring; refused past `alignBound` digits unless `q` is ±1. -/
def Far.pow (x : Far) (n : Int) : Except String Far := do
  if x.q == 1 || x.q == -1 then
    return ⟨if x.q == -1 && n % 2 != 0 then -1 else 1, x.e * n⟩
  let size := (digitCount x.q.num.natAbs + digitCount x.q.den) * n.natAbs
  if size > alignBound then throw s!"a limit value of {size} digits: not stated"
  let rec go (b acc : Rat) (k : Nat) (fuel : Nat) : Rat :=
    match fuel with
    | 0 => acc
    | f + 1 => if k == 0 then acc else go (b * b) (if k % 2 == 1 then acc * b else acc) (k / 2) f
  let p := go x.q 1 n.natAbs 64
  pure (Far.norm ⟨if n < 0 then 1 / p else p, x.e * n⟩)

/-- The digits past which a value is stated by its probes, not by equality. -/
def equalityDigits : Nat := 1000

/-- Probes as data: every integer a decimal text (an order may be 10^300: no JSON number holds it), a residue at a
prime dividing the denominator "∞". -/
def probesJson (d : Dim) (p : Probes.Probes) : Json :=
  let t (i : Int) : Json := Json.str (toString i)
  Json.mkObj [("dimension", d.text), ("probes", Json.mkObj [
    ("sign", t p.sign), ("order", t p.order), ("leading", Json.str p.leading), ("nu2", t p.nu2), ("nu5", t p.nu5),
    ("unit2", t p.unit2), ("unit5", t p.unit5), ("lengthNum", t p.lengthNum), ("lengthDen", t p.lengthDen),
    ("residues", Json.arr (p.residues.map fun (q, r) => Json.mkObj [("prime", t q),
      ("residue", Json.str (match r with | some v => toString v | none => "∞"))]).toArray)])]

/-- A value in its normal form: `{dimension, far: {sign, num, den, exponent}}` by equality when its terms are within
`equalityDigits`, else `{dimension, probes}`. -/
def farJson (primes : List Nat) (d : Dim) (x : Far) : Except String Json := do
  let x := x.norm
  let n := x.q.num.natAbs
  if digitCount n ≤ equalityDigits && digitCount x.q.den ≤ equalityDigits then
    return Json.mkObj [("dimension", d.text), ("far", Json.mkObj [("sign", Json.str (toString x.sign)),
      ("num", Json.str (toString n)), ("den", Json.str (toString x.q.den)), ("exponent", Json.str (toString x.e))])]
  pure (probesJson d (← Probes.ofScaled x.sign n x.q.den x.e primes))

/-- The self-check of a modular rounding on the case's own `A`, `B`, mode and factor: at sizes where `k` can be built,
the modular probes must be the exact ones (or refused, for a `T` too small); any difference stops the generation.
The power of ten `g` only shifts the value (the case's may be −10^300): small ones, each sign, stand for it. -/
def selfCheck (A : Int) (B : Nat) (mode : String) (F : Rat) (primes : List Nat) : Except String Unit := do
  for T in [40, 97, 400, 2000] do
    let x ← Probes.Rounding.make A B T mode
    for g in [0, 7, -(T : Int) - 3] do
    if let .ok p := Probes.ofRounding x F g primes then
      if p != Probes.ofRat (Probes.roundingRat x F g) primes then
        throw s!"probes: the modular rounding differs from the exact one at T = {T} (A = {A}, B = {B}, {mode})"

/-- `round_mode(V/f · 10^s) · f · 10^-s`, `V = q·10^e`: exact within `alignBound`; past it a value below a half
rounds by its sign alone, and a value above is a rounding `k·B = A·10^T − ρ` stated by its probes. -/
def roundedFar (primes : List Nat) (d : Dim) (V : Far) (f : Rat) (s : Nat) (mode : String) : Except String Json := do
  if !Probes.roundingModes.contains mode then throw s!"malformed: no rounding mode {mode}"
  let V := V.norm
  let R := V.q / f
  let shift := V.e + s
  if shift.natAbs ≤ alignBound then
    return ← farJson primes d (Far.norm ⟨(roundMode (R * pow10 shift) mode : Rat) * f, -(s : Int)⟩)
  if R == 0 then return ← farJson primes d ⟨0, 0⟩
  if shift < 0 then
    -- |R·10^shift| < 10^(digits(num) − digits(den) + 1 + shift) ≤ 1/10 < 1/2: the mode sees the sign alone
    let k := roundMode (if R > 0 then 1 / 10 else -1 / 10) mode
    return ← farJson primes d (Far.norm ⟨(k : Rat) * f, -(s : Int)⟩)
  -- A/B with B coprime to 10: the 2s and 5s of R's denominator moved into A and out of T
  let i := Probes.val 2 R.den
  let j := Probes.val 5 R.den
  let m := max i j
  let B := R.den / (2 ^ i * 5 ^ j)
  let A : Int := R.num * ((2 ^ (m - i) * 5 ^ (m - j) : Nat) : Int)
  let T := shift.toNat - m
  if B == 1 then
    -- an integer: k = A·10^T exactly, no rounding
    return ← farJson primes d (Far.norm ⟨(A : Rat) * f, (T : Int) - s⟩)
  selfCheck A B mode f primes
  let x ← Probes.Rounding.make A B T mode
  pure (probesJson d (← Probes.ofRounding x f (-(s : Int)) primes))

/-- An argument as a value `q · 10^e`: a written power of ten is kept apart, never expanded; a power of an argument
taken in that form, never as a rational (`1 km` to the power 3·10^14 is `10^(9·10^14) m^…`, no number of its digits). -/
partial def farArg (voc : Voc) (a : Json) : Except String (Dim × Far) := do
  if str? a "op" == some "pow" then
    let .ok n := a.getObjValAs? Int "n" | throw "no power"
    let some x := (a.getObjValD "args").getArr?.toOption.bind (·[0]?) | throw "no argument"
    let (d, z) ← farArg voc x
    if n < 0 && z.q == 0 then throw "a power of zero below one"
    return (Dim.pow d (n : Rat), ← z.pow n)
  if let some ds := str? a "digits" then
    let some u := str? a "unit" | throw "no unit"
    let .ok e := a.getObjValAs? Int "exponent" | throw "no exponent"
    if (voc.origins.get? u).isSome then throw "a limit of a point: not stated"
    let (d, f) ← unitOf voc.units u
    return (d, Far.norm ⟨(ds.toInt! : Rat) * f, e⟩)
  let (d, v) ← value voc none a
  pure (d, ofRat v)

/-- A case's primes: those of its group (the seed's `about`), so that every writing of a group states the same probes. -/
def primesOf (c : Json) : Except String (List Nat) := do
  let some key := (str? c "group").orElse fun _ => str? c "about" | throw "malformed: a limit case without its about"
  pure (Probes.primesFor key)

/-- An oracle outcome in the limits' one form: a value as `q·10^e` (or its probes); a reason unchanged. -/
def normalForm (primes : List Nat) (exact : Json) : Except String Json :=
  match str? exact "dimension", (str? exact "value").bind parseRat with
  | some d, some v => farJson primes (Dim.parse d) (ofRat v)
  | _, _ => match exact with
    -- an integer outcome as its text: a limit's integers may pass 2^53
    | .num n => if n.exponent == 0 then pure (Json.str (toString n.mantissa)) else throw s!"a limit outcome {n} not an integer"
    | j => pure j

/-- Whether a case is small enough for exact rationals: its powers of ten (in texts and in `{digits, exponent}`), power and
scale within 10^4. -/
partial def small (c : Json) : Bool :=
  -- absent is small; present and not an integer is not (the oracle rejects it, so no exact outcome is compared)
  let within (k : String) (j : Json) := match j.getObjVal? k with
    | .error _ => true
    | .ok v => match fromJson? v with | .ok (i : Int) => i.natAbs ≤ 10000 | .error _ => false
  -- a text's amount, its power of ten written (`1e9990 m`): within 10^4 too
  let writtenWithin (t : String) : Bool :=
    let amount := (t.toList.dropWhile (· == ' ')).takeWhile (· != ' ')
    match amount.dropWhile (· != 'e') with
    | 'e' :: rest =>
      let digits := match rest with | '+' :: r => r | r => r
      match (String.ofList digits).toInt? with | some i => i.natAbs ≤ 10000 | none => true
    | _ => true
  let rec arg (a : Json) : Bool := match a with
    | .obj _ => within "exponent" a && within "n" a && (match a.getObjVal? "of" with
        | .ok o => arg o | .error _ => true) && ((a.getObjValD "args").getArr?.toOption.getD #[]).all arg
    | .str t => writtenWithin t
    | _ => true
  within "n" c && within "scale" c && ((c.getObjValD "args").getArr?.toOption.getD #[]).all arg

/-- The outcome of a limit case when it is a value; a reason when the case's outcome is one at every range. -/
def limitOutcome (voc : Voc) (c : Json) : Except String Json := do
  let op := (str? c "op").getD ""
  let primes ← primesOf c
  let farJson := farJson primes
  let farOps := ["pow", "sum", "subtract", "compare", "divide", "multiply", "sumAll", "convertRounded", "divideRounded",
    "ratioRounded", "canonicalText"]
  -- an operation with no far form is evaluated exactly, on small values only: an exact amount past them may need more
  -- memory than any machine has (a power of a huge amount), so such a seed stops the generation, named; the operations
  -- on units, dimensions and scales hold integer exponents, no amount, and take any
  let onExponents := ["dimension", "dimensionProduct", "scale", "unitPow", "unitMultiply", "unitDivide"]
  if !farOps.contains op then
    if !onExponents.contains op && !small c then throw s!"a limit case of {op} on values past small ones, which only far forms state: not stated"
    return ← normalForm primes (← evaluateCase voc none c)
  let args ← (← c.getObjVal? "args").getArr?
  let xs ← args.toList.mapM (farArg voc)
  let some x := xs[0]? | throw "no argument"
  let same := xs.all (·.1 == x.1)
  match op with
  | "pow" =>
    let .ok n := c.getObjValAs? Int "n" | throw "no power"
    if n < 0 && x.2.q == 0 then return "division-by-zero"
    farJson (Dim.pow x.1 (n : Rat)) (← x.2.pow n)
  | "sum" | "subtract" | "sumAll" =>
    if !same then return "refused"
    let terms := if op == "subtract" then xs.take 1 ++ (xs.drop 1).map (fun (d, z) => (d, z.neg)) else xs
    let mut s : Far := ⟨0, 0⟩
    for (_, z) in terms do s ← s.add z
    farJson x.1 s
  | "compare" =>
    let some y := xs[1]? | throw "no second argument"
    if !same then return "refused"
    pure (Json.str (toString (← x.2.compare y.2)))
  | "canonicalText" =>
    -- the text of the value: required within the bound on its power of ten, out of range past it
    let z := x.2.norm
    if z.e.natAbs > textExponentBound then return "out-of-range"
    pure (Json.mkObj [("text", canonicalText x.1 (z.q * pow10 z.e))])
  | "multiply" | "divide" =>
    let some y := xs[1]? | throw "no second argument"
    if op == "divide" && y.2.q == 0 then return "division-by-zero"
    let z := if op == "divide" then ⟨y.2.q⁻¹, -y.2.e⟩ else y.2
    farJson (Dim.mul x.1 y.1 (if op == "divide" then -1 else 1)) (x.2.mul z)
  | _ =>
    -- the rounded operations (as the oracle states them): the value in the unit asked (none or "": the base unit),
    -- rounded to `scale` decimals, as a value in the base unit
    let s ← scaleOf c
    let some m := str? c "mode" | throw "malformed: no mode"
    let u := str? c "unit"
    let unitIn (d : Dim) : Except String (Option Rat) := do
      match u with
      | none => pure (some 1)
      | some "" => pure (if d == [] then some 1 else none)
      | some name => let (ud, f) ← unitOf voc.units name; pure (if ud == d then some f else none)
    if op == "convertRounded" then
      let some f ← unitIn x.1 | return "refused"
      return ← roundedFar primes x.1 x.2 f s m
    let some y := xs[1]? | throw "no second argument"
    if op == "ratioRounded" && !same then return "refused"
    let d := if op == "ratioRounded" then [] else Dim.mul x.1 y.1 (-1)
    let some f ← (if op == "ratioRounded" then pure (some 1) else unitIn d) | return "refused"
    if y.2.q == 0 then return "division-by-zero"
    roundedFar primes d (x.2.mul ⟨y.2.q⁻¹, -y.2.e⟩) f s m

/-- The two representations agree: where a case is small, its exact outcome in ℚ, in the normal form, is the limit's. -/
def agrees (voc : Voc) (c : Json) (limit : Json) : Except String Unit := do
  if !small c then return
  let exact ← evaluateCase voc none c
  let normal ← normalForm (← primesOf c) exact
  if normal != limit then throw s!"the two representations differ: ℚ {exact.compress}, q·10^e {limit.compress}"

/-! ## The catalogue of probes (spec/probes.json), checked -/

/-- A probe of the catalogue, by its name, as text; none for a name the oracle does not compute. -/
def probeText (p : Probes.Probes) (name : String) : Option String :=
  match name with
  | "sign" => some (toString p.sign)
  | "order" => some (toString p.order)
  | "leading" => some p.leading
  | "nu2" => some (toString p.nu2)
  | "nu5" => some (toString p.nu5)
  | "unit2" => some (toString p.unit2)
  | "unit5" => some (toString p.unit5)
  | "lengthNum" => some (toString p.lengthNum)
  | "lengthDen" => some (toString p.lengthDen)
  | "residues" => some (toString (p.residues.map fun (q, r) => (q, r.map toString |>.getD "∞")))
  | _ => none

/-- The catalogue is the probes the oracle writes, no more and no fewer, and each planted error (a change to the value:
`negate`, `times` a rational, or `plusAtOrder` k: plus 10^(order + k)) changes its probe on every reference value. -/
def catalogueCheck (cat : Json) : Except String Unit := do
  let primes := Probes.primesFor "the catalogue of probes"
  let entries ← (← cat.getObjVal? "probes").getArr?
  let names ← entries.toList.mapM fun e => e.getObjValAs? String "name"
  let some one := parseRat "1/3" | throw "unreachable"
  let written : List String := match (probesJson [] (Probes.ofRat one primes)).getObjVal? "probes" with
    | .ok (.obj ps) => ps.toArray.toList.map (fun (kv : String × Json) => kv.1)
    | _ => []
  for n in written do
    if !names.contains n then throw s!"probes: the oracle writes {n}, not in spec/probes.json"
  for n in names do
    if !written.contains n then throw s!"probes: spec/probes.json names {n}, which the oracle does not write"
  let refs ← (← cat.getObjValAs? (List String) "references").mapM fun t =>
    match parseRat t with | some v => pure v | none => throw s!"probes: reference {t} is no rational"
  -- the vectors: the probes of each reference under the catalogue's primes, as the oracle writes them, for every
  -- runner to reproduce before it trusts its own probes
  let vs ← cat.getObjVal? "vectors"
  let vprimes ← (← vs.getObjValAs? (List String) "primes").mapM fun t =>
    match t.toNat? with | some p => pure p | none => throw s!"probes: vector prime {t}"
  if vprimes != primes then throw s!"probes: the vectors' primes are those of the catalogue: {primes}"
  let values ← (← vs.getObjVal? "values").getArr?
  let stated ← values.toList.mapM fun v => v.getObjValAs? String "value"
  let refTexts ← cat.getObjValAs? (List String) "references"
  if stated != refTexts then throw "probes: one vector per reference, in order"
  for (v, r) in values.toList.zip refs do
    let want := (probesJson [] (Probes.ofRat r primes)).getObjValD "probes"
    if v.getObjValD "probes" != want then
      throw s!"probes: the vector of {(v.getObjValD "value").compress} is not the oracle's: {want.compress}"
  for e in entries.toList do
    let name ← e.getObjValAs? String "name"
    let pl ← e.getObjVal? "planted"
    for v in refs do
      let p := Probes.ofRat v primes
      let v' ← if (pl.getObjVal? "negate").isOk then pure (-v)
        else if let .ok t := pl.getObjValAs? String "times" then
          match parseRat t with | some r => pure (v * r) | none => throw s!"probes: {name}: times {t}"
        else if let .ok (k : Int) := pl.getObjValAs? Int "plusAtOrder" then pure (v + pow10 (p.order + k))
        else throw s!"probes: {name}: no planted error"
      if probeText p name == probeText (Probes.ofRat v' primes) name then
        throw s!"probes: the planted error of {name} leaves it unchanged on {v}"

end Spec.Limits
