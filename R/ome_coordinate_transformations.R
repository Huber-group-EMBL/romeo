#' List the coordinate transformations of an OME-Zarr object
#'
#' Coordinate transformations map a coordinate system to another one. They are
#' only part of the metadata from OME-NGFF 0.6 onwards, and of spatialdata
#' label and image elements.
#'
#' @param x An object of `ome_zarr` (OME-Zarr) class.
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
ome_ct_info <- function(x) {
  multiscale <- .parse_coordinate_metadata(.get_object_metadata(x))$multiscale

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

# The input or output of a transformation is a coordinate system (by name, as a
# string or an object), or a coordinate system of another group (by path and
# name).
#' @keywords internal
.get_ct_reference <- function(reference) {
  if (is.character(reference)) {
    return(reference)
  }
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

# The multiscale metadata, its coordinate systems and the intrinsic one. They
# are listed in OME-NGFF 0.6, and are the inputs and outputs of the
# transformations in spatialdata elements.
#' @keywords internal
.parse_coordinate_metadata <- function(metadata) {
  ome_version <- .get_version(metadata) %||% "unknown"

  if (identical(ome_version, "0.5-dev-spatialdata")) {
    multiscale <- .get_scales(metadata, ome_version)
    systems <- .get_cs_spatialdata(multiscale)
    intrinsic <- systems[[1]]$name
  } else {
    multiscale <- .parse_multiscale_metadata(metadata)
    systems <- multiscale$coordinateSystems
    intrinsic <- .get_intrinsic_name(multiscale)
  }

  list(multiscale = multiscale, systems = systems, intrinsic = intrinsic)
}

#' Add a coordinate transformation to an OME-Zarr object
#'
#' Adds a transformation from an existing coordinate system (the `input`) to a
#' new coordinate system (the `output`). Coordinate transformations are only
#' part of the metadata from OME-NGFF 0.6 onwards, and of spatialdata label and
#' image elements.
#'
#' @param x An object of `ome_zarr` (OME-Zarr) class.
#' @param transformation The transformation, a named list with its `type` and
#' its parameters (see Details).
#' @param output Name of the new coordinate system, it should not exist yet.
#' @param input Name of the coordinate system to transform. By default, the
#' intrinsic coordinate system, i.e. the one the datasets (resolution levels)
#' are transformed to (see [ome_cs_info()]).
#'
#' @returns An object of `ome_zarr` (OME-Zarr) class.
#'
#' @details
#' The `transformation` is a named list with its `type` and its parameters.
#' Scale, translation and affine parameters follow the order of the
#' `input` axes (see [ome_cs_info()]). They can also be given for the space
#' axes only: the other axes (e.g. channels) are then not transformed, they get
#' a scale of 1, a translation of 0 and the identity in an affine matrix.
#' If `mapAxis` transformation is performed, the axes of the `input` are
#' reordered.
#'
#' The supported types are:
#' * `list(type = "identity")`: no parameters, the coordinates are not changed.
#' * `list(type = "mapAxis", mapAxis = c(1, 0))`: a permutation of the axes,
#' the zero-based indices of the `input` axes in the order of the `output` axes
#' (e.g. `input` axes y, x give `output` axes x, y).
#' * `list(type = "scale", scale = c(0.5, 0.5))`: scale factors, greater than 0.
#' * `list(type = "translation", translation = c(10, 20))`: offsets.
#' * `list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))`: a
#' matrix with one row per axis and one column per axis plus one, for the
#' translation (for the space axes only: one row per space axis and one column
#' per space axis plus one).
#' * `list(type = "sequence", transformations = list(<transformation>, ...))`:
#' transformations applied in order, that are not sequences, mapAxis or
#' displacements.
#' * `list(type = "displacements", path = <array>)`: a displacement
#' field (experimental). See
#' [coordinate transformations](https://ngff.openmicroscopy.org/specifications/0.6/index.html#coordinatetransformations-metadata)
#' for more information on NGFF v0.6 coordinate transformations.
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
  parsed <- .parse_coordinate_metadata(metadata)
  multiscale <- parsed$multiscale
  is_spatialdata <- identical(.get_version(metadata), "0.5-dev-spatialdata")

  # input coordinate system
  input <- input %||% parsed$intrinsic
  .check_coordinate_system_name(input, "input")
  input_cs <- Find(
    function(cs) identical(cs$name, input),
    parsed$systems
  )
  if (is.null(input_cs)) {
    stop("The input coordinate system '", input, "' does not exist")
  }

  # output coordinate system, it has the axes of the input
  .check_coordinate_system_name(output, "output")
  if (output %in% vapply(parsed$systems, `[[`, "", "name")) {
    stop("The output coordinate system '", output, "' already exists")
  }
  output_cs <- list(name = output, axes = input_cs$axes)

  # transformation
  ct <- .make_transformation(transformation, input_cs, output_cs)

  if (is_spatialdata && identical(ct$type, "displacements")) {
    stop("Displacements are not supported for spatialdata elements")
  }

  # a mapAxis reorders the axes
  if (identical(ct$type, "mapAxis")) {
    output_cs$axes <- input_cs$axes[unlist(ct$mapAxis) + 1L]
  }

  if (is_spatialdata) {
    ct$input <- input_cs
    ct$output <- output_cs
  } else {
    multiscale$coordinateSystems <- c(
      multiscale$coordinateSystems,
      list(output_cs)
    )
  }
  multiscale$coordinateTransformations <- c(
    multiscale$coordinateTransformations,
    list(ct)
  )

  attr(x, "metadata") <- .update_multiscale_metadata(metadata, multiscale)

  x
}

#' Remove a coordinate transformation from an OME-Zarr object
#'
#' Removes the transformation to a coordinate system (the `output`), from any
#' coordinate system or only from the `input`. The coordinate system is removed
#' with its last transformation. Coordinate transformations are only part of the
#' metadata from OME-NGFF 0.6 onwards, and of spatialdata label and image
#' elements.
#'
#' @param x An object of `ome_zarr` (OME-Zarr) class.
#' @param output Name of the coordinate system the transformation maps to, as
#' listed by [ome_ct_info()].
#' @param input Name of the coordinate system the transformation maps from, as
#' listed by [ome_ct_info()]. By default, the transformations to `output` from
#' any coordinate system are removed.
#'
#' @returns An object of `ome_zarr` (OME-Zarr) class.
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
ome_ct_remove <- function(x, output, input = NULL) {
  metadata <- .get_object_metadata(x)
  parsed <- .parse_coordinate_metadata(metadata)
  multiscale <- parsed$multiscale
  is_spatialdata <- identical(.get_version(metadata), "0.5-dev-spatialdata")

  .check_coordinate_system_name(output, "output")
  if (!is.null(input)) {
    .check_coordinate_system_name(input, "input")
  }
  if (identical(output, parsed$intrinsic)) {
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

  # the transformations to remove: from the input, by default from any
  # coordinate system
  is_removed <- is_to_output
  if (!is.null(input)) {
    is_from_input <- vapply(
      transformations,
      function(ct) is.null(ct$input$path) && identical(ct$input$name, input),
      logical(1)
    )
    is_removed <- is_to_output & is_from_input
    if (!any(is_removed)) {
      stop(
        "There is no transformation from the coordinate system '",
        input,
        "' to '",
        output,
        "'"
      )
    }
  }

  # the coordinate system is removed with its last transformation, then it
  # cannot be the input of other transformations
  is_last <- !any(is_to_output & !is_removed)
  is_from_output <- vapply(
    transformations,
    function(ct) is.null(ct$input$path) && identical(ct$input$name, output),
    logical(1)
  )
  if (is_last && any(is_from_output)) {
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
  multiscale$coordinateTransformations <- if (all(is_removed)) {
    NULL
  } else {
    transformations[!is_removed]
  }

  # the coordinate systems are listed in the metadata, except for spatialdata
  if (!is_spatialdata && is_last) {
    multiscale$coordinateSystems <- Filter(
      function(cs) !identical(cs$name, output),
      multiscale$coordinateSystems
    )
  }

  attr(x, "metadata") <- .update_multiscale_metadata(metadata, multiscale)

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
.SUPPORTED_TRANSFORMATIONS <- c(
  "identity",
  "mapAxis",
  "scale",
  "translation",
  "affine",
  "sequence",
  "displacements"
)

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
  # a mapAxis in a sequence would reorder the axes of the next transformations,
  # a displacement field is only kept for the top-level transformation
  if (nested && type %in% c("sequence", "mapAxis", "displacements")) {
    .stop_transformation(where, "a sequence cannot contain a ", type)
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

  # fields: the parameters are named as the type (except for a sequence and
  # displacements), an identity has none, displacements also have an
  # interpolation
  field <- switch(
    type,
    identity = NULL,
    sequence = "transformations",
    displacements = "path",
    type
  )
  allowed <- c(
    "type",
    field,
    if (identical(type, "displacements")) "interpolation"
  )
  unexpected <- setdiff(names(spec), allowed)
  if (length(unexpected)) {
    allowed <- paste0("'", allowed, "'")
    .stop_transformation(
      where,
      "unexpected field(s) for a ",
      type,
      ": ",
      toString(paste0("'", unexpected, "'")),
      if (length(allowed) == 1L) {
        ". Only 'type' is allowed"
      } else {
        paste0(
          ". Only ",
          toString(allowed[-length(allowed)]),
          " and ",
          allowed[length(allowed)],
          " are allowed"
        )
      }
    )
  }
  if (is.null(field)) {
    return(list(
      type = type,
      input = list(name = input$name),
      output = list(name = output$name)
    ))
  }
  value <- spec[[field]]
  if (is.null(value)) {
    .stop_transformation(where, "'", field, "' is missing")
  }
  if (identical(type, "displacements")) {
    return(.make_displacements(spec, input, output, where))
  }

  parameters <- switch(
    type,
    mapAxis = .make_axis_map(value, input, where),
    scale = .make_numeric_vector(
      value,
      input,
      where,
      "scale",
      neutral = 1,
      positive = TRUE
    ),
    translation = .make_numeric_vector(
      value,
      input,
      where,
      "translation",
      neutral = 0
    ),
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

# Which axes of a coordinate system are space axes. Parameters can be given for
# these only: the other axes (e.g. channels) are not transformed.
.is_space_axis <- function(coordinate_system) {
  vapply(
    coordinate_system$axes,
    function(axis) identical(axis$type, "space"),
    logical(1)
  )
}

#' @keywords internal
.make_numeric_vector <- function(
  x,
  input,
  where,
  name,
  neutral,
  positive = FALSE
) {
  axes <- .get_axis_names(input)
  is_space <- .is_space_axis(input)
  if (!is.numeric(x) || !is.null(dim(x))) {
    .stop_transformation(where, "'", name, "' must be a numeric vector")
  }
  # one value per axis, or per space axis (the others have the neutral value)
  space_only <- any(is_space) &&
    length(x) == sum(is_space) &&
    length(x) != length(axes)
  if (length(x) != length(axes) && !space_only) {
    message <- paste0(
      "'",
      name,
      "' must have ",
      length(axes),
      " value(s), one per axis of '",
      input$name,
      "' (",
      toString(axes),
      ")"
    )
    if (any(is_space) && !all(is_space)) {
      message <- paste0(
        message,
        ", or ",
        sum(is_space),
        " for the space axes (",
        toString(axes[is_space]),
        ")"
      )
    }
    .stop_transformation(where, message, ", got ", length(x))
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
  if (space_only) {
    values <- rep(neutral, length(axes))
    values[is_space] <- x
    x <- values
  }
  as.list(as.numeric(x))
}

# a permutation of the zero-based indices of the input axes
#' @keywords internal
.make_axis_map <- function(x, input, where) {
  indices <- seq_along(.get_axis_names(input)) - 1L
  if (
    !is.numeric(x) ||
      !is.null(dim(x)) ||
      length(x) != length(indices) ||
      !setequal(x, indices)
  ) {
    .stop_transformation(
      where,
      "'mapAxis' must be a permutation of ",
      toString(indices),
      ", the zero-based indices of the axes of '",
      input$name,
      "' (",
      toString(.get_axis_names(input)),
      ")"
    )
  }
  as.list(as.integer(x))
}

#' @keywords internal
.make_affine_matrix <- function(x, input, output, where) {
  axes <- .get_axis_names(input)
  n_rows <- length(.get_axis_names(output))
  n_cols <- length(axes) + 1L
  is_space <- .is_space_axis(input)
  n_space <- sum(is_space)
  if (!is.matrix(x) || !is.numeric(x)) {
    .stop_transformation(where, "'affine' must be a numeric matrix")
  }
  # one row per axis, or per space axis (the others are not transformed)
  space_only <- n_space > 0 &&
    n_space < length(axes) &&
    nrow(x) == n_space &&
    ncol(x) == n_space + 1L
  if (!space_only && (nrow(x) != n_rows || ncol(x) != n_cols)) {
    message <- paste0(
      "'affine' must be a ",
      n_rows,
      " x ",
      n_cols,
      " matrix (one row per axis of '",
      output$name,
      "', one column per axis of '",
      input$name,
      "' and one for the translation)"
    )
    if (n_space > 0 && n_space < length(axes)) {
      message <- paste0(
        message,
        ", or a ",
        n_space,
        " x ",
        n_space + 1L,
        " matrix for the space axes (",
        toString(axes[is_space]),
        ")"
      )
    }
    .stop_transformation(where, message, ", got ", nrow(x), " x ", ncol(x))
  }
  if (!all(is.finite(x))) {
    .stop_transformation(where, "'affine' must only contain finite values")
  }
  if (space_only) {
    # the other axes are kept as they are
    full <- cbind(diag(length(axes)), 0)
    space <- which(is_space)
    full[space, space] <- x[, seq_along(space), drop = FALSE]
    full[space, ncol(full)] <- x[, ncol(x)]
    x <- full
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

# A displacement field is an array with one dimension per axis of the input and
# one for the displacement vectors: the first, or after the time axis. Until it
# is written to disk, the array itself is kept as the `path` of the
# transformation.
#' @keywords internal
.make_displacements <- function(spec, input, output, where) {
  axes <- .get_axis_names(input)
  n <- length(axes)
  types <- vapply(input$axes, function(axis) axis$type %||% "", character(1))
  vector_dim <- match("time", types, nomatch = 0L) + 1L

  # a single resolution level
  field <- spec$path
  if (!is.numeric(field) || length(dim(field)) != n + 1L) {
    .stop_transformation(
      where,
      "'path' must be a numeric array with ",
      n + 1L,
      " dimensions, one per axis of '",
      input$name,
      "' (",
      toString(axes),
      ") and one for the displacement vectors"
    )
  }
  if (dim(field)[vector_dim] != n) {
    .stop_transformation(
      where,
      "'path' must have ",
      n,
      " displacement components along dimension ",
      vector_dim,
      ", got ",
      dim(field)[vector_dim]
    )
  }
  if (!all(is.finite(field))) {
    .stop_transformation(
      where,
      "'path' must only contain finite values"
    )
  }

  interpolation <- spec$interpolation
  methods <- c("nearest", "linear", "cubic")
  if (
    !is.null(interpolation) &&
      (!is.character(interpolation) ||
         length(interpolation) != 1L ||
         !interpolation %in% methods)
  ) {
    .stop_transformation(
      where,
      "'interpolation' must be one of: ",
      toString(methods)
    )
  }

  # the interpolation is linear by default
  Filter(
    Negate(is.null),
    list(
      type = "displacements",
      path = field,
      interpolation = interpolation,
      input = list(name = input$name),
      output = list(name = output$name)
    )
  )
}

#' @keywords internal
.stop_transformation <- function(where, ...) {
  stop(where, ": ", ..., call. = FALSE)
}
