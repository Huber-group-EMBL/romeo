#' List the coordinate systems of an OME-Zarr object
#'
#' Coordinate systems are named sets of axes. They are only part of the
#' metadata from OME-NGFF 0.6 onwards.
#'
#' @param x An `ome_zarr` object, as returned by [ome_read()]. Its coordinate
#' systems are parsed from its metadata, the file is not read.
#'
#' @returns A `data.frame` with one row per coordinate system: its `name`,
#' its `axes` (comma-separated) and whether it is the `intrinsic` coordinate
#' system, i.e. the one the datasets (resolution levels) are transformed to.
#'
#' @export
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v06.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' x <- ome_read(td)
#' ome_cs_info(x)
ome_cs_info <- function(x) {
  metadata <- .get_object_metadata(x)
  multiscale <- .parse_multiscale_metadata(metadata)
  coordinate_systems <- multiscale$coordinateSystems

  name <- vapply(coordinate_systems, function(cs) cs$name, character(1))
  axes <- vapply(
    coordinate_systems,
    function(cs) {
      vapply(cs$axes, function(axis) axis$name, character(1)) |>
        paste(collapse = ",")
    },
    character(1)
  )
  data.frame(
    name = name,
    axes = axes,
    intrinsic = name == .get_intrinsic_name(multiscale)
  )
}
