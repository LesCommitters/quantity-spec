/-!
# Exact reals for the oracle: rational bounds that narrow, and the field ℚ(π)

The oracle never approximates silently. A real that is not rational (π, a logarithm, a root) is known by rational
bounds at any precision, so its order with a rational is decided by narrowing them, and a rounding of it is decided
once the bounds fall on one side of every rounding boundary (an irrational is never on one). The field ℚ(π) is exact:
π is transcendental, so a rational function in π is zero only when its canonical form is.
-/

namespace Spec.Reals

/-- A closed interval with rational ends. -/
structure Iv where
  lo : Rat
  hi : Rat
deriving Inhabited

def Iv.of (x : Rat) : Iv := ⟨x, x⟩
def Iv.add (a b : Iv) : Iv := ⟨a.lo + b.lo, a.hi + b.hi⟩
def Iv.neg (a : Iv) : Iv := ⟨-a.hi, -a.lo⟩
def Iv.sub (a b : Iv) : Iv := a.add b.neg
def Iv.mul (a b : Iv) : Iv :=
  let ps := [a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi]
  ⟨ps.foldl min ps[0]!, ps.foldl max ps[0]!⟩
/-- The inverse, when the interval excludes zero (else unbounded: the caller narrows further). -/
def Iv.inv (a : Iv) : Option Iv := if a.lo > 0 || a.hi < 0 then some ⟨1 / a.hi, 1 / a.lo⟩ else none
def Iv.div (a b : Iv) : Option Iv := (b.inv).map a.mul

/-- A real: an exact rational when it is one, and bounds at each precision `k` (narrower as `k` grows,
of width about `10^-k`; `none` when bounds at this precision cannot be formed yet). -/
structure Real where
  exact : Option Rat
  bounds : Nat → Option Iv

def Real.ofRat (x : Rat) : Real := ⟨some x, fun _ => some (Iv.of x)⟩

def Real.lift2 (f : Rat → Rat → Option Rat) (g : Iv → Iv → Option Iv) (a b : Real) : Real :=
  ⟨(do f (← a.exact) (← b.exact)), fun k => do g (← a.bounds k) (← b.bounds k)⟩

def Real.add := Real.lift2 (fun x y => some (x + y)) (fun a b => some (a.add b))
def Real.sub := Real.lift2 (fun x y => some (x - y)) (fun a b => some (a.sub b))
/-- A product: exact when both are, and exactly zero when either is (0 × ln 10 = 0). -/
def Real.mul (a b : Real) : Real :=
  if a.exact == some 0 || b.exact == some 0 then Real.ofRat 0
  else Real.lift2 (fun x y => some (x * y)) (fun a b => some (a.mul b)) a b
def Real.div := Real.lift2 (fun x y => if y == 0 then none else some (x / y)) Iv.div

def pow10 (e : Int) : Rat :=
  if e ≥ 0 then (((10 : Int) ^ e.toNat : Int) : Rat) else 1 / (((10 : Int) ^ (-e).toNat : Int) : Rat)

def floorRat (x : Rat) : Int := x.num / (x.den : Int)

/-- `atan x` for `0 < x < 1`, an alternating series: the true value lies between two consecutive partial sums. -/
def atanIv (x : Rat) (terms : Nat) : Iv := Id.run do
  let mut s : Rat := 0
  let mut p : Rat := x
  let mut prev : Rat := 0
  for i in [0:terms + 1] do
    prev := s
    let t := p / ((2 * i + 1 : Nat) : Rat)
    s := if i % 2 == 0 then s + t else s - t
    p := p * x * x
  return ⟨min prev s, max prev s⟩

/-- π by Machin's formula, π = 16 atan(1/5) − 4 atan(1/239), bounds of width below `10^-k`. -/
def piIv (k : Nat) : Iv :=
  let n := k * 3 / 4 + 3
  let a := atanIv (1 / 5) n
  let b := atanIv (1 / 239) n
  ⟨16 * a.lo - 4 * b.hi, 16 * a.hi - 4 * b.lo⟩

def pi : Real := ⟨none, fun k => some (piIv k)⟩

/-- `atanh y` for `|y| ≤ 1/3`: the partial sum and a geometric bound of the tail, of the sign of `y`. -/
def atanhIv (y : Rat) (terms : Nat) : Iv := Id.run do
  let mut s : Rat := 0
  let mut p : Rat := y
  for i in [0:terms] do
    s := s + p / ((2 * i + 1 : Nat) : Rat)
    p := p * y * y
  let ay := if y < 0 then -y else y
  let tail := (if p < 0 then -p else p) / (((2 * terms + 1 : Nat) : Rat) * (1 - ay * ay))
  return if y ≥ 0 then ⟨s, s + tail⟩ else ⟨s - tail, s⟩

/-- `ln x` for a rational `x > 0`: `x = 2^j m` with `m` in `[1, 2)`, `ln x = j ln 2 + 2 atanh((m−1)/(m+1))`. -/
def lnIv (x : Rat) (k : Nat) : Iv := Id.run do
  let mut j : Int := (x.num.natAbs.log2 : Int) - (x.den.log2 : Int)
  let mut m : Rat := x * (if j ≥ 0 then 1 / ((2 ^ j.toNat : Nat) : Rat) else ((2 ^ (-j).toNat : Nat) : Rat))
  while m ≥ 2 do m := m / 2; j := j + 1
  while m < 1 do m := m * 2; j := j - 1
  let n := k * 3 / 4 + 4 + (j.natAbs.log2)
  let l2 := (atanhIv (1 / 3) n)
  let r := atanhIv ((m - 1) / (m + 1)) n
  let jl := if j ≥ 0 then Iv.mk (2 * j * l2.lo) (2 * j * l2.hi) else Iv.mk (2 * j * l2.hi) (2 * j * l2.lo)
  return jl.add ⟨2 * r.lo, 2 * r.hi⟩

/-- `ln x`: exact only at 1 (Lindemann: `ln x` of a rational `x ≠ 1` is irrational). -/
def ln (x : Rat) : Real := ⟨if x == 1 then some 0 else none, fun k => some (lnIv x k)⟩

/-- The integer `k` with `10^k = x`, if any. -/
def log10Exact (x : Rat) : Option Int :=
  if x ≤ 0 then none
  else if x.den == 1 then
    let s := toString x.num
    if s.startsWith "1" && (s.drop 1).all (· == '0') then some (s.length - 1) else none
  else if x.num == 1 then
    let s := toString x.den
    if s.startsWith "1" && (s.drop 1).all (· == '0') then some (-((s.length - 1 : Nat) : Int)) else none
  else none

/-- `lg x`: exact when `x` is a power of ten (else irrational: `x^q = 10^p` has no other rational solution). -/
def lg (x : Rat) : Real :=
  ⟨(log10Exact x).map (fun (k : Int) => (k : Rat)),
   fun k => (Iv.div (lnIv x (k + 2)) (lnIv 10 (k + 2)))⟩

/-- `⌊a^(1/n)⌋` for a natural `a`, by bisection. -/
def nrootFloor (a n : Nat) : Nat := Id.run do
  if a < 2 || n == 1 then return a
  let mut lo := 0
  let mut hi := 2 ^ (a.log2 / n + 1)
  -- invariant: lo^n ≤ a < hi^n
  for _ in [0:a.log2 + 2] do
    if lo + 1 ≥ hi then break
    let m := (lo + hi) / 2
    if m ^ n ≤ a then lo := m else hi := m
  return lo

/-- The `n`-th root of a rational `x ≥ 0` when it is rational. -/
def rootExact (x : Rat) (n : Nat) : Option Rat :=
  let p := nrootFloor x.num.natAbs n
  let q := nrootFloor x.den n
  if x ≥ 0 && p ^ n == x.num.natAbs && q ^ n == x.den then some ((p : Rat) / (q : Rat)) else none

/-- The `n`-th root of a rational `x ≥ 0`, exact when rational, else bounds. -/
def root (x : Rat) (n : Nat) : Real :=
  ⟨rootExact x n, fun k =>
    let s : Nat := 10 ^ (k + 1)
    let a := (x * ((s ^ n : Nat) : Rat))
    let f := nrootFloor (floorRat a).toNat n
    some ⟨(f : Rat) / (s : Rat), ((f + 1 : Nat) : Rat) / (s : Rat)⟩⟩

/-- `10^q` for a rational `q`: `(10^p)^(1/d)`, `q = p/d`. -/
def tenTo (q : Rat) : Real := root (pow10 q.num) q.den

/-- The precisions tried before a decision is called undecided (a value too close to tell within 10^-400). -/
def precisions : List Nat := [10, 20, 40, 80, 160, 400]

/-- The sign of a real known not to be zero unless exact. -/
def sign (r : Real) : Except String Int := do
  if let some x := r.exact then return (if x > 0 then 1 else if x < 0 then -1 else 0)
  for k in precisions do
    if let some b := r.bounds k then
      if b.lo > 0 then return 1
      if b.hi < 0 then return -1
  throw "undecided: the value is within 10^-400 of zero"

/-- `r × 10^s` rounded to an integer by a mode: exact when `r` is rational, else once its bounds fall within one
half-unit cell (an irrational real is never on a rounding boundary). -/
def round (r : Real) (s : Nat) (roundMode : Rat → String → Int) (mode : String) : Except String Int := do
  let sc := pow10 s
  if let some x := r.exact then return roundMode (x * sc) mode
  for k in precisions do
    if let some b := r.bounds (k + s) then
      let lo := b.lo * sc
      let hi := b.hi * sc
      if floorRat (2 * lo) == floorRat (2 * hi) then return roundMode ((lo + hi) / 2) mode
  throw "undecided: the value is within 10^-400 of a rounding boundary"

/-! ## ℚ(π): rational functions in π, canonical -/

/-- A polynomial in π: coefficients from the constant term up, no trailing zeros. -/
abbrev Poly := List Rat

def Poly.trim (p : Poly) : Poly := (p.reverse.dropWhile (· == 0)).reverse
def Poly.add (a b : Poly) : Poly :=
  Poly.trim ((List.range (max a.length b.length)).map fun i => a.getD i 0 + b.getD i 0)
def Poly.scale (c : Rat) (a : Poly) : Poly := Poly.trim (a.map (c * ·))
def Poly.neg (a : Poly) : Poly := a.map (- ·)
def Poly.mul (a b : Poly) : Poly :=
  if a.isEmpty || b.isEmpty then [] else
  Poly.trim ((List.range (a.length + b.length - 1)).map fun k =>
    (List.range (k + 1)).foldl (fun s i => s + a.getD i 0 * b.getD (k - i) 0) 0)
def Poly.lead (a : Poly) : Rat := a.getLastD 0

/-- Division with remainder over ℚ. -/
def Poly.divMod (a b : Poly) : Poly × Poly := Id.run do
  let mut q : Poly := []
  let mut r := a
  for _ in [0:a.length + 1] do
    if r.length < b.length || r.isEmpty then break
    let shift := r.length - b.length
    let c := r.lead / b.lead
    let t : Poly := List.replicate shift 0 ++ [c]
    q := q.add t
    r := r.add (Poly.neg (t.mul b))
  return (q, r)

def Poly.gcd (a b : Poly) : Poly := Id.run do
  let mut x := a
  let mut y := b
  for _ in [0:a.length + b.length + 2] do
    if y.isEmpty then break
    let r := (x.divMod y).2
    x := y
    y := r
  return if x.isEmpty then [1] else x.scale (1 / x.lead)

/-- A value of ℚ(π): `num / den`, coprime, `den` monic. -/
structure Sym where
  num : Poly
  den : Poly
deriving BEq, Inhabited

def Sym.norm (n d : Poly) : Sym :=
  let n := n.trim
  let d := d.trim
  if n.isEmpty then ⟨[], [1]⟩ else
  let g := Poly.gcd n d
  let n := (n.divMod g).1
  let d := (d.divMod g).1
  let c := 1 / d.lead
  ⟨n.scale c, d.scale c⟩

def Sym.ofRat (x : Rat) : Sym := Sym.norm [x] [1]
def Sym.pi : Sym := ⟨[0, 1], [1]⟩
def Sym.add (a b : Sym) : Sym := Sym.norm ((a.num.mul b.den).add (b.num.mul a.den)) (a.den.mul b.den)
def Sym.neg (a : Sym) : Sym := ⟨a.num.neg, a.den⟩
def Sym.sub (a b : Sym) : Sym := a.add b.neg
def Sym.mul (a b : Sym) : Sym := Sym.norm (a.num.mul b.num) (a.den.mul b.den)
def Sym.inv (a : Sym) : Option Sym := if a.num.isEmpty then none else some (Sym.norm a.den a.num)
def Sym.div (a b : Sym) : Option Sym := (b.inv).map a.mul
def Sym.isZero (a : Sym) : Bool := a.num.isEmpty
def Sym.rat? (a : Sym) : Option Rat :=
  if a.den == [1] && a.num.length ≤ 1 then some (a.num.getD 0 0) else none

def Poly.evalIv (p : Poly) (x : Iv) : Iv := p.reverse.foldl (fun acc c => (acc.mul x).add (Iv.of c)) (Iv.of 0)

def Sym.real (a : Sym) : Real :=
  ⟨a.rat?, fun k => let p := piIv (k + 4); Iv.div (a.num.evalIv p) (a.den.evalIv p)⟩

def ratText (v : Rat) : String := if v.den == 1 then toString v.num else s!"{v.num}/{v.den}"

/-- Terms `c·π^e` by decreasing `e`: `1/180·π + 1`, `π`, `-π^2`, `180·π^-1`. -/
def termsText (ts : List (Rat × Int)) : String := Id.run do
  let mut out := ""
  for (c, e) in ts do
    let neg := c < 0
    let a := if neg then -c else c
    let body := if e == 0 then ratText a
      else (if a == 1 then "" else ratText a ++ "·") ++ (if e == 1 then "π" else s!"π^{e}")
    out := if out.isEmpty then (if neg then "-" else "") ++ body else out ++ (if neg then " - " else " + ") ++ body
  return if out.isEmpty then "0" else out

def Poly.terms (p : Poly) (shift : Int := 0) : List (Rat × Int) :=
  ((List.range p.length).reverse.filterMap fun (i : Nat) =>
    let c := p.getD i 0
    if c == 0 then none else some (c, (i : Int) - shift))

/-- The canonical text: a Laurent polynomial when the denominator is a power of π, else `numerator/(denominator)`,
each in terms, parenthesized when it has more than one. -/
def Sym.text (a : Sym) : String :=
  let m := a.den.length - 1
  if a.den == List.replicate m 0 ++ [1] then termsText (a.num.terms m)
  else
    let wrap (p : Poly) := let t := termsText p.terms; if p.terms.length > 1 then s!"({t})" else t
    s!"{wrap a.num}/{wrap a.den}"

/-- One term: a rational, `π`, `c·π`, `c·π^e`, `π/q`, `-…`. -/
def termOf (t : String) (parseRat : String → Option Rat) : Option Sym := do
  let t := t.trimAscii.toString
  if !t.contains 'π' then return Sym.ofRat (← parseRat t)
  let (neg, t) := if t.startsWith "-" then (true, (t.drop 1).toString) else (false, t)
  let (c, rest) ← match t.splitOn "·" with
    | [c, r] => pure (← parseRat c, r)
    | [r] => pure (1, r)
    | _ => none
  let (powPart, q) ← match rest.splitOn "/" with
    | [p, q] => pure (p, ← parseRat q)
    | [p] => pure (p, 1)
    | _ => none
  let e : Int ← match powPart.splitOn "^" with
    | ["π", e] => e.toInt?
    | ["π"] => pure 1
    | _ => none
  let base : Sym := if e ≥ 0 then ⟨List.replicate e.toNat 0 ++ [1], [1]⟩ else ⟨[1], List.replicate e.natAbs 0 ++ [1]⟩
  let s := (Sym.ofRat (c / q)).mul base
  return if neg then s.neg else s

/-- A sum of terms separated by ` + ` and ` - `. -/
def sumOf (t : String) (parseRat : String → Option Rat) : Option Sym := do
  let t := t.trimAscii.toString
  let t := if t.startsWith "(" && t.endsWith ")" then ((t.drop 1).dropEnd 1).toString else t
  let parts := (t.splitOn " + ").map (fun p => p.splitOn " - ")
  let mut acc := Sym.ofRat 0
  for ps in parts do
    let mut first := true
    for p in ps do
      let s ← termOf p parseRat
      acc := if first then acc.add s else acc.sub s
      first := false
  return acc

/-- The canonical text read back, and the inputs written like it (`π`, `π/2`, `1/180·π + 1`). -/
def Sym.parse (t : String) (parseRat : String → Option Rat) : Option Sym := do
  match t.splitOn "/(" with
  | [n, d] => (← sumOf n parseRat).div (← sumOf ("(" ++ d) parseRat)
  | _ => sumOf t parseRat

end Spec.Reals
