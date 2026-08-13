select_baseline_features <- function(train) {
  if (!is.data.frame(train) || !"Activity" %in% names(train)) {
    stop("Baseline training data must contain Activity.", call. = FALSE)
  }

  predictors <- setdiff(names(train), c("Activity", "subject", ".partition"))

  if (!length(predictors)) {
    stop("Baseline training data contains no predictors.", call. = FALSE)
  }
  if (any(!vapply(train[, predictors, drop = FALSE], is.numeric, logical(1)))) {
    stop("Baseline predictors must all be numeric.", call. = FALSE)
  }
  if (anyNA(train[, predictors, drop = FALSE])) {
    stop("Baseline predictors cannot contain missing values.", call. = FALSE)
  }

  nzv_index <- caret::nearZeroVar(train[, predictors, drop = FALSE])
  nzv_names <- predictors[nzv_index]
  zero_variance <- vapply(
    train[, predictors, drop = FALSE],
    function(x) length(unique(x)) <= 1L,
    logical(1)
  )
  correlation_candidates <- predictors[!zero_variance]
  correlated_names <- character()

  if (length(correlation_candidates) >= 2L) {
    correlation <- stats::cor(train[, correlation_candidates, drop = FALSE])

    if (anyNA(correlation) || any(!is.finite(correlation))) {
      stop("Training-only correlation matrix is not finite.", call. = FALSE)
    }

    high_correlation_index <- caret::findCorrelation(
      correlation,
      cutoff = 0.90
    )
    correlated_names <- correlation_candidates[high_correlation_index]
  }

  dropped <- unique(c(nzv_names, correlated_names))

  list(
    kept = setdiff(predictors, dropped),
    dropped = dropped,
    near_zero_variance = nzv_names,
    high_correlation = correlated_names,
    correlation_cutoff = 0.90
  )
}

build_leakage_recipe <- function(model_id, training) {
  specs <- get_model_specs()

  if (!model_id %in% names(specs)) {
    stop("Unknown model identifier.", call. = FALSE)
  }
  if (!is.data.frame(training) ||
      !all(c("subject", "Activity") %in% names(training))) {
    stop("Recipe training data must contain subject and Activity.", call. = FALSE)
  }

  spec <- specs[[model_id]]
  recipe <- recipes::recipe(Activity ~ ., data = training) |>
    recipes::update_role(subject, new_role = "id")

  if (".partition" %in% names(training)) {
    recipe <- recipes::step_rm(recipe, .partition)
  }

  recipe <- recipe |>
    recipes::step_nzv(recipes::all_predictors()) |>
    recipes::step_corr(
      recipes::all_numeric_predictors(),
      threshold = 0.90
    )

  if ("normalize" %in% spec$leakage_transforms) {
    recipe <- recipes::step_normalize(
      recipe,
      recipes::all_numeric_predictors()
    )
  }
  if ("pca" %in% spec$leakage_transforms) {
    recipe <- recipes::step_pca(
      recipe,
      recipes::all_numeric_predictors(),
      threshold = spec$pca_threshold
    )
  }

  recipe
}

audit_recipe_feature_counts <- function(recipe, data, index, index_out) {
  if (!inherits(recipe, "recipe")) {
    stop("A recipes recipe object is required.", call. = FALSE)
  }
  if (!is.list(index) || !is.list(index_out) ||
      !identical(names(index), names(index_out))) {
    stop("Analysis and assessment fold lists must have matching names.", call. = FALSE)
  }

  rows <- lapply(names(index), function(fold_name) {
    analysis_rows <- index[[fold_name]]
    assessment_rows <- index_out[[fold_name]]
    prepped <- recipes::prep(
      recipe,
      training = data[analysis_rows, , drop = FALSE],
      retain = TRUE
    )
    analysis_predictors <- recipes::juice(
      prepped,
      recipes::all_predictors()
    )
    assessment_predictors <- recipes::bake(
      prepped,
      new_data = data[assessment_rows, , drop = FALSE],
      recipes::all_predictors()
    )

    if (nrow(analysis_predictors) != length(analysis_rows) ||
        nrow(assessment_predictors) != length(assessment_rows)) {
      stop("Recipe preprocessing changed a fold row count.", call. = FALSE)
    }
    if (ncol(analysis_predictors) != ncol(assessment_predictors)) {
      stop("Analysis and assessment feature counts differ.", call. = FALSE)
    }
    if (anyNA(analysis_predictors) || anyNA(assessment_predictors)) {
      stop("Recipe preprocessing produced missing predictor values.", call. = FALSE)
    }

    data.frame(
      fold = fold_name,
      feature_count = ncol(analysis_predictors),
      stringsAsFactors = FALSE
    )
  })

  per_fold <- do.call(rbind, rows)

  list(
    per_fold = per_fold,
    minimum = min(per_fold$feature_count),
    median = stats::median(per_fold$feature_count),
    maximum = max(per_fold$feature_count)
  )
}
