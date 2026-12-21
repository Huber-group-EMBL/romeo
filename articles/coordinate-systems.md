# Coordinate systems and transformations

## Introduction

Coordinate systems and transformations were introduced to OME-NGFF/Zarr
(<https://ngff.openmicroscopy.org/>) by
[RFC-5](https://ngff.openmicroscopy.org/rfc/5/index.html) and are only
available from OME-NGFF version 0.6 onwards.

This vignette shows how to read the coordinate systems and coordinate
transformations of an OME-Zarr store using
*[romeo](https://bioconductor.org/packages/3.25/romeo)*.

## Coordinate systems

In an OME-Zarr store, **coordinate systems** are named sets of axes,
e.g. `x`, `y` and `c`, that describe physical and temporal positioning
as well as other properties of the image data. Here, each axis has a
type (`space`, `time`, `channel` etc.) and, optionally, a unit
(e.g. `micrometer`).

``` r

library(romeo)
omezarrzip <- system.file(
  "extdata",
  "test_ngff_image_v06.ome.zarr.zip",
  package = "romeo"
)
td <- withr::local_tempfile(fileext = ".ome.zarr")
dir.create(td)
unzip(omezarrzip, exdir = td)
```

[`ome_cs_info()`](https://huber-group-embl.github.io/romeo/reference/ome_cs_info.md)
takes an `ome_zarr` object, as returned by
[`ome_read()`](https://huber-group-embl.github.io/romeo/reference/ome_read.md),
and returns a `data.frame` with one row per coordinate system: its
`name`, its `axes` and whether it is the `intrinsic` one. The coordinate
systems are parsed from the metadata of the object.

``` r

x <- ome_read(td)
ome_cs_info(x)
```

    ##          name axes intrinsic
    ## 1    physical  y,x      TRUE
    ## 2       scale  y,x     FALSE
    ## 3 translation  y,x     FALSE
    ## 4      affine  y,x     FALSE
    ## 5    sequence  y,x     FALSE

Labels are listed in the same way, using the object read from the label
group:

``` r

x <- ome_read(file.path(td, "labels/blobs"))
ome_cs_info(x)
```

    ##       name axes intrinsic
    ## 1 physical  y,x      TRUE

Files with an OME-NGFF version older than 0.6 do not have named
coordinate systems, so listing them is an error.

## Coordinate transformations

A **coordinate transformation** maps a coordinate system to another one,
e.g. with a scaling or a translation.
[`ome_ct_info()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_info.md)
returns a `data.frame` with one row per transformation: its `type`, its
`input` and its `output`.

``` r

x <- ome_read(td)
ome_ct_info(x)
```

    ##          type    input                output
    ## 1       scale physical                 scale
    ## 2 translation physical           translation
    ## 3      affine physical                affine
    ## 4    sequence physical              sequence
    ## 5    identity physical labels/blobs:physical

This file defines five transformations from the `physical` coordinate
system: a scale, a translation, an affine transformation, a sequence of
all three and a link to the `physical` coordinate system of the label of
the image (`labels/blobs`).

### Adding transformations

[`ome_ct_add()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_add.md)
adds a transformation from a coordinate system (the `input`, by default
the intrinsic one) to a new coordinate system (the `output`), which has
the axes of the input. The transformation is a list with its `type` and
its parameters, which have one value per axis of the input (`y` and `x`
here).

The transformation is added to the metadata of the object, which
[`ome_ct_add()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_add.md)
returns. The file is not modified.

A scale transformation:

``` r

x <- ome_read(td)
x <- ome_ct_add(x = x,
                transformation = list(type = "scale", scale = c(2, 2)),
                output = "scale_new")
```

An affine transformation is a matrix with one row per axis and one
column per axis plus one, for the translation. This one rotates by 90
degrees and shifts `y` by 100:

``` r

affine <- matrix(c(0, -1, 100,
                   1,  0,   0),
                 nrow = 2, byrow = TRUE)
x <- ome_ct_add(x = x,
                transformation = list(type = "affine", affine = affine),
                output = "affine_new")
```

Both transformations are now listed, and their output coordinate systems
exist:

``` r

ome_ct_info(x)
```

    ##          type    input                output
    ## 1       scale physical                 scale
    ## 2 translation physical           translation
    ## 3      affine physical                affine
    ## 4    sequence physical              sequence
    ## 5    identity physical labels/blobs:physical
    ## 6       scale physical             scale_new
    ## 7      affine physical            affine_new

``` r

ome_cs_info(x)
```

    ##          name axes intrinsic
    ## 1    physical  y,x      TRUE
    ## 2       scale  y,x     FALSE
    ## 3 translation  y,x     FALSE
    ## 4      affine  y,x     FALSE
    ## 5    sequence  y,x     FALSE
    ## 6   scale_new  y,x     FALSE
    ## 7  affine_new  y,x     FALSE

### Removing transformations

[`ome_ct_remove()`](https://huber-group-embl.github.io/romeo/reference/ome_ct_remove.md)
removes the transformation to a coordinate system, given by its name
(the `output`), together with that coordinate system. It returns the
object with the changed metadata, the file is not modified either. Here,
we remove the two transformations added above:

``` r

x <- ome_ct_remove(x, output = "scale_new")
x <- ome_ct_remove(x, output = "affine_new")
ome_ct_info(x)
```

    ##          type    input                output
    ## 1       scale physical                 scale
    ## 2 translation physical           translation
    ## 3      affine physical                affine
    ## 4    sequence physical              sequence
    ## 5    identity physical labels/blobs:physical

The intrinsic coordinate system cannot be removed, nor can a coordinate
system that is the input of another transformation.

## Working with SpatialData

Specification of SpatialData image and label elements also allow
coordinate transformations similar to OME-NGFF spec v0.6. Thus, `romeo`
can be used to interface with their metadata as well.

Here, we use an example dataset from the `biocpkg("spatialdataR)`
package.

``` r

blobs <- system.file("extdata", "blobs.zarr", package = "spatialdataR")
x <- ome_read(file.path(blobs, "images", "blobs_multiscale_image"))
ome_cs_info(x)
ome_ct_info(x)
```

We can also add and remove transformations from SpatialData elements.

``` r

x <- ome_ct_add(x = x,
                transformation = list(type = "scale", scale = c(2, 2)),
                output = "scale")
ome_ct_info(x)
x <- ome_ct_remove(x, "scale")
ome_ct_info(x)
```

## Appendix

### Session info

    ## R Under development (unstable) (2026-12-19 r91121)
    ## Platform: x86_64-pc-linux-gnu
    ## Running under: Ubuntu 26.04.1 LTS
    ## 
    ## Matrix products: default
    ## BLAS:   /usr/lib/x86_64-linux-gnu/openblas-pthread/libblas.so.3 
    ## LAPACK: /usr/lib/x86_64-linux-gnu/openblas-pthread/libopenblasp-r0.3.32.so;  LAPACK version 3.12.0
    ## 
    ## locale:
    ##  [1] LC_CTYPE=C.UTF-8       LC_NUMERIC=C           LC_TIME=C.UTF-8       
    ##  [4] LC_COLLATE=C.UTF-8     LC_MONETARY=C.UTF-8    LC_MESSAGES=C.UTF-8   
    ##  [7] LC_PAPER=C.UTF-8       LC_NAME=C              LC_ADDRESS=C          
    ## [10] LC_TELEPHONE=C         LC_MEASUREMENT=C.UTF-8 LC_IDENTIFICATION=C   
    ## 
    ## time zone: UTC
    ## tzcode source: system (glibc)
    ## 
    ## attached base packages:
    ## [1] stats     graphics  grDevices utils     datasets  methods   base     
    ## 
    ## other attached packages:
    ## [1] romeo_0.99.2     BiocStyle_2.43.1
    ## 
    ## loaded via a namespace (and not attached):
    ##  [1] xfun_0.64             bslib_0.12.0          httr2_1.3.0          
    ##  [4] htmlwidgets_1.6.4     lattice_0.23-1        tools_4.7.0          
    ##  [7] bitops_1.1-0          generics_0.1.4        stats4_4.7.0         
    ## [10] curl_8.3.0            paws.common_0.9.0     R.oo_1.27.1          
    ## [13] Matrix_1.7-8          EBImage_4.57.0        desc_1.4.3           
    ## [16] S4Vectors_0.53.1      lifecycle_1.0.5       compiler_4.7.0       
    ## [19] textshaping_1.1.0     tiff_0.1-12           htmltools_0.5.9      
    ## [22] sass_0.5.0            RCurl_1.98-1.20       yaml_2.3.12          
    ## [25] pkgdown_2.2.1         crayon_1.5.3          jquerylib_0.1.4      
    ## [28] R.utils_2.13.0        grumpy_1.0.0          cachem_1.1.0         
    ## [31] DelayedArray_0.41.1   jsonvalidate_1.5.0    abind_1.4-8          
    ## [34] locfit_1.5-9.12       digest_0.6.39         paws.storage_0.11.0  
    ## [37] bookdown_0.48         fastmap_1.2.0         grid_4.7.0           
    ## [40] cli_3.6.6             SparseArray_1.15.0    Rarr_2.3.18          
    ## [43] magrittr_2.0.5        S4Arrays_1.15.5       withr_3.0.3          
    ## [46] rmarkdown_2.32        XVector_0.55.0        matrixStats_1.6.0    
    ## [49] fftwtools_0.9-11      jpeg_0.1-12           otel_0.3.0           
    ## [52] ragg_1.6.0            png_0.1-9             R.methodsS3_1.8.2    
    ## [55] evaluate_1.0.5        knitr_1.52            IRanges_2.49.0       
    ## [58] V8_8.3.0              rlang_1.3.0           Rcpp_1.1.2           
    ## [61] glue_1.8.1            ZarrArray_1.3.1       BiocManager_1.30.28  
    ## [64] BiocGenerics_0.61.1   jsonlite_2.0.0        R6_2.6.1             
    ## [67] MatrixGenerics_1.27.0 systemfonts_1.3.6     fs_2.1.0
