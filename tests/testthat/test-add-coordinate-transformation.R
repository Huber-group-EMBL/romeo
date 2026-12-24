library(testthat)

# The last transformation is the added one, and its output coordinate system
# exists and has the axes of its input.
expect_added <- function(x, type, input, output) {
  transformations <- ome_ct_info(x)
  expect_identical(
    as.list(transformations[nrow(transformations), ]),
    list(type = type, input = input, output = output)
  )

  systems <- ome_cs_info(x)
  expect_identical(
    systems$axes[systems$name == output],
    systems$axes[systems$name == input]
  )
  expect_false(systems$intrinsic[systems$name == output])
}

# the last transformation, as in the metadata
last_transformation <- function(x) {
  transformations <- .parse_multiscale_metadata(attr(x, "metadata"))
  transformations <- transformations$coordinateTransformations
  transformations[[length(transformations)]]
}

# adding transformations ####

test_that("a scale is added", {
  td <- local_example("0.6")
  x <- ome_read(td)

  y <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 4)),
    output = "scaled"
  )
  expect_s3_class(y, "ome_zarr")
  expect_added(y, "scale", "physical", "scaled")
  expect_equal(unlist(last_transformation(y)$scale), c(2, 4))

  # x is not modified, a modified copy is returned
  expect_identical(nrow(ome_ct_info(x)), 5L)
  expect_identical(nrow(ome_ct_info(y)), 6L)
})

test_that("a translation is added", {
  x <- ome_read(local_example("0.6"))

  x <- ome_ct_add(
    x,
    list(type = "translation", translation = c(10, -20)),
    output = "moved"
  )
  expect_added(x, "translation", "physical", "moved")
  expect_equal(unlist(last_transformation(x)$translation), c(10, -20))
})

test_that("an affine transformation is added", {
  x <- ome_read(local_example("0.6"))
  affine <- rbind(c(0, -1, 100), c(1, 0, 0))

  x <- ome_ct_add(
    x,
    list(type = "affine", affine = affine),
    output = "rotated"
  )
  expect_added(x, "affine", "physical", "rotated")
  expect_equal(
    do.call(rbind, lapply(last_transformation(x)$affine, unlist)),
    affine
  )
})

test_that("a sequence is added", {
  x <- ome_read(local_example("0.6"))
  sequence <- list(
    type = "sequence",
    transformations = list(
      list(type = "scale", scale = c(0.5, 0.5)),
      list(type = "translation", translation = c(1, 2)),
      list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))
    )
  )

  x <- ome_ct_add(x, sequence, output = "chained")
  expect_added(x, "sequence", "physical", "chained")

  members <- last_transformation(x)$transformations
  expect_identical(
    vapply(members, function(member) member$type, character(1)),
    c("scale", "translation", "affine")
  )
  expect_equal(unlist(members[[1]]$scale), c(0.5, 0.5))
  expect_equal(unlist(members[[2]]$translation), c(1, 2))
})

test_that("an identity is added", {
  x <- ome_read(local_example("0.6"))

  x <- ome_ct_add(x, list(type = "identity"), output = "same")
  expect_added(x, "identity", "physical", "same")
  expect_named(last_transformation(x), c("type", "input", "output"))
})

test_that("a mapAxis is added, the output has the reordered axes", {
  x <- ome_read(generate_image_v06())

  x <- ome_ct_add(
    x,
    list(type = "mapAxis", mapAxis = c(1, 0, 2)),
    output = "yxc"
  )
  expect_identical(ome_ct_info(x)$type, "mapAxis")
  expect_identical(unlist(last_transformation(x)$mapAxis), c(1L, 0L, 2L))
  expect_identical(ome_cs_info(x)$axes, c("x,y,c", "y,x,c"))
})

test_that("a displacement field is added", {
  x <- ome_read(local_example("0.6"))
  field <- array(0.5, dim = c(2, 5, 4))

  x <- ome_ct_add(
    x,
    list(type = "displacements", path = field),
    output = "aligned"
  )
  expect_added(x, "displacements", "physical", "aligned")

  # the field is kept in the transformation, until it is written
  expect_named(
    last_transformation(x),
    c("type", "path", "input", "output")
  )
  expect_identical(last_transformation(x)$path, field)
})

test_that("a sequence of a single transformation is added", {
  x <- ome_read(local_example("0.6"))
  sequence <- list(
    type = "sequence",
    transformations = list(list(type = "scale", scale = c(2, 2)))
  )

  x <- ome_ct_add(x, sequence, output = "chained")
  expect_added(x, "sequence", "physical", "chained")
  expect_length(last_transformation(x)$transformations, 1)
})

test_that("a transformation is added from another coordinate system", {
  x <- ome_read(local_example("0.6"))

  # from an existing one
  x <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled",
    input = "translation"
  )
  expect_added(x, "scale", "translation", "scaled")

  # from an added one
  x <- ome_ct_add(
    x,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scaled"
  )
  expect_added(x, "translation", "scaled", "moved")
})

test_that("a transformation is added to a label", {
  td <- local_example("0.6")
  x <- ome_read(td)
  blobs <- ome_read(file.path(td, "labels/blobs"))
  expect_identical(nrow(ome_ct_info(blobs)), 0L)

  blobs <- ome_ct_add(
    blobs,
    list(type = "translation", translation = c(5, 5)),
    output = "shifted"
  )
  expect_added(blobs, "translation", "physical", "shifted")
  expect_identical(nrow(ome_ct_info(blobs)), 1L)

  # the image is not modified
  expect_identical(nrow(ome_ct_info(x)), 5L)
})

test_that("a subset keeps its metadata and receives the transformation", {
  x <- ome_read(local_example("0.6"))[1:5, 1:5]

  x <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  expect_added(x, "scale", "physical", "scaled")
})

test_that("the file is not modified", {
  td <- local_example("0.6")
  before <- read_zarr_json(td)
  x <- ome_read(td)

  x <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  x <- ome_ct_remove(x, "translation")

  expect_identical(read_zarr_json(td), before)
  expect_identical(
    ome_ct_info(ome_read(td))$output,
    c("scale", "translation", "affine", "sequence", "labels/blobs:physical")
  )
})

# possible errors after addition ####

test_that("adding transformations requires OME-NGFF 0.6", {
  for (version in c("0.4", "0.5")) {
    x <- ome_read(local_example(version))

    expect_error(
      ome_ct_add(
        x,
        list(type = "scale", scale = c(1, 1)),
        output = "scaled"
      ),
      paste0("require OME-NGFF 0.6, found version ", version)
    )
  }
})

test_that("a transformation is added to a spatialdata element", {
  skip_if_not_installed("spatialdataR")

  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  x <- ome_read(file.path(blobs, "labels", "blobs_labels"))

  # from the intrinsic coordinate system, by default
  y <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled"
  )
  expect_added(y, "scale", "yx", "scaled")
  expect_identical(nrow(ome_ct_info(x)), 5L)

  # the coordinate systems are only in the transformations, with their axes
  multiscale <- .get_scales(attr(y, "metadata"), "0.5-dev-spatialdata")
  expect_null(multiscale$coordinateSystems)
  added <- multiscale$coordinateTransformations[[6]]
  expect_named(added$input, c("name", "axes"))
  expect_named(added$output, c("name", "axes"))
  expect_identical(added$output$name, "scaled")
  expect_equal(unlist(added$scale), c(2, 2))

  # from another coordinate system
  y <- ome_ct_add(
    y,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "global"
  )
  expect_added(y, "translation", "global", "moved")

  # the parameters are given for the space axes (y, x) of the image, or for
  # all its axes (c, y, x)
  image <- ome_read(file.path(blobs, "images", "blobs_multiscale_image"))
  scaled <- ome_ct_add(
    image,
    list(type = "scale", scale = c(2, 3)),
    output = "scaled"
  )
  expect_added(scaled, "scale", "cyx", "scaled")
  multiscale <- .get_scales(attr(scaled, "metadata"), "0.5-dev-spatialdata")
  expect_equal(
    unlist(multiscale$coordinateTransformations[[2]]$scale),
    c(1, 2, 3)
  )

  scaled <- ome_ct_add(
    image,
    list(type = "scale", scale = c(1, 2, 3)),
    output = "scaled"
  )
  multiscale <- .get_scales(attr(scaled, "metadata"), "0.5-dev-spatialdata")
  expect_equal(
    unlist(multiscale$coordinateTransformations[[2]]$scale),
    c(1, 2, 3)
  )

  # existing coordinate systems cannot be the output
  expect_error(
    ome_ct_add(x, list(type = "scale", scale = c(2, 2)), output = "global"),
    "output coordinate system 'global' already exists"
  )
  expect_error(
    ome_ct_add(
      x,
      list(type = "scale", scale = c(2, 2)),
      output = "scaled",
      input = "nope"
    ),
    "input coordinate system 'nope' does not exist"
  )
})

test_that("the input is an ome_zarr object with metadata", {
  td <- local_example("0.6")
  scale <- list(type = "scale", scale = c(2, 2))

  # the path is not accepted, the object is not read from the file
  expect_error(
    ome_ct_add(td, scale, output = "scaled"),
    "'x' must be an ome_zarr object"
  )

  # extracting several levels drops the metadata
  x <- extract_levels(ome_read(td), c(1, 3))
  expect_error(
    ome_ct_add(x, scale, output = "scaled"),
    "ome_zarr object has no metadata"
  )
})

test_that("invalid coordinate systems", {
  x <- ome_read(local_example("0.6"))
  scale <- list(type = "scale", scale = c(2, 2))

  expect_error(
    ome_ct_add(
      x,
      scale,
      output = "scaled",
      input = "nope"
    ),
    "input coordinate system 'nope' does not exist"
  )
  expect_error(
    ome_ct_add(x, scale, output = "scale"),
    "output coordinate system 'scale' already exists"
  )
  # the input cannot be the output
  expect_error(
    ome_ct_add(x, scale, output = "physical"),
    "output coordinate system 'physical' already exists"
  )

  # names are strings
  for (name in list(1, NA_character_, "", c("a", "b"))) {
    expect_error(
      ome_ct_add(x, scale, output = name),
      "'output' must be the name of a coordinate system"
    )
    expect_error(
      ome_ct_add(
        x,
        scale,
        output = "scaled",
        input = name
      ),
      "'input' must be the name of a coordinate system"
    )
  }
  expect_error(
    ome_ct_add(x, scale, output = NULL),
    "'output' must be the name of a coordinate system"
  )
  expect_error(ome_ct_add(x, scale), "output")
})

test_that("invalid coordinate transformations", {
  x <- ome_read(local_example("0.6"))

  expect_error(
    ome_ct_add(
      x,
      list(type = "scale", scale = c(1, 1, 1)),
      output = "scaled"
    ),
    "'scale' must have 2 value\\(s\\)"
  )
  expect_error(
    ome_ct_add(
      x,
      list(type = "rotation", rotation = 1),
      output = "rotated"
    ),
    "type 'rotation' is not supported"
  )
  expect_error(
    ome_ct_add(x, "scale", output = "scaled"),
    "must be a named list with a 'type'"
  )
})

test_that("main metadata is preserved after addition", {
  x <- ome_read(local_example("0.6"))

  # before and after
  before <- multiscale_of(x)
  y <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 4)),
    output = "scaled"
  )
  after <- multiscale_of(y)

  # same metadata elements between before and after
  expect_equal(after$datasets, before$datasets)
  expect_equal(after$name, before$name)
  expect_equal(
    after$coordinateSystems[seq_along(before$coordinateSystems)],
    before$coordinateSystems
  )
  expect_equal(
    after$coordinateTransformations[seq_along(
      before$coordinateTransformations
    )],
    before$coordinateTransformations
  )
  expect_length(after$coordinateSystems, length(before$coordinateSystems) + 1)
  expect_length(
    after$coordinateTransformations,
    length(before$coordinateTransformations) + 1
  )

  # the rest of the metadata and the object are kept
  expect_equal(
    attr(y, "metadata")[names(attr(y, "metadata")) != "ome"],
    attr(x, "metadata")[names(attr(x, "metadata")) != "ome"]
  )
  expect_equal(attr(y, "metadata")$ome$version, attr(x, "metadata")$ome$version)
  expect_identical(class(y), class(x))
  expect_length(y, 5)
  expect_identical(dimnames(y), c("y", "x"))
  expect_identical(attr(y, "version"), attr(x, "version"))
  expect_identical(attr(y, "type"), attr(x, "type"))
})

test_that("the intrinsic coordinate system is the default input", {
  x <- ome_read(generate_image_v06())
  expect_identical(nrow(ome_ct_info(x)), 0L)

  x <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  expect_added(x, "scale", "intrinsic", "aligned")
  expect_identical(ome_cs_info(x)$axes, rep("x,y,c", 2))
})

test_that("the parameters follow the axes of the input", {
  x <- ome_read(generate_image_v06())

  # one value per axis (x, y, c) ...
  y <- ome_ct_add(
    x,
    list(type = "translation", translation = c(10, 20, 5)),
    output = "moved"
  )
  expect_equal(unlist(last_transformation(y)$translation), c(10, 20, 5))

  # ... or per space axis (x, y), the channels are not transformed
  y <- ome_ct_add(
    x,
    list(type = "translation", translation = c(10, 20)),
    output = "moved"
  )
  expect_equal(unlist(last_transformation(y)$translation), c(10, 20, 0))

  y <- ome_ct_add(
    x,
    list(type = "scale", scale = c(2, 4)),
    output = "aligned"
  )
  expect_equal(unlist(last_transformation(y)$scale), c(2, 4, 1))

  expect_error(
    ome_ct_add(x, list(type = "scale", scale = 2), output = "aligned"),
    "'scale' must have 3 value\\(s\\), .*, or 2 for the space axes \\(x, y\\)"
  )
})

# .make_transformation ####

# A coordinate system, as in the metadata
make_cs <- function(name, axes) {
  list(
    name = name,
    axes = lapply(axes, function(axis) list(name = axis, type = "space"))
  )
}

test_that("transformations are serialized for the axes of the input", {
  input <- make_cs("physical", c("y", "x"))
  output <- make_cs("scaled", c("y", "x"))

  x <- .make_transformation(
    list(type = "scale", scale = c(0.5, 0.25)),
    input,
    output
  )
  expect_identical(x$type, "scale")
  expect_identical(unlist(x$scale), c(0.5, 0.25))
  expect_identical(x$input, list(name = "physical"))
  expect_identical(x$output, list(name = "scaled"))

  x <- .make_transformation(
    list(type = "translation", translation = c(10, 20)),
    input,
    output
  )
  expect_identical(x$type, "translation")
  expect_identical(unlist(x$translation), c(10, 20))

  # one row per axis, with a column for the translation
  x <- .make_transformation(
    list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0))),
    input,
    output
  )
  expect_identical(x$type, "affine")
  expect_identical(
    as.character(jsonlite::toJSON(x$affine, auto_unbox = TRUE)),
    "[[0,-1,100],[1,0,0]]"
  )

  x <- .make_transformation(
    list(
      type = "sequence",
      transformations = list(
        list(type = "scale", scale = c(0.5, 0.5)),
        list(type = "translation", translation = c(10, 20))
      )
    ),
    input,
    output
  )
  expect_identical(x$type, "sequence")
  expect_identical(
    vapply(x$transformations, function(member) member$type, character(1)),
    c("scale", "translation")
  )
  expect_identical(unlist(x$transformations[[2]]$translation), c(10, 20))
})

test_that("the parameters can be given for the space axes only", {
  # a coordinate system with a channel between the space axes
  input <- list(
    name = "ycx",
    axes = list(
      list(name = "y", type = "space"),
      list(name = "c", type = "channel"),
      list(name = "x", type = "space")
    )
  )
  output <- input
  output$name <- "out"

  # the other axes are not transformed: 1 for a scale, 0 for a translation
  x <- .make_transformation(
    list(type = "scale", scale = c(2, 3)),
    input,
    output
  )
  expect_identical(unlist(x$scale), c(2, 1, 3))
  x <- .make_transformation(
    list(type = "translation", translation = c(5, 6)),
    input,
    output
  )
  expect_identical(unlist(x$translation), c(5, 0, 6))

  # one value per axis is still accepted
  x <- .make_transformation(
    list(type = "scale", scale = c(2, 4, 3)),
    input,
    output
  )
  expect_identical(unlist(x$scale), c(2, 4, 3))

  # the identity in the rows and columns of the other axes
  x <- .make_transformation(
    list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0))),
    input,
    output
  )
  expect_identical(
    do.call(rbind, lapply(x$affine, unlist)),
    rbind(c(0, 0, -1, 100), c(0, 1, 0, 0), c(1, 0, 0, 0))
  )

  # in a sequence, each transformation is completed
  x <- .make_transformation(
    list(
      type = "sequence",
      transformations = list(
        list(type = "scale", scale = c(2, 3)),
        list(type = "translation", translation = c(5, 6))
      )
    ),
    input,
    output
  )
  expect_identical(unlist(x$transformations[[1]]$scale), c(2, 1, 3))
  expect_identical(unlist(x$transformations[[2]]$translation), c(5, 0, 6))

  # other numbers of values are errors, and say what is expected
  expect_error(
    .make_transformation(list(type = "scale", scale = 2), input, output),
    "must have 3 value\\(s\\), .*, or 2 for the space axes \\(y, x\\), got 1"
  )
  expect_error(
    .make_transformation(
      list(type = "affine", affine = diag(3)),
      input,
      output
    ),
    "'affine' must be a 3 x 4 matrix .*, or a 2 x 3 matrix for the space axes"
  )

  # without space axes, a value per axis is required
  input$axes <- lapply(input$axes, function(axis) {
    axis$type <- "channel"
    axis
  })
  expect_error(
    .make_transformation(list(type = "scale", scale = 2), input, input),
    "must have 3 value\\(s\\), one per axis of 'ycx' \\(y, c, x\\), got 1"
  )
})

test_that("the dimensionality is read from the coordinate systems", {
  # three axes
  input <- make_cs("intrinsic", c("x", "y", "c"))
  output <- make_cs("aligned", c("x", "y", "c"))
  x <- .make_transformation(
    list(type = "scale", scale = c(2, 2, 1)),
    input,
    output
  )
  expect_identical(unlist(x$scale), c(2, 2, 1))
  expect_error(
    .make_transformation(list(type = "scale", scale = c(2, 2)), input, output),
    "must have 3 value\\(s\\)"
  )
  expect_error(
    .make_transformation(
      list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0))),
      input,
      output
    ),
    "'affine' must be a 3 x 4 matrix"
  )

  # input and output have the same number of axes
  expect_error(
    .make_transformation(
      list(type = "scale", scale = c(2, 2)),
      make_cs("physical", c("y", "x")),
      output
    ),
    "input coordinate system 'physical' has 2 axes, but the output 'aligned' has 3"
  )

  # axes are required
  expect_error(
    .make_transformation(
      list(type = "scale", scale = 2),
      list(name = "none", axes = list()),
      list(name = "none", axes = list())
    ),
    "coordinate system 'none' has no axes"
  )
})

test_that("the parameters are arrays, also for a single axis", {
  input <- make_cs("line", "x")
  output <- make_cs("line2", "x")
  json <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE))

  x <- .make_transformation(list(type = "scale", scale = 2), input, output)
  expect_identical(json(x$scale), "[2]")

  x <- .make_transformation(
    list(type = "translation", translation = 3),
    input,
    output
  )
  expect_identical(json(x$translation), "[3]")

  x <- .make_transformation(
    list(type = "affine", affine = matrix(c(2, 5), nrow = 1)),
    input,
    output
  )
  expect_identical(json(x$affine), "[[2,5]]")
})

test_that("invalid transformations are errors", {
  input <- make_cs("physical", c("y", "x"))
  output <- make_cs("scaled", c("y", "x"))
  scale <- list(type = "scale", scale = c(1, 1))
  field <- array(0, dim = c(2, 3, 3))

  invalid <- list(
    list(1:2, "must be a named list with a 'type'"),
    list(list(scale = c(1, 1)), "'type' must be a string"),
    list(list(type = 3), "'type' must be a string"),
    list(
      list(type = "rotation", rotation = 1),
      "type 'rotation' is not supported"
    ),
    list(list(type = "scale"), "'scale' is missing"),
    list(
      list(type = "scale", translation = c(1, 1)),
      "unexpected field\\(s\\)"
    ),
    list(
      list(type = "scale", scale = c(1, 1), input = list(name = "a")),
      "unexpected field\\(s\\) for a scale: 'input'"
    ),
    list(list(type = "identity", scale = c(1, 1)), "Only 'type' is allowed"),
    list(list(type = "mapAxis"), "'mapAxis' is missing"),
    list(list(type = "mapAxis", mapAxis = c(1, 2)), "permutation of 0, 1"),
    list(list(type = "mapAxis", mapAxis = c(0, 0)), "permutation of 0, 1"),
    list(
      list(
        type = "sequence",
        transformations = list(list(type = "mapAxis", mapAxis = c(1, 0)))
      ),
      "a sequence cannot contain a mapAxis"
    ),
    list(
      list(type = "displacements", path = matrix(0, 2, 2)),
      "must be a numeric array with 3 dimensions"
    ),
    list(
      list(type = "displacements", path = field[c(1, 1, 1), , ]),
      "must have 2 displacement components along dimension 1, got 3"
    ),
    list(
      list(type = "displacements", path = list(field, field)),
      "must be a numeric array with 3 dimensions"
    ),
    list(
      list(type = "displacements", path = field, scale = c(1, 1)),
      "Only 'type', 'path' and 'interpolation' are allowed"
    ),
    list(
      list(
        type = "displacements",
        path = field,
        interpolation = "bspline"
      ),
      "'interpolation' must be one of"
    ),
    list(
      list(
        type = "sequence",
        transformations = list(list(type = "displacements", path = field))
      ),
      "a sequence cannot contain a displacements"
    ),
    list(list(type = "scale", scale = c(1, 1, 1)), "must have 2 value\\(s\\)"),
    list(list(type = "scale", scale = c(1, 0)), "greater than 0"),
    list(list(type = "scale", scale = c(1, -1)), "greater than 0"),
    list(list(type = "scale", scale = c(1, NA)), "finite"),
    list(list(type = "scale", scale = c("1", "2")), "numeric vector"),
    list(list(type = "scale", scale = list(1, 1)), "numeric vector"),
    list(list(type = "translation", translation = c(1, Inf)), "finite"),
    list(list(type = "affine", affine = c(1, 0, 0, 0, 1, 0)), "numeric matrix"),
    list(
      list(type = "affine", affine = diag(3)),
      "'affine' must be a 2 x 3 matrix"
    ),
    list(
      list(type = "affine", affine = matrix(c(1, 0, NaN, 0, 1, 0), nrow = 2)),
      "finite"
    ),
    list(
      list(type = "sequence", transformations = list()),
      "must not be empty"
    ),
    # a single transformation has to be wrapped in a list
    list(list(type = "sequence", transformations = scale), "unnamed list"),
    list(
      list(
        type = "sequence",
        transformations = list(list(
          type = "sequence",
          transformations = list(scale)
        ))
      ),
      "transformations\\[\\[1\\]\\]: a sequence cannot contain a sequence"
    ),
    # the location of the invalid transformation is in the message
    list(
      list(
        type = "sequence",
        transformations = list(
          scale,
          list(type = "translation", translation = 1)
        )
      ),
      "transformations\\[\\[2\\]\\]: 'translation' must have 2 value\\(s\\)"
    )
  )
  for (case in invalid) {
    expect_error(.make_transformation(case[[1]], input, output), case[[2]])
  }
})
