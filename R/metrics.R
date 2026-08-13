compute_classification_metrics <- function(truth, prediction) {
  if (!is.factor(truth) || !is.factor(prediction)) {
    stop("Truth and prediction must both be factors.", call. = FALSE)
  }
  if (!length(truth) || length(truth) != length(prediction)) {
    stop("Truth and prediction must have the same non-zero length.", call. = FALSE)
  }
  if (!identical(levels(truth), levels(prediction))) {
    stop("Truth and prediction must use identical factor levels.", call. = FALSE)
  }
  if (anyNA(truth) || anyNA(prediction)) {
    stop("Truth and prediction cannot contain missing values.", call. = FALSE)
  }

  confusion <- caret::confusionMatrix(prediction, truth)
  f1 <- if (is.null(dim(confusion$byClass))) {
    unname(confusion$byClass[["F1"]])
  } else {
    unname(confusion$byClass[, "F1"])
  }

  if (!length(f1) || anyNA(f1) || any(!is.finite(f1))) {
    stop("Per-class F1 contains a missing or non-finite value.", call. = FALSE)
  }

  values <- c(
    test_accuracy = unname(confusion$overall[["Accuracy"]]),
    test_kappa = unname(confusion$overall[["Kappa"]]),
    test_macro_f1 = mean(f1)
  )

  if (anyNA(values) || any(!is.finite(values))) {
    stop("Classification metrics contain a missing or non-finite value.", call. = FALSE)
  }

  as.data.frame(as.list(values), check.names = FALSE)
}

serialize_parameters <- function(values) {
  if (is.data.frame(values)) {
    if (nrow(values) != 1L) {
      stop("Hyperparameter data frames must contain exactly one row.", call. = FALSE)
    }
    values <- as.list(values[1, , drop = FALSE])
  } else if (!is.list(values)) {
    values <- as.list(values)
  }

  if (!length(values)) {
    return("")
  }
  if (is.null(names(values)) || anyNA(names(values)) || any(!nzchar(names(values)))) {
    stop("Hyperparameters must be named.", call. = FALSE)
  }

  values <- values[order(names(values))]
  encode_value <- function(value) {
    if (length(value) != 1L || is.na(value)) {
      stop("Each hyperparameter must be one non-missing value.", call. = FALSE)
    }
    if (is.logical(value)) {
      return(if (value) "TRUE" else "FALSE")
    }
    if (is.numeric(value)) {
      return(format(value, digits = 15L, scientific = FALSE, trim = TRUE))
    }

    as.character(value)
  }

  encoded <- vapply(values, encode_value, character(1))
  paste(paste(names(encoded), encoded, sep = "="), collapse = ";")
}
