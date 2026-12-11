import QuantitySpec.Oracle

/-! # Properties of a suite: the catalogue's checkers

Each property of spec/properties.json is a proposition over a suite, a profile and the vocabulary. Here each has a
checker, which counts the instances it examined (its support) and returns its violations, and a mutant: a planted
error it must catch. The registry and the catalogue name the same properties (a drift check, in Docs); a property
with no support in any suite, or whose mutant no suite catches, is drift too. -/

open Lean

namespace Spec.Properties

/-- What a checker reads: the vocabulary, its catalogue entry, the profile, the representation catalogue. -/
structure Env where
  voc : Voc
  entry : Json
  profile : Json
  reps : Json

/-- The string lists an `Env` holds, each present and well-typed or absent: `validate` is run before any checker, so
`listOf` never meets a malformed one (it is `[]` for an absent field only). -/
def listOf (j : Json) (k : String) : List String :=
  match field? j k with | .ok (some l) => l | _ => []

/-- The `Env`'s lists read strictly: a field present of another type is an error, never an empty list. -/
def Env.validate (env : Env) (repNames : List String) : Except String Unit := do
  let _ ← field? (α := List String) (env.entry.getObjValD "domains") "quotients"
  let _ ← field? (α := List String) env.profile "levels"
  let _ ← field? (α := List String) env.profile "representations"
  for rep in repNames do
    let _ ← field? (α := List String) ((env.reps.getObjValD "representations").getObjValD rep) "holds"

/-- A checker's verdict: the instances examined and the violations found. -/
structure Verdict where
  support : Nat := 0
  violations : Array String := #[]

/-- A reason: its literal, or an outcome viewed (none, or a failure) that keeps it. -/
def isReason (j : Json) : Bool := match j with
  | .str s => reasons.contains s
  | .obj _ => (j.getObjVal? "failure").isOk || (match j.getObjVal? "option" with | .ok .null => true | _ => false)
  | _ => false

/-- A case's outcome at a level: the level's, else the theory's. -/
def atLevel (c : Json) (l : String) : Json :=
  match (c.getObjValD "levels").getObjVal? l with
  | .ok v => v
  | .error _ => c.getObjValD "expect"

/-- The value objects in an outcome: itself, a sequence's steps, an allocation's shares. -/
partial def valuesIn (o : Json) : List Json := match o with
  | .arr xs => xs.toList.flatMap valuesIn
  -- an outcome viewed as an option or a result holds its value
  | .obj _ => match o.getObjVal? "option", o.getObjVal? "success" with
    | .ok v, _ | _, .ok v => valuesIn v
    | _, _ => if (o.getObjVal? "failure").isOk then [] else [o]
  | _ => []

def hasPi (t : String) : Bool := (t.splitOn "π").length > 1

def about (c : Json) : String := (str? c "about").getD ""

/-- Whether a value text is a rational with a finite decimal. -/
def decimalText (t : String) : Bool := !hasPi t && ((parseRat t).map isDecimal).getD false

/-- The amount of a value in a unit, as a text: the value less the unit's origin (a point), over its factor. -/
def amountText (voc : Voc) (u : String) (v : Json) : Option String := do
  let t ← str? v "value"
  let x ← Reals.Sym.parse t parseRat
  let (_, f) ← (unitSym voc u).toOption
  let origin : Rat := if (v.getObjValD "point") == Json.bool true then (voc.origins.get? u).getD 0 else 0
  let a ← (x.sub (Reals.Sym.ofRat origin)).div f
  pure a.text

/-! ## holdable: at each level, every value of an outcome is one the level holds -/

/-- The holdability of one value at a level, in a case: `none` outside the level's domain, else whether it holds. -/
def holds (env : Env) (l : String) (c : Json) (v : Json) : Option Bool :=
  let op := (str? c "op").getD ""
  let unit := str? c "unit"
  let t := (str? v "value").getD ""
  let hasValue := (v.getObjVal? "value").toOption.isSome
  match l with
  | "decimal-amounts" =>
    if !hasValue then none
    else match unit with
      | some u => some (((amountText env.voc u v).map decimalText).getD false)
      | none => if op == "ratio" || op == "sequence" then some (decimalText t) else none
  | "decimal-in-base" =>
    let ops := listOf (env.entry.getObjValD "domains") "quotients"
    if hasValue && unit.isNone && ops.contains op then some (decimalText t) else none
  | "rational-only" => if hasValue then some (!hasPi t) else none
  | "integer-exponents" =>
    match str? v "dimension" with | some d => some (!d.contains '/') | none => none
  | "no-complex" => some (v.getObjVal? "re").toOption.isNone
  | "no-calendar" => some (v.getObjVal? "date").toOption.isNone
  | "no-logarithmic" => some (v.getObjVal? "level").toOption.isNone
  | "linear-only" => some (v.getObjValD "point" != Json.bool true && (v.getObjVal? "date").toOption.isNone &&
      (v.getObjVal? "level").toOption.isNone)
  | _ => none

def holdable (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    for l in levels do
      let o := atLevel c l
      if l == "no-state" && str? c "op" == some "sequence" then
        r := { r with support := r.support + 1 }
        if !isReason o then r := { r with violations := r.violations.push s!"{about c} at no-state: {o.compress}" }
        continue
      if isReason o then
        -- a reason holds; count it where the theory's outcome was in the level's domain
        if (valuesIn (c.getObjValD "expect")).any (fun v => (holds env l c v).isSome) then
          r := { r with support := r.support + 1 }
        continue
      for v in valuesIn o do
        match holds env l c v with
        | none => pure ()
        | some true => r := { r with support := r.support + 1 }
        | some false =>
          r := { r with support := r.support + 1,
                        violations := r.violations.push s!"{about c} at {l}: {v.compress} is not held there" }
  r

/-- Its mutant: a level's reason removed where the theory's value is not held there. -/
def holdableMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    for l in ["decimal-amounts", "decimal-in-base", "rational-only"] do
      if isReason (atLevel c l) && (valuesIn (c.getObjValD "expect")).any (fun v => holds env l c v == some false) then
        let ls := match c.getObjValD "levels" with | .obj kv => Json.obj (kv.erase l) | j => j
        return some (suite.set! i (c.setObjVal! "levels" ls))
  none

/-! ## level-direction: a level only replaces values by reasons (refines), or reasons by values (coarsens) -/

/-- An outcome refining the theory's: equal, a reason, or a sequence equal up to its first reason. -/
partial def refines (o e : Json) : Bool :=
  o == e || isReason o || match o, e with
    | .arr os, .arr es => os.size == es.size && Id.run do
        for (x, y) in os.toList.zip es.toList do
          if x == y then continue
          return isReason x
        return true
    | _, _ => false

def levelDirection (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let dirs := env.entry.getObjValD "levels"
  for c in suite do
    let e := c.getObjValD "expect"
    match c.getObjValD "levels" with
    | .obj kv =>
      for (l, o) in kv.toList do
        r := { r with support := r.support + 1 }
        let ok := match str? dirs l with
          | some "refines" => refines o e
          | some "coarsens" => o == e || isReason e
          | _ => false
        if !ok then r := { r with violations := r.violations.push s!"{about c} at {l}: {o.compress}, the theory {e.compress}" }
    | _ => pure ()
  r

def levelDirectionMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  let dirs := env.entry.getObjValD "levels"
  for i in [0:suite.size] do
    let c := suite[i]!
    if let .obj kv := c.getObjValD "levels" then
      for (l, o) in kv.toList do
        if str? dirs l == some "refines" && isReason o && (c.getObjValD "expect") matches .obj _ then
          let planted := Json.mkObj [("dimension", "m"), ("value", "7/3")]
          return some (suite.set! i (c.setObjVal! "levels" (Json.obj (kv.insert l planted))))
  none

/-! ## groups: a group's cases have one expected outcome; at a level each gives the group's outcome there or a reason -/

def groups (_ : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let mut heads : Std.HashMap String Json := {}
  for c in suite do
    if (c.getObjVal? "group").toOption.isNone then heads := heads.insert (about c) c
  for c in suite do
    let some g := str? c "group" | continue
    r := { r with support := r.support + 1 }
    let some h := heads.get? g
      | r := { r with violations := r.violations.push s!"group {g}: no case with that about" }; continue
    if c.getObjValD "expect" != h.getObjValD "expect" then
      r := { r with violations := r.violations.push s!"group {g}: {about c} expects {(c.getObjValD "expect").compress}" }
    for l in levels do
      let o := atLevel c l
      if !(o == atLevel h l || isReason o) then
        r := { r with violations := r.violations.push s!"group {g} at {l}: {about c} gives {o.compress}" }
  r

def groupsMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if (c.getObjVal? "group").toOption.isSome && (c.getObjValD "expect") matches .obj _ then
      return some (suite.set! i (c.setObjVal! "expect" (Json.mkObj [("dimension", "m"), ("value", "-7/3")])))
  none

/-! ## observers: equality, hash and every order agree with the value; the suite's comparisons agree with it too -/

/-- Each `compare` of two quantities expects the sign of their difference: `0` exactly when the values are equal (the
equality an implementation's observers must agree with), and the opposite sign with the operands swapped. -/
def observers (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    if str? c "op" != some "compare" then continue
    let .ok (e : Int) := c.getObjValAs? Int "expect" | continue
    let [a, b] := ((c.getObjValD "args").getArr?.toOption.getD #[]).toList | continue
    let .ok (da, va) := value env.voc none a | continue
    let .ok (db, vb) := value env.voc none b | continue
    if da != db then continue
    r := { r with support := r.support + 1 }
    let sign : Int := if va > vb then 1 else if va < vb then -1 else 0
    if e != sign then
      r := { r with violations := r.violations.push s!"{about c}: expects {e}, the values order as {sign}" }
  r

def observersMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if str? c "op" == some "compare" && c.getObjValD "expect" == toJson (1 : Int) then
      return some (suite.set! i (c.setObjVal! "expect" (toJson (-1 : Int))))
  none

/-! ## merges-commute: two vocabularies merge alike in either order (text.md TV3) -/

/-- Each `merge` of two definitions has its case in the other order, which expects the same. -/
def mergesCommute (_ : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let mut byArgs : Std.HashMap String Json := {}
  for c in suite do
    if str? c "op" == some "merge" then
      byArgs := byArgs.insert (Json.arr #[c.getObjValD "args", c.getObjValD "codecs"]).compress (c.getObjValD "expect")
  for c in suite do
    if str? c "op" != some "merge" then continue
    let .ok #[a, b] := (c.getObjValD "args").getArr?
      | r := { r with violations := r.violations.push s!"{about c}: a merge without two arguments" }; continue
    r := { r with support := r.support + 1 }
    -- with codecs, each declaration keeps its own: the other order swaps both
    let codecs := match (c.getObjValD "codecs").getArr? with
      | .ok #[k1, k2] => Json.arr #[k2, k1]
      | _ => c.getObjValD "codecs"
    match byArgs.get? (Json.arr #[Json.arr #[b, a], codecs]).compress with
    | none => r := { r with violations := r.violations.push s!"{about c}: no case in the other order" }
    | some e =>
      if e != c.getObjValD "expect" then
        r := { r with violations := r.violations.push s!"{about c}: the other order expects {e.compress}" }
  r

def mergesCommuteMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if str? c "op" == some "merge" && c.getObjValD "expect" != Json.str "malformed" then
      return some (suite.set! i (c.setObjVal! "expect" (Json.str "malformed")))
  none

/-! ## entries-agree: an outcome is the same through every entry point a host offers to it (D76) -/

/-- What a case asks, its notes left out: the key a view's inner case is found by. -/
def asked (c : Json) : String :=
  match c with
  | .obj kv => (Json.mkObj (kv.toList.filter (fun (k, _) => !["about", "expect", "features", "finding", "regression",
      "anchor", "group", "levels", "orbit", "refusable", "cost"].contains k))).compress
  | _ => c.compress

/-- An outcome through a view: none or some, a failure or a success; `unsupported` as it is. -/
def throughView (view : String) (o : Json) : Json :=
  if o == Json.str "unsupported" then o
  else
    let reason := match o with | .str _ => true | _ => false
    if view == "option" then Json.mkObj [("option", if reason then Json.null else o)]
    else Json.mkObj [(if reason then "failure" else "success", o)]

/-- Each view of a case the suite also asks directly carries that case's outcome, as the view states it: the host's
entry points agree. The other entry points a host offers (its schemas, its writers however made, its throwing forms,
its duration type, its printed and serialised forms) are held by its runner to every case. -/
def entriesAgree (_ : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let mut direct : Std.HashMap String Json := {}
  for c in suite do direct := direct.insert (asked c) (c.getObjValD "expect")
  for c in suite do
    if str? c "op" != some "view" then continue
    let some inner := ((c.getObjValD "args").getArr?.toOption.getD #[])[0]? | continue
    let some o := direct.get? (asked inner) | continue
    r := { r with support := r.support + 1 }
    let want := throughView ((str? c "view").getD "") o
    if c.getObjValD "expect" != want then
      r := { r with violations := r.violations.push s!"{about c}: expects {(c.getObjValD "expect").compress}, the case itself {o.compress}" }
  r

def entriesAgreeMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  let mut direct : Std.HashSet String := {}
  for c in suite do direct := direct.insert (asked c)
  for i in [0:suite.size] do
    let c := suite[i]!
    if str? c "op" != some "view" then continue
    let some inner := ((c.getObjValD "args").getArr?.toOption.getD #[])[0]? | continue
    if direct.contains (asked inner) then
      return some (suite.set! i (c.setObjVal! "expect" (Json.mkObj [("option", Json.str "another")])))
  none

/-! ## texts-reread: every text a case expects reads back to the value it writes (text.md TW21) -/

/-- The ops whose answer is a text of a value: each text with the argument it writes (`one-unit` writes each argument
in turn, the others their first). -/
def textOps : List String := ["write", "compact", "canonicalText", "pointText"]

def rereadPairs (c : Json) : Array (Json × Json) := Id.run do
  let .ok args := (c.getObjValD "args").getArr? | return #[]
  let e := c.getObjValD "expect"
  match e.getObjVal? "texts", e.getObjVal? "text" with
  | .ok (.arr ts), _ => return (args.zip ts)
  | _, .ok t => match args[0]? with | some a => return #[(a, t)] | none => return #[]
  | _, _ => return #[]

/-- A text expected of a value is read, through the vocabulary's declared symbols only, to that value: a writer
writes only what its reader reads back (TW21). -/
def textsReread (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    if !textOps.contains ((str? c "op").getD "") then continue
    for (a, t) in rereadPairs c do
      let .ok x := value env.voc none a | continue
      r := { r with support := r.support + 1 }
      match value env.voc none t with
      | .ok y => if y != x then r := { r with violations := r.violations.push s!"{about c}: {t.compress} reads as {y.2} {y.1.text}" }
      | .error m => r := { r with violations := r.violations.push s!"{about c}: {t.compress} is not read: {m}" }
  r

/-- A text in a symbol the vocabulary does not declare (`Mm`, which D14's compact once wrote). -/
def textsRereadMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if str? c "op" == some "write" then
      if let .ok (.str t) := (c.getObjValD "expect").getObjVal? "text" then
        let amount := (t.splitOn " ").headD t
        return some (suite.set! i (c.setObjVal! "expect" (Json.mkObj [("text", Json.str s!"{amount} Mm")])))
  none

/-! ## readings-named: a text is read to a value or refused for a named reason (TR25, D66) -/

def readingReasons : List String :=
  ["scientific", "timesTen", "plus", "unicodeMinus", "bareFraction", "trailingPoint", "leadingZeros", "extraSpace",
   "attachedUnit", "lookalikes", "ungrouped", "unitless", "unitBefore", "parentheses", "anyCase", "compound",
   "fractions", "spaceProduct", "range", "digits", "unknownSymbol", "noAmount", "syntax", "ambiguous",
   "zeroDenominator", "improperFraction", "compoundOrder", "excessDecimals"]

/-- Every `read` case expects a value, or a reason of TR25, and that reason is the oracle's for its text and codec:
a refusal that says what would have read it, never one guessed or left unnamed. -/
def readingsNamed (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    if str? c "op" != some "read" then continue
    r := { r with support := r.support + 1 }
    let e := c.getObjValD "expect"
    match e with
    | .str t => if !readingReasons.contains t then
        r := { r with violations := r.violations.push s!"{about c}: {t} is no reason of TR25" }
    | _ => if (str? e "dimension").isNone then
        r := { r with violations := r.violations.push s!"{about c}: {e.compress} is neither a value nor a reason" }
    match env.voc.reader c with
    | .ok o => if o != e then r := { r with violations := r.violations.push s!"{about c}: {e.compress}, the reader {o.compress}" }
    | .error m => r := { r with violations := r.violations.push s!"{about c}: not read: {m}" }
  r

/-- A refusal unnamed, as units-golden recorded it (`null`). -/
def readingsNamedMutant (_ : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if str? c "op" == some "read" && (c.getObjValD "expect").getStr?.isOk then
      return some (suite.set! i (c.setObjVal! "expect" (Json.str "refused")))
  none

/-! ## encodings-reread: what a codec writes, it reads back to the value, and writes again the same (TW21) -/


/-- Whether an encode case's codec rounds (D79): its `write`, the case's when it states one, is a precision for some
dimension, not `fraction` throughout. -/
def encodeRounds (env : Env) (c : Json) : Bool :=
  let k := (str? c "codec").getD ""
  let w := match (c.getObjValD "options").getObjValD "write" with
    | .null => env.voc.codecs.getObjValD k |>.getObjValD "options" |>.getObjValD "write"
    | w => w
  w != Json.null && w != Json.str "fraction" &&
    !(match w with | .obj kv => kv.toList.all (·.2 == Json.str "fraction") | _ => false)
/-- Every `encode` case of a codec that writes expects a text or a reason of the writer (one by a codec writing nothing
is malformed, D79: no writer's); a text, read by the case's codec, is a value, the quantity's own where no precision
rounds it, and written again by the codec it is the same text: a fixed point. -/
def encodingsReread (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    if str? c "op" != some "encode" || c.getObjValD "expect" == Json.str "malformed" then continue
    r := { r with support := r.support + 1 }
    let bad (m : String) := r.violations.push s!"{about c}: {m}"
    let e := c.getObjValD "expect"
    let some t := (str? e "text") | do
      if !(["non-terminating", "inexact", "out-of-range", "unreadable"].contains ((e.getStr?.toOption).getD "")) then
        r := { r with violations := bad s!"{e.compress} is neither a text nor a writer's reason" }
      continue
    let some k := str? c "codec" | continue
    let readAs (text codec : String) := env.voc.reader (Json.mkObj ([("op", Json.str "read"), ("args", Json.arr #[Json.str text]),
      ("codec", Json.str codec)] ++ (if codec == k then (match c.getObjVal? "options" with
        | .ok o => [("options", o)] | .error _ => []) else [])))
    match readAs t k with
    | .ok (.str why) => r := { r with violations := bad s!"{t} is refused by its codec: {why}" }
    | .error m => r := { r with violations := bad s!"{t} not read: {m}" }
    | .ok v =>
      let rounds := encodeRounds env c
      if !rounds then
        -- the quantity: its text read by the codec `from` names, else the plain one; or an operation's outcome (D72)
        let arg : Option Json := (c.getObjValD "args").getArr?.toOption.bind (·[0]?)
        let quantity : Except String Json := match arg with
          | some (Json.str q) => readAs q ((str? c "from").getD "plain")
          | some a => (value env.voc none a).map fun (d, v) => valJson d v
          | none => .error "no quantity"
        match quantity with
        | .ok v' => if v != v' then r := { r with violations := bad s!"{t} reads {v.compress}, the quantity is {v'.compress}" }
        | .error m => r := { r with violations := bad s!"the quantity not read: {m}" }
      let stated : List (String × Json) := match c.getObjVal? "options" with | .ok o => [("options", o)] | .error _ => []
      let again := env.voc.encoder (Json.mkObj ([("op", Json.str "encode"), ("args", Json.arr #[Json.str t]),
        ("codec", Json.str k), ("from", Json.str k)] ++ stated))
      match again with
      | .ok o => if o != e then r := { r with violations := bad s!"{t} written again is {o.compress}" }
      | .error m => r := { r with violations := bad s!"{t} not written again: {m}" }
  r

/-- A writer that writes another value: a digit before the amount, where no precision rounds. -/
def encodingsRereadMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    let some t := str? (c.getObjValD "expect") "text" | continue
    let k := (str? c "codec").getD ""
    if str? c "op" != some "encode" || !(t.front.isDigit) then continue
    if encodeRounds env c then continue
    return some (suite.set! i (c.setObjVal! "expect" (Json.mkObj [("text", Json.str ("1" ++ t))])))
  none

/-! ## profile-levels: what a profile declares is used, never parametric, and covers what its representations lack -/

def profileLevels (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let declared := listOf env.profile "levels"
  for l in declared do
    r := { r with support := r.support + 1 }
    if parametricLevels.contains l then
      r := { r with violations := r.violations.push s!"the profile declares {l}, parametric: never declared" }
    else if !suite.any (fun c => ((c.getObjValD "levels").getObjVal? l).toOption.isSome) then
      r := { r with violations := r.violations.push s!"the profile declares {l}, which no case of its suite has" }
  let profileReps := listOf env.profile "representations"
  if profileReps.isEmpty then return r
  let held (k : String) : Bool := profileReps.any fun rep =>
    (listOf ((env.reps.getObjValD "representations").getObjValD rep) "holds").contains k
  match env.entry.getObjValD "needs" with
  | .obj kv =>
    for (l, k) in kv.toList do
      let some kind := k.getStr?.toOption | continue
      r := { r with support := r.support + 1 }
      if !held kind && !declared.contains l && suite.any (fun c => ((c.getObjValD "levels").getObjVal? l).toOption.isSome) then
        r := { r with violations := r.violations.push s!"the representations {profileReps} hold no {kind} value and the suite has cases at {l}: the profile declares it" }
  | _ => pure ()
  r

/-- Its mutant is in the profile: a needed level forgotten (or, with none, a parametric level declared). -/
def profileLevelsProfile (env : Env) : Json :=
  let declared := listOf env.profile "levels"
  match declared with
  | l :: _ => env.profile.setObjVal! "levels" (toJson (declared.erase l))
  | [] => env.profile.setObjVal! "levels" (toJson (parametricLevels.take 1))

/-! ## unsupported-first: a case using what a level lacks is unsupported there, before any other reason -/

/-- The texts a case's inputs write: its arguments (nested ones too), their `of` and `unit`, the case's unit. -/
partial def inputTexts (a : Json) : List String := match a with
  | .str t => [t]
  | .arr xs => xs.toList.flatMap inputTexts
  | .obj _ => ((a.getObjValD "args").getArr?.toOption.getD #[]).toList.flatMap inputTexts ++
      (str? a "of").toList ++ (str? a "unit").toList
  | _ => []

/-- The unit symbols a text names: its words after the amount, split at products, quotients and powers. -/
def symbolsOf (t : String) : List String :=
  let words := (t.splitOn " ").drop 1
  let words := if words.isEmpty then [t] else words
  words.flatMap fun w => ((w.map fun ch => if ch == '/' || ch == '·' || ch == '(' || ch == ')' then ' ' else ch).splitOn " ").map
    fun p => ((p.splitOn "^").headD "")

partial def anyObj (p : Json → Bool) (a : Json) : Bool := match a with
  | .arr xs => xs.any (anyObj p)
  | .obj _ => p a || ((a.getObjValD "args").getArr?.toOption.getD #[]).any (anyObj p)
  | _ => false

def isDate (t : String) : Bool :=
  let cs := t.toList
  cs.length == 10 && cs[4]? == some '-' && cs[7]? == some '-' && (cs.filter Char.isDigit).length == 8

/-- Whether a case uses the capability a level lacks: `none` for a level that lacks none. -/
def uses (voc : Voc) (l : String) (c : Json) : Option Bool :=
  -- a `read` case's text is input to a codec, not a value: no level acts on it (D66)
  let texts := if str? c "op" == some "read" || str? c "op" == some "encode" then [] else inputTexts (c.getObjValD "args") ++ (str? c "unit").toList
  let syms := texts.flatMap symbolsOf
  -- a power with a fractional exponent, of a quantity or of a unit; a dimension written with one
  let rationalPower (j : Json) : Bool := ((str? j "op" == some "pow" || str? j "op" == some "unitPow") &&
    (j.getObjVal? "n").toOption.isSome && (j.getObjValAs? Int "n").toOption.isNone) ||
    (str? j "op" == some "dimension" && ((str? j "text").map hasFractionalExponent).getD false)
  match l with
  | "rational-only" => some (texts.any hasPi || syms.any (voc.symbolic.contains ·))
  | "linear-only" => some (syms.any fun x => voc.origins.contains x || voc.levelUnits.contains x)
  | "no-calendar" => some (texts.any isDate)
  | "no-logarithmic" => some (syms.any (voc.levelUnits.contains ·))
  | "no-complex" => some (anyObj (fun j => (j.getObjVal? "re").toOption.isSome) (c.getObjValD "args"))
  | "integer-exponents" => some (rationalPower c || anyObj rationalPower (c.getObjValD "args"))
  | "no-state" => some (str? c "op" == some "sequence")
  | _ => none

def unsupportedFirst (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    -- a case malformed in the theory is rejected before any level
    if c.getObjValD "expect" == Json.str "malformed" then continue
    for l in levels do
      if uses env.voc l c == some true then
        r := { r with support := r.support + 1 }
        if atLevel c l != Json.str "unsupported" then
          r := { r with violations := r.violations.push s!"{about c} at {l}: {(atLevel c l).compress}, not unsupported" }
  r

def unsupportedFirstMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if uses env.voc "no-complex" c == some true && c.getObjValD "expect" != Json.str "malformed" then
      let ls := match c.getObjValD "levels" with | .obj kv => Json.obj (kv.erase "no-complex") | j => j
      return some (suite.set! i (c.setObjVal! "levels" ls))
  none

/-! ## affine: points (temperatures on a scale, levels, dates) combine as points of an affine space -/

/-- Whether an argument is a point: a text in a point unit or a level unit, or a date. -/
def isPoint (voc : Voc) (a : Json) : Bool := match a with
  | .str t => isDate t || match (t.splitOn " ").getLast? with
    | some u => voc.origins.contains u || voc.levelUnits.contains u
    | none => false
  | _ => false

/-- The rule a sum or difference of two arguments falls under: a point plus a point, or a displacement minus a point,
is not defined (refused); `none` for any other. -/
def affineRule (voc : Voc) (c : Json) : Option String :=
  match str? c "op", (c.getObjValD "args").getArr?.toOption.map (·.toList) with
  | some "sum", some [a, b] => if isPoint voc a && isPoint voc b then some "a point plus a point" else none
  | some "subtract", some [a, b] =>
    if !isPoint voc a && isPoint voc b then some "a displacement minus a point" else none
  | _, _ => none

def affine (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    let some rule := affineRule env.voc c | continue
    r := { r with support := r.support + 1 }
    let e := c.getObjValD "expect"
    -- an argument is read before it is combined: one that is no point of its scale (below its lowest point, D52)
    -- answers with its reason first
    let .ok args := (c.getObjValD "args").getArr?
      | r := { r with violations := r.violations.push s!"{about c}: a sum or difference without args" }; continue
    let unread := args.any fun a =>
      match value env.voc none a with | .error m => m.startsWith "reason:" | .ok _ => false
    if unread then
      if !isReason e then r := { r with violations := r.violations.push s!"{about c}: an argument is no point, yet {e.compress}" }
      continue
    if e != Json.str "refused" && e != Json.str "malformed" then
      r := { r with violations := r.violations.push s!"{about c}: {rule} gives {e.compress}, not refused" }
  r

def affineMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    if (affineRule env.voc c).isSome && c.getObjValD "expect" == Json.str "refused" then
      return some (suite.set! i (c.setObjVal! "expect" (Json.mkObj [("level", "27"), ("unit", "dBm")])))
  none

/-! ## kinds: quantities of two kinds are not combined; a quantity of no kind takes any kind of its dimension -/

/-- The operations only quantities of one kind combine in (VIM 1.2), as the oracle reads them. -/
def sameKindOps : List String :=
  ["sum", "subtract", "compare", "min", "max", "ratio", "round", "allocate", "sumAll", "ratioRounded", "remainder",
   "divideAndRemainder", "isLessThan", "isLessThanOrEqualTo", "isGreaterThan", "isGreaterThanOrEqualTo", "clamp",
   "between", "equalsWithin", "isMultipleOf"]

/-- The operations a kind alone refuses among quantities of one dimension: no order or domain of their own. -/
def kindOnlyOps : List String := ["sum", "subtract", "compare", "min", "max", "ratio"]

/-- The kinds the arguments name, each once: a declared kind, a symbol's, or a ratio of one dimension's. -/
def namedKinds (voc : Voc) (args : Array Json) : List String :=
  args.toList.filterMap (kindOf voc) |>.eraseDups

/-- An argument read first answers with its reason (a point below its scale's lowest, D52); only a point is read so,
and its value is small: no other argument's value is computed (an exact value may be past any memory). -/
def unread (voc : Voc) (args : Array Json) : Bool :=
  args.any fun a => isPoint voc a && match value voc none a with | .error m => m.startsWith "reason:" | .ok _ => false

/-- An argument's dimension, from the unit it is written in, its value never computed; none for an expression. -/
def dimWritten (voc : Voc) (a : Json) : Option Dim :=
  (symbolWritten a).bind fun u => (unitOf voc.units u).toOption.map (·.1)

/-- The kinds of a case's arguments: two kinds refuse (`clash`), or one kind or none refuses nothing (`adopt`). -/
def kindsBy (clash : Bool) (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  for c in suite do
    let some op := str? c "op" | continue
    if !sameKindOps.contains op then continue
    let .ok args := (c.getObjValD "args").getArr? | continue
    let e := c.getObjValD "expect"
    if e == Json.str "malformed" || unread env.voc args then continue
    match namedKinds env.voc args with
    | _ :: _ :: _ =>
      -- two kinds: refused, whatever the arithmetic
      if !clash then continue
      r := { r with support := r.support + 1 }
      if e != Json.str "refused" then
        r := { r with violations := r.violations.push s!"{about c}: {op} of two kinds gives {e.compress}, not refused" }
    | _ =>
      -- one kind or none, one dimension, no point and no other refusal of the operation: the kind refuses nothing
      -- a unit asked may refuse the result (a length asked in seconds): only a case asking none is examined
      if clash || !kindOnlyOps.contains op || args.size != 2 || args.any (isPoint env.voc) ||
          (c.getObjVal? "unit").isOk then continue
      let some da := dimWritten env.voc args[0]! | continue
      let some db := dimWritten env.voc args[1]! | continue
      if da != db then continue
      r := { r with support := r.support + 1 }
      if e == Json.str "refused" then
        r := { r with violations := r.violations.push s!"{about c}: {op} of one kind and dimension is refused" }
  r

def kinds := kindsBy true
def kindsAdopt := kindsBy false

/-- Two planted errors: a sum of two kinds given a value, and a sum within one kind refused. -/
def kindsMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    let .ok args := (c.getObjValD "args").getArr? | continue
    if str? c "op" == some "sum" && c.getObjValD "expect" == Json.str "refused" &&
        (namedKinds env.voc args).length > 1 then
      return some (suite.set! i (c.setObjVal! "expect" (Json.str "2 Gy")))
  none

def kindsAdoptMutant (env : Env) (suite : Array Json) : Option (Array Json) := Id.run do
  for i in [0:suite.size] do
    let c := suite[i]!
    let .ok args := (c.getObjValD "args").getArr? | continue
    if str? c "op" == some "sum" && !isReason (c.getObjValD "expect") && args.size == 2 &&
        (namedKinds env.voc args).length == 1 && !args.any (isPoint env.voc) then
      return some (suite.set! i (c.setObjVal! "expect" (Json.str "refused")))
  none

/-! ## The registry -/

/-- A property: its checker and its mutant (of the suite, or of the profile). -/
structure Property where
  check : Env → Array Json → Verdict
  mutateSuite : Env → Array Json → Option (Array Json) := fun _ _ => none
  mutateProfile : Option (Env → Json) := none

def registry : List (String × Property) :=
  [("holdable", { check := holdable, mutateSuite := holdableMutant }),
   ("level-direction", { check := levelDirection, mutateSuite := levelDirectionMutant }),
   ("groups", { check := groups, mutateSuite := groupsMutant }),
   ("profile-levels", { check := profileLevels, mutateProfile := some profileLevelsProfile }),
   ("unsupported-first", { check := unsupportedFirst, mutateSuite := unsupportedFirstMutant }),
   ("affine", { check := affine, mutateSuite := affineMutant }),
   ("kinds", { check := kinds, mutateSuite := kindsMutant }),
   ("kinds-adopt", { check := kindsAdopt, mutateSuite := kindsAdoptMutant }),
   ("observers", { check := observers, mutateSuite := observersMutant }),
   ("merges-commute", { check := mergesCommute, mutateSuite := mergesCommuteMutant }),
   ("texts-reread", { check := textsReread, mutateSuite := textsRereadMutant }),
   ("readings-named", { check := readingsNamed, mutateSuite := readingsNamedMutant }),
   ("encodings-reread", { check := encodingsReread, mutateSuite := encodingsRereadMutant }),
   ("entries-agree", { check := entriesAgree, mutateSuite := entriesAgreeMutant })]

/-- A property's mutant, run: `none` if it applies to nothing in this suite, else whether the checker caught it. -/
def caught (p : Property) (env : Env) (suite : Array Json) : Option Bool :=
  match p.mutateProfile with
  | some m => some !(p.check { env with profile := m env } suite).violations.isEmpty
  | none => (p.mutateSuite env suite).map fun s => !(p.check env s).violations.isEmpty

end Spec.Properties
