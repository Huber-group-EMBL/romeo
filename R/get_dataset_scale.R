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
