get_model_specs <- function() {
  list(
    naive_bayes = list(
      label = "Naive Bayes",
      method = "naive_bayes",
      tune_grid = expand.grid(
        laplace = 0,
        usekernel = c(TRUE, FALSE),
        adjust = c(0.5, 1, 2),
        KEEP.OUT.ATTRS = FALSE,
        stringsAsFactors = FALSE
      ),
      baseline_preprocess = c("center", "scale"),
      leakage_transforms = "normalize",
      fixed_args = list()
    ),
    logistic_regression = list(
      label = "Logistic Regression",
      method = "multinom",
      tune_grid = expand.grid(
        decay = c(0, 0.001, 0.01, 0.1, 0.5),
        KEEP.OUT.ATTRS = FALSE,
        stringsAsFactors = FALSE
      ),
      baseline_preprocess = c("center", "scale", "pca"),
      leakage_transforms = c("normalize", "pca"),
      pca_threshold = 0.95,
      fixed_args = list(trace = FALSE, maxit = 200L, MaxNWts = 10000L)
    ),
    knn = list(
      label = "K-Nearest Neighbours",
      method = "knn",
      tune_grid = expand.grid(
        k = c(3, 5, 7, 9, 11, 15, 21),
        KEEP.OUT.ATTRS = FALSE,
        stringsAsFactors = FALSE
      ),
      baseline_preprocess = c("center", "scale"),
      leakage_transforms = "normalize",
      fixed_args = list()
    ),
    decision_tree = list(
      label = "Decision Tree",
      method = "rpart",
      tune_grid = expand.grid(
        cp = c(0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05),
        KEEP.OUT.ATTRS = FALSE,
        stringsAsFactors = FALSE
      ),
      baseline_preprocess = character(),
      leakage_transforms = character(),
      fixed_args = list()
    ),
    random_forest = list(
      label = "Random Forest",
      method = "rf",
      tune_grid = expand.grid(
        mtry = c(8, 15, 25),
        KEEP.OUT.ATTRS = FALSE,
        stringsAsFactors = FALSE
      ),
      baseline_preprocess = character(),
      leakage_transforms = character(),
      fixed_args = list(ntree = 50L)
    )
  )
}

resolve_model_ids <- function(requested) {
  available <- names(get_model_specs())

  if (!is.character(requested) || !length(requested) ||
      anyNA(requested) || any(!nzchar(requested))) {
    stop("Model requests must be non-empty identifiers.", call. = FALSE)
  }
  if (anyDuplicated(requested)) {
    stop("Model requests cannot contain duplicated identifiers.", call. = FALSE)
  }
  if ("all" %in% requested) {
    if (length(requested) != 1L) {
      stop("The all model request cannot be combined with model identifiers.", call. = FALSE)
    }

    return(available)
  }
  unknown <- setdiff(requested, available)

  if (length(unknown)) {
    stop(
      paste("Model request contains an unknown identifier:", paste(unknown, collapse = ", ")),
      call. = FALSE
    )
  }

  requested
}
