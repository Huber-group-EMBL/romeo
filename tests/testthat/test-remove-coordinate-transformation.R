# The bytes of the metadata of a group, to check it is left untouched
read_zarr_json <- function(path) {
  file <- file.path(path, "zarr.json")
  readBin(file, "raw", file.size(file))
}
test_that("removing transformations requires OME-NGFF 0.6", {
  older <- c("0.4" = "v04", "0.5" = "v05")
  for (i in seq_along(older)) {
    td <- withr::local_tempfile()
    utils::unzip(
      system.file(
        "extdata",
        paste0("test_ngff_image_", older[i], ".ome.zarr.zip"),
        package = "romeo"
      ),
      exdir = td
    )

    expect_error(
      ome_remove_coordinate_transformation(td, "scale"),
      paste0("require OME-NGFF 0.6, found version ", names(older)[i])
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
      ome_remove_coordinate_transformation(element, "scale"),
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
    td <- local_example_v06()
    before <- .read_multiscale_metadata(td)

    ome_add_coordinate_transformation(td, spec, output = "new")
    expect_invisible(ome_remove_coordinate_transformation(td, "new"))

    expect_equal(.read_multiscale_metadata(td), before)
    expect_identical(ome_validate(td), "image")
    expect_length(ome_read(td), 5)
  }
})

test_that("a transformation of the file is removed with its coordinate system", {
  td <- local_example_v06()
  before <- .read_multiscale_metadata(td)

  ome_remove_coordinate_transformation(td, "scale")
  expect_identical(
    ome_coordinate_transformations(td)$type,
    c("translation", "affine", "sequence", "identity")
  )
  expect_identical(
    ome_coordinate_systems(td)$name,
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
    ome_remove_coordinate_transformation(td, output)
  }
  transformations <- ome_coordinate_transformations(td)
  expect_identical(transformations$type, "identity")
  expect_identical(transformations$output, "labels/blobs:physical")
  expect_identical(ome_coordinate_systems(td)$name, "physical")
  expect_identical(ome_validate(td), "image")
})

test_that("the field of the transformations is dropped when it is empty", {
  td <- local_image_v06()
  ome_add_coordinate_transformation(
    td,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  ome_remove_coordinate_transformation(td, "aligned")

  expect_false(
    "coordinateTransformations" %in% names(.read_multiscale_metadata(td))
  )
  expect_identical(nrow(ome_coordinate_transformations(td)), 0L)
  expect_identical(ome_coordinate_systems(td)$name, "intrinsic")
  expect_identical(ome_validate(td), "image")

  # transformations can be added again, and labels are linked
  ome_add_coordinate_transformation(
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
    ome_coordinate_transformations(td)$type,
    c("scale", "identity")
  )
})

test_that("a transformation of a label is removed", {
  td <- local_example_v06()
  blobs <- file.path(td, "labels/blobs")

  ome_add_coordinate_transformation(
    blobs,
    list(type = "translation", translation = c(5, 5)),
    output = "shifted"
  )
  expect_identical(nrow(ome_coordinate_transformations(blobs)), 1L)

  ome_remove_coordinate_transformation(blobs, "shifted")
  expect_identical(nrow(ome_coordinate_transformations(blobs)), 0L)
  expect_identical(ome_coordinate_systems(blobs)$name, "physical")
  expect_identical(ome_validate(blobs), "label")

  # the image is not modified
  expect_identical(nrow(ome_coordinate_transformations(td)), 5L)
})

test_that("coordinate systems are removed after the ones transformed from them", {
  td <- local_example_v06()
  ome_add_coordinate_transformation(
    td,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  ome_add_coordinate_transformation(
    td,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scaled"
  )
  before <- read_zarr_json(td)

  expect_error(
    ome_remove_coordinate_transformation(td, "scaled"),
    "'scaled' is the input of the transformation\\(s\\) to: moved"
  )
  expect_identical(read_zarr_json(td), before)

  ome_remove_coordinate_transformation(td, "moved")
  ome_remove_coordinate_transformation(td, "scaled")
  expect_identical(
    ome_coordinate_transformations(td)$output,
    c("scale", "translation", "affine", "sequence", "labels/blobs:physical")
  )
})

test_that("invalid removals are errors and the file is untouched", {
  td <- local_example_v06()
  before <- read_zarr_json(td)

  # the datasets are transformed to the intrinsic coordinate system
  expect_error(
    ome_remove_coordinate_transformation(td, "physical"),
    "intrinsic coordinate system 'physical' cannot be removed"
  )
  expect_error(
    ome_remove_coordinate_transformation(td, "nope"),
    "no transformation to the coordinate system 'nope'"
  )
  # the link to the label is in another group
  expect_error(
    ome_remove_coordinate_transformation(td, "labels/blobs:physical"),
    "no transformation to the coordinate system 'labels/blobs:physical'"
  )
  for (name in list(1, NA_character_, "", c("a", "b"), NULL)) {
    expect_error(
      ome_remove_coordinate_transformation(td, name),
      "'output' must be the name of a coordinate system"
    )
  }
  expect_error(ome_remove_coordinate_transformation(td), "output")

  expect_identical(read_zarr_json(td), before)
})
