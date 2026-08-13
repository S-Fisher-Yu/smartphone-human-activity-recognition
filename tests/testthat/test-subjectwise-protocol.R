synthetic_official_bundle <- function() {
  make_partition <- function(subjects, partition) {
    grid <- expand.grid(
      subject = subjects,
      Activity = c("A", "B", "C"),
      window = 1:2,
      KEEP.OUT.ATTRS = FALSE,
      stringsAsFactors = FALSE
    )
    activity_offset <- c(A = -3, B = 0, C = 3)
    grid$x1 <- unname(activity_offset[grid$Activity]) + grid$subject / 100 + grid$window / 1000
    grid$x2 <- unname(activity_offset[grid$Activity]) - grid$subject / 100 - grid$window / 1000
    grid$Activity <- factor(grid$Activity, levels = c("A", "B", "C"))
    grid$.partition <- partition
    grid$window <- NULL
    grid
  }

  train <- make_partition(1:10, "train")
  test <- make_partition(11:15, "test")

  list(train = train, test = test, combined = rbind(train, test))
}

test_that("subject-wise evaluation rejects row CV before execution", {
  bundle <- synthetic_official_bundle()
  split <- build_subjectwise_split(bundle)
  row_folds <- build_baseline_cv(split$train, seed = 5003L, k = 5L)
  run <- new_run_manifest(
    "subjectwise",
    paste(rep("c", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 02:00:00", tz = "UTC")
  )

  expect_error(
    run_subjectwise(
      bundle,
      model_ids = "knn",
      run = run,
      cv = row_folds,
      execute = FALSE
    ),
    "grouped participant folds"
  )
})

test_that("subject-wise preflight keeps participant boundaries and ID role", {
  bundle <- synthetic_official_bundle()
  run <- new_run_manifest(
    "subjectwise",
    paste(rep("c", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 02:00:00", tz = "UTC")
  )

  result <- run_subjectwise(
    bundle,
    model_ids = "knn",
    run = run,
    execute = FALSE
  )

  expect_length(result$split$subject_overlap, 0L)
  expect_true(all(result$fold_audit$subject_overlap == 0L))
  expect_true(all(result$recipe_roles$role[result$recipe_roles$variable == "subject"] == "id"))
  expect_false(any(
    result$recipe_roles$variable == "subject" &
      result$recipe_roles$role == "predictor"
  ))
})

test_that("subject-wise KNN writes a complete zero-overlap run", {
  root <- tempfile("subjectwise-run-")
  dir.create(root)
  old <- options(smartphone.har.project_root = root)
  on.exit(options(old), add = TRUE)
  bundle <- synthetic_official_bundle()
  run <- new_run_manifest(
    "subjectwise",
    paste(rep("c", 64L), collapse = ""),
    5003L,
    as.POSIXct("2026-08-08 02:00:00", tz = "UTC")
  )

  result <- run_subjectwise(bundle, "knn", run)

  expect_identical(result$manifest$status, "complete")
  expect_identical(result$metrics$protocol, "subjectwise")
  expect_equal(result$metrics$subject_overlap, 0)
  expect_true(all(result$fold_audit$subject_overlap == 0L))
  expect_gt(result$metrics$cv_feature_count_min, 0)
  expect_true(file.exists(file.path(
    root,
    "artifacts",
    "runs",
    run$run_id,
    "results",
    "subjectwise_metrics.csv"
  )))
})
