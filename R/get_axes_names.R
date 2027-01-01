#' @keywords internal
.get_axes_names <- function(metadata, ome_version) {
  axes_names <- switch(
    ome_version,
    "0.3" = metadata$multiscales[[1]]$axes,
    "0.4" = .axes_names(metadata$multiscales[[1]]$axes),
    "0.5" = ,
    "0.5-dev-spatialdata" = .axes_names(metadata$ome$multiscales[[1]]$axes),
    "0.6" = .axes_names(.get_intrinsic_axes(metadata$ome$multiscales[[1]])),
    stop("Unsupported OME version: ", ome_version)
  )
  axes_names
}

# The names of a list of axes, e.g. c("y", "x")
#' @keywords internal
.axes_names <- function(axes) {
  vapply(axes, function(axis) axis$name, character(1))
}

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
