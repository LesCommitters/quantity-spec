/-!
# Probes of an exact value

Functions of a rational fixed by mathematics, one per place of ℚ (Ostrowski): the sign; at the Archimedean place the
order ⌊log₁₀|v|⌋ and the first 30 significant digits; at 2 and 5 the valuations and the unit part's expansion
(mod 2^64, mod 5^28); the decimal lengths of the numerator and the denominator in lowest terms; and the reduction
modulo published primes, in ℙ¹(𝔽_p). A value too large to write is stated by them: each is computed here two
ways, on the exact rational and on `a·10^e / b` without expanding `10^e`, and the generator requires agreement.
-/

namespace Spec.Probes

def digits (n : Nat) : Nat := Id.run do
  if n < 10 then return 1
  let mut k := Nat.log2 n * 30102 / 100000
  let mut p := 10 ^ (k + 1)
  while p ≤ n do
    p := p * 10
    k := k + 1
  return k + 1

/-- The p-adic valuation of a positive integer, by squaring: divide by `p^(2^i)` from the largest power that divides
(a quadratic loop of single divisions takes hours on a two-million-digit number). -/
def val (p : Nat) (n : Nat) : Nat := Id.run do
  if n == 0 || p < 2 then return 0
  let mut pows : Array Nat := #[]
  let mut q := p
  while n % q == 0 do
    pows := pows.push q
    q := q * q
  let mut x := n
  let mut k := 0
  let mut i := pows.size
  while i > 0 do
    i := i - 1
    if x % pows[i]! == 0 then
      x := x / pows[i]!
      k := k + 2 ^ i
  -- the descent leaves at most one more factor at each scale: finish with single divisions, few by construction
  while x % p == 0 do
    x := x / p
    k := k + 1
  return k

def powMod (b : Nat) (e : Nat) (m : Nat) : Nat := Id.run do
  if m == 1 then return 0
  let mut acc := 1
  let mut x := b % m
  let mut k := e
  while k > 0 do
    if k % 2 == 1 then acc := acc * x % m
    k := k / 2
    if k > 0 then x := x * x % m
  return acc

/-- The inverse of `a` modulo `m`, when `a` and `m` are coprime (extended Euclid). -/
def invMod (a m : Nat) : Option Nat := Id.run do
  let mut r0 : Int := m
  let mut r1 : Int := a % m
  let mut t0 : Int := 0
  let mut t1 : Int := 1
  while r1 != 0 do
    let q := r0 / r1
    (r0, r1) := (r1, r0 - q * r1)
    (t0, t1) := (t1, t0 - q * t1)
  if r0 != 1 then return none
  return some (t0 % (m : Int)).toNat

/-- `10^e mod m` for any integer `e`, when 10 is invertible modulo `m`. -/
def pow10Mod (e : Int) (m : Nat) : Option Nat :=
  if e ≥ 0 then some (powMod 10 e.toNat m) else (invMod (powMod 10 e.natAbs m) m)

/-- `⌊log₁₀ (a/b)⌋` for positive `a`, `b`, by comparison with a power of ten. -/
def floorLog10 (a b : Nat) : Int :=
  let m : Int := (digits a : Int) - digits b
  let ge (k : Int) : Bool := if k ≥ 0 then a ≥ b * 10 ^ k.toNat else a * 10 ^ k.natAbs ≥ b
  if ge m then m else m - 1

structure Probes where
  sign : Int
  order : Int
  leading : String
  nu2 : Int
  nu5 : Int
  unit2 : Nat
  unit5 : Nat
  lengthNum : Nat
  lengthDen : Nat
  residues : List (Nat × Option Nat)
  deriving BEq, Repr

def mod2 : Nat := 2 ^ 64
def mod5 : Nat := 5 ^ 28

/-- A signed residue `s·x/y mod m` with `y` invertible. -/
def signedMod (s : Int) (x y m : Nat) : Option Nat := do
  let yi ← invMod (y % m) m
  let r := x % m * yi % m
  pure (if s < 0 then (m - r) % m else r)

/-- The probes of `s · a·10^e / b`, `a`, `b` positive and coprime, `b` coprime to 10, `10^e` never expanded past what
the lengths need (only small powers are built). -/
def ofScaled (s : Int) (a b : Nat) (e : Int) (primes : List Nat) : Except String Probes := do
  if s != 1 && s != -1 then throw s!"probes: a sign is 1 or -1, not {s}"
  if a == 0 || b == 0 then throw "probes: zero is stated by equality, and a denominator is positive"
  if b % 2 == 0 || b % 5 == 0 then throw s!"probes: the denominator {b} is not coprime to 10"
  if Nat.gcd a b != 1 then throw "probes: a/b is not in lowest terms"
  if primes.any (· < 3) || primes.any (fun p => p == 5) then throw "probes: a published prime is never 2 or 5"
  pure <| Id.run do
  let i2 := val 2 a
  let i5 := val 5 a
  let L := floorLog10 a b
  -- the first 30 significant digits: ⌊a · 10^(29 − L) / b⌋
  let sh : Int := 29 - L
  let lead := if sh ≥ 0 then a * 10 ^ sh.toNat / b else a / (b * 10 ^ sh.natAbs)
  -- lowest terms: e ≥ 0, n = a·10^e and d = b; e < 0, the 2s and 5s of a cancel against 10^-e
  let (lenN, lenD) : Nat × Nat :=
    if e ≥ 0 then ((digits a - 1) + e.toNat, digits b - 1)
    else
      let k := e.natAbs
      let i := min i2 k
      let j := min i5 k
      let n := a / (2 ^ i * 5 ^ j)
      -- d = b · 2^(k−i) · 5^(k−j) = b · 10^(k − max i j) · (2^(j−i) or 5^(i−j))
      let small := b * 2 ^ (j - i) * 5 ^ (i - j)
      (digits n - 1, (digits small - 1) + (k - max i j))
  -- the unit parts: v / 2^ν₂ = a/2^i2 · 5^e / b (5 and b odd); v / 5^ν₅ = a/5^i5 · 2^e / b
  let p5 : Option Nat := if e ≥ 0 then some (powMod 5 e.toNat mod2) else invMod (powMod 5 e.natAbs mod2) mod2
  let p2 : Option Nat := if e ≥ 0 then some (powMod 2 e.toNat mod5) else invMod (powMod 2 e.natAbs mod5) mod5
  let u2 := (p5.bind fun f => signedMod s ((a / 2 ^ i2) % mod2 * f) b mod2).getD 0
  let u5 := (p2.bind fun f => signedMod s ((a / 5 ^ i5) % mod5 * f) b mod5).getD 0
  let res := primes.map fun p =>
    (p, if b % p == 0 then none else (pow10Mod e p).bind fun t => signedMod s (a % p * t) b p)
  ({ sign := s, order := e + L, leading := toString lead, nu2 := (i2 : Int) + e, nu5 := (i5 : Int) + e, unit2 := u2, unit5 := u5, lengthNum := lenN, lengthDen := lenD, residues := res } : Probes)

/-- The probes of a nonzero rational, computed on it directly (the reference the scaled form must agree with). -/
def ofRat (v : Rat) (primes : List Nat) : Probes :=
  let s : Int := if v < 0 then -1 else 1
  let n := v.num.natAbs
  let d := v.den
  let nu2 : Int := (val 2 n : Int) - val 2 d
  let nu5 : Int := (val 5 n : Int) - val 5 d
  let L := floorLog10 n d
  let sh : Int := 29 - L
  let lead := if sh ≥ 0 then n * 10 ^ sh.toNat / d else n / (d * 10 ^ sh.natAbs)
  let unit (p m : Nat) : Nat :=
    let k := val p n
    let kd := val p d
    (signedMod s ((n / p ^ k) % m) (d / p ^ kd) m).getD 0
  { sign := s, order := L, leading := toString lead, nu2, nu5, unit2 := unit 2 mod2, unit5 := unit 5 mod5,
    lengthNum := digits n - 1, lengthDen := digits d - 1,
    residues := primes.map fun p => (p, if d % p == 0 then none else signedMod s (n % p) d p) }

/-- `s · a·10^e / b` as a rational (only where it is small enough to build: the agreement check). -/
def scaledRat (s : Int) (a b : Nat) (e : Int) : Rat :=
  let t : Rat := if e ≥ 0 then ((10 ^ e.toNat : Nat) : Rat) else 1 / ((10 ^ e.natAbs : Nat) : Rat)
  (s : Rat) * (a : Rat) * t / (b : Rat)

/-- `x mod m` for an integer, in `[0, m)`. -/
def emod (x : Int) (m : Nat) : Nat := (x % (m : Int)).toNat

/-- A rounding `k = round_mode(A·10^T / B)`, held by its remainder: `k·B = A·10^T − ρ`, never expanded. `B > 1` is
coprime to 10 and to `A` (so no tie: `B` is odd, and `ρ ≠ 0`). -/
structure Rounding where
  A : Int
  B : Nat
  T : Nat
  ρ : Int

/-- The mode's choice between `⌊N/B⌋` and the next integer, from `r = N mod B` and the parity of `⌊N/B⌋`. -/
def roundingModes : List String :=
  ["floor", "ceil", "to-zero", "from-zero", "half-even", "half-odd", "half-ceil", "half-floor", "half-to-zero",
   "half-from-zero"]

def Rounding.make (A : Int) (B T : Nat) (mode : String) : Except String Rounding := do
  if !roundingModes.contains mode then throw s!"probes: no rounding mode {mode}"
  if A == 0 then throw "probes: a rounding of zero is zero, stated by equality"
  if B ≤ 1 || B % 2 == 0 || B % 5 == 0 then throw s!"probes: the divisor {B} is not an integer > 1 coprime to 10"
  if Nat.gcd A.natAbs B != 1 then throw "probes: A/B is not in lowest terms"
  pure <| Id.run do
  let r := emod A B * powMod 10 T B % B
  let w := (emod A (2 * B) * powMod 10 T (2 * B) % (2 * B) + 2 * B - r) % (2 * B)
  let odd := w / B == 1
  let pos := A > 0
  let up := match mode with
    | "floor" => false | "ceil" => true
    | "to-zero" => !pos | "from-zero" => pos
    -- B odd: 2r ≠ B, no tie, every half mode rounds to the nearest
    | _ => 2 * r > B
  let _ := odd
  return ⟨A, B, T, (r : Int) - (if up then (B : Int) else 0)⟩

/-- `k mod M`: `((N mod BM) − ρ) mod BM`, divided by `B` exactly. -/
def Rounding.modN (x : Rounding) (M : Nat) : Nat :=
  let BM := x.B * M
  let n := emod x.A BM * powMod 10 x.T BM % BM
  emod ((n : Int) - x.ρ) BM / x.B

/-- `|k|`'s remainder: `|k|·B = |A|·10^T − ρ'`. -/
def Rounding.ρabs (x : Rounding) : Int := if x.A > 0 then x.ρ else -x.ρ

/-- The order and the leading digits of `|k|·X'·10^g` for a positive rational `X'` (small), where `|k|·B = |A|·10^T − ρ'`:
`|k|·X' = (|A|·X'/B)·10^T − X'ρ'/B`, the second term negligible beside the first unless the first is a power of ten. -/
def Rounding.orderLeading (x : Rounding) (X' : Rat) (g : Int) : Except String (Int × String) := do
  let Y : Rat := (x.A.natAbs : Rat) * X' / (x.B : Rat)
  let L := floorLog10 Y.num.natAbs Y.den
  let ε := X' * (x.ρabs : Rat)  -- the sign of the correction: |k|X' = Y·10^T − ε/B
  let pow : Rat := if L ≥ 0 then ((10 ^ L.toNat : Nat) : Rat) else 1 / ((10 ^ L.natAbs : Nat) : Rat)
  let L2 := if Y == pow && ε > 0 then L - 1 else L
  -- the first 30 digits: ⌊Y·10^(29 − L2) − ε·10^-(T + L2 − 29)/B⌋
  let Z : Rat := Y * (if 29 - L2 ≥ 0 then ((10 ^ (29 - L2).toNat : Nat) : Rat) else 1 / ((10 ^ (29 - L2).natAbs : Nat) : Rat))
  let fl := Z.num / (Z.den : Int)
  let lead := if Z.den == 1 && ε > 0 then fl - 1 else fl
  -- the correction ε/B is negligible only when 10^(T+L2−29) ≥ X'·den(Z) and 10^(T+L2) ≥ X'·den(Y) (number theorist's
  -- review, 2026-12-07): checked, never assumed
  -- 10^K ≥ R, never building 10^K past R's digits (T may be 10^300): then 10^K ≥ 10^digits(num R) > R
  let atLeast (K : Int) (R : Rat) : Bool :=
    if K ≥ 0 && K.toNat ≥ digits R.num.natAbs then true
    else if K ≥ 0 then ((10 ^ K.toNat : Nat) : Rat) ≥ R
    else 1 / ((10 ^ K.natAbs : Nat) : Rat) ≥ R
  if !atLeast ((x.T : Int) + L2 - 29) (X' * (Z.den : Rat)) || !atLeast ((x.T : Int) + L2) (X' * (Y.den : Rat)) then
    throw s!"probes: T = {x.T} too small for the leading digits of this rounding (the exact form is to be used)"
  return ((x.T : Int) + L2 + g, toString lead)

/-- The probes of `v = k · F · 10^g`, `F` a positive rational, for a rounding past the alignment bound. -/
def ofRounding (x : Rounding) (F : Rat) (g : Int) (primes : List Nat) : Except String Probes := do
  if F ≤ 0 then throw "probes: a unit factor is positive"
  if primes.any (· < 3) || primes.any (fun p => p == 5) then throw "probes: a published prime is never 2 or 5"
  -- ν₂(k) = ν₂(ρ) needs ν₂(ρ) < T + ν₂(A), and likewise at 5 (the review's counterexample: A=1, B=31, T=3)
  if val 2 x.ρ.natAbs ≥ x.T + val 2 x.A.natAbs || val 5 x.ρ.natAbs ≥ x.T + val 5 x.A.natAbs then
    throw s!"probes: T = {x.T} too small for the valuations of this rounding (the exact form is to be used)"
  let s : Int := if x.A > 0 then 1 else -1
  let ρ := x.ρ.natAbs
  let k2 := val 2 ρ
  let k5 := val 5 ρ
  let f := F.num.natAbs
  let h := F.den
  let nu2 : Int := (k2 : Int) + val 2 f - val 2 h + g
  let nu5 : Int := (k5 : Int) + val 5 f - val 5 h + g
  -- the unit parts of k: k/2^k2 mod 2^64 from k mod 2^(64 + k2)
  let ku2 := x.modN (2 ^ (64 + k2)) / 2 ^ k2
  let ku5 := x.modN (5 ^ (28 + k5)) / 5 ^ k5
  let f2 := f / 2 ^ val 2 f
  let h2 := h / 2 ^ val 2 h
  let f5 := f / 5 ^ val 5 f
  let h5 := h / 5 ^ val 5 h
  let p5 : Option Nat := if g ≥ 0 then some (powMod 5 g.toNat mod2) else invMod (powMod 5 g.natAbs mod2) mod2
  let p2 : Option Nat := if g ≥ 0 then some (powMod 2 g.toNat mod5) else invMod (powMod 2 g.natAbs mod5) mod5
  -- the unit part of v at 2: (k/2^k2)·(f/2^·)·5^g·... over (h/2^·), and the 5s of f and h go with 5^g
  let u2 := (p5.bind fun t => signedMod 1 (ku2 * f2 % mod2 * t) h2 mod2).getD 0
  let u5 := (p2.bind fun t => signedMod 1 (ku5 * f5 % mod5 * t) h5 mod5).getD 0
  let (order, lead) ← x.orderLeading F g
  -- lowest terms: v = s·U·2^ν₂·5^ν₅, U = K'f'/h' with the 2s and 5s removed and gcd(K'f', h') from K' mod h'
  let f' := f / (2 ^ val 2 f * 5 ^ val 5 f)
  let h' := h / (2 ^ val 2 h * 5 ^ val 5 h)
  let kh := x.modN (h' * 2 ^ k2 * 5 ^ k5) / (2 ^ k2 * 5 ^ k5) -- K' mod h' (K' = |k| / 2^k2 5^k5, sign aside)
  let c := Nat.gcd (kh * f' % h') h'
  let uden := h' / c
  let x2 : Nat := (-nu2).toNat
  let x5 : Nat := (-nu5).toNat
  -- d = uden · 2^x2 · 5^x5 = uden · 10^min · (2 or 5)^|x2 − x5|
  let m := min x2 x5
  let dsmall := uden * 2 ^ (x2 - m) * 5 ^ (x5 - m)
  let lenD := (digits dsmall - 1) + m
  -- n = |v|·d = |k|·F·10^g·d: the order of a value of the same form
  let (lenN, _) ← x.orderLeading (F * (dsmall : Rat)) (g + m)
  -- v mod p in ℙ¹(𝔽_p): defined when ν_p(k·f) ≥ ν_p(h); the p in h may cancel against k, read from k mod p^(j+1)
  let res := primes.map fun p =>
    let j := val p h
    let pj := p ^ j
    let km := x.modN (p ^ (j + 1))
    let kf := km * f % (p ^ (j + 1))
    (p, if kf % pj != 0 then none else
      (pow10Mod g p).bind fun t => signedMod 1 (kf / pj % p * t) (h / pj) p)
  let out : Probes := { sign := s, order, leading := lead, nu2, nu5, unit2 := u2, unit5 := u5, lengthNum := lenN.toNat, lengthDen := lenD, residues := res }
  return out

/-! ## The published primes of a case: deterministic from its `about`, never tested by a runner -/

/-- FNV-1a, 64 bits, over the UTF-8 bytes, its offset basis salted. -/
def fnv (t : String) (salt : Nat) : Nat :=
  t.toUTF8.foldl (fun h b => ((h ^^^ b.toNat) * 1099511628211) % 2 ^ 64) ((14695981039346656037 + salt) % 2 ^ 64)

/-- Miller–Rabin to one base, `n` odd and > 3. -/
def strongProbable (n a : Nat) : Bool := Id.run do
  let mut d := n - 1
  let mut r := 0
  while d % 2 == 0 do
    d := d / 2
    r := r + 1
  let mut x := powMod a d n
  if x == 1 || x == n - 1 then return true
  for _ in [1:r] do
    x := x * x % n
    if x == n - 1 then return true
  return false

/-- Prime to the first 32 primes as bases: a composite passes with probability below 4^-32. -/
def isPrime (n : Nat) : Bool :=
  let bases := [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97, 101,
    103, 107, 109, 113, 127, 131]
  if n < 2 then false
  else if bases.contains n then true
  else if bases.any (n % · == 0) then false
  else bases.all (strongProbable n)

/-- The first prime at or above `n` (prime gaps near 2^127 are a few hundred: the fuel is never reached). -/
def nextPrime (n : Nat) : Nat := Id.run do
  let mut m := n
  for _ in [0:100000] do
    if isPrime m && m != 2 ^ 127 - 1 then return m
    m := m + 1
  return m

/-- The two primes of a case: in [2^126, 2^127), from the hash of its `about`; the Mersenne prime 2^127 − 1 excluded. -/
def primesFor (about : String) : List Nat :=
  [1, 2].map fun i => nextPrime ((fnv about (2 * i) * 2 ^ 64 + fnv about (2 * i + 1)) % 2 ^ 126 + 2 ^ 126)

/-- The rounding computed exactly, where it is small enough (the agreement check). -/
def roundingRat (x : Rounding) (F : Rat) (g : Int) : Rat :=
  let N : Int := x.A * (10 ^ x.T : Nat)
  let k : Int := (N - x.ρ) / (x.B : Int)
  (k : Rat) * F * (if g ≥ 0 then ((10 ^ g.toNat : Nat) : Rat) else 1 / ((10 ^ g.natAbs : Nat) : Rat))

end Spec.Probes
