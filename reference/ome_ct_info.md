# List the coordinate transformations of an OME-Zarr object

Coordinate transformations map a coordinate system to another one. They
are only part of the metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_ct_info(x)
```

## Arguments

- x:

  An `ome_zarr` object, as returned by
  [`ome_read()`](https://huber-group-embl.github.io/romeo/reference/ome_read.md).
  Its coordinate transformations are parsed from its metadata, the file
  is not read.

## Value

A `data.frame` with one row per coordinate transformation: its `type`
(e.g. `scale`, `translation`, `sequence`) and the names of its `input`
and `output` coordinate systems.

## Examples

``` r
omezarrzip <- system.file("extdata",
                          "test_ngff_image_v06.ome.zarr.zip",
                          package = "romeo")
dir.create(td <- tempfile())
unzip(omezarrzip, exdir = td)
x <- ome_read(td)
ome_ct_info(x)
#>          type    input                output
#> 1       scale physical                 scale
#> 2 translation physical           translation
#> 3      affine physical                affine
#> 4    sequence physical              sequence
#> 5    identity physical labels/blobs:physical
```
