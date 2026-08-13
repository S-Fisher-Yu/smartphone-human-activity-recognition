project_root <- normalizePath(".", mustWork = TRUE)
options(smartphone.har.project_root = project_root)

r_files <- sort(list.files(
  file.path(project_root, "R"),
  pattern = "[.]R$",
  full.names = TRUE
))
invisible(lapply(r_files, sys.source, envir = globalenv()))

archive_path <- project_path("data", "raw", "UCI_HAR_Dataset.zip")
extract_path <- project_path("data", "extracted")
manifest_path <- project_path("artifacts", "manifests", "data_manifest.csv")

expected_sha256 <- NULL
previous_retrieval <- NULL

if (file.exists(manifest_path)) {
  previous_manifest <- utils::read.csv(manifest_path, stringsAsFactors = FALSE)
  expected_sha256 <- tail(previous_manifest$sha256, 1L)
  previous_retrieval <- tail(previous_manifest$retrieved_at_utc, 1L)
}

archive <- download_uci_archive(
  destination = archive_path,
  url = UCI_DOWNLOAD_URL,
  expected_sha256 = expected_sha256
)

invisible(inspect_uci_archive(archive$path))
dir.create(extract_path, recursive = TRUE, showWarnings = FALSE)
utils::unzip(archive$path, exdir = extract_path)

dataset_root <- file.path(extract_path, "UCI HAR Dataset")
bundle <- load_uci_har(dataset_root)
audit <- validate_uci_har(bundle, strict_dimensions = TRUE)

retrieved_at <- if (archive$downloaded || is.null(previous_retrieval)) {
  format(Sys.time(), tz = "UTC", usetz = TRUE)
} else {
  previous_retrieval
}

manifest <- data.frame(
  dataset_page = UCI_PAGE_URL,
  source_url = UCI_DOWNLOAD_URL,
  doi = "10.24432/C54S4K",
  retrieved_at_utc = retrieved_at,
  bytes = archive$bytes,
  sha256 = archive$sha256,
  train_rows = audit$train_rows,
  test_rows = audit$test_rows,
  total_rows = audit$total_rows,
  predictors = audit$predictors,
  train_participants = audit$train_participants,
  test_participants = audit$test_participants,
  participant_overlap = audit$participant_overlap,
  stringsAsFactors = FALSE
)

dir.create(dirname(manifest_path), recursive = TRUE, showWarnings = FALSE)
utils::write.csv(manifest, manifest_path, row.names = FALSE)

message("UCI HAR archive validated and data contract passed.")
message("Manifest: ", manifest_path)
