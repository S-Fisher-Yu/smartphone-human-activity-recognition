synthetic_classification_data <- function() {
  classes <- factor(rep(c("A", "B", "C"), each = 20L))
  offsets <- c(A = -3, B = 0, C = 3)
  data.frame(
    subject = rep(1:20, times = 3L),
    x1 = unname(offsets[as.character(classes)]) + rep(seq(-0.4, 0.4, length.out = 20L), 3L),
    x2 = unname(offsets[as.character(classes)]) + rep(seq(0.4, -0.4, length.out = 20L), 3L),
    Activity = classes
  )
}

test_that("the fit engine returns predictions and selected parameters", {
  data <- synthetic_classification_data()
  folds <- build_baseline_cv(data, seed = 5003L, k = 5L)
  spec <- get_model_specs()$knn
  spec$tune_grid <- data.frame(k = 3L)
  fit <- fit_registered_model(
    data,
    spec,
    make_train_control(folds$index, folds$index_out),
    5003L
  )
  evaluation <- evaluate_fitted_model(fit, data, "knn")

  expect_s3_class(fit, "train")
  expect_equal(fit$bestTune$k, 3)
  expect_length(evaluation$prediction, nrow(data))
  expect_true(all(c("test_accuracy", "test_kappa", "test_macro_f1") %in% names(evaluation$metrics)))
  expect_false("subject" %in% attr(fit, "smartphone_har_predictors"))
})

test_that("train control retains the supplied deterministic fold indices", {
  data <- synthetic_classification_data()
  folds <- build_baseline_cv(data, seed = 5003L, k = 5L)
  control <- make_train_control(folds$index, folds$index_out)

  expect_identical(control$index, folds$index)
  expect_identical(control$indexOut, folds$index_out)
  expect_false(control$allowParallel)
  expect_identical(control$savePredictions, "final")
})

test_that("the baseline KNN runner writes a complete traceable run", {
  root <- tempfile("baseline-run-")
  dir.create(root)
  old <- options(smartphone.har.project_root = root)
  on.exit(options(old), add = TRUE)
  data <- synthetic_classification_data()
  run <- new_run_manifest(
    "baseline",
    paste(rep("b", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 01:00:00", tz = "UTC")
  )

  result <- run_baseline(list(combined = data), "knn", run)

  expect_identical(result$manifest$status, "complete")
  expect_true(all(c(
    "r_version", "caret_version", "source_row_order", "split_strategy",
    "cv_strategy", "feature_filter_strategy", "near_zero_variance_count",
    "high_correlation_count", "final_feature_count", "fold_count"
  ) %in% names(result$manifest)))
  expect_identical(result$manifest$fold_count, 5L)
  expect_identical(
    result$manifest$final_feature_count,
    length(result$selected_features$kept)
  )
  expect_identical(result$metrics$model_id, "knn")
  expect_silent(validate_metrics_schema(result$metrics))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "results",
    "baseline_metrics.csv"
  )))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "figures",
    "model_comparison.png"
  )))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "figures",
    "confusion_knn.png"
  )))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "diagnostics",
    "class_balance.csv"
  )))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "diagnostics",
    "fold_audit.csv"
  )))
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "features",
    "feature_selection.csv"
  )))
})
