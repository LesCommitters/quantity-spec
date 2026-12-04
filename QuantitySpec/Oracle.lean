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

def unitsOf (voc : Json) : Except String Units := do
  let entries ← (← voc.getObjVal? "vocabulary").getArr?
  let mut us : Units := ({} : Units).insert "" ([], 1)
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

def str? (j : Json) (k : String) : Option String := (j.getObjValAs? String k).toOption

def converted (us : Units) (d : Dim) (v : Rat) (u : String) : Except String Json := do
  let (ud, uf) ← unitOf us u
  if ud != d then return "refused"
  pure (if isDecimal (v / uf) then valJson d v else "non-terminating")

def roundedIn (us : Units) (d : Dim) (v : Rat) (u : String) (s : Nat) (m : String) : Except String Json := do
  let (ud, uf) ← if u.isEmpty then pure ([], 1) else unitOf us u
  if ud != d then return "refused"
  let n := roundMode (v / uf * pow10 s) m
  pure (valJson d ((n : Rat) * pow10 (-(s : Int)) * uf))

/-- A quotient or an inverse with no unit to convert into, under the `quotients` choice. -/
def quotient (choices : Json) (d : Dim) (v : Rat) : Json :=
  if str? choices "quotients" == some "decimal-in-base" && !isDecimal v then "non-terminating" else valJson d v

def largestRemainder (size : Nat) (ws : List Nat) : List Nat :=
  let total := ws.foldl (· + ·) 0
  let floors := ws.map fun w => size * w / total
  let rests := ws.map fun w => size * w % total
  let left := size - floors.foldl (· + ·) 0
  let order := ((List.range ws.length).mergeSort fun i j =>
    decide (rests[i]! > rests[j]! ∨ (rests[i]! == rests[j]! ∧ i ≤ j))).take left
  (List.range ws.length).map fun i => floors[i]! + (if order.contains i then 1 else 0)

def allocation (x q : Dim × Rat) (ratios : List Nat) : Json :=
  if x.1 != q.1 then "refused"
  else if q.2 ≤ 0 then "out-of-domain"
  else
    let n := x.2 / q.2
    if n.den != 1 then "out-of-domain"
    else if ratios.foldl (· + ·) 0 == 0 then "division-by-zero"
    else
      let sign : Rat := if n < 0 then -1 else 1
      Json.arr ((largestRemainder n.num.natAbs ratios).map fun (s : Nat) => valJson x.1 (sign * ((s : Int) : Rat) * q.2)).toArray

mutual
/-- An argument's value: a text `amount symbol`; `{of, in}`, that quantity in another unit (the same value);
`{digits, exponent, unit}`, built; `{op, args, n}`, an expression. -/
partial def value (us : Units) (a : Json) : Except String (Dim × Rat) := do
  match a with
  | .str t =>
    let (amount, sym) := match t.splitOn " " with
      | [x] => (x, "")
      | x :: rest => (x, " ".intercalate rest)
      | [] => ("", "")
    let (d, f) ← unitOf us sym
    let some v := parseRat amount | throw s!"not an amount: {amount}"
    pure (d, v * f)
  | j =>
    if (str? j "op").isSome then
      let out ← evaluate us (Json.mkObj []) j
      let some dt := str? out "dimension" | throw s!"an expression without a value: {out.compress}"
      let some v := (str? out "value").bind parseRat | throw "a malformed value"
      pure (Dim.parse dt, v)
    else if let some t := str? j "of" then
      -- a writing exists only where the amount in that unit is a decimal
      let (d, v) ← value us (.str t)
      let some f := (str? j "in").bind parseRat | throw "no unit factor"
      if !isDecimal (v / f) then throw s!"no writing: {t} has no decimal amount in units of {(str? j "in").getD ""}"
      pure (d, v)
    else
      let some u := str? j "unit" | throw s!"a malformed argument: {j.compress}"
      let some ds := str? j "digits" | throw "no digits"
      let .ok e := j.getObjValAs? Int "exponent" | throw "no exponent"
      let (d, f) ← unitOf us u
      -- zero is zero at every exponent: no power of ten is computed for it
      if ds.toInt! == 0 then return (d, 0)
      pure (d, (ds.toInt! : Rat) * pow10 e * f)

/-- The outcome of a case under a profile's choices. -/
partial def evaluate (us : Units) (choices : Json) (c : Json) : Except String Json := do
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let xs ← args.toList.mapM (value us)
  let some x := xs[0]? | throw "no argument"
  let y := xs[1]?.getD ([], 0)
  let u := str? c "unit"
  let mode := (str? c "mode").getD "half-even"
  let scale := (c.getObjValAs? Nat "scale").toOption.getD 0
  match op with
  | "sum" => pure (if x.1 == y.1 then valJson x.1 (x.2 + y.2) else "refused")
  | "subtract" => pure (if x.1 == y.1 then valJson x.1 (x.2 - y.2) else "refused")
  | "multiply" => pure (valJson (Dim.mul x.1 y.1) (x.2 * y.2))
  | "divide" =>
    if y.2 == 0 then return "division-by-zero"
    let (d, v) := (Dim.mul x.1 y.1 (-1), x.2 / y.2)
    match u with | some u => converted us d v u | none => pure (quotient choices d v)
  | "pow" =>
    let .ok n := c.getObjValAs? Int "n" | throw "no n"
    if x.2 == 0 && n < 0 then return "division-by-zero"
    let (d, v) := (Dim.pow x.1 n, ratPow x.2 n)
    match u with
    | some u => converted us d v u
    | none => pure (if n < 0 then quotient choices d v else valJson d v)
  | "divideRounded" =>
    if y.2 == 0 then return "division-by-zero"
    roundedIn us (Dim.mul x.1 y.1 (-1)) (x.2 / y.2) (u.getD "") scale mode
  | "convert" => converted us x.1 x.2 (u.getD "")
  | "convertRounded" => roundedIn us x.1 x.2 (u.getD "") scale mode
  | "compare" => pure (if x.1 != y.1 then "refused" else
      toJson (if x.2 > y.2 then (1 : Int) else if x.2 < y.2 then -1 else 0))
  | "min" => pure (if x.1 != y.1 then "refused" else valJson x.1 (if x.2 ≤ y.2 then x.2 else y.2))
  | "max" => pure (if x.1 != y.1 then "refused" else valJson x.1 (if x.2 ≥ y.2 then x.2 else y.2))
  | "ratio" =>
    if x.1 != y.1 then return "refused"
    if y.2 == 0 then return "division-by-zero"
    let r := x.2 / y.2
    pure (if isDecimal r then valJson [] r else "non-terminating")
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

end Spec
