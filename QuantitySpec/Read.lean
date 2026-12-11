import QuantitySpec.Oracle

/-!
# Reading a text under a codec (text.md section 5, D66)

The grammar of text.md 5.1 is read with every production, each parse keeping the reading flags it uses; the parses
the codec's reading allows decide the value. A text no parse admits, or admits only with flags the codec does not
set, is refused, and the refusal names why: the first flag in TR order that the closest parse needs, or a structural
reason. Every parse is kept, so a text with two readings of different values is refused as ambiguous (TR23) rather
than read by a guess.
-/

open Lean

namespace Spec.Read

/-- The reading flags, in the order of text.md 5.2 (TR1 to TR18): a refused text names the first one it needs. -/
def flagOrder : List String :=
  ["scientific", "timesTen", "plus", "unicodeMinus", "bareFraction", "trailingPoint", "leadingZeros", "extraSpace",
   "attachedUnit", "lookalikes", "ungrouped", "unitless", "unitBefore", "parentheses", "anyCase", "compound",
   "fractions", "spaceProduct"]

/-- The reasons of an admitted text the codec allows, in the order one is named when its parses all fail. -/
def semanticOrder : List String :=
  ["range", "zeroDenominator", "improperFraction", "compoundOrder", "excessDecimals"]

/-- A codec's notation and reading, resolved over the defaults (spec/options.json; bounds TR20, D49). -/
structure Codec where
  decimal : Char := '.'
  group : Option Char := none
  indian : Bool := false
  space : Option Char := some ' '
  before : Bool := false
  negParens : Bool := false
  on : List String := []
  excess : String := "keep"
  maxExp : Nat := 10000
  maxLen : Nat := 16384
  /-- How it writes an amount with no finite decimal (D79): `"fraction"`, a precision, or one per dimension with `*`
  for the others; none for a notation that only reads. -/
  write : Json := .null

def charOf (t : String) : Option Char := match t.toList with | [c] => some c | _ => none

/-- The codec its options make: a reading is a name (`lenient`, `strict`) or flags over `lenient`; the bounds are
TR20's defaults unless the reading states them. -/
def codecOf (readings : Json) (o : Json) : Codec := Id.run do
  let lenient := readings.getObjValD "lenient"
  let (reading, stated) : Json × Json := match o.getObjValD "read" with
    | .str r => (readings.getObjValD r, Json.null)
    | .obj kv => (kv.toList.foldl (fun (acc : Json) (k, v) => acc.setObjVal! k v) lenient, .obj kv)
    | _ => (lenient, Json.null)
  let natOr (k : String) (d : Nat) : Nat := match (stated.getObjValD k).getNat? with | .ok n => n | .error _ => d
  { decimal := (charOf ((str? o "decimal").getD ".")).getD '.'
    group := charOf ((str? o "group").getD "")
    indian := str? o "grouping" == some "indian"
    space := charOf ((str? o "space").getD " ")
    before := str? o "position" == some "before"
    negParens := str? o "negative" == some "parentheses"
    on := flagOrder.filter fun f => reading.getObjValD f == Json.bool true
    excess := (str? reading "excessDecimals").getD "keep"
    maxExp := natOr "maximumExponent" 10000
    maxLen := natOr "maximumLength" 16384
    write := o.getObjValD "write" }

/-- Whether a write is a precision: a scale, or significant digits (D77). -/
def isPrecision (w : Json) : Bool := (w.getObjVal? "scale").isOk || (w.getObjVal? "significant").isOk

/-- How a codec writes a dimension's amounts (D79): its `write`, or the one for the dimension, else for `*`. -/
def Codec.writeFor (c : Codec) (d : Dim) : Json :=
  if isPrecision c.write then c.write else match c.write with
    | .obj kv => (kv.get? d.text).getD (c.write.getObjValD "*")
    | w => w

/-- The precision a codec writes a dimension's amounts with, or null when it writes them exactly. -/
def Codec.precisionFor (c : Codec) (d : Dim) : Json :=
  let w := c.writeFor d
  if isPrecision w then w else .null

/-- Whether a codec writes fractions, for some dimension (TW24, D79). -/
def Codec.fractions (c : Codec) : Bool := match c.write with
  | .str "fraction" => true
  | .obj kv => !isPrecision c.write && kv.toList.any (·.2 == Json.str "fraction")
  | _ => false
/-- What a codec reads without its reading saying so: what it writes (TW21). -/
def Codec.free (c : Codec) : List String :=
  (if c.negParens then ["parentheses"] else []) ++ (if c.before then ["unitBefore"] else []) ++
    (if c.fractions then ["fractions"] else [])

/-! ## Characters (UCD 18.0 general categories) -/

/-- White space: the space separators (Zs) and the tab. -/
def ws (c : Char) : Bool :=
  c.val == 0x20 || c.val == 0xA0 || c.val == 0x1680 || inRange c 0x2000 0x200A || c.val == 0x202F ||
    c.val == 0x205F || c.val == 0x3000 || c.val == 9

/-- The decimal digits (Nd) of every script, the ASCII ones included. -/
def ndRanges : List (Nat × Nat) :=
  [(0x30, 0x39), (0x660, 0x669), (0x6F0, 0x6F9), (0x7C0, 0x7C9), (0x966, 0x96F), (0x9E6, 0x9EF), (0xA66, 0xA6F),
   (0xAE6, 0xAEF), (0xB66, 0xB6F), (0xBE6, 0xBEF), (0xC66, 0xC6F), (0xCE6, 0xCEF), (0xD66, 0xD6F), (0xDE6, 0xDEF),
   (0xE50, 0xE59), (0xED0, 0xED9), (0xF20, 0xF29), (0x1040, 0x1049), (0x1090, 0x1099), (0x17E0, 0x17E9),
   (0x1810, 0x1819), (0x1946, 0x194F), (0x19D0, 0x19D9), (0x1A80, 0x1A89), (0x1A90, 0x1A99), (0x1B50, 0x1B59),
   (0x1BB0, 0x1BB9), (0x1C40, 0x1C49), (0x1C50, 0x1C59), (0xA620, 0xA629), (0xA8D0, 0xA8D9), (0xA900, 0xA909),
   (0xA9D0, 0xA9D9), (0xA9F0, 0xA9F9), (0xAA50, 0xAA59), (0xABF0, 0xABF9), (0xFF10, 0xFF19), (0x104A0, 0x104A9),
   (0x10D30, 0x10D39), (0x10D40, 0x10D49), (0x11066, 0x1106F), (0x110F0, 0x110F9), (0x11136, 0x1113F),
   (0x111D0, 0x111D9), (0x112F0, 0x112F9), (0x11450, 0x11459), (0x114D0, 0x114D9), (0x11650, 0x11659),
   (0x116C0, 0x116C9), (0x116D0, 0x116E3), (0x11730, 0x11739), (0x118E0, 0x118E9), (0x11950, 0x11959),
   (0x11BF0, 0x11BF9), (0x11C50, 0x11C59), (0x11D50, 0x11D59), (0x11DA0, 0x11DA9), (0x11DE0, 0x11DE9),
   (0x11F50, 0x11F59), (0x16130, 0x16139), (0x16A60, 0x16A69), (0x16AC0, 0x16AC9), (0x16B50, 0x16B59),
   (0x16D70, 0x16D79), (0x1CCF0, 0x1CCF9), (0x1D7CE, 0x1D7FF), (0x1E140, 0x1E149), (0x1E2F0, 0x1E2F9),
   (0x1E4F0, 0x1E4F9), (0x1E5F1, 0x1E5FA), (0x1E950, 0x1E959), (0x1FBF0, 0x1FBF9)]

/-- A digit of another script than ASCII (TR22). -/
def otherDigit (c : Char) : Bool := !c.isDigit && ndRanges.any fun (a, b) => inRange c a b

def superDigit (c : Char) : Option Nat :=
  if c.val == 0x2070 then some 0 else if c.val == 0xB9 then some 1 else if c.val == 0xB2 then some 2
  else if c.val == 0xB3 then some 3 else if inRange c 0x2074 0x2079 then some (c.val.toNat - 0x2070) else none

def superMinus (c : Char) : Bool := c.val == 0x207B

/-- A vulgar fraction (No, with a numeric value `n/d`, UCD): its numerator and denominator. -/
def vulgar (c : Char) : Option (Nat × Nat) :=
  match c.val.toNat with
  | 0xBC => some (1, 4) | 0xBD => some (1, 2) | 0xBE => some (3, 4) | 0x2150 => some (1, 7) | 0x2151 => some (1, 9)
  | 0x2152 => some (1, 10) | 0x2153 => some (1, 3) | 0x2154 => some (2, 3) | 0x2155 => some (1, 5)
  | 0x2156 => some (2, 5) | 0x2157 => some (3, 5) | 0x2158 => some (4, 5) | 0x2159 => some (1, 6)
  | 0x215A => some (5, 6) | 0x215B => some (1, 8) | 0x215C => some (3, 8) | 0x215D => some (5, 8)
  | 0x215E => some (7, 8) | 0x2189 => some (0, 3) | _ => none

/-- A character a symbol may hold (TV1): none of a number's, a product's or a power's. -/
def symbolChar (c : Char) : Bool :=
  !(ws c || c.isDigit || otherDigit c || (superDigit c).isSome || superMinus c || (vulgar c).isSome ||
    "+-−–.,'’()·*/^×".contains c)

/-- A letter or mark of the scripts a symbol uses (Basic Latin, Latin-1, Latin Extended, Greek, the letterlike unit
signs): after one, digits read as a power (`m2`, `cm3`), never as an amount. -/
def letterChar (c : Char) : Bool :=
  c.isAlpha || c.val == 0xAA || c.val == 0xB5 || c.val == 0xBA || (inRange c 0xC0 0x24F && c.val != 0xD7 && c.val != 0xF7) ||
    inRange c 0x300 0x3FF || c.val == 0x2126 || c.val == 0x212A || c.val == 0x212B

/-- The micro sign and the Greek mu alike (TR21: U+00B5 decomposes to U+03BC). -/
def micro (t : String) : String := t.map fun c => if c.val == 0xB5 then Char.ofNat 0x3BC else c

/-! ## Parses: every one, each with the flags it uses -/

/-- The parses from a position: where each ends, the flags it used, and what it read. -/
abbrev Alt (α : Type) := List (Nat × List String × α)

/-- A unit read: its symbols with their powers; a symbol the vocabulary lacks is kept, its parse flagged. -/
abbrev UnitRead := List (String × Int)

/-- A quantity read: a sign, a magnitude (or why it has none), a unit (none: unitless). -/
structure Part where
  neg : Bool
  mag : Except String Rat
  unit : Option UnitRead
  /-- `5 1/m` where spaces group digits: `5 1` reads as digits too (TR23). -/
  ambiguous : Bool := false

structure Reader where
  s : Array Char
  c : Codec
  exact : Std.HashMap String String
  folded : Std.HashMap String String

namespace Reader

def n (r : Reader) : Nat := r.s.size
def at? (r : Reader) (i : Nat) : Option Char := r.s[i]?
def is (r : Reader) (i : Nat) (ch : Char) : Bool := r.at? i == some ch

/-- The end of the run of ASCII digits from `i`. -/
partial def run (r : Reader) (i : Nat) : Nat := if (r.at? i).any Char.isDigit then r.run (i + 1) else i

def natOf (r : Reader) (i j : Nat) : Nat := Id.run do
  let mut v := 0
  for k in [i:j] do v := v * 10 + (r.s[k]!.val.toNat - 48)
  v

/-- A group mark at `i`: the codec's (no flag), or a look-alike of it (TR10). -/
def groupAt (r : Reader) (i : Nat) : Option (List String) := do
  let g ← r.c.group
  let ch ← r.at? i
  if ch == g then return []
  let spaceMark := g == ' ' || g.val == 0xA0 || g.val == 0x202F || g.val == 0x2009
  if (spaceMark && ws ch && ch.val != 9) || (g == '\'' && ch == '’') || (g == '’' && ch == '\'') then
    return ["lookalikes"]
  none

/-- Integer digits, grouped (TW7, TW10) or not: every end, with the flags used. -/
partial def integer (r : Reader) (i : Nat) : Alt Nat := Id.run do
  let j := r.run i
  if j == i then return []
  let len := j - i
  let lead := r.is i '0'
  let mut out : Alt Nat := [(j, (if lead && len > 1 then ["leadingZeros"] else []) ++
    (if r.c.group.isSome && len > 3 then ["ungrouped"] else []), r.natOf i j)]
  -- a group mark never follows a leading zero: `0,500` is no grouping of 500 (TR23)
  if r.c.group.isSome && len ≤ (if r.c.indian then 2 else 3) && !lead then
    -- groups of three (thousands), or of two then a last of three (indian)
    let rec go (p : Nat) (v : Nat) (fl : List String) (fuel : Nat) : Alt Nat :=
      match fuel with
      | 0 => []
      | fuel + 1 =>
        match r.groupAt p with
        | none => []
        | some gf =>
          let q := r.run (p + 1)
          let size := q - (p + 1)
          let v' := v * 10 ^ size + r.natOf (p + 1) q
          if size == 3 then
            let here := (q, fl ++ gf, v')
            if r.c.indian then [here] else here :: go q v' (fl ++ gf) fuel
          else if size == 2 && r.c.indian then go q v' (fl ++ gf) fuel
          else []
    out := out ++ go j (r.natOf i j) [] r.n
  out

/-- Digits after the decimal mark, as a fraction. -/
def decimals (r : Reader) (i j : Nat) : Rat := (r.natOf i j : Rat) / pow10 (j - i : Nat)

/-- An exponent's digits: `-`? DIGIT+, its value and flags. -/
def exponentDigits (r : Reader) (i : Nat) (signs : Bool) : Option (Nat × List String × Int) := do
  let (neg, k) := if signs && r.is i '-' then (true, i + 1) else if signs && r.is i '+' then (false, i + 1) else (false, i)
  let e := r.run k
  if e == k then none
  let v : Int := r.natOf k e
  some (e, if r.is k '0' && e - k > 1 then ["leadingZeros"] else [], if neg then -v else v)

/-- Superscript digits, `⁻`? first. -/
partial def superExp (r : Reader) (i : Nat) : Option (Nat × Int) := Id.run do
  let (neg, k) := if (r.at? i).any superMinus then (true, i + 1) else (false, i)
  let mut j := k
  let mut v : Int := 0
  while (r.at? j).any (fun c => (superDigit c).isSome) do
    v := v * 10 + ((superDigit r.s[j]!).getD 0 : Nat)
    j := j + 1
  if j == k then return none
  some (j, if neg then -v else v)

/-- A value times ten to a power, the power bounded (TR20) before it is computed. -/
def scaled (r : Reader) (v : Rat) (e : Int) : Except String Rat :=
  if e.natAbs > r.c.maxExp then .error "range" else .ok (v * pow10 e)

/-- A decimal number, with its exponent if any (TR1, TR2, TR5, TR6). -/
def number (r : Reader) (i : Nat) : Alt (Except String Rat) := Id.run do
  let mut base : Alt Rat := []
  for (p, f, v) in r.integer i do
    base := (p, f, (v : Rat)) :: base
    if r.is p r.c.decimal then
      let q := r.run (p + 1)
      if q > p + 1 then base := (q, f, (v : Rat) + r.decimals (p + 1) q) :: base
      else base := (p + 1, f ++ ["trailingPoint"], (v : Rat)) :: base
  if r.is i r.c.decimal then
    let q := r.run (i + 1)
    if q > i + 1 then base := (q, ["bareFraction"], r.decimals (i + 1) q) :: base
  let mut out : Alt (Except String Rat) := []
  for (p, f, v) in base do
    out := (p, f, .ok v) :: out
    if r.is p 'e' || r.is p 'E' then
      if let some (q, g, e) := r.exponentDigits (p + 1) true then out := (q, f ++ ["scientific"] ++ g, r.scaled v e) :: out
    -- `×` or `*`, then `10` and a power; white space around the sign with extraSpace (SI Brochure 5.4.6: `25 × 60.5`)
    let mut x := p
    while (r.at? x).any ws do x := x + 1
    if (r.is x '×' || r.is x '*') then
      let mut t := x + 1
      while (r.at? t).any ws do t := t + 1
      let f := f ++ ["timesTen"] ++ (if x > p || t > x + 1 then ["extraSpace"] else [])
      if r.is t '1' && r.is (t + 1) '0' then
        if r.is (t + 2) '^' then
          if let some (q, g, e) := r.exponentDigits (t + 3) false then
            out := (q, f ++ g, r.scaled v e) :: out
          else if r.is (t + 3) '-' then
            if let some (q, g, e) := r.exponentDigits (t + 4) false then
              out := (q, f ++ g, r.scaled v (-e)) :: out
        else if let some (q, e) := r.superExp (t + 2) then out := (q, f, r.scaled v e) :: out
  out

/-- A fraction (TR17): `n/d`, a vulgar fraction, a whole part before either; zero denominators and a whole part
before an improper fraction refused. -/
def fraction (r : Reader) (i : Nat) : Alt (Except String Rat) := Id.run do
  let simple (k : Nat) : Option (Nat × Nat × Nat) := do
    let a := r.run k
    if a == k || !r.is a '/' then none
    let b := r.run (a + 1)
    if b == a + 1 then none
    some (b, r.natOf k a, r.natOf (a + 1) b)
  let fracAt (k : Nat) : Option (Nat × Nat × Nat) :=
    match simple k with
    | some x => some x
    | none => (r.at? k).bind vulgar |>.map fun (p, q) => (k + 1, p, q)
  let value (whole : Option Nat) (p q : Nat) : Except String Rat :=
    if q == 0 then .error "zeroDenominator"
    else if whole.isSome && (p ≥ q || p == 0) then .error "improperFraction"
    else .ok ((whole.getD 0 : Rat) + (p : Rat) / (q : Rat))
  let mut out : Alt (Except String Rat) := []
  if let some (e, p, q) := fracAt i then out := (e, ["fractions"], value none p q) :: out
  let j := r.run i
  if j > i then
    let w := r.natOf i j
    for k in [j, j + 1] do
      if k == j + 1 && !(r.at? j).any ws then continue
      -- a whole part, then `n/d` or a vulgar fraction; `1 1/2` and `1½`
      if let some (e, p, q) := fracAt k then
        if k == j && (simple k).isSome then continue
        out := (e, ["fractions"], value (some w) p q) :: out
  out

def magnitude (r : Reader) (i : Nat) : Alt (Except String Rat) := r.number i ++ r.fraction i

/-- An amount: a sign and a magnitude, or a magnitude in parentheses (TR14); unsigned in a compound's later parts. -/
def amount (r : Reader) (i : Nat) (signed : Bool) : Alt (Bool × Except String Rat) := Id.run do
  let plain := (r.magnitude i).map fun (p, f, v) => (p, f, (false, v))
  if !signed then return plain
  let sign : Option (List String) := match r.at? i with
    | some '-' => some [] | some '+' => some ["plus"] | some '−' => some ["unicodeMinus"]
    | some '–' => some ["lookalikes"] | _ => none
  let mut out := plain
  if let some sf := sign then
    out := out ++ (r.magnitude (i + 1)).map fun (p, f, v) => (p, sf ++ f, (r.at? i != some '+', v))
  if r.is i '(' then
    for (p, f, v) in r.magnitude (i + 1) do
      if r.is p ')' then out := out ++ [(p + 1, ["parentheses"] ++ f, (true, v))]
  out

/-- What separates an amount and its unit (TR8, TR9). -/
def gap (r : Reader) (i : Nat) : Alt Unit := Id.run do
  let mut out : Alt Unit := []
  let own := (r.c.space.bind fun sp => if r.is i sp then some () else none).isSome
  if own then out := (i + 1, [], ()) :: out
  let mut j := i
  while (r.at? j).any ws do j := j + 1
  if j > i && !(own && j == i + 1) then out := (j, ["extraSpace"], ()) :: out
  out := (i, if r.c.space.isNone then [] else ["attachedUnit"], ()) :: out
  out

/-- A symbol and its power (TR13, TR15, TR21). -/
def factor (r : Reader) (i : Nat) : Alt (String × Int) := Id.run do
  let mut j := i
  while (r.at? j).any symbolChar do j := j + 1
  if j == i then return []
  let tok := micro (String.ofList (r.s.extract i j).toList)
  let (sym, f) := match r.exact.get? tok with
    | some s => (s, [])
    | none => match r.folded.get? (tok.map foldCase) with
      | some s => (s, ["anyCase"])
      | none => (tok, ["unknownSymbol"])
  if r.is j '^' then
    let k := if r.is (j + 1) '-' then j + 2 else j + 1
    let e := r.run k
    if e == k then return []
    let v : Int := r.natOf k e
    return [(e, f ++ (if r.is k '0' && e - k > 1 then ["leadingZeros"] else []), (sym, if k == j + 2 then -v else v))]
  if let some (e, v) := r.superExp j then return [(e, f, (sym, v))]
  [(j, f, (sym, 1))]

/-- Symbols times symbols: `·`, `*`, or a space (TR18). -/
partial def product (r : Reader) (i : Nat) : Alt UnitRead :=
  (r.factor i).flatMap fun (p, f, x) =>
    let here : Alt UnitRead := [(p, f, [x])]
    let sep : Option (List String) :=
      if r.is p '·' || r.is p '*' then some [] else if r.is p ' ' then some ["spaceProduct"] else none
    match sep with
    | none => here
    | some sf => here ++ (r.product (p + 1)).map fun (q, g, xs) => (q, f ++ sf ++ g, x :: xs)

/-- A unit: a product, over at most one solidus a symbol or a product in parentheses (TW12). -/
def unit (r : Reader) (i : Nat) : Alt UnitRead :=
  -- `1/s`: one over a unit (TR23's `5 1/m`)
  let one : Alt UnitRead := if r.is i '1' && r.is (i + 1) '/' then [(i + 1, [], [])] else []
  (one ++ r.product i).flatMap fun (p, f, xs) =>
    let inv (ys : UnitRead) := ys.map fun (s, k) => (s, -k)
    let after : Alt UnitRead :=
      if !r.is p '/' then []
      else if r.is (p + 1) '(' then
        (r.product (p + 2)).filterMap fun (q, g, ys) =>
          if r.is q ')' then some (q + 1, f ++ g, xs ++ inv ys) else none
      else (r.factor (p + 1)).map fun (q, g, y) => (q, f ++ g, xs ++ inv [y])
    if xs.isEmpty then after else (p, f, xs) :: after

/-- A quantity: an amount and its unit after, or before (TR13), or none (TR12). -/
def quantity (r : Reader) (i : Nat) (signed : Bool) : Alt Part := Id.run do
  let mut out : Alt Part := []
  let spaceGroups := r.c.group.any fun g => ws g
  for (p, f, (neg, v)) in r.amount i signed do
    out := (p, f ++ ["unitless"], ⟨neg, v, none, false⟩) :: out
    for (q, g, ()) in r.gap p do
      for (e, h, u) in r.unit q do
        let oneOver := r.is q '1' && q > p
        out := (e, f ++ g ++ h, ⟨neg, v, some u, oneOver && spaceGroups⟩) :: out
  -- a unit before the amount (TR13), a sign before both (CLDR 49 `-¤#,##0.00`); attached to the amount (`€12`, CLDR
  -- 49 `¤#,##0.00`) but after a letter only where the codec writes no space: `m2` and `cm3` are never 2 m and 3 cm
  let sign : Option (List String × Bool) := if !signed then none else match r.at? i with
    | some '-' => some ([], true) | some '+' => some (["plus"], false) | some '−' => some (["unicodeMinus"], true)
    | some '–' => some (["lookalikes"], true) | _ => none
  let starts : List (Nat × List String × Bool) := [(i, [], false)] ++ (match sign with
    | some (sf, neg) => [(i + 1, sf, neg)] | none => [])
  for (k, sf, sneg) in starts do
    for (p, f, u) in r.unit k do
      for (q, g, ()) in r.gap p do
        if q == p && r.c.space.isSome && (r.at? (p - 1)).any letterChar then continue
        for (e, h, (neg, v)) in r.amount q (signed && k == i) do
          out := (e, sf ++ f ++ g ++ h ++ (if r.c.before then [] else ["unitBefore"]), ⟨neg || sneg, v, some u, false⟩) :: out
  out

/-- A compound (TR16): an amount and its unit, then magnitudes and units after white space. -/
partial def compoundRest (r : Reader) (i : Nat) : Alt (List Part) := Id.run do
  let mut j := i
  while (r.at? j).any ws do j := j + 1
  if j == i then return []
  let mut out : Alt (List Part) := []
  for (p, f, (_, v)) in r.amount j false do
    for (q, g, ()) in r.gap p do
      for (e, h, u) in r.unit q do
        let part : Part := ⟨false, v, some u, false⟩
        out := (e, f ++ g ++ h, [part]) :: out
        out := out ++ (r.compoundRest e).map fun (e', k, ps) => (e', f ++ g ++ h ++ k, part :: ps)
  out

def compound (r : Reader) (i : Nat) : Alt (List Part) :=
  ((r.quantity i true).filter fun (_, _, x) => x.unit.isSome).flatMap fun (p, f, first) =>
    (r.compoundRest p).map fun (e, g, rest) => (e, ["compound"] ++ f ++ g, first :: rest)

/-- The whole text: white space around (TR8), a quantity, a compound, or a quantity in parentheses (TR14). -/
def text (r : Reader) : Alt (List Part) := Id.run do
  let mut i := 0
  while (r.at? i).any ws do i := i + 1
  let lead := if i > 0 then ["extraSpace"] else []
  let mut bodies : Alt (List Part) := (r.quantity i true).map fun (p, f, x) => (p, f, [x])
  bodies := bodies ++ r.compound i
  if r.is i '(' then
    for (p, f, x) in r.quantity (i + 1) false do
      if r.is p ')' then bodies := bodies ++ [(p + 1, ["parentheses"] ++ f, [{ x with neg := true }])]
  bodies.filterMap fun (p, f, x) => Id.run do
    let mut e := p
    while (r.at? e).any ws do e := e + 1
    if e != r.n then return none
    some (e, lead ++ f ++ (if e > p then ["extraSpace"] else []), x)

end Reader

/-- The symbols a codec reads: its vocabulary's, points, levels, constants and calendar units aside. -/
def symbolsOf (voc : Voc) : List String :=
  voc.units.toList.filterMap fun (t, _) =>
    if t.isEmpty || t == "1" || voc.origins.contains t || voc.calendar.contains t || voc.levelUnits.contains t ||
      voc.symbolic.contains t || voc.gains.contains t then none else some t

/-- A unit read, resolved: its dimension and factor; past 1000 in any power, or once combined, out of range (TR20);
with a codec's `maximumExponent`, a power of ten past it and past the vocabulary's largest is out of range too (TR20). -/
def resolve (voc : Voc) (u : UnitRead) (maxExp : Option Nat := none) : Except String (Dim × Rat) := do
  let mut d : Dim := []
  let mut f : Rat := 1
  for (s, k) in u do
    if k.natAbs > 1000 then throw "range"
    let some (sd, sf) := voc.units.get? s | throw "unknownSymbol"
    d := Dim.mul d (Dim.pow sd (k : Rat))
    f := f * ratPow sf k
  if d.any (fun (_, e) => e > 1000 || e < -1000) then throw "range"
  if let some m := maxExp then
    let k := (tenPart f).natAbs
    if k > m && k > unitBound voc m then throw "range"
  pure (d, f)

/-- An amount rounded to `s` decimals by a mode. -/
def roundTo (a : Rat) (s : Int) (mode : String) : Rat := (roundMode (a * pow10 s) mode : Rat) / pow10 s

/-- The power of ten of a nonzero amount's leading digit: `e` with `10^e ≤ |a| < 10^(e+1)`. -/
def leadingPlace (a : Rat) : Int := Id.run do
  let x := if a < 0 then -a else a
  let mut e : Int := (toString x.num.natAbs).length - (toString x.den).length
  for _ in [0:4] do
    if x < pow10 e then e := e - 1
    else if x ≥ pow10 (e + 1) then e := e + 1
  e

/-- The scale `n` significant digits of an amount are written at (D77): its leading digit's place, one less after a
carry (`9.996` to three digits is `10.0`); zero at `n − 1` decimals, as `0.00`. -/
def significantScale (a : Rat) (n : Int) (mode : String) : Int :=
  if a == 0 then n - 1 else
  let s := n - 1 - leadingPlace a
  let r := roundTo a s mode
  if (if r < 0 then -r else r) ≥ pow10 (leadingPlace a + 1) then s - 1 else s

/-- The amount in the unit read, after the codec's precision (TR19): kept, rejected, or rounded; at its decimals, or at
its significant digits (D77). -/
def excess (c : Codec) (d : Dim) (a : Rat) : Except String Rat := do
  let p := c.precisionFor d
  let s : Int ← match p.getObjValAs? Int "significant", p.getObjValAs? Int "scale" with
    | .ok n, _ => pure (significantScale a n ((str? p "mode").getD "half-even"))
    | _, .ok s => pure s
    | _, _ => return a
  let x := a * pow10 s
  if x == ((floorRat x : Int) : Rat) || c.excess == "keep" then return a
  -- `unnecessary` asks for no rounding: excess decimals are refused, as `reject` refuses them
  if c.excess == "reject" || str? p "mode" == some "unnecessary" then throw "excessDecimals"
  pure ((roundMode x ((str? p "mode").getD "half-even") : Rat) / pow10 s)

/-- A parse's value: a quantity's, or a compound's sum (one dimension, units decreasing, each part less than one of
the unit before, TR16). -/
def valueOf (voc : Voc) (c : Codec) (ps : List Part) : Except String (Dim × Rat) := do
  match ps with
  | [p] =>
    if p.ambiguous then throw "ambiguous"
    let m ← p.mag
    let a := if p.neg then -m else m
    match p.unit with
    | none => let a ← excess c [] a; pure ([], a)
    | some u =>
      let (d, f) ← resolve voc u (some c.maxExp)
      let a ← excess c d a
      pure (d, a * f)
  | first :: _ =>
    let mut parts : List (Dim × Rat × Rat) := []
    for p in ps do
      let m ← p.mag
      let some u := p.unit | throw "compoundOrder"
      let (d, f) ← resolve voc u (some c.maxExp)
      parts := parts ++ [(d, f, m)]
    let (d0, _, _) := parts.head!
    let mut prev : Option Rat := none
    let mut sum : Rat := 0
    for (d, f, m) in parts do
      if d != d0 then throw "compoundOrder"
      if let some pf := prev then
        if f ≥ pf || m * f ≥ pf then throw "compoundOrder"
      prev := some f
      sum := sum + m * f
    let (_, fl, _) := parts.getLast!
    let a ← excess c d0 (sum / fl)
    pure (d0, (if first.neg then -a else a) * fl)
  | [] => throw "syntax"

/-- A text read under a codec (D66): its value, or the reason it is refused. -/
def readText (voc : Voc) (c : Codec) (t : String) : Except String (Dim × Rat) := do
  let s := t.toList.toArray
  if s.size > c.maxLen then throw "range"
  if s.any otherDigit then throw "digits"
  let syms := symbolsOf voc
  let exact : Std.HashMap String String := syms.foldl (fun m x => m.insert (micro x) x) {}
  let folded : Std.HashMap String String := syms.foldl (fun m x => if m.contains (x.map foldCase) then m else m.insert (x.map foldCase) x) {}
  let r : Reader := { s, c, exact, folded }
  let parses := r.text
  if parses.isEmpty then
    -- a unit alone (TR24), else a text the grammar does not admit
    let mut i := 0
    while (r.at? i).any ws do i := i + 1
    let alone := (r.unit i).filter fun (p, _, _) => Id.run do
      let mut e := p
      while (r.at? e).any ws do e := e + 1
      e == r.n
    if alone.any (fun (_, f, _) => !f.contains "unknownSymbol") then throw "noAmount"
    if !alone.isEmpty then throw "unknownSymbol"
    throw "syntax"
  let known := parses.filter fun (_, f, _) => !f.contains "unknownSymbol"
  if known.isEmpty then throw "unknownSymbol"
  let missing (f : List String) : List String :=
    flagOrder.filter fun g => f.contains g && !c.on.contains g && !c.free.contains g
  let allowed := known.filter fun (_, f, _) => (missing f).isEmpty
  if allowed.isEmpty then
    let fewest := (known.map fun (_, f, _) => (missing f).length).foldl min flagOrder.length
    let closest := known.filter fun (_, f, _) => (missing f).length == fewest
    let some flag := flagOrder.find? (fun g => closest.any fun (_, f, _) => (missing f).contains g) | throw "syntax"
    throw flag
  let outcomes := allowed.map fun (_, _, ps) => valueOf voc c ps
  let values := outcomes.filterMap fun o => o.toOption
  match values with
  | v :: rest => if rest.any (· != v) then throw "ambiguous" else pure v
  | [] =>
    let reasons := outcomes.filterMap fun o => match o with | .error e => some e | .ok _ => none
    throw ((semanticOrder.find? reasons.contains).getD (reasons.headD "syntax"))

/-- A codec's vocabulary under the key `k` (`vocabulary`, or a pair's `decoderVocabulary`, D74), else `fallback`. -/
def codecVocabulary (o : Json) (k : String) (fallback : Voc) : Except String Voc := do
  match o.getObjValD k with
  | .null => pure fallback
  | defn => match ← declared defn with
    | some (_, ts, ns) => pure {
        units := ts.foldl (fun (m : Units) (t, u) => m.insert t u) ((({} : Units).insert "" ([], 1)).insert "1" ([], 1))
        names := ns.map fun (t, d, f) => (t, d, f)
        -- the kinds its symbols name (D89), which its values are written by (D88)
        kinds := (declaredKinds defn).foldl (fun m (t, k) => m.insert t k) {} }
    | none => throw s!"malformed: a codec's {k} is malformed"

/-- The vocabulary a codec reads with: its own, its decoder's for a pair (D74), else the specification's. -/
def readingVocabulary (voc : Voc) (o : Json) : Except String Voc := do
  codecVocabulary o "decoderVocabulary" (← codecVocabulary o "vocabulary" voc)

/-- A case's codec options: the codec's, and the case's own `options` for what the codec does not state (D79: a codec
writing nothing has its `write` there, and reads what it writes). -/
def caseOptions (o c : Json) : Json :=
  match o.getObjValD "options", c.getObjValD "options" with
  | .obj a, .obj b => Json.obj (b.toList.foldl (fun m (k, v) => if (a.get? k).isSome then m else m.insert k v) a)
  | .null, b => b
  | a, _ => a

/-- A `read` case: the text, the codec named; the value read, or the reason it is refused. -/
def readCase (voc : Voc) (codecs readings : Json) (c : Json) : Except String Json := do
  let some t := ((c.getObjValD "args").getArr?.toOption.bind (·[0]?)).bind (·.getStr?.toOption)
    | throw "malformed: read takes a text"
  let some name := str? c "codec" | throw "malformed: read names a codec"
  let .ok o := codecs.getObjVal? name | throw s!"malformed: no codec {name}"
  if (o.getObjValD "valid") == Json.bool false then throw s!"malformed: codec {name} is invalid"
  match readText (← readingVocabulary voc o) (codecOf readings (caseOptions o c)) t with
  | .ok (d, v) => pure (valJson d v)
  | .error e => pure (Json.str e)

end Spec.Read
