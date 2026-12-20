#' List the coordinate transformations of an OME-Zarr file
#'
#' Coordinate transformations map a coordinate system to another one. They are
#' only part of the metadata from OME-NGFF 0.6 onwards. Only the transformations
#' between coordinate systems (`coordinateTransformations` of the multiscales)
#' are listed, not the ones that map the datasets (resolution levels) to the
#' intrinsic coordinate system.
#'
#' @inheritParams ome_read
#'
#' @returns A `data.frame` with one row per coordinate transformation: its
#' `type` (e.g. `scale`, `translation`, `sequence`) and the names of its `input`
#' and `output` coordinate systems.
#'
#' @export
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v06.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' ome_coordinate_transformations(td)
ome_coordinate_transformations <- function(path, s3_client = NULL) {
  multiscale <- .read_multiscale_06(path, s3_client = s3_client)

  transformations <- multiscale$coordinateTransformations
  data.frame(
    type = vapply(transformations, function(ct) ct$type, character(1)),
    input = vapply(
      transformations,
      function(ct) .get_ct_reference(ct$input),
      character(1)
    ),
    output = vapply(
      transformations,
      function(ct) .get_ct_reference(ct$output),
      character(1)
    )
  )
}

# The input or output of a transformation is a coordinate system (by name), or
# a coordinate system of another group (by path and name).
#' @keywords internal
.get_ct_reference <- function(reference) {
  if (!is.null(reference$name) && !is.null(reference$path)) {
    paste(reference$path, reference$name, sep = ":")
  } else {
    reference$name %||% reference$path %||% NA_character_
  }
}
