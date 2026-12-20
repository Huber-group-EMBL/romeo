# List the coordinate systems of an OME-Zarr file

Coordinate systems are named sets of axes. They are only part of the
metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_coordinate_systems(path, s3_client = NULL)
```

## Arguments

- path:

  Path to the OME-Zarr file.

- s3_client:

  Object created by
  [`paws.storage::s3()`](https://rdrr.io/pkg/paws.storage/man/s3.html).
  Only required for a file on S3. Leave as `NULL` for a file on local
  storage.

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
ome_coordinate_systems(td)
#>          name axes intrinsic
#> 1    physical  y,x      TRUE
#> 2       scale  y,x     FALSE
#> 3 translation  y,x     FALSE
#> 4      affine  y,x     FALSE
#> 5    sequence  y,x     FALSE
```
