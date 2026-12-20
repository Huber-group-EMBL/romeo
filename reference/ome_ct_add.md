# Add a coordinate transformation to an OME-Zarr file

Adds a transformation from an existing coordinate system (the `input`)
to a new coordinate system (the `output`), which is created with the
axes of the `input`. Coordinate transformations are only part of the
metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_ct_add(path, transformation, output, input = NULL)
```

## Arguments

- path:

  Path to the OME-Zarr file. For the transformations of a label, use the
  path of its group (`<path>/labels/<name>`).

- transformation:

  The transformation, a named list with its `type` and parameters.
  Scale, translation and affine transformations keep the axes of the
  `input`. Their parameters follow the order of these axes (see
  [`ome_cs_info()`](https://huber-group-embl.github.io/romeo/reference/ome_cs_info.md)),
  so axes that should not change (e.g. channels) need a value too (1 for
  a scale, 0 for a translation). The supported types are:

  - `list(type = "scale", scale = c(0.5, 0.5))`: scale factors, greater
    than 0.

  - `list(type = "translation", translation = c(10, 20))`: offsets.

  - `list(type = "affine", affine = rbind(c(0, -1, 100), c(1, 0, 0)))`:
    a matrix with one row per axis and one column per axis plus one, for
    the translation.

  - `list(type = "sequence", transformations = list(<transformation>, ...))`:
    transformations applied in order, that are not sequences.

- output:

  Name of the new coordinate system, it should not exist yet.

- input:

  Name of the coordinate system to transform. By default, the intrinsic
  coordinate system, i.e. the one the datasets (resolution levels) are
  transformed to (see
  [`ome_cs_info()`](https://huber-group-embl.github.io/romeo/reference/ome_cs_info.md)).

## Value

`path`, invisibly.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)

ome_ct_add(
  td,
  transformation = list(type = "scale", scale = c(2, 2)),
  output = "scaled"
)
ome_ct_info(td)
#>          type    input                output
#> 1       scale physical                 scale
#> 2 translation physical           translation
#> 3      affine physical                affine
#> 4    sequence physical              sequence
#> 5    identity physical labels/blobs:physical
#> 6       scale physical                scaled
ome_cs_info(td)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2       scale  y,x     FALSE
#> 3 translation  y,x     FALSE
#> 4      affine  y,x     FALSE
#> 5    sequence  y,x     FALSE
#> 6      scaled  y,x     FALSE
```
