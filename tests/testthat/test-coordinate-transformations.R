library(utils)
library(withr)

test_that("coordinate transformations of an OME-Zarr file are listed", {
  td <- local_example("0.6")

  x <- ome_coordinate_transformations(td)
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
  x <- ome_coordinate_transformations(file.path(td, "labels/blobs"))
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
  x <- ome_coordinate_transformations(td)
  expect_named(x, c("type", "input", "output"))
  expect_identical(nrow(x), 0L)
})

test_that("coordinate transformations require OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    td <- local_example(version)

    expect_error(
      ome_coordinate_transformations(td),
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
      ome_coordinate_transformations(element),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})
