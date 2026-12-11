# Persistence: profiles and required features

*Status at the current version:* a design; no persistence cases in the suites yet (docs/build-plan.md, step 6).

A stored quantity, or an envelope around many, carries:

```json
{ "profile": "<versioned profile URI or content hash>",
  "requires": [{ "feature": "symbolic-factors", "class": "incompat" }, …],
  "values": [ … ] }
```

- **Profile**: the selection it was written under (operations, levels, capabilities, vocabulary version,
  specification version). The W3C and IETF term: a named set of constraints over a base standard, identified by a
  URI. There it is a hint a reader may ignore; here it is enforced through required features.
- **Required features**, in three classes (as ext4): `compat`, safe to ignore; `ro_compat`, readable, not
  rewritable; `incompat`, refuse. Most choices are `incompat`: exact and decimal quotients give different values.
- **Fail closed**: a reader hydrates only when its profile covers every `incompat` feature and resolves the
  vocabulary version; otherwise it refuses, with the feature named.

## Precedents
- Delta Lake `readerFeatures` and `writerFeatures`: per-feature names rather than one version number.
- ext4, SQLite, Git `extensions.*`: refuse what is not understood; the three classes.
- Avro writer and reader schemas: the writer's schema travels with, or is referenced by, the data.
- FHIR `meta.profile`: "this instance conforms to profile X", canonical URLs with versions.
- BIPM Digital SI (D-SI), QUDT: units anchored to a versioned authoritative reference.
- The negative example: decNumber's context (precision, rounding, exponent range) is never stored with the value.

No unit standard found records the unit-system version on each stored value: this is new.

<!-- reviewed at spec 0.10.0, content cfffb2609bf5d518 -->
