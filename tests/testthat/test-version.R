# The version is asked of the running library, so these tests start PARI.

test_that("the library is the version the package says it bundles", {
  copyrights <- readLines(system.file("COPYRIGHTS", package = "zupari"))
  bundled <- sub(".*: PARI ", "", grep(": PARI ", copyrights, value = TRUE))
  expect_identical(pari_version(), package_version(bundled))
})

test_that("the library is the version the import script pins", {
  manifest <- test_path("../../tools/vendor/manifest.tsv")
  skip_if_not(file.exists(manifest), "no source tree: tools/ is not built")
  pinned <- utils::read.delim(manifest, colClasses = "character")
  expect_identical(
    pari_version(),
    package_version(pinned$version[pinned$name == "pari"])
  )
})

test_that("asking again gives the same answer", {
  first <- pari_version()
  expect_identical(pari_version(), first)
})
