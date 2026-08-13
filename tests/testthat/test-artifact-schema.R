valid_metrics_frame <- function(run_id = "baseline-20260808T000000Z-aaaaaaaa-5003") {
  data.frame(
    run_id = run_id,
    generated_at_utc = "2026-08-08T00:00:00Z",
    protocol = "baseline",
    model_id = "knn",
    model_label = "K-Nearest Neighbours",
    selected_hyperparameters = "k=11",
    cv_accuracy = 0.95,
    test_accuracy = 0.94,
    test_kappa = 0.93,
    test_macro_f1 = 0.94,
    train_rows = 7212L,
    test_rows = 3087L,
    train_subjects = 30L,
    test_subjects = 30L,
    subject_overlap = 30L,
    final_feature_count = 170L,
    cv_feature_count_min = 165L,
    cv_feature_count_median = 168,
    cv_feature_count_max = 172L,
    seed = 5003L,
    data_sha256 = paste(rep("a", 64L), collapse = ""),
    stringsAsFactors = FALSE
  )
}

test_that("run manifests start incomplete and have stable identifiers", {
  now <- as.POSIXct("2026-08-08 00:00:00", tz = "UTC")
  manifest <- new_run_manifest(
    protocol = "baseline",
    data_sha256 = paste(rep("a", 64L), collapse = ""),
    seed = 5003L,
    now = now
  )

  expect_identical(manifest$run_id, "baseline-20260808T000000Z-aaaaaaaa-5003")
  expect_identical(manifest$status, "started")
  expect_identical(manifest$generated_at_utc, "2026-08-08T00:00:00Z")
})

test_that("the required metrics schema accepts valid rows and rejects omissions", {
  frame <- valid_metrics_frame()

  expect_silent(validate_metrics_schema(frame))
  expect_error(
    validate_metrics_schema(frame[, setdiff(names(frame), "data_sha256")]),
    "missing required columns"
  )
})

test_that("run artifact writes are scoped and path traversal is rejected", {
  root <- tempfile("artifact-root-")
  dir.create(root)
  old <- options(smartphone.har.project_root = root)
  on.exit(options(old), add = TRUE)
  manifest <- new_run_manifest(
    "baseline",
    paste(rep("a", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 00:00:00", tz = "UTC")
  )
  frame <- valid_metrics_frame(manifest$run_id)

  path <- write_run_artifact(frame, manifest, file.path("results", "metrics.csv"))

  expect_true(file.exists(path))
  expect_identical(
    normalizePath(path),
    normalizePath(file.path(root, "artifacts", "runs", manifest$run_id, "results", "metrics.csv"))
  )
  expect_error(
    write_run_artifact(frame, manifest, file.path("..", "escape.csv")),
    "relative path"
  )
})

test_that("run plots are written atomically inside the run directory", {
  root <- tempfile("artifact-root-")
  dir.create(root)
  old <- options(smartphone.har.project_root = root)
  on.exit(options(old), add = TRUE)
  manifest <- new_run_manifest(
    "baseline",
    paste(rep("a", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 00:00:00", tz = "UTC")
  )
  plot <- ggplot2::ggplot(
    data.frame(x = 1, y = 1),
    ggplot2::aes(x, y)
  ) + ggplot2::geom_point()

  path <- write_run_plot(plot, manifest, file.path("figures", "test.png"))

  expect_true(file.exists(path))
  expect_gt(file.info(path)$size, 0)
  expect_error(
    write_run_plot(plot, manifest, file.path("..", "escape.png")),
    "relative path"
  )
})

test_that("a run cannot complete until every expected artifact has its run id", {
  root <- tempfile("artifact-root-")
  dir.create(root)
  old <- options(smartphone.har.project_root = root)
  on.exit(options(old), add = TRUE)
  manifest <- new_run_manifest(
    "baseline",
    paste(rep("a", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 00:00:00", tz = "UTC")
  )
  expected <- file.path("results", "metrics.csv")

  expect_error(complete_run_manifest(manifest, expected), "missing")

  write_run_artifact(valid_metrics_frame(manifest$run_id), manifest, expected)
  complete <- complete_run_manifest(manifest, expected)

  expect_identical(complete$status, "complete")
  stored <- utils::read.csv(
    file.path(root, "artifacts", "runs", manifest$run_id, "manifest.csv"),
    stringsAsFactors = FALSE
  )
  expect_identical(stored$status, "complete")
})
