test_that("removing transformations requires OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    x <- ome_read(local_example(version))

    expect_error(
      ome_ct_remove(x, "scale"),
      paste0("require OME-NGFF 0.6, found version ", version)
    )
  }
})

test_that("a transformation of a spatialdata element is removed", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  x <- ome_read(file.path(blobs, "labels", "blobs_labels"))

  y <- ome_ct_remove(x, "scale")
  expect_identical(
    ome_ct_info(y)$type,
    c("identity", "translation", "affine", "sequence")
  )
  expect_identical(
    ome_cs_info(y)$name,
    c("yx", "global", "translation", "affine", "sequence")
  )
  expect_identical(nrow(ome_ct_info(x)), 5L)

  # the coordinate systems are not listed in the metadata
  multiscale <- .get_multiscales(metadata(y)$attributes, "0.5-dev-spatialdata")
  expect_null(multiscale$coordinateSystems)

  # adding and removing a transformation restores the metadata
  z <- ome_ct_add(x, list(type = "scale", scale = c(2, 2)), output = "new")
  expect_equal(
    metadata(ome_ct_remove(z, "new"))$attributes,
    metadata(x)$attributes
  )

  # from the input, by default from any coordinate system
  expect_equal(ome_ct_remove(x, "scale", input = "yx"), y)
  expect_error(
    ome_ct_remove(x, "scale", input = "global"),
    "no transformation from the coordinate system 'global' to 'scale'"
  )

  # the intrinsic coordinate system, and a coordinate system that is the input
  # of a transformation, cannot be removed
  expect_error(
    ome_ct_remove(x, "yx"),
    "intrinsic coordinate system 'yx' cannot be removed"
  )
  expect_error(
    ome_ct_remove(x, "nope"),
    "no transformation to the coordinate system 'nope'"
  )
  z <- ome_ct_add(
    x,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "global"
  )
  expect_error(
    ome_ct_remove(z, "global"),
    "'global' is the input of the transformation\\(s\\) to: moved"
  )

  # the field of the transformations is dropped when it is empty
  image <- ome_read(file.path(blobs, "images", "blobs_multiscale_image"))
  image <- ome_ct_remove(image, "global")
  multiscale <- .get_multiscales(
    metadata(image)$attributes,
    "0.5-dev-spatialdata"
  )
  expect_false("coordinateTransformations" %in% names(multiscale))
  expect_identical(nrow(ome_ct_info(image)), 0L)
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")

  # the path is not accepted, the object is not read from the file
  expect_error(ome_ct_remove(td, "scale"), "'x' must be an ome_zarr object")

  # extracting several levels keeps the metadata
  x <- ome_read(td)
  y <- ome_ct_remove(extract_levels(x, c(1, 3)), "scale")
  expect_s4_class(y, "ome_zarr")
  expect_length(y, 2)
  expect_identical(
    metadata(y)$attributes,
    metadata(ome_ct_remove(x, "scale"))$attributes
  )

  x@metadata$attributes <- NULL
  expect_error(ome_ct_remove(x, "scale"), "ome_zarr object has no metadata")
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

  x <- ome_read(local_example("0.6"))
  for (spec in specs) {
    y <- ome_ct_remove(ome_ct_add(x, spec, output = "new"), "new")

    expect_s4_class(y, "ome_zarr")
    expect_equal(metadata(y)$attributes, metadata(x)$attributes)
    expect_length(y, 5)
  }
})

test_that("a transformation of the object is removed with its coordinate system", {
  x <- ome_read(local_example("0.6"))
  before <- multiscale_of(x)

  y <- ome_ct_remove(x, "scale")
  expect_identical(
    ome_ct_info(y)$type,
    c("translation", "affine", "sequence", "identity")
  )
  expect_identical(
    ome_cs_info(y)$name,
    c("physical", "translation", "affine", "sequence")
  )

  # x is not modified, a modified copy is returned
  expect_identical(nrow(ome_ct_info(x)), 5L)

  # the rest of the metadata is left as it was
  after <- multiscale_of(y)
  expect_equal(after$datasets, before$datasets)
  expect_equal(
    after$coordinateTransformations,
    before$coordinateTransformations[-1]
  )

  # the link to the label is not removed with the others
  for (output in c("translation", "affine", "sequence")) {
    y <- ome_ct_remove(y, output)
  }
  transformations <- ome_ct_info(y)
  expect_identical(transformations$type, "identity")
  expect_identical(transformations$output, "labels/blobs:physical")
  expect_identical(ome_cs_info(y)$name, "physical")
})

test_that("the field of the transformations is dropped when it is empty", {
  x <- ome_read(generate_image_v06())
  y <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  y <- ome_ct_remove(y, "aligned")

  expect_false("coordinateTransformations" %in% names(multiscale_of(y)))
  expect_identical(nrow(ome_ct_info(y)), 0L)
  expect_identical(ome_cs_info(y)$name, "intrinsic")

  # transformations can be added again
  y <- ome_ct_add(
    y,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  expect_identical(ome_ct_info(y)$type, "scale")
})

test_that("a transformation of a label is removed", {
  td <- local_example("0.6")
  x <- ome_read(td)
  blobs <- ome_read(file.path(td, "labels/blobs"))

  blobs <- ome_ct_add(
    blobs,
    list(type = "translation", translation = c(5, 5)),
    output = "shifted"
  )
  expect_identical(nrow(ome_ct_info(blobs)), 1L)

  blobs <- ome_ct_remove(blobs, "shifted")
  expect_identical(nrow(ome_ct_info(blobs)), 0L)
  expect_identical(ome_cs_info(blobs)$name, "physical")

  # the image is not modified
  expect_identical(nrow(ome_ct_info(x)), 5L)
})

test_that("coordinate systems are removed after the ones transformed from them", {
  x <- ome_read(local_example("0.6"))
  x <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  x <- ome_ct_add(
    x,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scaled"
  )

  expect_error(
    ome_ct_remove(x, "scaled"),
    "'scaled' is the input of the transformation\\(s\\) to: moved"
  )

  x <- ome_ct_remove(x, "moved")
  x <- ome_ct_remove(x, "scaled")
  expect_identical(
    ome_ct_info(x)$output,
    c("scale", "translation", "affine", "sequence", "labels/blobs:physical")
  )
})

test_that("a transformation is removed from the given input", {
  x <- ome_read(local_example("0.6"))

  # a second transformation to `scale`, from `translation`
  metadata <- metadata(x)$attributes
  multiscale <- metadata$ome$multiscales[[1]]
  second <- multiscale$coordinateTransformations[[1]]
  second$input <- list(name = "translation")
  multiscale$coordinateTransformations <- c(
    multiscale$coordinateTransformations,
    list(second)
  )
  metadata$ome$multiscales[[1]] <- multiscale
  x@metadata$attributes <- metadata
  expect_identical(ome_ct_info(x)$output[c(1, 6)], c("scale", "scale"))

  # only the one from the input is removed, the coordinate system is kept
  y <- ome_ct_remove(x, "scale", input = "translation")
  expect_identical(nrow(ome_ct_info(y)), 5L)
  expect_identical(ome_ct_info(y)$input[1], "physical")
  expect_contains(ome_cs_info(y)$name, "scale")

  y <- ome_ct_remove(x, "scale", input = "physical")
  expect_identical(nrow(ome_ct_info(y)), 5L)
  expect_identical(ome_ct_info(y)$input[5], "translation")
  expect_contains(ome_cs_info(y)$name, "scale")

  # by default, all the transformations to the coordinate system are removed
  y <- ome_ct_remove(x, "scale")
  expect_identical(nrow(ome_ct_info(y)), 4L)
  expect_false("scale" %in% ome_cs_info(y)$name)

  # there is no such transformation
  expect_error(
    ome_ct_remove(x, "scale", input = "affine"),
    "no transformation from the coordinate system 'affine' to 'scale'"
  )

  # the input of another transformation is kept with one of its transformations
  z <- ome_ct_add(
    x,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scale"
  )
  expect_error(
    ome_ct_remove(z, "scale"),
    "'scale' is the input of the transformation\\(s\\) to: moved"
  )
  z <- ome_ct_remove(z, "scale", input = "physical")
  expect_contains(ome_cs_info(z)$name, "scale")
  expect_error(
    ome_ct_remove(z, "scale", input = "translation"),
    "is the input of the transformation\\(s\\) to: moved"
  )
})

test_that("invalid removals are errors", {
  x <- ome_read(local_example("0.6"))

  # the datasets are transformed to the intrinsic coordinate system
  expect_error(
    ome_ct_remove(x, "physical"),
    "intrinsic coordinate system 'physical' cannot be removed"
  )
  expect_error(
    ome_ct_remove(x, "nope"),
    "no transformation to the coordinate system 'nope'"
  )
  # the link to the label is in another group
  expect_error(
    ome_ct_remove(x, "labels/blobs:physical"),
    "no transformation to the coordinate system 'labels/blobs:physical'"
  )
  for (name in list(1, NA_character_, "", c("a", "b"), NULL)) {
    expect_error(
      ome_ct_remove(x, name),
      "'output' must be the name of a coordinate system"
    )
  }
  for (name in list(1, NA_character_, "", c("a", "b"))) {
    expect_error(
      ome_ct_remove(x, "scale", input = name),
      "'input' must be the name of a coordinate system"
    )
  }
  expect_error(ome_ct_remove(x), "output")
})
