# Runtime Archetypes & Structural Floors

Different language runtimes hit different hardware floors even when running the exact same algorithm. Optimize **within** your archetype first, and only classify a gap as structural after every algorithmic and representation win below is exhausted.

---

## Archetype 1: AOT Value-Type (Rust, Zig, C++, Blood)
- **Strengths**: Unboxed stack structs (`Quantity` ~48–64 B, `Decimal` 24 B, `Unit` 32 B), zero-allocation return in registers, SWAR bit-packed `u64` `Kind`, stack `[u8; 64]` encode buffers, flat `Vec<Quantity>` allocation.
- **Expected hot-path latency (Apple M4-class)**:
  - `add` / `sub` / `mul` / `divide` / `convert` / `round` / `ratio`: **3–9 ns**
  - `poly8_encode` / `poly8_decode` / `locale_fr_decode`: **12–14 ns**
  - `composite_decode`: **18–22 ns**
  - `allocate` (3 shares): **40–45 ns**
  - `sum_1m_distinct`: **0.75–1.0 ns/el**
- **Common pitfalls**:
  - Forgetting a fast path for `UnitChoice.Base` (leaving `.AsIs` fast while `.Base` falls back to `400 ns`).
  - Partial-width hashing on packed `u64` `Kind` (dropping upper bytes and colliding `kg`/`m`/`mol`/`s`).
  - Delegating `Decimal.sub` / `sub_shifted` back to `Decimal.add` (adds ~1.5 ns of tag re-dispatch).
  - Integer overflow traps in multiplicative hashes when unchecked wrapping isn't used.

## Archetype 2: GC / JIT (TypeScript/Bun/V8, Java, C#, Go)
- **Strengths**: Very fast generational GC allocation for short-lived objects, JIT specialization, `Map`/`Array` inline caches, interned `Dimension`/`Unit` identity (`===`).
- **Expected hot-path latency (Apple M4-class, Bun/JSC)**:
  - `add_same` / `sub_same` / `mul` / `convert_dec` / `point_diff`: **9–13 ns**
  - `divide` / `round_2dec` / `ratio_term`: **17–21 ns**
  - `poly8_decode` / `composite_decode` / `locale_fr_decode`: **30–38 ns**
  - `poly8_encode` / `locale_fr_encode` (JIT-compiled): **40–43 ns**
  - `allocate` (3 shares): **58–65 ns**
  - `sum_1m_distinct`: **~3.0 ns/el** (GC object pointer-chasing floor)
- **Key wins**:
  - Intern `Dimension` and `Unit`; add 1-slot monomorphic caches (`lastMulOther`, `lastDivOther`, `lastConvTo`, `lastDim`).
  - Cache small non-terminating denominators (`d < 64`) in a direct-indexed `Array<Unit | undefined>` on `Unit`.
  - Bypass curried/arity-dispatch wrappers (`dual(2, ...)`) in internal arithmetic (`multiplyUnitImpl`, `divideUnitImpl`).
  - Avoid `Math.pow` (`**`), `Math.trunc`, `Number.isSafeInteger`, regexes, and `BigInt` on safe integers (`|n| <= 2^53 - 1`).
  - Use `pad3` + integer `% 1000` for grouped encoding instead of `.slice()` loops.
- **Structural floor**: Every operation returning a `Quantity` or `Result` allocates at least 1–2 GC objects (~8–15 ns floor); iterating `1M` boxed objects is memory-latency bound (~3 ns/el).

## Archetype 3: RC / Pure-Functional (Lean 4, OCaml, Haskell)
- **Strengths**: Native AOT codegen, zero-overhead scalar loops (`sumArrayIn` ~1.5 ns/el), kernel-proved branch erasure (`35bcf5a`), persistent structural sharing.
- **Expected hot-path latency (Apple M4-class, Lean 4)**:
  - `add` / `sub` / `convert` / `point_diff`: **19–24 ns**
  - `round_2dec` / `mul` / `ratio_term`: **30–41 ns**
  - `poly8_decode` / `composite_decode` / `locale_fr_decode`: **51–54 ns**
  - `divide` (with `List` `Dimension`): **~66 ns** *(can drop to ~25–30 ns if `Dimension` adds a `packed (word : UInt64)` constructor)*
  - `poly8_encode` / `locale_fr_encode`: **72–75 ns**
  - `allocate` (3 shares, linked `List`): **118–128 ns**
  - `sum_1m_distinct`: **~1.5 ns/el**
- **Key wins**:
  - Flatten `Decimal`'s `(m, e)` into `Quantity.mkSmall` (1 ctor alloc instead of 2).
  - Add `@&` borrow annotations on all read-only hot parameters.
  - Cache both `Dimension.hash` and `Dimension.invHash` so `mul`/`div` compute hashes in 1 XOR with zero `String.hash` / `Int.hash`.
  - Avoid `.adopt` / phantom-type wrapper reallocation via polymorphic constructors (`makeSmallFastK`).
  - Replace recursive loops on small constants (`splitSmallDen64`) with literal `match` jump tables.
- **Structural floor**: Every boxed `.mkSmall` + `Except.ok` costs ~18–22 ns (2 RC heap allocations); `List`-based `Dimension` and `allocate` add 2–6 extra small allocations unless replaced with `UInt64`-packed `Dimension` / `Array`.
