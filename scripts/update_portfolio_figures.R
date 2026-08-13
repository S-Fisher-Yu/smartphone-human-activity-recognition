project_root <- normalizePath(".", mustWork = TRUE)
options(smartphone.har.project_root = project_root)

r_files <- sort(list.files(
  file.path(project_root, "R"),
  pattern = "[.]R$",
  full.names = TRUE
))
invisible(lapply(r_files, sys.source, envir = globalenv()))

bundle <- load_uci_har(project_path("data", "extracted", "UCI HAR Dataset"))
validate_uci_har(bundle, strict_dimensions = TRUE)

figure_dir <- project_path("artifacts", "figures")
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)

pca_destination <- file.path(figure_dir, "pca_activity_projection.png")
pca_partial <- tempfile(
  pattern = "pca-activity-projection-",
  tmpdir = figure_dir,
  fileext = ".png"
)
on.exit(if (file.exists(pca_partial)) unlink(pca_partial, force = TRUE), add = TRUE)

ggplot2::ggsave(
  filename = pca_partial,
  plot = plot_pca_activity_projection(bundle$combined),
  width = 9,
  height = 6.2,
  dpi = 160,
  bg = "white"
)
if (!file.copy(pca_partial, pca_destination, overwrite = TRUE)) {
  stop("Stable PCA figure could not be written.", call. = FALSE)
}
unlink(pca_partial, force = TRUE)

manifest <- utils::read.csv(
  project_path("artifacts", "manifests", "subjectwise_run_manifest.csv"),
  stringsAsFactors = FALSE
)
if (nrow(manifest) != 1L || manifest$protocol != "subjectwise" ||
    manifest$status != "complete" || !nzchar(manifest$run_id)) {
  stop("A completed subject-wise run manifest is required.", call. = FALSE)
}

confusion_source <- project_path(
  "artifacts",
  "runs",
  manifest$run_id,
  "figures",
  "confusion_random_forest.png"
)
confusion_destination <- file.path(
  figure_dir,
  "subjectwise_random_forest_confusion.png"
)
if (!file.exists(confusion_source) || file.info(confusion_source)$size <= 0) {
  stop("Verified subject-wise Random Forest confusion figure is missing.", call. = FALSE)
}
if (!file.copy(confusion_source, confusion_destination, overwrite = TRUE)) {
  stop("Stable confusion figure could not be written.", call. = FALSE)
}
if (!identical(
  sha256_file(confusion_destination),
  sha256_file(confusion_source)
)) {
  stop("Stable confusion figure does not match its run artifact.", call. = FALSE)
}

message("Updated stable portfolio figures.")
