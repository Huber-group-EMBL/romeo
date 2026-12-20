library(utils)
library(withr)

test_that("coordinate systems of an OME-Zarr object are listed", {
  td <- local_example("0.6")

  # image
  x <- ome_cs_info(ome_read(td))
  expect_s3_class(x, "data.frame")
  expect_named(x, c("name", "axes", "intrinsic"))
  expect_identical(
    x$name,
    c("physical", "scale", "translation", "affine", "sequence")
  )
  expect_identical(x$axes, rep("y,x", 5))
  expect_identical(x$intrinsic, c(TRUE, FALSE, FALSE, FALSE, FALSE))

  # labels
  x <- ome_cs_info(ome_read(file.path(td, "labels/blobs")))
  expect_identical(x$name, "physical")
  expect_identical(x$axes, "y,x")
  expect_true(x$intrinsic)
})

test_that("coordinate systems of an image written by romeo are listed", {
  td <- withr::local_tempfile(fileext = ".ome.zarr")
  ome_write(
    array(0, dim = c(16, 16, 3)),
    path = td,
    axes = c("x", "y", "c"),
    version = "0.6",
    scalefactors = 2,
    storage_options = list(chunk_dim = c(16, 16, 1))
  )

  x <- ome_cs_info(ome_read(td))
  expect_identical(x$name, "intrinsic")
  expect_identical(x$axes, "x,y,c")
  expect_true(x$intrinsic)
})

test_that("coordinate systems require OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    x <- ome_read(local_example(version))

    expect_error(
      ome_cs_info(x),
      paste0("require OME-NGFF 0.6, found version ", version)
    )
  }
})

# TODO: update when the coordinate systems of spatialdata elements
# (0.5-dev-spatialdata) are supported
test_that("coordinate systems of spatialdata elements are not supported yet", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  elements <- c(
    file.path(blobs, "images", "blobs_multiscale_image"),
    file.path(blobs, "labels", "blobs_multiscale_labels")
  )
  for (element in elements) {
    expect_error(
      ome_cs_info(ome_read(element)),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")

  # the path is not accepted, the object is not read from the file
  expect_error(ome_cs_info(td), "'x' must be an ome_zarr object")

  # extracting several levels drops the metadata
  x <- extract_levels(ome_read(td), c(1, 3))
  expect_error(ome_cs_info(x), "ome_zarr object has no metadata")
})
