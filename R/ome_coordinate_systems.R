#' List the coordinate systems of an OME-Zarr file
#'
#' Coordinate systems are named sets of axes. They are only part of the
#' metadata from OME-NGFF 0.6 onwards.
#'
#' @inheritParams ome_read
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
#' ome_coordinate_systems(td)
ome_coordinate_systems <- function(path, s3_client = NULL) {
  multiscale <- .read_multiscale_metadata(path, s3_client = s3_client)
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
