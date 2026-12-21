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

test_that("coordinate systems of spatialdata elements are listed", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")

  # the intrinsic coordinate system is named after the axes
  x <- ome_cs_info(ome_read(file.path(
    blobs,
    "images",
    "blobs_multiscale_image"
  )))
  expect_s3_class(x, "data.frame")
  expect_named(x, c("name", "axes", "intrinsic"))
  expect_identical(x$name, c("cyx", "global"))
  expect_identical(x$axes, rep("c,y,x", 2))
  expect_identical(x$intrinsic, c(TRUE, FALSE))

  x <- ome_cs_info(ome_read(file.path(
    blobs,
    "labels",
    "blobs_multiscale_labels"
  )))
  expect_identical(x$name, c("yx", "global"))
  expect_identical(x$axes, rep("y,x", 2))
  expect_identical(x$intrinsic, c(TRUE, FALSE))

  # the axes of an output can differ from the ones of the input
  x <- ome_cs_info(ome_read(file.path(blobs, "labels", "blobs_labels")))
  expect_identical(
    x$name,
    c("yx", "global", "scale", "translation", "affine", "sequence")
  )
  expect_identical(x$axes, c("y,x", "y,x", "y,x", "y,x", "x,y", "y,x"))
  expect_identical(x$intrinsic, c(TRUE, rep(FALSE, 5)))
})

test_that("coordinate systems of spatialdata elements match spatialdataR", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")

  label <- file.path(blobs, "labels", "blobs_labels")
  x <- ome_cs_info(ome_read(label))
  expect_identical(
    x$name[!x$intrinsic],
    spatialdataR::CTname(spatialdataR::readLabel(label))
  )

  image <- file.path(blobs, "images", "blobs_image")
  x <- ome_cs_info(ome_read(image))
  expect_identical(
    x$name[!x$intrinsic],
    spatialdataR::CTname(spatialdataR::readImage(image))
  )
})

test_that("the intrinsic coordinate system is found without transformations", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  td <- withr::local_tempfile()
  dir.create(td)
  file.copy(
    file.path(blobs, "images", "blobs_multiscale_image"),
    td,
    recursive = TRUE
  )
  element <- file.path(td, "blobs_multiscale_image")

  # remove the transformations
  metadata <- jsonlite::read_json(file.path(element, "zarr.json"))
  metadata$attributes$ome$multiscales[[1]]$coordinateTransformations <- NULL
  jsonlite::write_json(
    metadata,
    file.path(element, "zarr.json"),
    auto_unbox = TRUE,
    digits = NA
  )

  x <- ome_cs_info(ome_read(element))
  expect_identical(x$name, "cyx")
  expect_identical(x$axes, "c,y,x")
  expect_identical(x$intrinsic, TRUE)
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")

  # the path is not accepted, the object is not read from the file
  expect_error(ome_cs_info(td), "'x' must be an ome_zarr object")

  # extracting several levels keeps the metadata
  x <- ome_read(td)
  expect_identical(ome_cs_info(extract_levels(x, c(1, 3))), ome_cs_info(x))

  x@metadata$attributes <- NULL
  expect_error(ome_cs_info(x), "ome_zarr object has no metadata")
})
