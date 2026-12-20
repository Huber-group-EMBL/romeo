#' @importFrom Rarr read_zarr_array read_zarr_attributes
NULL

# write ####

.write_ome_metadata <- function(
  path,
  image,
  scalefactors,
  version,
  axes,
  type,
  label_metadata
) {
  meta <- list()

  # version
  if (version == "0.4") {
    meta[["version"]] <- version
  }

  # axes (from 0.6, they are part of the coordinate systems)
  if (version == "0.6") {
    meta[["coordinateSystems"]] <- .make_coordinate_systems(axes)
  } else {
    meta[["axes"]] <- .make_axes_meta(axes)
  }

  # coordinate transformations (from 0.6, only the ones of the datasets)
  if (version != "0.6") {
    meta[["coordinateTransformations"]] <- .make_empty_ct(axes)
  }

  # datasets
  meta[["datasets"]] <- .make_datasets(scalefactors, axes, version)

  # multiscales
  meta <- list(multiscales = list(meta))

  # image-label
  if (type == "label") {
    meta <- c(
      meta,
      .make_label_metadata(
        label_metadata = label_metadata,
        version = version
      )
    )
  }

  # version meta
  if (version %in% c("0.5", "0.6")) {
    meta <- list(
      ome = c(meta, list(version = version))
    )
  }

  # update json list
  Rarr::write_zarr_attributes(
    zarr_path = path,
    new.zattrs = meta,
    zarr_version = .set_zarr_format(version),
    overwrite = TRUE
  )
}

.write_label_group_metadata <- function(path, name, version) {
  meta <- list(labels = list(name))
  if (version %in% c("0.5", "0.6")) {
    meta <- list(ome = c(list(version = version), meta))
  }
  Rarr::write_zarr_attributes(
    file.path(path, "labels"),
    meta,
    zarr_version = .set_zarr_format(version)
  )
}

# From 0.6, the intrinsic coordinate system of an image is linked to the one of
# its label (nested in `labels/<name>`) with an identity transformation.
.write_label_link <- function(path, name) {
  multiscale <- .read_multiscale_metadata(path)
  label_path <- file.path("labels", name)
  link <- list(
    type = "identity",
    input = list(name = .get_intrinsic_name(multiscale)),
    output = list(name = .INTRINSIC_CS, path = label_path)
  )

  # writing a label again replaces its link
  transformations <- Filter(
    function(ct) !identical(ct$output$path, label_path),
    multiscale$coordinateTransformations
  )
  multiscale$coordinateTransformations <- c(transformations, list(link))

  # Rarr merges the new attributes with the existing ones, which cannot replace
  # existing arrays (e.g. multiscales). Hence, we first remove them.
  group_attributes <- Rarr::read_zarr_attributes(path)
  group_attributes[["ome"]][["multiscales"]][[1]] <- multiscale
  zarr_version <- .set_zarr_format("0.6")
  Rarr::write_zarr_attributes(
    path,
    list(ome = NULL),
    zarr_version = zarr_version
  )
  Rarr::write_zarr_attributes(
    path,
    group_attributes,
    zarr_version = zarr_version
  )
}

.make_label_metadata <- function(label_metadata, version) {
  # add image-label (the version is in it up to 0.4, and in ome from 0.5)
  meta <- list(
    `image-label` = if (version == "0.4") {
      list(version = version)
    } else {
      setNames(list(), character(0))
    }
  )

  if (is.null(label_metadata)) {
    return(meta)
  }

  # check names
  lm_names <- c("properties", "colors", "source")
  if (!all(names(label_metadata) %in% lm_names)) {
    stop(
      "Label metadata should only include: ",
      toString(lm_names)
    )
  }

  # check source
  if ("source" %in% names(label_metadata)) {
    if (
      !is.null(label_metadata$source) &&
        !"image" %in% names(label_metadata$source)
    ) {
      stop("'source' should include 'image' with a path")
    }
  } else {
    label_metadata <- c(
      label_metadata,
      list(source = list(image = "../../"))
    )
  }

  # check colors
  if (!is.null(label_metadata$colors)) {
    colors <- vapply(
      label_metadata$colors,
      function(lm) {
        .check_label_value(lm)
        if (!is.null(lm[["rgba"]])) {
          if (!is.list(lm[["rgba"]]) || !.is_rgba(lm[["rgba"]])) {
            stop("rgba should be a list of four uint8 [0,255] entries")
          }
        }
        lm[["label-value"]]
      },
      numeric(1)
    )
    if (anyDuplicated(colors)) {
      stop("label values should be unique!")
    }
  }

  # check properties
  if (!is.null(label_metadata$properties)) {
    props <- vapply(
      label_metadata$properties,
      function(lm) {
        .check_label_value(lm)
        lm[["label-value"]]
      },
      numeric(1)
    )
    if (anyDuplicated(props)) {
      stop("label values should be unique!")
    }
  }

  # append label metadata
  meta[["image-label"]] <- c(meta[["image-label"]], label_metadata)

  meta
}

#' @keywords internal
.write_multiscale_metadata <- function(path, multiscale) {
  group_attributes <- Rarr::read_zarr_attributes(path)
  group_attributes[["ome"]][["multiscales"]][[1]] <- multiscale
  zarr_version <- .set_zarr_format("0.6")
  Rarr::write_zarr_attributes(
    path,
    list(ome = NULL),
    zarr_version = zarr_version
  )
  Rarr::write_zarr_attributes(
    path,
    group_attributes,
    zarr_version = zarr_version
  )
}


# auxiliary ####

#' .get_valid_axes
#'
#' Get validated axes
#'
#' @inheritParams ome_write
#'
#' @noRd
.get_valid_axes <- function(
  image,
  axes
) {
  # We can guess axes for images, labels if 2D (with/without channels)
  ndim <- length(dim(image))
  if (is.null(axes)) {
    if (ndim %in% c(2, 3)) {
      axes <- c("x", "y", if (ndim == 3) "c" else NULL)
    } else {
      stop(
        "axes must be provided. Can't be guessed beyond 2D images ",
        "with or without channels!",
        call. = FALSE
      )
    }
  } else {
    if (is.character(axes) && length(axes) == 1L) {
      axes <- strsplit(axes, "", fixed = TRUE)[[1]]
    }
    if (length(axes) != ndim) {
      stop(
        sprintf(
          "axes length (%d) must match number of dimensions (%d)",
          length(axes),
          ndim
        ),
        call. = FALSE
      )
    }
  }

  # axes length should match # of dim
  if (!is.null(ndim) && length(axes) != ndim) {
    stop(
      sprintf(
        "axes length (%d) must match number of dimensions (%d)",
        length(axes),
        ndim
      ),
      call. = FALSE
    )
  }

  # invalid axes
  diff_axes <- setdiff(axes, .DEFAULT_AXES)
  if (length(diff_axes)) {
    stop("Some axes are invalid: ", paste(diff_axes, collapse = ","))
  }

  # duplicated axes
  ind_dup <- which(table(axes) > 1)
  if (length(ind_dup)) {
    stop(
      "Duplicated axes are detected: ",
      paste(names(ind_dup), collapse = ",")
    )
  }

  axes
}

.make_axes_meta <- function(axes) {
  lapply(axes, \(.) {
    if (. == "t") {
      list(name = ., type = "time", unit = "millisecond")
    } else if (. == "c") {
      list(name = ., type = "channel")
    } else {
      list(name = ., type = "space")
    }
  })
}

.make_coordinate_systems <- function(axes) {
  list(
    list(
      name = .INTRINSIC_CS,
      axes = .make_axes_meta(axes)
    )
  )
}

.make_datasets <- function(scalefactors, axes, version) {
  paths <- as.character(seq(0, length(scalefactors)))
  scalefactors <- c(1, cumprod(scalefactors))
  mapply(
    \(p, s) {
      ct <- list(
        scale = vapply(
          axes,
          \(.) {
            if (. %in% c("c", "t")) 1 else as.numeric(s)
          },
          numeric(1)
        ),
        type = "scale"
      )
      # from 0.6, a transformation maps the dataset to a coordinate system
      if (version == "0.6") {
        ct[["input"]] <- list(path = p)
        ct[["output"]] <- list(name = .INTRINSIC_CS)
      }
      list(
        coordinateTransformations = list(ct),
        path = p
      )
    },
    paths,
    scalefactors,
    USE.NAMES = FALSE,
    SIMPLIFY = FALSE
  )
}

.make_empty_ct <- function(axes) {
  list(
    list(
      scale = vapply(
        axes,
        \(.) {
          if (. == "c") {
            1
          } else if (. == "t") {
            0.1
          } else {
            1
          }
        },
        numeric(1)
      ),
      type = "scale"
    )
  )
}

# utils ####

.check_scalefactors <- function(sf) {
  msg <- "scale factors should be non-NA values higher than 1."
  if (anyNA(sf)) {
    stop(msg)
  }
  if (length(sf) < 1) {
    stop(msg)
  }
  if (!all(is.numeric(sf))) {
    stop(msg)
  }
  if (any(sf < 1)) {
    stop(msg)
  }
}

.check_label_value <- function(lmv) {
  if (is.null(lmv$`label-value`)) {
    stop("colors and properties in label metadata should include 'label-value'")
  }
  lmv <- suppressWarnings(as.numeric(lmv$`label-value`))
  if (!.is_whole_number(lmv)) {
    stop("label-value should be a non-zero integer")
  }
}

.is_rgba <- function(x) {
  x <- unlist(x, use.names = FALSE)
  is.numeric(x) &&
    all(is.finite(x)) &&
    all(x >= 0 & x <= 255) &&
    all(x == floor(x)) &&
    length(x) == 4
}

.is_whole_number <- function(x) {
  !is.na(x) &&
    is.numeric(x) &&
    is.finite(x) &&
    (x %% 1 == 0)
}

.is_label_name <- function(x) {
  is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x)
}
