library(utils)
library(withr)

test_that("coordinate transformations of an OME-Zarr object are listed", {
  td <- local_example("0.6")

  x <- ome_ct_info(ome_read(td))
  expect_s3_class(x, "data.frame")
  expect_named(x, c("type", "input", "output"))
  expect_identical(
    x$type,
    c("scale", "translation", "affine", "sequence", "identity")
  )
  expect_identical(x$input, rep("physical", 5))
  # the last one links to the coordinate system of the label (path and name)
  expect_identical(
    x$output,
    c("scale", "translation", "affine", "sequence", "labels/blobs:physical")
  )
})

# the transformations of the datasets are not listed
test_that("only transformations between coordinate systems are listed", {
  td <- local_example("0.6")

  # labels
  x <- ome_ct_info(ome_read(file.path(td, "labels/blobs")))
  expect_named(x, c("type", "input", "output"))
  expect_identical(nrow(x), 0L)

  # image written by romeo
  td <- withr::local_tempfile(fileext = ".ome.zarr")
  ome_write(
    array(0, dim = c(16, 16)),
    path = td,
    version = "0.6",
    scalefactors = 2,
    storage_options = list(chunk_dim = c(16, 16))
  )
  x <- ome_ct_info(ome_read(td))
  expect_named(x, c("type", "input", "output"))
  expect_identical(nrow(x), 0L)
})

test_that("coordinate transformations require OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    x <- ome_read(local_example(version))

    expect_error(
      ome_ct_info(x),
      paste0("require OME-NGFF 0.6, found version ", version)
    )
  }
})

# TODO: update when the coordinate transformations of spatialdata elements
# (0.5-dev-spatialdata) are supported
test_that("transformations of spatialdata elements are not supported yet", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  elements <- c(
    file.path(blobs, "images", "blobs_multiscale_image"),
    file.path(blobs, "labels", "blobs_multiscale_labels")
  )
  for (element in elements) {
    expect_error(
      ome_ct_info(ome_read(element)),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")

  # the path is not accepted, the object is not read from the file
  expect_error(ome_ct_info(td), "'x' must be an ome_zarr object")

  # extracting several levels drops the metadata
  x <- extract_levels(ome_read(td), c(1, 3))
  expect_error(ome_ct_info(x), "ome_zarr object has no metadata")
})
