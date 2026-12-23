# Add a coordinate transformation to an OME-Zarr object

Adds a transformation from an existing coordinate system (the `input`)
to a new coordinate system (the `output`). Coordinate transformations
are only part of the metadata from OME-NGFF 0.6 onwards, and of
spatialdata label and image elements.

## Usage

``` r
ome_ct_add(x, transformation, output, input = NULL)
```

## Arguments

- x:

  An object of `ome_zarr` (OME-Zarr) class.

- transformation:

  The transformation, a named list with its `type` and its parameters
  (see Details).

- output:

  Name of the new coordinate system, it should not exist yet.

- input:

  Name of the coordinate system to transform. By default, the intrinsic
  coordinate system, i.e. the one the datasets (resolution levels) are
  transformed to (see
  [`ome_cs_info()`](https://huber-group-embl.github.io/romeo/reference/ome_cs_info.md)).

## Value

An object of `ome_zarr` (OME-Zarr) class.

## Details

The `transformation` is a named list with its `type` and its parameters.
Scale, translation and affine parameters follow the order of the `input`
axes (see
[`ome_cs_info()`](https://huber-group-embl.github.io/romeo/reference/ome_cs_info.md)).
They can also be given for the space axes only: the other axes (e.g.
channels) are then not transformed, they get a scale of 1, a translation
of 0 and the identity in an affine matrix. If `mapAxis` transformation
is performed, the axes of the `input` are reordered.

The supported types are:

- `list(type = "identity")`: no parameters, the coordinates are not
  changed.

- `list(type = "mapAxis", mapAxis = c(1, 0))`: a permutation of the
  axes, the zero-based indices of the `input` axes in the order of the
  `output` axes (e.g. `input` axes y, x give `output` axes x, y).

- `list(type = "scale", scale = c(0.5, 0.5))`: scale factors, greater
  than 0.

- `list(type = "translation", translation = c(10, 20))`: offsets.

- `list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))`: a
  matrix with one row per axis and one column per axis plus one, for the
  translation (for the space axes only: one row per space axis and one
  column per space axis plus one).

- `list(type = "sequence", transformations = list(<transformation>, ...))`:
  transformations applied in order, that are not sequences or mapAxis.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)
x <- ome_read(td)

x <- ome_ct_add(
  x,
  transformation = list(type = "scale", scale = c(2, 2)),
  output = "scaled"
)
ome_ct_info(x)
#>          type    input                output
#> 1       scale physical                 scale
#> 2 translation physical           translation
#> 3      affine physical                affine
#> 4    sequence physical              sequence
#> 5    identity physical labels/blobs:physical
#> 6       scale physical                scaled
ome_cs_info(x)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2       scale  y,x     FALSE
#> 3 translation  y,x     FALSE
#> 4      affine  y,x     FALSE
#> 5    sequence  y,x     FALSE
#> 6      scaled  y,x     FALSE
```
