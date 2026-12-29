---
name: implement-quantity-spec
description: Implement, optimize, and benchmark a conforming quantity-spec library in any language. Use when building a new quantity-spec implementation, speeding up an existing one without breaking conformance, or setting up deterministic cross-target benchmarks and sink-parity checks.
---

# Implementing & Optimizing `quantity-spec`

Build a fast, 100%-conforming `quantity-spec` library by keeping **correctness oracle-gated** and applying proven representation, arithmetic, codec, and caching patterns in stages.

## 4-Stage Oracle-Gated Workflow

### Stage 1: Canonical Correctness First (Zero Premature Optimization)
1. Pick a target profile (`profiles/*.json`) and generate or download its deterministic JSONL suite (`out/<profile>.jsonl`).
2. Implement the canonical slow path first:
   - **`Decimal`**: canonical `(mantissa: BigInt, exp: Int)` — **never** reduced `Rat` (avoids GCD on every decimal op).
   - **`Kind` / `Dimension`**: canonical sorted map of `(name, non-zero exp)`.
   - **`Unit`**: `(kind, positive reduced Rat factor, optional VIM kind_tag)`.
   - **`Quantity`**, **`Point`**, **`Scale`**, **`Codec`** (strict + lenient reading, formatting, rounding, allocation).
3. Wire up the `quantity-spec` JSONL runner and reach **100% agreement** (`0` failures; only skip `requires` capabilities declared unsupported per D91).

### Stage 2: High-Leverage Universal Fast Paths (Order of ROI)
Add each fast path behind the full `quantity-spec` suite — if a single case disagrees, fix or revert immediately.

1. **Small-Value Optimization (SVO)**: Inline the 99% case in unboxed scalars (`i64`/`i32` or JS safe `number`) for `Decimal`, `Unit` (`Pow10` / `SmallRat` / `Full`), and `Quantity`, spilling to `BigInt`/`Rat` only on overflow.
2. **Bit-Packed SI `Kind` + SWAR** *(AOT value-type & systems languages)*: Pack the 7 SI base dimensions (`A, K, cd, kg, m, mol, s`, bias 128) into one `u64` word (`bit 63 = 1`). `mul`, `inv`, and `div` become ~3–9 ALU ops with zero heap allocations.
3. **Worker / Wrapper Split**: Never let an unpacked fast path delegate back to a public tagged or curried wrapper (`Decimal.sub` → `Decimal.add`, `Unit.div` → `a.mul(b.inv())`, `dual(2, ...)` inside internal ops, `.adopt` re-wrapping). Share unboxed internal workers (`add_small_unaligned`, `multiplyUnitImpl`, `makeSmallFastK`).
4. **Factor-2/5-First `divide` & `ratio`**: Strip factors of `2` and `5` from `|denominator|` *before* Euclidean GCD. Terminating power-of-2/5 divisors skip GCD completely; non-terminating quotients stash reduced `(num, den)` so fallback never runs GCD twice.
5. **Power-of-10 `round` & `convert`**: Fast-path same-unit / power-of-10 conversions and `quantum.mantissa == 1` rounding in `i64`/`number` with a small `pow10` lookup table — zero `Rat`, zero `BigInt`, zero trailing-zero multiply-then-strip.
6. **O(n) `largestRemainder` Special Cases (`allocate`)**: Bypass O(n log n) sorting when `left == 0`, `left == 1` (`maxRemIdx`), `left == n - 1` (`minRemIdx`), or all weights are equal (`allEq`).
7. **Single-Pass Fused Summation (`sum_in` / `sumAll`)**: Fuse unit check, VIM kind check, in-register exponent alignment, and `i64`/`number` accumulation into one loop.
8. **Compiled Codec with Flat Packed-`u64` Tables**:
   - **Decode**: Single-pass ASCII byte scanner with `ch - 48 < 10`, `grp_byte` thousands-grouping (with space-vs-unit lookahead when `grp_byte == ' '`), and a flat packed-`u64` `short_keys` + `slashTable` (`km/h`).
   - **Encode**: Single stack buffer (`[u8; 64]`) or single pre-sized buffer with `pad3` / `digits2` tables and a **256-slot full-width hashed** `base_kind_keys` table (must mix all 64 bits so `kg`/`m`/`mol`/`s` never collide).

> For the complete 26-pattern catalog and pitfalls, read [references/patterns.md](references/patterns.md).

### Stage 3: Runtime-Archetype Tuning
Adapt representation and caching to your target runtime's memory model:
- **AOT Value-Type** (Rust, Zig, C++, Blood): stack value structs, SWAR `u64` `Kind`, fixed stack encode buffers, flat `Vec` allocation.
- **GC / JIT** (TypeScript, Java, Go, C#): interned `Dimension`/`Unit`, 1-slot monomorphic inline caches (`lastMulOther`, `lastDivOther`, `lastConvTo`, `lastDim`), 64-entry small-denom array cache, AOT/JIT compiled codec writers.
- **RC / Pure-Functional** (Lean 4, OCaml, Haskell): flatten `Decimal` fields into `Quantity.mkSmall`, cache `Dimension.hash` + `Dimension.invHash`, borrow read-only params (`@&`), erase checked branches via proofs where available.

> For detailed per-archetype guidance and true structural floors, read [references/runtime-archetypes.md](references/runtime-archetypes.md).

### Stage 4: Deterministic Benchmarking & Sink-Parity Audit
Before claiming parity or labeling any gap "structural":
1. Run a **deterministic shared corpus** (`N = 4096` + `1M` array), sequentially per target, warmed up, `7` trials median + IQR.
2. **Enforce value-dependent sinks & cross-target sink parity**:
   - Never use length-only sinks for `allocate` (sum actual share mantissas).
   - Assert every sink is non-zero and that `poly8_encode` / `locale_fr_encode` byte-length sinks match **to the exact byte** across targets.
   - Verify API parity (`round(x, step, mode)` vs `convert_rounded`), corpus parity (`"100.0 km/h"` vs `"100 km/h"`, 8 symbols vs 3), and terminating-only `ratio_term` divisors (`[2, 4, 5, 8]`).
3. Run an adversarial refutation pass on every "structural" label before accepting it.

> For the exact 20-benchmark corpus and grabber schema, read [references/bench-harness.md](references/bench-harness.md).

## Non-Negotiable Rules
- **Never skip or weaken `quantity-spec` cases** to fit a fast path.
- **Never throw/catch exceptions** on expected non-terminating paths (`divide`, `ratio`, `convert`).
- **Always test edge cases**: `i64.MIN`, `0` with non-zero exponent, negative dividends/divisors in `round`/`divide`, overflow past `10^18` / `2^53 - 1`, VIM kind mismatches, and invalid grouping (`"1 23 m"`).
