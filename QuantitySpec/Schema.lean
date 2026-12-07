/-
`validate <schema.json> <file.jsonl>...`: every line of each file against a JSON Schema (draft 2020-12), in the subset
the specification's schemas use: type, enum, const, anyOf, $ref to $defs, required, properties, additionalProperties,
minProperties, maxProperties, items, minItems, minimum, and formats checked with the oracle's own parsers:
`rational` (an integer or a reduced fraction) and `exact-value` (that, or a value of ℚ(π)), each in its canonical text.
`positive-rational`, `integer-digits`, `natural-digits`, `regression-id`, `scalar-text` (a decimal, or NaN or an infinity) and `date` (a proleptic Gregorian YYYY-MM-DD). `pattern` itself is not read: every pattern stands beside a
format that checks it, or under one (lake exe docs refuses a pattern with none). An unknown format fails. Exit 1 if
a line fails.
-/
import Lean.Data.Json
import QuantitySpec.Oracle

open Lean

namespace Spec.Schema

def canonicalRational (t : String) : Bool := match parseRat t with
  | some r => ratText r == t
  | none => false

def canonicalExact (t : String) : Bool :=
  canonicalRational t || match Reals.Sym.parse t parseRat with
    | some s => s.text == t
    | none => false

/-- A positive rational as `in` writes it: digits not all zero, then `/` and digits not led by zero. -/
def positiveRational (t : String) : Bool :=
  let digits (x : String) := !x.isEmpty && x.all Char.isDigit
  match t.splitOn "/" with
  | [n] => digits n && n.any (· != '0')
  | [n, d] => digits n && n.any (· != '0') && digits d && !d.startsWith "0"
  | _ => false

/-- An integer's digits, with an optional minus sign. -/
def integerDigits (t : String) : Bool :=
  let b := if t.startsWith "-" then (t.drop 1).toString else t
  !b.isEmpty && b.all Char.isDigit

/-- Digits alone: a natural number of any size. -/
def naturalDigits (t : String) : Bool :=
  !t.isEmpty && t.all Char.isDigit

/-- A scalar's text: a decimal (digits, a fraction after a point, a minus sign), or `NaN`, `Infinity`, `-Infinity`. -/
def scalarText (t : String) : Bool :=
  ["NaN", "Infinity", "-Infinity"].contains t ||
    ((parseRat t).isSome && t.all fun c => c.isDigit || c == '-' || c == '.')

/-- `R` and four digits. -/
def regressionId (t : String) : Bool :=
  t.length == 5 && t.startsWith "R" && (t.drop 1).toString.all Char.isDigit

partial def check (root : Json) (s : Json) (j : Json) (path : String) : List String := Id.run do
  match s with
  | .bool true => return []
  | .bool false => return [s!"{path}: not allowed"]
  | _ => pure ()
  let mut errs : List String := []
  if let .ok r := s.getObjValAs? String "$ref" then
    let name := (r.drop "#/$defs/".length).toString
    match (root.getObjValD "$defs").getObjVal? name with
    | .ok d => errs := errs ++ check root d j path
    | .error _ => errs := errs ++ [s!"{path}: no definition {r}"]
  if let .ok t := s.getObjValAs? String "type" then
    let fits := match t, j with
      | "string", .str _ | "boolean", .bool _ | "null", .null | "object", .obj _ | "array", .arr _ | "number", .num _ => true
      | "integer", .num _ => j.getInt?.isOk
      | _, _ => false
    if !fits then return errs ++ [s!"{path}: not {t}: {j.compress}"]
  if let .ok (.arr vs) := s.getObjVal? "enum" then
    if !vs.contains j then errs := errs ++ [s!"{path}: {j.compress} not one of {(Json.arr vs).compress}"]
  if let .ok c := s.getObjVal? "const" then
    if c != j then errs := errs ++ [s!"{path}: {j.compress} is not {c.compress}"]
  if let .ok (.arr alts) := s.getObjVal? "anyOf" then
    let results := alts.toList.map fun a => check root a j path
    if !results.any (·.isEmpty) then
      -- the alternative that came closest
      let best := (results.foldl (fun b r => if b.isEmpty || r.length < b.length then r else b) [])
      errs := errs ++ [s!"{path}: matches no alternative ({best.headD "?"})"]
  if let .ok f := s.getObjValAs? String "format" then
    if let .str t := j then
      let fine := match f with
        | "rational" => canonicalRational t
        | "exact-value" => canonicalExact t
        | "positive-rational" => positiveRational t
        | "integer-digits" => integerDigits t
        | "natural-digits" => naturalDigits t
        | "regression-id" => regressionId t
        | "date" => (dateOf t).isSome && t.length == 10
        | "scalar-text" => scalarText t
        | _ => false
      if !fine then errs := errs ++ [s!"{path}: {t} is not a canonical {f}"]
  if let .obj kv := j then
    match field? (α := List String) s "required" with
    | .error e => errs := errs ++ [s!"{path}: the schema's required: {e}"]
    | .ok req => for r in req.getD [] do
        if !kv.contains r then errs := errs ++ [s!"{path}: no {r}"]
    let props := s.getObjValD "properties"
    for (k, v) in kv.toList do
      match props.getObjVal? k with
      | .ok ps => errs := errs ++ check root ps v s!"{path}.{k}"
      | .error _ => match s.getObjVal? "additionalProperties" with
        | .ok ap => errs := errs ++ check root ap v s!"{path}.{k}"
        | .error _ => pure ()
    if let .ok n := s.getObjValAs? Nat "minProperties" then
      if kv.size < n then errs := errs ++ [s!"{path}: fewer than {n} properties"]
    if let .ok n := s.getObjValAs? Nat "maxProperties" then
      if kv.size > n then errs := errs ++ [s!"{path}: more than {n} properties"]
  if let .arr xs := j then
    if let .ok n := s.getObjValAs? Nat "minItems" then
      if xs.size < n then errs := errs ++ [s!"{path}: fewer than {n} items"]
    if let .ok it := s.getObjVal? "items" then
      let mut i := 0
      for x in xs do
        errs := errs ++ check root it x s!"{path}[{i}]"
        i := i + 1
  if let .ok m := s.getObjValAs? Int "minimum" then
    if let .ok v := j.getInt? then
      if v < m then errs := errs ++ [s!"{path}: {v} below {m}"]
  return errs

def main (args : List String) : IO UInt32 := do
  let schemaPath :: files := args | IO.eprintln "usage: validate <schema.json> <file.jsonl>..."; return 2
  let schema ← match Json.parse (← IO.FS.readFile schemaPath) with
    | .ok j => pure j
    | .error e => throw (IO.userError s!"{schemaPath}: {e}")
  let mut failed := 0
  for f in files do
    let mut n := 0
    let mut bad := 0
    for line in (← IO.FS.readFile f).splitOn "\n" do
      if line.all Char.isWhitespace then continue
      n := n + 1
      match Json.parse line with
      | .error e => bad := bad + 1; if bad ≤ 5 then IO.eprintln s!"{f}:{n}: {e}"
      | .ok j =>
        let errs := check schema schema j ""
        if !errs.isEmpty then
          bad := bad + 1
          if bad ≤ 5 then IO.eprintln s!"{f}:{n}: {errs.headD ""}"
    IO.println s!"{f}: {n - bad} of {n} valid against {schemaPath}"
    failed := failed + bad
  return (if failed == 0 then 0 else 1)

end Spec.Schema

def main (args : List String) : IO UInt32 := Spec.Schema.main args
