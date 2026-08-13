assert_five_folds <- function(k) {
  if (length(k) != 1L || is.na(k) || as.integer(k) != 5L) {
    stop("This project requires exactly five folds.", call. = FALSE)
  }

  5L
}

stable_fold_names <- function(folds) {
  names(folds) <- sprintf("Fold%02d", seq_along(folds))
  folds
}

validate_resamples <- function(data, index, index_out, grouped) {
  if (!is.data.frame(data) || !all(c("Activity", "subject") %in% names(data))) {
    stop("Resample data must contain Activity and subject.", call. = FALSE)
  }
  if (!is.list(index) || !is.list(index_out) ||
      length(index) != 5L || length(index_out) != 5L) {
    stop("Resamples must contain exactly five folds.", call. = FALSE)
  }
  if (is.null(names(index)) || !identical(names(index), names(index_out))) {
    stop("Analysis and assessment fold names must match.", call. = FALSE)
  }

  all_rows <- seq_len(nrow(data))
  all_activities <- levels(data$Activity)

  for (fold_name in names(index)) {
    analysis_rows <- index[[fold_name]]
    assessment_rows <- index_out[[fold_name]]
    fold_rows <- c(analysis_rows, assessment_rows)

    if (!length(analysis_rows) || !length(assessment_rows)) {
      stop("Every fold must contain analysis and assessment rows.", call. = FALSE)
    }
    if (anyNA(fold_rows) || any(fold_rows < 1L) || any(fold_rows > nrow(data))) {
      stop("A resample row is outside the source data.", call. = FALSE)
    }
    if (anyDuplicated(analysis_rows) > 0L ||
        anyDuplicated(assessment_rows) > 0L) {
      stop("A resample contains duplicate row indices.", call. = FALSE)
    }
    if (length(intersect(analysis_rows, assessment_rows))) {
      stop("Analysis and assessment rows overlap.", call. = FALSE)
    }
    if (!setequal(fold_rows, all_rows)) {
      stop("A fold does not partition every source row exactly once.", call. = FALSE)
    }

    analysis_activities <- levels(droplevels(data$Activity[analysis_rows]))
    assessment_activities <- levels(droplevels(data$Activity[assessment_rows]))

    if (!setequal(analysis_activities, all_activities) ||
        !setequal(assessment_activities, all_activities)) {
      stop("A fold omits an Activity level.", call. = FALSE)
    }

    if (isTRUE(grouped)) {
      analysis_subjects <- unique(data$subject[analysis_rows])
      assessment_subjects <- unique(data$subject[assessment_rows])

      if (length(intersect(analysis_subjects, assessment_subjects))) {
        stop("Grouped fold participant overlap detected.", call. = FALSE)
      }
    }
  }

  invisible(TRUE)
}

build_baseline_split <- function(combined, seed = PROJECT_SEED) {
  if (!is.data.frame(combined) ||
      !all(c("Activity", "subject") %in% names(combined))) {
    stop("Baseline data must contain Activity and subject.", call. = FALSE)
  }

  set.seed(seed)
  train_index <- caret::createDataPartition(
    combined$Activity,
    p = 0.7,
    list = FALSE
  )[, 1]
  train_index <- sort(unique(as.integer(train_index)))
  test_index <- setdiff(seq_len(nrow(combined)), train_index)

  list(
    protocol = "baseline",
    train = combined[train_index, , drop = FALSE],
    test = combined[test_index, , drop = FALSE],
    train_index = train_index,
    test_index = test_index,
    subject_overlap = intersect(
      unique(combined$subject[train_index]),
      unique(combined$subject[test_index])
    )
  )
}

build_subjectwise_split <- function(bundle) {
  if (!is.list(bundle) || !all(c("train", "test") %in% names(bundle))) {
    stop("Subject-wise split requires official train and test data.", call. = FALSE)
  }

  train <- bundle$train
  test <- bundle$test
  overlap <- intersect(unique(train$subject), unique(test$subject))

  if (length(overlap)) {
    stop("Official participant overlap detected.", call. = FALSE)
  }

  list(
    protocol = "subjectwise",
    train = train,
    test = test,
    train_index = seq_len(nrow(train)),
    test_index = seq_len(nrow(test)),
    subject_overlap = overlap
  )
}

build_baseline_cv <- function(train, seed = PROJECT_SEED, k = 5L) {
  k <- assert_five_folds(k)
  set.seed(seed)
  index <- caret::createFolds(train$Activity, k = k, returnTrain = TRUE)
  index <- lapply(index, function(rows) sort(unique(as.integer(rows))))
  index <- stable_fold_names(index)
  all_rows <- seq_len(nrow(train))
  index_out <- lapply(index, function(rows) setdiff(all_rows, rows))

  validate_resamples(train, index, index_out, grouped = FALSE)

  list(index = index, index_out = index_out)
}

build_grouped_cv <- function(train, seed = PROJECT_SEED, k = 5L) {
  k <- assert_five_folds(k)

  if (length(unique(train$subject)) < k) {
    stop("Grouped CV requires at least five participants.", call. = FALSE)
  }

  set.seed(seed)
  index <- caret::groupKFold(train$subject, k = k)
  index <- lapply(index, function(rows) sort(unique(as.integer(rows))))
  index <- stable_fold_names(index)
  all_rows <- seq_len(nrow(train))
  index_out <- lapply(index, function(rows) setdiff(all_rows, rows))

  validate_resamples(train, index, index_out, grouped = TRUE)

  list(index = index, index_out = index_out)
}
