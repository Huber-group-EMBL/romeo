#' List the coordinate systems of an OME-Zarr file
#'
#' Coordinate systems are named sets of axes. They are only part of the
#' metadata from OME-NGFF 0.6 onwards, and of spatialdata elements
#' (`0.5-dev-spatialdata`). The latter do not list their coordinate systems,
#' these are the inputs and outputs of their coordinate transformations. Their
#' intrinsic coordinate system is named after its axes (e.g. `yx`).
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
#' ome_cs_info(td)
ome_cs_info <- function(path, s3_client = NULL) {
  group_attributes <- Rarr::read_zarr_attributes(path, s3_client = s3_client)
  ome_version <- .get_version(group_attributes) %||% "unknown"

  if (identical(ome_version, "0.5-dev-spatialdata")) {
    multiscale <- .get_scales(group_attributes, ome_version)
    coordinate_systems <- .get_cs_spatialdata(multiscale)
    intrinsic <- coordinate_systems[[1]]$name
  } else {
    multiscale <- .read_multiscale_metadata(path, s3_client = s3_client)
    coordinate_systems <- multiscale$coordinateSystems
    intrinsic <- .get_intrinsic_name(multiscale)
  }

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
    intrinsic = name == intrinsic
  )
}

#' @keywords internal
.get_cs_spatialdata <- function(multiscale) {
  transformations <- multiscale$coordinateTransformations

  intrinsic <- transformations[[1]]$input
  if (is.null(intrinsic)) {
    axes <- multiscale$axes
    intrinsic <- list(
      name = paste(
        vapply(axes, function(axis) axis$name, character(1)),
        collapse = ""
      ),
      axes = axes
    )
  }

  references <- c(
    list(intrinsic),
    unlist(
      lapply(transformations, function(ct) list(ct$input, ct$output)),
      recursive = FALSE
    )
  )
  references <- Filter(Negate(is.null), references)
  # a reference can also be the name of a coordinate system
  references <- lapply(references, function(cs) {
    if (is.character(cs)) list(name = cs, axes = list()) else cs
  })

  # each coordinate system once, in order of appearance
  names <- vapply(references, function(cs) cs$name, character(1))
  references[!duplicated(names)]
}
