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
.get_datasets_scales <- function(metadata, ome_version, dim_names) {
  multiscales <- .get_multiscales(metadata, ome_version)
  lapply(multiscales$datasets, function(dataset) {
    setNames(
      .get_dataset_scale(dataset, n = length(dim_names)),
      dim_names
    )
  })
}
