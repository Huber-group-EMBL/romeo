# List the coordinate transformations of an OME-Zarr file

Coordinate transformations map a coordinate system to another one. They
are only part of the metadata from OME-NGFF 0.6 onwards.

## Usage

``` r
ome_coordinate_transformations(path, s3_client = NULL)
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
ome_coordinate_transformations(td)
#>          type    input                output
#> 1       scale physical                 scale
#> 2 translation physical           translation
#> 3      affine physical                affine
#> 4    sequence physical              sequence
#> 5    identity physical labels/blobs:physical
```
