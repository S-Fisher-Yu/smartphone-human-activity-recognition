find_project_root <- function(start = ".") {
  current <- normalizePath(start, mustWork = TRUE)

  repeat {
    if (all(file.exists(file.path(current, c("DESCRIPTION", "renv.lock"))))) {
      return(current)
    }

    parent <- normalizePath(dirname(current), mustWork = TRUE)
    if (identical(parent, current)) {
      stop("Smartphone HAR project root could not be found.", call. = FALSE)
    }
    current <- parent
  }
}

parse_run_args <- function(args) {
  allowed <- c("--download-data", "--render")

  if (!is.character(args) || anyNA(args)) {
    stop("Run arguments must be a character vector.", call. = FALSE)
  }
  unknown <- setdiff(args, allowed)
  if (length(unknown)) {
    stop(
      paste("Unknown argument:", paste(unknown, collapse = ", ")),
      call. = FALSE
    )
  }
  if (anyDuplicated(args)) {
    stop("Run arguments cannot be repeated.", call. = FALSE)
  }

  list(
    download_data = "--download-data" %in% args,
    render = "--render" %in% args
  )
}

description_imports <- function(root = getOption(
    "smartphone.har.project_root",
    find_project_root(".")
  )) {
  description_path <- file.path(root, "DESCRIPTION")
  description <- read.dcf(description_path, fields = "Imports")
  imports <- trimws(strsplit(description[[1L, "Imports"]], ",", fixed = TRUE)[[1L]])
  imports <- sub("[[:space:]]*[(].*[)]$", "", imports)
  imports[nzchar(imports)]
}

find_quarto <- function(env = Sys.getenv()) {
  explicit <- unname(env["QUARTO_PATH"])
  if (is.na(explicit)) {
    explicit <- ""
  }
  candidates <- c(
    explicit,
    Sys.which("quarto"),
    "C:/Program Files/RStudio/resources/app/bin/quarto/bin/quarto.exe"
  )
  existing <- candidates[nzchar(candidates) & file.exists(candidates)]

  if (!length(existing)) {
    stop("Quarto executable not found. Set QUARTO_PATH.", call. = FALSE)
  }

  normalizePath(existing[[1L]])
}

assert_runtime_dependencies <- function(
    required_packages = NULL,
    check_quarto = TRUE) {
  if (is.null(required_packages)) {
    required_packages <- description_imports()
  }
  if (!is.character(required_packages) || !length(required_packages) ||
      anyNA(required_packages) || any(!nzchar(required_packages))) {
    stop("Required package names are invalid.", call. = FALSE)
  }

  available <- vapply(
    required_packages,
    requireNamespace,
    logical(1),
    quietly = TRUE
  )
  if (!all(available)) {
    stop(
      paste(
        "Missing required R package:",
        paste(required_packages[!available], collapse = ", ")
      ),
      call. = FALSE
    )
  }
  if (!is.logical(check_quarto) || length(check_quarto) != 1L ||
      is.na(check_quarto)) {
    stop("Quarto dependency flag must be TRUE or FALSE.", call. = FALSE)
  }
  if (check_quarto) {
    find_quarto()
  }

  invisible(TRUE)
}

official_data_available <- function(root = getOption(
    "smartphone.har.project_root",
    find_project_root(".")
  )) {
  data_root <- file.path(root, "data", "extracted", "UCI HAR Dataset")
  required <- c(
    "activity_labels.txt",
    "features.txt",
    file.path("train", "X_train.txt"),
    file.path("train", "y_train.txt"),
    file.path("train", "subject_train.txt"),
    file.path("test", "X_test.txt"),
    file.path("test", "y_test.txt"),
    file.path("test", "subject_test.txt")
  )

  all(file.exists(file.path(data_root, required)))
}

plan_run_steps <- function(options, data_available) {
  if (!is.list(options) ||
      !identical(names(options), c("download_data", "render")) ||
      any(!vapply(options, is.logical, logical(1))) ||
      any(lengths(options) != 1L) || anyNA(unlist(options))) {
    stop("Parsed run options are invalid.", call. = FALSE)
  }
  if (!is.logical(data_available) || length(data_available) != 1L ||
      is.na(data_available)) {
    stop("Data availability must be TRUE or FALSE.", call. = FALSE)
  }
  if (!data_available && !options$download_data) {
    stop(
      "Official data is absent; rerun with --download-data after approval.",
      call. = FALSE
    )
  }

  steps <- c("dependencies", "tests")
  if (!data_available) {
    steps <- c(steps, "download_data")
  }
  steps <- c(
    steps,
    "validate_data",
    "baseline",
    "subjectwise",
    "validate_artifacts"
  )
  if (options$render) {
    steps <- c(steps, "render_reports")
  }
  c(steps, "update_readme", "session_info")
}

load_project_functions <- function() {
  root <- getOption("smartphone.har.project_root")
  target <- environment(load_project_functions)
  r_files <- sort(list.files(
    file.path(root, "R"),
    pattern = "[.]R$",
    full.names = TRUE
  ))
  invisible(lapply(r_files, sys.source, envir = target))
}

resolve_rscript <- function() {
  candidates <- c(
    file.path(R.home("bin"), "Rscript.exe"),
    file.path(R.home("bin"), "Rscript"),
    Sys.which("Rscript")
  )
  existing <- candidates[nzchar(candidates) & file.exists(candidates)]
  if (!length(existing)) {
    stop("Rscript executable could not be found.", call. = FALSE)
  }
  normalizePath(existing[[1L]])
}

run_r_script <- function(relative_path, args = character()) {
  root <- getOption("smartphone.har.project_root")
  script <- normalizePath(file.path(root, relative_path), mustWork = TRUE)
  status <- system2(resolve_rscript(), c(shQuote(script), args))

  if (!identical(as.integer(status), 0L)) {
    stop(paste("Pipeline step failed:", relative_path), call. = FALSE)
  }

  invisible(TRUE)
}

validate_local_data <- function() {
  root <- getOption("smartphone.har.project_root")
  bundle <- load_uci_har(
    file.path(root, "data", "extracted", "UCI HAR Dataset")
  )
  validate_uci_har(bundle, strict_dimensions = TRUE)
  invisible(TRUE)
}

validate_current_artifacts <- function() {
  model_ids <- names(get_model_specs())
  baseline_metrics <- utils::read.csv(
    project_path("artifacts", "results", "baseline_metrics.csv"),
    stringsAsFactors = FALSE
  )
  subjectwise_metrics <- utils::read.csv(
    project_path("artifacts", "results", "subjectwise_metrics.csv"),
    stringsAsFactors = FALSE
  )
  baseline_manifest <- utils::read.csv(
    project_path("artifacts", "manifests", "baseline_run_manifest.csv"),
    stringsAsFactors = FALSE
  )
  subjectwise_manifest <- utils::read.csv(
    project_path("artifacts", "manifests", "subjectwise_run_manifest.csv"),
    stringsAsFactors = FALSE
  )
  comparison <- utils::read.csv(
    project_path("artifacts", "results", "protocol_comparison.csv"),
    stringsAsFactors = FALSE
  )

  validate_report_inputs(
    baseline_metrics,
    baseline_manifest,
    "baseline",
    model_ids
  )
  validate_report_inputs(
    subjectwise_metrics,
    subjectwise_manifest,
    "subjectwise",
    model_ids
  )
  expected <- build_protocol_comparison(
    baseline_metrics,
    subjectwise_metrics,
    baseline_manifest,
    subjectwise_manifest,
    model_ids
  )
  if (!identical(names(comparison), names(expected)) ||
      !isTRUE(all.equal(
        comparison,
        expected,
        tolerance = 1e-12,
        check.attributes = FALSE
      ))) {
    stop("Stable protocol comparison is stale or incompatible.", call. = FALSE)
  }

  list(
    baseline_run_id = baseline_manifest$run_id,
    subjectwise_run_id = subjectwise_manifest$run_id,
    data_sha256 = baseline_manifest$data_sha256
  )
}

write_session_information <- function() {
  identity <- validate_current_artifacts()
  destination <- project_path(
    "artifacts",
    "manifests",
    "session_info.txt"
  )
  partial <- paste0(destination, ".part")
  lines <- c(
    paste("generated_at_utc:", format(Sys.time(), tz = "UTC", usetz = TRUE)),
    paste("baseline_run_id:", identity$baseline_run_id),
    paste("subjectwise_run_id:", identity$subjectwise_run_id),
    paste("data_sha256:", identity$data_sha256),
    "",
    capture.output(sessionInfo())
  )
  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, partial, useBytes = TRUE)
  if (!file.copy(partial, destination, overwrite = TRUE)) {
    unlink(partial, force = TRUE)
    stop("Session information could not be written.", call. = FALSE)
  }
  unlink(partial, force = TRUE)

  invisible(normalizePath(destination))
}

execute_run_step <- function(step) {
  switch(
    step,
    dependencies = assert_runtime_dependencies(),
    tests = run_r_script(file.path("tests", "testthat.R")),
    download_data = run_r_script(file.path("scripts", "download_data.R")),
    validate_data = validate_local_data(),
    baseline = run_r_script(
      file.path("scripts", "run_baseline.R"),
      "--models=all"
    ),
    subjectwise = run_r_script(
      file.path("scripts", "run_subjectwise.R"),
      "--models=all"
    ),
    validate_artifacts = validate_current_artifacts(),
    render_reports = run_r_script(
      file.path("scripts", "render_reports.R"),
      "--report=all"
    ),
    update_readme = run_r_script(
      file.path("scripts", "update_readme.R")
    ),
    session_info = write_session_information(),
    stop(paste("Unknown pipeline step:", step), call. = FALSE)
  )
}

main <- function(args = commandArgs(trailingOnly = TRUE)) {
  root <- find_project_root(".")
  options(smartphone.har.project_root = root)
  parsed <- parse_run_args(args)
  steps <- plan_run_steps(parsed, official_data_available(root))
  load_project_functions()

  for (step in steps) {
    message("[smartphone-har] Starting: ", step)
    execute_run_step(step)
    message("[smartphone-har] Completed: ", step)
  }

  invisible(TRUE)
}

if (sys.nframe() == 0L) {
  main()
}
