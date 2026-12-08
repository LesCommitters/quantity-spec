import QuantitySpec.Read

/-!
# Writing a value under a codec (text.md section 4, TW1 to TW25)

The writer of `encode` cases: a quantity, read as the plain codec reads it and held in its unit, written by a codec:
its unit chosen (TW22) and named (TW23), its amount rounded only by the precision (TW20) or written as a fraction
(TW24), its digits grouped (TW7 to TW10), and laid out with the unit after or before it and its sign (TW1, TW17 to
TW19). A text longer than the codec reads is refused (TW25).
-/

open Lean

namespace Spec.Write

open Spec.Read

/-- A unit's writing (TW23): the symbol that writes it (D62), else its plainest composition, else, coherent, the
normal form; none for a unit nothing writes. -/
def unitName (voc : Voc) (d : Dim) (f : Rat) : Option String := Id.run do
  if d.isEmpty && f == 1 then
    if let some (s, _, _) := voc.names.find? (fun (_, de, fe) => de.isEmpty && fe == 1) then return some s
    return some ""
  if let some (s, _, _) := voc.names.find? (fun (_, de, fe) => de == d && fe == f) then return some s
  if f == 1 then return some d.text
  if let some (_, _, t) := (compositions voc d).find? (·.1 == f) then return some t
  none

/-- The precision a codec writes a dimension with (`precision`, one or per dimension). -/
def precisionOf (c : Codec) (d : Dim) : Option (Int × String × Option Int) := do
  let p := if (c.precision.getObjVal? "scale").isOk then c.precision else c.precision.getObjValD d.text
  let .ok (s : Int) := p.getObjValAs? Int "scale" | none
  let m := (p.getObjValAs? Int "minimum").toOption
  some (s, (str? p "mode").getD "half-even", m)

/-- An amount rounded to `s` decimals by a mode. -/
def roundTo (a : Rat) (s : Int) (mode : String) : Rat := (roundMode (a * pow10 s) mode : Rat) / pow10 s

/-- Integer digits grouped by the codec's mark (TW7, TW9, TW10). -/
def grouped (c : Codec) (ds : String) : String := Id.run do
  let some g := c.group | return ds
  let cs := ds.toList
  if cs.length ≤ 3 then return ds
  let n := cs.length
  -- a mark before the digit at `i`, counting from the right: thousands every three; indian, the last three then twos
  let mut out : List Char := []
  let mut i := 0
  for ch in cs do
    let boundary := if c.indian then i == n - 3 || (i < n - 3 && (n - 3 - i) % 2 == 0)
      else (n - i) % 3 == 0
    if i > 0 && boundary then out := out ++ [g]
    out := out ++ [ch]
    i := i + 1
  String.ofList out

/-- A non-negative decimal amount's digits: grouped integer, the codec's decimal mark, `decimals` digits at least
(TW5 to TW8, TW20). -/
def decimalDigits (c : Codec) (a : Rat) (atLeast : Nat) : Option String := Id.run do
  -- the decimals of the amount: the least `k` with `a · 10^k` an integer
  let mut places := 0
  let mut x := a
  while x.den != 1 do
    if places > 100000 then return none
    x := x * 10
    places := places + 1
  let k := max places atLeast
  let n := (a * pow10 k).num.natAbs
  let digits := toString n
  let digits := String.ofList (List.replicate (k + 1 - min (k + 1) digits.length) '0') ++ digits
  let cut := digits.length - k
  let intPart := String.ofList (digits.toList.take cut)
  let decPart := String.ofList (digits.toList.drop cut)
  return some (grouped c intPart ++ (if k == 0 then "" else String.singleton c.decimal ++ decPart))

/-- Whether `a` has a finite decimal. -/
def finite (a : Rat) : Bool := Id.run do
  let mut q := a.den
  while q % 2 == 0 do q := q / 2
  while q % 5 == 0 do q := q / 5
  q == 1

/-- The amount's text, unsigned: rounded by the precision, exact, or a reduced fraction; or why it has none. -/
def amountText (c : Codec) (d : Dim) (a : Rat) : Except String String := do
  let a := if a < 0 then -a else a
  match precisionOf c d with
  | some (s, mode, minimum) =>
    let r := roundTo a s mode
    -- `scale` decimals written, trailing zeros kept, or down to `minimum` decimals
    let keep : Nat := match minimum with
      | some m => if m < 0 then 0 else m.toNat
      | none => if s < 0 then 0 else s.toNat
    let some t := decimalDigits c r keep | throw "out-of-range"
    pure t
  | none =>
    if finite a then
      let some t := decimalDigits c a 0 | throw "out-of-range"
      pure t
    else if c.fractions then pure s!"{a.num.natAbs}/{a.den}"
    else throw "non-terminating"

/-- A ladder of units (D73): the largest listed keeping the amount at least one, the smallest listed when none does;
zero in the base unit when the list names it, as `compact` writes it, else in the smallest listed. -/
def ladderUnit (cands : List (Rat × String)) (v : Rat) : Rat × String := Id.run do
  let a := if v < 0 then -v else v
  let some first := cands.head? | return (1, "")
  if v == 0 then if let some b := cands.find? (·.1 == 1) then return b
  let mut smallest := first
  let mut best : Option (Rat × String) := none
  for c in cands do
    if c.1 < smallest.1 then smallest := c
    if a ≥ c.1 && (best.all fun b => decide (b.1 < c.1)) then best := some c
  return best.getD smallest

/-- A quantity held in a unit, written by a codec (TW1 to TW25): the text, or why there is none. -/
def encodeText (voc : Voc) (c : Codec) (o : Json) (d : Dim) (v : Rat) (held : Rat) (reader : Option Voc := none) :
    Except String String := do
  -- the unit (TW22): as held, the base unit, compact, or the one preferred for the dimension
  let unitJ := o.getObjValD "unit"
  let (f, name) ← match unitJ with
    | .str "base" => pure (1, unitName voc d 1)
    | .str "compact" =>
      -- judged on the amount as written: rounded, the unit chosen again until it holds (`999.6 m` is `1 km`)
      let first := compactUnit voc d v
      let mut u := first.1
      let mut f := first.2
      for _ in [0:4] do
        let a := match precisionOf c d with | some (s, m, _) => roundTo (v / f) s m | none => v / f
        let next := compactUnit voc d (a * f)
        if next.2 == f then break
        u := next.1
        f := next.2
      pure (f, some u)
    | .obj kv => match kv.toList.find? (·.1 == d.text) with
      | some (_, .str t) => match unitOf voc.units t with
        | .ok (_, f) => pure (f, some t)
        | .error _ => pure (held, unitName voc d held)
      | some (_, .arr ts) => do
        -- a ladder (D73), judged on the amount as written, as compact is: rounded, the unit chosen again
        let cands := ts.toList.filterMap fun j => match j with
          | .str t => match unitOf voc.units t with
            | .ok (de, f) => if de == d then some (f, t) else none
            | .error _ => none
          | _ => none
        if cands.isEmpty then pure (held, unitName voc d held) else
        let first := ladderUnit cands v
        let mut f := first.1
        let mut u := first.2
        for _ in [0:4] do
          let a := match precisionOf c d with | some (s, m, _) => roundTo (v / f) s m | none => v / f
          let next := ladderUnit cands (a * f)
          if next.1 == f then break
          f := next.1
          u := next.2
        pure (f, some u)
      | _ => pure (held, unitName voc d held)
    | _ => pure (held, unitName voc d held)
  -- a unit nothing writes: the value in the base unit, written in its normal form (TW23)
  let (f, unit) := match name with
    | some u => (f, u)
    | none => (1, (unitName voc d 1).getD d.text)
  let a := v / f
  let amount ← amountText c d a
  -- a value rounded to zero has no sign
  let negative := a < 0 && amount.any (fun ch => ch.isDigit && ch != '0')
  let space := (c.space.map String.singleton).getD ""
  let core := if unit.isEmpty then amount else if c.before then unit ++ space ++ amount else amount ++ space ++ unit
  let text := if !negative then core else if c.negParens then "(" ++ core ++ ")" else "-" ++ core
  if text.length > c.maxLen then throw "out-of-range"
  -- a text its own reader would not read back to the value written is no writing (TW21, D69): `m^25` for `5 m^2`
  -- with the unit before and no space, an amount alone where the codec reads none
  let written := (match precisionOf c d with | some (s, m, _) => roundTo a s m | none => a) * f
  -- a text refused for its range (an exponent past what the reader holds) is past the codec's range, as a text past
  -- its length is: out-of-range; any other refusal, unreadable
  match readText (reader.getD voc) c text with
  | .ok (d', v') => if valJson d' v' != valJson d written then throw "unreadable"
  | .error e => throw (if e == "range" then "out-of-range" else "unreadable")
  pure text

/-- The value a text holds and the unit it is held in, read as a codec reads it. -/
def heldOf (voc : Voc) (c : Codec) (t : String) : Except String (Dim × Rat × Rat) := do
  let s := t.toList.toArray
  let syms := symbolsOf voc
  let exact : Std.HashMap String String := syms.foldl (fun m x => m.insert (micro x) x) {}
  let r : Reader := { s, c, exact, folded := {} }
  let parses := r.text.filter fun (_, f, ps) => !f.contains "unknownSymbol" && ps.length == 1 &&
    f.all (fun g => c.on.contains g || c.free.contains g)
  let some (_, _, [p]) := parses.head? | throw s!"malformed: {t} is no quantity its codec reads"
  let m ← p.mag
  let a := if p.neg then -m else m
  match p.unit with
  | none => pure ([], a, 1)
  | some u =>
    let (d, f) ← resolve voc u
    pure (d, a * f, f)

/-- An `encode` case: the quantity, the codec named; the text written, or the reason there is none. The quantity is
read by the plain codec, or by the codec `from` names (the property encodings-reread writes a text again); or it is
the outcome of an operation, held in its base unit (D72): a value no text reads, as `1 m` to the power 1001. -/
def encodeCase (voc : Voc) (codecs readings : Json) (c : Json) : Except String Json := do
  let some arg := (c.getObjValD "args").getArr?.toOption.bind (·[0]?)
    | throw "malformed: encode takes a quantity's text or an operation"
  let some name := str? c "codec" | throw "malformed: encode names a codec"
  let .ok o := codecs.getObjVal? name | throw s!"malformed: no codec {name}"
  if (o.getObjValD "valid") == Json.bool false then throw s!"malformed: codec {name} is invalid"
  let opts := o.getObjValD "options"
  let fromOpts := match str? c "from" with
    | some k => (codecs.getObjValD k).getObjValD "options"
    | none => Json.mkObj []
  let (d, v, held) ← match arg with
    | .str t => heldOf voc (codecOf readings fromOpts) t
    | .obj _ => do
      let (d, v) ← value voc none arg
      pure (d, v, (1 : Rat))
    | _ => throw "malformed: encode takes a quantity's text or an operation"
  -- a codec over a vocabulary of its own; a pair whose decoder has its own (D74): written with the symbols the
  -- decoder reads as the very unit, read back by the decoder
  let vocabularyOf (k : String) (fallback : Voc) : Except String Voc := do
    match o.getObjValD k with
    | .null => pure fallback
    | defn => match ← declared defn with
      | some (_, ts, ns) => pure {
          units := ts.foldl (fun (m : Units) (t, u) => m.insert t u) ((({} : Units).insert "" ([], 1)).insert "1" ([], 1))
          names := ns.map fun (t, d, f) => (t, d, f) }
      | none => throw s!"malformed: codec {name}: its {k} is malformed"
  let own ← vocabularyOf "vocabulary" voc
  let decoder ← vocabularyOf "decoderVocabulary" own
  let readsAlike (t : String) (u : Dim × Rat) : Bool := decoder.units.get? t == some u
  let writer : Voc := { own with
    units := own.units.fold (fun (m : Units) t u => if readsAlike t u then m.insert t u else m) {}
    names := own.names.filter fun (t, d, f) => readsAlike t (d, f) }
  match encodeText writer (codecOf readings opts) opts d v held (some decoder) with
  | .ok text => pure (Json.mkObj [("text", Json.str text)])
  | .error e => pure (Json.str e)

/-! ## Codecs merged (D68): one notation, the plain one yielding, on the union of the vocabularies -/

/-- A codec's options with every default filled (spec/options.json `notation`), its reading resolved to its flags:
two codecs write and read alike when these are equal, whatever their order or the defaults they state. -/
def normalOptions (options : Json) (o : Json) : String := Id.run do
  let readings := options.getObjValD "readings"
  let mut n := options.getObjValD "notation"
  if let .obj kv := o then
    for (k, v) in kv.toList do
      if v != Json.null then n := n.setObjVal! k v
  let read := match o.getObjValD "read" with
    | .str r => readings.getObjValD r
    | .obj kv => kv.toList.foldl (fun (acc : Json) (k, v) => acc.setObjVal! k v) (readings.getObjValD "lenient")
    | _ => readings.getObjValD "lenient"
  (n.setObjVal! "read" read).compress

/-- A declared vocabulary as the writer takes it: its symbols, and those that write its units (D62). -/
def vocOf (tokens names : List (String × (Dim × Rat))) : Voc :=
  { units := tokens.foldl (fun (m : Units) (t, u) => m.insert t u) ((({} : Units).insert "" ([], 1)).insert "1" ([], 1))
    names := names.map fun (t, d, f) => (t, d, f) }

/-- A `merge` case with `codecs`: each declaration with its named codec (valid on it), merged when their notations
are equal or one is plain (the identity), the merged notation valid on the union (codecProblem: TR15 for reading in
any case, a preferred unit of the union); else `malformed`, never a notation chosen silently. The outcome is the
union's, with `probe`: `-1234.5` of the first declaration's first base unit, written by the merged codec. -/
def mergeCodecsCase (options : Json) (codecs : Json) (readingKeys : List String) (c : Json) : Except String Json := do
  let .ok #[a, b] := (c.getObjValD "args").getArr? | throw "malformed: merge takes two definitions"
  let .ok #[.str k1, .str k2] := (c.getObjValD "codecs").getArr? | throw "malformed: codecs names two codecs"
  -- a codec is valid or not on a vocabulary: here on its declaration (codecProblem), not on the SI
  let optionsOf (k : String) : Except String Json := do
    let .ok e := codecs.getObjVal? k | throw s!"malformed: no codec {k}"
    pure (e.getObjValD "options")
  let o1 ← optionsOf k1
  let o2 ← optionsOf k2
  let some (ea, ta, na) ← declared a | return Json.str "malformed"
  let some (eb, tb, nb) ← declared b | return Json.str "malformed"
  let unitsOfList (l : List (String × (Dim × Rat))) : Units := l.foldl (fun m (t, u) => m.insert t u) {}
  if (codecProblem (unitsOfList ta) readingKeys o1).isSome || (codecProblem (unitsOfList tb) readingKeys o2).isSome then
    return Json.str "malformed"
  let base ← mergeDeclared a b
  if base == Json.str "malformed" then return base
  let plain := normalOptions options (Json.mkObj [])
  let (n1, n2) := (normalOptions options o1, normalOptions options o2)
  let merged ← if n1 == plain then pure o2 else if n2 == plain || n1 == n2 then pure o1 else return Json.str "malformed"
  let union := ta ++ tb.filter (fun (t, _) => !ta.any (·.1 == t))
  if (codecProblem (unitsOfList union) readingKeys merged).isSome then return Json.str "malformed"
  let names := na ++ nb.filter (fun (t, _) => !na.any (·.1 == t))
  -- the probes, alike in either order: the union's first base dimension by name, else the dimension one
  let bases := ((ea ++ eb).map (·.1)).filter fun n => n != "1" && !n.contains '·' && !n.contains '^'
  let first := bases.foldl (fun m n => if n < m then n else m) (bases.headD "")
  let d : Dim := if first == "" then [] else [(first, 1)]
  let voc := vocOf union names
  let codec := codecOf (options.getObjValD "readings") merged
  let probe ← encodeText voc codec merged d (-12345 / 10) 1
  -- what it reads: a scientific amount, which a lenient reading reads and a strict one refuses (TR25)
  let read := match readText voc codec (if first == "" then "1e3" else s!"1e3 {first}") with
    | .ok (d', v) => valJson d' v
    | .error e => Json.str e
  pure ((base.setObjVal! "probe" (Json.str probe)).setObjVal! "reads" read)

end Spec.Write
