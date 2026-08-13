validate_report_inputs <- function(
    metrics,
    manifest,
    protocol,
    required_models = NULL) {
  validate_metrics_schema(metrics)

  if (length(protocol) != 1L || !protocol %in% c("baseline", "subjectwise")) {
    stop("Report protocol must be baseline or subjectwise.", call. = FALSE)
  }

  manifest_columns <- c("run_id", "protocol", "status", "data_sha256")

  if (!is.data.frame(manifest) || nrow(manifest) != 1L ||
      !all(manifest_columns %in% names(manifest))) {
    stop("Report manifest must be one row with required identity fields.", call. = FALSE)
  }
  if (!identical(manifest$status, "complete")) {
    stop("Report manifest must be complete.", call. = FALSE)
  }
  if (!identical(manifest$protocol, protocol) ||
      length(unique(metrics$protocol)) != 1L ||
      !identical(unique(metrics$protocol), protocol)) {
    stop("Report protocol does not match its inputs.", call. = FALSE)
  }
  if (length(unique(metrics$run_id)) != 1L ||
      !identical(unique(metrics$run_id), manifest$run_id)) {
    stop("Report metrics and manifest run ID do not match.", call. = FALSE)
  }
  if (length(unique(metrics$data_sha256)) != 1L ||
      !identical(unique(metrics$data_sha256), manifest$data_sha256)) {
    stop("Report metrics and manifest data checksum do not match.", call. = FALSE)
  }

  if (!is.null(required_models)) {
    if (!is.character(required_models) || !length(required_models) ||
        anyNA(required_models) || anyDuplicated(required_models)) {
      stop("Report required model identifiers are invalid.", call. = FALSE)
    }
    if (anyDuplicated(metrics$model_id) ||
        !setequal(metrics$model_id, required_models) ||
        nrow(metrics) != length(required_models)) {
      stop("Report metrics do not contain the required model set.", call. = FALSE)
    }
  }

  invisible(TRUE)
}

cleanup_rendered_report_resources <- function(project_root, report_ids) {
  project_root <- normalizePath(project_root, mustWork = TRUE)

  if (!is.character(report_ids) || !length(report_ids) ||
      anyNA(report_ids) || any(!nzchar(report_ids))) {
    stop("Rendered report identifiers are invalid.", call. = FALSE)
  }

  artifact_output <- file.path(project_root, "artifacts")
  report_output <- file.path(artifact_output, "reports")
  copied_resources <- file.path(artifact_output, "artifacts")

  if (!dir.exists(copied_resources)) {
    return(invisible(FALSE))
  }

  copied_resources <- normalizePath(copied_resources, mustWork = TRUE)
  artifact_output <- normalizePath(artifact_output, mustWork = TRUE)
  artifact_output_key <- gsub("\\\\", "/", artifact_output)
  copied_resources_key <- gsub("\\\\", "/", copied_resources)
  expected_prefix <- paste0(artifact_output_key, "/")

  if (!startsWith(copied_resources_key, expected_prefix) ||
      !identical(basename(copied_resources), "artifacts")) {
    stop("Refusing to clean an unexpected report resource path.", call. = FALSE)
  }

  rendered_html <- file.path(report_output, paste0(report_ids, ".html"))
  if (any(!file.exists(rendered_html))) {
    stop("A rendered HTML report is missing before resource cleanup.", call. = FALSE)
  }

  external_references <- vapply(rendered_html, function(path) {
    html <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    grepl(
      "(?:src|href)=[\"']artifacts/",
      html,
      perl = TRUE
    )
  }, logical(1))
  if (any(external_references)) {
    stop("Rendered HTML still depends on copied report resources.", call. = FALSE)
  }

  unlink(copied_resources, recursive = TRUE, force = TRUE)
  if (dir.exists(copied_resources)) {
    stop("Copied report resources could not be cleaned.", call. = FALSE)
  }

  invisible(TRUE)
}

build_protocol_comparison <- function(
    baseline_metrics,
    subjectwise_metrics,
    baseline_manifest,
    subjectwise_manifest,
    model_ids) {
  model_ids <- resolve_model_ids(model_ids)
  baseline <- baseline_metrics[
    baseline_metrics$model_id %in% model_ids,
    ,
    drop = FALSE
  ]
  subjectwise <- subjectwise_metrics[
    subjectwise_metrics$model_id %in% model_ids,
    ,
    drop = FALSE
  ]

  validate_report_inputs(
    baseline,
    baseline_manifest,
    "baseline",
    model_ids
  )
  validate_report_inputs(
    subjectwise,
    subjectwise_manifest,
    "subjectwise",
    model_ids
  )

  if (!identical(baseline_manifest$data_sha256, subjectwise_manifest$data_sha256)) {
    stop("Protocol comparison data checksum does not match.", call. = FALSE)
  }

  baseline <- baseline[match(model_ids, baseline$model_id), , drop = FALSE]
  subjectwise <- subjectwise[match(model_ids, subjectwise$model_id), , drop = FALSE]

  if (!identical(baseline$model_label, subjectwise$model_label)) {
    stop("Protocol comparison model labels do not match.", call. = FALSE)
  }

  data.frame(
    baseline_run_id = baseline$run_id,
    subjectwise_run_id = subjectwise$run_id,
    model_id = model_ids,
    model_label = baseline$model_label,
    baseline_hyperparameters = baseline$selected_hyperparameters,
    subjectwise_hyperparameters = subjectwise$selected_hyperparameters,
    baseline_cv_accuracy = baseline$cv_accuracy,
    subjectwise_cv_accuracy = subjectwise$cv_accuracy,
    baseline_test_accuracy = baseline$test_accuracy,
    subjectwise_test_accuracy = subjectwise$test_accuracy,
    accuracy_delta_pp = 100 * (
      subjectwise$test_accuracy - baseline$test_accuracy
    ),
    baseline_test_kappa = baseline$test_kappa,
    subjectwise_test_kappa = subjectwise$test_kappa,
    baseline_test_macro_f1 = baseline$test_macro_f1,
    subjectwise_test_macro_f1 = subjectwise$test_macro_f1,
    macro_f1_delta_pp = 100 * (
      subjectwise$test_macro_f1 - baseline$test_macro_f1
    ),
    baseline_subject_overlap = baseline$subject_overlap,
    subjectwise_subject_overlap = subjectwise$subject_overlap,
    baseline_final_feature_count = baseline$final_feature_count,
    subjectwise_final_feature_count = subjectwise$final_feature_count,
    seed = baseline$seed,
    data_sha256 = baseline$data_sha256,
    stringsAsFactors = FALSE
  )
}
