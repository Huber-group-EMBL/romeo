#' @keywords internal
.get_multiscales <- function(metadata, ome_version) {
  scales <- switch(
    ome_version,
    "0.3" = ,
    "0.4" = metadata$multiscales,
    "0.5" = ,
    "0.5-dev-spatialdata" = ,
    "0.6" = metadata$ome$multiscales,
    stop("Unsupported OME version: ", ome_version)
  )
  scales[[1]]
}

#' @keywords internal
.get_datasets_scales <- function(metadata, ome_version, axes_names) {
  multiscales <- .get_multiscales(metadata, ome_version)
  lapply(multiscales$datasets, function(dataset) {
    setNames(
      .get_dataset_scale(dataset, n = length(axes_names)),
      axes_names
    )
  })
}

#' @keywords internal
.get_dataset_scale <- function(dataset, n) {
  transformations <- dataset$coordinateTransformations |>
    lapply(function(ct) {
      if (identical(ct$type, "sequence")) ct$transformations else list(ct)
    }) |>
    unlist(recursive = FALSE)
  scale <- Filter(function(ct) identical(ct$type, "scale"), transformations)
  if (length(scale)) unlist(scale[[1]]$scale) else rep(1, n)
}
