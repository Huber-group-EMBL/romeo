# List the coordinate systems of an OME-Zarr object

Coordinate systems are named sets of axes. They are only part of the
metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_cs_info(x)
```

## Arguments

- x:

  An `ome_zarr` object, as returned by
  [`ome_read()`](https://huber-group-embl.github.io/romeo/reference/ome_read.md).
  Its coordinate systems are parsed from its metadata, the file is not
  read.

## Value

A `data.frame` with one row per coordinate system: its `name`, its
`axes` (comma-separated) and whether it is the `intrinsic` coordinate
system, i.e. the one the datasets (resolution levels) are transformed
to.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)
x <- ome_read(td)
ome_cs_info(x)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2       scale  y,x     FALSE
#> 3 translation  y,x     FALSE
#> 4      affine  y,x     FALSE
#> 5    sequence  y,x     FALSE
```
