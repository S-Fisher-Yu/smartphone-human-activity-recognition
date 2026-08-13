two_model_metrics <- function() {
  first <- data.frame(
    run_id = "baseline-20260808T000000Z-aaaaaaaa-5003",
    generated_at_utc = "2026-08-08T00:00:00Z",
    protocol = "baseline",
    model_id = "knn",
    model_label = "K-Nearest Neighbours",
    selected_hyperparameters = "k=7",
    cv_accuracy = 0.93,
    test_accuracy = 0.94,
    test_kappa = 0.93,
    test_macro_f1 = 0.94,
    train_rows = 7212,
    test_rows = 3087,
    train_subjects = 30,
    test_subjects = 30,
    subject_overlap = 30,
    final_feature_count = 214,
    cv_feature_count_min = 214,
    cv_feature_count_median = 214,
    cv_feature_count_max = 214,
    seed = 5003,
    data_sha256 = paste(rep("a", 64L), collapse = ""),
    stringsAsFactors = FALSE
  )
  second <- first
  second$model_id <- "random_forest"
  second$model_label <- "Random Forest"
  second$selected_hyperparameters <- "mtry=25"
  second$test_accuracy <- 0.97
  second$test_macro_f1 <- 0.97
  rbind(first, second)
}

test_that("comparison figures require traceable current metrics", {
  plot <- plot_model_comparison(two_model_metrics(), "baseline")

  expect_s3_class(plot, "ggplot")
  expect_error(
    plot_model_comparison(
      data.frame(model = "KNN", accuracy = 0.942),
      "baseline"
    ),
    "required columns"
  )
  expect_error(
    plot_model_comparison(two_model_metrics(), "subjectwise"),
    "protocol"
  )
})

test_that("confusion figures validate run and count identities", {
  counts <- expand.grid(
    truth = c("A", "B"),
    prediction = c("A", "B"),
    stringsAsFactors = FALSE
  )
  counts$n <- c(8L, 2L, 1L, 9L)
  counts <- cbind(
    data.frame(
      run_id = "baseline-20260808T000000Z-aaaaaaaa-5003",
      protocol = "baseline",
      model_id = "knn",
      stringsAsFactors = FALSE
    ),
    counts
  )

  plot <- plot_confusion_matrix(counts, "K-Nearest Neighbours", "baseline")

  expect_s3_class(plot, "ggplot")
  counts$n[[1]] <- -1L
  expect_error(
    plot_confusion_matrix(counts, "K-Nearest Neighbours", "baseline"),
    "non-negative"
  )
})

protocol_comparison_fixture <- function() {
  data.frame(
    baseline_run_id = rep(
      "baseline-20260808T000000Z-aaaaaaaa-5003",
      2L
    ),
    subjectwise_run_id = rep(
      "subjectwise-20260808T010000Z-aaaaaaaa-5003",
      2L
    ),
    model_id = c("knn", "random_forest"),
    model_label = c("K-Nearest Neighbours", "Random Forest"),
    baseline_test_accuracy = c(0.94, 0.97),
    subjectwise_test_accuracy = c(0.85, 0.92),
    accuracy_delta_pp = c(-9, -5),
    baseline_test_macro_f1 = c(0.94, 0.97),
    subjectwise_test_macro_f1 = c(0.84, 0.91),
    macro_f1_delta_pp = c(-10, -6),
    data_sha256 = rep(paste(rep("a", 64L), collapse = ""), 2L),
    stringsAsFactors = FALSE
  )
}

test_that("protocol comparison figures preserve signed percentage-point deltas", {
  comparison <- protocol_comparison_fixture()
  plot <- plot_protocol_comparison(comparison)

  expect_s3_class(plot, "ggplot")
  built <- ggplot2::ggplot_build(plot)
  bar_values <- ifelse(
    built$data[[2]]$ymin < 0,
    built$data[[2]]$ymin,
    built$data[[2]]$ymax
  )
  expect_setequal(round(bar_values), c(-10, -9, -6, -5))

  duplicated <- rbind(comparison, comparison[1, , drop = FALSE])
  expect_error(plot_protocol_comparison(duplicated), "one row per model")
  expect_error(
    plot_protocol_comparison(comparison[, -1, drop = FALSE]),
    "required columns"
  )
})

test_that("PCA activity projection reports a traceable two-component view", {
  fixture <- data.frame(
    subject = rep(1:2, each = 3L),
    feature_one = 1:6,
    feature_two = 2 * (1:6),
    Activity = factor(rep(c("STATIC", "DYNAMIC"), each = 3L)),
    .partition = rep(c("train", "test"), each = 3L),
    check.names = FALSE
  )

  plot <- plot_pca_activity_projection(fixture)
  variance <- attr(plot, "pca_variance", exact = TRUE)

  expect_s3_class(plot, "ggplot")
  expect_named(variance, c("PC1", "PC2"))
  expect_equal(unname(variance[["PC1"]]), 1, tolerance = 1e-12)
  expect_equal(unname(variance[["PC2"]]), 0, tolerance = 1e-12)
  expect_match(plot$labels$subtitle, "All 6 windows", fixed = TRUE)
  expect_match(plot$labels$x, "PC1 \\(100[.]0%\\)")
  expect_match(plot$labels$y, "PC2 \\(0[.]0%\\)")
})

test_that("PCA activity projection rejects unsafe analytical inputs", {
  valid <- data.frame(
    feature_one = c(1, 2, 3, 4),
    feature_two = c(4, 1, 3, 2),
    Activity = factor(c("A", "A", "B", "B"))
  )

  non_numeric <- valid
  non_numeric$feature_two <- letters[1:4]
  expect_error(
    plot_pca_activity_projection(non_numeric),
    "numeric"
  )

  missing <- valid
  missing$feature_one[[1]] <- NA_real_
  expect_error(
    plot_pca_activity_projection(missing),
    "finite"
  )

  one_variable <- valid
  one_variable$feature_two <- 1
  expect_error(
    plot_pca_activity_projection(one_variable),
    "variable predictors"
  )
})
