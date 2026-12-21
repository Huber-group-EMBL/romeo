# Remove a coordinate transformation from an OME-Zarr object

Removes the transformation to a coordinate system (the `output`), from
any coordinate system or only from the `input`. The coordinate system is
removed with its last transformation. Coordinate transformations are
only part of the metadata from OME-NGFF 0.6 onwards, and of spatialdata
label and image elements.

## Usage

``` r
ome_ct_remove(x, output, input = NULL)
```

## Arguments

- x:

  An object of `ome_zarr` (OME-Zarr) class.

- output:

  Name of the coordinate system the transformation maps to, as listed by
  [`ome_ct_info()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_info.md).

- input:

  Name of the coordinate system the transformation maps from, as listed
  by
  [`ome_ct_info()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_info.md).
  By default, the transformations to `output` from any coordinate system
  are removed.

## Value

An object of `ome_zarr` (OME-Zarr) class.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)
x <- ome_read(td)

x <- ome_ct_remove(x, output = "scale")
ome_ct_info(x)
#>          type    input                output
#> 1 translation physical           translation
#> 2      affine physical                affine
#> 3    sequence physical              sequence
#> 4    identity physical labels/blobs:physical
ome_cs_info(x)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2 translation  y,x     FALSE
#> 3      affine  y,x     FALSE
#> 4    sequence  y,x     FALSE
```
