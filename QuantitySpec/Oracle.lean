import Lean.Data.Json
import Std.Data.HashMap
import QuantitySpec.Reals

/-!
# The oracle: layers 1–3 of the specification, on values

A value is a dimension (exponents by base dimension, sorted, no zeros) and an exact rational in the base unit.
`evaluateCase` gives the outcome the specification assigns to a case, in full or at a level: a value, a reason (the
order of `reasons`), a sign, shares, a boolean, a date, a text or a sequence's outcomes. Nothing here depends on any library or representation, and nothing is random.
-/

open Lean

namespace Spec

/-- Exponents by base dimension, rational (`s^-5/2`, capability rational-exponents): sorted by name, without zeros. -/
abbrev Dim := List (String × Rat)

def Dim.norm (d : List (String × Rat)) : Dim :=
  let merged := d.foldl (fun (acc : List (String × Rat)) (k, v) =>
    match acc.find? (·.1 == k) with
    | some _ => acc.map fun (k', v') => if k' == k then (k', v' + v) else (k', v')
    | none => acc ++ [(k, v)]) []
  (merged.filter (·.2 != 0)).mergeSort (fun a b => decide (a.1 ≤ b.1))

def Dim.mul (a b : Dim) (s : Rat := 1) : Dim := Dim.norm (a ++ b.map fun (k, v) => (k, s * v))

def Dim.pow (a : Dim) (n : Rat) : Dim := Dim.norm (a.map fun (k, v) => (k, v * n))

def Dim.text (d : Dim) : String :=
  if d.isEmpty then "1" else "·".intercalate (d.map fun (k, v) => if v == 1 then k else s!"{k}^{Reals.ratText v}")

def Dim.parse (t : String) : Dim :=
  if t == "1" then [] else Dim.norm ((t.splitOn "·").map fun part =>
    match part.splitOn "^" with
    | [k, e] => (k, match e.splitOn "/" with
      | [p, q] => (p.toInt! : Rat) / (q.toInt! : Rat)
      | _ => (e.toInt! : Rat))
    | _ => (part, 1))

/-- `10^e` as a rational, for any integer `e`. -/
def pow10 (e : Int) : Rat :=
  if e ≥ 0 then (((10 : Int) ^ e.toNat : Int) : Rat) else 1 / (((10 : Int) ^ (-e).toNat : Int) : Rat)

/-- A rational to a natural power, by squaring: about log₂ n products (a unit raised to 2^40 is one product of 1). -/
def ratPowNat (x : Rat) (n : Nat) : Rat := Id.run do
  if n == 0 || x == 1 then return 1
  if x == 0 then return 0
  if x == -1 then return (if n % 2 == 0 then 1 else -1)
  let mut acc : Rat := 1
  let mut b := x
  let mut k := n
  while k > 0 do
    if k % 2 == 1 then acc := acc * b
    k := k / 2
    if k > 0 then b := b * b
  return acc

/-- A rational to an integer power (`0` to a negative power is `0`: callers refuse it first). -/
def ratPow (x : Rat) : Int → Rat
  | .ofNat n => ratPowNat x n
  | .negSucc n => 1 / ratPowNat x (n + 1)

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

/-- `x` rounded to an integer by a mode. `unnecessary` asks for no rounding (D79): it rounds toward zero here, and a
caller refuses it `inexact` where that changed the value (`evaluate` by the floor and the ceiling, the writer by its
amount). -/
def roundMode (x : Rat) (mode : String) : Int :=
  let fl := floorRat x
  if x == (fl : Rat) then fl else
  let ce := fl + 1
  match mode with
  | "floor" => fl
  | "unnecessary" => if x > 0 then fl else ce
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

open Reals in
/-- The vocabulary with what the capabilities add: kinds of quantity (`kinds`), the origin of a point unit in its base
unit (`affine-points`), units with a factor in ℚ(π) (`symbolic-factors`), level units with their reference and
gains (`logarithmic-units`), currencies' minor units (`currencies`). -/
structure Voc where
  units : Units
  kinds : Std.HashMap String String := {}
  origins : Std.HashMap String Rat := {}
  /-- A point unit's lowest point, in its base unit, where its scale declares one (D52: 0 K for temperatures). -/
  lowests : Std.HashMap String Rat := {}
  symbolic : Std.HashMap String (Dim × Sym) := {}
  levelUnits : Std.HashMap String (String × Dim × Rat) := {}
  gains : List String := ["dB", "B", "Np"]
  minors : Std.HashMap String Nat := {}
  /-- Calendar units (spec/vocabulary/calendar.json): each its own dimension, not a multiple of the second. -/
  calendar : List String := []
  /-- The symbols that write the units of spec/vocabulary/si.json, in declaration order: each unit's first symbol
  (D62), with its dimension and factor. Compact writing (TW22) and composition (TW23) choose among them. -/
  names : List (String × Dim × Rat) := []
  /-- The reader of `read` cases (QuantitySpec/Read.lean, D66), given the codecs: set by the generator. -/
  reader : Json → Except String Json := fun _ => .error "malformed: no reader"
  /-- The writer of `encode` cases (QuantitySpec/Write.lean, TW1 to TW25), given the codecs: set by the generator. -/
  encoder : Json → Except String Json := fun _ => .error "malformed: no writer"
  /-- The codecs `read` and `encode` cases name (spec/codecs.json): set by the generator. -/
  codecs : Json := Json.null
  /-- The merge of codecs (`merge` with `codecs`, D68, QuantitySpec/Write.lean): set by the generator. -/
  merger : Json → Except String Json := fun _ => .error "malformed: no codec merge"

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

def str? (j : Json) (k : String) : Option String := (j.getObjValAs? String k).toOption

/-- `k` when `f = 10^k`. -/
def powerOfTen? (f : Rat) : Option Int :=
  let isPow (n : Nat) : Option Nat := Id.run do
    let mut m := n
    let mut k := 0
    while m > 1 && m % 10 == 0 do
      m := m / 10
      k := k + 1
    return if m == 1 then some k else none
  if f.num == 1 then (isPow f.den).map fun k => -(k : Int)
  else if f.den == 1 && f.num > 0 then (isPow f.num.toNat).map (fun k => (k : Int))
  else none

/-- The symbols that write a vocabulary's units (`Voc.names`): in declaration order, the first symbol of each unit. -/
def namesOf (voc : Json) : Except String (List (String × Dim × Rat)) := do
  let mut seen : List (Dim × Rat) := []
  let mut out : List (String × Dim × Rat) := []
  for e in ← (← voc.getObjVal? "vocabulary").getArr? do
    let dimText ← (← e.getObjVal? "dimension").getStr?
    let dim := Dim.parse dimText
    let mut named : List (String × Rat) := if dim == [(dimText, 1)] then [(dimText, 1)] else []
    for u in ← (← e.getObjVal? "units").getArr? do
      let pair ← u.getArr?
      let sym ← pair[0]!.getStr?
      let f ← match pair[1]! with
        | .str t => match parseRat t with | some r => pure r | none => throw s!"factor {t}"
        | j => do let k ← j.getInt?; pure (pow10 k)
      named := named ++ [(sym, f)]
    for (sym, f) in named do
      if seen.contains (dim, f) then continue
      seen := seen ++ [(dim, f)]
      out := out ++ [(sym, dim, f)]
  pure out

/-- A field read strictly, of any type: absent is `none`; present and not of its type is `malformed`, never a default
(the rule no-silent-default forbids reading a field with a fallback). The caller applies a default the specification
states, on `none` only. -/
def field? {α} [FromJson α] (j : Json) (k : String) : Except String (Option α) :=
  match j.getObjVal? k with
  | .error _ => pure none
  | .ok v => match fromJson? v with
    | .ok (a : α) => pure (some a)
    | .error _ => throw s!"malformed: {k} is not of its type: {v.compress}"

/-- A natural-number field, read strictly (`field?`). -/
def natField? (j : Json) (k : String) : Except String (Option Nat) := field? j k

/-- The largest integer every JSON reader holds exactly (binary64): 2^53 − 1. -/
def maxSafe : Nat := 2 ^ 53 - 1

/-- A rounding's scale: the decimals kept, a natural number (another number is out of the domain before this reads it,
evaluateCase); `0` only where the operation rounds nothing. -/
def scaleOf (c : Json) : Except String Nat := do
  match c.getObjVal? "scale" with
  | .ok (.str t) =>
    -- a whole number past 2^53 − 1 is written as its decimal text, and only such a number (one writing per value)
    let some s := (if t.all Char.isDigit && !t.isEmpty then t.toNat? else none) | throw s!"malformed: scale {t}"
    if s ≤ maxSafe then throw s!"malformed: scale {t} is a safe integer, written as a number"
    pure s
  | .ok _ =>
    let some s ← natField? c "scale" | throw "malformed: scale"
    if s > maxSafe then throw s!"malformed: scale {s} past 2^53 − 1, a JSON number no reader holds exactly"
    pure s
  | .error _ =>
    let op := (str? c "op").getD ""
    -- a step named by its quantum instead (D84): the scale is not read
    if op.endsWith "Rounded" && (c.getObjVal? "quantum").toOption.isNone then throw s!"malformed: {op} with no scale"
    else pure 0

/-- The vocabulary and the capability files (spec/vocabulary): kinds, points, angles, levels, currencies. -/
def vocOf (voc kinds points angles levels currencies calendar : Json) : Except String Voc := do
  let mut us ← unitsOf voc
  let mut ks : Std.HashMap String String := {}
  if let .ok (.obj kv) := kinds.getObjVal? "kinds" then
    for (k, v) in kv.toList do
      for sy in ← v.getArr? do ks := ks.insert (← sy.getStr?) k
  let mut os : Std.HashMap String Rat := {}
  let mut lw : Std.HashMap String Rat := {}
  if let .ok (.obj kv) := points.getObjVal? "points" then
    for (sym, e) in kv.toList do
      let d := Dim.parse ((str? e "dimension").getD "1")
      let some f := ((str? e "factor").getD "1") |> parseRat | throw s!"factor of {sym}"
      let some o := (str? e "origin").bind parseRat | throw s!"origin of {sym}"
      us := us.insert sym (d, f)
      os := os.insert sym o
      if let some l := str? e "lowest" then
        let some l := parseRat l | throw s!"lowest of {sym}"
        lw := lw.insert sym l
  let mut sy : Std.HashMap String (Dim × Reals.Sym) := {}
  if let .ok (.obj kv) := angles.getObjVal? "units" then
    for (sym, e) in kv.toList do
      let d := Dim.parse ((str? e "dimension").getD "1")
      let ft := (str? e "factor").getD "1"
      match parseRat ft with
      | some f => us := us.insert sym (d, f)
      | none =>
        let some f := Reals.Sym.parse ft parseRat | throw s!"factor of {sym}"
        sy := sy.insert sym (d, f)
  let mut ls : Std.HashMap String (String × Dim × Rat) := {}
  if let .ok (.obj kv) := levels.getObjVal? "levels" then
    for (sym, e) in kv.toList do
      let ref := (str? e "reference").getD ""
      let (amount, rsym) := match ref.splitOn " " with | [a, b] => (a, b) | _ => (ref, "")
      let some (d, f) := us.get? rsym | throw s!"reference of {sym}"
      let some a := parseRat amount | throw s!"reference of {sym}"
      ls := ls.insert sym ((str? e "kind").getD "power", d, a * f)
  let mut ms : Std.HashMap String Nat := {}
  if let .ok (.obj kv) := currencies.getObjVal? "currencies" then
    for (code, e) in kv.toList do
      us := us.insert code ([(code, 1)], 1)
      -- ISO 4217: two minor digits unless the vocabulary states others
      ms := ms.insert code ((← natField? e "minor").getD 2)
  -- calendar units: each its own dimension, not a multiple of the second
  let mut cal : List String := []
  if let .ok (.obj kv) := calendar.getObjVal? "units" then
    for (sym, e) in kv.toList do
      us := us.insert sym ([((str? e "dimension").getD sym, 1)], 1)
      cal := cal ++ [sym]
  let ns ← namesOf voc
  pure { units := us, kinds := ks, origins := os, lowests := lw, symbolic := sy, levelUnits := ls, minors := ms, calendar := cal, names := ns }

/-- One symbol, or a symbol to an integer power (`m^3`, `s^-2`). -/
def symbolOf (us : Units) (t : String) : Except String (Dim × Rat) :=
  match t.splitOn "^" with
  | [n, e] => do
    let some (d, f) := us.get? n | throw s!"unknown unit {n}"
    let some k := e.toInt? | throw s!"unknown unit {t}"
    pure (Dim.pow d k, ratPow f k)
  | _ => match us.get? t with | some x => pure x | none => throw s!"unknown unit {t}"

/-- A product of symbols with a centred dot (`m·kg·s^-2`, NIST SP 811 6.1.5); a symbol of the vocabulary first
(`N·m`). -/
def productOf (us : Units) (t : String) : Except String (Dim × Rat) := do
  if let some x := us.get? t then return x
  let mut d : Dim := []
  let mut f : Rat := 1
  -- multiplication by a half-high dot or a space (SI Brochure 5.2)
  for part in (t.splitOn "·").flatMap (·.splitOn " ") do
    if part.isEmpty then throw s!"unknown unit {t}"
    let (pd, pf) ← symbolOf us part
    d := Dim.mul d pd
    f := f * pf
  pure (d, f)

/-- A unit: a product, over at most one solidus a product, parenthesised when it has more than one symbol
(`m·kg/(s^3·A)`); the solidus never repeated (`m/s/s` malformed, NIST SP 811 6.1.6). -/
def unitOf (us : Units) (u : String) : Except String (Dim × Rat) :=
  match u.splitOn "/" with
  | [n, d] => do
    if n.isEmpty || d.isEmpty then throw s!"unknown unit {u}"
    let d ← if d.startsWith "(" && d.endsWith ")" then pure ((d.drop 1).dropEnd 1).toString
      else if d.contains '·' || d.contains ' ' then throw s!"unknown unit {u}: a product after a solidus needs parentheses"
      else pure d
    let (nd, nf) ← productOf us n
    let (dd, df) ← productOf us d
    pure (Dim.mul nd dd (-1), nf / df)
  | [_] => productOf us u
  | _ => throw s!"unknown unit {u}: the solidus repeated"

def valJson (d : Dim) (v : Rat) : Json := Json.mkObj [("dimension", d.text), ("value", ratText v)]

def pointJson (d : Dim) (v : Rat) : Json := Json.mkObj [("dimension", d.text), ("point", true), ("value", ratText v)]

/-- Levels whose bound is each implementation's own (`bounded-range`: out-of-range beyond the magnitudes it holds):
no outcome per case, so not in `levels`; the limit cases accept a value or out-of-range from every implementation, and
no profile declares them. -/
def parametricLevels : List String := ["bounded-range"]

/-- The levels: a declared partial support, never the theory's answer (spec/capabilities.json). -/
def levels : List String :=
  ["decimal-amounts", "decimal-in-base", "dimensions-only", "linear-only", "rational-only", "integer-exponents",
   "no-calendar", "no-logarithmic", "no-state", "no-complex"]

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

/-- An allocation by the largest remainder. All-zero weights and zero parts are parameters: out-of-domain (the order of
reasons is `reasons`). -/
def allocation (x q : Dim × Rat) (ratios : List Nat) (bad : Bool := false) : Json :=
  if x.1 != q.1 then "refused"
  else if bad || q.2 ≤ 0 then "out-of-domain"
  else if ratios.foldl (· + ·) 0 == 0 then "out-of-domain"
  else
    let n := x.2 / q.2
    if n.den != 1 then "out-of-domain"
    else
      let sign : Rat := if n < 0 then -1 else 1
      Json.arr ((largestRemainder n.num.natAbs ratios).map fun (s : Nat) => valJson x.1 (sign * ((s : Int) : Rat) * q.2)).toArray

/-- The rounding modes; a rounding with no mode, or another, is malformed. -/
def modes : List String := ["ceil", "floor", "to-zero", "from-zero", "half-ceil", "half-floor", "half-to-zero",
  "half-from-zero", "half-even", "half-odd", "unnecessary"]

def roundingOps : List String := ["round", "convertRounded", "divideRounded", "ratioRounded", "prorate", "roundMinor",
  "levelRounded", "levelSumRounded", "levelDifferenceRounded", "levelMeanRounded"]

/-- A division of `a` by `b ≠ 0` into a whole quotient and a remainder, by a convention (Boute 1992, ACM TOPLAS 14(2);
Knuth, TAOCP 1.2.4): `a = q·b + r`, truncated (`q` toward zero, `r` the sign of `a`), floored (`q = ⌊a/b⌋`, `r` the sign of
`b`: Knuth's `a mod b`) or Euclidean (`0 ≤ r < |b|`). -/
def divMod (convention : String) (a b : Rat) : Int × Rat :=
  let t := a / b
  let q : Int := match convention with
    | "truncated" => if t ≥ 0 then floorRat t else -(floorRat (-t))
    | "euclidean" => if b > 0 then floorRat t else -(floorRat (-t))
    | _ => floorRat t
  (q, a - (q : Rat) * b)

def rmin (a b : Rat) : Rat := if a ≤ b then a else b
def rmax (a b : Rat) : Rat := if a ≥ b then a else b

def conventions : List String := ["truncated", "floored", "euclidean"]

/-- A scalar given as a JSON number, or as a decimal text: `none` for `NaN` and the infinities (no rational), the
decimal's value otherwise. A host's binary number means its shortest decimal (D53), which is the number's own writing. -/
def scalarOf (j : Json) : Except String (Option Rat) :=
  match j with
  | .num n => pure (some ((n.mantissa : Rat) / ((10 : Rat) ^ n.exponent)))
  | .str t => if ["NaN", "Infinity", "-Infinity"].contains t then pure none else
    match parseRat t with | some r => pure (some r) | none => throw s!"malformed: {t} is no scalar"
  | _ => throw "malformed: a scalar is a number or a text"

/-- The unit symbol an argument is written in, when it is written with one. -/
partial def symbolWritten (a : Json) : Option String :=
  match a with
  | .str t => match t.splitOn " " with | _ :: rest => if rest.isEmpty then none else some (" ".intercalate rest) | [] => none
  | j => match str? j "of", str? j "value" with
    | some t, _ => symbolWritten (.str t)
    | none, some t => symbolWritten (.str t)
    | none, none => if (str? j "op").isSome then none else str? j "unit"

def contains (s sub : String) : Bool := (s.splitOn sub).length > 1

/-- A unit text's kind (VIM 1.2): declared (`{value, kind}`), named by its symbol (spec/vocabulary/kinds.json), or,
for a unit written as a ratio of one dimension (`m/m`, `µm/m`), that dimension's ratio (SI Brochure, Table 4: angle
is not the same kind as other length ratios); none otherwise, compatible with every kind of its dimension. An
argument's kind: declared (`{value, kind}`), else its unit text's. -/
def textKind (voc : Voc) (s : String) : Option String :=
  match voc.kinds.get? s with
  | some k => some k
  | none => match s.splitOn "/" with
    | [n, d] => match unitOf voc.units n, unitOf voc.units d with
      | .ok (nd, _), .ok (dd, _) => if nd == dd && !nd.isEmpty then some s!"ratio of {nd.text}" else none
      | _, _ => none
    | _ => none

def kindOf (voc : Voc) (a : Json) : Option String :=
  match str? a "kind" with
  | some k => some k
  | none => (symbolWritten a).bind (textKind voc)

/-- D88: a text a value of kind `kind` (none: no kind) may be written in when a unit is named for it: one naming its
kind, or naming none; never one naming another kind. -/
def admitted (voc : Voc) (kind : Option String) (t : String) : Bool :=
  match textKind voc t with
  | some k => kind == some k
  | none => true

/-- Whether an argument, or one inside an expression, is written in a symbol satisfying `p`. -/
partial def mentions (p : String → Bool) (a : Json) : Bool :=
  match a with
  | .arr xs => xs.any (mentions p)
  | .str _ => ((symbolWritten a).map p).getD false
  | j => if (str? j "op").isSome then mentions p (j.getObjValD "args") else ((symbolWritten j).map p).getD false

/-! ## The calendar: proleptic Gregorian, days counted from 1970-01-01 (H. Hinnant's algorithms), as spec/vocabulary/calendar.json states it -/

def isLeap (y : Int) : Bool := y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)

def daysIn (y : Int) (m : Nat) : Nat :=
  match m with | 2 => if isLeap y then 29 else 28 | 4 | 6 | 9 | 11 => 30 | _ => 31

def daysFromCivil (y : Int) (m d : Nat) : Int :=
  let y := if m ≤ 2 then y - 1 else y
  let era := y / 400
  let yoe := y - era * 400
  let mp : Int := if m > 2 then (m : Int) - 3 else (m : Int) + 9
  let doy := (153 * mp + 2) / 5 + (d : Int) - 1
  let doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468

def civilFromDays (z : Int) : Int × Nat × Nat :=
  let z := z + 719468
  let era := z / 146097
  let doe := z - era * 146097
  let yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y := yoe + era * 400
  let doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp := (5 * doy + 2) / 153
  let d := doy - (153 * mp + 2) / 5 + 1
  let m := if mp < 10 then mp + 3 else mp - 9
  (if m ≤ 2 then y + 1 else y, m.toNat, d.toNat)

/-- `YYYY-MM-DD`, a valid date. -/
def dateOf (t : String) : Option (Int × Nat × Nat) := do
  let [y, m, d] := t.splitOn "-" | none
  if y.length != 4 || m.length != 2 || d.length != 2 then none
  let y ← y.toNat?
  let m ← m.toNat?
  let d ← d.toNat?
  if m < 1 || m > 12 || d < 1 || d > daysIn y m then none
  pure (y, m, d)

def pad (n : Nat) (w : Nat) : String := let t := toString n; "".pushn '0' (w - t.length) ++ t

def dateText (days : Int) : String :=
  let (y, m, d) := civilFromDays days
  s!"{pad y.toNat 4}-{pad m 2}-{pad d 2}"

def dateJson (secs : Rat) : Json :=
  if (secs / 86400).den == 1 then Json.mkObj [("date", dateText (secs / 86400).num)] else pointJson [("s", 1)] secs

/-! ## Writing a value (capability presentation) -/

/-- A decimal's plain text (`2.703`, `-0.5`, `33`), when it has one. -/
def decimalText (x : Rat) : Option String := do
  if !isDecimal x then none
  let mut s : Nat := 0
  let mut v := x
  for _ in [0:x.den.log2 * 2 + 2] do
    if v.den == 1 then break
    v := v * 10
    s := s + 1
  let neg := v.num < 0
  let digits := toString v.num.natAbs
  let digits := "".pushn '0' (s + 1 - digits.length) ++ digits
  let body := if s == 0 then digits else
    (digits.take (digits.length - s)).toString ++ "." ++ (digits.drop (digits.length - s)).toString
  pure ((if neg then "-" else "") ++ body)

/-- Whether a factor is a power of ten. -/
def isPow10 (x : Rat) : Bool := Id.run do
  if x ≤ 0 then return false
  let y := if x.num == 1 then (x.den : Rat) else x
  if y.den != 1 then return false
  let mut n := y.num.natAbs
  while n % 10 == 0 && n > 1 do n := n / 10
  n == 1

/-- `⌊lg x⌋` for `x > 0`. -/
def floorLg (x : Rat) : Int := Id.run do
  let mut k : Int := (toString x.num.natAbs).length - (toString x.den).length
  if pow10 k > x then k := k - 1
  if pow10 (k + 1) ≤ x then k := k + 1
  return k

/-- The units of dimension `d` composed of symbols that write units (TW23), each factor with its plainest writing: a
power `a^i` (`2 ≤ i ≤ 3`) of a symbol of one base dimension, at a positive or a negative power (`km^2`, `GHz^2`, D70), or `a^i/b^k`, `a^i·b^j` (`1 ≤ i, |j| ≤ 3`), `a` a symbol
of a dimension (at the first power when of several base dimensions), `b` of one base dimension at a positive power,
another than `a`'s (`V/m`, `J/kg`, `mol/L`, `kW·m^3`; never `N/J`, `m/mL`, `kN^3/L`). The plainest: the fewest symbols
that are not coherent (`kW·m^3`, not `MW·L`), then the smallest `i + |j|`, then no prefix in the denominator (NIST SP
811 6.2.5: `MV/m`, not `V/µm`; `km/s`, not `m/ms`), then the most base units, then the first declared. Only writings `admit` admits compete (D88). -/
def compositions (voc : Voc) (d : Dim) (admit : String → Bool := fun _ => true) :
    List (Rat × (String × Int) × String) := Id.run do
  let isBase (x : String × Dim × Rat) : Bool := x.2.2 == 1 && x.2.1 == [(x.1, 1)]
  -- a symbol of one base dimension, at a positive power (`m`, `km`, `h`, `L`, `ha`, `mol`)
  let pure (e : Dim) : Bool := match e with | [(_, k)] => decide (k > 0) | _ => false
  let pw (k : Nat) := if k == 1 then "" else s!"^{k}"
  let less (x y : List Nat) : Bool := Id.run do
    for (p, q) in x.zip y do
      if p < q then return true
      if p > q then return false
    false
  -- by factor, the best score and writing
  let mut best : List (Rat × List Nat × (String × Int) × String) := []
  let mut cands : Array (Rat × List Nat × (String × Int) × String) := #[]
  let indexed := voc.names.zipIdx
  for ((a, da, fa), ia) in indexed do
    if da.isEmpty then continue
    let coA := if fa == 1 then 0 else 1
    let baseA := if isBase (a, da, fa) then 1 else 0
    for i in ((if pure da then [1, 2, 3] else [1]) : List Int) do
      if i ≥ 2 && pure da && Dim.pow da (i : Rat) == d then
        cands := cands.push (ratPow fa i, [coA, i.toNat, 0, 2 - baseA, ia, 0], (a, i), s!"{a}^{i}")
      -- D70: a symbol is one symbol whatever its dimension's sign (TW13): `GHz^2`, `Hz^3` (not `Gy/nm^2`)
      if i == 1 then
        if let [(_, k)] := da then
          if k < 0 then
            for i2 in ([2, 3] : List Int) do
              if Dim.pow da (i2 : Rat) == d then
                cands := cands.push (ratPow fa i2, [coA, i2.toNat, 0, 2 - baseA, ia, 0], (a, i2), s!"{a}^{i2}")
      -- D67: a negative power of a symbol of one base dimension whose factor is no power of ten (`h^-1`, `min^-2`;
      -- never `mm^-2`, `L^-1`), ranked as every composition (`min^-2`, not `Hz/h`)
      if pure da && !isPow10 fa && Dim.pow da (-(i : Rat)) == d then
        cands := cands.push (ratPow fa (-i), [coA, i.toNat, 0, 2 - baseA, ia, 0], (a, -i), s!"{a}^-{i}")
      -- what `a^i` leaves of `d` is one base dimension `x^e`, written by a symbol of `x` alone: only those are tried
      let rest := Dim.mul d (Dim.pow da (-(i : Rat)))
      let some (x, e) := (match rest with | [(x, e)] => some (x, e) | _ => none) | continue
      for ((b, db, fb), ib) in indexed do
        let [(y, k)] := db | continue
        if y != x then continue
        -- two symbols of one base dimension say nothing one alone could not (`m/mL`)
        if db == da || !pure db || (pure da && da.map (·.1) == db.map (·.1)) then continue
        for j in ([-3, -2, -1, 1, 2, 3] : List Int) do
          if k * (j : Rat) != e then continue
          let coB := if fb == 1 then 0 else 1
          let score := [coA + coB, i.toNat + j.natAbs, (if j < 0 then coB else 0),
            2 - baseA - (if isBase (b, db, fb) then 1 else 0), ia, ib + 1]
          let text := s!"{a}{pw i.toNat}" ++ (if j < 0 then s!"/{b}{pw j.natAbs}" else s!"·{b}{pw j.natAbs}")
          cands := cands.push (ratPow fa i * ratPow fb j, score, (a, i), text)
  for (f, score, num, text) in cands do
    -- D88: a writing naming a kind the value is not of does not compete
    if !admit text then continue
    match best.find? (·.1 == f) with
    | some (_, s', _) => if less score s' then best := best.map fun e => if e.1 == f then (f, score, num, text) else e
    | none => best := best ++ [(f, score, num, text)]
  best.map fun (f, _, num, t) => (f, num, t)

/-- D88: the texts a writer chooses among for a value of dimension `d`, by what it sees of its kind: those naming the
value's kind where the vocabulary writes the dimension in one (then `true`), else those naming no kind; every text
when blind to kinds. A value is never written in a text naming another kind. -/
def admitFor (voc : Voc) (d : Dim) (kind : Option String) : (String → Bool) × Bool :=
  let ofKind (t : String) : Bool := kind.isSome && textKind voc t == kind
  if kind.isSome && (voc.units.toList.any (fun (s, de, _) => de == d && ofKind s) ||
      !(compositions voc d ofKind).isEmpty) then
    (ofKind, true)
  else (fun t => (textKind voc t).isNone, false)

/-- The symbols a writer chooses among for a value of dimension `d`, `admit` admitting them (D88): those that write
units (`Voc.names`, D62), and, of a kind, every symbol of it, though another writes its unit (`Sv`, `Bq`), in the
specification's order of kinds (spec/vocabulary/kinds.json, by text). -/
def namesFor (voc : Voc) (admit : String → Bool) (ofKind : Bool) : List (String × Dim × Rat) :=
  let own := voc.names.filter fun (s, _, _) => admit s
  if !ofKind then own else
  let more := (voc.units.toList.filter fun (s, _, _) => admit s && !own.any (·.1 == s)).toArray.qsort (·.1 < ·.1)
  own ++ more.toList.map fun (s, de, f) => (s, de, f)

/-- A factor's power of ten: `k` with the factor `p/q × 10^k`, neither `p` nor `q` a multiple of ten (`km` 3, `mi`
`1609.344` −3). -/
def tenPart (f : Rat) : Int := Id.run do
  let mut n := f.num.natAbs
  let mut d := f.den
  let mut k : Int := 0
  for _ in [0:100000] do
    if n == 0 || n % 10 != 0 then break
    n := n / 10
    k := k + 1
  for _ in [0:100000] do
    if d % 10 != 0 then break
    d := d / 10
    k := k - 1
  k

/-- The largest power of ten a codec reads in a unit (TR20): its `maximumExponent`, or its vocabulary's own largest. -/
def unitBound (voc : Voc) (maxExp : Nat) : Nat :=
  voc.units.fold (fun m _ (_, f) => max m (tenPart f).natAbs) maxExp

/-- The unit TW22 writes a value of dimension `d` in, compact: among the units of the dimension whose factor is a power
of ten, the largest keeping the amount at least one, else the base unit, and for zero. The units are those of the
symbols that write them (`Voc.names`, D62). A dimension with none: the base unit's plainest composition (TW23,
`compositions`) takes one prefix, in its numerator, among the numerator's units (NIST SP 811 6.2.5), and the unit is
written by its own plainest composition, as any writer writes it (`10 MV/m`, `1 km/s`). The base unit is its symbol
where the vocabulary names it, else the dimension's normal form (TW23: a coherent unit is not composed). Only texts of the value's kind, or of none, are chosen (D88). The choice
depends on the value only (D12), and writes only symbols the vocabulary reads (TW21). Returns the factor and the unit
written. -/
def compactUnit (voc : Voc) (d : Dim) (kind : Option String) (v : Rat) (bound : Option Nat := none) : Rat × String :=
    Id.run do
  let (admit, ofKind) := admitFor voc d kind
  let own : List (Rat × String) := (namesFor voc admit ofKind).filterMap fun (sym, de, f) =>
    if de == d && (powerOfTen? f).isSome then some (f, sym) else none
  let comps := compositions voc d admit
  -- D88: the base unit of a kind no symbol names, by a writing of that kind (`N·m`); else its symbol or normal form
  let base := match own.find? (·.1 == 1) with
    | some (_, sym) => sym
    | none => match (if ofKind then comps.find? (·.1 == 1) else none) with
      | some (_, _, t) => t
      | none => if d.isEmpty then "" else d.text
  let cands : List (Rat × String) := Id.run do
    if !own.isEmpty || d.isEmpty then return own
    let some (_, (num, i), _) := comps.find? (·.1 == 1) | return []
    let some (_, dn, fn) := voc.names.find? (·.1 == num) | return []
    -- the numerator's units of a power of ten, each giving the composed unit a factor; written by its composition
    voc.names.filterMap fun (_, de, f) =>
      if de != dn || (powerOfTen? (f / fn)).isNone then none else
      let F := ratPow (f / fn) i
      (comps.find? (·.1 == F)).map fun (_, _, t) => (F, t)
  if v == 0 then return (1, base)
  let a := if v < 0 then -v else v
  let mut best : Option (Rat × String) := none
  -- only units the codec reads (TW21): within its bound on a unit's power of ten (TR20)
  let cands : List (Rat × String) := match bound with
    | some b => let m := unitBound voc b; cands.filter fun (p : Rat × String) => (tenPart p.1).natAbs ≤ m
    | none => cands
  for (f, sym) in cands do
    if a ≥ f && (best.all fun b => decide (b.1 < f)) then best := some (f, sym)
  -- the base unit when no unit keeps the amount at least one, or when it is the largest that does
  match best with
  | some (f, sym) => if f > 1 || (a < 1 && f < 1) then return (f, sym) else return (1, base)
  | none => return (1, base)

/-- A value written under a policy: `compact` (TW22, `compactUnit`), `as-given`, `left-operand` and `one-unit` (that
symbol; one naming another kind than the value's is `refused`, D88). An amount with no finite decimal is
`non-terminating`, but with `fractions` (TW24). -/
def writeText (voc : Voc) (kind : Option String) (policy : String) (sym : String) (v : Rat) : Except String Json := do
  let (d, f) ← unitOf voc.units sym
  -- D88: a unit named for the value is one of its kind or of none
  if policy != "compact" && !admitted voc kind sym then return "refused"
  let (num, unit) ← match policy with
    | "compact" => let (f', u) := compactUnit voc d kind v; pure (v / f', u)
    | "as-given" | "left-operand" | "one-unit" | "fractions" => pure (v / f, sym)
    | _ => throw s!"malformed: no writing policy {policy}"
  let text (t : String) := if unit.isEmpty then t else s!"{t} {unit}"
  match decimalText num with
  | some t => pure (Json.mkObj [("text", text t)])
  -- TW24: with fractions, an amount with no finite decimal is an improper fraction of integers, reduced
  | none => pure (if policy == "fractions" then Json.mkObj [("text", text (ratText num))] else "non-terminating")

/-! ## Logarithmic levels (capability logarithmic-units): levels in dB of a reference; gains in dB, B, Np -/

open Reals in
/-- A gain in decibels: dB as is, B × 10, Np × 20/ln 10 (1 Np = 20 lg e dB). -/
def gainDb (unit : String) (g : Rat) : Real :=
  match unit with
  | "dB" => Real.ofRat g
  | "B" => Real.ofRat (10 * g)
  | _ => if g == 0 then Real.ofRat 0 else Real.div (Real.ofRat (20 * g)) (Reals.ln 10)

open Reals in
def dbIn (unit : String) (db : Real) : Real :=
  match unit with
  | "dB" => db
  | "B" => Real.div db (Real.ofRat 10)
  | _ => Real.div (Real.mul db (Reals.ln 10)) (Real.ofRat 20)

open Reals in
/-- `lg r` for a positive real. -/
def lgR (r : Real) : Real :=
  match r.exact with
  | some x => Reals.lg x
  | none => ⟨none, fun k => do
      let b ← r.bounds (k + 3)
      if b.lo ≤ 0 then none
      Iv.div ⟨(lnIv b.lo (k + 3)).lo, (lnIv b.hi (k + 3)).hi⟩ (lnIv 10 (k + 3))⟩

def levelJson (l : Rat) (unit : String) : Json := Json.mkObj [("level", ratText l), ("unit", unit)]

/-- A real outcome: exact, or rounded when the operation asks for it, else irrational. -/
def realOut (r : Reals.Real) (rounded : Bool) (scale : Nat) (mode : String) (out : Rat → Json) : Except String Json := do
  if rounded then
    let n ← Reals.round r scale roundMode mode
    pure (out ((n : Rat) * pow10 (-(scale : Int))))
  else match r.exact with
    | some x => pure (out x)
    | none => pure "irrational"

/-- A value read in a unit: a point below its scale's lowest point is no point of the scale (D52), `out-of-domain`. -/
def pointIn (voc : Voc) (sym : String) (x : Dim × Rat) : Except String (Dim × Rat) :=
  match voc.lowests.get? sym with
  | some l => if x.2 < l then throw "reason:out-of-domain" else pure x
  | none => pure x

/-- The operations of one kind (VIM 1.2): two kinds are refused, and an outcome of quantities keeps the kind. -/
def kindKeeping : List String := ["sum", "subtract", "compare", "min", "max", "ratio", "round", "allocate", "sumAll",
  "ratioRounded", "remainder", "divideAndRemainder", "isLessThan", "isLessThanOrEqualTo", "isGreaterThan",
  "isGreaterThanOrEqualTo", "clamp", "between", "equalsWithin", "isMultipleOf"]

mutual
/-- An argument's value: a text `amount symbol`, or a date `YYYY-MM-DD` (a point, in seconds); `{of, in}`, that
quantity in another unit (the same value); `{digits, exponent, unit}`, built; `{op, args, n}`, an expression, whose
reason, when it has no value, is the whole case's (thrown as `reason:<r>`). A point unit's value is its coordinate in
the base unit: factor × amount + origin. -/
partial def value (voc : Voc) (level : Option String) (a : Json) : Except String (Dim × Rat) := do
  let us := voc.units
  match a with
  | .str t =>
    if let some (y, m, d) := dateOf t then return ([("s", 1)], (daysFromCivil y m d : Rat) * 86400)
    let (amount, sym) := match t.splitOn " " with
      | [x] => (x, "")
      | x :: rest => (x, " ".intercalate rest)
      | [] => ("", "")
    let (d, f) ← unitOf us sym
    let some v := parseRat amount | throw s!"not an amount: {amount}"
    pointIn voc sym (d, v * f + (voc.origins.get? sym).getD 0)
  | j =>
    if (str? j "op").isSome then
      let out ← evaluate voc level j
      if let some r := out.getStr?.toOption then throw s!"reason:{r}"
      let some dt := str? out "dimension" | throw s!"an expression without a value: {out.compress}"
      let some v := (str? out "value").bind parseRat | throw s!"a value outside ℚ: {out.compress}"
      pure (Dim.parse dt, v)
    else if let some t := str? j "value" then
      -- a value with a declared kind (VIM 1.2): its value is the text's
      value voc level (.str t)
    else if let some t := str? j "of" then
      -- a writing exists only where the amount in that unit is a decimal
      let (d, v) ← value voc level (.str t)
      let some f := (str? j "in").bind parseRat | throw "no unit factor"
      if !isDecimal (v / f) then throw s!"no writing: {t} has no decimal amount in units of {(str? j "in").getD ""}"
      pure (d, v)
    else
      let some u := str? j "unit" | throw s!"a malformed argument: {j.compress}"
      let some ds := str? j "digits" | throw "no digits"
      let .ok e := j.getObjValAs? Int "exponent" | throw "no exponent"
      let (d, f) ← unitOf us u
      -- zero is zero at every exponent: no power of ten is computed for it
      if ds.toInt! == 0 then return ← pointIn voc u (d, (voc.origins.get? u).getD 0)
      pointIn voc u (d, (ds.toInt! : Rat) * pow10 e * f + (voc.origins.get? u).getD 0)

/-- An argument's value in ℚ(π). -/
partial def valueSym (voc : Voc) (level : Option String) (a : Json) : Except String (Dim × Reals.Sym) := do
  match a with
  | .str t =>
    let (amount, sym) := match t.splitOn " " with
      | [x] => (x, "")
      | x :: rest => (x, " ".intercalate rest)
      | [] => ("", "")
    let some v := Reals.Sym.parse amount parseRat | throw s!"not an amount: {amount}"
    let (d, f) ← unitSym voc sym
    pure (d, v.mul f)
  | j =>
    if (str? j "op").isSome then
      let out ← evaluate voc level j
      if let some r := out.getStr?.toOption then throw s!"reason:{r}"
      let some dt := str? out "dimension" | throw s!"an expression without a value: {out.compress}"
      let some v := (str? out "value").bind (Reals.Sym.parse · parseRat) | throw "a malformed value"
      pure (Dim.parse dt, v)
    else
      let (d, v) ← value voc level j
      pure (d, Reals.Sym.ofRat v)

partial def unitSym (voc : Voc) (u : String) : Except String (Dim × Reals.Sym) :=
  match voc.symbolic.get? u with
  | some x => pure x
  | none => do let (d, f) ← unitOf voc.units u; pure (d, Reals.Sym.ofRat f)

/-- The outcome of a case: the theory's, or with `level`, the outcome at that declared partial support; written
under the case's `write` policy when it has one. -/
partial def evaluate (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  -- `unnecessary` (D79): the outcome when rounding down and up agree, the value then needing no rounding; else `inexact`
  let out ← if str? c "mode" == some "unnecessary" && roundingOps.contains ((str? c "op").getD "") then do
      let down ← evaluateCore voc level (c.setObjVal! "mode" "floor")
      let up ← evaluateCore voc level (c.setObjVal! "mode" "ceil")
      pure (if down == up || down.getStr?.isOk then down else Json.str "inexact")
    else evaluateCore voc level c
  let some policy := str? c "write" | return out
  let some dt := str? out "dimension" | return out
  let some v := (str? out "value").bind parseRat | return out
  let args := (c.getObjValD "args").getArr?.toOption.getD #[]
  let sym := match policy with
    | "left-operand" => (args[0]?.bind symbolWritten).getD ""
    | _ => (str? c "unit").getD ""
  -- a value is written only in a unit of its own dimension
  let (ud, _) ← unitOf voc.units sym
  if ud.text != dt then return "refused"
  -- its kind (D87): the one its operands share where the operation keeps it, else none (a product, a quotient)
  let op := (str? c "op").getD ""
  let kind := if kindKeeping.contains op then (args.toList.filterMap (kindOf voc)).head? else none
  writeText voc kind policy sym v

partial def evaluateCore (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let us := voc.units
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let u := str? c "unit"
  if roundingOps.contains op then
    match str? c "mode" with
    | none => throw "malformed: a rounding with no mode"
    | some m => if !modes.contains m then throw s!"malformed: no rounding mode {m}"
  let mode := (str? c "mode").getD ""
  let scale ← scaleOf c
  let syms := args.toList.map symbolWritten
  let text := (Json.arr args).compress ++ (u.getD "")
  -- the capabilities a case uses, and the levels that do not support them
  let usesSym := contains text "π" || mentions (fun sym => voc.symbolic.contains sym) (Json.arr args)
    || (u.map voc.symbolic.contains).getD false
  let isLevelSym (s : Option String) := match s with
    | some s => voc.levelUnits.contains s || voc.gains.contains s | none => false
  let usesLog := op.startsWith "level" || syms.any isLevelSym || (u.map (fun x => isLevelSym (some x))).getD false
  let isDate (a : Json) := match a with | .str t => (dateOf t).isSome | _ => false
  let usesCal := op == "plusMonths" || args.any isDate || syms.any (fun s => match s with | some s => voc.calendar.contains s | none => false)
  if usesSym && level == some "rational-only" then return "unsupported"
  if usesLog && (level == some "linear-only" || level == some "no-logarithmic") then return "unsupported"
  if usesCal && level == some "no-calendar" then return "unsupported"
  -- a point unit, among the arguments or as the unit asked, at a level with no points
  let pointUnit := (syms.any fun s => match s with | some s => voc.origins.contains s | none => false) ||
    (u.map voc.origins.contains).getD false
  if pointUnit && level == some "linear-only" then return "unsupported"
  -- a rounding's step named by its quantum (D84): the multiple of the quantum the mode chooses, of the exact result
  if let some qj := (c.getObjVal? "quantum").toOption then
    if !["convertRounded", "divideRounded", "ratioRounded"].contains op then
      throw s!"malformed: {op} takes no quantum field"
    if (c.getObjVal? "scale").isOk then throw "malformed: a rounding with a scale and a quantum"
    if pointUnit then throw "malformed: a quantum rounds quantities; a point rounds its coordinate to a scale"
    let q ← value voc level qj
    -- the reasons in the order of the scale's (D55): a dimension refused, then a step outside the domain, then the
    -- exact operation's own (a zero divisor)
    let vs ← match args.toList.mapM (value voc level) with
      | .ok vs => pure vs
      | .error e => if e.startsWith "reason:" then return Json.str (e.drop 7).toString else throw e
    let some x := vs[0]? | throw "no argument"
    let y := vs[1]?.getD ([], 1)
    if op == "ratioRounded" && x.1 != y.1 then return "refused"
    let d : Dim := match op with
      | "convertRounded" => x.1 | "divideRounded" => Dim.mul x.1 y.1 (-1) | _ => []
    -- the unit asked, when given, names the dimension of the result
    if let some unit := u then
      let (ud, _) ← if unit.isEmpty then pure (([] : Dim), (1 : Rat)) else unitOf us unit
      if ud != d then return "refused"
    if q.1 != d then return "refused"
    if q.2 ≤ 0 then return "out-of-domain"
    -- the exact operation, without the step
    let exactOp := match op with | "convertRounded" => "convert" | "divideRounded" => "divide" | _ => "ratio"
    let dropped := ["mode", "quantum"] ++ (if op == "divideRounded" then ["unit"] else [])
    let plain := match c.setObjVal! "op" (Json.str exactOp) with
      | .obj kv => Json.mkObj (kv.toList.filter fun (k, _) => !dropped.contains k)
      | j => j
    let exact ← evaluateCore voc none plain
    let some dt := str? exact "dimension" | return exact
    let some v := (str? exact "value").bind parseRat | throw "oracle: a quantum on a value that is no rational"
    if Dim.parse dt != d then throw "oracle: the exact result in another dimension"
    return valJson d ((roundMode (v / q.2) mode : Rat) * q.2)
  if op == "write" then
    let policy := (str? c "policy").getD ""
    if policy == "one-unit" then
      -- a set of values written in one unit (NIST SP 811 7.9: one prefix in a table)
      let some unit := u | throw "malformed: one-unit with no unit"
      let (ud, _) ← unitOf us unit
      let mut texts : Array Json := #[]
      for a in args do
        let (d, v) ← value voc level a
        if d != ud then return "refused"
        -- a point is written by its coordinate on the scale: its value less the scale's origin
        let kind := kindOf voc a
        match ← writeText voc kind policy unit (v - (voc.origins.get? unit).getD 0) with
        | .str r => return Json.str r
        | j => texts := texts.push (j.getObjValD "text")
      return Json.mkObj [("texts", Json.arr texts)]
    let some x := args[0]? | throw "no argument"
    let (_, v) ← value voc level x
    let sym := (symbolWritten x).getD ""
    let kind := kindOf voc x
    return ← writeText voc kind policy sym (v - (voc.origins.get? sym).getD 0)
  -- kinds: quantities of different kinds are not added, subtracted or compared, whatever their arithmetic
  let kinds := if level == some "dimensions-only" then [] else args.toList.map (kindOf voc)
  let kindsDiffer := match kinds.filterMap id with | k :: ks => ks.any (· != k) | [] => false
  let sameKind := kindKeeping
  if kindsDiffer && sameKind.contains op then return "refused"
  if usesLog then return ← evaluateLog voc level c
  if usesSym then
    let r ← evaluateSym voc level c
    -- a value of ℚ(π) that is not rational: a decimal level cannot hold it, and the reason is irrational (a rational
    -- with no finite decimal is non-terminating; this one has no rational value at all)
    -- as for rationals: decimal-amounts holds the amount in the unit asked (a ratio's value, having no unit), and
    -- decimal-in-base a quotient asked in no unit; elsewhere the rest goes into the unit's factor
    let hasPi (t : String) : Bool := (t.splitOn "π").length > 1
    let some vt := (match r with | .obj _ => str? r "value" | _ => none) | return r
    let some v := Reals.Sym.parse vt parseRat | return r
    let amountIrrational : Bool ← match u with
      | some uu => do
        let (_, f) ← unitSym voc uu
        pure (((v.div f).map (fun a => hasPi a.text)).getD false)
      | none => pure (hasPi vt)
    let quotientOp := op == "divide" || op == "pow"
    if level == some "decimal-amounts" && (u.isSome || op == "ratio") && amountIrrational then return "irrational"
    if level == some "decimal-in-base" && (quotientOp || op == "ratio") && u.isNone && hasPi vt then return "irrational"
    return r
  -- points (affine-points, dates) and kinds, from the units written
  let isPoint := (args.toList.zip syms).map fun (a, s) =>
    isDate a || match s with | some s => voc.origins.contains s | none => false
  if isPoint.any id && level == some "linear-only" then return "unsupported"
  let xs ← match args.toList.mapM (value voc level) with
    | .ok xs => pure xs
    | .error e => if e.startsWith "reason:" then return Json.str (e.drop 7).toString else throw e
  if op == "sumAll" && xs.isEmpty then
    -- the empty sum is the zero of its grade: with no dimension given, it has none
    match u with
    | some u => let (d, _) ← unitOf us u; return valJson d 0
    | none => return "out-of-domain"
  if op == "sumByDimension" then
    -- the direct sum of the grades: each dimension's terms summed on their own, in order of first appearance
    let mut totals : List (Dim × Rat) := []
    for z in xs do
      totals := if totals.any (·.1 == z.1) then totals.map (fun t => if t.1 == z.1 then (t.1, t.2 + z.2) else t)
        else totals ++ [z]
    return Json.arr (totals.map fun t => valJson t.1 t.2).toArray
  let some x := xs[0]? | throw "no argument"
  let y := xs[1]?.getD ([], 0)
  let px := isPoint[0]?.getD false
  let py := isPoint[1]?.getD false
  if op == "plusMonths" then
    let .ok n := c.getObjValAs? Int "n" | throw "no n"
    if !px || (x.2 / 86400).den != 1 then return "refused"
    let (yy, mm, dd) := civilFromDays (x.2 / 86400).num
    let total : Int := yy * 12 + ((mm : Int) - 1) + n
    let ny := total / 12
    let nm := (total - ny * 12).toNat + 1
    let nd := min dd (daysIn ny nm)
    return Json.mkObj [("date", dateText (daysFromCivil ny nm nd))]
  if op == "pointText" then
    -- the canonical text of a point (D59 for points): its exact coordinate on a scale, the argument's or the one asked,
    -- in plain digits or p/q in lowest terms, then the scale's symbol; a date or a quantity is no point of a scale
    let some sym := (u.orElse fun _ => syms[0]?.join) | return "refused"
    if !px || args.any isDate || !voc.origins.contains sym then return "refused"
    let (td, tf) ← unitOf us sym
    if td != x.1 then return "refused"
    let coord := (x.2 - (voc.origins.get? sym).getD 0) / tf
    return Json.mkObj [("text", s!"{(decimalText coord).getD s!"{coord.num}/{coord.den}"} {sym}")]
  if isPoint.any id then
    let anyDate := args.any isDate
    -- a point's scale is its argument's; a point below the scale's lowest point is none of it (D52)
    let pointScale : Option String := (syms.zip isPoint).findSome? fun (s, p) => if p then s else none
    let ptOn (sym : Option String) (d : Dim) (v : Rat) : Json :=
      if anyDate then dateJson v
      else if (match sym.bind voc.lowests.get? with | some l => decide (v < l) | none => false) then "out-of-domain"
      else pointJson d v
    let pt := ptOn pointScale
    -- an affine space: point - point a difference, point ± difference a point; no other operation on points
    match op with
    | "sum" => return (if x.1 != y.1 || (px && py) then "refused" else pt x.1 (x.2 + y.2))
    | "subtract" =>
      if x.1 != y.1 || (!px && py) then return "refused"
      return (if px && py then valJson x.1 (x.2 - y.2) else pt x.1 (x.2 - y.2))
    | "compare" => return (if x.1 != y.1 || px != py then "refused" else
        toJson (if x.2 > y.2 then (1 : Int) else if x.2 < y.2 then -1 else 0))
    | "min" => return (if x.1 != y.1 || px != py then "refused" else pt x.1 (if x.2 ≤ y.2 then x.2 else y.2))
    | "max" => return (if x.1 != y.1 || px != py then "refused" else pt x.1 (if x.2 ≥ y.2 then x.2 else y.2))
    | "isLessThan" | "isLessThanOrEqualTo" | "isGreaterThan" | "isGreaterThanOrEqualTo" =>
      if x.1 != y.1 || px != py then return "refused"
      return toJson (match op with
        | "isLessThan" => decide (x.2 < y.2) | "isLessThanOrEqualTo" => decide (x.2 ≤ y.2)
        | "isGreaterThan" => decide (x.2 > y.2) | _ => decide (x.2 ≥ y.2))
    | "clamp" | "between" =>
      -- points of one dimension are totally ordered (D82): a point within two points, all three points
      let hi := xs[2]?.getD ([], 0)
      let pz := isPoint[2]?.getD false
      if x.1 != y.1 || x.1 != hi.1 || !(px && py && pz) then return "refused"
      if op == "between" then return Json.bool (y.2 ≤ x.2 && x.2 ≤ hi.2)
      -- an empty interval has no point to clamp to (I6)
      if hi.2 < y.2 then return "out-of-domain"
      return pt x.1 (rmin hi.2 (rmax y.2 x.2))
    | "convert" | "convertRounded" =>
      -- a point in another scale: the same point; rounded, its coordinate in that scale rounded
      if !px then return "refused"
      let target := u.getD ""
      let (td, tf) ← unitOf us target
      if td != x.1 then return "refused"
      let origin := (voc.origins.get? target).getD 0
      -- decimal-amounts holds a point's coordinate on its scale as a decimal, as any amount in its unit
      if op == "convert" then
        if level == some "decimal-amounts" && !isDecimal ((x.2 - origin) / tf) then return "non-terminating"
        return ptOn (some target) x.1 x.2
      let n := roundMode ((x.2 - origin) / tf * pow10 scale) mode
      return ptOn (some target) x.1 ((n : Rat) * pow10 (-(scale : Int)) * tf + origin)
    | _ => return "refused"
  match op with
  | "sum" => pure (if x.1 == y.1 then valJson x.1 (x.2 + y.2) else "refused")
  | "subtract" => pure (if x.1 == y.1 then valJson x.1 (x.2 - y.2) else "refused")
  | "multiply" =>
    let d := Dim.mul x.1 y.1
    -- converted only into a unit of its own dimension, as for divide and pow
    if let some u := u then
      let (ud, _) ← unitOf us u
      if ud != d then return "refused"
    pure (valJson d (x.2 * y.2))
  | "divide" =>
    let d := Dim.mul x.1 y.1 (-1)
    if let some u := u then
      let (ud, _) ← unitOf us u
      if ud != d then return "refused"
    if y.2 == 0 then return "division-by-zero"
    let v := x.2 / y.2
    match u with | some u => converted us level d v u | none => pure (quotient level d v)
  | "pow" =>
    let n : Rat ← match c.getObjValAs? Int "n", str? c "n" with
      | .ok n, _ => pure (n : Rat)
      | _, some t => match parseRat t with | some r => pure r | none => throw "no n"
      | _, _ => throw "no n"
    -- a rational power at a level with integer exponents only: unsupported, before any reason of the operation
    if n.den != 1 && level == some "integer-exponents" then return "unsupported"
    let d := Dim.pow x.1 n
    if let some u := u then
      let (ud, _) ← unitOf us u
      if ud != d then return "refused"
    if x.2 == 0 && n < 0 then return "division-by-zero"
    if n.den != 1 then
      -- a rational power: the root of a rational power, rational or not (capability rational-exponents)
      let b := ratPow x.2 n.num
      if b < 0 && n.den % 2 == 0 then return "out-of-domain"
      let r := Reals.rootExact (if b < 0 then -b else b) n.den
      match r with
      | none => return "irrational"
      | some r => return valJson d (if b < 0 then -r else r)
    let v := ratPow x.2 n.num
    match u with
    | some u => converted us level d v u
    | none => pure (if n < 0 then quotient level d v else valJson d v)
  | "divideRounded" =>
    let d := Dim.mul x.1 y.1 (-1)
    match u with
    | none =>
      -- no unit asked: decimals of the base unit of the quotient's dimension, a rounding of the value alone (D55)
      if y.2 == 0 then return "division-by-zero"
      let n := roundMode (x.2 / y.2 * pow10 scale) mode
      pure (valJson d ((n : Rat) * pow10 (-(scale : Int))))
    | some unit =>
      let (ud, _) ← if unit.isEmpty then pure (([] : Dim), (1 : Rat)) else unitOf us unit
      if ud != d then return "refused"
      if y.2 == 0 then return "division-by-zero"
      roundedIn us d (x.2 / y.2) unit scale mode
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
    -- a ratio is a quotient: at decimal-in-base as at divide, a rational value with no finite decimal is non-terminating
    pure (if level == some "decimal-amounts" && !isDecimal r then "non-terminating" else quotient level [] r)
  | "round" =>
    if x.1 != y.1 then return "refused"
    if y.2 ≤ 0 then return "out-of-domain"
    pure (valJson x.1 ((roundMode (x.2 / y.2) mode : Rat) * y.2))
  | "isMultipleOf" =>
    -- a multiple of a positive quantum: their ratio an integer (D85), zero of every one; checked as round is
    if x.1 != y.1 then return "refused"
    if y.2 ≤ 0 then return "out-of-domain"
    pure (Json.bool ((x.2 / y.2).den == 1))
  | "roundMinor" =>
    -- to the currency's minor unit (ISO 4217)
    let some code := syms[0]?.join | return "refused"
    let some minor := voc.minors.get? code | return "refused"
    let q := pow10 (-(minor : Int))
    pure (valJson x.1 ((roundMode (x.2 / q) mode : Rat) * q))
  | "allocate" =>
    -- a ratio is a natural number, written as a JSON number or, of any size, as a string of digits
    let .ok raw := c.getObjValAs? (List Json) "ratios" | throw "no ratios"
    -- a negative or fractional ratio is outside the domain (a weight is a natural number), after a refusal
    let rs ← raw.mapM fun (r : Json) => match r with
      | .num _ => match r.getNat? with | .ok n => pure (some n) | .error _ => pure none
      | .str t => match t.toInt? with
        | some i => pure (if i < 0 then none else some i.toNat)
        | none => throw "malformed: a ratio is a whole number"
      | _ => throw "malformed: a ratio is a whole number"
    pure (allocation x y (rs.map (·.getD 0)) (rs.any (·.isNone)))
  | "split" =>
    let .ok n := c.getObjValAs? Nat "parts" | throw "no parts"
    pure (allocation x y (List.replicate n 1))
  | "normalise" | "canonical" =>
    -- the value map alone: a writing read, its value in the one canonical form
    pure (valJson x.1 x.2)
  | "roundTrip" =>
    -- written with a codec and read back: the same value (an observer codec may refuse instead: `refusable`); a
    -- codec writing nothing states its `write` in the case's options, as for an encode (D79, D81)
    let some k := str? c "codec" | throw "malformed: a round trip names a codec"
    let .ok e := voc.codecs.getObjVal? k | throw s!"malformed: no codec {k}"
    if (e.getObjValD "options").getObjValD "write" == .null && (c.getObjValD "options").getObjValD "write" == .null then
      throw s!"malformed: codec {k} states no write (D79)"
    pure (valJson x.1 x.2)
  | "sumAll" =>
    if !xs.all (·.1 == x.1) then return "refused"
    pure (valJson x.1 (xs.foldl (fun s z => s + z.2) 0))
  | "sign" => pure (toJson (if x.2 > 0 then (1 : Int) else if x.2 < 0 then -1 else 0))
  | "isZero" => pure (Json.bool (x.2 == 0))
  | "isPositive" => pure (Json.bool (x.2 > 0))
  | "isNegative" => pure (Json.bool (x.2 < 0))
  | "isLessThan" | "isLessThanOrEqualTo" | "isGreaterThan" | "isGreaterThanOrEqualTo" =>
    if x.1 != y.1 then return "refused"
    pure (Json.bool (match op with
      | "isLessThan" => x.2 < y.2 | "isLessThanOrEqualTo" => x.2 ≤ y.2
      | "isGreaterThan" => x.2 > y.2 | _ => x.2 ≥ y.2))
  | "times" =>
    -- a multiple by a scalar: an integer of any size, a decimal, a host number (NaN and the infinities are no rational)
    match ← scalarOf (c.getObjValD "factor") with
    | none => pure "out-of-domain"
    | some f => pure (valJson x.1 (x.2 * f))
  | "ratioRounded" =>
    if x.1 != y.1 then return "refused"
    if y.2 == 0 then return "division-by-zero"
    -- a number: the units cancel, the decimals are those of the dimensionless unit
    pure (valJson [] ((roundMode (x.2 / y.2 * pow10 scale) mode : Rat) * pow10 (-(scale : Int))))
  | "remainder" | "divideAndRemainder" =>
    let convention := (str? c "convention").getD "floored"
    if !conventions.contains convention then throw s!"malformed: no convention {convention}"
    if x.1 != y.1 then return "refused"
    if y.2 == 0 then return "division-by-zero"
    let (q, r) := divMod convention x.2 y.2
    pure (if op == "remainder" then valJson x.1 r
      else Json.mkObj [("quotient", toString q), ("remainder", valJson x.1 r)])
  | "decompose" =>
    -- the mixed radix of Knuth, TAOCP 4.1: whole parts of every unit but the last, toward zero, the rest in the last
    let .ok names := c.getObjValAs? (List String) "units" | throw "malformed: no units"
    let fs ← names.mapM (unitOf us)
    if fs.isEmpty then return "out-of-domain"
    if fs.any (·.1 != x.1) then return "refused"
    if !((fs.zip fs.tail).all fun (a, b) => a.2 > b.2) then return "out-of-domain"
    let mut rest := x.2
    let mut parts : Array Json := #[]
    for ((_, f), i) in fs.zipIdx do
      if i + 1 == fs.length then
        if level == some "decimal-amounts" && !isDecimal (rest / f) then return "non-terminating"
        parts := parts.push (valJson x.1 rest)
      else
        let t := rest / f
        let whole : Int := if t ≥ 0 then floorRat t else -(floorRat (-t))
        parts := parts.push (valJson x.1 ((whole : Rat) * f))
        rest := rest - (whole : Rat) * f
    pure (Json.arr parts)
  | "partition" =>
    -- progressive bands [0, b1], [b1, b2], …, above the last, applied to the magnitude, the sign kept: the parts sum to the value
    let bs := xs.tail
    if bs.any (·.1 != x.1) then return "refused"
    let vs := bs.map (·.2)
    if !(vs.all (· > 0) && (vs.zip vs.tail).all fun (a, b) => a < b) then return "out-of-domain"
    let m : Rat := if x.2 < 0 then -x.2 else x.2
    let s : Rat := if x.2 < 0 then -1 else 1
    let mut lower : Rat := 0
    let mut parts : Array Json := #[]
    for b in vs do
      parts := parts.push (valJson x.1 (s * rmax 0 ((rmin m b) - lower)))
      lower := b
    parts := parts.push (valJson x.1 (s * rmax 0 (m - lower)))
    pure (Json.arr parts)
  | "prorate" =>
    -- x·part/whole rounded once to a multiple of the quantum
    if x.1 != y.1 then return "refused"
    let part ← scalarOf (c.getObjValD "part")
    let whole ← scalarOf (c.getObjValD "whole")
    let (some p, some w) := (part, whole) | return "out-of-domain"
    if y.2 ≤ 0 then return "out-of-domain"
    if w == 0 then return "division-by-zero"
    pure (valJson x.1 ((roundMode (x.2 * p / w / y.2) mode : Rat) * y.2))
  | "clamp" | "between" =>
    let lo := y
    let hi := xs[2]?.getD ([], 0)
    if x.1 != lo.1 || x.1 != hi.1 then return "refused"
    if op == "between" then return Json.bool (lo.2 ≤ x.2 && x.2 ≤ hi.2)
    -- an empty interval has no point to clamp to (I6)
    if hi.2 < lo.2 then return "out-of-domain"
    pure (valJson x.1 (rmin hi.2 (rmax lo.2 x.2)))
  | "equalsWithin" | "equalsWithinRelative" =>
    let z := xs[2]?.getD ([], 0)
    if x.1 != y.1 then return "refused"
    let diff := if x.2 - y.2 < 0 then y.2 - x.2 else x.2 - y.2
    let mag (a : Rat) : Rat := if a < 0 then -a else a
    if op == "equalsWithin" then
      if z.1 != x.1 then return "refused"
      -- a tolerance is non-negative
      if z.2 < 0 then return "out-of-domain"
      return Json.bool (diff ≤ z.2)
    -- Knuth, TAOCP 4.2.2: approximately equal |u - v| ≤ ε·max(|u|, |v|), essentially equal with min
    let relation := (str? c "relation").getD "approximately"
    if !["approximately", "essentially"].contains relation then throw s!"malformed: no relation {relation}"
    if !z.1.isEmpty then return "refused"
    if z.2 < 0 then return "out-of-domain"
    let ref := if relation == "approximately" then rmax (mag x.2) (mag y.2) else rmin (mag x.2) (mag y.2)
    return Json.bool (diff ≤ z.2 * ref)
  | "compact" =>
    -- the value written in the unit TW22 chooses: observed by its writing
    let some sym := syms[0]?.join | throw "malformed: compact needs a unit written"
    let kind := args[0]?.bind (kindOf voc)
    writeText voc kind "compact" sym x.2
  | _ => throw s!"unknown operation {op}"

/-- A case in ℚ(π) (capability symbolic-factors): exact; order decided by narrowing bounds of π. -/
partial def evaluateSym (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let u := str? c "unit"
  let mode := (str? c "mode").getD ""
  let scale ← scaleOf c
  let xs ← match args.toList.mapM (valueSym voc level) with
    | .ok xs => pure xs
    | .error e => if e.startsWith "reason:" then return Json.str (e.drop 7).toString else throw e
  let some x := xs[0]? | throw "no argument"
  let y := xs[1]?.getD ([], Reals.Sym.ofRat 0)
  let out (d : Dim) (v : Reals.Sym) : Json := Json.mkObj [("dimension", d.text), ("value", v.text)]
  let cmp : Except String Int := Reals.sign (x.2.sub y.2).real
  match op with
  | "sum" => pure (if x.1 == y.1 then out x.1 (x.2.add y.2) else "refused")
  | "subtract" => pure (if x.1 == y.1 then out x.1 (x.2.sub y.2) else "refused")
  | "multiply" =>
    let d := Dim.mul x.1 y.1
    if let some u := u then
      let (ud, _) ← unitSym voc u
      if ud != d then return "refused"
    pure (out d (x.2.mul y.2))
  | "compare" => if x.1 != y.1 then pure "refused" else pure (toJson (← cmp))
  | "min" => if x.1 != y.1 then pure "refused" else pure (out x.1 (if (← cmp) ≤ 0 then x.2 else y.2))
  | "max" => if x.1 != y.1 then pure "refused" else pure (out x.1 (if (← cmp) ≥ 0 then x.2 else y.2))
  | "divide" | "ratio" =>
    if op == "ratio" && x.1 != y.1 then return "refused"
    let d := Dim.mul x.1 y.1 (-1)
    if let some u := u then
      let (ud, _) ← unitSym voc u
      if ud != d then return "refused"
    match x.2.div y.2 with
    | none => pure "division-by-zero"
    | some v => pure (out d v)
  | "normalise" => pure (out x.1 x.2)
  | "convert" =>
    let (ud, _) ← unitSym voc (u.getD "")
    pure (if ud != x.1 then "refused" else out x.1 x.2)
  | "convertRounded" =>
    let (ud, uf) ← unitSym voc (u.getD "")
    if ud != x.1 then return "refused"
    let some q := x.2.div uf | throw "a zero unit"
    let n ← Reals.round q.real scale roundMode mode
    pure (out x.1 ((Reals.Sym.ofRat ((n : Rat) * pow10 (-(scale : Int)))).mul uf))
  | _ => throw s!"{op} in ℚ(π) is not specified"

/-- A case with levels or gains (capability logarithmic-units): levels are points referred to a reference, gains
differences; a level of a ratio that is a power of ten is exact, any other irrational. -/
partial def evaluateLog (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let u := str? c "unit"
  let mode := (str? c "mode").getD ""
  let scale ← scaleOf c
  let rounded := op.endsWith "Rounded"
  let base := if rounded then (op.dropEnd 7).toString else op
  -- each argument: a level (unit, dB), a gain (unit, amount), or a quantity
  let parse (a : Json) : Except String (Option (String × Rat) × Option (String × Rat) × Option (Dim × Rat)) := do
    match a with
    | .str t =>
      match t.splitOn " " with
      | [amount, sym] =>
        if voc.levelUnits.contains sym then
          let some l := parseRat amount | throw s!"not an amount: {amount}"
          return (some (sym, l), none, none)
        if voc.gains.contains sym then
          let some g := parseRat amount | throw s!"not an amount: {amount}"
          return (none, some (sym, g), none)
        return (none, none, some (← value voc level a))
      | _ => return (none, none, some (← value voc level a))
    | _ => return (none, none, some (← value voc level a))
  let ps ← args.toList.mapM parse
  let lvs := ps.filterMap (·.1)
  let gs := ps.filterMap (·.2.1)
  let qs := ps.filterMap (·.2.2)
  let refOf (sym : String) : String × Dim × Rat := (voc.levelUnits.get? sym).getD ("power", [], 1)
  -- 10 lg (P / P0) for power, 20 lg (F / F0) for root-power, in dB
  let perBel (kind : String) : Rat := if kind == "root-power" then 20 else 10
  match base with
  | "level" =>
    let [x, r] := qs | throw "level: a quantity and its reference"
    if x.1 != r.1 then return "refused"
    if x.2 ≤ 0 || r.2 ≤ 0 then return "out-of-domain"
    let kind := (str? c "kind").getD "power"
    let db := Reals.Real.mul (Reals.Real.ofRat (perBel kind)) (Reals.lg (x.2 / r.2))
    realOut (dbIn (u.getD "dB") db) rounded scale mode (levelJson · (u.getD "dB"))
  | "sum" | "subtract" =>
    match lvs, gs, qs with
    | [a], [g], [] =>
      -- a point minus a displacement is a point; a displacement minus a point is not defined (F052)
      if base == "subtract" && (ps.head?.bind (·.1)).isNone then return "refused"
      let gd := gainDb g.1 g.2
      let r := if base == "sum" then Reals.Real.add (Reals.Real.ofRat a.2) gd else Reals.Real.sub (Reals.Real.ofRat a.2) gd
      realOut r rounded scale mode (levelJson · a.1)
    | [a, b], [], [] =>
      if base == "sum" then return "refused"
      let (ka, _, ra) := refOf a.1
      let (kb, _, rb) := refOf b.1
      if ka != kb then return "refused"
      -- b in a's reference: + perBel lg (rb / ra)
      let bIn := Reals.Real.add (Reals.Real.ofRat b.2) (Reals.Real.mul (Reals.Real.ofRat (perBel ka)) (Reals.lg (rb / ra)))
      realOut (Reals.Real.sub (Reals.Real.ofRat a.2) bIn) rounded scale mode (levelJson · "dB")
    | [], [g, h], [] =>
      let r := if base == "sum" then Reals.Real.add (gainDb g.1 g.2) (gainDb h.1 h.2) else Reals.Real.sub (gainDb g.1 g.2) (gainDb h.1 h.2)
      realOut (dbIn g.1 r) rounded scale mode (levelJson · g.1)
    | _, _, _ => pure "refused"
  | "convert" =>
    let target := u.getD ""
    match lvs, gs with
    | [a], [] =>
      let (ka, da, ra) := refOf a.1
      if let some (kt, _, rt) := voc.levelUnits.get? target then
        if kt != ka then return "refused"
        let r := Reals.Real.add (Reals.Real.ofRat a.2) (Reals.Real.mul (Reals.Real.ofRat (perBel ka)) (Reals.lg (ra / rt)))
        return ← realOut r rounded scale mode (levelJson · target)
      let (td, tf) ← unitOf voc.units target
      if td != da then return "refused"
      -- the quantity: reference × 10^(L / perBel)
      let v := Reals.Real.mul (Reals.Real.ofRat (ra / tf)) (Reals.tenTo (a.2 / perBel ka))
      realOut v rounded scale mode (fun n => valJson da (n * tf))
    | [], [g] =>
      if !voc.gains.contains target then return "refused"
      realOut (dbIn target (gainDb g.1 g.2)) rounded scale mode (levelJson · target)
    | _, _ => pure "refused"
  | "levelSum" | "levelDifference" | "levelMean" =>
    let [a, b] := lvs | throw s!"{op}: two levels"
    if a.1 != b.1 then return "refused"
    let ta := Reals.tenTo (a.2 / 10)
    let tb := Reals.tenTo (b.2 / 10)
    let r := match base with
      | "levelSum" => Reals.Real.add ta tb
      | "levelDifference" => Reals.Real.sub ta tb
      | _ => Reals.Real.div (Reals.Real.add ta tb) (Reals.Real.ofRat 2)
    if base == "levelDifference" && a.2 ≤ b.2 then return "out-of-domain"
    realOut (Reals.Real.mul (Reals.Real.ofRat 10) (lgR r)) rounded scale mode (levelJson · a.1)
  | _ => pure "refused"
end

/-! ## Products, complex quantities, statistics, logic -/

/-- A complex quantity `re + i·im` of one dimension (capability complex-quantities); a real is one with `im = 0`. -/
structure Cx where
  d : Dim
  re : Rat
  im : Rat
  deriving Inhabited

def cxJson (z : Cx) : Json := Json.mkObj [("dimension", z.d.text), ("re", ratText z.re), ("im", ratText z.im)]

def Cx.mul (a b : Cx) : Cx := ⟨Dim.mul a.d b.d, a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re⟩

/-- The inverse, none for zero. -/
def Cx.inv (a : Cx) : Option Cx :=
  let n := a.re * a.re + a.im * a.im
  if n == 0 then none else some ⟨Dim.pow a.d (-1), a.re / n, -a.im / n⟩

/-- The formats `validate` checks (QuantitySpec/Schema.lean): each schema `pattern` stands beside or under one. -/
def schemaFormats : List String := ["rational", "exact-value", "positive-rational", "integer-digits", "natural-digits", "regression-id", "date", "scalar-text"]

/-- The reasons in their precedence order, the first wins: `unsupported` (a level answers before the operation),
then the theory's. schema/case.schema.json lists them in this order (a drift check). -/
def reasons : List String :=
  ["unsupported", "refused", "out-of-domain", "division-by-zero", "non-terminating", "irrational", "inexact",
    "out-of-range"]

def reasonRank (r : String) : Nat := (reasons.idxOf? r).getD reasons.length

def firstReason (rs : List String) : String :=
  rs.foldl (fun acc r => if reasonRank r < reasonRank acc then r else acc) (rs.headD "refused")

def isComplexArg (a : Json) : Bool := match a with | .obj _ => (a.getObjVal? "re").isOk | _ => false

def extOps : List String :=
  ["product", "mean", "variance", "sampleVariance", "stdev", "parallel", "abs", "equal", "less", "and", "or", "not"]

/-- A complex argument, or a real one with no imaginary part; a nested reason as `.error`. -/
def complexOf (voc : Voc) (level : Option String) (a : Json) : Except String (Except String Cx) := do
  let lift (r : Except String (Dim × Rat)) : Except String (Except String (Dim × Rat)) :=
    match r with
    | .ok x => pure (.ok x)
    | .error e => if e.startsWith "reason:" then pure (.error (e.drop 7).toString) else throw e
  if isComplexArg a then
    match ← lift (value voc level (a.getObjValD "re")), ← lift (value voc level (a.getObjValD "im")) with
    | .ok (d1, r), .ok (d2, i) =>
      if d1 != d2 then throw "malformed: a complex quantity with parts of two dimensions"
      pure (.ok ⟨d1, r, i⟩)
    | .error e, _ | _, .error e => pure (.error e)
  else
    match ← lift (value voc level a) with
    | .ok (d, v) => pure (.ok ⟨d, v, 0⟩)
    | .error e => pure (.error e)

/-- Products (Π, the empty product), complex quantities (ℚ(i): no order), statistics (mean, variance, standard
deviation) and logic (predicates whose outcome may be a reason; connectives strict as Bochvar's, strong Kleene's, or
left-sequential as McCarthy's). -/
partial def evaluateExt (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let op := (str? c "op").getD ""
  let args ← (← c.getObjVal? "args").getArr?
  let anyComplex := args.any isComplexArg
  if anyComplex && level == some "no-complex" then return "unsupported"
  match op with
  | "and" | "or" | "not" =>
    let logic := (str? c "logic").getD ""
    if !["strict", "kleene", "sequential"].contains logic then throw s!"malformed: no logic {logic}"
    let truth (a : Json) : Except String (Except String Bool) := do
      match a with
      | .bool b => pure (.ok b)
      | _ => match ← evaluateExt voc level a with
        | .bool b => pure (.ok b)
        | .str r => pure (.error r)
        | _ => throw "malformed: an operand not a predicate"
    if op == "not" then
      let some a := args[0]? | throw "malformed: not with no operand"
      return match ← truth a with | .ok b => Json.bool !b | .error r => Json.str r
    let dominant := op == "or"
    if logic == "sequential" then
      for a in args do
        match ← truth a with
        | .error r => return Json.str r
        | .ok b => if b == dominant then return Json.bool b
      return Json.bool !dominant
    let ts ← args.toList.mapM truth
    let reasons := ts.filterMap fun t => match t with | .error r => some r | .ok _ => none
    let decided := ts.any fun t => match t with | .ok b => b == dominant | .error _ => false
    if logic == "kleene" && decided then return Json.bool dominant
    if !reasons.isEmpty then return Json.str (firstReason reasons)
    return Json.bool (if decided then dominant else !dominant)
  | _ =>
  let zs ← args.toList.mapM (complexOf voc level)
  let reasons := zs.filterMap fun z => match z with | .error r => some r | .ok _ => none
  if !reasons.isEmpty then return Json.str (firstReason reasons)
  let xs : List Cx := zs.filterMap fun z => match z with | .ok x => some x | .error _ => none
  let sameDim := match xs with | x :: rest => rest.all (·.d == x.d) | [] => true
  let real (z : Cx) : Json := if anyComplex then cxJson z else valJson z.d z.re
  match op with
  | "equal" | "less" =>
    let [x, y] := xs | throw s!"malformed: {op} of two values"
    if x.d != y.d then return "refused"
    if op == "equal" then return Json.bool (x.re == y.re && x.im == y.im)
    if anyComplex then return "refused"
    return Json.bool (x.re < y.re)
  | "product" => return real (xs.foldl Cx.mul ⟨[], 1, 0⟩)
  | "abs" =>
    let [x] := xs | throw "malformed: abs of one value"
    match Reals.rootExact (x.re * x.re + x.im * x.im) 2 with
    | some r => return valJson x.d r
    | none => return "irrational"
  | "parallel" =>
    if xs.isEmpty then return "out-of-domain"
    if !sameDim then return "refused"
    let some invs := xs.mapM Cx.inv | return "division-by-zero"
    let s : Cx := invs.foldl (fun (a b : Cx) => ⟨a.d, a.re + b.re, a.im + b.im⟩) ⟨Dim.pow xs.head!.d (-1), 0, 0⟩
    match s.inv with
    | some z => return real z
    | none => return "division-by-zero"
  | "mean" | "variance" | "sampleVariance" | "stdev" =>
    if anyComplex then return "refused"
    if xs.isEmpty then return "out-of-domain"
    if !sameDim then return "refused"
    let d := xs.head!.d
    let n : Rat := xs.length
    let mean := (xs.foldl (fun s x => s + x.re) 0) / n
    if op == "mean" then return valJson d mean
    let ss := xs.foldl (fun s x => s + (x.re - mean) * (x.re - mean)) 0
    if op == "sampleVariance" then
      return if xs.length == 1 then "division-by-zero" else valJson (Dim.pow d 2) (ss / (n - 1))
    let var := ss / n
    if op == "variance" then return valJson (Dim.pow d 2) var
    match Reals.rootExact var 2 with
    | some r => return valJson d r
    | none => return "irrational"
  | _ =>
    -- the operations on complex quantities: no order
    if !sameDim && ["sum", "subtract", "compare", "min", "max"].contains op then return "refused"
    match op, xs with
    | "normalise", [x] => return cxJson x
    | "sum", _ => return cxJson (xs.foldl (fun (a b : Cx) => (⟨a.d, a.re + b.re, a.im + b.im⟩ : Cx)) ⟨xs.head!.d, 0, 0⟩)
    | "subtract", [x, y] => return cxJson ⟨x.d, x.re - y.re, x.im - y.im⟩
    | "multiply", [x, y] => return cxJson (x.mul y)
    | "divide", [x, y] => match y.inv with
      | some yi => return cxJson (x.mul yi)
      | none => return "division-by-zero"
    | "compare", _ | "min", _ | "max", _ => return "refused"
    | _, _ => throw s!"unknown operation {op} on complex quantities"

/-! ## State machines (capability state-machines): sequences of commands on a model, each step's outcome -/

/-- An account's balances, by dimension (currency), zeros kept. -/
abbrev Books := List (String × List (Dim × Rat))

def Books.add (b : Books) (acct : String) (d : Dim) (v : Rat) : Books :=
  let cur := (b.lookup acct).getD []
  let cur := if cur.any (·.1 == d) then cur.map fun (d', x) => if d' == d then (d', x + v) else (d', x) else cur ++ [(d, v)]
  if b.any (·.1 == acct) then b.map fun (a, c) => if a == acct then (a, cur) else (a, c) else b ++ [(acct, cur)]

/-- Totals by dimension of a list of entries. -/
def totals (es : List (Dim × Rat)) : List (Dim × Rat) :=
  es.foldl (fun acc (d, v) => if acc.any (·.1 == d) then acc.map fun (d', x) => if d' == d then (d', x + v) else (d', x)
    else acc ++ [(d, v)]) []

/-- A ledger (double entry): `post` entries equal and opposite in each dimension, else refused and nothing changes;
`balance` an account's (one dimension, else refused; none posted, the empty sum: out-of-domain); `trial` whether
debits equal credits in every dimension; `allocate` an account's balance to others by ratios in a quantum; `round`
an account at a declared point, the difference posted to another. An accumulator: `add`, `total`, `reset`. At the
level `decimal-amounts` an amount or a quantum that is rational with no finite decimal is `non-terminating`, and
changes nothing. -/
def runSequence (voc : Voc) (level : Option String) (c : Json) : Except String Json := do
  let held (v : Rat) : Bool := level != some "decimal-amounts" || isDecimal v
  let model := (str? c "model").getD ""
  let steps ← (← c.getObjVal? "steps").getArr?
  let mut books : Books := []
  let mut acc : Option (Dim × Rat) := none
  let mut out : Array Json := #[]
  for st in steps do
    let .obj kv := st | throw "malformed: a step is not an object"
    let some (cmd, arg) := kv.toList.head? | throw "malformed: an empty step"
    let res : Json ← match model, cmd with
      | "ledger", "post" => do
        let es ← arg.getArr?
        let mut entries : List (String × Dim × Rat) := []
        for e in es do
          let pair ← e.getArr?
          let some a := pair[0]? | throw "malformed: an entry"
          let some amt := pair[1]? | throw "malformed: an entry"
          let (d, v) ← value voc none amt
          entries := entries ++ [(← a.getStr?, d, v)]
        if (totals (entries.map (·.2))).any (·.2 != 0) then pure "refused"
        else if !entries.all (fun e => held e.2.2) then pure "non-terminating"
        else
          for (a, d, v) in entries do books := books.add a d v
          pure "posted"
      | "ledger", "balance" => do
        let a ← arg.getStr?
        match (books.lookup a).getD [] with
        | [] => pure "out-of-domain"
        | [(d, v)] => pure (valJson d v)
        | _ => pure "refused"
      | "ledger", "trial" =>
        -- an invariant, not an outcome: every posting that would unbalance the books was refused
        if (totals (books.flatMap (·.2))).all (·.2 == 0) then pure "balanced"
        else throw "the trial balance is unbalanced: a posting escaped the balance check"
      | "ledger", "allocate" => do
        let src ← (← arg.getObjVal? "from").getStr?
        let tos ← (← arg.getObjVal? "to").getArr?
        let .ok rs := arg.getObjValAs? (List Nat) "ratios" | throw "malformed: no ratios"
        let some qt := str? arg "quantum" | throw "malformed: no quantum"
        let q ← value voc none (.str qt)
        match (books.lookup src).getD [] with
        | [x] =>
          if tos.size != rs.length then throw "malformed: as many ratios as accounts"
          let shares := if held q.2 then allocation x q rs else Json.str "non-terminating"
          match shares with
          | .arr parts =>
            for (t, p) in tos.toList.zip parts.toList do
              let some v := (str? p "value").bind parseRat | throw "a share"
              books := books.add (← t.getStr?) x.1 v
            books := books.add src x.1 (-x.2)
            pure shares
          | r => pure r
        | [] => pure "out-of-domain"
        | _ => pure "refused"
      | "ledger", "round" => do
        let a ← (← arg.getObjVal? "account").getStr?
        let into ← (← arg.getObjVal? "into").getStr?
        let some qt := str? arg "quantum" | throw "malformed: no quantum"
        let some m := str? arg "mode" | throw "malformed: a rounding with no mode"
        if !modes.contains m then throw s!"malformed: no rounding mode {m}"
        let q ← value voc none (.str qt)
        match (books.lookup a).getD [] with
        | [x] =>
          if x.1 != q.1 then pure "refused"
          else if q.2 ≤ 0 then pure "out-of-domain"
          else if !held q.2 then pure "non-terminating"
          else
            let r := (roundMode (x.2 / q.2) m : Rat) * q.2
            books := (books.add a x.1 (r - x.2)).add into x.1 (x.2 - r)
            pure (valJson x.1 r)
        | [] => pure "out-of-domain"
        | _ => pure "refused"
      | "accumulator", "add" => do
        let (d, v) ← value voc none arg
        if !held v then pure "non-terminating" else
        match acc with
        | none => acc := some (d, v); pure "added"
        | some (d0, t) => if d0 != d then pure "refused" else acc := some (d0, t + v); pure "added"
      | "accumulator", "total" => pure (match acc with | some (d, t) => valJson d t | none => "out-of-domain")
      | "accumulator", "reset" => acc := none; pure "reset"
      | _, _ => throw s!"malformed: no command {cmd} in the model {model}"
    out := out.push res
  pure (Json.arr out)

/-! ## Dimensions and units themselves, their checks, and the views of an outcome

Dimensions form the free abelian group on the base dimensions (SI Brochure 2.3.3, ISO 80000-1): one normal form per
dimension, which the operations below read and write. A unit is a dimension and a positive rational factor over the
base unit of that dimension (ISO 80000-1, 6.5): units multiply, divide and power as that group does, and are equal
when both parts are. -/

/-- The operations on a dimension, a unit, or an outcome rather than on quantities. -/
def dimOps : List String :=
  ["dimension", "exponent", "scale", "unitOf", "unitPow", "unitMultiply", "unitDivide", "unitEquals", "hasDimension",
   "refine", "refineUnit", "view", "dimensionProduct", "dimensionEquals", "unitText", "canonicalText", "fromDuration",
   "toDuration", "generate"]

/-- The canonical text of a unit, a dimension and a positive factor (ISO 80000-1, 6.5): the dimension's normal form
(`1` for the dimension one), then the factor: nothing when it is 1, `×10^k` for a power of ten, its decimal in plain
digits when it has one (SI Brochure 5.4.4: no computer notation such as `e+20`), else `×p/q` in lowest terms. -/
def unitText (d : Dim) (f : Rat) : String :=
  d.text ++ (if f == 1 then "" else match powerOfTen? f with
    | some k => s!"×10^{k}"
    | none => match decimalText f with
      | some t => s!"×{t}"
      | none => s!"×{f.num}/{f.den}")

/-- Past this power of ten in its normal form `q·10^e`, a value's canonical text is `out-of-range`: its plain digits
would be too many to write in time polynomial in the case (D58). -/
def textExponentBound : Nat := 1000000

/-- The canonical text of a quantity's value, which depends on the value only: the amount in the base unit of its
dimension, its decimal in plain digits or `p/q` in lowest terms (ℚ's normal form), then the dimension's normal form;
a number of the dimension one is written alone (SI Brochure 5.4.7: the unit one is not written). -/
def canonicalText (d : Dim) (v : Rat) : String :=
  let amount := (decimalText v).getD s!"{v.num}/{v.den}"
  if d.isEmpty then amount else s!"{amount} {d.text}"

/-! ## Characters of declarations (text.md TV1)

The oracle classifies the characters of a closed set of blocks: Basic Latin and Latin-1, Greek, General Punctuation,
superscripts and subscripts, currency and letterlike symbols, number forms, and the variation selectors. A
declaration seed holding another character is refused by the generator: a case states nothing the oracle cannot
classify (UCD 18.0 general categories, for these blocks). -/

def inRange (c : Char) (lo hi : Nat) : Bool := lo ≤ c.val.toNat && c.val.toNat ≤ hi

def classifiedChar (c : Char) : Bool :=
  inRange c 0 0xFF || inRange c 0x370 0x3FF || inRange c 0x2000 0x218F || inRange c 0xFE00 0xFE0F || c.val == 0xFEFF

/-- Invisible characters: controls (Cc), formats (Cf: soft hyphen, zero width and direction marks, the BOM), and
variation selectors, which would let `m` followed by one look like `m` and read as another unit. -/
def invisibleChar (c : Char) : Bool :=
  c.val < 0x20 || inRange c 0x7F 0x9F || c.val == 0xAD || inRange c 0x200B 0x200F || inRange c 0x202A 0x202E ||
    inRange c 0x2060 0x2064 || inRange c 0x2066 0x206F || c.val == 0xFEFF || inRange c 0xFE00 0xFE0F

/-- Space separators (Zs) and line and paragraph separators. -/
def spaceChar (c : Char) : Bool :=
  c.isWhitespace || c.val == 0xA0 || inRange c 0x2000 0x200A || c.val == 0x2028 || c.val == 0x2029 ||
    c.val == 0x202F || c.val == 0x205F

/-- Digits (Nd) and other numbers (No): superscripts, subscripts, vulgar fractions. -/
def digitChar (c : Char) : Bool :=
  c.isDigit || c.val == 0xB2 || c.val == 0xB3 || c.val == 0xB9 || inRange c 0xBC 0xBE || c.val == 0x2070 ||
    inRange c 0x2074 0x2079 || inRange c 0x2080 0x2089 || inRange c 0x2150 0x215F || c.val == 0x2189

/-- A character of a number's writing or an invisible one (TV1): next to an amount, a symbol holding one would read as
part of it (`5e3` for 5 of `e3`): digits, signs, decimal and group marks, spaces, the exponent's `×`, the negative's
parentheses. -/
def numberChar (c : Char) : Bool :=
  digitChar c || spaceChar c || invisibleChar c || ".,'’+-−–×()".contains c

/-- A base dimension's name: not empty, not the identity's text `1`, and holding no separator, grouping, superscript,
space or control character, so that every normal form reads back to itself. -/
def dimNameOk (n : String) : Bool :=
  !n.isEmpty && n != "1" && n.toList.all fun c => !(c.isWhitespace || invisibleChar c || "·*/^()⁰¹²³⁴⁵⁶⁷⁸⁹⁻".contains c)

/-- An exponent's writing: an integer in decimal digits (a leading zero is not significant), or a reduced fraction
`p/q` with `q` at least 2. No sign but `-`, no decimal mark. -/
def readExponent (t : String) : Option Rat :=
  let digits (u : String) : Bool := !u.isEmpty && u.all Char.isDigit
  let signed (u : String) : Bool := digits (if u.startsWith "-" then (u.drop 1).toString else u)
  match t.splitOn "/" with
  | [p] => if signed p then (p.toInt?).map (fun i => (i : Rat)) else none
  | [p, q] =>
    if signed p && digits q then
      match p.toInt?, q.toNat? with
      | some i, some k => if k ≥ 2 && Nat.gcd i.natAbs k == 1 then some ((i : Rat) / (k : Rat)) else none
      | _, _ => none
    else none
  | _ => none

/-- A dimension's writing: `1`, or entries `name` or `name^exponent` joined by `·`; repeated names combine, zero
exponents drop, the result is the normal form. Anything else is `refused`. -/
def readDim (t : String) : Except String Dim :=
  if t == "1" then pure [] else do
    let mut es : List (String × Rat) := []
    for part in t.splitOn "·" do
      let (n, e) ← match part.splitOn "^" with
        | [n] => pure (n, (1 : Rat))
        | [n, e] => match readExponent e with | some r => pure (n, r) | none => throw "refused"
        | _ => throw "refused"
      if !dimNameOk n then throw "refused"
      es := es ++ [(n, e)]
    pure (Dim.norm es)

/-- Whether a dimension's writing has a fractional exponent (`m^3/2`), which a level of integer exponents lacks. -/
def hasFractionalExponent (t : String) : Bool :=
  ((t.splitOn "^").drop 1).any fun p => (((p.splitOn "·").headD "").splitOn "/").length > 1

def dimJson (d : Dim) : Json := Json.mkObj [("dimension", d.text)]

def unitJson (u : Dim × Rat) : Json := Json.mkObj [("dimension", u.1.text), ("factor", ratText u.2)]

/-! ## Declarations (text.md TV1, TV2, TV4, TV6): a vocabulary from its definition

A definition lists dimensions in order, each with its symbols in order: a dimension is a base name (also its base
unit's symbol), `1` (the dimensionless one), or a derived dimension in normal form over declared base names; a symbol
maps to a power of ten (an integer) or an exact positive factor (`"1609.344"`, `"1/3"`). It is written as pairs, to keep
the order of declaration. -/

/-- The power of ten a declaration accepts at least (D47's range of exponents); past it a limit case. -/
def declaredPowerBound : Nat := 9999

/-- A declared factor: a positive decimal or fraction of digits. -/
def declaredFactor (t : String) : Option Rat :=
  let digits (u : String) : Bool := !u.isEmpty && u.all Char.isDigit
  let r : Option Rat := match t.splitOn "/" with
    | [p, q] => if digits p && digits q && q.toNat! > 0 then some ((p.toNat! : Rat) / (q.toNat! : Rat)) else none
    | [d] => match d.splitOn "." with
      | [i] => if digits i then some (i.toNat! : Rat) else none
      | [i, f] => if digits i && digits f then some (((i ++ f).toNat! : Rat) / pow10 f.length) else none
      | _ => none
    | _ => none
  r.bind fun v => if v > 0 then some v else none

/-- A symbol or a base name: a dimension's valid name holding no character of numbers (TV1). -/
def tokenOk (t : String) : Bool := dimNameOk t && !t.toList.any numberChar

/-- The micro sign and the Greek small mu are one character to a reader: U+00B5 decomposes to U+03BC (UCD). -/
def otherMu (t : String) : String :=
  if t.contains 'µ' then t.map (fun c => if c == 'µ' then 'μ' else c) else t.map (fun c => if c == 'μ' then 'µ' else c)

/-- The characters of a JSON value's texts. -/
partial def jsonChars (j : Json) : List Char := match j with
  | .str t => t.toList | .arr xs => xs.toList.flatMap jsonChars | _ => []

/-- A vocabulary's units from its definition: each symbol read, as its unit's canonical text, and the symbol each unit
is written with, the first declared for it, a dimension's name only where none is (TV4); `malformed` when a name, a
symbol or a factor breaks TV1, TV2 or TV6, or a symbol names two units. -/
def declared (defn : Json) :
    Except String (Option (List (String × List (String × Json)) × List (String × (Dim × Rat)) × List (String × (Dim × Rat)))) := do
  -- a definition of another shape (untyped code may pass one) is malformed
  let some ds := defn.getArr?.toOption | return none
  -- the seed's own characters: only those the oracle classifies
  if let some c := (jsonChars defn).find? (!classifiedChar ·) then
    throw s!"malformed seed: U+{String.ofList (Nat.toDigits 16 c.val.toNat)} is outside the classified blocks"
  let mut entries : List (String × List (String × Json)) := []
  for d in ds do
    let .arr #[.str name, .arr syms] := d | return none
    let mut ss : List (String × Json) := []
    for e in syms do
      -- D89: a symbol may name a kind, `[symbol, factor, kind]`, a non-empty text
      let (sym, v) ← match e with
        | .arr #[.str sym, v] => pure (sym, v)
        | .arr #[.str sym, v, .str k] => if k.isEmpty then return none else pure (sym, v)
        | _ => return none
      if ss.any (·.1 == sym) then throw s!"malformed seed: {sym} twice in one dimension, which a record cannot hold"
      ss := ss ++ [(sym, v)]
    entries := entries ++ [(name, ss)]
  let malformed : Except String (Option _) := pure none
  let isDerived (n : String) : Bool := n.contains '·' || n.contains '^'
  let bases := (entries.map (·.1)).filter fun n => n != "1" && !isDerived n
  if bases.any (!tokenOk ·) then return ← malformed
  let mut tokens : List (String × (Dim × Rat)) := []
  for b in bases do tokens := tokens ++ [(b, ([(b, 1)], 1))]
  let mut names : List (String × (Dim × Rat)) := []
  for (name, syms) in entries do
    let dim : Dim ← if name == "1" then pure [] else if isDerived name then
        match readDim name with
        | .ok d => if d.text != name || d.any (fun (b, _) => !bases.contains b) then return ← malformed else pure d
        | .error _ => return ← malformed
      else pure [(name, 1)]
    for (sym, v) in syms do
      if !tokenOk sym || tokens.any (·.1 == sym) then return ← malformed
      let f : Rat ← match v with
        | .str t => match declaredFactor t with | some f => pure f | none => return ← malformed
        | _ => match v.getInt? with
          | .ok n => if n.natAbs ≤ declaredPowerBound then pure (pow10 n) else
              throw "malformed seed: a power of ten past the range every implementation accepts (a limit case)"
          | .error _ => return ← malformed
      tokens := tokens ++ [(sym, (dim, f))]
      names := names ++ [(sym, (dim, f))]
  for b in bases do names := names ++ [(b, ([(b, 1)], 1))]
  -- each spelling of a micro sign reads; the declared one is written
  for (t, u) in names do
    let o := otherMu t
    if o != t && !tokens.any (·.1 == o) then tokens := tokens ++ [(o, u)]
  pure (some (entries, tokens, names))

/-- Each unit's canonical text, with the symbol it is written with: the first of `names` naming it (TV4), for each unit
a codec chooses without naming it: the base unit and the powers of ten `compact` chooses among; a unit of another factor is written only by a codec naming it, with its own token (D78). -/
def writesOf (names : List (String × (Dim × Rat))) : List (String × String) := Id.run do
  let mut writes : List (String × String) := []
  for (t, u) in names do
    if (powerOfTen? u.2).isSome && !writes.any (·.1 == unitText u.1 u.2) then writes := writes ++ [(unitText u.1 u.2, t)]
  writes

/-- The kinds a definition's symbols name (D89): `[symbol, factor, kind]`, in declaration order. -/
def declaredKinds (defn : Json) : List (String × String) :=
  (defn.getArr?.toOption.getD #[]).toList.flatMap fun d => match d with
    | .arr #[_, .arr syms] => syms.toList.filterMap fun e => match e with
      | .arr #[.str sym, _, .str k] => some (sym, k)
      | _ => none
    | _ => []

def vocabularyJson (tokens names : List (String × (Dim × Rat))) (kinds : List (String × String) := []) : Json :=
  Json.mkObj ([("units", Json.mkObj (tokens.map fun (t, u) => (t, Json.str (unitText u.1 u.2)))),
    ("writes", Json.mkObj ((writesOf names).map fun (u, t) => (u, Json.str t)))] ++
    (if kinds.isEmpty then [] else [("kinds", Json.mkObj (kinds.map fun (t, k) => (t, Json.str k)))]))

def declare (defn : Json) : Except String Json := do
  match ← declared defn with
  | some (_, tokens, names) => pure (vocabularyJson tokens names (declaredKinds defn))
  | none => pure (Json.str "malformed")

/-- Two vocabularies united (TV3): every symbol of both read, never resolving a conflict silently: `malformed` when a
symbol names two units, when the two write one unit with different symbols, when a symbol names two kinds (D89), or when
the union is no vocabulary (a symbol of one is a dimension's name in the other). The same in either order. -/
def mergeDeclared (a b : Json) : Except String Json := do
  let some (ea, ta, na) ← declared a | return Json.str "malformed"
  let some (eb, tb, nb) ← declared b | return Json.str "malformed"
  for (t, u) in tb do
    if let some (_, v) := ta.find? (·.1 == t) then
      if v != u then return Json.str "malformed"
  let wa := writesOf na
  for (u, t) in writesOf nb do
    if let some (_, s) := wa.find? (·.1 == u) then
      if s != t then return Json.str "malformed"
  -- D89: a symbol naming two kinds is a conflict, as one naming two units; a kind one names, the union names
  let ka := declaredKinds a
  let kb := declaredKinds b
  for (t, k) in kb do
    if let some (_, k') := ka.find? (·.1 == t) then
      if k != k' then return Json.str "malformed"
  let kindOf (s : String) : Option String := ((ka ++ kb).find? (·.1 == s)).map (·.2)
  -- the union: the first's dimensions, then the second's; a dimension of both, its symbols then the other's new ones
  let mut union : List (String × List (String × Json)) := ea
  for (d, syms) in eb do
    match union.find? (·.1 == d) with
    | some (_, own) =>
      let more := syms.filter fun (s, _) => !own.any (·.1 == s)
      union := union.map fun (k, v) => if k == d then (k, v ++ more) else (k, v)
    | none => union := union ++ [(d, syms)]
  let unionJson := Json.arr (union.map fun (d, syms) =>
    Json.arr #[Json.str d, Json.arr (syms.map fun (s, v) => match kindOf s with
      | some k => Json.arr #[Json.str s, v, Json.str k]
      | none => Json.arr #[Json.str s, v]).toArray]).toArray
  declare unionJson

/-! ## Codec options (text.md, D64): what makes a codec, or why it is none -/

/-- The codecs: those vendored from units-golden (spec/codecs.json) and the specification's own
(spec/codec-rules.json), one record; a name in both files is an error, never an override. -/
def codecsOf (vendored own : Json) : Except String Json := do
  let .obj a := vendored | throw "spec/codecs.json: not a record"
  let .obj b := own | throw "spec/codec-rules.json: not a record"
  -- units-golden's codecs state `fractions` and `precision`, withdrawn for `write` (D79): read as its write, a
  -- precision for every dimension it names and fractions for the others; a codec stating neither writes nothing
  let migrate (e : Json) : Json := Id.run do
    let .obj o := e.getObjValD "options" | return e
    let frac := o.get? "fractions" == some (Json.bool true)
    let p := (o.get? "precision").getD .null
    let o := (o.erase "fractions").erase "precision"
    let w : Json :=
      if (p.getObjVal? "scale").isOk || (p.getObjVal? "significant").isOk then p
      else if let .obj kv := p then .obj (kv.insert "*" (Json.str "fraction"))
      else if frac then Json.str "fraction" else .null
    e.setObjVal! "options" (.obj (if w == .null then o else o.insert "write" w))
  let mut out := a.toList.foldl (fun m (k, v) => m.insert k (migrate v)) a
  for (k, v) in b.toList do
    if k == "about" then continue
    if a.contains k then throw s!"codec {k}: in spec/codecs.json and spec/codec-rules.json"
    out := out.insert k v
  -- a pair (D68): the first codec's writing and the second's reading, as one codec's options
  for (k, v) in out.toList do
    let .ok #[.str w, .str r] := (v.getObjValD "pair").getArr? | continue
    let some ew := out.get? w | throw s!"codec {k}: pairs {w}, which is no codec"
    let some er := out.get? r | throw s!"codec {k}: pairs {r}, which is no codec"
    let writing := match ew.getObjValD "options" with
      | .obj kv => Json.obj (kv.erase "read")
      | o => o
    let options := match er.getObjValD "options" |>.getObjValD "read" with
      | .null => writing
      | read => writing.setObjVal! "read" read
    out := out.insert k (v.setObjVal! "options" options)
  pure (.obj out)

/-- The group marks a codec may write (TW7): none, a space (U+0020, no-break U+00A0, narrow no-break U+202F, thin
U+2009), a point, a comma, an apostrophe (U+0027, U+2019). -/
def groupMarks : List String := ["", " ", "\u00A0", "\u202F", "\u2009", ".", ",", "'", "’"]

/-- What separates an amount and its unit (TW1, TW19): nothing, a space, a no-break or narrow no-break space. -/
def unitSpaces : List String := ["", " ", "\u00A0", "\u202F"]

/-- A character's case folded, for reading in any case: Basic Latin, Greek, the micro sign (to μ), the ohm, kelvin
and ångström signs (to ω, k, å). -/
def foldCase (c : Char) : Char :=
  if c.isUpper then c.toLower
  else if inRange c 0x391 0x3A9 then Char.ofNat (c.val.toNat + 0x20)
  else if c.val == 0xB5 then Char.ofNat 0x3BC
  else if c.val == 0x2126 then Char.ofNat 0x3C9
  else if c.val == 0x212A then 'k'
  else if c.val == 0x212B then Char.ofNat 0xE5
  else c

/-- Two symbols of a vocabulary that differ only by case and name different units: read in any case, they are one
text with two readings (TR23). -/
def caseCollision (us : Units) : Option (String × String) := Id.run do
  let mut seen : Std.HashMap String (String × (Dim × Rat)) := {}
  for (t, u) in us.toList do
    let k := t.map foldCase
    match seen.get? k with
    | some (o, v) => if v != u then return some (o, t)
    | none => seen := seen.insert k (t, u)
  none

/-- Why a codec's options make no codec on a vocabulary, or `none` when they make one: each option in its domain
(spec/options.json), the group mark not the decimal one, a precision of an integer scale, a known mode and a minimum of
decimals at most its scale, per dimension keyed in normal form; a compact unit not rounded coarser than units (TW21: a
value rounded to zero would be written in another unit); a preferred unit a symbol or unit of the vocabulary, of its
dimension, not starting like a number (TV1); reading in any case only where no two symbols differ by case alone. -/
def codecProblem (us : Units) (readingKeys : List String) (o : Json) (optionKeys : List String) : Option String := Id.run do
  -- a codec states only the options there are, as a reading does (D80): another key is refused, never ignored
  if let .obj kv := o then
    for (k, _) in kv.toList do
      if !optionKeys.contains k then return some s!"option {k}: unknown"
  let str (k : String) (d : String) : Option String := match o.getObjVal? k with
    | .ok (.str t) => some t | .ok _ => none | .error _ => some d
  let some decimal := str "decimal" "." | return some "decimal: not a text"
  let some group := str "group" "" | return some "group: not a text"
  if !["." , ","].contains decimal then return some s!"decimal {decimal}"
  if !groupMarks.contains group then return some s!"group {group}"
  if group == decimal then return some "the group mark is the decimal one"
  for (k, dom) in [("grouping", ["thousands", "indian"]), ("position", ["after", "before"]),
      ("negative", ["minus", "parentheses"])] do
    match str k dom.head! with
    | some v => if !dom.contains v then return some s!"{k} {v}"
    | none => return some s!"{k}: not a text"
  match str "space" " " with
  | some v => if !unitSpaces.contains v then return some s!"space {v}"
  | none => return some "space: not a text"
  -- readings: a name, or options over the lenient ones
  match o.getObjVal? "read" with
  | .error _ => pure ()
  | .ok (.str r) => if !["lenient", "strict"].contains r then return some s!"read {r}"
  | .ok (.obj kv) =>
    for (k, v) in kv.toList do
      if !readingKeys.contains k then return some s!"reading {k}: unknown"
      let ok := match k, v with
        | "excessDecimals", .str t => ["keep", "reject", "round"].contains t
        | "maximumExponent", j | "maximumLength", j => (j.getNat?).isOk
        | _, .bool _ => k != "excessDecimals" && k != "maximumExponent" && k != "maximumLength"
        | _, _ => false
      if !ok then return some s!"reading {k}: {v.compress}"
  | .ok _ => return some "read: neither a name nor options"
  let unitJ := o.getObjValD "unit"
  let compact := unitJ == Json.str "compact"
  let precisionOk (p : Json) : Option String := Id.run do
    -- significant digits (D77): a count of at least one, by a mode, with no scale nor minimum
    if let .ok n := p.getObjVal? "significant" then
      let .ok (k : Int) := n.getInt? | return some "precision significant: not an integer"
      if k < 1 then return some s!"precision significant {k}: fewer than one digit"
      if (p.getObjVal? "scale").isOk || (p.getObjVal? "minimum").isOk then
        return some "precision significant with a scale or a minimum"
      let some mode := str? p "mode" | return some "precision mode: not a text"
      if !modes.contains mode then return some s!"precision mode {mode}"
      return none
    let .ok (scale : Int) := p.getObjValAs? Int "scale" | return some "precision scale: not an integer"
    let some mode := str? p "mode" | return some "precision mode: not a text"
    if !modes.contains mode then return some s!"precision mode {mode}"
    if let .ok m := p.getObjVal? "minimum" then
      match m.getInt? with
      | .ok k => if k > scale then return some s!"precision minimum {k} past its scale {scale}"
      | .error _ => return some "precision minimum: not an integer"
    if compact && scale < 0 then return some s!"a compact unit rounded to a scale of {scale}, coarser than units"
    none
  -- D79: `fraction` or a precision, or one per dimension keyed in normal form with `*` for every other; a notation
  -- with none only reads
  let oneWrite (w : Json) : Option String :=
    if w == Json.str "fraction" then none
    else if (w.getObjVal? "scale").isOk || (w.getObjVal? "significant").isOk then precisionOk w
    else some s!"write {w.compress}: neither fraction nor a precision"
  match o.getObjVal? "write" with
  | .error _ | .ok .null => pure ()
  | .ok w =>
    if w == Json.str "fraction" || (w.getObjVal? "scale").isOk || (w.getObjVal? "significant").isOk then
      if let some e := oneWrite w then return some e
    else if let .obj kv := w then
      if !kv.contains "*" then return some "write per dimension: no `*` for the dimensions it does not name"
      for (k, v) in kv.toList do
        if k != "*" && k != "1" && ((readDim k).toOption.map Dim.text) != some k then return some s!"write key {k}"
        if let some e := oneWrite v then return some e
    else return some "write: neither fraction, a precision, nor one per dimension"
  match unitJ with
  | .null => pure ()
  -- `as-is`, the unit a value was written in, is no writing of the value (D78)
  | .str u => if !["compact", "base"].contains u then return some s!"unit {u}"
  | .obj kv =>
    for (k, v) in kv.toList do
      let some d := (if k == "1" then some ([] : Dim) else (readDim k).toOption.filter (fun (d : Dim) => d.text == k))
        | return some s!"unit key {k}: not a dimension in normal form"
      -- a symbol, or a ladder of them (D73): not empty, each unit named once
      let ts ← match v with
        | .str t => pure [t]
        | .arr js =>
          if js.isEmpty then return some s!"unit for {k}: an empty list"
          let mut ts : List String := []
          for j in js do
            let .str t := j | return some s!"unit for {k}: a list of texts"
            ts := ts ++ [t]
          pure ts
        | _ => return some s!"unit for {k}: neither a text nor a list"
      let mut factors : List Rat := []
      for t in ts do
        if let some c := t.front? then
          if digitChar c || "+-−–.,'’()".contains c then return some s!"unit {t} starts like a number"
        match unitOf us t with
        | .ok (ud, f) =>
          if ud != d then return some s!"unit {t} is not of {k}"
          if factors.contains f then return some s!"unit {t}: a unit the list names already"
          factors := factors ++ [f]
        | .error _ => return some s!"unit {t}: unknown"
  | _ => return some "unit: neither a choice nor units per dimension"
  -- read in any case: a codec whose reading has anyCase
  if (o.getObjValD "read").getObjValD "anyCase" == Json.bool true then
    if let some (x, y) := caseCollision us then return some s!"read in any case, {x} and {y} differ by case alone"
  none

/-- A unit operand: a unit's writing (`km/h`), or an expression: `unitOf` of a quantity (the unit that quantity
defines: positive only), `unitPow` (`n`), `unitMultiply`, `unitDivide`. -/
partial def unitExpr (voc : Voc) (level : Option String) (a : Json) : Except String (Dim × Rat) := do
  match a with
  | .str t => unitOf voc.units t
  | .obj _ =>
    let op := (str? a "op").getD ""
    let args := ((a.getObjValD "args").getArr?.toOption.getD #[]).toList
    match op, args with
    | "unitOf", [q] =>
      let (d, v) ← value voc level q
      if v ≤ 0 then throw "out-of-domain"
      pure (d, v)
    | "unitPow", [u] =>
      let (d, f) ← unitExpr voc level u
      let n : Rat ← match a.getObjValAs? Int "n", str? a "n" with
        | .ok n, _ => pure (n : Rat)
        | _, some t => match parseRat t with | some r => pure r | none => throw "malformed: no n"
        | _, _ => throw "malformed: no n"
      if n.den != 1 && level == some "integer-exponents" then throw "unsupported"
      if n.den == 1 then pure (Dim.pow d n, ratPow f n.num)
      else if f == 1 then pure (Dim.pow d n, 1)
      else throw "malformed: a fractional power of a unit with a factor other than 1"
    | "unitMultiply", [u, v] =>
      let (d, f) ← unitExpr voc level u
      let (e, g) ← unitExpr voc level v
      pure (Dim.mul d e, f * g)
    | "unitDivide", [u, v] =>
      let (d, f) ← unitExpr voc level u
      let (e, g) ← unitExpr voc level v
      pure (Dim.mul d e (-1), f / g)
    | _, _ => throw s!"malformed: {op} is not a unit expression"
  | _ => throw "malformed: not a unit"

/-- A reason raised while evaluating (`reason:r`, or a reason's literal) is the outcome; anything else is malformed. -/
def asOutcome (r : Except String Json) : Except String Json :=
  match r with
  | .error e =>
    if e.startsWith "reason:" then .ok (Json.str (e.drop 7).toString)
    else if reasons.contains e then .ok (Json.str e)
    else .error e
  | ok => ok

/-- The operations on a dimension, a unit, or a dimension check. -/
def evaluateDim (voc : Voc) (level : Option String) (c : Json) : Except String Json := asOutcome do
  let op := (str? c "op").getD ""
  let args := ((c.getObjValD "args").getArr?.toOption.getD #[]).toList
  -- a dimension's text, or a map of exponents by base dimension
  let dimOf : Except String Dim := match str? c "text", c.getObjVal? "exponents" with
    | some t, _ => readDim t
    | none, .ok (.obj kv) => do
      let mut es : List (String × Rat) := []
      for (k, v) in kv.toList do
        let .ok i := v.getInt? | throw "malformed: an exponent is an integer"
        if !dimNameOk k then throw "refused"
        es := es ++ [(k, (i : Rat))]
      pure (Dim.norm es)
    | _, _ => throw "malformed: no dimension"
  let target : Except String Dim := match str? c "dimension" with
    | some t => readDim t
    | none => throw "malformed: no dimension"
  match op with
  | "dimension" | "exponent" =>
    let d ← dimOf
    -- a level of integer exponents cannot hold a fractional one: unsupported, before any other reason
    if level == some "integer-exponents" && d.any (·.2.den != 1) then throw "unsupported"
    if op == "dimension" then return dimJson d
    let some base := str? c "base" | throw "malformed: no base"
    let e := ((d.find? (·.1 == base)).map (·.2)).getD 0
    if e.den != 1 then throw "malformed: a fractional exponent"
    pure (toJson e.num)
  | "scale" =>
    -- the exponent of a power of ten: an integer; a number that is not one is outside the domain
    let some t := str? c "text" | throw "malformed: no text"
    match t.toInt? with
    | some n => pure (toJson n)
    | none => throw "out-of-domain"
  | "dimensionProduct" =>
    -- the product of any number of dimensions, the empty one the identity: the group's own fold
    let mut p : Dim := []
    for a in args do
      let .str t := a | throw "malformed: a dimension is a text"
      let d ← readDim t
      -- a fractional exponent is what a level of integer exponents lacks, as for `dimension`
      if level == some "integer-exponents" && d.any (·.2.den != 1) then throw "unsupported"
      p := Dim.mul p d
    pure (dimJson p)
  | "dimensionEquals" =>
    -- two dimensions are one when their normal forms are: the free abelian group has one normal form per element,
    -- whatever a host's hash says of two distinct ones
    let [.str a, .str b] := args | throw "malformed: two dimensions, as texts"
    let x ← readDim a
    let y ← readDim b
    if level == some "integer-exponents" && (x ++ y).any (·.2.den != 1) then throw "unsupported"
    pure (toJson (x == y))
  | "fromDuration" =>
    -- a host's duration (D75): its time, in seconds; one of unbounded length, which a host's time type may hold, has
    -- no value
    let [a] := args | throw "malformed: one duration"
    match a with
    | .str _ =>
      let (d, v) ← value voc level a
      if d != [("s", 1)] then throw "malformed: a duration is a time"
      pure (valJson d v)
    | _ => if str? a "duration" == some "unbounded" then throw "out-of-range" else throw "malformed: a duration"
  | "toDuration" =>
    -- a time as a host's duration (D76): whole nanoseconds, at most 2^63 − 1 of them either way; another time has no
    -- duration, out-of-range. The duration's time is the outcome
    let [a] := args | throw "malformed: one time"
    let (d, v) ← value voc level a
    if d != [("s", 1)] then throw "malformed: a duration is a time"
    let ns := v * 1000000000
    if ns.den != 1 || ns.num.natAbs > 9223372036854775807 then throw "out-of-range"
    pure (valJson d v)
  | "generate" =>
    -- values generated for a range (D75): the range, exact, which a runner holds each value it generates to; in a
    -- fixed unit, or written by a codec, when the case names one
    let [g] := args | throw "malformed: one range"
    let bound (k : String) : Except String (Option (Dim × Rat)) := match g.getObjVal? k with
      | .ok (.str t) => do pure (some (← value voc level (.str t)))
      | _ => pure none
    let lo ← bound "minimum"
    let hi ← bound "maximum"
    let fixed ← match str? g "unit" with
      | some u => do pure (some (← unitExpr voc level (.str u)))
      | none => pure none
    let dims := [lo.map (·.1), hi.map (·.1), fixed.map (·.1)].filterMap id
    if dims.any (· != dims.headD []) then throw "malformed: a range of two dimensions"
    let exclusive (k : String) : Bool := g.getObjValD k == Json.bool true
    if let (some (_, a), some (_, b)) := (lo, hi) then
      if a > b || (a == b && (exclusive "exclusiveMinimum" || exclusive "exclusiveMaximum")) then
        throw "malformed: an empty range"
    let mut out : List (String × Json) := []
    if let some (d, v) := lo then
      out := out ++ [("minimum", valJson d v), ("exclusiveMinimum", toJson (exclusive "exclusiveMinimum"))]
    if let some (d, v) := hi then
      out := out ++ [("maximum", valJson d v), ("exclusiveMaximum", toJson (exclusive "exclusiveMaximum"))]
    if let some u := str? g "unit" then out := out ++ [("unit", Json.str u)]
    if let some k := str? g "codec" then
      let .ok e := voc.codecs.getObjVal? k | throw s!"malformed: no codec {k}"
      if e.getObjValD "valid" == Json.bool false then throw s!"malformed: codec {k} is invalid"
      -- a codec writing nothing states its `write` in the range's options (D79)
      let opts := g.getObjValD "options"
      if (e.getObjValD "options").getObjValD "write" == .null && opts.getObjValD "write" == .null then
        throw s!"malformed: codec {k} states no write (D79)"
      out := out ++ [("codec", Json.str k)] ++ (if opts == .null then [] else [("options", opts)])
    pure (Json.mkObj [("within", Json.mkObj out)])
  | "unitOf" | "unitPow" | "unitMultiply" | "unitDivide" => pure (unitJson (← unitExpr voc level c))
  | "unitText" =>
    let [u] := args | throw "malformed: one unit"
    let (d, f) ← unitExpr voc level u
    pure (Json.mkObj [("text", unitText d f)])
  | "canonicalText" =>
    let [q] := args | throw "malformed: one quantity"
    let (d, v) ← value voc level q
    pure (Json.mkObj [("text", canonicalText d v)])
  | "unitEquals" =>
    let [u, v] := args | throw "malformed: two units"
    let x ← unitExpr voc level u
    -- a unit equals only a unit: a text, a number or a quantity is never one
    if (v.getObjVal? "foreign").isOk then return toJson false
    let y ← unitExpr voc level v
    pure (toJson (x == y))
  | "hasDimension" | "refine" =>
    let [q] := args | throw "malformed: one quantity"
    let (d, v) ← value voc level q
    let t ← target
    if op == "hasDimension" then return toJson (d == t)
    if d == t then pure (valJson d v) else throw "refused"
  | "refineUnit" =>
    let [u] := args | throw "malformed: one unit"
    let x ← unitExpr voc level u
    let t ← target
    if x.1 == t then pure (unitJson x) else throw "refused"
  | _ => throw s!"malformed: {op}"

/-- The quotients, which the level `decimal-in-base` holds as decimals in the base unit when asked in no unit: a
division, a power (an inverse), a ratio, and the statistics dividing by a count. spec/properties.json names the same
(a drift check). -/
def quotientOps : List String := ["divide", "pow", "ratio", "mean", "variance", "sampleVariance", "stdev"]

/-- At `decimal-in-base`, a quotient asked in no unit whose value has no finite decimal: `non-terminating` when it is
rational, `irrational` when it is not. -/
def inBase (level : Option String) (c : Json) (r : Json) : Json :=
  if level != some "decimal-in-base" || !quotientOps.contains ((str? c "op").getD "") || (str? c "unit").isSome then r
  else match str? r "value" with
    | some t =>
      if (t.splitOn "π").length > 1 then "irrational"
      else match parseRat t with
        | some v => if isDecimal v then r else "non-terminating"
        | none => r
    | none => r

/-- The operations `evaluateCase` evaluates without the level: a declaration, a merge, a reading under a codec. -/
def levelFree : List String := ["declare", "merge", "read", "encode"]

/-- Whether a definition holds a value its host fails to read: `{"host": "fails"}`, anywhere in it (D75). -/
partial def hostFails : Json → Bool
  | .obj kv => kv.toList.any (fun (k, v) => (k == "host" && v == Json.str "fails") || hostFails v)
  | .arr xs => xs.any hostFails
  | _ => false

/-- Any case: a sequence on its model, or an operation. -/
partial def evaluateCase (voc : Voc) (level : Option String) (c : Json) : Except String Json :=
  if str? c "op" == some "sequence" then
    if level == some "no-state" then pure "unsupported" else runSequence voc level c
  else if str? c "op" == some "view" then do
    -- the optional and result views of an outcome keep it: a reason is none, or the failure with that reason; a
    -- value is some, or the success, unchanged
    let some inner := ((c.getObjValD "args").getArr?.toOption.getD #[])[0]? | throw "malformed: no operation to view"
    let o ← evaluateCase voc level inner
    let reason := match o with | .str _ => true | _ => false
    if o == Json.str "unsupported" then return o
    match str? c "view" with
    | some "option" => pure (Json.mkObj [("option", if reason then Json.null else o)])
    | some "result" => pure (Json.mkObj [(if reason then "failure" else "success", o)])
    | _ => throw "malformed: a view is option or result"
  else if dimOps.contains ((str? c "op").getD "") then evaluateDim voc level c
  else if str? c "op" == some "declare" then do
    let some d := ((c.getObjValD "args").getArr?.toOption.bind (·[0]?)) | throw "malformed: declare takes a definition"
    -- a definition the host fails to read (D75: a property that fails when read): the host's failure is the outcome,
    -- as it is, never a refusal of the specification's
    if hostFails d then return Json.mkObj [("propagates", Json.str "the host's own failure")]
    declare d
  else if str? c "op" == some "merge" then do
    if (c.getObjVal? "codecs").isOk then voc.merger c else
    let .ok #[a, b] := (c.getObjValD "args").getArr? | throw "malformed: merge takes two definitions"
    mergeDeclared a b
  else if str? c "op" == some "read" then voc.reader c
  else if str? c "op" == some "encode" then voc.encoder c
  else if roundingOps.contains ((str? c "op").getD "") && (match c.getObjVal? "scale" with
      | .ok (.num _) => (c.getObjValAs? Int "scale").isOk == false | _ => false) then do
    -- a rounding's scale is a count of decimals, an integer: another number is outside the domain, after the reasons that
    -- precede it (a refusal), and with no value in view the other reasons give way to it
    let o ← evaluateCase voc level (c.setObjVal! "scale" (toJson (0 : Nat)))
    pure (if o == Json.str "refused" || o == Json.str "unsupported" then o else Json.str "out-of-domain")
  else
    let args := (c.getObjValD "args").getArr?.toOption.getD #[]
    (if extOps.contains ((str? c "op").getD "") || args.any isComplexArg then evaluateExt voc level c
    else evaluate voc level c).map (inBase level c)

/-- The levels at which a case's outcome differs from the theory's, with the outcome accepted there. -/
def levelsOf (voc : Voc) (c : Json) (theory : Json) : List (String × Json) :=
  let differs (o : Except String Json) : Option Json := match o with
    | .ok o => if o != theory then some o else none
    | .error _ => none
  -- the operations evaluated without the level (evaluateCase): one evaluation stands for every level
  if levelFree.contains ((str? c "op").getD "") then
    match differs (evaluateCase voc none c) with
    | some o => levels.map (·, o)
    | none => []
  else levels.filterMap fun l => (differs (evaluateCase voc (some l) c)).map (l, ·)

end Spec
