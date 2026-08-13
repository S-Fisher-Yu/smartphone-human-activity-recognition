report_metrics_fixture <- function() {
  model_ids <- names(get_model_specs())
  labels <- vapply(get_model_specs(), `[[`, character(1), "label")

  data.frame(
    run_id = rep("baseline-20260808T000000Z-aaaaaaaa-5003", 5L),
    generated_at_utc = rep("2026-08-08T00:00:00Z", 5L),
    protocol = rep("baseline", 5L),
    model_id = model_ids,
    model_label = labels,
    selected_hyperparameters = rep("parameter=1", 5L),
    cv_accuracy = rep(0.90, 5L),
    test_accuracy = seq(0.90, 0.94, length.out = 5L),
    test_kappa = rep(0.88, 5L),
    test_macro_f1 = seq(0.90, 0.94, length.out = 5L),
    train_rows = rep(7212, 5L),
    test_rows = rep(3087, 5L),
    train_subjects = rep(30, 5L),
    test_subjects = rep(30, 5L),
    subject_overlap = rep(30, 5L),
    final_feature_count = rep(214, 5L),
    cv_feature_count_min = rep(214, 5L),
    cv_feature_count_median = rep(214, 5L),
    cv_feature_count_max = rep(214, 5L),
    seed = rep(5003, 5L),
    data_sha256 = rep(paste(rep("a", 64L), collapse = ""), 5L),
    stringsAsFactors = FALSE
  )
}

report_manifest_fixture <- function() {
  data.frame(
    run_id = "baseline-20260808T000000Z-aaaaaaaa-5003",
    protocol = "baseline",
    status = "complete",
    data_sha256 = paste(rep("a", 64L), collapse = ""),
    stringsAsFactors = FALSE
  )
}

test_that("report inputs require one complete consistent five-model run", {
  metrics <- report_metrics_fixture()
  manifest <- report_manifest_fixture()

  expect_silent(validate_report_inputs(
    metrics,
    manifest,
    "baseline",
    names(get_model_specs())
  ))

  incomplete <- manifest
  incomplete$status <- "started"
  expect_error(
    validate_report_inputs(metrics, incomplete, "baseline", names(get_model_specs())),
    "complete"
  )

  mixed <- metrics
  mixed$run_id[[1]] <- "baseline-20260808T010000Z-bbbbbbbb-5003"
  expect_error(
    validate_report_inputs(mixed, manifest, "baseline", names(get_model_specs())),
    "run ID"
  )

  expect_error(
    validate_report_inputs(metrics[-1, ], manifest, "baseline", names(get_model_specs())),
    "required model set"
  )
})

test_that("report sources use project titles and valid documentation links", {
  baseline <- paste(
    readLines(
      project_path("reports", "baseline.qmd"),
      warn = FALSE,
      encoding = "UTF-8"
    ),
    collapse = "\n"
  )
  subjectwise <- paste(
    readLines(
      project_path("reports", "subjectwise.qmd"),
      warn = FALSE,
      encoding = "UTF-8"
    ),
    collapse = "\n"
  )

  expect_match(
    baseline,
    'title: "Human Activity Recognition: Reconstructed Baseline"',
    fixed = TRUE
  )
  expect_match(
    subjectwise,
    'title: "Human Activity Recognition: Leakage-Aware Evaluation"',
    fixed = TRUE
  )
  expect_false(grepl("docs/", baseline, fixed = TRUE))
  expect_false(grepl("docs/", subjectwise, fixed = TRUE))
})

test_that("embedded report rendering removes copied artifact resources", {
  root <- tempfile("smartphone-har-report-cleanup-")
  copied_resources <- file.path(root, "artifacts", "artifacts")
  report_output <- file.path(root, "artifacts", "reports")
  dir.create(copied_resources, recursive = TRUE)
  dir.create(report_output, recursive = TRUE)
  writeLines("copied resource", file.path(copied_resources, "figure.png"))
  writeLines(
    '<html><body><img src="data:image/png;base64,AA=="></body></html>',
    file.path(report_output, "baseline.html")
  )

  expect_silent(cleanup_rendered_report_resources(root, "baseline"))
  expect_false(dir.exists(copied_resources))
})
