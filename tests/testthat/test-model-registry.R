test_that("the registry contains exactly the original five models", {
  specs <- get_model_specs()

  expect_identical(
    names(specs),
    c("naive_bayes", "logistic_regression", "knn", "decision_tree", "random_forest")
  )
  expect_identical(specs$knn$tune_grid$k, c(3, 5, 7, 9, 11, 15, 21))
  expect_identical(specs$logistic_regression$tune_grid$decay, c(0, 0.001, 0.01, 0.1, 0.5))
  expect_identical(
    specs$decision_tree$tune_grid$cp,
    c(0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05)
  )
  expect_identical(specs$random_forest$tune_grid$mtry, c(8, 15, 25))
  expect_identical(specs$random_forest$fixed_args$ntree, 50L)
  expect_identical(specs$logistic_regression$pca_threshold, 0.95)
})

test_that("model requests resolve all models in stable registry order", {
  expected <- names(get_model_specs())

  expect_identical(resolve_model_ids("all"), expected)
  expect_identical(
    resolve_model_ids(c("knn", "random_forest")),
    c("knn", "random_forest")
  )
  expect_error(resolve_model_ids("xgboost"), "unknown")
  expect_error(resolve_model_ids(c("all", "knn")), "cannot be combined")
  expect_error(resolve_model_ids(c("knn", "knn")), "duplicated")
})

test_that("baseline filtering removes NZV and correlated predictors only", {
  set.seed(7L)
  train <- data.frame(
    subject = rep(1:4, each = 5),
    constant = 1,
    signal = seq_len(20),
    duplicate_signal = seq_len(20) + 1e-8,
    independent = stats::rnorm(20),
    Activity = factor(rep(c("A", "B"), 10)),
    .partition = "train"
  )

  selected <- select_baseline_features(train)

  expect_true("constant" %in% selected$dropped)
  expect_equal(
    sum(c("signal", "duplicate_signal") %in% selected$dropped),
    1L
  )
  expect_true("independent" %in% selected$kept)
  expect_false(any(c("subject", "Activity", ".partition") %in% selected$kept))
})

test_that("baseline correlation filtering matches the original all-predictor calculation", {
  set.seed(11L)
  rare_indicator <- c(rep(0, 97), rep(1, 3))
  train <- data.frame(
    rare_indicator = rare_indicator,
    rare_proxy = rare_indicator + stats::rnorm(100, sd = 1e-4),
    signal = stats::rnorm(100),
    Activity = factor(rep(c("A", "B"), 50))
  )
  predictors <- setdiff(names(train), "Activity")
  historical_correlation_index <- caret::findCorrelation(
    stats::cor(train[, predictors, drop = FALSE]),
    cutoff = 0.90
  )

  selected <- select_baseline_features(train)

  expect_setequal(
    selected$high_correlation,
    predictors[historical_correlation_index]
  )
})
