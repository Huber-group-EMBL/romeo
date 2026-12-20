# The last transformation is the added one, its output coordinate system exists
# and has the axes of its input, and the file is still valid.
expect_added <- function(path, type, input, output, valid = "image") {
  transformations <- ome_coordinate_transformations(path)
  expect_identical(
    as.list(transformations[nrow(transformations), ]),
    list(type = type, input = input, output = output)
  )

  systems <- ome_coordinate_systems(path)
  expect_identical(
    systems$axes[systems$name == output],
    systems$axes[systems$name == input]
  )
  expect_false(systems$intrinsic[systems$name == output])

  expect_identical(ome_validate(path), valid)
}

# the last transformation, as in the metadata
last_transformation <- function(path) {
  transformations <- .read_multiscale_metadata(path)$coordinateTransformations
  transformations[[length(transformations)]]
}

# adding transformations ####

test_that("a scale is added", {
  td <- local_example_v06()

  expect_invisible(
    ome_add_coordinate_transformation(
      td,
      list(type = "scale", scale = c(2, 4)),
      output = "scaled"
    )
  )
  expect_added(td, "scale", "physical", "scaled")
  expect_equal(unlist(last_transformation(td)$scale), c(2, 4))
})

test_that("a translation is added", {
  td <- local_example_v06()

  ome_add_coordinate_transformation(
    td,
    list(type = "translation", translation = c(10, -20)),
    output = "moved"
  )
  expect_added(td, "translation", "physical", "moved")
  expect_equal(unlist(last_transformation(td)$translation), c(10, -20))
})

test_that("an affine transformation is added", {
  td <- local_example_v06()
  affine <- rbind(c(0, -1, 100), c(1, 0, 0))

  ome_add_coordinate_transformation(
    td,
    list(type = "affine", affine = affine),
    output = "rotated"
  )
  expect_added(td, "affine", "physical", "rotated")
  expect_equal(
    do.call(rbind, lapply(last_transformation(td)$affine, unlist)),
    affine
  )
})

test_that("a sequence is added", {
  td <- local_example_v06()
  sequence <- list(
    type = "sequence",
    transformations = list(
      list(type = "scale", scale = c(0.5, 0.5)),
      list(type = "translation", translation = c(1, 2)),
      list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))
    )
  )

  ome_add_coordinate_transformation(td, sequence, output = "chained")
  expect_added(td, "sequence", "physical", "chained")

  members <- last_transformation(td)$transformations
  expect_identical(
    vapply(members, function(member) member$type, character(1)),
    c("scale", "translation", "affine")
  )
  expect_equal(unlist(members[[1]]$scale), c(0.5, 0.5))
  expect_equal(unlist(members[[2]]$translation), c(1, 2))
})

test_that("a sequence of a single transformation is added", {
  td <- local_example_v06()
  sequence <- list(
    type = "sequence",
    transformations = list(list(type = "scale", scale = c(2, 2)))
  )

  ome_add_coordinate_transformation(td, sequence, output = "chained")
  expect_added(td, "sequence", "physical", "chained")
  expect_length(last_transformation(td)$transformations, 1)
})

test_that("a transformation is added from another coordinate system", {
  td <- local_example_v06()
  
  # from an existing one
  ome_add_coordinate_transformation(
    td,
    list(type = "scale", scale = c(2, 2)),
    output = "scaled",
    input = "translation"
  )
  expect_added(td, "scale", "translation", "scaled")
  
  # from an added one
  ome_add_coordinate_transformation(
    td,
    list(type = "translation", translation = c(1, 1)),
    output = "moved",
    input = "scaled"
  )
  expect_added(td, "translation", "scaled", "moved")
})

test_that("a transformation is added to a label", {
  td <- local_example_v06()
  blobs <- file.path(td, "labels/blobs")
  expect_identical(nrow(ome_coordinate_transformations(blobs)), 0L)
  
  ome_add_coordinate_transformation(
    blobs,
    list(type = "translation", translation = c(5, 5)),
    output = "shifted"
  )
  expect_added(blobs, "translation", "physical", "shifted", valid = "label")
  expect_identical(nrow(ome_coordinate_transformations(blobs)), 1L)
  
  # the image is not modified
  expect_identical(nrow(ome_coordinate_transformations(td)), 5L)
})

# possible errors after addition ####

test_that("adding transformations requires OME-NGFF 0.6", {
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
      ome_add_coordinate_transformation(
        td,
        list(type = "scale", scale = c(1, 1)),
        output = "scaled"
      ),
      paste0("require OME-NGFF 0.6, found version ", names(older)[i])
    )
  }
})

# TODO: update when the coordinate transformations of spatialdata elements
# (0.5-dev-spatialdata) are supported
test_that("transformations of spatialdata elements cannot be added yet", {
  skip_if_not_installed("spatialdataR")
  
  blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
  elements <- c(
    file.path(blobs, "images", "blobs_multiscale_image"),
    file.path(blobs, "labels", "blobs_multiscale_labels")
  )
  for (element in elements) {
    expect_error(
      ome_add_coordinate_transformation(
        element,
        list(type = "scale", scale = c(1, 1)),
        output = "scaled"
      ),
      "require OME-NGFF 0.6, found version 0.5-dev-spatialdata"
    )
  }
})

read_zarr_json <- function(path) {
  file <- file.path(path, "zarr.json")
  readBin(file, "raw", file.size(file))
}

test_that("invalid coordinate systems", {
  td <- local_example_v06()
  before <- read_zarr_json(td)
  scale <- list(type = "scale", scale = c(2, 2))

  expect_error(
    ome_add_coordinate_transformation(
      td,
      scale,
      output = "scaled",
      input = "nope"
    ),
    "input coordinate system 'nope' does not exist"
  )
  expect_error(
    ome_add_coordinate_transformation(td, scale, output = "scale"),
    "output coordinate system 'scale' already exists"
  )
  # the input cannot be the output
  expect_error(
    ome_add_coordinate_transformation(td, scale, output = "physical"),
    "output coordinate system 'physical' already exists"
  )

  # names are strings
  for (name in list(1, NA_character_, "", c("a", "b"))) {
    expect_error(
      ome_add_coordinate_transformation(td, scale, output = name),
      "'output' must be the name of a coordinate system"
    )
    expect_error(
      ome_add_coordinate_transformation(
        td,
        scale,
        output = "scaled",
        input = name
      ),
      "'input' must be the name of a coordinate system"
    )
  }
  expect_error(
    ome_add_coordinate_transformation(td, scale, output = NULL),
    "'output' must be the name of a coordinate system"
  )
  expect_error(ome_add_coordinate_transformation(td, scale), "output")

  expect_identical(read_zarr_json(td), before)
})

test_that("invalid coordinate transformations", {
  td <- local_example_v06()
  before <- read_zarr_json(td)

  expect_error(
    ome_add_coordinate_transformation(
      td,
      list(type = "scale", scale = c(1, 1, 1)),
      output = "scaled"
    ),
    "'scale' must have 2 value\\(s\\)"
  )
  expect_error(
    ome_add_coordinate_transformation(
      td,
      list(type = "rotation", rotation = 1),
      output = "rotated"
    ),
    "type 'rotation' is not supported"
  )
  expect_error(
    ome_add_coordinate_transformation(td, "scale", output = "scaled"),
    "must be a named list with a 'type'"
  )

  expect_identical(read_zarr_json(td), before)
})

test_that("main metadata is preserved after addition", {
  td <- local_example_v06()
  
  # before and after
  before <- .read_multiscale_metadata(td)
  ome_add_coordinate_transformation(
    td,
    list(type = "scale", scale = c(2, 4)),
    output = "scaled"
  )
  after <- .read_multiscale_metadata(td)
  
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
  
  # still readable
  x <- ome_read(td)
  expect_length(x, 5)
  expect_identical(dimnames(x), c("y", "x"))
})

test_that("the intrinsic coordinate system is the default input", {
  td <- local_image_v06()
  expect_identical(nrow(ome_coordinate_transformations(td)), 0L)
  
  ome_add_coordinate_transformation(
    td,
    list(type = "scale", scale = c(2, 2, 1)),
    output = "aligned"
  )
  expect_added(td, "scale", "intrinsic", "aligned")
  expect_identical(ome_coordinate_systems(td)$axes, rep("x,y,c", 2))
  
  # a label written afterwards is linked, and the transformation is kept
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

test_that("the parameters follow the axes of the input", {
  td <- local_image_v06()
  
  expect_error(
    ome_add_coordinate_transformation(
      td,
      list(type = "scale", scale = c(2, 2)),
      output = "aligned"
    ),
    "'scale' must have 3 value\\(s\\), one per axis of 'intrinsic' \\(x, y, c\\)"
  )
  ome_add_coordinate_transformation(
    td,
    list(type = "translation", translation = c(10, 20, 0)),
    output = "moved"
  )
  expect_equal(unlist(last_transformation(td)$translation), c(10, 20, 0))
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
