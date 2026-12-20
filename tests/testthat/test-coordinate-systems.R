library(utils)
library(withr)

test_that("coordinate systems of an OME-Zarr file are listed", {
  omezarrzip <- system.file(
    "extdata",
    "test_ngff_image_v06.ome.zarr.zip",
    package = "romeo"
  )
  td <- withr::local_tempfile()
  unzip(omezarrzip, exdir = td)

  # image
  x <- ome_coordinate_systems(td)
  expect_s3_class(x, "data.frame")
  expect_named(x, c("name", "axes", "intrinsic"))
  expect_identical(
    x$name,
    c("physical", "scale", "translation", "affine", "sequence")
  )
  expect_identical(x$axes, rep("y,x", 5))
  expect_identical(x$intrinsic, c(TRUE, FALSE, FALSE, FALSE, FALSE))

  # labels
  x <- ome_coordinate_systems(file.path(td, "labels/blobs"))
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

  x <- ome_coordinate_systems(td)
  expect_identical(x$name, "intrinsic")
  expect_identical(x$axes, "x,y,c")
  expect_true(x$intrinsic)
})

test_that("coordinate systems require OME-NGFF 0.6", {
  older <- c("0.4" = "v04", "0.5" = "v05")
  for (i in seq_along(older)) {
    omezarrzip <- system.file(
      "extdata",
      paste0("test_ngff_image_", older[i], ".ome.zarr.zip"),
      package = "romeo"
    )
    td <- withr::local_tempfile()
    unzip(omezarrzip, exdir = td)

    expect_error(
      ome_coordinate_systems(td),
      paste0("require OME-NGFF 0.6, found version ", names(older)[i])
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
      ome_coordinate_systems(element),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})
