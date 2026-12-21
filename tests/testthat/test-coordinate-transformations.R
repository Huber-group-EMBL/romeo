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

test_that("coordinate transformations of spatialdata elements are listed", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")

  # the intrinsic coordinate system is named after the axes
  x <- ome_ct_info(
    ome_read(file.path(blobs, "images", "blobs_multiscale_image"))
  )
  expect_s3_class(x, "data.frame")
  expect_named(x, c("type", "input", "output"))
  expect_identical(x$type, "identity")
  expect_identical(x$input, "cyx")
  expect_identical(x$output, "global")

  x <- ome_ct_info(
    ome_read(file.path(blobs, "labels", "blobs_multiscale_labels"))
  )
  expect_identical(x$type, "identity")
  expect_identical(x$input, "yx")
  expect_identical(x$output, "global")

  # a sequence is listed once, not with its transformations
  x <- ome_ct_info(ome_read(file.path(blobs, "labels", "blobs_labels")))
  expect_identical(
    x$type,
    c("identity", "scale", "translation", "affine", "sequence")
  )
  expect_identical(x$input, rep("yx", 5))
  expect_identical(
    x$output,
    c("global", "scale", "translation", "affine", "sequence")
  )
})

test_that("coordinate transformations of spatialdata elements match spatialdataR", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")

  label <- file.path(blobs, "labels", "blobs_labels")
  x <- ome_ct_info(ome_read(label))
  expect_identical(x$type, spatialdataR::CTtype(spatialdataR::readLabel(label)))
  expect_identical(
    x$output,
    spatialdataR::CTname(spatialdataR::readLabel(label))
  )

  image <- file.path(blobs, "images", "blobs_image")
  x <- ome_ct_info(ome_read(image))
  expect_identical(x$type, spatialdataR::CTtype(spatialdataR::readImage(image)))
  expect_identical(
    x$output,
    spatialdataR::CTname(spatialdataR::readImage(image))
  )
})

test_that("a spatialdata element without transformations has no rows", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  x <- ome_read(file.path(blobs, "images", "blobs_multiscale_image"))
  metadata <- metadata(x)$attributes
  metadata$ome$multiscales[[1]]$coordinateTransformations <- NULL
  x@metadata$attributes <- metadata

  x <- ome_ct_info(x)
  expect_named(x, c("type", "input", "output"))
  expect_identical(nrow(x), 0L)
})

test_that("the input and output can be the names of coordinate systems", {
  x <- ome_read(local_example("0.6"))
  before <- ome_ct_info(x)

  # a string instead of an object with a name
  metadata <- metadata(x)$attributes
  transformation <- metadata$ome$multiscales[[1]]$coordinateTransformations[[1]]
  metadata$ome$multiscales[[1]]$coordinateTransformations[[1]]$input <-
    transformation$input$name
  metadata$ome$multiscales[[1]]$coordinateTransformations[[1]]$output <-
    transformation$output$name
  x@metadata$attributes <- metadata

  expect_identical(ome_ct_info(x), before)
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")

  # the path is not accepted, the object is not read from the file
  expect_error(ome_ct_info(td), "'x' must be an ome_zarr object")

  # extracting several levels keeps the metadata
  x <- ome_read(td)
  expect_identical(ome_ct_info(extract_levels(x, c(1, 3))), ome_ct_info(x))

  x@metadata$attributes <- NULL
  expect_error(ome_ct_info(x), "ome_zarr object has no metadata")
})
