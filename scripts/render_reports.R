project_root <- normalizePath(".", mustWork = TRUE)
options(smartphone.har.project_root = project_root)

r_files <- sort(list.files(
  file.path(project_root, "R"),
  pattern = "[.]R$",
  full.names = TRUE
))
invisible(lapply(r_files, sys.source, envir = globalenv()))

arguments <- commandArgs(trailingOnly = TRUE)
report_argument <- grep("^--report=", arguments, value = TRUE)

if (length(report_argument) != 1L) {
  stop("Use exactly one --report=baseline|subjectwise|all argument.", call. = FALSE)
}

requested <- sub("^--report=", "", report_argument[[1]])
available <- c("baseline", "subjectwise")

if (!requested %in% c(available, "all")) {
  stop("Unknown report identifier.", call. = FALSE)
}

report_ids <- if (identical(requested, "all")) available else requested
report_paths <- file.path(project_root, "reports", paste0(report_ids, ".qmd"))

if (any(!file.exists(report_paths))) {
  stop(
    paste(
      "A requested report source is missing:",
      paste(basename(report_paths[!file.exists(report_paths)]), collapse = ", ")
    ),
    call. = FALSE
  )
}

quarto <- resolve_quarto()

for (report_path in report_paths) {
  status <- system2(quarto, c("render", normalizePath(report_path)))

  if (!identical(as.integer(status), 0L)) {
    stop(paste("Quarto render failed for", basename(report_path)), call. = FALSE)
  }
}

cleanup_rendered_report_resources(project_root, report_ids)
