# Possible next specifications

Candidates proposed during the capability work, kept for later. Each would enter like the others: its theory, its
sources quoted verbatim, levels, tests written first, generated families.

| Candidate | Domain | Why | Status |
| --- | --- | --- | --- |
| Cost (big O) | computer science | bounds in the size of the writing, growth checked by family | done: `cost` (D19) |
| State machines | computer science | ledgers and accumulators, model-based sequences, conservation | done: `state-machines` (D20) |
| Σ and Π, the empty product | mathematics | Π over many values; the empty product 1, dimension one, as 0^0 = 1 | done: `products` (D22) |
| Complex numbers | mathematics | ℚ(i): impedance, phasors; no order | done: `complex-quantities` (D22) |
| Statistics | mathematics | mean, variance (dimension squared), standard deviation (a root: rational exponents) | done: `statistics` (D22) |
| Floats in | computer science | an IEEE 754 double read as the shortest decimal that reads back to it, exactly; cases with a float codec | later |
| Logic | computer science | predicates over quantities and their reasons: strict, Kleene, left-sequential | done: `logic` (D22) |
| Product types: dimensioned vectors and matrices | mathematics, physics | each entry its own unit (Hart, Multidimensional Analysis); which products are legal | later |
| Algebraic numbers and trigonometry | mathematics | √2 m and sin(30°) exact (user story 7): real algebraic numbers by minimal polynomial and isolating interval; sin and cos of rational multiples of π are algebraic | later |
| Natural units | physics | ħ = c = 1 merges dimensions: a quotient of the dimension group | later |
| Orientational analysis | physics | Siano: torque and energy told apart by structure, not by symbol | later |
| Notations from locale data | computer science | one reader and writer parameterised by a notation (decimal mark, group mark, grouping, minus, unit position, spacing), the notations taken from Unicode CLDR as data: a new language adds no parser | later |
| Reading under several notations | computer science | a text whose notation is unknown read under each candidate, accepted only when every reading agrees (`1.5` once a group needs three digits; `1,234` refused): no ambiguity resolved by guessing | later |
| Dated exchange rates and time zones | economics, calendars | data with validity intervals | later |
| Exp-log constants | mathematics | factors such as ½ ln 10 (neper to bel) and e held exactly, not rounded and certified: equality and order of exp-log expressions are decidable if Schanuel's conjecture holds (Macintyre and Wilkie, 1996; Richardson's zero test). A proof was announced in December 2026 (OpenAI preprint, with a Lean statement), not yet verified; enters only once it is | later |

Outside the theory, deliberately: measurement uncertainty and significant figures (values, not measurements).

<!-- reviewed at spec 0.11.1, content c5b8c32ffc9dd1cd -->
