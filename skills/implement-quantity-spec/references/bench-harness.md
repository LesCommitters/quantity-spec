# Deterministic 20-Benchmark Corpus & Sink-Parity Harness

Use this specification to compare any `quantity-spec` implementation against reference targets without API, corpus, or dead-code-elimination drift.

---

## Methodology
- **Shared corpus**: `N = 4096` distinct inputs per benchmark + `1,000,000` distinct elements for `sum_1m_distinct`.
- **Execution**: Sequential per target (never concurrent), 1 full warmup pass, **7 timed trials**, report **median** + IQR (`q1`, `q3`) in `ns/op` (or `ns/el` for `sum_1m_distinct`).
- **Ballpark threshold**: `max_ns / min_ns <= 2.5` (report raw ratios and sweep thresholds rather than hiding gaps).

## Exact 20-Benchmark Corpus
For `i` in `0 .. 4095`:
- `a1[i] = (12345 + i) × 10^-2 m`
- `a2[i] = (6789 + i) × 10^-2 m`
- `xs[i] = (100 + i) m`
- `ys[i] = (4 + (i % 4)) s` *(covers both terminating `4, 5` and non-terminating `6, 7`)*
- `ym4[i] = [2, 4, 5, 8][i % 4] m` *(**strictly terminating** so `ratio_term` succeeds on 100% of calls in every target)*
- `kms[i] = (125 + i) × 10^-2 km`
- `hrs[i] = (2 + (i % 100)) h`
- `rxs[i] = (1234567 + i) × 10^-4 m`, `step = 0.01 m`
- `pts1[i] = (200 + (i % 500)) × 10^-1 °C`, `pts2[i] = (100 + (i % 500)) × 10^-1 °C`
- `polyQs[i] = (12345 + i) × 10^-2` in `[m, km, cm, mm, kg, g, s, ms][i % 8]`
- `polyStrs[i] = "{(12345+i)/100}.{pad2((12345+i)%100)} {[m,km,cm,mm,kg,g,s,ms][i%8]}"` *(exercises all 8 SI symbols)*
- `compStrs[i] = "{(1000+i)/10}.{(1000+i)%10} km/h"` *(always includes `.d`, never `"100 km/h"`)*
- `frQs[i] = (±1) × (123456789 + i * 13) × 10^(-2 or -3) m` (even `i`: `+`, `-2`; odd `i`: `-`, `-3`), encoded with French notation (`decimal = ','`, `group = ' '`, `unit = Base`).
- `bigArr[i] = (1000 + (i % 10000)) × 10^-2 m` for `i` in `0 .. 999_999`.

## Exact 20 Operations & Required Sinks
| Benchmark | Operation | Reps | Value-Dependent Sink |
| --- | --- | ---: | --- |
| `add_same` | `a1[i] + a2[i]` | 400 | sum result mantissas |
| `add_mixed` | `kms[i] + a1[i]` | 300 | sum result mantissas |
| `sub_same` | `xs[i] - a2[i]` | 300 | sum result mantissas |
| `mul` | `xs[i] * ys[i]` | 300 | sum result mantissas |
| `divide` | `xs[i] / ys[i]` | 150 | sum result mantissas |
| `convert_dec` | `convert(kms[i], m)` | 400 | sum result mantissas |
| `convert_nondec` | `convert(hrs[i], s)` | 300 | sum result mantissas |
| `round_2dec` | `round(rxs[i], step, halfEven)` *(must use `Quantity` quantum, NOT integer `convert_rounded`)* | 200 | sum result mantissas |
| `ratio_term` | `ratio(kms[i], ym4[i])` | 150 | sum result mantissas |
| `ratio_nonterm` | `ratio(kms[i], xs[i])` *(for targets whose `ratio` returns `Decimal`)* | 200 | sum mantissas / error count |
| `allocate_equal` | `allocate(a2[i], [1,1,1], step)` | 100 | sum `qs[0]` mantissa *(never `qs.length`!)* |
| `allocate_unequal` | `allocate(a2[i], [2,3,5], step)` | 100 | sum `qs[0]` mantissa *(never `qs.length`!)* |
| `point_convert` | `Point.convert(pts1[i], °F)` | 100 | sum `offset` mantissas |
| `point_diff` | `Point.difference(pts1[i], pts2[i])` | 200 | sum result mantissas |
| `poly8_encode` | `compiledSI(Base).encode(polyQs[i])` | 150 | sum `str.length` |
| `poly8_decode` | `compiledSI.decode(polyStrs[i])` | 150 | sum result mantissas |
| `composite_decode` | `compiledSI.decode(compStrs[i])` | 150 | sum result mantissas |
| `locale_fr_encode` | `compiledFR(Base).encode(frQs[i])` | 100 | sum `str.length` |
| `locale_fr_decode` | `compiledFR.decode(frStrs[i])` | 100 | sum result mantissas |
| `sum_1m_distinct` | `sum_in(m, bigArr)` | 1 | result mantissa |

## Mandatory Sink-Integrity Checks (Automate in Grabber)
1. **Non-zero check**: Fail or warn if any benchmark sink is `"0"` or `""`.
2. **Byte-length parity check**: Assert `ts.sink === lean.sink === blood.sink` on `poly8_encode` and `locale_fr_encode`. Any mismatch immediately exposes unit-mode drift (`.AsIs` vs `.Base`), rounding drift, or silent encoding errors.
3. **JSON + Markdown output**: Store both `deviations.json` (commits, raw medians/IQRs, sinks, sink warnings) and `deviations.md` (sorted by spread).
