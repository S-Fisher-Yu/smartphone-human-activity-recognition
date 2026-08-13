uci_predictor_names <- function(data) {
  setdiff(names(data), c("subject", "Activity", "Activity_id", ".partition"))
}

validate_zip_entry_names <- function(entry_names) {
  if (!length(entry_names) || anyNA(entry_names) || any(!nzchar(entry_names))) {
    stop("ZIP archive contains an empty entry name.", call. = FALSE)
  }

  normalized <- gsub("\\\\", "/", entry_names)
  unsafe <- grepl("^/", normalized) |
    grepl("^[A-Za-z]:", normalized) |
    grepl("(^|/)[.][.](/|$)", normalized)

  if (any(unsafe)) {
    stop("ZIP archive contains an unsafe path.", call. = FALSE)
  }

  invisible(entry_names)
}

validate_uci_har <- function(bundle, strict_dimensions = TRUE) {
  required <- c("train", "test", "combined", "name_map")

  if (!is.list(bundle) || !all(required %in% names(bundle))) {
    stop("UCI bundle is missing a required component.", call. = FALSE)
  }

  train <- bundle$train
  test <- bundle$test
  combined <- bundle$combined
  predictor_names <- uci_predictor_names(train)

  if (!identical(predictor_names, uci_predictor_names(test))) {
    stop("Official train and test predictor schemas differ.", call. = FALSE)
  }
  if (!length(predictor_names)) {
    stop("UCI bundle contains no predictors.", call. = FALSE)
  }
  if (anyDuplicated(predictor_names) > 0L ||
      anyDuplicated(bundle$name_map$analysis_name) > 0L) {
    stop("UCI bundle contains duplicate analysis feature names.", call. = FALSE)
  }

  numeric_train <- vapply(
    train[, predictor_names, drop = FALSE],
    is.numeric,
    logical(1)
  )
  numeric_test <- vapply(
    test[, predictor_names, drop = FALSE],
    is.numeric,
    logical(1)
  )

  if (!all(numeric_train) || !all(numeric_test)) {
    stop("All UCI predictors must be numeric.", call. = FALSE)
  }
  if (anyNA(train[, predictor_names, drop = FALSE]) ||
      anyNA(test[, predictor_names, drop = FALSE])) {
    stop("UCI bundle contains missing predictor values.", call. = FALSE)
  }
  if (anyNA(train$Activity) || anyNA(test$Activity)) {
    stop("UCI bundle contains missing outcome values.", call. = FALSE)
  }
  if (anyNA(train$subject) || anyNA(test$subject)) {
    stop("UCI bundle contains missing participant identifiers.", call. = FALSE)
  }
  if (!identical(levels(train$Activity), levels(test$Activity))) {
    stop("Official train and test activity levels differ.", call. = FALSE)
  }

  participant_overlap <- intersect(unique(train$subject), unique(test$subject))

  if (length(participant_overlap)) {
    stop("Official participant overlap detected.", call. = FALSE)
  }
  if (nrow(combined) != nrow(train) + nrow(test)) {
    stop("Combined row count does not match official partitions.", call. = FALSE)
  }

  if (strict_dimensions) {
    if (nrow(combined) != EXPECTED_TOTAL_ROWS) {
      stop("Unexpected total rows in UCI bundle.", call. = FALSE)
    }
    if (nrow(train) != EXPECTED_TRAIN_ROWS) {
      stop("Unexpected official train rows in UCI bundle.", call. = FALSE)
    }
    if (nrow(test) != EXPECTED_TEST_ROWS) {
      stop("Unexpected official test rows in UCI bundle.", call. = FALSE)
    }
    if (length(predictor_names) != EXPECTED_FEATURES) {
      stop("Unexpected numeric predictor count in UCI bundle.", call. = FALSE)
    }
    if (nlevels(train$Activity) != 6L) {
      stop("Unexpected activity level count in UCI bundle.", call. = FALSE)
    }
    if (length(unique(train$subject)) != 21L) {
      stop("Unexpected official train participant count.", call. = FALSE)
    }
    if (length(unique(test$subject)) != 9L) {
      stop("Unexpected official test participant count.", call. = FALSE)
    }
  }

  invisible(list(
    train_rows = nrow(train),
    test_rows = nrow(test),
    total_rows = nrow(combined),
    predictors = length(predictor_names),
    train_participants = length(unique(train$subject)),
    test_participants = length(unique(test$subject)),
    participant_overlap = length(participant_overlap)
  ))
}
