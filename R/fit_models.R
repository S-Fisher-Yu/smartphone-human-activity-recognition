make_train_control <- function(index, index_out) {
  if (!is.list(index) || !is.list(index_out) ||
      !identical(names(index), names(index_out)) || !length(index)) {
    stop("Training and assessment indices must be matching named lists.", call. = FALSE)
  }

  caret::trainControl(
    method = "cv",
    index = index,
    indexOut = index_out,
    returnResamp = "all",
    savePredictions = "final",
    allowParallel = FALSE,
    preProcOptions = list(thresh = 0.95)
  )
}

fit_registered_model <- function(
    training,
    spec,
    control,
    seed = PROJECT_SEED,
    recipe = NULL) {
  required_spec <- c(
    "label", "method", "tune_grid", "baseline_preprocess", "fixed_args"
  )

  if (!is.data.frame(training) || !"Activity" %in% names(training)) {
    stop("Model training data must contain Activity.", call. = FALSE)
  }
  if (!all(required_spec %in% names(spec))) {
    stop("Model specification is incomplete.", call. = FALSE)
  }
  required_control <- c("method", "index", "indexOut", "summaryFunction")

  if (!is.list(control) || !all(required_control %in% names(control))) {
    stop("A caret trainControl object is required.", call. = FALSE)
  }

  set.seed(seed)

  if (is.null(recipe)) {
    predictor_names <- setdiff(
      names(training),
      c("subject", "Activity", ".partition")
    )
    if (!length(predictor_names)) {
      stop("Model training data contains no predictors.", call. = FALSE)
    }

    arguments <- list(
      x = training[, predictor_names, drop = FALSE],
      y = training$Activity,
      method = spec$method,
      metric = "Accuracy",
      tuneGrid = spec$tune_grid,
      trControl = control,
      preProcess = if (length(spec$baseline_preprocess)) {
        spec$baseline_preprocess
      } else {
        NULL
      }
    )
    fit <- do.call(caret::train, c(arguments, spec$fixed_args))
    attr(fit, "smartphone_har_predictors") <- predictor_names
    attr(fit, "smartphone_har_recipe") <- FALSE
  } else {
    if (!inherits(recipe, "recipe")) {
      stop("Leakage-aware fitting requires a recipes recipe.", call. = FALSE)
    }

    arguments <- list(
      x = recipe,
      data = training,
      method = spec$method,
      metric = "Accuracy",
      tuneGrid = spec$tune_grid,
      trControl = control
    )
    fit <- do.call(caret::train, c(arguments, spec$fixed_args))
    attr(fit, "smartphone_har_predictors") <- NULL
    attr(fit, "smartphone_har_recipe") <- TRUE
  }

  attr(fit, "smartphone_har_model_label") <- spec$label
  attr(fit, "smartphone_har_model_method") <- spec$method
  fit
}

evaluate_fitted_model <- function(fit, test, model_id) {
  if (!inherits(fit, "train") || !is.data.frame(test) ||
      !"Activity" %in% names(test)) {
    stop("A caret fit and labelled test data are required.", call. = FALSE)
  }

  new_data <- if (isTRUE(attr(fit, "smartphone_har_recipe"))) {
    test
  } else {
    predictors <- attr(fit, "smartphone_har_predictors")
    test[, predictors, drop = FALSE]
  }
  prediction <- stats::predict(fit, newdata = new_data)
  prediction <- factor(prediction, levels = levels(test$Activity))
  metrics <- compute_classification_metrics(test$Activity, prediction)
  confusion <- as.data.frame(
    table(truth = test$Activity, prediction = prediction),
    stringsAsFactors = FALSE
  )
  names(confusion)[[3]] <- "n"

  list(
    model_id = model_id,
    prediction = prediction,
    metrics = metrics,
    confusion = confusion
  )
}

selected_cv_accuracy <- function(fit) {
  matches <- rep(TRUE, nrow(fit$results))

  for (parameter in names(fit$bestTune)) {
    matches <- matches &
      fit$results[[parameter]] == fit$bestTune[[parameter]][[1]]
  }

  selected <- fit$results[matches, , drop = FALSE]

  if (nrow(selected) != 1L || !is.finite(selected$Accuracy[[1]])) {
    stop("Selected CV Accuracy could not be resolved uniquely.", call. = FALSE)
  }

  unname(selected$Accuracy[[1]])
}

baseline_source_row_order <- function(combined) {
  if (!".partition" %in% names(combined)) {
    return("bundle_combined_in_input_order")
  }

  partitions <- as.character(combined$.partition)
  transitions <- rle(partitions)$values

  if (identical(transitions, c("train", "test"))) {
    "official_uci_train_then_test"
  } else {
    "bundle_combined_in_input_order"
  }
}

baseline_class_balance <- function(split, run) {
  frames <- lapply(c("train", "test"), function(split_name) {
    counts <- as.data.frame(
      table(activity = split[[split_name]]$Activity),
      stringsAsFactors = FALSE
    )
    names(counts)[[2]] <- "n"
    counts$proportion <- counts$n / sum(counts$n)
    counts$split <- split_name
    counts
  })
  result <- do.call(rbind, frames)
  rownames(result) <- NULL

  cbind(
    data.frame(
      run_id = run$run_id,
      protocol = run$protocol,
      stringsAsFactors = FALSE
    ),
    result[, c("split", "activity", "n", "proportion")]
  )
}

baseline_fold_audit <- function(training, folds, run) {
  rows <- lapply(names(folds$index), function(fold_name) {
    analysis_rows <- folds$index[[fold_name]]
    assessment_rows <- folds$index_out[[fold_name]]
    analysis_subjects <- unique(training$subject[analysis_rows])
    assessment_subjects <- unique(training$subject[assessment_rows])

    data.frame(
      run_id = run$run_id,
      protocol = run$protocol,
      fold = fold_name,
      analysis_rows = length(analysis_rows),
      assessment_rows = length(assessment_rows),
      analysis_subjects = length(analysis_subjects),
      assessment_subjects = length(assessment_subjects),
      subject_overlap = length(intersect(analysis_subjects, assessment_subjects)),
      stringsAsFactors = FALSE
    )
  })

  do.call(rbind, rows)
}

baseline_feature_selection <- function(training, selected_features, run) {
  features <- setdiff(names(training), c("subject", "Activity", ".partition"))
  status <- rep("kept", length(features))
  in_nzv <- features %in% selected_features$near_zero_variance
  in_correlation <- features %in% selected_features$high_correlation
  status[in_nzv] <- "near_zero_variance"
  status[in_correlation] <- "high_correlation"
  status[in_nzv & in_correlation] <- "near_zero_variance_and_high_correlation"

  data.frame(
    run_id = run$run_id,
    protocol = run$protocol,
    feature = features,
    status = status,
    correlation_cutoff = selected_features$correlation_cutoff,
    stringsAsFactors = FALSE
  )
}

run_baseline <- function(bundle, model_ids, run) {
  specs <- get_model_specs()

  if (!is.list(bundle) || !"combined" %in% names(bundle)) {
    stop("Baseline run requires a combined UCI bundle.", call. = FALSE)
  }
  if (!is.character(model_ids) || !length(model_ids) ||
      any(!model_ids %in% names(specs))) {
    stop("Baseline run contains an unknown model identifier.", call. = FALSE)
  }
  if (!is.data.frame(run) || nrow(run) != 1L ||
      !identical(run$protocol, "baseline") ||
      !identical(run$status, "started")) {
    stop("Baseline run requires a started baseline manifest.", call. = FALSE)
  }

  run$r_version <- R.version.string
  run$caret_version <- as.character(utils::packageVersion("caret"))
  run$source_row_order <- baseline_source_row_order(bundle$combined)
  run$split_strategy <- "caret::createDataPartition(p=0.70,stratified_by=Activity)"
  run$cv_strategy <- "caret::createFolds(k=5,stratified_by=Activity)"
  run$feature_filter_strategy <- paste0(
    "training_only_nearZeroVar_plus_findCorrelation(cutoff=0.90)"
  )
  write_run_artifact(run, run, "manifest.csv")
  split <- build_baseline_split(bundle$combined, run$seed)
  selected_features <- select_baseline_features(split$train)
  model_columns <- c(
    intersect("subject", names(split$train)),
    selected_features$kept,
    "Activity",
    intersect(".partition", names(split$train))
  )
  training <- split$train[, model_columns, drop = FALSE]
  test <- split$test[, model_columns, drop = FALSE]
  folds <- build_baseline_cv(training, run$seed, 5L)
  run$near_zero_variance_count <- as.integer(
    length(selected_features$near_zero_variance)
  )
  run$high_correlation_count <- as.integer(
    length(selected_features$high_correlation)
  )
  run$final_feature_count <- as.integer(length(selected_features$kept))
  run$fold_count <- as.integer(length(folds$index))
  write_run_artifact(run, run, "manifest.csv", overwrite = TRUE)
  control <- make_train_control(folds$index, folds$index_out)
  metric_rows <- list()
  fits <- list()
  confusion_tables <- list()
  diagnostic_frames <- list(
    class_balance = baseline_class_balance(split, run),
    fold_audit = baseline_fold_audit(training, folds, run),
    feature_selection = baseline_feature_selection(split$train, selected_features, run)
  )
  diagnostic_paths <- c(
    class_balance = file.path("diagnostics", "class_balance.csv"),
    fold_audit = file.path("diagnostics", "fold_audit.csv"),
    feature_selection = file.path("features", "feature_selection.csv")
  )

  for (artifact_name in names(diagnostic_frames)) {
    write_run_artifact(
      diagnostic_frames[[artifact_name]],
      run,
      diagnostic_paths[[artifact_name]]
    )
  }

  expected_paths <- unname(diagnostic_paths)

  for (model_id in model_ids) {
    spec <- specs[[model_id]]
    fit <- fit_registered_model(training, spec, control, run$seed)
    evaluation <- evaluate_fitted_model(fit, test, model_id)
    best_parameters <- fit$bestTune[1, , drop = FALSE]
    metric_rows[[model_id]] <- data.frame(
      run_id = run$run_id,
      generated_at_utc = run$generated_at_utc,
      protocol = run$protocol,
      model_id = model_id,
      model_label = spec$label,
      selected_hyperparameters = serialize_parameters(best_parameters),
      cv_accuracy = selected_cv_accuracy(fit),
      test_accuracy = evaluation$metrics$test_accuracy,
      test_kappa = evaluation$metrics$test_kappa,
      test_macro_f1 = evaluation$metrics$test_macro_f1,
      train_rows = nrow(training),
      test_rows = nrow(test),
      train_subjects = length(unique(training$subject)),
      test_subjects = length(unique(test$subject)),
      subject_overlap = length(split$subject_overlap),
      final_feature_count = length(selected_features$kept),
      cv_feature_count_min = length(selected_features$kept),
      cv_feature_count_median = length(selected_features$kept),
      cv_feature_count_max = length(selected_features$kept),
      seed = run$seed,
      data_sha256 = run$data_sha256,
      stringsAsFactors = FALSE
    )

    confusion <- cbind(
      data.frame(
        run_id = run$run_id,
        protocol = run$protocol,
        model_id = model_id,
        stringsAsFactors = FALSE
      ),
      evaluation$confusion
    )
    tuning <- cbind(
      data.frame(
        run_id = run$run_id,
        protocol = run$protocol,
        model_id = model_id,
        stringsAsFactors = FALSE
      ),
      fit$results
    )
    confusion_path <- file.path("confusion", paste0(model_id, ".csv"))
    tuning_path <- file.path("tuning", paste0(model_id, ".csv"))
    write_run_artifact(confusion, run, confusion_path)
    write_run_artifact(tuning, run, tuning_path)
    expected_paths <- c(expected_paths, confusion_path, tuning_path)
    fits[[model_id]] <- fit
    confusion_tables[[model_id]] <- confusion
  }

  metrics <- do.call(rbind, metric_rows)
  rownames(metrics) <- NULL
  validate_metrics_schema(metrics)
  metrics_path <- file.path("results", "baseline_metrics.csv")
  write_run_artifact(metrics, run, metrics_path)
  expected_paths <- c(expected_paths, metrics_path)
  comparison_path <- file.path("figures", "model_comparison.png")
  write_run_plot(
    plot_model_comparison(metrics, run$protocol),
    run,
    comparison_path,
    width = 8.5,
    height = 5.2
  )
  expected_paths <- c(expected_paths, comparison_path)

  for (model_id in model_ids) {
    confusion_path <- file.path(
      "figures",
      paste0("confusion_", model_id, ".png")
    )
    write_run_plot(
      plot_confusion_matrix(
        confusion_tables[[model_id]],
        specs[[model_id]]$label,
        run$protocol
      ),
      run,
      confusion_path,
      width = 8,
      height = 6.2
    )
    expected_paths <- c(expected_paths, confusion_path)
  }

  completed <- complete_run_manifest(run, expected_paths)

  list(
    manifest = completed,
    metrics = metrics,
    fits = fits,
    confusion = confusion_tables,
    split = split,
    selected_features = selected_features,
    expected_artifacts = expected_paths
  )
}

validate_subjectwise_folds <- function(training, folds) {
  tryCatch(
    validate_resamples(
      training,
      folds$index,
      folds$index_out,
      grouped = TRUE
    ),
    error = function(error) {
      stop(
        paste(
          "Subject-wise evaluation requires grouped participant folds:",
          conditionMessage(error)
        ),
        call. = FALSE
      )
    }
  )

  invisible(TRUE)
}

validate_subject_recipe <- function(recipe) {
  roles <- summary(recipe)
  subject_roles <- roles$role[roles$variable == "subject"]

  if (!length(subject_roles) || !all(subject_roles == "id") ||
      any(roles$variable == "subject" & roles$role == "predictor")) {
    stop("Subject must have the recipe ID role and cannot be a predictor.", call. = FALSE)
  }

  roles
}

final_recipe_feature_count <- function(fit) {
  if (!inherits(fit, "train") || !inherits(fit$recipe, "recipe")) {
    stop("A fitted caret recipe model is required for feature counting.", call. = FALSE)
  }

  predictors <- recipes::juice(fit$recipe, recipes::all_predictors())

  if (!ncol(predictors)) {
    stop("The final recipe contains no predictors.", call. = FALSE)
  }

  ncol(predictors)
}

run_subjectwise <- function(
    bundle,
    model_ids,
    run,
    cv = NULL,
    execute = TRUE) {
  specs <- get_model_specs()
  model_ids <- resolve_model_ids(model_ids)

  if (!is.list(bundle) || !all(c("train", "test") %in% names(bundle))) {
    stop("Subject-wise run requires official UCI train and test partitions.", call. = FALSE)
  }
  if (!is.data.frame(run) || nrow(run) != 1L ||
      !identical(run$protocol, "subjectwise") ||
      !identical(run$status, "started")) {
    stop("Subject-wise run requires a started subjectwise manifest.", call. = FALSE)
  }
  if (length(execute) != 1L || is.na(execute) || !is.logical(execute)) {
    stop("Subject-wise execute must be TRUE or FALSE.", call. = FALSE)
  }

  split <- build_subjectwise_split(bundle)
  training <- split$train
  test <- split$test
  folds <- if (is.null(cv)) {
    build_grouped_cv(training, run$seed, 5L)
  } else {
    cv
  }

  if (!is.list(folds) || !all(c("index", "index_out") %in% names(folds))) {
    stop("Subject-wise CV must provide analysis and assessment indices.", call. = FALSE)
  }

  validate_subjectwise_folds(training, folds)
  fold_audit <- baseline_fold_audit(training, folds, run)

  if (length(split$subject_overlap) || any(fold_audit$subject_overlap != 0L)) {
    stop("Subject-wise participant leakage detected before fitting.", call. = FALSE)
  }

  model_recipes <- lapply(model_ids, function(model_id) {
    build_leakage_recipe(model_id, training)
  })
  names(model_recipes) <- model_ids
  role_tables <- lapply(model_recipes, validate_subject_recipe)

  if (!isTRUE(execute)) {
    return(list(
      split = split,
      folds = folds,
      fold_audit = fold_audit,
      recipes = model_recipes,
      recipe_roles = if (length(role_tables) == 1L) role_tables[[1]] else role_tables
    ))
  }

  run$r_version <- R.version.string
  run$caret_version <- as.character(utils::packageVersion("caret"))
  run$source_row_order <- "official_uci_partitions_preserved"
  run$split_strategy <- "official_uci_participant_disjoint_holdout"
  run$cv_strategy <- "caret::groupKFold(k=5,group=subject)"
  run$feature_filter_strategy <- paste0(
    "fold_contained_recipe_nzv_corr_0.90_model_transformations"
  )
  run$fold_count <- as.integer(length(folds$index))
  run$official_holdout_subject_overlap <- as.integer(length(split$subject_overlap))
  run$maximum_grouped_fold_subject_overlap <- as.integer(
    max(fold_audit$subject_overlap)
  )
  write_run_artifact(run, run, "manifest.csv")

  class_balance <- baseline_class_balance(split, run)
  class_balance_path <- file.path("diagnostics", "class_balance.csv")
  fold_audit_path <- file.path("diagnostics", "fold_audit.csv")
  write_run_artifact(class_balance, run, class_balance_path)
  write_run_artifact(fold_audit, run, fold_audit_path)
  expected_paths <- c(class_balance_path, fold_audit_path)
  control <- make_train_control(folds$index, folds$index_out)
  metric_rows <- list()
  fits <- list()
  confusion_tables <- list()
  feature_audits <- list()

  for (model_id in model_ids) {
    spec <- specs[[model_id]]
    recipe <- model_recipes[[model_id]]
    feature_audit <- audit_recipe_feature_counts(
      recipe,
      training,
      folds$index,
      folds$index_out
    )
    fit <- fit_registered_model(
      training,
      spec,
      control,
      run$seed,
      recipe = recipe
    )
    baked_predictors <- recipes::juice(
      fit$recipe,
      recipes::all_predictors()
    )

    if ("subject" %in% names(baked_predictors)) {
      stop("Subject leaked into final model predictors.", call. = FALSE)
    }

    evaluation <- evaluate_fitted_model(fit, test, model_id)
    best_parameters <- fit$bestTune[1, , drop = FALSE]
    metric_rows[[model_id]] <- data.frame(
      run_id = run$run_id,
      generated_at_utc = run$generated_at_utc,
      protocol = run$protocol,
      model_id = model_id,
      model_label = spec$label,
      selected_hyperparameters = serialize_parameters(best_parameters),
      cv_accuracy = selected_cv_accuracy(fit),
      test_accuracy = evaluation$metrics$test_accuracy,
      test_kappa = evaluation$metrics$test_kappa,
      test_macro_f1 = evaluation$metrics$test_macro_f1,
      train_rows = nrow(training),
      test_rows = nrow(test),
      train_subjects = length(unique(training$subject)),
      test_subjects = length(unique(test$subject)),
      subject_overlap = length(split$subject_overlap),
      final_feature_count = final_recipe_feature_count(fit),
      cv_feature_count_min = feature_audit$minimum,
      cv_feature_count_median = feature_audit$median,
      cv_feature_count_max = feature_audit$maximum,
      seed = run$seed,
      data_sha256 = run$data_sha256,
      stringsAsFactors = FALSE
    )

    confusion <- cbind(
      data.frame(
        run_id = run$run_id,
        protocol = run$protocol,
        model_id = model_id,
        stringsAsFactors = FALSE
      ),
      evaluation$confusion
    )
    tuning <- cbind(
      data.frame(
        run_id = run$run_id,
        protocol = run$protocol,
        model_id = model_id,
        stringsAsFactors = FALSE
      ),
      fit$results
    )
    fold_features <- cbind(
      data.frame(
        run_id = run$run_id,
        protocol = run$protocol,
        model_id = model_id,
        stringsAsFactors = FALSE
      ),
      feature_audit$per_fold
    )
    confusion_path <- file.path("confusion", paste0(model_id, ".csv"))
    tuning_path <- file.path("tuning", paste0(model_id, ".csv"))
    feature_path <- file.path(
      "features",
      paste0(model_id, "_fold_feature_counts.csv")
    )
    write_run_artifact(confusion, run, confusion_path)
    write_run_artifact(tuning, run, tuning_path)
    write_run_artifact(fold_features, run, feature_path)
    expected_paths <- c(
      expected_paths,
      confusion_path,
      tuning_path,
      feature_path
    )
    fits[[model_id]] <- fit
    confusion_tables[[model_id]] <- confusion
    feature_audits[[model_id]] <- feature_audit
  }

  metrics <- do.call(rbind, metric_rows)
  rownames(metrics) <- NULL
  validate_metrics_schema(metrics)

  if (any(metrics$subject_overlap != 0)) {
    stop("Subject-wise metrics cannot record participant overlap.", call. = FALSE)
  }

  metrics_path <- file.path("results", "subjectwise_metrics.csv")
  write_run_artifact(metrics, run, metrics_path)
  expected_paths <- c(expected_paths, metrics_path)
  comparison_path <- file.path("figures", "model_comparison.png")
  write_run_plot(
    plot_model_comparison(metrics, run$protocol),
    run,
    comparison_path,
    width = 8.5,
    height = 5.2
  )
  expected_paths <- c(expected_paths, comparison_path)

  for (model_id in model_ids) {
    confusion_path <- file.path(
      "figures",
      paste0("confusion_", model_id, ".png")
    )
    write_run_plot(
      plot_confusion_matrix(
        confusion_tables[[model_id]],
        specs[[model_id]]$label,
        run$protocol
      ),
      run,
      confusion_path,
      width = 8,
      height = 6.2
    )
    expected_paths <- c(expected_paths, confusion_path)
  }

  completed <- complete_run_manifest(run, expected_paths)

  list(
    manifest = completed,
    metrics = metrics,
    fits = fits,
    confusion = confusion_tables,
    split = split,
    folds = folds,
    fold_audit = fold_audit,
    feature_audits = feature_audits,
    expected_artifacts = expected_paths
  )
}
