required_metrics_columns <- function() {
  c(
    "run_id", "generated_at_utc", "protocol", "model_id", "model_label",
    "selected_hyperparameters", "cv_accuracy", "test_accuracy", "test_kappa",
    "test_macro_f1", "train_rows", "test_rows", "train_subjects", "test_subjects",
    "subject_overlap", "final_feature_count", "cv_feature_count_min",
    "cv_feature_count_median", "cv_feature_count_max", "seed", "data_sha256"
  )
}

new_run_manifest <- function(
    protocol,
    data_sha256,
    seed = PROJECT_SEED,
    now = Sys.time()) {
  if (!protocol %in% c("baseline", "subjectwise")) {
    stop("Unknown run protocol.", call. = FALSE)
  }
  if (length(data_sha256) != 1L ||
      !grepl("^[0-9a-f]{64}$", data_sha256)) {
    stop("Run data SHA-256 must be 64 lowercase hexadecimal characters.", call. = FALSE)
  }
  if (length(seed) != 1L || is.na(seed)) {
    stop("Run seed must be one non-missing value.", call. = FALSE)
  }
  if (length(now) != 1L || is.na(now)) {
    stop("Run timestamp must be one non-missing value.", call. = FALSE)
  }

  compact_time <- format(now, "%Y%m%dT%H%M%SZ", tz = "UTC")
  generated_at <- format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  run_id <- paste(
    protocol,
    compact_time,
    substr(data_sha256, 1L, 8L),
    as.integer(seed),
    sep = "-"
  )

  data.frame(
    run_id = run_id,
    generated_at_utc = generated_at,
    protocol = protocol,
    status = "started",
    seed = as.integer(seed),
    data_sha256 = data_sha256,
    stringsAsFactors = FALSE
  )
}

validate_metrics_schema <- function(frame) {
  if (!is.data.frame(frame) || !nrow(frame)) {
    stop("Metrics artifact must be a non-empty data frame.", call. = FALSE)
  }

  required <- required_metrics_columns()
  missing_columns <- setdiff(required, names(frame))

  if (length(missing_columns)) {
    stop(
      paste("Metrics artifact is missing required columns:", paste(missing_columns, collapse = ", ")),
      call. = FALSE
    )
  }

  frame <- frame[, required, drop = FALSE]

  if (anyNA(frame)) {
    stop("Metrics artifact cannot contain missing values.", call. = FALSE)
  }
  if (any(!frame$protocol %in% c("baseline", "subjectwise"))) {
    stop("Metrics artifact contains an unknown protocol.", call. = FALSE)
  }
  if (any(!nzchar(frame$run_id)) || any(!nzchar(frame$model_id)) ||
      any(!nzchar(frame$model_label))) {
    stop("Metrics identity fields cannot be empty.", call. = FALSE)
  }
  if (!is.character(frame$selected_hyperparameters)) {
    stop("Selected hyperparameters must be serialized text.", call. = FALSE)
  }
  if (any(!grepl("^[0-9a-f]{64}$", frame$data_sha256))) {
    stop("Metrics data SHA-256 is invalid.", call. = FALSE)
  }

  metric_columns <- c("cv_accuracy", "test_accuracy", "test_kappa", "test_macro_f1")
  count_columns <- c(
    "train_rows", "test_rows", "train_subjects", "test_subjects",
    "subject_overlap", "final_feature_count", "cv_feature_count_min",
    "cv_feature_count_median", "cv_feature_count_max", "seed"
  )

  if (any(!vapply(frame[, c(metric_columns, count_columns), drop = FALSE], is.numeric, logical(1)))) {
    stop("Metrics and count columns must be numeric.", call. = FALSE)
  }
  numeric_values <- unlist(frame[, c(metric_columns, count_columns), drop = FALSE], use.names = FALSE)

  if (any(!is.finite(numeric_values))) {
    stop("Metrics artifact contains non-finite numeric values.", call. = FALSE)
  }
  if (any(frame$cv_accuracy < 0 | frame$cv_accuracy > 1) ||
      any(frame$test_accuracy < 0 | frame$test_accuracy > 1) ||
      any(frame$test_macro_f1 < 0 | frame$test_macro_f1 > 1) ||
      any(frame$test_kappa < -1 | frame$test_kappa > 1)) {
    stop("Classification metrics are outside valid ranges.", call. = FALSE)
  }
  if (any(frame$train_rows <= 0) || any(frame$test_rows <= 0) ||
      any(frame$train_subjects <= 0) || any(frame$test_subjects <= 0) ||
      any(frame$subject_overlap < 0) || any(frame$final_feature_count <= 0) ||
      any(frame$cv_feature_count_min <= 0)) {
    stop("Metrics artifact contains invalid count values.", call. = FALSE)
  }
  if (any(frame$cv_feature_count_min > frame$cv_feature_count_median) ||
      any(frame$cv_feature_count_median > frame$cv_feature_count_max)) {
    stop("CV feature count summary is not ordered.", call. = FALSE)
  }

  invisible(TRUE)
}

validate_artifact_relative_path <- function(relative_path) {
  if (length(relative_path) != 1L || is.na(relative_path) || !nzchar(relative_path)) {
    stop("Artifact relative path must be one non-empty value.", call. = FALSE)
  }

  normalized <- gsub("\\\\", "/", relative_path)
  unsafe <- grepl("^/", normalized) |
    grepl("^[A-Za-z]:", normalized) |
    grepl("(^|/)[.][.](/|$)", normalized)

  if (unsafe) {
    stop("Artifact relative path cannot escape the run directory.", call. = FALSE)
  }

  normalized
}

write_run_artifact <- function(frame, run, relative_path, overwrite = FALSE) {
  if (!is.data.frame(frame) || !is.data.frame(run) || nrow(run) != 1L) {
    stop("Artifact frame and one-row run manifest are required.", call. = FALSE)
  }
  if (!all(c("run_id", "status") %in% names(run))) {
    stop("Run manifest is missing identity fields.", call. = FALSE)
  }
  if (!grepl("^[A-Za-z0-9-]+$", run$run_id)) {
    stop("Run identifier contains unsafe characters.", call. = FALSE)
  }
  if ("run_id" %in% names(frame) && any(frame$run_id != run$run_id)) {
    stop("Artifact run_id does not match the run manifest.", call. = FALSE)
  }

  relative_path <- validate_artifact_relative_path(relative_path)
  destination <- project_path(
    "artifacts",
    "runs",
    run$run_id,
    relative_path
  )

  if (file.exists(destination) && !isTRUE(overwrite)) {
    stop("Run artifact already exists.", call. = FALSE)
  }

  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  partial <- paste0(destination, ".part")
  on.exit(if (file.exists(partial)) unlink(partial, force = TRUE), add = TRUE)
  utils::write.csv(frame, partial, row.names = FALSE)

  if (file.exists(destination)) {
    if (!file.copy(partial, destination, overwrite = TRUE)) {
      stop("Run artifact could not be replaced.", call. = FALSE)
    }
    unlink(partial, force = TRUE)
  } else if (!file.rename(partial, destination)) {
    stop("Run artifact could not be moved into place.", call. = FALSE)
  }

  normalizePath(destination)
}

write_run_plot <- function(
    plot,
    run,
    relative_path,
    width = 8,
    height = 5,
    dpi = 144,
    overwrite = FALSE) {
  if (!inherits(plot, "ggplot") || !is.data.frame(run) || nrow(run) != 1L ||
      !all(c("run_id", "status") %in% names(run))) {
    stop("A ggplot and one-row run manifest are required.", call. = FALSE)
  }
  if (!grepl("^[A-Za-z0-9-]+$", run$run_id)) {
    stop("Run identifier contains unsafe characters.", call. = FALSE)
  }

  relative_path <- validate_artifact_relative_path(relative_path)

  if (tolower(tools::file_ext(relative_path)) != "png") {
    stop("Run plots must use a PNG relative path.", call. = FALSE)
  }
  if (any(!is.finite(c(width, height, dpi))) ||
      width <= 0 || height <= 0 || dpi <= 0) {
    stop("Run plot dimensions must be positive finite values.", call. = FALSE)
  }

  destination <- project_path(
    "artifacts",
    "runs",
    run$run_id,
    relative_path
  )

  if (file.exists(destination) && !isTRUE(overwrite)) {
    stop("Run plot already exists.", call. = FALSE)
  }

  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  partial <- paste0(destination, ".part")
  on.exit(if (file.exists(partial)) unlink(partial, force = TRUE), add = TRUE)
  ggplot2::ggsave(
    filename = partial,
    plot = plot,
    device = "png",
    width = width,
    height = height,
    dpi = dpi,
    bg = "white"
  )

  if (file.exists(destination)) {
    if (!file.copy(partial, destination, overwrite = TRUE)) {
      stop("Run plot could not be replaced.", call. = FALSE)
    }
    unlink(partial, force = TRUE)
  } else if (!file.rename(partial, destination)) {
    stop("Run plot could not be moved into place.", call. = FALSE)
  }

  normalizePath(destination)
}

complete_run_manifest <- function(run, expected_relative_paths, now = Sys.time()) {
  if (!is.data.frame(run) || nrow(run) != 1L || !identical(run$status, "started")) {
    stop("Only a started one-row run manifest can be completed.", call. = FALSE)
  }
  if (!length(expected_relative_paths)) {
    stop("At least one expected artifact is required.", call. = FALSE)
  }

  for (relative_path in expected_relative_paths) {
    relative_path <- validate_artifact_relative_path(relative_path)
    path <- project_path("artifacts", "runs", run$run_id, relative_path)

    if (!file.exists(path) || file.info(path)$size <= 0) {
      stop("An expected run artifact is missing or empty.", call. = FALSE)
    }
    if (tolower(tools::file_ext(path)) == "csv") {
      artifact <- utils::read.csv(path, stringsAsFactors = FALSE)

      if (!"run_id" %in% names(artifact) || any(artifact$run_id != run$run_id)) {
        stop("An expected artifact has a mixed or missing run_id.", call. = FALSE)
      }
    }
  }

  run$status <- "complete"
  run$completed_at_utc <- format(now, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  write_run_artifact(run, run, "manifest.csv", overwrite = TRUE)
  run
}
