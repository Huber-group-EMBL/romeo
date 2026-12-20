# Add a coordinate transformation to an OME-Zarr object

Adds a transformation from an existing coordinate system (the `input`)
to a new coordinate system (the `output`), which is created with the
axes of the `input`. Coordinate transformations are only part of the
metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_ct_add(x, transformation, output, input = NULL)
```

## Arguments

- x:

  An `ome_zarr` object, as returned by
  [`ome_read()`](https://huber-group-embl.github.io/romeo/reference/ome_read.md).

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

`x`, with the transformation and the coordinate system added to its
metadata.

## Details

The transformation is added to the metadata of the object, which is
returned. The file is not modified.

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
