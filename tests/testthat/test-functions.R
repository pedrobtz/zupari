# Two oracles for each named function: the same call written as GP text, and a
# published value. The sources are:
#   OEIS: The On-Line Encyclopedia of Integer Sequences, https://oeis.org/
#   AS: Abramowitz and Stegun, Handbook of Mathematical Functions
#   PARI: the examples in PARI's own User's Guide, usersch3.tex of 2.19.1
#   ecdata: J. E. Cremona's tables of elliptic curves, Artistic License 2.0,
#     https://github.com/JohnCremona/ecdata at commit 6fedd3ab, files allbsd and
#     aplist for conductors below 10000, read on 2027-01-01

test_that("pari_gcd() and pari_lcm()", {
  # Euclid's algorithm in Knuth, The Art of Computer Programming 2, 4.5.2
  expect_gp(pari_gcd(40902, 24140), "34")
  expect_gp(pari_lcm(4, 6), "12")
  expect_gp(pari_gcd(12, 18), "gcd(12, 18)")
  expect_gp(pari_gcd("x^2 - 1", "x^3 - 1"), "gcd(x^2 - 1, x^3 - 1)")
  expect_gp(pari_lcm("1/2", "1/3"), "lcm(1/2, 1/3)")
  expect_gp(pari_gcd(c(12, 18, 27)), "gcd([12, 18, 27])")
  expect_gp(pari_lcm(1:10), "2520") # OEIS A003418(10)
})

test_that("pari_divisors(), pari_numdiv() and pari_sigma()", {
  # 28 and 8128 are perfect numbers: OEIS A000396
  expect_gp(pari_sigma(28), "56")
  expect_gp(pari_sigma(8128), "2 * 8128")
  expect_gp(pari_divisors(12), "[1, 2, 3, 4, 6, 12]") # PARI
  expect_gp(pari_numdiv(5040), "60") # OEIS A000005, highly composite numbers
  expect_gp(pari_sigma(10, k = 2), "130") # OEIS A001157(10)
  expect_gp(pari_divisors(12, flag = 1), "divisors(12, 1)")
  expect_gp(pari_divisors("x^4 + 2*x^3 + x^2"), "divisors(x^4 + 2*x^3 + x^2)")
  expect_gp(pari_numdiv("2^64 + 1"), "numdiv(2^64 + 1)")
  expect_gp(pari_sigma("2^64 + 1", -1), "sigma(2^64 + 1, -1)")
})

test_that("pari_factor()", {
  # the seventh Fermat number: Morrison and Brillhart (1975)
  expect_gp(
    pari_factor("2^128 + 1"),
    "[59649589127497217, 1; 5704689200685129054721, 1]"
  )
  expect_gp(pari_factor("-7/106"), "[-1, 1; 2, -1; 7, 1; 53, -1]") # PARI
  expect_gp(pari_factor(360), "factor(360)")
  expect_gp(pari_factor("x^4 - 1", "Mod(1, 5)"), "factor(x^4 - 1, Mod(1, 5))")
  expect_gp(pari_factor("x^2 + 1", "I"), "factor(x^2 + 1, I)")
  expect_gp(pari_factor("1009 * 1013", 100), "Mat([1009 * 1013, 1])")
})

test_that("pari_isprime() and the functions that find primes", {
  # the exponents of Mersenne primes, OEIS A000043, and one that is not
  for (p in c(61, 89, 107, 127)) {
    expect_gp(pari_isprime(sprintf("2^%d - 1", p)), "1")
  }
  expect_gp(pari_isprime("2^67 - 1"), "0") # Cole (1903)
  for (flag in 0:3) {
    expect_gp(pari_isprime("2^89 - 1", flag), "1")
  }
  expect_gp(pari_isprime(c(2, 91, 97)), "isprime([2, 91, 97])")
  expect_gp(pari_nextprime("10^9"), "1000000007") # OEIS A033873
  expect_gp(pari_nextprime(2, "Mod(4, 7)"), "11") # PARI
  expect_gp(pari_nextprime(90, 25), "101") # PARI
  expect_gp(pari_nextprime(7), "nextprime(7)")
  expect_gp(pari_precprime(100), "97") # OEIS A007917
  expect_gp(pari_precprime(1), "0")
  expect_gp(pari_precprime("10^30"), "precprime(10^30)")
  expect_gp(pari_primes(10), "[2, 3, 5, 7, 11, 13, 17, 19, 23, 29]") # A000040
  expect_gp(pari_primes(c(100, 120)), "primes([100, 120])")
  expect_gp(pari_primepi(1e6), "78498") # OEIS A006880(6)
  expect_gp(pari_primepi("10^5 + 1/2"), "primepi(10^5 + 1/2)")
})

test_that("a large double is refused where the text is right", {
  for (f in list(pari_isprime, pari_factor, pari_nextprime, pari_eulerphi)) {
    e <- expect_error(f(2^127 - 1), class = "zupari_argument_error")
    expect_match(conditionMessage(e), "as text", fixed = TRUE)
  }
  expect_gp(pari_isprime("2^127 - 1"), "1")
})

test_that("pari_eulerphi(), pari_moebius() and pari_znorder()", {
  expect_gp(pari_eulerphi(40), "16") # PARI
  expect_gp(pari_eulerphi("10^20"), "4 * 10^19")
  expect_gp(pari_eulerphi(0), "eulerphi(0)")
  # OEIS A008683
  expect_gp(pari_moebius(30), "-1")
  expect_gp(pari_moebius(12), "0")
  expect_gp(pari_moebius("2^64 + 1"), "moebius(2^64 + 1)")
  # PARI
  expect_gp(pari_znorder("Mod(3, 101)"), "100")
  expect_gp(pari_znorder("Mod(5, 101)"), "25")
  expect_gp(pari_znorder("Mod(3, 101)", "[100, factor(100)]"), "100")
  expect_gp(pari_znorder("Mod(2, 2^61 - 1)"), "znorder(Mod(2, 2^61 - 1))")
})

test_that("pari_binomial(), pari_fibonacci() and pari_bernfrac()", {
  expect_gp(pari_binomial(100, 50), "100891344545564193334812497256") # A000984(50)
  expect_gp(pari_binomial(5), "[1, 5, 10, 10, 5, 1]") # OEIS A007318
  expect_gp(pari_binomial("x", 2), "1/2*x^2 - 1/2*x") # PARI
  expect_gp(pari_binomial(-3, 2), "binomial(-3, 2)")
  expect_gp(pari_fibonacci(100), "354224848179261915075") # OEIS A000045(100)
  expect_gp(pari_fibonacci(-7), "fibonacci(-7)")
  # AS, table 23.2
  expect_gp(pari_bernfrac(1), "-1/2")
  expect_gp(pari_bernfrac(12), "-691/2730")
  expect_gp(pari_bernfrac(30), "8615841276005/14322")
  expect_gp(pari_bernfrac(60), "bernfrac(60)")
})

test_that("pari_zeta()", {
  # AS, table 23.3, to 20 places, and zeta(3) from OEIS A002117
  expect_near <- function(x, value, places) {
    expect_true(abs(x - value) < sprintf("10^-%d", places))
  }
  expect_near(pari_zeta(2), "1.64493406684822643647", 20)
  expect_near(pari_zeta(3), "1.20205690315959428539973816151144999076", 37)
  expect_gp(pari_zeta(-1), "zeta(-1)")
  expect_gp(pari_zeta("1/2 + 14*I"), "zeta(1/2 + 14*I)")
  # the first zero: OEIS A058303
  zero <- pari_zeta("1/2 + 14.13472514173469379045725198356247027078*I")
  expect_true(pari_call("abs", zero) < "10^-35")
  expect_error(pari_zeta(1), class = "zupari_e_DOMAIN_error")
  local_pari_options(precision = 100)
  expect_gp(pari_zeta(5), "zeta(5)")
})

test_that("pari_polroots()", {
  # the cube root of two: OEIS A002580; the golden ratio: OEIS A001622
  root <- as.list(pari_polroots("x^3 - 2"))
  expect_length(root, 3)
  expect_true(
    pari_call("abs", root[[1]] - "1.25992104989487316476721060727822835") <
      "10^-34"
  )
  root <- as.list(pari_polroots("x^2 - x - 1"))
  expect_true(
    pari_call("abs", root[[2]] - "1.61803398874989484820458683436563811") <
      "10^-34"
  )
  expect_gp(pari_polroots("x^5 - x + 1"), "polroots(x^5 - x + 1)")
  local_pari_options(precision = 57)
  expect_gp(pari_polroots(pari("x^3 - 2")), "polroots(x^3 - 2)")
})

test_that("pari_bnfinit()", {
  # the class number of Q(sqrt(-163)) is 1, and of Q(sqrt(-23)) 3: OEIS A014599
  # and A006203. Of Q(sqrt(-21)) it is 4: OEIS A000924
  expect_gp(pari_get(pari_bnfinit("x^2 + 163"), "no"), "1")
  expect_gp(pari_get(pari_bnfinit("x^2 + 23"), "no"), "3")
  expect_gp(pari_get(pari_bnfinit("x^2 + 21"), "no"), "4")
  # the fundamental unit of Q(sqrt(5)) is the golden ratio, and the regulator its
  # logarithm: OEIS A002390
  expect_agrees(
    pari_get(pari_bnfinit("x^2 - 5"), "reg"),
    "0.4812118250596034474977589134243684231",
    "Q(sqrt(5))"
  )
  for (flag in 0:1) {
    pari("setrand(1)")
    field <- as.character(pari_bnfinit("x^3 - 2", flag))
    pari("setrand(1)")
    expect_identical(field, gp(sprintf("bnfinit(x^3 - 2, %d)", flag)))
  }
  pari("setrand(1)")
  field <- as.character(pari_bnfinit("x^2 + 23", tech = "[0.3]"))
  pari("setrand(1)")
  expect_identical(field, gp("bnfinit(x^2 + 23, , [0.3])"))
  expect_error(pari_bnfinit("x^2 - 1"), class = "zupari_error")
})

test_that("pari_ellinit()", {
  # the discriminant and j by their definition, in R's own arithmetic
  a <- c(0, -1, 1, -10, -20)
  b2 <- a[1]^2 + 4 * a[2]
  b4 <- 2 * a[4] + a[1] * a[3]
  b6 <- a[3]^2 + 4 * a[5]
  b8 <- a[1]^2 *
    a[5] +
    4 * a[2] * a[5] -
    a[1] * a[3] * a[4] +
    a[2] * a[3]^2 -
    a[4]^2
  disc <- -b2^2 * b8 - 8 * b4^3 - 27 * b6^2 + 9 * b2 * b4 * b6
  curve <- pari_ellinit(a)
  expect_gp(pari_get(curve, "disc"), sprintf("%.0f", disc))
  expect_gp(
    pari_get(curve, "j"),
    sprintf("%.0f / %.0f", (b2^2 - 24 * b4)^3, disc)
  )
  expect_gp(curve, "ellinit([0, -1, 1, -10, -20])")
  expect_gp(pari_ellinit(c(1, 2), 7), "ellinit([1, 2], 7)")
  expect_gp(
    pari_ellinit("[1, 2]", domain = "Mod(1, 7)"),
    "ellinit([1, 2], Mod(1, 7))"
  )
  # not a curve
  expect_gp(pari_ellinit(c(0, 0)), "[]")
  # needs PARI's database of curves, which is not there
  expect_error(pari_ellinit('"11a1"'), class = "zupari_error")
})

test_that("elliptic curves have the invariants of Cremona's tables", {
  # ecdata: 11a1, 37a1 and 389a1, of rank 0, 1 and 2
  curves <- list(
    list(
      "[0,-1,1,-10,-20]",
      "11",
      0L,
      "5",
      "1.26920930427955",
      "0.253841860855911"
    ),
    list(
      "[0,0,1,-1,0]",
      "37",
      1L,
      "1",
      "5.98691729246392",
      "0.305999773834052"
    ),
    list(
      "[0,1,1,-2,0]",
      "389",
      2L,
      "1",
      "4.98042512171011",
      "0.759316500288427"
    )
  )
  for (row in curves) {
    names(row) <- c("curve", "conductor", "rank", "torsion", "period", "value")
    curve <- pari_ellinit(row$curve)
    expect_gp(as.list(pari_call("ellglobalred", curve))[[1]], row$conductor)
    expect_gp(as.list(pari_call("elltors", curve))[[1]], row$torsion)
    # the order of the zero at 1, and L^(r)(E, 1) / r!
    found <- as.list(pari_call("ellanalyticrank", curve))
    expect_gp(found[[1]], as.character(row$rank))
    value <- found[[2]] / pari_call("factorial", row$rank)
    expect_agrees(value, row$value, row$curve)
    # the real period, for one or two real components
    omega <- as.list(pari_get(curve, "omega"))[[1]]
    parts <- if (pari_get(curve, "disc") > 0) 2 else 1
    expect_agrees(omega * parts, row$period, row$curve)
  }
  # the traces of Frobenius of 389a1, at the primes below 30
  ap <- c("-2", "-2", "-3", "-5", "-4", "-3", "-6", "5", "-4", "-6")
  ours <- vapply(
    as.list(pari_primes(10)),
    function(p) as.character(pari_call("ellap", "ellinit([0,1,1,-2,0])", p)),
    ""
  )
  expect_identical(ours, ap)
})

test_that("each named function has the name and the arguments of GP", {
  named <- c(
    "gcd",
    "lcm",
    "factor",
    "divisors",
    "isprime",
    "nextprime",
    "precprime",
    "primes",
    "primepi",
    "eulerphi",
    "moebius",
    "numdiv",
    "sigma",
    "znorder",
    "binomial",
    "fibonacci",
    "bernfrac",
    "zeta",
    "polroots",
    "bnfinit",
    "ellinit"
  )
  table <- gp_functions()
  for (name in named) {
    f <- getExportedValue("zupari", paste0("pari_", name))
    # as many as PARI's table has codes of an argument
    code <- table$signature[table$name == name]
    code <- gsub("^[vilum]|p$", "", gsub("D[^,]*,([A-Z]),|DG", "G", code))
    expect_length(formals(f), nchar(code))
    # an error shows the call that the user wrote
    e <- expect_error(f(TRUE), class = "zupari_argument_error")
    expect_identical(conditionCall(e), quote(f(TRUE)))
  }
})
