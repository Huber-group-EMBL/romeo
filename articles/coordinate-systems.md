# Coordinate systems and transformations in \`romeo\`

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
takes the path to the file and returns a `data.frame` with one row per
coordinate system: its `name`, its `axes` and whether it is the
`intrinsic` one.

``` r

ome_cs_info(td)
```

    ##          name axes intrinsic
    ## 1    physical  y,x      TRUE
    ## 2       scale  y,x     FALSE
    ## 3 translation  y,x     FALSE
    ## 4      affine  y,x     FALSE
    ## 5    sequence  y,x     FALSE

Labels are listed in the same way, using the path of the label group:

``` r

ome_cs_info(file.path(td, "labels/blobs"))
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

ome_ct_info(td)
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

A scale transformation:

``` r

ome_ct_add(
  td,
  transformation = list(type = "scale", scale = c(2, 2)),
  output = "scale_new"
)
```

An affine transformation is a matrix with one row per axis and one
column per axis plus one, for the translation. This one rotates by 90
degrees and shifts `y` by 100:

``` r

affine <- matrix(
  c(0, -1, 100,
    1,  0,   0),
  nrow = 2,
  byrow = TRUE
)
ome_ct_add(
  td,
  transformation = list(type = "affine", affine = affine),
  output = "affine_new"
)
```

Both transformations are now listed, and their output coordinate systems
exist:

``` r

ome_ct_info(td)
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

ome_cs_info(td)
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
(the `output`), together with that coordinate system. Here, we remove
the two transformations added above:

``` r

ome_ct_remove(td, output = "scale_new")
ome_ct_remove(td, output = "affine_new")
ome_ct_info(td)
```

    ##          type    input                output
    ## 1       scale physical                 scale
    ## 2 translation physical           translation
    ## 3      affine physical                affine
    ## 4    sequence physical              sequence
    ## 5    identity physical labels/blobs:physical

The intrinsic coordinate system cannot be removed, nor can a coordinate
system that is the input of another transformation.

## Appendix

### Session info

    ## R Under development (unstable) (2026-12-18 r91114)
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
    ##  [1] sass_0.5.0            generics_0.1.4        tiff_0.1-12          
    ##  [4] SparseArray_1.15.0    bitops_1.1-0          jpeg_0.1-12          
    ##  [7] lattice_0.23-1        paws.common_0.9.0     magrittr_2.0.5       
    ## [10] digest_0.6.39         evaluate_1.0.5        grid_4.7.0           
    ## [13] bookdown_0.48         fftwtools_0.9-11      fastmap_1.2.0        
    ## [16] R.oo_1.27.1           jsonlite_2.0.0        Matrix_1.7-8         
    ## [19] R.utils_2.13.0        Rarr_2.3.18           BiocManager_1.30.28  
    ## [22] httr2_1.3.0           textshaping_1.1.0     jquerylib_0.1.4      
    ## [25] abind_1.4-8           cli_3.6.6             crayon_1.5.3         
    ## [28] rlang_1.3.0           XVector_0.55.0        R.methodsS3_1.8.2    
    ## [31] ZarrArray_1.3.1       EBImage_4.57.0        withr_3.0.3          
    ## [34] DelayedArray_0.41.1   cachem_1.1.0          yaml_2.3.12          
    ## [37] otel_0.3.0            S4Arrays_1.15.5       tools_4.7.0          
    ## [40] locfit_1.5-9.12       grumpy_1.0.0          BiocGenerics_0.61.1  
    ## [43] curl_8.3.0            R6_2.6.1              png_0.1-9            
    ## [46] matrixStats_1.6.0     stats4_4.7.0          lifecycle_1.0.5      
    ## [49] S4Vectors_0.53.1      fs_2.1.0              htmlwidgets_1.6.4    
    ## [52] IRanges_2.49.0        ragg_1.6.0            desc_1.4.3           
    ## [55] pkgdown_2.2.1         bslib_0.12.0          glue_1.8.1           
    ## [58] Rcpp_1.1.2            systemfonts_1.3.6     xfun_0.64            
    ## [61] MatrixGenerics_1.27.0 paws.storage_0.11.0   knitr_1.52           
    ## [64] htmltools_0.5.9       rmarkdown_2.32        compiler_4.7.0       
    ## [67] RCurl_1.98-1.20
