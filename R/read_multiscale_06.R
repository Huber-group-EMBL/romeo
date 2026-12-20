# Coordinate systems and transformations are only part of the metadata from
# 0.6 onwards.
#' @keywords internal
.read_multiscale_06 <- function(path, s3_client = NULL) {
  group_attributes <- Rarr::read_zarr_attributes(path, s3_client = s3_client)
  ome_version <- .get_version(group_attributes) %||% "unknown"
  if (!identical(ome_version, "0.6")) {
    stop(
      "Coordinate systems and transformations require OME-NGFF 0.6, ",
      "found version ",
      ome_version
    )
  }

  .get_scales(group_attributes, ome_version)
}
