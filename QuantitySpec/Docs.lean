/-
`docs <exact suite.jsonl> <out.md>`: the capabilities page (docs/capabilities.md), built from `spec/` and the exact
suite, so that it never falls behind them; tools/check.sh compares it with the committed page.
-/
import Lean.Data.Json
import QuantitySpec.Oracle
import QuantitySpec.Properties
import Std.Data.HashSet

open Lean

namespace Spec.Docs

def readJson (p : System.FilePath) : IO Json := do
  match Json.parse (← IO.FS.readFile p) with
  | .ok j => pure j
  | .error e => throw (IO.userError s!"{p}: {e}")

/-- Every codec, vendored and the specification's own (`codecsOf`). -/
def readCodecs (spec : System.FilePath) : IO Json := do
  match codecsOf (← readJson (spec / "codecs.json")) (← readJson (spec / "codec-rules.json")) with
  | .ok j => pure j
  | .error e => throw (IO.userError e)

def readLines (p : System.FilePath) : IO (Array Json) := do
  if !(← p.pathExists) then return #[]
  let mut out := #[]
  for line in (← IO.FS.readFile p).splitOn "\n" do
    if line.all Char.isWhitespace then continue
    match Json.parse line with
    | .ok j => out := out.push j
    | .error e => throw (IO.userError s!"{p}: {e}")
  pure out

def ok {α} (what : String) : Except String α → IO α
  | .ok a => pure a
  | .error e => throw (IO.userError s!"{what}: {e}")

/-- The keys `str` reads, each a string wherever a row has it. `str` is `""` for an absent key only: a key present with
another type is rejected by `auditStr` before any report is built, so no row is read through a fallback. -/
def stringKeys : List String := ["about", "domain", "url", "unsourced", "source", "capability", "status", "theory",
  "oracle", "class", "varies", "generator", "id", "decision", "finding", "op", "unit", "anchor", "argument", "name",
  "covers", "of", "codec", "spec", "profile", "$ref", "type", "description"]

/-- A row's string keys, strictly: present and not a string is an error naming the file and the key. -/
def auditStr (what : String) (rows : Array Json) : IO Unit := do
  for row in rows do
    for k in stringKeys do
      match row.getObjVal? k with
      | .ok (.str _) | .error _ => pure ()
      | .ok v => throw (IO.userError s!"{what}: {k} is not a string: {v.compress}")

def strs (j : Json) : List String := (j.getArr?.toOption.getD #[]).toList.filterMap (·.getStr?.toOption)

/-- Whether a text claims a whole set: it says every, each or all, as words. -/
def claimsWhole (t : String) : Bool :=
  let ws := (t.map fun c => if c.isAlpha then c.toLower else ' ').splitOn " "
  ws.contains "every" || ws.contains "each" || ws.contains "all"

/-- What a case shows on one axis of a coverage proposition: its operation, mode, codec, exponent, the month of its
date, its arguments as written, the unit of its first argument or that unit's minor digits, its levels, its
expected outcome (a reason, or the JSON of a value). -/
def shows (minorOf : String → Option String) (c : Json) (axis : String) : List String :=
  let s (k : String) : List String := (c.getObjValAs? String k).toOption.toList
  let args := ((c.getObjValD "args").getArr?.toOption.getD #[]).toList
  let texts := args.filterMap (·.getStr?.toOption)
  let unit : List String := (texts.head?.map fun t => ((t.splitOn " ").getLastD "")).toList
  match axis with
  | "op" => s "op" | "mode" => s "mode" | "codec" => s "codec"
  | "n" => ((c.getObjValD "n").getInt?.toOption.map toString).toList
  | "month" => texts.head?.toList.map fun t => ((t.drop 5).take 2).toString
  | "date" => texts.head?.toList
  | "args" => [", ".intercalate texts]
  | "unit" => unit
  | "minor" => unit.filterMap minorOf
  | "levels" => match c.getObjValD "levels" with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
  | "outcome" => match c.getObjValD "expect" with | .str t => [t] | j => [j.compress]
  | _ => []

/-- A named set, or a literal list. -/
def setOf (named : String → Option (List String)) (j : Json) : Option (List String) :=
  match j with
  | .str n => named n
  | _ => some (strs j)

def cell (s : String) : String := (s.replace "|" "\\|").replace "\n" " "

def domains : List String := ["mathematics", "physics", "economics", "computer science"]

def title (d : String) : String := match d.toList with
  | c :: cs => String.ofList (c.toUpper :: cs)
  | [] => d

/-- FNV-1a, 64 bits, in hex: a stable fingerprint of a reviewed text (not a security measure). -/
def fnv64 (s : String) : String := Id.run do
  let mut h : UInt64 := 0xcbf29ce484222325
  for b in s.toUTF8 do
    h := (h ^^^ b.toUInt64) * 0x100000001b3
  let hex := Nat.toDigits 16 h.toNat
  return String.ofList (List.replicate (16 - hex.length) '0' ++ hex)

inductive Stamp where
  | reviewed (body version hash : String)
  | frozen (body hash : String)
  | log
  | none

def reviewedMark : String := "<!-- reviewed at spec "
def frozenMark : String := "<!-- dated record, content "

/-- A prose file's stamp: its last non-blank line, never a quotation of one; the body is the text before it. -/
def stampOf (t : String) : Stamp :=
  let lines := (t.splitOn "\n").reverse.dropWhile (fun l => l.all Char.isWhitespace) |>.reverse
  match lines.getLast? with
  | none => .none
  | some last =>
    let body := "\n".intercalate lines.dropLast ++ "\n"
    let inside (mark : String) : String := (((last.splitOn mark).getLast?.getD "").splitOn " -->").headD ""
    if last.startsWith reviewedMark then
      match (inside reviewedMark).splitOn ", content " with
      | [v, h] => .reviewed body v h
      | _ => .reviewed body (inside reviewedMark) ""
    else if last.startsWith frozenMark then .frozen body (inside frozenMark)
    else if last.startsWith "<!-- dated record" then .log
    else .none

def proseFiles : IO (Array System.FilePath) := do
  let mut prose : Array System.FilePath := #["README.md", "AGENTS.md", "llms.txt", "CHANGELOG.md"]
  for e in ← System.FilePath.readDir "docs" do
    if e.fileName.endsWith ".md" && e.fileName != "capabilities.md" then prose := prose.push e.path
  return prose

/-- `docs --restamp <file>...`: the review sign-off: each file's stamp set to the current version and its text's hash
(a frozen record's hash only). Run it after rereading the file, never instead. -/
def restamp (files : List String) : IO UInt32 := do
  let versionJ ← readJson ("spec" / "version.json")
  let version := (← ok "spec/version.json spec" (field? (α := String) versionJ "spec")).getD ""
  for f in files do
    let t ← IO.FS.readFile f
    let out := match stampOf t with
      | .reviewed body _ _ => body ++ reviewedMark ++ s!"{version}, content {fnv64 body} -->\n"
      | .frozen body _ => body ++ frozenMark ++ s!"{fnv64 body} -->\n"
      | .log => t
      | .none => let body := String.ofList (t.toList.reverse.dropWhile Char.isWhitespace).reverse ++ "\n\n"; body ++ reviewedMark ++ s!"{version}, content {fnv64 body} -->\n"
    IO.FS.writeFile f out
    IO.println s!"{f}: stamped"
  return 0

/-- **The drift rules, each caught**: every rule of spec/rules.json has a planted error (an edit of one file, `old` to
`new`, which must apply exactly once) that, made in a copy of the repository, trips that rule; and the rules the code
reports (each `rule :=` assignment in this file) are exactly the catalogue's. A rule whose planted error no longer trips it, or a
report naming no catalogued rule, fails. -/
def rules (args : List String) : IO UInt32 := do
  let [suite] := args | IO.eprintln "usage: docs --rules <exact suite.jsonl>"; return 2
  let catalogue := (← readJson ("spec" / "rules.json")).getObjValD "rules"
  let .obj entries := catalogue | IO.eprintln "spec/rules.json: no rules"; return 1
  let mut fails : Array String := #[]
  -- the catalogue and the code name the same rules
  let source ← IO.FS.readFile ("QuantitySpec" / "Docs.lean")
  let coded := ((source.splitOn "rule := \"").drop 1).map (fun p => (p.splitOn "\"").headD "") |>.eraseDups
  let catIds := entries.toList.map (·.1)
  for r in coded do if !catIds.contains r then fails := fails.push s!"rule {r}: reported by the code, not in spec/rules.json"
  for r in catIds do if !coded.contains r then fails := fails.push s!"rule {r}: in spec/rules.json, reported by no code"
  -- a copy of the tracked files and the suite
  let base ← IO.FS.createTempDir
  let listed ← IO.Process.output { cmd := "git", args := #["ls-files", "--cached", "--others", "--exclude-standard"] }
  for f in (listed.stdout.splitOn "\n").filter (!·.isEmpty) do
    let target := base / f
    if let some dir := target.parent then IO.FS.createDirAll dir
    IO.FS.writeBinFile target (← IO.FS.readBinFile f)
  IO.FS.createDirAll (base / "out")
  IO.FS.writeBinFile (base / "out" / "suite.jsonl") (← IO.FS.readBinFile suite)
  -- the properties each suite was generated with, which the properties rule reads
  for f in ← System.FilePath.readDir "out" do
    if f.fileName.endsWith ".properties.json" then IO.FS.writeBinFile (base / "out" / f.fileName) (← IO.FS.readBinFile f.path)
  let self ← IO.appPath
  let run : IO IO.Process.Output := IO.Process.output
    { cmd := self.toString, args := #["out/suite.jsonl", "out/x.md"], cwd := some base }
  -- the copy is clean before any planting
  let clean ← run
  if clean.exitCode != 0 then fails := fails.push s!"the copy reports drift before any planted error: {clean.stderr.take 300}"
  let mut caught := 0
  for (id, r) in entries.toList do
    let planted := r.getObjValD "planted"
    let (some file, some old, some new) := (str? planted "file", str? planted "old", str? planted "new")
      | fails := fails.push s!"rule {id}: no planted error (file, old, new)"; continue
    let path := base / file
    -- a planted file: `old` empty and no such file, created with `new`
    if old.isEmpty && !(← path.pathExists) then
      if let some dir := path.parent then IO.FS.createDirAll dir
      IO.FS.writeFile path new
      let o ← run
      IO.FS.removeFile path
      if (o.stderr.splitOn s!"[{id}]").length > 1 then caught := caught + 1
      else fails := fails.push s!"rule {id}: the planted file {file} does not trip it"
      continue
    if !(← path.pathExists) then fails := fails.push s!"rule {id}: planted in {file}, no such file"; continue
    let original ← IO.FS.readFile path
    let n := (original.splitOn old).length - 1
    if n != 1 then fails := fails.push s!"rule {id}: its planted edit occurs {n} times in {file}, not once"; continue
    IO.FS.writeFile path (original.replace old new)
    let o ← run
    IO.FS.writeFile path original
    if (o.stderr.splitOn s!"[{id}]").length > 1 then caught := caught + 1
    else fails := fails.push s!"rule {id}: its planted error in {file} does not trip it ({(o.stderr.take 200).replace "\n" " | "})"
  IO.println s!"rules: {caught} of {entries.size} caught by their planted error"
  for f in fails do IO.eprintln s!"rules: {f}"
  return (if fails.isEmpty then 0 else 1)

def main (args : List String) : IO UInt32 := do
  if args.head? == some "--restamp" then return ← restamp args.tail
  if args.head? == some "--rules" then return ← rules args.tail
  let [suite, out] := args | IO.eprintln "usage: docs <exact suite.jsonl> <out.md>"; return 2
  let spec : System.FilePath := "spec"
  let caps ← readJson (spec / "capabilities.json")
  let sources := (← readJson (spec / "anchors" / "sources.json")).getObjValD "sources"
  let anchors ← readLines (spec / "anchors" / "operations.jsonl")
  let review ← readLines (spec / "findings" / "review.jsonl")
  let tests ← readLines (spec / "findings" / "capabilities.jsonl")
  let gen ← readJson (spec / "findings" / "generation.json")
  let cases ← readLines suite
  let .obj capMap := caps.getObjValD "capabilities" | throw (IO.userError "no capabilities")
  -- every row `str` reads is audited (`auditStr`) where it is loaded; `str` itself is `""` for an absent key only
  let str (j : Json) (k : String) : String := match j.getObjVal? k with | .ok (.str s) => s | _ => ""
  auditStr "spec/capabilities.json" #[caps]
  auditStr "spec/capabilities.json capabilities" (match caps.getObjValD "capabilities" with | .obj m => m.toArray.map (·.2) | _ => #[])
  auditStr "spec/anchors/sources.json" (match sources with | .obj m => m.toArray.map (·.2) | _ => #[])
  auditStr "spec/anchors/operations.jsonl" anchors
  auditStr "spec/findings/review.jsonl" review
  auditStr "spec/findings/capabilities.jsonl" tests
  auditStr "spec/findings/generation.json classes" (match gen.getObjValD "classes" with | .obj m => m.toArray.map (·.2) | _ => #[])
  auditStr "spec/findings generation" ((review ++ tests).map (·.getObjValD "generation"))
  auditStr s!"the suite {suite}" cases
  let mut md := "# Capabilities\n\nGenerated by `lake exe docs` from `spec/` and the exact suite; edit those. "
    ++ str caps "about" ++ "\n"
  for d in domains do
    let here := capMap.toList.filter fun (_, v) => str v "domain" == d
    if here.isEmpty then continue
    md := md ++ s!"\n## {title d}\n\n| Capability | Theory | Literature | Levels | Oracle | Anchors | Tests (pending) |\n"
      ++ "| --- | --- | --- | --- | --- | --- | --- |\n"
    for (k, v) in here do
      let srcs := strs (v.getObjValD "sources")
      let lit := ", ".intercalate (srcs.map fun s =>
        let url := str (sources.getObjValD s) "url"
        if url.isEmpty then s!"`{s}`" else s!"[{s}]({url})")
      let lit := lit.replace ", " "; "
      let levels := match v.getObjValD "levels" with
        | .obj ls => "; ".intercalate (ls.toList.map fun (p : String × Json) => s!"`{p.1}`")
        | _ => ""
      let notes := (match strs (v.getObjValD "choices") with | [] => "" | cs => s!" *Choices:* {"; ".intercalate cs}.")
        ++ (match strs (v.getObjValD "parameters") with | [] => "" | cs => s!" *Parameters:* {"; ".intercalate cs}.")
        ++ (match strs (v.getObjValD "rules") with | [] => "" | cs => s!" *Rules:* {"; ".intercalate cs}.")
        ++ (match str v "unsourced" with | "" => "" | u => s!" *Unsourced:* {u}.")
      let nAnchors := anchors.toList.filter (fun a => srcs.contains (str a "source")) |>.length
      -- the captured tests of the capability, from the literature and from review alike
      let mine := (review ++ tests).toList.filter fun t => str t "capability" == k
      let pend := mine.filter fun t => str t "status" == "pending"
      md := md ++ s!"| `{k}` | {cell (str v "theory")}{cell notes} | {lit} | {levels} | {str v "oracle"} | {nAnchors} | {mine.length} ({pend.length}) |\n"
  -- the outcome forms, from the schema: one source
  let schema ← readJson "schema/case.schema.json"
  let defs := schema.getObjValD "$defs"
  md := md ++ "\n## Outcome formats\n\nFrom [schema/case.schema.json](../schema/case.schema.json), the contract.\n\n"
  let alternatives (j : Json) : List Json := ((j.getObjValD "anyOf").getArr?.toOption.getD #[]).toList
  for alt in alternatives (defs.getObjValD "outcome") ++ (alternatives (defs.getObjValD "expected")).drop 1
      ++ (alternatives (defs.getObjValD "step")).drop 1 do
    auditStr "schema/case.schema.json" #[alt]
    let (name, body) := match str alt "$ref" with
      | "" => ("", alt)
      | r => let n := (r.drop "#/$defs/".length).toString; (n, defs.getObjValD n)
    auditStr "schema/case.schema.json" #[body]
    let shape := match body.getObjValD "enum", body.getObjValD "const" with
      | .arr vs, _ => ", ".intercalate (vs.toList.map (·.compress))
      | _, .null => match (body.getObjValAs? (List String) "required").toOption with
        | some ks => "{" ++ ", ".intercalate ks ++ "}"
        | none => str body "type"
      | _, c => c.compress
    let label := if name.isEmpty then shape else s!"{name}: {shape}"
    md := md ++ s!"- **{label}**: {str body "description"}\n"
  md := md ++ "\n## Generation classes\n\nFrom `spec/findings/generation.json`: what each class varies and what generates it; "
    ++ "its tests counted in `spec/findings`, its cases in the exact suite.\n\n"
    ++ "| Class | Varies | Generator | Tests | Cases |\n| --- | --- | --- | --- | --- |\n"
  let all := review ++ tests
  if let .obj cls := gen.getObjValD "classes" then
    for (k, v) in cls.toList do
      let nTests := all.toList.filter (fun t => str (t.getObjValD "generation") "class" == k) |>.length
      let feature := Json.str s!"class:{k}"
      let nCases := cases.toList.filter (fun c => (c.getObjVal? "finding").toOption.isNone &&
        ((c.getObjValD "features").getArr?.toOption.getD #[]).contains feature) |>.length
      md := md ++ s!"| `{k}` | {cell (str v "varies")} | {cell (str v "generator")} | {nTests} | {nCases} |\n"
  md := md ++ "\nA class counting no case is generated by laws, boundaries, anchors or another class's operands, which "
    ++ "carry no class feature; its generator says which.\n"
  md := md ++ "\nAnchors from `gda-dectest` are fetched (tools/fetch-gda.sh) and counted at generation, not here.\n"
    ++ "\n## Profiles: strategies and what they cost\n\n"
    ++ "From `profiles/` and each profile's suite (`out/<profile>.jsonl`): the representations a profile chose and what they "
    ++ "hold (spec/representations.json), and each level it declares with the cases whose outcome the level replaces. "
    ++ "Computed, never written by hand.\n\n"
    ++ "| Profile | Representations (hold) | Operations | Cases | Level: cases replaced (share), outcomes there |\n"
    ++ "| --- | --- | --- | --- | --- |\n"
  let repsCat := (← readJson (spec / "representations.json")).getObjValD "representations"
  let profiles := ((← System.FilePath.readDir "profiles").map (·.path)).qsort (·.toString < ·.toString)
  for p in profiles do
    let prof ← readJson p
    let name := (p.fileName.getD "").dropEnd 5 |>.toString
    let suitePath : System.FilePath := "out" / s!"{name}.jsonl"
    if !(← suitePath.pathExists) then continue
    let lines := (← IO.FS.readFile suitePath).splitOn "\n" |>.filter (!·.isEmpty)
    let suite := lines.filterMap fun l => (Json.parse l).toOption
    let reps := strs (prof.getObjValD "representations")
    let repText := if reps.isEmpty then "any" else ", ".intercalate (reps.map fun r =>
      s!"{r} ({", ".intercalate (strs ((repsCat.getObjValD r).getObjValD "holds"))})")
    let ops := strs (prof.getObjValD "operations")
    let opsText := if ops.isEmpty then "all" else toString ops.length
    let levelsText := (strs (prof.getObjValD "levels")).map fun l => Id.run do
      let mut n := 0
      let mut kinds : List (String × Nat) := []
      for c in suite do
        if let .ok o := (c.getObjValD "levels").getObjVal? l then
          n := n + 1
          let k := match o with | .str t => t | .arr _ => "a sequence's outcomes" | .obj _ => "a value" | j => j.compress
          kinds := match kinds.lookup k with
            | some m => kinds.map fun (k', m') => if k' == k then (k', m + 1) else (k', m')
            | none => kinds ++ [(k, 1)]
      let share := ((n * 1000 + suite.length / 2) / suite.length.max 1 : Nat)
      s!"`{l}`: {n} ({share / 10}.{share % 10}%), {", ".intercalate (kinds.map fun (k, m) => s!"{k} {m}")}"
    let lt := if levelsText.isEmpty then "none" else "<br>".intercalate levelsText
    md := md ++ s!"| `{name}` | {repText} | {opsText} | {suite.length} | {lt} |\n"
  md := md ++ "\n## Outside the theory\n\n"
  if let .obj os := caps.getObjValD "outside" then
    for (k, v) in os.toList do md := md ++ s!"- **{k}**: {v.getStr?.toOption.getD ""}\n"
  IO.FS.writeFile out md
  -- drift: what is kept consistent by hand, checked
  let mut drift : Array String := #[]
  -- each report names its rule (spec/rules.json), so a planted error is known to trip the rule it plants for
  let mut rule := "references"
  let capNames := capMap.toList.map (·.1)
  let srcNames := match sources with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
  let classNames := match gen.getObjValD "classes" with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
  let srcsOf (k : String) : List String := strs ((capMap.get? k).getD Json.null |>.getObjValD "sources")
  for t in all do
    let id := str t "id"
    let k := str t "capability"
    if !k.isEmpty && !capNames.contains k then drift := drift.push s!"[{rule}] {id}: no capability {k}"
    let s := str t "source"
    -- a review row may have no source (a finding of a persona); a test always has one
    if s.isEmpty && !(id.startsWith "C") then continue
    if !srcNames.contains s then drift := drift.push s!"[{rule}] {id}: no source {s}"
    else if capNames.contains k && !(srcsOf k).contains s then
      drift := drift.push s!"[{rule}] {id}: its source {s} is not among the sources of {k}"
  for t in all do
    let cl := str (t.getObjValD "generation") "class"
    if !cl.isEmpty && !classNames.contains cl then drift := drift.push s!"[{rule}] {str t "id"}: no generation class {cl}"
  for (k, v) in capMap.toList do
    if !tests.any (fun t => str t "capability" == k) && !anchors.any (fun a => (srcsOf k).contains (str a "source")) then
      drift := drift.push s!"[{rule}] capability {k}: no test and no anchor"
    if !domains.contains (str v "domain") then drift := drift.push s!"[{rule}] capability {k}: no domain {str v "domain"}"
    for s in srcsOf k do
      if !srcNames.contains s then drift := drift.push s!"[{rule}] capability {k}: no source {s}"
    if let .obj ls := v.getObjValD "levels" then
      for (l, _) in ls.toList do
        if !Spec.levels.contains l && !Spec.parametricLevels.contains l then drift := drift.push s!"[{rule}] capability {k}: the oracle has no level {l}"
  let used := (capMap.toList.flatMap fun (k, _) => srcsOf k) ++ (all ++ anchors).toList.map (str · "source")
  for s in srcNames do
    if !used.contains s && s != "gda-dectest" then drift := drift.push s!"[{rule}] source {s}: used by no capability, test or anchor"
  for cl in classNames do
    if !all.any (fun t => str (t.getObjValD "generation") "class" == cl) then drift := drift.push s!"[{rule}] class {cl}: no test"
  rule := "operations-exercised"
  -- the operations the exact suite exercises, at any depth
  let rec opsIn (j : Json) (fuel : Nat) : List String := match fuel, j with
    | 0, _ => []
    | n + 1, .arr xs => xs.toList.flatMap (opsIn · n)
    | n + 1, .obj kv => (match (j.getObjValAs? String "op").toOption with | some o => [o] | none => []) ++
        kv.toList.flatMap fun (_, v) => opsIn v n
    | _, _ => []
  let exercised := cases.toList.flatMap (opsIn · 6)
  let versionJ ← readJson (spec / "version.json")
  auditStr "spec/version.json" #[versionJ]
  let version := str versionJ "spec"
  for p in ← System.FilePath.readDir "profiles" do
    let prof ← readJson p.path
    auditStr p.path.toString #[prof]
    if str prof "spec" != version then drift := drift.push s!"[{rule}] profile {p.fileName}: spec {str prof "spec"}, not {version}"
    if !(str prof "profile").endsWith s!":{version}" then drift := drift.push s!"[{rule}] profile {p.fileName}: its URN does not end with :{version}"
    for o in strs (prof.getObjValD "operations") do
      if !exercised.contains o then drift := drift.push s!"[{rule}] profile {p.fileName}: the operation {o} has no case"
  rule := "docs-capabilities"
  -- capabilities named in the docs
  let named (file : String) (marker : String) : IO (List String) := do
    let t ← IO.FS.readFile file
    pure ((t.splitOn marker).drop 1 |>.filterMap fun part => match part.splitOn "`" with
      | name :: _ :: _ => if name.all (fun c => c.isLower || c == '-') then some name else none
      | _ => none)
  for k in ← named "docs/user-stories.md" "Served by:* `" do
    if !capNames.contains k then drift := drift.push s!"[{rule}] docs/user-stories.md: no capability {k}"
  for k in ← named "docs/next-specs.md" "done: `" do
    if !capNames.contains k then drift := drift.push s!"[{rule}] docs/next-specs.md: no capability {k}"
  let decisions ← IO.FS.readFile "docs/decisions.md"
  for part in ((← IO.FS.readFile "docs/next-specs.md").splitOn "(D").drop 1 do
    let n := (part.takeWhile Char.isDigit).toString
    if !n.isEmpty && !(decisions.splitOn s!"## D{n}.").length > 1 then drift := drift.push s!"[{rule}] docs/next-specs.md: no decision D{n}"
  rule := "field-operations"
  -- a field whose description opens with an operation names every operation the suite uses it with
  let opNames := strs ((defs.getObjValD "op").getObjValD "enum")
  let words (t : String) : List String := (String.ofList (t.toList.map fun c => if c.isAlphanum || c == '-' then c else ' ')).splitOn " "
  match schema.getObjValD "properties" with
  | .obj props =>
    for (field, fdef) in props.toList do
      let w := words (str fdef "description")
      -- operation-specific: the description opens with an operation's name
      if !(w.head?.map opNames.contains).getD false then continue
      let users := cases.toList.filterMap fun c =>
        if (c.getObjVal? field).toOption.isSome then (c.getObjValAs? String "op").toOption else none
      for o in users.eraseDups do
        if !w.contains o then drift := drift.push s!"[{rule}] schema: the field {field} is used by {o}, which its description does not name"
  | _ => pure ()
  rule := "codec-vocabulary"
  -- the codecs speak the vocabulary of the files they come with: option keys of the default notation, defined features;
  -- a codec flagged invalid may state another key, which is its refusal (D80: checked by the generator, not trusted)
  let codecs ← readCodecs spec
  let notationKeys := match ((← readJson (spec / "options.json")).getObjValD "notation") with
    | .obj kv => kv.toList.map (fun (p : String × Json) => p.1) | _ => []
  let featureNames := match ← readJson (spec / "features.json") with
    | .obj kv => kv.toList.map (fun (p : String × Json) => p.1) | _ => []
  match codecs with
  | .obj kv =>
    for (name, cdc) in kv.toList do
      for ft in strs (cdc.getObjValD "features") do
        if !featureNames.contains ft then drift := drift.push s!"[{rule}] codec {name}: feature {ft} is not defined in spec/features.json"
      match cdc.getObjValD "options" with
      | .obj o => for (k, _) in o.toList do
          if !notationKeys.contains k && cdc.getObjValD "valid" != Json.bool false then
            drift := drift.push s!"[{rule}] codec {name}: option {k} is not a key of the notation in spec/options.json"
      | _ => pure ()
  | _ => pure ()
  rule := "vendored-list"
  -- the vendored files: one list, in spec/vendored.json and spec/vendored.sha256 alike
  let vendored := match ((← readJson (spec / "vendored.json")).getObjValD "files") with
    | .obj kv => kv.toList.map (fun (p : String × Json) => p.1) | _ => []
  let hashed := ((← IO.FS.readFile (spec / "vendored.sha256")).splitOn "\n").filterMap fun l =>
    match l.splitOn "  " with | [_, f] => some f | _ => none
  if vendored.mergeSort (· < ·) != hashed.mergeSort (· < ·) then
    drift := drift.push s!"[{rule}] spec/vendored.json lists {vendored}, spec/vendored.sha256 hashes {hashed}"
  let choicePoints := match ((← readJson (spec / "choices.json")).getObjValD "choices") with
    | .obj kv => kv.toList.map (fun (p : String × Json) => p.1) | _ => []
  for (k, v) in capMap.toList do
    for ch in strs (v.getObjValD "choices") do
      if !choicePoints.contains ch then drift := drift.push s!"[{rule}] capability {k}: choice {ch} is no choice point of spec/choices.json"
  rule := "test-levels-named"
  -- a level a captured test's decision or finding names is one its row declares (rows declaring none discuss levels)
  let levelNames := Spec.levels ++ Spec.parametricLevels
  let named (t : String) : List String := levelNames.filter fun l =>
    let parts := t.splitOn l
    -- a whole name, not a part of a longer one (decimal-in-base is not decimal-in-base-x)
    parts.length > 1 && (parts.drop 1).any fun p => !(p.startsWith "-")
  for t in all do
    match t.getObjValD "levels" with
    | .obj m =>
      let keys := m.toList.map (fun (p : String × Json) => p.1)
      for l in named (str t "decision" ++ " " ++ str t "finding") do
        if !keys.contains l then drift := drift.push s!"[{rule}] {str t "id"}: its decision names the level {l}, which its levels do not declare"
    | _ => pure ()
  rule := "schema-patterns"
  -- every schema pattern stands beside or under a format `validate` checks: it reads no pattern itself
  let rec patterns (j : Json) (covered : Bool) (path : String) (fuel : Nat) : List String := match fuel, j with
    | 0, _ => []
    | n + 1, .obj kv =>
      let fmt := (j.getObjValAs? String "format").toOption
      let known := fmt.any Spec.schemaFormats.contains
      if let some f := fmt then
        if !Spec.schemaFormats.contains f then [s!"{path}: the format {f} is not one validate checks"] else
        kv.toList.flatMap fun (p : String × Json) => patterns p.2 (covered || known) (path ++ "/" ++ p.1) n
      else
        (if (j.getObjVal? "pattern").isOk && !covered then [s!"{path}: a pattern with no format validate checks"] else [])
          ++ kv.toList.flatMap fun (p : String × Json) => patterns p.2 covered (path ++ "/" ++ p.1) n
    | n + 1, .arr xs => xs.toList.flatMap (patterns · covered path n)
    | _, _ => []
  for sf in ["case.schema.json", "regression.schema.json"] do
    for e in patterns (← readJson (System.FilePath.mk "schema" / sf)) false sf 14 do drift := drift.push s!"[{rule}] schema {e}"
  rule := "test-capability"
  -- every case of a captured test carries the test's capability, whatever its outcome
  for c in cases do
    if let some fid := (c.getObjValAs? String "finding").toOption then
      match all.find? (str · "id" == fid) with
      | some t =>
        let want := s!"capability:{str t "capability"}"
        if !(strs (c.getObjValD "features")).contains want then
          drift := drift.push s!"[{rule}] {fid}: its case does not carry {want}"
      | none => drift := drift.push s!"[{rule}] a case names the finding {fid}, which no row has"
  rule := "reasons-order-text"
  -- a text ordering reasons names them all, in the oracle's order
  for t in all do
    let d := str t "decision"
    let named := Spec.reasons.filter fun r => (d.splitOn r).length > 1
    if named.length ≥ 2 && (d.splitOn " > ").length > 1 then
      let positions := named.map fun r => ((d.splitOn r).headD "").length
      let ordered := (positions.zip (positions.drop 1)).all fun (a, b) => a < b
      if named.length != Spec.reasons.length || !ordered then
        drift := drift.push s!"[{rule}] {str t "id"}: orders reasons ({named}), not all of the oracle's in its order {Spec.reasons}"
  rule := "choice-points"
  -- "choice" in a captured test's decision names a choice point
  for t in all do
    let d := str t "decision"
    if (d.splitOn "choice ").length > 1 && !choicePoints.any (fun cp => (d.splitOn cp).length > 1) then
      drift := drift.push s!"[{rule}] {str t "id"}: its decision names a choice, and no choice point of spec/choices.json"
  rule := "dispute-levels"
  -- a dispute's argument names the levels its anchor's case has in the suite
  let anchorRows ← readLines (spec / "anchors" / "operations.jsonl")
  let sameCase (a c : Json) : Bool :=
    str a "op" == str c "op" && (a.getObjValD "args").compress == (c.getObjValD "args").compress
      && str a "unit" == str c "unit"
  auditStr "spec/anchors/operations.jsonl" anchorRows
  let disputes ← readLines (spec / "anchors" / "disputes.jsonl")
  auditStr "spec/anchors/disputes.jsonl" disputes
  for dsp in disputes do
    let id := str dsp "id"
    -- a disputed anchor is not in the suite: its case is found by its operation and arguments
    let anchorCase := ((anchorRows.find? (str · "id" == id)).map (·.getObjValD "case")).getD Json.null
    match cases.find? (fun c => str c "anchor" == id || (anchorCase != Json.null && sameCase anchorCase c)) with
    | some c =>
      let keys := match c.getObjValD "levels" with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
      for l in named (str dsp "argument") do
        if !keys.contains l then drift := drift.push s!"[{rule}] dispute {id}: its argument names the level {l}, which its case does not have"
      for l in keys do
        if (named (str dsp "argument")).length > 0 && !(named (str dsp "argument")).contains l then
          drift := drift.push s!"[{rule}] dispute {id}: its case has the level {l}, which its argument omits"
    | none => pure ()
  rule := "class-operations"
  -- an operation a class claims in `every` comes from a family of the class, or its generator names seeds or tests
  let famsAll := (((← readJson (spec / "seeds" / "families.json")).getObjValD "families").getArr?.toOption.getD #[]).toList
  auditStr "spec/seeds/families.json" famsAll.toArray
  auditStr "spec/findings/generation.json every" ((gen.getObjValD "classes" |> fun c => match c with | .obj m => m.toArray.flatMap fun (_, v) => ((v.getObjValD "every").getArr?.toOption.getD #[]) | _ => #[]))
  if let .obj cls := gen.getObjValD "classes" then
    for (k, v) in cls.toList do
      let gtext := str v "generator"
      let elsewhere := (gtext.splitOn "seeds").length > 1 || (gtext.splitOn "tests").length > 1 || (gtext.splitOn "laws.json").length > 1
      -- a family's operation, or each value of its `op` axis when the operation is `{op}`
      let famOps := (famsAll.filter (str · "class" == k)).flatMap fun f =>
        if str f "op" == "{op}" then strs ((f.getObjValD "vary").getObjValD "op") else [str f "op"]
      for p in ((v.getObjValD "every").getArr?.toOption.getD #[]).toList do
        if str p "of" == "op" && !elsewhere then
          for o in strs (p.getObjValD "includes") do
            if !famOps.contains o then drift := drift.push s!"[{rule}] class {k}: claims the operation {o}, which none of its families has, and its generator names no other source"
  let strategies := (((← readJson (spec / "groups.json")).getObjValD "strategies").getArr?.toOption.getD #[])
  auditStr "spec/groups.json strategies" strategies
  let strategyNames := strategies.toList.map (str · "name")
  for st in (cases.toList.filterMap fun c => (((c.getObjValD "orbit").getObjValAs? String "strategy").toOption)).eraseDups do
    if !strategyNames.contains st then drift := drift.push s!"[{rule}] orbit strategy {st}: generated, not described in spec/groups.json"
  rule := "nested-operations"
  -- every operation nested in an argument is one the description of `args` names
  let argsSchema := (schema.getObjValD "properties").getObjValD "args"
  auditStr "schema/case.schema.json properties.args" #[argsSchema]
  let argWords := words (str argsSchema "description")
  let rec nested (j : Json) (fuel : Nat) : List String := match fuel, j with
    | 0, _ => []
    | n + 1, .arr xs => xs.toList.flatMap fun x => match x with
      | .obj _ => ((x.getObjValAs? String "op").toOption.toList) ++ nested (x.getObjValD "args") n
      | _ => []
    | _, _ => []
  for o in (cases.toList.flatMap fun c => nested (c.getObjValD "args") 6).eraseDups do
    if !argWords.contains o then drift := drift.push s!"[{rule}] schema: {o} is nested in arguments, which the description of args does not name"
  rule := "enums-shown"
  -- every value a schema enumeration allows is shown by some case: a value no case shows is specified and never tested
  let rec leaves (j : Json) (fuel : Nat) : List String := match fuel, j with
    | 0, _ => []
    -- a combined outcome (`value-or-out-of-range`) accepts, so shows, each of its parts
    | n + 1, .str t => let _ := n; t :: (if (t.splitOn "-or-").length > 1 then t.splitOn "-or-" else [])
    | n + 1, .arr xs => xs.toList.flatMap (leaves · n)
    | n + 1, .obj kv => kv.toList.flatMap fun (p : String × Json) => p.1 :: leaves p.2 n
    | _, _ => []
  let shown : Std.HashSet String := cases.foldl (fun acc c => (leaves c 12).foldl (·.insert ·) acc) {}
  let rec enums (j : Json) (path : String) (fuel : Nat) : List (String × List String) := match fuel, j with
    | 0, _ => []
    | n + 1, .obj kv =>
      let here := match j.getObjValD "enum" with
        | .arr vs => [(path, vs.toList.filterMap (·.getStr?.toOption))] | _ => []
      here ++ kv.toList.flatMap fun (p : String × Json) => enums p.2 (path ++ "/" ++ p.1) n
    | n + 1, .arr xs => xs.toList.flatMap (enums · path n)
    | _, _ => []
  for (path, vs) in enums schema "" 12 do
    if path == "/$defs/op" then continue
    for v in vs do
      if !shown.contains v then drift := drift.push s!"[{rule}] schema {path}: {v} is allowed and no case shows it"
  rule := "reasons-order-schema"
  -- one order of reasons: the oracle's, published by the schema
  let schemaReasons := strs ((defs.getObjValD "reason").getObjValD "enum")
  if schemaReasons != Spec.reasons then
    drift := drift.push s!"[{rule}] schema reasons {schemaReasons} are not the oracle's order {Spec.reasons}"
  rule := "operations-and-families"
  -- every operation the schema lists has a case; every family is classed and named by its class's generator
  for o in strs ((defs.getObjValD "op").getObjValD "enum") do
    if !exercised.contains o then drift := drift.push s!"[{rule}] schema: the operation {o} has no case"
  let families := ((← readJson (spec / "seeds" / "families.json")).getObjValD "families").getArr?.toOption.getD #[]
  auditStr "spec/seeds/families.json" families
  let famNames := families.toList.map (str · "name")
  rule := "every-mode"
  -- a family that claims every mode varies every mode of the oracle
  for f in families do
    if ((str f "covers").splitOn "every mode").length > 1 then
      let varied := strs ((f.getObjValD "vary").getObjValD "mode")
      if !Spec.modes.all varied.contains then
        drift := drift.push s!"[{rule}] family {str f "name"}: covers every mode, varies {varied}"
  for f in families do
    let cl := str f "class"
    if cl.isEmpty then drift := drift.push s!"[{rule}] family {str f "name"}: no class"
    else if !classNames.contains cl then drift := drift.push s!"[{rule}] family {str f "name"}: no generation class {cl}"
    else
      let gtext := str ((gen.getObjValD "classes").getObjValD cl) "generator"
      let words := (((gtext.replace "," " ").replace ";" " ").splitOn " ").map fun w => (w.replace "(" "").replace ")" ""
      if !words.contains (str f "name") then drift := drift.push s!"[{rule}] family {str f "name"}: its class {cl} does not name it as its generator"

  rule := "every-claims"
  -- a claim of a whole set is a proposition, checked: each class or family text saying every, each or all states, in
  -- `every`, the axes it covers and the sets it covers on them, and its cases (a family: its varied values) show them
  let codecsJ ← readCodecs spec
  let mut validCodecs : List String := []
  if let .obj m := codecsJ then
    for (name, codec) in m.toList do
      if (← ok s!"spec/codecs.json {name} valid" (field? (α := Bool) codec "valid")).getD true then
        validCodecs := validCodecs ++ [name]
  let currJ := (← readJson (spec / "vocabulary" / "currencies.json")).getObjValD "currencies"
  let minorOf (u : String) : Option String := ((currJ.getObjValD u).getObjValD "minor").getNat?.toOption.map toString
  let minors := match currJ with
    | .obj m => (m.toList.filterMap fun (p : String × Json) => (p.2.getObjValD "minor").getNat?.toOption.map toString).eraseDups
    | _ => []
  let named (n : String) : Option (List String) := match n with
    | "modes" => some Spec.modes | "codecs.valid" => some validCodecs | "minor-units" => some minors
    | "months" => some ["01", "02", "03", "04", "05", "06", "07", "08", "09", "10", "11", "12"]
    | _ => none
  let check (who text : String) (props : Json) (seen : String → List String) : Array String := Id.run do
    let ps := (props.getArr?.toOption.getD #[]).toList
    let mut out : Array String := #[]
    if claimsWhole text && ps.isEmpty then
      out := out.push s!"{who}: claims a whole set (every, each, all) with no proposition in `every`"
    for p in ps do
      let axis := str p "of"
      match setOf named (p.getObjValD "includes") with
      | none => out := out.push s!"{who}: no set named {(p.getObjValD "includes").compress}"
      | some want =>
        if want.isEmpty then out := out.push s!"{who}: an empty set on {axis}"
        let got := seen axis
        let missing := want.filter (fun w => !got.contains w)
        if !missing.isEmpty then
          out := out.push s!"{who}: claims every {axis} of {(p.getObjValD "includes").compress}, missing {missing}"
    out
  if let .obj cls := gen.getObjValD "classes" then
    for (k, v) in cls.toList do
      let mine := cases.toList.filter fun c => (strs (c.getObjValD "features")).contains s!"class:{k}"
      drift := drift ++ (check s!"class {k}" (str v "varies") (v.getObjValD "every")
        (fun axis => (mine.flatMap fun c => shows minorOf c axis).eraseDups)).map (s!"[{rule}] " ++ ·)
  for f in families do
    drift := drift ++ (check s!"family {str f "name"}" (str f "covers") (f.getObjValD "every")
      (fun axis => if axis == "op" then [str f "op"] else strs ((f.getObjValD "vary").getObjValD axis))).map (s!"[{rule}] " ++ ·)
  if let .obj cls := gen.getObjValD "classes" then
    for (k, v) in cls.toList do
      let gtext := str v "generator"
      if gtext.startsWith "famil" then
        let beforeParen := (gtext.splitOn "(").headD ""
        let body := (beforeParen.splitOn ";").headD ""
        let ws := ((body.replace "," " ").splitOn " ").drop 1
        for w in ws.filter (fun w => !w.isEmpty && w != "and") do
          if !famNames.contains w then drift := drift.push s!"[{rule}] class {k}: its generator names no family {w}"
          else if !(famsAll.any fun f => str f "name" == w && str f "class" == k) then
            drift := drift.push s!"[{rule}] class {k}: its generator names the family {w}, which is not of this class"
      -- a test a generator names is of the class: its case carries class:<k>
      let idWords := ((gtext.map fun c => if c.isAlphanum then c else ' ').splitOn " ").filter fun w =>
        w.length == 4 && (w.startsWith "F" || w.startsWith "C") && (w.drop 1).all Char.isDigit
      for w in idWords do
        let tagged := cases.any fun c => str c "finding" == w && (strs (c.getObjValD "features")).contains s!"class:{k}"
        if !tagged then drift := drift.push s!"[{rule}] class {k}: its generator names the test {w}, whose case is not of this class"
  rule := "properties"
  -- the properties (spec/properties.json): the catalogue and the registry name the same; a table over the levels names
  -- every level; the quotients are the oracle's; summed over every suite, each examined something and caught its
  -- planted error
  let props := (← readJson (spec / "properties.json")).getObjValD "properties"
  let catIds := match props with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
  let regIds := Properties.registry.map (·.1)
  for i in catIds do if !regIds.contains i then drift := drift.push s!"[{rule}] property {i}: no checker in QuantitySpec/Properties.lean"
  for i in regIds do if !catIds.contains i then drift := drift.push s!"[{rule}] property {i}: a checker the catalogue does not declare"
  for i in catIds do
    if let .obj ls := (props.getObjValD i).getObjValD "levels" then
      let named := ls.toList.map (fun (p : String × Json) => p.1)
      for l in Spec.levels do if !named.contains l then drift := drift.push s!"[{rule}] property {i}: says nothing of the level {l}"
      for l in named do if !Spec.levels.contains l then drift := drift.push s!"[{rule}] property {i}: no level {l}"
  let quot := strs (((props.getObjValD "holdable").getObjValD "domains").getObjValD "quotients")
  if quot != Spec.quotientOps then drift := drift.push s!"[{rule}] property holdable: its quotients {quot}, the oracle's {Spec.quotientOps}"
  let mut support : Std.HashMap String Nat := {}
  let mut caught : Std.HashMap String Bool := {}
  for p in ← System.FilePath.readDir "profiles" do
    let name := (p.fileName.dropEnd 5).toString
    let f : System.FilePath := "out" / s!"{name}.properties.json"
    if !(← f.pathExists) then drift := drift.push s!"[{rule}] profile {name}: no out/{name}.properties.json (generate it)"; continue
    if let .obj m := ← readJson f then
      for (i, v) in m.toList do
        support := support.insert i ((support.getD i 0) + ((v.getObjValD "support").getNat?.toOption.getD 0))
        if v.getObjValD "caught" == Json.bool true then caught := caught.insert i true
  for i in regIds do
    if support.getD i 0 == 0 then drift := drift.push s!"[{rule}] property {i}: examines nothing in any suite"
    if !(caught.getD i false) then drift := drift.push s!"[{rule}] property {i}: no suite catches its planted error"
  rule := "references-defined"
  -- what profiles and cases refer to is defined: representations, codecs
  let objKeys (j : Json) : List String := match j with | .obj m => m.toList.map (fun (p : String × Json) => p.1) | _ => []
  let reps := objKeys ((← readJson (spec / "representations.json")).getObjValD "representations")
  let codecs := (objKeys (← readCodecs spec)).filter (· != "about")
  for p in ← System.FilePath.readDir "profiles" do
    for r in strs ((← readJson p.path).getObjValD "representations") do
      if !reps.contains r then drift := drift.push s!"[{rule}] profile {p.fileName}: no representation {r}"
  for c in cases do
    let k := str c "codec"
    if !k.isEmpty && !codecs.contains k then drift := drift.push s!"[{rule}] case {str c "about"}: no codec {k}"
  rule := "paths-exist"
  -- every repository path the prose, schemas, profiles and tools mention exists (decisions.md is a dated log;
  -- a path followed by "(in units-golden)" is another repository's; spec/rules.json holds planted errors on purpose)
  let rec walk (dir : System.FilePath) (fuel : Nat) : IO (List String) := do
    match fuel with
    | 0 => return []
    | n + 1 =>
      let mut acc : List String := []
      for e in ← dir.readDir do
        if [".git", ".lake", "out", "dist", ".cache", "node_modules"].contains e.fileName then continue
        if ← e.path.isDir then acc := acc ++ (← walk e.path n) else acc := e.fileName :: acc
      return acc
  let baseNames ← walk "." 8
  let pathChar (c : Char) : Bool := c.isAlphanum || c == '_' || c == '.' || c == '/' || c == '-' || c == '*'
  let mut texts : Array System.FilePath := #["README.md", "AGENTS.md", "CHANGELOG.md", "CONTRIBUTING.md", "llms.txt", "docs/capabilities.md"]
  for dir in ["docs", "schema", "spec", "spec/vocabulary", "spec/seeds", "profiles", "tools"] do
    for e in ← System.FilePath.readDir dir do
      let n := e.fileName
      if (n.endsWith ".md" || n.endsWith ".json" || n.endsWith ".sh") && n != "decisions.md" && n != "rules.json" then
        texts := texts.push e.path
  for f in texts do
    let t ← IO.FS.readFile f
    -- a path is a token ending in a file extension and holding a `/`; `../` is relative to the file mentioning it
    for ext in [".json", ".jsonl", ".md", ".lean", ".sh", ".txt", ".toml"] do
      let parts := t.splitOn ext
      for (before, after) in parts.zip (parts.drop 1) do
        if after.length > 0 && (after.front.isAlphanum) then continue
        let stem : String := String.ofList (before.toList.reverse.takeWhile pathChar).reverse
        let tok := stem ++ ext
        if tok.contains '*' then continue
        -- a bare file name names some file of the repository
        if !tok.contains '/' then
          let lead0 : List Char := (before.toList.reverse.drop stem.length).take 1
          if tok.front.isAlphanum && lead0 != ['$'] && lead0 != ['{'] && !baseNames.contains tok then drift := drift.push s!"[{rule}] {f}: no file named {tok}"
          continue
        -- generated (out/, dist/, .cache/), or built from a shell variable
        if tok.startsWith "out/" || tok.startsWith "dist/" || tok.startsWith ".cache/" then continue
        let lead : List Char := (before.toList.reverse.drop stem.length).take 1
        if lead == ['$'] || lead == ['}'] then continue
        let pre : String := String.ofList ((before.toList.reverse.drop stem.length).take 3).reverse
        if pre.endsWith ":" || pre.endsWith "//" || (pre.splitOn "://").length > 1 then continue
        if before.length > stem.length + 2 && (String.ofList ((before.toList.reverse.drop stem.length).take 8).reverse).contains ':' then continue
        let next : String := (after.take 25).toString
        if (next.splitOn "(in units-golden)").length > 1 then continue
        let p : System.FilePath := if tok.startsWith "../" || tok.startsWith "./" then (f.parent.getD ".") / tok else tok
        if !(← p.pathExists) then drift := drift.push s!"[{rule}] {f}: no such path {tok}"
  rule := "no-silent-default"
  -- no source reads a JSON field with a silent fallback. Criterion, per line of each QuantitySpec/*.lean file (a line
  -- whose first characters are `--` is a comment and skipped): after the first field read on the line (the text
  -- `getObjValAs?` or `getObjVal?`) the same line holds `.toOption.getD` or `.toOption |>.getD`. A field is read
  -- strictly with `field?` (Oracle.lean): absent is `none`, present of another type is `malformed`. The patterns are
  -- assembled below so that this rule does not report its own lines.
  let reads := ["getObjVal" ++ "As?", "getObjVal" ++ "?"]
  let fallbacks := [".toOption" ++ ".getD", ".toOption" ++ " |>.getD"]
  for e in ← System.FilePath.readDir "QuantitySpec" do
    if !e.fileName.endsWith ".lean" then continue
    for (line, i) in ((← IO.FS.readFile e.path).splitOn "\n").zipIdx do
      if line.trimAsciiStart.startsWith "--" then continue
      let rest := reads.filterMap fun r =>
        let parts := line.splitOn r
        if parts.length > 1 then some (r.intercalate (parts.drop 1)) else none
      if rest.any (fun t => fallbacks.any fun f => (t.splitOn f).length > 1) then
        drift := drift.push s!"[{rule}] {e.path}:{i + 1}: a field read with a silent fallback (use field? and handle absent explicitly)"
  rule := "prose-reviewed"
  -- prose is reviewed: each prose file ends with a stamp naming the version it was reviewed at and a hash of the
  -- text reviewed; a frozen dated record names its hash only; the decisions log is append-only (tools/check.sh)
  for f in ← proseFiles do
    let t ← IO.FS.readFile f
    match stampOf t with
    | .reviewed body v h =>
      -- current prose names no other version of the specification
      for (_, after) in ((body.splitOn "spec 0.").zip ((body.splitOn "spec 0.").drop 1)) do
        let named := "0." ++ (after.takeWhile (fun c => c.isDigit || c == '.')).toString
        let named := String.ofList (named.toList.reverse.dropWhile (· == '.')).reverse
        if named != version then drift := drift.push s!"[{rule}] {f}: names spec {named}, the spec is {version}"
      -- "is a choice" and "as a choice" claim a choice point: the sentence names one of spec/choices.json
      for sentence in (body.replace "\n" " ").splitOn ". " do
        -- a quoted phrase is mentioned, not claimed: text between double quotes is left out
        let unquoted := String.join ((sentence.splitOn "\"").zipIdx.filterMap fun (p, i) => if i % 2 == 0 then some p else none)
        let low := unquoted.toLower
        if (low.splitOn "is a choice").length > 1 || (low.splitOn "as a choice").length > 1 then
          if !choicePoints.any (fun cp => (sentence.splitOn cp).length > 1) then
            drift := drift.push s!"[{rule}] {f}: calls something a choice, naming no choice point of spec/choices.json: {(sentence.take 90).toString}"
      if v != version then drift := drift.push s!"[{rule}] {f}: reviewed at spec {v}, the spec is {version}: review it, then restamp"
      else if h != fnv64 body then drift := drift.push s!"[{rule}] {f}: edited since its review: review it, then restamp"
    | .frozen body h => if h != fnv64 body then drift := drift.push s!"[{rule}] {f}: a frozen record, edited"
    | .log => pure ()
    | .none => drift := drift.push s!"[{rule}] {f}: no review stamp: review it, then restamp (lake exe docs --restamp {f})"
  rule := "no-orphan-data"
  -- no orphan data: every file of spec/ is read by the code or named by another file (not by spec/rules.json, whose
  -- planted errors name files on purpose)
  let rec specFiles (dir : System.FilePath) (fuel : Nat) : IO (List System.FilePath) := do
    match fuel with
    | 0 => return []
    | n + 1 =>
      let mut acc : List System.FilePath := []
      for e in ← dir.readDir do
        if ← e.path.isDir then acc := acc ++ (← specFiles e.path n) else acc := e.path :: acc
      return acc
  let mut corpus : Array (System.FilePath × String) := #[]
  for dir in ["QuantitySpec", "tools", "docs", "schema", "spec", "spec/vocabulary", "spec/seeds", "spec/findings",
      "spec/anchors", "spec/regressions", "profiles"] do
    for e in ← System.FilePath.readDir dir do
      if !(← e.path.isDir) then corpus := corpus.push (e.path, ← IO.FS.readFile e.path)
  for top in ["README.md", "AGENTS.md", "llms.txt", "CHANGELOG.md"] do
    corpus := corpus.push (top, ← IO.FS.readFile top)
  for f in ← specFiles "spec" 4 do
    let path := f.toString
    let base := f.fileName.getD ""
    let named := corpus.any fun (g, t) => g.toString != path && g.toString != "spec/rules.json" &&
      ((t.splitOn path).length > 1 || (t.splitOn s!"\"{base}\"").length > 1 || (t.splitOn s!"/ \"{base}\"").length > 1)
    if !named then drift := drift.push s!"[{rule}] {path}: read by no code and named by no file"
  rule := "units-named"
  -- every unit symbol an input uses is named in spec/vocabulary (unless the case is malformed): a library tells a
  -- unit it lacks (unsupported) from one no vocabulary knows (malformed) by reading the vocabulary, not the oracle
  let mut vocSyms : Std.HashSet String := ({} : Std.HashSet String).insert "1"
  for f in ← System.FilePath.readDir (spec / "vocabulary") do
    if f.path.extension != some "json" then continue
    let j ← readJson f.path
    if let .ok (.arr ds) := j.getObjVal? "vocabulary" then
      for d in ds do
        for p in ((str? d "dimension").getD "").splitOn "·" do vocSyms := vocSyms.insert ((p.splitOn "^").headD "")
        if let .ok (.arr us) := d.getObjVal? "units" then
          for u in us do if let .arr #[.str sym, _] := u then vocSyms := vocSyms.insert sym
    for key in ["units", "currencies", "points", "levels", "differences", "symbols"] do
      if let .ok (.obj m) := j.getObjVal? key then
        for (k, _) in m.toList do vocSyms := vocSyms.insert k
  let mut unnamed : Std.HashMap String String := {}
  for c in cases do
    if c.getObjValD "expect" == Json.str "malformed" then continue
    -- a declaration names its own symbols: they are its subject, not the vocabulary's
    if str? c "op" == some "declare" || str? c "op" == some "merge" then continue
    -- a text read under a codec may hold what no vocabulary names: refusing it is the case (D66)
    if str? c "op" == some "read" || str? c "op" == some "encode" then continue
    let inputs := (Spec.Properties.inputTexts (c.getObjValD "args") ++ (str? c "unit").toList).filter (!Spec.Properties.isDate ·)
    for sym in inputs.flatMap Spec.Properties.symbolsOf do
      let lead := sym.front
      if sym.isEmpty || lead.isDigit || lead == '-' || lead == '+' || lead == '.' || ["of", "π", "j"].contains sym then continue
      if !vocSyms.contains sym && !unnamed.contains sym then unnamed := unnamed.insert sym ((str? c "about").getD "")
  for (sym, about) in unnamed.toList do
    drift := drift.push s!"[{rule}] the unit {sym} ({about}) is named in no file of spec/vocabulary: libraries cannot tell it from a malformed one"
  for d in drift.toList.take 20 do IO.eprintln s!"drift: {d}"
  if drift.size > 20 then IO.eprintln s!"drift: … {drift.size - 20} more"
  return (if drift.isEmpty then 0 else 1)

end Spec.Docs

def main (args : List String) : IO UInt32 := Spec.Docs.main args
