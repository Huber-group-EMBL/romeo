library(utils)
library(withr)

test_that("parse ome version", {
  for (version in c("0.4", "0.5", "0.6")) {
    td <- local_example(version)

    # image
    x <- ome_read(td)
    expect_s4_class(x, "ome_zarr")
    expect_identical(version(x), version)
    expect_identical(dimnames(x), c("y", "x"))
    expect_identical(metadata(x)$type, "image")

    # labels
    x <- ome_read(file.path(td, "labels/blobs"))
    expect_s4_class(x, "ome_zarr")
    expect_identical(version(x), version)
    expect_identical(dimnames(x), c("y", "x"))
    expect_identical(metadata(x)$type, "label")
  }
})

test_that("the metadata of the file is kept", {
  for (version in c("0.4", "0.5", "0.6")) {
    td <- local_example(version)

    x <- ome_read(td)
    expect_identical(metadata(x)$attributes, Rarr::read_zarr_attributes(td))
  }
})

test_that("read spatialdata elements", {
  skip_if_not_installed("spatialdataR")

  blobs_image <- system.file(
    "extdata",
    "blobs.zarr",
    "images",
    "blobs_multiscale_image",
    package = "spatialdataR"
  )

  x <- ome_read(blobs_image) |>
    expect_no_condition()

  expect_s4_class(x, "ome_zarr")
  expect_identical(version(x), "0.5-dev-spatialdata")
  expect_identical(dimnames(x), c("c", "y", "x"))
  expect_identical(metadata(x)$type, "image")

  blobs_label <- system.file(
    "extdata",
    "blobs.zarr",
    "labels",
    "blobs_multiscale_labels",
    package = "spatialdataR"
  )

  x <- ome_read(blobs_label) |>
    expect_no_condition()

  expect_s4_class(x, "ome_zarr")
  expect_identical(version(x), "0.5-dev-spatialdata")
  expect_identical(dimnames(x), c("y", "x"))
  expect_identical(metadata(x)$type, "label")
})
