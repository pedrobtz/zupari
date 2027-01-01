#' Version of the PARI library
#'
#' The version of PARI compiled into the package. The running library answers,
#' so the first call in a session also starts PARI.
#'
#' @return A [package_version] of length one.
#' @export
#' @examples
#' pari_version()
pari_version <- function() {
  package_version(native(zupari_version, call = sys.call()))
}
