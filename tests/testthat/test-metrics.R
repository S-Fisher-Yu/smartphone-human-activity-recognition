test_that("multiclass metrics are calculated consistently", {
  truth <- factor(c("A", "A", "B", "B", "C", "C"), levels = c("A", "B", "C"))
  prediction <- factor(c("A", "B", "B", "B", "C", "A"), levels = levels(truth))
  metrics <- compute_classification_metrics(truth, prediction)

  expect_equal(metrics$test_accuracy, 2 / 3, tolerance = 1e-12)
  expect_equal(metrics$test_kappa, 0.5, tolerance = 1e-12)
  expect_equal(
    metrics$test_macro_f1,
    mean(c(0.5, 0.8, 2 / 3)),
    tolerance = 1e-12
  )
})

test_that("classification metrics reject incompatible levels", {
  truth <- factor(c("A", "B"), levels = c("A", "B"))
  prediction <- factor(c("A", "B"), levels = c("B", "A"))

  expect_error(
    compute_classification_metrics(truth, prediction),
    "identical factor levels"
  )
})

test_that("classification metrics reject missing predictions", {
  truth <- factor(c("A", "B"), levels = c("A", "B"))
  prediction <- factor(c("A", NA), levels = levels(truth))

  expect_error(compute_classification_metrics(truth, prediction), "missing")
})

test_that("hyperparameters serialize in deterministic name order", {
  expect_identical(
    serialize_parameters(list(usekernel = TRUE, adjust = 0.5, laplace = 0)),
    "adjust=0.5;laplace=0;usekernel=TRUE"
  )
  expect_identical(serialize_parameters(list()), "")
})
