#' Divisors and multiples
#'
#' The greatest common divisor, the least common multiple, and the divisors of a
#' number.
#'
#' The arguments are integers, and can be anything that GP's functions take:
#' `pari_gcd()` and `pari_lcm()` work on fractions and polynomials too.
#'
#' `pari_divisors()` factors `x` first. `pari_numdiv()` and `pari_sigma()` also do,
#' and the time that takes grows fast with the size of the prime factors.
#'
#' @inheritSection pari_isprime Arguments
#' @param x,y Numbers, handles or text. Without `y`, `x` is a vector, and the
#'   result is for all of its entries.
#' @param flag With 1, `pari_divisors()` gives each divisor together with its
#'   factorisation.
#' @param k The power: `pari_sigma()` adds the `k`-th powers of the divisors.
#' @return A handle of class `zupari_gen`. `pari_divisors()` gives a row vector
#'   in increasing order.
#' @seealso [pari_factor()], and [pari_call()] for all other functions.
#' @name pari_gcd
#' @examples
#' pari_gcd(12, 18)
#' pari_lcm(12, 18)
#' pari_gcd("x^2 - 1", "x^3 - 1")
#' pari_gcd(c(12, 18, 27))
#'
#' pari_divisors(28)
#' pari_numdiv(28)
#' pari_sigma(28)
#' pari_sigma(28, k = 2)
NULL

#' @rdname pari_gcd
#' @export
pari_gcd <- function(x, y = NULL) {
  call_pari("gcd", list(x, y), sys.call())
}

#' @rdname pari_gcd
#' @export
pari_lcm <- function(x, y = NULL) {
  call_pari("lcm", list(x, y), sys.call())
}

#' @rdname pari_gcd
#' @export
pari_divisors <- function(x, flag = 0) {
  call_pari("divisors", list(x, flag), sys.call())
}

#' @rdname pari_gcd
#' @export
pari_numdiv <- function(x) {
  call_pari("numdiv", list(x), sys.call())
}

#' @rdname pari_gcd
#' @export
pari_sigma <- function(x, k = 1) {
  call_pari("sigma", list(x, k), sys.call())
}

#' Factor a number or a polynomial
#'
#' The prime factors of an integer or a fraction, or the irreducible factors of a
#' polynomial.
#'
#' The factors of an integer are prime. PARI's tests for this are fast and have no
#' known exception. `pari_isprime()` proves that a factor is a prime.
#'
#' With a whole number `domain`, only primes below it are looked for, so what is
#' left over at the end may not be a prime. For a polynomial, `domain` says which
#' coefficients to factor over: `"Mod(1, 5)"` is the field of five elements, and
#' `"I"` the Gaussian rationals.
#'
#' @inheritSection pari_isprime Arguments
#' @param x A number or a polynomial: a number, a handle or text.
#' @param domain Where to factor, or a limit for the primes. By default the factors
#'   are complete, over the field that the coefficients of `x` belong to.
#' @return A handle of class `zupari_gen`: a matrix with the factors in the first
#'   column and their exponents in the second. [as.list()][as.list.zupari_gen]
#'   splits it into the two columns. A negative number has the factor -1.
#' @seealso [pari_isprime()], [pari_divisors()]
#' @export
#' @examples
#' pari_factor(360)
#' pari_factor("2^128 + 1")
#' pari_factor("x^4 - 1")
#' pari_factor("x^4 - 1", "Mod(1, 5)")
#'
#' # The primes and their exponents
#' parts <- as.list(pari_factor(360))
#' as.integer(parts[[1]])
#' as.integer(parts[[2]])
pari_factor <- function(x, domain = NULL) {
  call_pari("factor", list(x, domain), sys.call())
}

#' Prime numbers
#'
#' Test whether a number is prime, find the next prime or the one before, and list
#' or count primes.
#'
#' `pari_isprime()` gives a proof. `pari_nextprime()` and `pari_precprime()` use a
#' faster test with no known exception. Use `pari_isprime()` on their result when you
#' need certainty.
#'
#' # Arguments
#' Each argument is a handle, an R number or text, and text is read as a GP
#' expression. R computes an argument before PARI sees it, and rounds: in R,
#' `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error. Give it as
#' text: `pari_isprime("2^127 - 1")`.
#'
#' The result is what [pari_call()] gives for the same function.
#'
#' @param x A number, a handle or text. `pari_isprime()` also takes a vector, and
#'   answers for each entry.
#' @param flag How to prove that `x` is prime: 0 lets PARI choose, 1 is the
#'   Pocklington-Lehmer test, 2 is APRCL and 3 is ECPP.
#' @param q With a whole number `q`, the next prime that is 1 modulo `q`. With
#'   text such as `"Mod(3, 10)"`, the next one in that class.
#' @param n How many primes: the first `n`. With a vector `c(a, b)`, all primes
#'   from `a` to `b`.
#' @return A handle of class `zupari_gen`. `pari_isprime()` gives 1 for a prime and
#'   0 for any other integer. `pari_precprime()` gives 0 when there is no prime.
#' @seealso [pari_factor()]
#' @export
#' @examples
#' pari_isprime("2^127 - 1")
#' pari_isprime(c(2, 91, 97))
#'
#' pari_nextprime(100)
#' pari_nextprime(100, "Mod(3, 10)")
#' pari_precprime("10^30")
#'
#' pari_primes(10)
#' pari_primes(c(100, 120))
#' pari_primepi(1000)
pari_isprime <- function(x, flag = 0) {
  call_pari("isprime", list(x, flag), sys.call())
}

#' @rdname pari_isprime
#' @export
pari_nextprime <- function(x, q = NULL) {
  call_pari("nextprime", list(x, q), sys.call())
}

#' @rdname pari_isprime
#' @export
pari_precprime <- function(x) {
  call_pari("precprime", list(x), sys.call())
}

#' @rdname pari_isprime
#' @export
pari_primes <- function(n) {
  call_pari("primes", list(n), sys.call())
}

#' @rdname pari_isprime
#' @export
pari_primepi <- function(x) {
  call_pari("primepi", list(x), sys.call())
}

#' Arithmetic modulo a number
#'
#' Euler's function, the Moebius function, and the order of an element modulo `n`.
#'
#' `pari_eulerphi()` counts the numbers from 1 to `x` that have no factor in common
#' with `x`. `pari_moebius()` is 0 when a square divides `x`, and otherwise 1 or -1,
#' for an even or an odd number of primes. Both factor `x`.
#'
#' `pari_znorder()` gives the smallest power of `x` that is 1.
#'
#' @inheritSection pari_isprime Arguments
#' @param x A number, a handle or text. For `pari_znorder()`, a residue class such
#'   as `"Mod(2, 101)"`.
#' @param order A multiple of the order, if you know one. It saves a
#'   factorisation.
#' @return A handle of class `zupari_gen`, whose value is an integer.
#' @export
#' @examples
#' pari_eulerphi(36)
#' pari_moebius(30)
#' pari_moebius(12)
#'
#' # 2 generates all residues modulo 101
#' pari_znorder("Mod(2, 101)")
pari_eulerphi <- function(x) {
  call_pari("eulerphi", list(x), sys.call())
}

#' @rdname pari_eulerphi
#' @export
pari_moebius <- function(x) {
  call_pari("moebius", list(x), sys.call())
}

#' @rdname pari_eulerphi
#' @export
pari_znorder <- function(x, order = NULL) {
  call_pari("znorder", list(x, order), sys.call())
}

#' Binomial coefficients, Fibonacci and Bernoulli numbers
#'
#' Exact values, of any size.
#'
#' @inheritSection pari_isprime Arguments
#' @param n A whole number, a handle or text. `pari_binomial()` also takes a
#'   fraction or a polynomial, as text.
#' @param k The lower index. Without it, the result is the vector of all binomial
#'   coefficients of `n`.
#' @return A handle of class `zupari_gen`. `pari_bernfrac()` gives a fraction, with
#'   -1/2 for `n = 1`.
#' @export
#' @examples
#' pari_binomial(100, 50)
#' pari_binomial(5)
#' pari_binomial("1/2", 3)
#' pari_fibonacci(100)
#' pari_bernfrac(12)
pari_binomial <- function(n, k = NULL) {
  call_pari("binomial", list(n, k), sys.call())
}

#' @rdname pari_binomial
#' @export
pari_fibonacci <- function(n) {
  call_pari("fibonacci", list(n), sys.call())
}

#' @rdname pari_binomial
#' @export
pari_bernfrac <- function(n) {
  call_pari("bernfrac", list(n), sys.call())
}

#' Riemann's zeta function
#'
#' The value is a real or complex number with the precision that [pari_options()]
#' sets.
#'
#' @inheritSection pari_isprime Arguments
#' @param s A number other than 1, a handle or text, such as `"1/2 + 14*I"` for a
#'   complex number.
#' @return A handle of class `zupari_gen`. For `s = 1`, where the function has a
#'   pole, an error of class `zupari_e_DOMAIN_error`.
#' @export
#' @examples
#' pari_zeta(2)
#' pari_zeta("1/2 + 14.134725*I")
pari_zeta <- function(s) {
  call_pari("zeta", list(s), sys.call())
}

#' Roots of a polynomial
#'
#' All complex roots of a polynomial in one variable, each as often as it is a
#' root.
#'
#' The roots are not exact: they have the precision that [pari_options()] sets.
#'
#' @inheritSection pari_isprime Arguments
#' @param x A polynomial: text such as `"x^3 - 2"`, or a handle.
#' @return A handle of class `zupari_gen`: a column vector. Real roots come first.
#' @seealso [pari_factor()] for exact factors.
#' @export
#' @examples
#' pari_polroots("x^3 - 2")
#'
#' old <- pari_options(precision = 19)
#' as.list(pari_polroots("x^2 - x - 1"))
#' do.call(pari_options, old)
pari_polroots <- function(x) {
  call_pari("polroots", list(x), sys.call())
}

#' A number field
#'
#' Prepares the number field that an irreducible polynomial defines, and computes its
#' class group and units.
#'
#' Read the parts with [pari_get()]: `"clgp"` is the class group, `"no"` its order,
#' `"disc"` the discriminant, `"zk"` an integral basis, `"fu"` the fundamental
#' units and `"reg"` the regulator. Other functions, such as
#' `pari_call("bnfisprincipal", field, ideal)`, take the field as an argument.
#'
#' The class group and the units rely on the generalised Riemann hypothesis, which
#' is not proven.
#' `pari_call("bnfcertify", field)` gives 1 when it has proven the result without it.
#'
#' @inheritSection pari_isprime Arguments
#' @param x An irreducible polynomial with integer coefficients and leading
#'   coefficient 1: text such as `"x^2 + 23"`, or a handle.
#' @param flag With 1, all data is kept in algebraic form. That takes longer, and
#'   functions that use the field later cannot fail for want of precision.
#' @param tech Technical settings as a vector, which PARI's manual describes.
#' @return A handle of class `zupari_gen`.
#' @seealso [pari_ellinit()] for elliptic curves.
#' @export
#' @examples
#' field <- pari_bnfinit("x^2 + 23")
#' pari_get(field, "no")
#' pari_get(field, "disc")
#' pari_get(field, "zk")
pari_bnfinit <- function(x, flag = 0, tech = NULL) {
  call_pari("bnfinit", list(x, flag, tech), sys.call())
}

#' An elliptic curve
#'
#' Prepares the elliptic curve with the given coefficients.
#'
#' The five coefficients `c(a1, a2, a3, a4, a6)` stand for the curve
#' y^2 + a1 x y + a3 y = x^3 + a2 x^2 + a4 x + a6. Two coefficients `c(a4, a6)`
#' are the short form, y^2 = x^3 + a4 x + a6.
#'
#' Read the parts with [pari_get()]: `"disc"` is the discriminant and `"j"` the
#' j-invariant. Other functions, such as `pari_call("ellap", curve, 7)`, take the
#' curve as an argument.
#'
#' The name of a curve, such as `'"11a1"'`, needs PARI's database of curves. zupari
#' does not have it, so that is an error.
#'
#' @inheritSection pari_isprime Arguments
#' @param x The coefficients: a vector of numbers, text such as
#'   `"[0, -1, 1, -10, -20]"`, or a handle.
#' @param domain Where the curve is defined. By default it follows from the
#'   coefficients. A prime `p` gives the curve modulo `p`.
#' @return A handle of class `zupari_gen`. It is an empty vector when the
#'   coefficients define no elliptic curve, because the discriminant is 0.
#' @seealso [pari_bnfinit()] for number fields.
#' @export
#' @examples
#' curve <- pari_ellinit(c(0, -1, 1, -10, -20))
#' pari_get(curve, "disc")
#' pari_get(curve, "j")
#' pari_call("ellap", curve, 7)
#' pari_call("elltors", curve)
pari_ellinit <- function(x, domain = NULL) {
  call_pari("ellinit", list(x, domain), sys.call())
}
