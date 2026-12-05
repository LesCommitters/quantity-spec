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

/-- A checker's verdict: the instances examined and the violations found. -/
structure Verdict where
  support : Nat := 0
  violations : Array String := #[]

def isReason (j : Json) : Bool := match j with | .str s => reasons.contains s | _ => false

/-- A case's outcome at a level: the level's, else the theory's. -/
def atLevel (c : Json) (l : String) : Json :=
  ((c.getObjValD "levels").getObjVal? l).toOption.getD (c.getObjValD "expect")

/-- The value objects in an outcome: itself, a sequence's steps, an allocation's shares. -/
partial def valuesIn (o : Json) : List Json := match o with
  | .arr xs => xs.toList.flatMap valuesIn
  | .obj _ => [o]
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
    let ops := ((env.entry.getObjValD "domains").getObjValAs? (List String) "quotients").toOption.getD []
    if hasValue && unit.isNone && ops.contains op then some (decimalText t) else none
  | "rational-only" => if hasValue then some (!hasPi t) else none
  | "integer-exponents" =>
    match str? v "dimension" with | some d => some (!d.contains '/') | none => none
  | "no-complex" => some (v.getObjVal? "re").toOption.isNone
  | "no-calendar" => some (v.getObjVal? "date").toOption.isNone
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

/-! ## profile-levels: what a profile declares is used, never parametric, and covers what its representations lack -/

def profileLevels (env : Env) (suite : Array Json) : Verdict := Id.run do
  let mut r : Verdict := {}
  let declared := (env.profile.getObjValAs? (List String) "levels").toOption.getD []
  for l in declared do
    r := { r with support := r.support + 1 }
    if parametricLevels.contains l then
      r := { r with violations := r.violations.push s!"the profile declares {l}, parametric: never declared" }
    else if !suite.any (fun c => ((c.getObjValD "levels").getObjVal? l).toOption.isSome) then
      r := { r with violations := r.violations.push s!"the profile declares {l}, which no case of its suite has" }
  let profileReps := (env.profile.getObjValAs? (List String) "representations").toOption.getD []
  if profileReps.isEmpty then return r
  let held (k : String) : Bool := profileReps.any fun rep =>
    ((((env.reps.getObjValD "representations").getObjValD rep).getObjValAs? (List String) "holds").toOption.getD []).contains k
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
  let declared := (env.profile.getObjValAs? (List String) "levels").toOption.getD []
  match declared with
  | l :: _ => env.profile.setObjVal! "levels" (toJson (declared.erase l))
  | [] => env.profile.setObjVal! "levels" (toJson (parametricLevels.take 1))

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
   ("profile-levels", { check := profileLevels, mutateProfile := some profileLevelsProfile })]

/-- A property's mutant, run: `none` if it applies to nothing in this suite, else whether the checker caught it. -/
def caught (p : Property) (env : Env) (suite : Array Json) : Option Bool :=
  match p.mutateProfile with
  | some m => some !(p.check { env with profile := m env } suite).violations.isEmpty
  | none => (p.mutateSuite env suite).map fun s => !(p.check env s).violations.isEmpty

end Spec.Properties
