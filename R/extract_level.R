#' Extract specific levels from a multiscale `ome-zarr` object
#'
#' @param x An object of `ome_zarr` (OME-Zarr) class.
#' @param levels Integer vector specifying the levels to extract.
#'
#' @returns
#' - If `levels` is of length 1, an array
#' - If `levels` is of length more than 1, an `ome-zarr` object
#'
#' @returns An object of `ome_zarr` (OME-Zarr) class representing an
#'  image or label pyramid.
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v05.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' x <- ome_read(td)
#' extract_levels(x, c(1, 3))
#' extract_levels(x, 2)
#'
#' @export
extract_levels <- function(x, levels) {
  stopifnot(
    inherits(x, "ome_zarr")
  )
  if (any(levels < 1) || any(levels > length(x))) {
    stop("Level must be between 1 and ", length(x))
  }

  if (length(levels) == 1) {
    return(x[[levels]])
  }

  new(
    "ome_zarr",
    levels = x@levels[levels],
    scales = x@scales[levels],
    metadata = metadata(x)
  )
}
