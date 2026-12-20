library(utils)
library(withr)

test_that("all OME versions can be validated", {
  for (version in c("0.4", "0.5", "0.6")) {
    td <- local_example(version)

    expect_no_condition(ome_validate(td))
  }
})
