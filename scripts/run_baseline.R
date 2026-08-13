project_root <- normalizePath(".", mustWork = TRUE)
options(smartphone.har.project_root = project_root)

r_files <- sort(list.files(
  file.path(project_root, "R"),
  pattern = "[.]R$",
  full.names = TRUE
))
invisible(lapply(r_files, sys.source, envir = globalenv()))

arguments <- commandArgs(trailingOnly = TRUE)
model_argument <- grep("^--models=", arguments, value = TRUE)
requested_models <- if (length(model_argument)) {
  strsplit(sub("^--models=", "", model_argument[[1]]), ",", fixed = TRUE)[[1]]
} else {
  "knn"
}
model_ids <- resolve_model_ids(requested_models)

manifest_source <- utils::read.csv(
  project_path("artifacts", "manifests", "data_manifest.csv"),
  stringsAsFactors = FALSE
)
bundle <- load_uci_har(project_path("data", "extracted", "UCI HAR Dataset"))
validate_uci_har(bundle, strict_dimensions = TRUE)
run <- new_run_manifest(
  protocol = "baseline",
  data_sha256 = tail(manifest_source$sha256, 1L),
  seed = PROJECT_SEED
)
result <- run_baseline(bundle, model_ids, run)

stable_results <- project_path("artifacts", "results", "baseline_metrics.csv")
stable_manifest <- project_path("artifacts", "manifests", "baseline_run_manifest.csv")
dir.create(dirname(stable_results), recursive = TRUE, showWarnings = FALSE)
dir.create(dirname(stable_manifest), recursive = TRUE, showWarnings = FALSE)
utils::write.csv(result$metrics, stable_results, row.names = FALSE)
utils::write.csv(result$manifest, stable_manifest, row.names = FALSE)

print(result$metrics, row.names = FALSE)
message("Completed baseline run: ", result$manifest$run_id)
