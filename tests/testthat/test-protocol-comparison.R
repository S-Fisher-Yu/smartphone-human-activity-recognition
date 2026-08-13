protocol_metric_row <- function(protocol, run_id, checksum, accuracy, macro_f1) {
  data.frame(
    run_id = run_id,
    generated_at_utc = "2026-08-08T00:00:00Z",
    protocol = protocol,
    model_id = "knn",
    model_label = "K-Nearest Neighbours",
    selected_hyperparameters = "k=7",
    cv_accuracy = 0.93,
    test_accuracy = accuracy,
    test_kappa = 0.90,
    test_macro_f1 = macro_f1,
    train_rows = 100,
    test_rows = 50,
    train_subjects = 10,
    test_subjects = 5,
    subject_overlap = if (protocol == "baseline") 10 else 0,
    final_feature_count = 20,
    cv_feature_count_min = 18,
    cv_feature_count_median = 19,
    cv_feature_count_max = 20,
    seed = 5003,
    data_sha256 = checksum,
    stringsAsFactors = FALSE
  )
}

protocol_manifest <- function(protocol, run_id, checksum) {
  data.frame(
    run_id = run_id,
    protocol = protocol,
    status = "complete",
    data_sha256 = checksum,
    stringsAsFactors = FALSE
  )
}

test_that("protocol comparison uses only compatible executed models", {
  checksum <- paste(rep("d", 64L), collapse = "")
  baseline_id <- "baseline-20260808T000000Z-dddddddd-5003"
  subjectwise_id <- "subjectwise-20260808T010000Z-dddddddd-5003"
  baseline <- protocol_metric_row("baseline", baseline_id, checksum, 0.94, 0.95)
  subjectwise <- protocol_metric_row("subjectwise", subjectwise_id, checksum, 0.84, 0.85)

  comparison <- build_protocol_comparison(
    baseline,
    subjectwise,
    protocol_manifest("baseline", baseline_id, checksum),
    protocol_manifest("subjectwise", subjectwise_id, checksum),
    model_ids = "knn"
  )

  expect_identical(comparison$model_id, "knn")
  expect_equal(comparison$accuracy_delta_pp, -10)
  expect_equal(comparison$macro_f1_delta_pp, -10)
  expect_identical(comparison$baseline_run_id, baseline_id)
  expect_identical(comparison$subjectwise_run_id, subjectwise_id)

  bad_manifest <- protocol_manifest(
    "subjectwise",
    subjectwise_id,
    paste(rep("e", 64L), collapse = "")
  )
  expect_error(
    build_protocol_comparison(
      baseline,
      subjectwise,
      protocol_manifest("baseline", baseline_id, checksum),
      bad_manifest,
      model_ids = "knn"
    ),
    "checksum"
  )
})
