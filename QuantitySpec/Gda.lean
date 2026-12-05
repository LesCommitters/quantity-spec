/-
Anchors from Mike Cowlishaw's General Decimal Arithmetic testcases (decTest, version 2.62): the lines whose result is
exact, as known results from the field. `gda <decTest dir> <out.jsonl>`.

The testcases are copyright Mike Cowlishaw and IBM, all rights reserved, and offered as beta, "they may contain
errors": they are fetched, pinned by checksum, never committed (tools/fetch-gda.sh), and a disagreement with the
oracle is adjudicated (spec/anchors/disputes.jsonl), never settled by either side alone.

A line is taken when its operands and result are finite and it raises no condition, so precision played no part:
the result is the exact one. Three exceptions, each part of the operation's meaning: `quantize` rounds by design
(`Inexact`, `Rounded` allowed), and `divide` by zero (`Division_by_zero`, `Division_undefined`: both
`division-by-zero` here, as the spec merges them), and the `add` and `multiply` lines of
`rounding.decTest` (`Inexact`, `Rounded`), taken as the exact result rounded to the precision's quantum.
-/
import Lean.Data.Json
import QuantitySpec.Oracle

open Lean

namespace Spec.Gda

/-- A finite number as written: its digits (with sign) and exponent, `1.25E+3` as `125` and `1`. -/
def number? (t : String) : Option (String × Int) := do
  let (sign, body) := if t.startsWith "-" then ("-", (t.drop 1).toString)
    else if t.startsWith "+" then ("", (t.drop 1).toString) else ("", t)
  let (mant, exp) ← match body.splitOn "E", body.splitOn "e" with
    | [m, e], _ => pure (m, ← (if e.startsWith "+" then (e.drop 1).toString else e).toInt?)
    | _, [m, e] => pure (m, ← (if e.startsWith "+" then (e.drop 1).toString else e).toInt?)
    | _, _ => pure (body, 0)
  let (ip, fp) ← match mant.splitOn "." with
    | [i] => pure (i, "")
    | [i, f] => pure (i, f)
    | _ => none
  let ds := ip ++ fp
  if ds.isEmpty || !ds.all Char.isDigit then none
  let ds := (ds.dropWhile (· == '0')).toString
  pure (sign ++ (if ds.isEmpty then "0" else ds), exp - fp.length)

def ratOf (n : String × Int) : Rat := (n.1.toInt! : Rat) * pow10 n.2

/-- A line's tokens: words, or quoted with `'` or `"`; `--` starts a comment outside quotes. -/
partial def tokens (s : String) : List String :=
  let rec go (cs : List Char) (cur : String) (acc : List String) (q : Option Char) : List String :=
    match cs, q with
    | [], _ => (if cur.isEmpty then acc else acc ++ [cur])
    | c :: rest, some qc => if c == qc then go rest cur acc none else go rest (cur.push c) acc q
    | '-' :: '-' :: _, none => (if cur.isEmpty then acc else acc ++ [cur])
    | c :: rest, none =>
      if c == '\'' || c == '"' then go rest cur acc (some c)
      else if c.isWhitespace then go rest "" (if cur.isEmpty then acc else acc ++ [cur]) none
      else go rest (cur.push c) acc none
  go s.toList "" [] none

def modeOf : String → Option String
  | "ceiling" => some "ceil" | "floor" => some "floor" | "down" => some "to-zero" | "up" => some "from-zero"
  | "half_up" => some "half-from-zero" | "half_down" => some "half-to-zero" | "half_even" => some "half-even"
  | _ => none

/-- Operands and results kept small enough for every implementation's exact arithmetic. -/
def small (n : String × Int) : Bool := n.1.length ≤ 200 && n.2.natAbs ≤ 1000

def arg (n : String × Int) : Json :=
  Json.mkObj [("digits", n.1), ("exponent", toJson n.2), ("unit", "m")]

def text (n : String × Int) : String := s!"{n.1}e{n.2} m"

def files : List (String × String) :=
  [("add", "sum"), ("subtract", "subtract"), ("multiply", "multiply"), ("divide", "divide"), ("compare", "compare"),
   ("max", "max"), ("min", "min"), ("quantize", "round"), ("power", "pow")]

def value (dim : String) (v : Rat) : Json := Json.mkObj [("dimension", dim), ("value", ratText v)]

/-- One line as an anchor, or why not. -/
def anchor (gop op mode : String) (ts : List String) : Except String Json := do
  let some i := ts.findIdx? (· == "->") | throw "no result"
  let id := ts.headD ""
  let args := (ts.drop 2).take (i - 2)
  let some res := ts[i + 1]? | throw "no result"
  let conds := (ts.drop (i + 2)).map String.toLower
  let allowed := match gop with
    | "quantize" => ["inexact", "rounded"]
    | "divide" => ["division_by_zero", "division_undefined"]
    | _ => []
  if !conds.all allowed.contains then throw "a condition: precision or range played a part"
  let some ns := args.mapM number? | throw "a non-finite operand"
  if !ns.all small then throw "an operand too large"
  let case (fields : List (String × Json)) (about : String) : Json :=
    Json.mkObj ([("about", Json.str s!"{id}: {about}"), ("op", Json.str op)] ++ fields)
  let byZero := conds.contains "division_by_zero" || conds.contains "division_undefined"
  let result? := number? res
  if !byZero then
    let some r := result? | throw "a non-finite result"
    if !small r then throw "a result too large"
  let r := (result?.map ratOf).getD 0
  let (c, e) ← match gop, ns with
    | "add", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"{text a} + {text b}", value "m" r)
    | "subtract", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"{text a} - {text b}", value "m" r)
    | "multiply", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"{text a} × {text b}", value "m^2" r)
    | "divide", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"{text a} ÷ {text b}",
        if byZero then Json.str "division-by-zero" else value "1" r)
    | "compare", [a, b] => do
      let some k := res.toInt? | throw "a non-numeric comparison"
      pure (case [("args", Json.arr #[arg a, arg b])] s!"{text a} compared with {text b}", toJson k)
    | "max", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"max of {text a} and {text b}", value "m" r)
    | "min", [a, b] => pure (case [("args", Json.arr #[arg a, arg b])] s!"min of {text a} and {text b}", value "m" r)
    | "quantize", [a, q] => do
      let some m := modeOf mode | throw s!"rounding {mode} has no equivalent"
      let quantum := ("1", q.2)
      pure (case [("args", Json.arr #[arg a, arg quantum]), ("mode", Json.str m)]
        s!"{text a} rounded to {text quantum}, {m}", value "m" r)
    | "power", [a, n] => do
      if n.2 < 0 then throw "a non-integer exponent"
      let k := ratOf n
      if k.den != 1 || k.num.natAbs > 20 then throw "an exponent not a small integer"
      let dim := if k.num == 0 then "1" else if k.num == 1 then "m" else s!"m^{k.num}"
      pure (case [("args", Json.arr #[arg a]), ("n", toJson k.num)] s!"{text a} to the power {k.num}", value dim r)
    | _, _ => throw "unexpected arguments"
  pure (Json.mkObj [("id", Json.str id), ("source", "gda-dectest"), ("case", c), ("expect", e)])

/-- A rational with a finite decimal form as digits and an exponent, trailing zeros stripped. -/
def digitsOf (v : Rat) : Option (String × Int) := Id.run do
  if v == 0 then return some ("0", 0)
  -- v = n / d with d = 2^a 5^b: scale by 10^k, k the larger of a and b
  let mut d := v.den
  let mut k : Nat := 0
  while d % 10 == 0 do d := d / 10; k := k + 1
  while d % 2 == 0 do d := d / 2; k := k + 1
  while d % 5 == 0 do d := d / 5; k := k + 1
  if d != 1 then return none
  let mut n : Int := (v * pow10 k).num
  let mut e : Int := -k
  while n % 10 == 0 do n := n / 10; e := e + 1
  return some (toString n, e)

/-- A `rounding.decTest` line, `add` or `multiply` at a precision: the exact result rounded to the precision's
quantum, `10^(adjusted exponent - precision + 1)`, as a `round` anchor. -/
def roundingAnchor (precision : Nat) (mode : String) (ts : List String) : Except String Json := do
  let some i := ts.findIdx? (· == "->") | throw "no result"
  let id := ts.headD ""
  let gop := ts[1]!
  let conds := (ts.drop (i + 2)).map String.toLower
  if !conds.all (["inexact", "rounded"].contains ·) then throw "a condition other than rounding"
  let some m := modeOf mode | throw s!"rounding {mode} has no equivalent"
  let some [a, b] := ((ts.drop 2).take (i - 2)).mapM number? | throw "operands"
  let some r := (ts[i + 1]?).bind number? | throw "result"
  if ![a, b, r].all small then throw "too large"
  let x := match gop with | "add" => ratOf a + ratOf b | _ => ratOf a * ratOf b
  if x == 0 then throw "zero"
  let some xd := digitsOf x | throw "not decimal"
  let adjusted : Int := xd.1.length - (if xd.1.startsWith "-" then 1 else 0) - 1 + xd.2
  let q : Int := adjusted - precision + 1
  let dim := if gop == "add" then "m" else "m^2"
  let unit := if gop == "add" then "m" else "m^2"
  let w : Json := Json.mkObj [("digits", xd.1), ("exponent", toJson xd.2), ("unit", unit)]
  let quantum : Json := Json.mkObj [("digits", "1"), ("exponent", toJson q), ("unit", unit)]
  let c := Json.mkObj [("about", Json.str s!"{id}: {xd.1}e{xd.2} {unit} ({gop} {a.1}e{a.2}, {b.1}e{b.2}) rounded to 1e{q} {unit}, {m}"),
    ("op", "round"), ("args", Json.arr #[w, quantum]), ("mode", Json.str m)]
  pure (Json.mkObj [("id", Json.str id), ("source", "gda-dectest"), ("case", c),
    ("expect", Json.mkObj [("dimension", dim), ("value", ratText (ratOf r))])])

def main (args : List String) : IO UInt32 := do
  let [dir, out] := args | IO.eprintln "usage: gda <decTest dir> <out.jsonl>"; return 2
  let mut lines : Array String := #[]
  for (gop, op) in files do
    let mut mode := "half_up"
    let mut taken := 0
    let mut skipped := 0
    for line in (← IO.FS.readFile (System.FilePath.mk dir / s!"{gop}.decTest")).splitOn "\n" do
      let ts := tokens line
      match ts with
      | [k, v] => if k.toLower == "rounding:" then mode := v.toLower
      | _ =>
        if ts.length ≥ 4 && ts[1]! == gop && ts.contains "->" then
          match anchor gop op mode ts with
          | .ok j => lines := lines.push j.compress; taken := taken + 1
          | .error _ => skipped := skipped + 1
    IO.println s!"{gop}: {taken} taken, {skipped} skipped"
  -- rounding.decTest: every mode with an equivalent (05up has none), at precisions 1 to 10
  let mut mode := "half_up"
  let mut precision := 9
  let mut taken := 0
  let mut skipped := 0
  for line in (← IO.FS.readFile (System.FilePath.mk dir / "rounding.decTest")).splitOn "\n" do
    let ts := tokens line
    match ts with
    | [k, v] =>
      if k.toLower == "rounding:" then mode := v.toLower
      if k.toLower == "precision:" then precision := v.toNat!
    | _ =>
      if ts.length ≥ 4 && (ts[1]! == "add" || ts[1]! == "multiply") && ts.contains "->" then
        match roundingAnchor precision mode ts with
        | .ok j => lines := lines.push j.compress; taken := taken + 1
        | .error _ => skipped := skipped + 1
  IO.println s!"rounding: {taken} taken, {skipped} skipped"
  IO.FS.writeFile out (String.join (lines.toList.map (· ++ "\n")))
  return 0

end Spec.Gda

def main (args : List String) : IO UInt32 := Spec.Gda.main args
