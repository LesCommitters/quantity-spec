import QuantitySpec.Read

/-!
# Writing a value under a codec (text.md section 4, TW1 to TW25)

The writer of `encode` cases: a quantity's value, read as the plain codec reads it, written by a codec: a function of
the value alone (D78), its unit chosen (TW22) and named (TW23), its amount rounded only by the precision (TW20) or written as a fraction
(TW24), its digits grouped (TW7 to TW10), and laid out with the unit after or before it and its sign (TW1, TW17 to
TW19). A text longer than the codec reads is refused (TW25).
-/

open Lean

namespace Spec.Write

open Spec.Read

/-- A unit's writing (TW23): the symbol that writes it (D62), else its plainest composition, else, coherent, the
normal form; none for a unit nothing writes. Only texts of the value's kind, or of none, write it (D88). -/
def unitName (voc : Voc) (d : Dim) (kind : Option String) (f : Rat) : Option String := Id.run do
  let (admit, ofKind) := admitFor voc d kind
  let names := namesFor voc admit ofKind
  if d.isEmpty && f == 1 then
    if let some (s, _, _) := names.find? (fun (_, de, fe) => de.isEmpty && fe == 1) then return some s
    return some ""
  if let some (s, _, _) := names.find? (fun (_, de, fe) => de == d && fe == f) then return some s
  -- D88: a kind no symbol names is written by a writing of its kind (`N·m`); a coherent unit otherwise in its
  -- normal form (TW23)
  let comps := compositions voc d admit
  if f == 1 && ofKind then if let some (_, _, t) := comps.find? (·.1 == 1) then return some t
  if f == 1 then return some d.text
  if let some (_, _, t) := comps.find? (·.1 == f) then return some t
  none

/-- The precision a codec writes a dimension's amount `a` with (`precision`, one or per dimension): a scale, its mode,
and a minimum of decimals; `significant` digits give the scale of each amount (D77). -/
def precisionOf (c : Codec) (d : Dim) (a : Rat) : Option (Int × String × Option Int) := do
  let p := c.precisionFor d
  let mode := (str? p "mode").getD "half-even"
  if let .ok (n : Int) := p.getObjValAs? Int "significant" then return (significantScale a n mode, mode, none)
  let .ok (s : Int) := p.getObjValAs? Int "scale" | none
  let m := (p.getObjValAs? Int "minimum").toOption
  some (s, mode, m)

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
  match precisionOf c d a with
  | some (s, mode, minimum) =>
    let r := roundTo a s mode
    -- `unnecessary` (D79): written at its scale only when no rounding is needed
    if mode == "unnecessary" && r != a then throw "inexact"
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
    -- TW24, D79: a codec writing a dimension exactly writes a fraction where no decimal is finite
    else if c.writeFor d == Json.str "fraction" then pure s!"{a.num.natAbs}/{a.den}"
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

/-- A unit chosen by magnitude, compact's (TW22) or a ladder's (D73), judged on the amount as written: rounded, the
unit chosen again until it holds (`999.6 m` to no decimals is `1 km`). The factor and the unit's text. -/
def settle (c : Codec) (d : Dim) (pick : Rat → Rat × String) (v : Rat) : Rat × String := Id.run do
  let mut chosen := pick v
  for _ in [0:4] do
    let a := v / chosen.1
    let next := pick ((match precisionOf c d a with | some (s, m, _) => roundTo a s m | none => a) * chosen.1)
    if next.1 == chosen.1 then break
    chosen := next
  return chosen

/-- A value written by a codec (TW1 to TW25): the text, or why there is none. The text depends on the value alone, never
on how it was written or computed (D78). -/
def encodeText (voc : Voc) (c : Codec) (o : Json) (d : Dim) (v : Rat) (reader : Option Voc := none)
    (kind : Option String := none) : Except String String := do
  -- D88: a unit the codec prefers is written only for a value of its kind, or a text naming none
  let admits (t : String) : Bool := admitted voc kind t
  -- the unit (TW22): the base unit (the default), compact, or the one preferred for the dimension
  let unitJ := o.getObjValD "unit"
  let (f, name) ← (match unitJ with
    | .str "base" => pure (1, unitName voc d kind 1)
    | .str "compact" =>
      let (f, u) := settle c d (compactUnit voc d kind · (some c.maxExp)) v
      pure (f, some u)
    | .obj kv => match kv.toList.find? (·.1 == d.text) with
      | some (_, .str t) => match unitOf voc.units t with
        | .ok (_, f) => if admits t then pure (f, some t) else pure (1, unitName voc d kind 1)
        | .error _ => pure (1, unitName voc d kind 1)
      | some (_, .arr ts) => do
        -- a ladder (D73), its symbols of the dimension
        let cands := ts.toList.filterMap fun j => match j with
          | .str t => match unitOf voc.units t with
            | .ok (de, f) => if de == d && admits t then some (f, t) else none
            | .error _ => none
          | _ => none
        if cands.isEmpty then pure (1, unitName voc d kind 1) else
        let (f, u) := settle c d (ladderUnit cands) v
        pure (f, some u)
      | _ => pure (1, unitName voc d kind 1)
    | _ => pure (1, unitName voc d kind 1) : Except String (Rat × Option String))
  -- a unit nothing writes: the value in the base unit, written in its normal form (TW23)
  let (f, unit) := match name with
    | some u => (f, u)
    | none => (1, (unitName voc d kind 1).getD d.text)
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
  let written := (match precisionOf c d a with | some (s, m, _) => roundTo a s m | none => a) * f
  -- a text refused for its range (an exponent past what the reader holds) is past the codec's range, as a text past
  -- its length is: out-of-range; any other refusal, unreadable
  match readText (reader.getD voc) c text with
  | .ok (d', v') => if valJson d' v' != valJson d written then throw "unreadable"
  | .error e => throw (if e == "range" then "out-of-range" else "unreadable")
  pure text

/-- The value a text holds, read as a codec reads it; a case whose text its codec does not read is malformed. -/
def valueRead (voc : Voc) (c : Codec) (t : String) : Except String (Dim × Rat) :=
  match readText voc c t with
  | .ok v => pure v
  | .error e => throw s!"malformed: {t} is no quantity its codec reads ({e})"

/-- The unit a text holds, as its codec lays it out (TW1, TW17 to TW19): before or after the amount, apart by the
codec's space; its sign and parentheses aside. -/
def unitWritten (c : Codec) (t : String) : String :=
  let cs := ((t.toList.dropWhile (fun ch => ch == '(' || ch == '-' || ch == '−')).reverse.dropWhile (· == ')')).reverse
  let amountChar (ch : Char) : Bool := ch.isDigit || ch == c.decimal || some ch == c.group || ch == '/'
  String.ofList (match c.space with
    | some sp => if c.before then cs.takeWhile (· != sp) else (cs.reverse.takeWhile (· != sp)).reverse
    | none => if c.before then cs.takeWhile (!amountChar ·) else cs.dropWhile amountChar)

/-- An `encode` case: the quantity, the codec named; the text written, or the reason there is none. The quantity is
read by the plain codec, or by the codec `from` names (the property encodings-reread writes a text again); or it is
the outcome of an operation (D72): a value no text reads, as `1 m` to the power 1001. -/
def encodeCase (voc : Voc) (codecs readings : Json) (c : Json) : Except String Json := do
  let some arg := (c.getObjValD "args").getArr?.toOption.bind (·[0]?)
    | throw "malformed: encode takes a quantity's text or an operation"
  let some name := str? c "codec" | throw "malformed: encode names a codec"
  let .ok o := codecs.getObjVal? name | throw s!"malformed: no codec {name}"
  if (o.getObjValD "valid") == Json.bool false then throw s!"malformed: codec {name} is invalid"
  -- the case's own options over the codec's: a codec writing nothing states its `write` there (D79)
  let opts := caseOptions o c
  if opts.getObjValD "write" == .null then throw s!"malformed: codec {name} states no write (D79)"
  -- the codec `from` names reads with its own vocabulary, its decoder's for a pair
  let (fromOpts, fromVoc) ← match str? c "from" with
    | some k => do
      let fo := codecs.getObjValD k
      -- the case's options are its codec's: read by that codec, they read as it writes
      pure (if k == name then opts else fo.getObjValD "options", ← Read.readingVocabulary voc fo)
    | none => pure (Json.mkObj [], voc)
  let (d, v) ← match arg with
    | .str t => valueRead fromVoc (codecOf readings fromOpts) t
    | .obj _ => value voc none arg
    | _ => throw "malformed: encode takes a quantity's text or an operation"
  -- a codec over a vocabulary of its own; a pair whose decoder has its own (D74): written with the symbols the
  -- decoder reads as the very unit, read back by the decoder
  let own ← Read.codecVocabulary o "vocabulary" voc
  let decoder ← Read.codecVocabulary o "decoderVocabulary" own
  let readsAlike (t : String) (u : Dim × Rat) : Bool := decoder.units.get? t == some u
  let writer : Voc := { own with
    units := own.units.fold (fun (m : Units) t u => if readsAlike t u then m.insert t u else m) {}
    names := own.names.filter fun (t, d, f) => readsAlike t (d, f) }
  -- its kind (D87, D88): its unit's, as the vocabulary it is read with names it; an operation's outcome has none
  let kind := match arg with
    | .str t => textKind fromVoc (unitWritten (codecOf readings fromOpts) t)
    | _ => kindOf fromVoc arg
  match encodeText writer (codecOf readings opts) opts d v (some decoder) kind with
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
  let optionKeys := match options.getObjValD "notation" with | .obj kv => kv.toList.map (·.1) | _ => []
  let some (ea, ta, na) ← declared a | return Json.str "malformed"
  let some (eb, tb, nb) ← declared b | return Json.str "malformed"
  let unitsOfList (l : List (String × (Dim × Rat))) : Units := l.foldl (fun m (t, u) => m.insert t u) {}
  if (codecProblem (unitsOfList ta) readingKeys o1 optionKeys).isSome ||
      (codecProblem (unitsOfList tb) readingKeys o2 optionKeys).isSome then
    return Json.str "malformed"
  let base ← mergeDeclared a b
  if base == Json.str "malformed" then return base
  let plain := normalOptions options (Json.mkObj [])
  -- the notations compared without their `write`; one stated by one codec only is the merge's (D79)
  let noWrite (o : Json) : Json := match o with | .obj kv => .obj (kv.erase "write") | o => o
  let (w1, w2) := (o1.getObjValD "write", o2.getObjValD "write")
  let write ← if w1 == .null then pure w2 else if w2 == .null || w1 == w2 then pure w1 else return Json.str "malformed"
  let (n1, n2) := (normalOptions options (noWrite o1), normalOptions options (noWrite o2))
  let merged ← if n1 == plain then pure (noWrite o2) else if n2 == plain || n1 == n2 then pure (noWrite o1)
    else return Json.str "malformed"
  let merged := if write == .null then merged else merged.setObjVal! "write" write
  let union := ta ++ tb.filter (fun (t, _) => !ta.any (·.1 == t))
  if (codecProblem (unitsOfList union) readingKeys merged optionKeys).isSome then return Json.str "malformed"
  let names := na ++ nb.filter (fun (t, _) => !na.any (·.1 == t))
  -- the probes, alike in either order: the union's first base dimension by name, else the dimension one
  let bases := ((ea ++ eb).map (·.1)).filter fun n => n != "1" && !n.contains '·' && !n.contains '^'
  let first := bases.foldl (fun m n => if n < m then n else m) (bases.headD "")
  let d : Dim := if first == "" then [] else [(first, 1)]
  let voc := vocOf union names
  let codec := codecOf (options.getObjValD "readings") merged
  let probe ← encodeText voc codec merged d (-12345 / 10)
  -- what it reads: a scientific amount, which a lenient reading reads and a strict one refuses (TR25)
  let read := match readText voc codec (if first == "" then "1e3" else s!"1e3 {first}") with
    | .ok (d', v) => valJson d' v
    | .error e => Json.str e
  pure ((base.setObjVal! "probe" (Json.str probe)).setObjVal! "reads" read)

end Spec.Write
