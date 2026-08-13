synthetic_har <- function(subjects = 1:10, activities = LETTERS[1:3]) {
  grid <- expand.grid(
    subject = as.integer(subjects),
    Activity = activities,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  grid$Activity <- factor(grid$Activity, levels = activities)
  grid$x <- seq_len(nrow(grid)) / nrow(grid)
  grid[, c("subject", "x", "Activity")]
}

test_that("grouped folds never share a participant", {
  data <- synthetic_har()
  folds <- build_grouped_cv(data, seed = 5003L, k = 5L)

  expect_length(folds$index, 5L)
  expect_identical(names(folds$index), sprintf("Fold%02d", 1:5))

  for (name in names(folds$index)) {
    analysis_subjects <- unique(data$subject[folds$index[[name]]])
    assessment_subjects <- unique(data$subject[folds$index_out[[name]]])
    expect_length(intersect(analysis_subjects, assessment_subjects), 0L)
  }
})

test_that("baseline row split is deterministic and exhaustive", {
  data <- synthetic_har()
  first <- build_baseline_split(data, seed = 5003L)
  second <- build_baseline_split(data, seed = 5003L)

  expect_identical(first$train_index, second$train_index)
  expect_identical(first$test_index, second$test_index)
  expect_length(intersect(first$train_index, first$test_index), 0L)
  expect_setequal(c(first$train_index, first$test_index), seq_len(nrow(data)))
  expect_gt(length(first$subject_overlap), 0L)
})

test_that("official subject-wise splits reject participant overlap", {
  train <- synthetic_har(subjects = 1:5)
  test <- synthetic_har(subjects = 5:7)
  bundle <- list(train = train, test = test)

  expect_error(build_subjectwise_split(bundle), "participant overlap")
})

test_that("resample validation rejects participant leakage without row overlap", {
  data <- synthetic_har()
  assessment_rows <- c(2L, 11L, 21L)
  analysis_rows <- setdiff(seq_len(nrow(data)), assessment_rows)
  index <- setNames(rep(list(analysis_rows), 5L), sprintf("Fold%02d", 1:5))
  index_out <- setNames(rep(list(assessment_rows), 5L), sprintf("Fold%02d", 1:5))

  expect_error(
    validate_resamples(data, index, index_out, grouped = TRUE),
    "participant overlap"
  )
})

test_that("resample validation rejects out-of-range rows", {
  data <- synthetic_har()
  folds <- build_baseline_cv(data, seed = 5003L, k = 5L)
  folds$index[[1]] <- c(folds$index[[1]], nrow(data) + 1L)

  expect_error(
    validate_resamples(data, folds$index, folds$index_out, grouped = FALSE),
    "outside"
  )
})

test_that("resample validation rejects an analysis fold missing an activity", {
  data <- synthetic_har()
  folds <- build_baseline_cv(data, seed = 5003L, k = 5L)
  all_rows <- seq_len(nrow(data))
  first_name <- names(folds$index)[[1]]
  without_a <- folds$index[[first_name]][data$Activity[folds$index[[first_name]]] != "A"]
  folds$index[[first_name]] <- without_a
  folds$index_out[[first_name]] <- setdiff(all_rows, without_a)

  expect_error(
    validate_resamples(data, folds$index, folds$index_out, grouped = FALSE),
    "Activity level"
  )
})
