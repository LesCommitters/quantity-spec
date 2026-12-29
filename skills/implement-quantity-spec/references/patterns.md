# 26 Optimization Patterns for `quantity-spec` Implementations

Every pattern below was validated against the full `quantity-spec` JSONL suite (`109,947` cases) across AOT value-type (Blood), GC/JIT (TypeScript), and RC/functional (Lean 4) implementations.

---

## 1. Representation & Data-Structure Redesign

1. **Zero-GCD Canonical `Decimal = (mantissa, exp)`**
   - Store decimals as normalized `(mantissa, exp)` (trailing zeros stripped, `0` has `exp = 0`) instead of reduced `Rat`. Eliminates GCD from `add`, `sub`, `mul`, `cmp`, and `encode`.
2. **Small-Value Optimization (SVO) Enums**
   - `Decimal`: `Small { m: i64, exp: i64 }` (or safe `number` in JS) vs `Big(BigInt, i64)`.
   - `Unit`: `Pow10 { kind, exp }` vs `SmallRat { kind, num, den }` (reduced, positive, not `10^k`) vs `Full(...)`.
   - Keep canonical invariants: every untagged small-factor unit lives in its most compact variant.
3. **Struct Flattening (Eliminating Heap Hops)**
   - In boxed/RC languages, inline `Decimal`'s `(m: Int64, e: Int32)` directly into `Quantity.mkSmall` so creating a `Quantity` is 1 allocation instead of 2.
4. **Bit-Packed SI `Kind` + SWAR**
   - Pack the 7 SI base dimensions (`A, K, cd, kg, m, mol, s`) as 7 biased bytes (`bias = 128`, range `[-127, +127]`) in one `u64` with `bit 63 = 1`.
   - `packed_inv(a) = PACKED_FLAG | ((0x00FF_FFFF_FFFF_FFFF ^ (a & 0x00FF_FFFF_FFFF_FFFF)) + 0x0001_0101_0101_0101)` (3 ALU ops, branchless, exact for all exponents in `[-127, +127]`).
   - `packed_mul(a, b)` adds 7 lanes in parallel when all lanes are in `[-64, +63]`; `packed_div(a, b) = packed_mul(a, packed_inv(b))`.
5. **Interning / Hash-Consing**
   - Intern `Dimension` and `Unit` objects so equality is pointer/reference `===` and `Dimension.Equivalence` is skipped on decimal fast paths.
6. **Derived Invariant & Hash Caching**
   - Cache XOR-composable `Dimension.hash` and `Dimension.invHash` so `mul` (`a.hash ^ b.hash`) and `div` (`a.hash ^ b.invHash`) never rehash strings.
   - Cache `QUnit.pow10`, `QUnit.smallInt`, `Unit.decimal`, and `Compiled.{max_len, dec_byte, grp_byte}`.
7. **Multi-Tier Compact & Columnar Storage**
   - For bulk analytics (`1M+` items), offer opt-in packed/columnar tiers (`FastQuantity` 16B `Copy`, `TinyQuantity` 8B, `CompactSeries` / `Block64` `AdaptiveSeries`, parallel `sum_par`) while keeping the standard `Quantity` API exact.

## 2. Call-Boundary, Ownership & Dispatch

8. **Worker / Wrapper Split**
   - Never delegate from an unpacked fast path back to a public tagged or curried wrapper:
     - Share unboxed `add_small_unaligned(am, ae, bm, be)` across `Decimal.add`, `Decimal.sub` (`-bm`), `Decimal.add_shifted`, and `Decimal.sub_shifted`.
     - Implement `Unit.div` directly on `(Pow10, Pow10)` / `(Pow10, SmallRat)` instead of `a.mul(b.inv())`.
     - In JS/TS, call internal 2-arg `multiplyUnitImpl` / `divideUnitImpl` instead of `dual(2, ...)` wrappers.
     - In Lean/functional languages, construct `Quantity k κ` directly (`makeSmallFastK`) instead of `(makeSmallFast ...).adopt`.
9. **Borrowed Parameters (`@&` / Views)**
   - Mark read-only hot parameters borrowed to avoid RC inc/dec traffic (`add`, `sub`, `mul`, `divide`, `convert`, `Point.difference`, `allocate`, `roundSmall?`).
10. **Zero-Alloc `fast_clone`**
    - Provide a shallow register-copy clone for SVO enum variants (`Pow10`, `SmallRat`, `Small`) avoiding generic deep-clone dispatch.
11. **Hoisting Fast Paths Above `try/finally` & Avoiding Exception Control Flow**
    - Hoist 1-slot fast paths above `try/finally` (`Error.stackTraceLimit` in JS) and never use `try/catch` for expected non-terminating quotients (`Quantity.divide`).
12. **Proof-Erased Runtime Checks**
    - In proof assistants (Lean 4), prove invariants like `s != 0` and `s % 10 != 0` on mixed-exponent sums so the compiler erases dead runtime branches.
13. **Pointer / Identity Short-Circuiting**
    - Check physical pointer equality (`withPtrEq`, `p.scale === q.scale`, `q.unit === unit`) before structural value comparison (`Point.difference`, `Dimension.fastEq`, `sumInto`).

## 3. Arithmetic, Bit-Level & Algorithmic Fast Paths

14. **Division-Free Formatting & Magic-Multiply Stripping**
    - Use Jeaiii division-free formatting or `digits2` (`"00".."99"`) / `pad3` (`"000".."999"`) tables; use `UInt64` magic-multiply trailing-zero stripping; skip `strip()` when `m % 10 != 0`.
15. **Hardware Bit-Manipulation (`ctz`)**
    - Use hardware trailing-zero count (`ctz`) to strip factors of 2 in O(1) instead of `while (d & 1) == 0`.
16. **Factor-First / Avoid-GCD Splitting + Stashed Reductions**
    - In `divide` and `ratio`, strip factors of `2` and `5` from `|y|` *first*:
      - If `rem == 1`: skip GCD completely!
      - If `rem > 1`: run `g = gcd(|x|, rem)` once; if `rem / g == 1` it terminates; else stash `(num, den)` so the normal-unit `1/rem'` path never runs GCD a second time.
17. **Lookup Tables & Jump Tables**
    - Precompute `pow10[0..18]`, `powersOfTwo`, `powersOfFive`, `digits2`, `pad3`, and replace recursive loops on small divisors (`1..10` in `splitSmallDen64`) with a direct `switch`/`match` jump table.
18. **O(n) `largestRemainder` Special Cases (`allocate`)**
    - Fast-path `left == 0` (exact floor), `left == 1` (`maxRemIdx` scan), `left == n - 1` (`minRemIdx` scan), and equal weights (`allEq` -> add 1 to first `left` shares). Only sort when `2 <= left <= n - 2` with unequal weights.
19. **Single-Pass Loop Fusion (`sum_in`)**
    - Fuse unit check, VIM kind propagation, in-register exponent rescaling (`|e - e0| <= 9..15`), and `i64`/`number` accumulation into one pass.
20. **Unsigned Range-Check Folding & 1-Byte Fast Paths**
    - Use `(ch - 48) < 10` (unsigned wrap) instead of `ch >= '0' && ch <= '9'`; add 1-byte ASCII `strLtFast` and 1-byte symbol lookup bypassing multi-byte packing.
21. **Avoiding Checked Builtin Overhead**
    - Replace `Number.isSafeInteger(r)` with `r > MAX_SAFE || r < -MAX_SAFE` when `r` is already a known integer; in overflow-checked languages (Blood/Rust debug), use shift-XOR hashing instead of wrapping multiply.

## 4. Memory, Buffers & Parsing/Formatting

22. **Zero-Allocation Stack Buffers & Single-Buffer Writing**
    - Format plain small decimals directly into a stack `[u8; 64]` buffer; parse UTF-8 bytes directly without `Vec<char>`, regexes, or `.split()`.
    - For grouped decode (`grp_byte != 0`), enforce exact 3-digit groups; when `grp_byte == ' '` (French locale), peek `pos + 1`: if digit -> group separator, else -> break for unit separator.
23. **Eliminating Temporary Container Allocations**
    - Hash fields directly (`mixHash (hash k2) (hash ne2)`) instead of allocating temporary `List`/`Prod` wrappers; return single template literals without intermediate `intStr`.

## 5. Caching, Indexing & Compilation

24. **Monomorphic → Polymorphic → Direct-Mapped Flat Caches**
    - 1-slot PICs (`lastMulOther`, `lastDivOther`, `lastConvTo`, `lastDim`) for hot homogeneous loops.
    - 64-entry direct-indexed array (`smallDenomsArr[d]` for `d < 64`) for non-terminating `divide`/`ratio`.
    - 256/512-slot flat open-addressed packed-`u64` tables (`short_keys`, `base_kind_keys`, `slashTable`).
    - **Pitfall**: Ensure the hash mixes **all** significant bits of the key! A hash shifting only `>> 7, >> 14, >> 21` drops bits `24..55` and collides `kg`/`m`/`mol`/`s` into the same slot.
25. **AOT / JIT Codec Compilation**
    - Precompute symbol tables, base-unit lookup tables, compact ladders, and notation flags (`plain_asis`, `dec_byte`, `grp_byte`) once in `Codec.compile` (or JIT-emit specialized writers in JS).

## 6. Verification & Measurement Hygiene

26. **Deterministic Shared-Corpus Grabbing + Cross-Target Sink Integrity**
    - Measure all targets on the exact same corpus with value-dependent sinks and automated cross-target sink equality checks (catches silent API drift, unit-mode drift, corpus drift, and hash collisions).
