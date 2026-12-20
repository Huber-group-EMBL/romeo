# A copy of the OME-NGFF 0.6 example image, which can be modified by a test.
# Its intrinsic coordinate system is `physical` (axes y, x). It has five
# transformations (`scale`, `translation`, `affine` and `sequence` from
# `physical`, and a link to the label `labels/blobs`).
local_example_v06 <- function(env = parent.frame()) {
  td <- withr::local_tempfile(.local_envir = env)
  utils::unzip(
    system.file(
      "extdata",
      "test_ngff_image_v06.ome.zarr.zip",
      package = "romeo"
    ),
    exdir = td
  )
  td
}

# An OME-NGFF 0.6 image written by romeo. Its intrinsic coordinate system is
# `intrinsic` (axes x, y, c) and it has no transformations.
local_image_v06 <- function(env = parent.frame()) {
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
