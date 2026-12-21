#' @keywords internal
.get_dim_names <- function(metadata, ome_version) {
  dim_names <- switch(
    ome_version,
    "0.3" = metadata$multiscales[[1]]$axes,
    "0.4" = metadata$multiscales[[1]]$axes |>
      vapply(function(axis) axis$name, character(1)),
    "0.5" = ,
    "0.5-dev-spatialdata" = metadata$ome$multiscales[[1]]$axes |>
      vapply(function(axis) axis$name, character(1)),
    "0.6" = .get_intrinsic_axes(metadata$ome$multiscales[[1]]) |>
      vapply(function(axis) axis$name, character(1)),
    stop("Unsupported OME version: ", ome_version)
  )
  dim_names
}
<<<<<<< HEAD
=======

# In 0.6, axes are no longer listed in multiscales but in its coordinate
# systems. The "intrinsic" one is the output of the transformations of all
# datasets.
#' @keywords internal
.get_intrinsic_name <- function(multiscale) {
  multiscale$datasets[[1]]$coordinateTransformations[[1]]$output$name
}

#' @keywords internal
.get_intrinsic_axes <- function(multiscale) {
  intrinsic <- .get_intrinsic_name(multiscale)
  coordinate_systems <- Filter(
    function(cs) identical(cs$name, intrinsic),
    multiscale$coordinateSystems
  )
  coordinate_systems[[1]]$axes
}

#' @export
dimnames.ome_zarr <- function(x) {
  attr(x, "dim_names")
}
>>>>>>> main
