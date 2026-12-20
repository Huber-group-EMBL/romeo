# The bytes of the metadata of a group, to check it is left untouched
read_zarr_json <- function(path) {
  file <- file.path(path, "zarr.json")
  readBin(file, "raw", file.size(file))
}
test_that("removing transformations requires OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    td <- local_example(version)

    expect_error(
      ome_ct_remove(td, "scale"),
      paste0("require OME-NGFF 0.6, found version ", version)
    )
  }
})

# TODO: update when the coordinate transformations of spatialdata elements
# (0.5-dev-spatialdata) are supported
test_that("transformations of spatialdata elements cannot be removed yet", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  elements <- c(
    file.path(blobs, "images", "blobs_multiscale_image"),
    file.path(blobs, "labels", "blobs_multiscale_labels")
  )
  for (element in elements) {
    expect_error(
      ome_ct_remove(element, "scale"),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})

test_that("adding and removing a transformation restores the metadata", {
  specs <- list(
    scale = list(type = "scale", scale = c(2, 4)),
    translation = list(type = "translation", translation = c(10, -20)),
    affine = list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0))),
    sequence = list(
      type = "sequence",
      transformations = list(
        list(type = "scale", scale = c(0.5, 0.5)),
        list(type = "translation", translation = c(1, 2))
      )
    )
  )

  for (spec in specs) {
    td <- local_example("0.6")
    before <- .read_multiscale_metadata(td)

    ome_ct_add(td, spec, output = "new")
    expect_invisible(ome_ct_remove(td, "new"))

    expect_equal(.read_multiscale_metadata(td), before)
    expect_identical(ome_validate(td), "image")
    expect_length(ome_read(td), 5)
  }
})

test_that("a transformation of the file is removed with its coordinate system", {
  td <- local_example("0.6")
  before <- .read_multiscale_metadata(td)

  ome_ct_remove(td, "scale")
  expect_identical(
    ome_ct_info(td)$type,
    c("translation", "affine", "sequence", "identity")
  )
  expect_identical(
    ome_cs_info(td)$name,
    c("physical", "translation", "affine", "sequence")
  )
  expect_identical(ome_validate(td), "image")

  # the rest of the metadata is left as it was
  after <- .read_multiscale_metadata(td)
  expect_equal(after$datasets, before$datasets)
  expect_equal(
    after$coordinateTransformations,
    before$coordinateTransformations[-1]
  )

  # the link to the label is not removed with the others
  for (output in c("translation", "affine", "sequence")) {
    ome_ct_remove(td, output)
  }
  transformations <- ome_ct_info(td)
  expect_identical(transformations$type, "identity")
  expect_identical(transformations$output, "labels/blobs:physical")
  expect_identical(ome_cs_info(td)$name, "physical")
  expect_identical(ome_validate(td), "image")
})

test_that("the field of the transformations is dropped when it is empty", {
  td <- generate_image_v06()
  ome_ct_add(
    td,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  ome_ct_remove(td, "aligned")

  expect_false(
    "coordinateTransformations" %in% names(.read_multiscale_metadata(td))
  )
  expect_identical(nrow(ome_ct_info(td)), 0L)
  expect_identical(ome_cs_info(td)$name, "intrinsic")
  expect_identical(ome_validate(td), "image")

  # transformations can be added again, and labels are linked
  ome_ct_add(
    td,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  suppressMessages(
    ome_write(
      array(1, dim = c(16, 16)),
      path = td,
      axes = c("x", "y"),
      version = "0.6",
      scalefactors = 2,
      storage_options = list(chunk_dim = c(16, 16)),
      type = "label",
      label_name = "l1"
    )
  )
  expect_identical(
    ome_ct_info(td)$type,
    c("scale", "identity")
  )
})

test_that("a transformation of a label is removed", {
  td <- local_example("0.6")
  blobs <- file.path(td, "labels/blobs")

  ome_ct_add(
    blobs,
    list(type = "translation", translation = c(5, 5)),
    output = "shifted"
  )
  expect_identical(nrow(ome_ct_info(blobs)), 1L)

  ome_ct_remove(blobs, "shifted")
  expect_identical(nrow(ome_ct_info(blobs)), 0L)
  expect_identical(ome_cs_info(blobs)$name, "physical")
  expect_identical(ome_validate(blobs), "label")

  # the image is not modified
  expect_identical(nrow(ome_ct_info(td)), 5L)
})

test_that("coordinate systems are removed after the ones transformed from them", {
  td <- local_example("0.6")
  ome_ct_add(
    td,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  ome_ct_add(
    td,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scaled"
  )
  before <- read_zarr_json(td)

  expect_error(
    ome_ct_remove(td, "scaled"),
    "'scaled' is the input of the transformation\\(s\\) to: moved"
  )
  expect_identical(read_zarr_json(td), before)

  ome_ct_remove(td, "moved")
  ome_ct_remove(td, "scaled")
  expect_identical(
    ome_ct_info(td)$output,
    c("scale", "translation", "affine", "sequence", "labels/blobs:physical")
  )
})

test_that("invalid removals are errors and the file is untouched", {
  td <- local_example("0.6")
  before <- read_zarr_json(td)

  # the datasets are transformed to the intrinsic coordinate system
  expect_error(
    ome_ct_remove(td, "physical"),
    "intrinsic coordinate system 'physical' cannot be removed"
  )
  expect_error(
    ome_ct_remove(td, "nope"),
    "no transformation to the coordinate system 'nope'"
  )
  # the link to the label is in another group
  expect_error(
    ome_ct_remove(td, "labels/blobs:physical"),
    "no transformation to the coordinate system 'labels/blobs:physical'"
  )
  for (name in list(1, NA_character_, "", c("a", "b"), NULL)) {
    expect_error(
      ome_ct_remove(td, name),
      "'output' must be the name of a coordinate system"
    )
  }
  expect_error(ome_ct_remove(td), "output")

  expect_identical(read_zarr_json(td), before)
})
