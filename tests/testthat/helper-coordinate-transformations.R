# A copy of the OME-Zarr example image of an OME-NGFF version ("0.4", "0.5" or
# "0.6"), which can be modified by a test. The 0.6 one has the intrinsic
# coordinate system `physical` (axes y, x) and five transformations (`scale`,
# `translation`, `affine` and `sequence` from `physical`, and a link to the
# label `labels/blobs`).
local_example <- function(version, env = parent.frame()) {
  version <- match.arg(version, c("0.4", "0.5", "0.6"))
  td <- withr::local_tempfile(.local_envir = env)
  utils::unzip(
    system.file(
      "extdata",
      paste0(
        "test_ngff_image_v",
        sub(".", "", version, fixed = TRUE),
        ".ome.zarr.zip"
      ),
      package = "romeo"
    ),
    exdir = td
  )
  td
}

# An OME-NGFF 0.6 image written by romeo. Its intrinsic coordinate system is
# `intrinsic` (axes x, y, c) and it has no transformations.
generate_image_v06 <- function(env = parent.frame()) {
  td <- withr::local_tempfile(fileext = ".ome.zarr", .local_envir = env)
  ome_write(
    array(0, dim = c(16, 16, 3)),
    path = td,
    axes = c("x", "y", "c"),
    version = "0.6",
    scalefactors = 2,
    storage_options = list(chunk_dim = c(16, 16, 1))
  )
  td
}

# The multiscale metadata of an ome_zarr object, as in its `metadata` attribute
multiscale_of <- function(x) {
  .parse_multiscale_metadata(attr(x, "metadata"))
}

# The bytes of the metadata of a group, to check the file is not modified
read_zarr_json <- function(path) {
  file <- file.path(path, "zarr.json")
  readBin(file, "raw", file.size(file))
}
