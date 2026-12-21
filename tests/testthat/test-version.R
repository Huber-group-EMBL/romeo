library(utils)

test_that("parse ome version", {
  for (version in c("0.4", "0.5", "0.6")) {
    td <- local_example(version)
    expect_identical(
      .get_version(Rarr::read_zarr_attributes(td)),
      version
    )
  }
})
