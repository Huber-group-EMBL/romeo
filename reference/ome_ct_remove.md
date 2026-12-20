# Remove a coordinate transformation from an OME-Zarr file

Removes the transformation to a coordinate system, together with this
coordinate system. Coordinate transformations are only part of the
metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_ct_remove(path, output)
```

## Arguments

- path:

  Path to the OME-Zarr file. For the transformations of a label, use the
  path of its group (`<path>/labels/<name>`).

- output:

  Name of the coordinate system the transformation maps to, as listed by
  [`ome_ct_info()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_info.md).

## Value

`path`, invisibly.

## Details

The intrinsic coordinate system cannot be removed, nor can a coordinate
system that is the input of another transformation (remove these first).
Transformations to the coordinate system of another group, e.g. the link
to a label, cannot be removed either.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)

ome_ct_remove(td, output = "scale")
ome_ct_info(td)
#>          type    input                output
#> 1 translation physical           translation
#> 2      affine physical                affine
#> 3    sequence physical              sequence
#> 4    identity physical labels/blobs:physical
ome_cs_info(td)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2 translation  y,x     FALSE
#> 3      affine  y,x     FALSE
#> 4    sequence  y,x     FALSE
```
