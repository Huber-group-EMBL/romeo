#' List the coordinate transformations of an OME-Zarr object
#'
#' Coordinate transformations map a coordinate system to another one. They are
#' only part of the metadata from OME-NGFF 0.6 onwards.
#'
#' @param x An `ome_zarr` object.
#' @inheritParams ome_read
#'
#' @returns A `data.frame` with one row per coordinate transformation: its
#' `type` (e.g. `scale`, `translation`, `sequence`) and the names of its `input`
#' and `output` coordinate systems.
#'
#' @export
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v06.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' x <- ome_read(td)
#' ome_ct_info(x)
#'
#' # the path to the file can also be given
#' ome_ct_info(td)
ome_ct_info <- function(x, s3_client = NULL) {
  if (inherits(x, "ome_zarr")) {
    metadata <- attr(x, "metadata")
    if (is.null(metadata)) {
      stop("The ome_zarr object has no metadata, read it with ome_read()")
    }
  } else {
    metadata <- Rarr::read_zarr_attributes(x, s3_client = s3_client)
  }

  ome_version <- .get_version(metadata) %||% "unknown"
  if (!identical(ome_version, "0.6")) {
    stop(
      "Coordinate systems and transformations require OME-NGFF 0.6, ",
      "found version ",
      ome_version
    )
  }
  multiscale <- .get_scales(metadata, ome_version)

  transformations <- multiscale$coordinateTransformations
  data.frame(
    type = vapply(transformations, function(ct) ct$type, character(1)),
    input = vapply(
      transformations,
      function(ct) .get_ct_reference(ct$input),
      character(1)
    ),
    output = vapply(
      transformations,
      function(ct) .get_ct_reference(ct$output),
      character(1)
    )
  )
}

# The input or output of a transformation is a coordinate system (by name), or
# a coordinate system of another group (by path and name).
#' @keywords internal
.get_ct_reference <- function(reference) {
  if (!is.null(reference$name) && !is.null(reference$path)) {
    paste(reference$path, reference$name, sep = ":")
  } else {
    reference$name %||% reference$path %||% NA_character_
  }
}

# The metadata of an `ome_zarr` object, as read by `ome_read()`.
#' @keywords internal
.get_object_metadata <- function(x) {
  if (!inherits(x, "ome_zarr")) {
    stop("'x' must be an ome_zarr object, as returned by ome_read()")
  }
  metadata <- attr(x, "metadata")
  if (is.null(metadata)) {
    stop("The ome_zarr object has no metadata, read it with ome_read()")
  }
  metadata
}

#' Add a coordinate transformation to an OME-Zarr object
#'
#' Adds a transformation from an existing coordinate system (the `input`) to a
#' new coordinate system (the `output`), which is created with the axes of the
#' `input`. Coordinate transformations are only part of the metadata from
#' OME-NGFF 0.6 onwards.
#'
#' The transformation is added to the metadata of the object, which is returned.
#' The file is not modified.
#'
#' @param x An `ome_zarr` object, as returned by [ome_read()].
#' @param transformation The transformation, a named list with its `type` and
#' parameters. Scale, translation and affine transformations keep the axes of
#' the `input`. Their parameters follow the order of these axes (see
#' [ome_cs_info()]), so axes that should not change (e.g. channels)
#' need a value too (1 for a scale, 0 for a translation). The supported types
#' are:
#' * `list(type = "scale", scale = c(0.5, 0.5))`: scale factors, greater than 0.
#' * `list(type = "translation", translation = c(10, 20))`: offsets.
#' * `list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))`: a
#' matrix with one row per axis and one column per axis plus one, for the
#' translation.
#' * `list(type = "sequence", transformations = list(<transformation>, ...))`:
#' transformations applied in order, that are not sequences.
#' @param output Name of the new coordinate system, it should not exist yet.
#' @param input Name of the coordinate system to transform. By default, the
#' intrinsic coordinate system, i.e. the one the datasets (resolution levels)
#' are transformed to (see [ome_cs_info()]).
#'
#' @returns `x`, with the transformation and the coordinate system added to its
#' metadata.
#'
#' @export
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v06.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' x <- ome_read(td)
#'
#' x <- ome_ct_add(
#'   x,
#'   transformation = list(type = "scale", scale = c(2, 2)),
#'   output = "scaled"
#' )
#' ome_ct_info(x)
#' ome_cs_info(x)
ome_ct_add <- function(
  x,
  transformation,
  output,
  input = NULL
) {
  metadata <- .get_object_metadata(x)
  multiscale <- .parse_multiscale_metadata(metadata)

  # input coordinate system
  input <- input %||% .get_intrinsic_name(multiscale)
  .check_coordinate_system_name(input, "input")
  input_cs <- Find(
    function(cs) identical(cs$name, input),
    multiscale$coordinateSystems
  )
  if (is.null(input_cs)) {
    stop("The input coordinate system '", input, "' does not exist")
  }

  # output coordinate system, it has the axes of the input
  .check_coordinate_system_name(output, "output")
  if (output %in% vapply(multiscale$coordinateSystems, `[[`, "", "name")) {
    stop("The output coordinate system '", output, "' already exists")
  }
  output_cs <- list(name = output, axes = input_cs$axes)

  # transformation
  ct <- .make_transformation(transformation, input_cs, output_cs)

  multiscale$coordinateSystems <- c(
    multiscale$coordinateSystems,
    list(output_cs)
  )
  multiscale$coordinateTransformations <- c(
    multiscale$coordinateTransformations,
    list(ct)
  )

  attr(x, "metadata") <- .write_multiscale_metadata(metadata, multiscale)

  x
}

#' Remove a coordinate transformation from an OME-Zarr object
#'
#' Removes the transformation to a coordinate system, together with this
#' coordinate system. Coordinate transformations are only part of the metadata
#' from OME-NGFF 0.6 onwards.
#'
#' The transformation is removed from the metadata of the object, which is
#' returned. The file is not modified.
#'
#' The intrinsic coordinate system cannot be removed, nor can a coordinate
#' system that is the input of another transformation (remove these first).
#' Transformations to the coordinate system of another group, e.g. the link to
#' a label, cannot be removed either.
#'
#' @param x An `ome_zarr` object, as returned by [ome_read()].
#' @param output Name of the coordinate system the transformation maps to, as
#' listed by [ome_ct_info()].
#'
#' @returns `x`, with the transformation and the coordinate system removed from
#' its metadata.
#'
#' @export
#'
#' @examples
#' omezarrzip <- system.file("extdata",
#'                           "test_ngff_image_v06.ome.zarr.zip",
#'                           package = "romeo")
#' dir.create(td <- tempfile())
#' unzip(omezarrzip, exdir = td)
#' x <- ome_read(td)
#'
#' x <- ome_ct_remove(x, output = "scale")
#' ome_ct_info(x)
#' ome_cs_info(x)
ome_ct_remove <- function(x, output) {
  metadata <- .get_object_metadata(x)
  multiscale <- .parse_multiscale_metadata(metadata)

  .check_coordinate_system_name(output, "output")
  if (identical(output, .get_intrinsic_name(multiscale))) {
    stop("The intrinsic coordinate system '", output, "' cannot be removed")
  }

  # transformations to the coordinate system (of this group)
  transformations <- multiscale$coordinateTransformations
  is_to_output <- vapply(
    transformations,
    function(ct) is.null(ct$output$path) && identical(ct$output$name, output),
    logical(1)
  )
  if (!any(is_to_output)) {
    stop("There is no transformation to the coordinate system '", output, "'")
  }

  # transformations from the coordinate system
  is_from_output <- vapply(
    transformations,
    function(ct) is.null(ct$input$path) && identical(ct$input$name, output),
    logical(1)
  )
  if (any(is_from_output)) {
    dependents <- vapply(
      transformations[is_from_output],
      function(ct) .get_ct_reference(ct$output),
      character(1)
    )
    stop(
      "The coordinate system '",
      output,
      "' is the input of the transformation(s) to: ",
      toString(dependents),
      ". Remove these first"
    )
  }

  # the field is not allowed to be empty
  multiscale$coordinateTransformations <- if (all(is_to_output)) {
    NULL
  } else {
    transformations[!is_to_output]
  }
  multiscale$coordinateSystems <- Filter(
    function(cs) !identical(cs$name, output),
    multiscale$coordinateSystems
  )

  attr(x, "metadata") <- .write_multiscale_metadata(metadata, multiscale)

  x
}

#' @keywords internal
.check_coordinate_system_name <- function(name, argument) {
  if (
    !is.character(name) || length(name) != 1L || is.na(name) || !nzchar(name)
  ) {
    stop("'", argument, "' must be the name of a coordinate system")
  }
}

# Coordinate transformations that can be added to an OME-Zarr file.
.SUPPORTED_TRANSFORMATIONS <- c("scale", "translation", "affine", "sequence")

#' @keywords internal
.make_transformation <- function(
  spec,
  input,
  output,
  where = "transformation",
  nested = FALSE
) {
  if (!is.list(spec) || is.null(names(spec))) {
    .stop_transformation(where, "must be a named list with a 'type'")
  }

  # type
  type <- spec[["type"]]
  if (!is.character(type) || length(type) != 1L || is.na(type)) {
    .stop_transformation(where, "'type' must be a string")
  }
  if (!type %in% .SUPPORTED_TRANSFORMATIONS) {
    .stop_transformation(
      where,
      "type '",
      type,
      "' is not supported, use one of: ",
      toString(.SUPPORTED_TRANSFORMATIONS)
    )
  }
  if (nested && type == "sequence") {
    .stop_transformation(where, "a sequence cannot contain a sequence")
  }

  # dimensionality: both coordinate systems have the same number of axes
  n_input <- length(.get_axis_names(input))
  n_output <- length(.get_axis_names(output))
  if (n_input != n_output) {
    .stop_transformation(
      where,
      "the input coordinate system '",
      input$name,
      "' has ",
      n_input,
      " axes, but the output '",
      output$name,
      "' has ",
      n_output,
      ". Scale, translation and affine transformations keep the axes"
    )
  }

  # fields: the parameters are named as the type (except for a sequence)
  field <- if (type == "sequence") "transformations" else type
  unexpected <- setdiff(names(spec), c("type", field))
  if (length(unexpected)) {
    .stop_transformation(
      where,
      "unexpected field(s) for a ",
      type,
      ": ",
      toString(paste0("'", unexpected, "'")),
      ". Only 'type' and '",
      field,
      "' are allowed"
    )
  }
  value <- spec[[field]]
  if (is.null(value)) {
    .stop_transformation(where, "'", field, "' is missing")
  }

  parameters <- switch(
    type,
    scale = .make_numeric_vector(value, input, where, "scale", positive = TRUE),
    translation = .make_numeric_vector(value, input, where, "translation"),
    affine = .make_affine_matrix(value, input, output, where),
    sequence = .make_sequence(value, input, output, where)
  )
  setNames(
    list(type, parameters, list(name = input$name), list(name = output$name)),
    c("type", field, "input", "output")
  )
}

# names of the axes of a coordinate system, in order
.get_axis_names <- function(coordinate_system) {
  if (!length(coordinate_system$axes)) {
    stop(
      "coordinate system '",
      coordinate_system$name,
      "' has no axes",
      call. = FALSE
    )
  }
  vapply(coordinate_system$axes, function(axis) axis$name, character(1))
}

#' @keywords internal
.make_numeric_vector <- function(x, input, where, name, positive = FALSE) {
  axes <- .get_axis_names(input)
  if (!is.numeric(x) || !is.null(dim(x))) {
    .stop_transformation(where, "'", name, "' must be a numeric vector")
  }
  if (length(x) != length(axes)) {
    .stop_transformation(
      where,
      "'",
      name,
      "' must have ",
      length(axes),
      " value(s), one per axis of '",
      input$name,
      "' (",
      toString(axes),
      "), got ",
      length(x)
    )
  }
  if (!all(is.finite(x))) {
    .stop_transformation(where, "'", name, "' must only contain finite values")
  }
  if (positive && !all(x > 0)) {
    .stop_transformation(
      where,
      "'",
      name,
      "' must only contain values greater than 0"
    )
  }
  as.list(as.numeric(x))
}

#' @keywords internal
.make_affine_matrix <- function(x, input, output, where) {
  n_rows <- length(.get_axis_names(output))
  n_cols <- length(.get_axis_names(input)) + 1L
  if (!is.matrix(x) || !is.numeric(x)) {
    .stop_transformation(where, "'affine' must be a numeric matrix")
  }
  if (nrow(x) != n_rows || ncol(x) != n_cols) {
    .stop_transformation(
      where,
      "'affine' must be a ",
      n_rows,
      " x ",
      n_cols,
      " matrix (one row per axis of '",
      output$name,
      "', one column per axis of '",
      input$name,
      "' and one for the translation), got ",
      nrow(x),
      " x ",
      ncol(x)
    )
  }
  if (!all(is.finite(x))) {
    .stop_transformation(where, "'affine' must only contain finite values")
  }
  # array of rows
  lapply(seq_len(nrow(x)), function(i) as.list(as.numeric(x[i, ])))
}

#' @keywords internal
.make_sequence <- function(x, input, output, where) {
  if (!is.list(x) || !is.null(names(x))) {
    .stop_transformation(
      where,
      "'transformations' must be an unnamed list of transformations (a ",
      "single transformation should be wrapped in list())"
    )
  }
  if (!length(x)) {
    .stop_transformation(where, "'transformations' must not be empty")
  }
  lapply(seq_along(x), function(i) {
    .make_transformation(
      x[[i]],
      input,
      output,
      where = sprintf("%s$transformations[[%d]]", where, i),
      nested = TRUE
    )
  })
}

#' @keywords internal
.stop_transformation <- function(where, ...) {
  stop(where, ": ", ..., call. = FALSE)
}
