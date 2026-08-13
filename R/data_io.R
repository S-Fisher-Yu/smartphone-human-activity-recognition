canonicalize_feature_names <- function(feature_names) {
  if (!is.character(feature_names) || anyNA(feature_names) ||
      any(!nzchar(feature_names))) {
    stop("Feature names must be non-empty character values.", call. = FALSE)
  }

  make.names(feature_names, unique = TRUE)
}

read_uci_partition <- function(root, partition, feature_map) {
  partition <- match.arg(partition, c("train", "test"))
  partition_root <- file.path(root, partition)
  required_paths <- c(
    x = file.path(partition_root, paste0("X_", partition, ".txt")),
    y = file.path(partition_root, paste0("y_", partition, ".txt")),
    subject = file.path(partition_root, paste0("subject_", partition, ".txt"))
  )

  if (!all(file.exists(required_paths))) {
    stop("UCI partition is missing a required source file.", call. = FALSE)
  }

  x <- utils::read.table(required_paths[["x"]], check.names = FALSE)
  y <- scan(required_paths[["y"]], what = integer(), quiet = TRUE)
  subject <- scan(required_paths[["subject"]], what = integer(), quiet = TRUE)

  if (ncol(x) != nrow(feature_map)) {
    stop("Feature metadata count does not match partition columns.", call. = FALSE)
  }
  if (nrow(x) != length(y) || nrow(x) != length(subject)) {
    stop("Partition predictor, outcome, and subject rows differ.", call. = FALSE)
  }

  names(x) <- feature_map$analysis_name

  data.frame(
    subject = as.integer(subject),
    x,
    Activity_id = as.integer(y),
    check.names = FALSE
  )
}

load_uci_har <- function(root) {
  feature_path <- file.path(root, "features.txt")
  activity_path <- file.path(root, "activity_labels.txt")

  if (!file.exists(feature_path) || !file.exists(activity_path)) {
    stop("UCI metadata files are missing.", call. = FALSE)
  }

  feature_source <- utils::read.table(
    feature_path,
    col.names = c("feature_id", "original_name"),
    stringsAsFactors = FALSE
  )
  activity_source <- utils::read.table(
    activity_path,
    col.names = c("activity_id", "activity_label"),
    stringsAsFactors = FALSE
  )

  feature_map <- data.frame(
    feature_id = as.integer(feature_source$feature_id),
    original_name = feature_source$original_name,
    analysis_name = canonicalize_feature_names(feature_source$original_name),
    stringsAsFactors = FALSE
  )
  activity_source <- activity_source[order(activity_source$activity_id), ]
  activity_levels <- activity_source$activity_label

  map_activity <- function(data, partition) {
    activity_index <- match(data$Activity_id, activity_source$activity_id)

    if (anyNA(activity_index)) {
      stop("Partition contains an unknown activity identifier.", call. = FALSE)
    }

    data$Activity <- factor(
      activity_source$activity_label[activity_index],
      levels = activity_levels
    )
    data$Activity_id <- NULL
    data$.partition <- partition
    data
  }

  train <- map_activity(
    read_uci_partition(root, "train", feature_map),
    "train"
  )
  test <- map_activity(
    read_uci_partition(root, "test", feature_map),
    "test"
  )

  list(
    train = train,
    test = test,
    combined = rbind(train, test),
    name_map = feature_map
  )
}

sha256_file <- function(path) {
  if (!file.exists(path) || dir.exists(path)) {
    stop("SHA-256 input must be an existing file.", call. = FALSE)
  }

  digest::digest(file = path, algo = "sha256", serialize = FALSE)
}

inspect_uci_archive <- function(path) {
  if (!file.exists(path) || file.info(path)$size <= 0) {
    stop("Downloaded file is not a valid ZIP archive.", call. = FALSE)
  }

  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  signature <- readBin(connection, what = "raw", n = 4L)

  valid_signatures <- list(
    as.raw(c(0x50, 0x4b, 0x03, 0x04)),
    as.raw(c(0x50, 0x4b, 0x05, 0x06)),
    as.raw(c(0x50, 0x4b, 0x07, 0x08))
  )
  valid_magic <- length(signature) == 4L && any(vapply(
    valid_signatures,
    identical,
    logical(1),
    signature
  ))

  if (!valid_magic) {
    stop("Downloaded file is not a valid ZIP archive.", call. = FALSE)
  }

  entries <- tryCatch(
    suppressWarnings(utils::unzip(path, list = TRUE)),
    error = function(error) NULL
  )

  if (is.null(entries) || !nrow(entries)) {
    stop("Downloaded file is not a valid ZIP archive.", call. = FALSE)
  }

  validate_zip_entry_names(entries$Name)

  required_entries <- c(
    "UCI HAR Dataset/features.txt",
    "UCI HAR Dataset/activity_labels.txt",
    "UCI HAR Dataset/train/X_train.txt",
    "UCI HAR Dataset/train/y_train.txt",
    "UCI HAR Dataset/train/subject_train.txt",
    "UCI HAR Dataset/test/X_test.txt",
    "UCI HAR Dataset/test/y_test.txt",
    "UCI HAR Dataset/test/subject_test.txt"
  )

  if (!all(required_entries %in% entries$Name)) {
    stop("ZIP archive is missing required UCI HAR files.", call. = FALSE)
  }

  entries
}

download_uci_archive <- function(
    destination,
    url = UCI_DOWNLOAD_URL,
    expected_sha256 = NULL,
    downloader = utils::download.file,
    max_bytes = 100 * 1024^2) {
  if (!identical(url, UCI_DOWNLOAD_URL)) {
    stop("Download URL is not allowlisted.", call. = FALSE)
  }
  if (!is.null(expected_sha256) &&
      !grepl("^[0-9a-f]{64}$", expected_sha256)) {
    stop("Expected SHA-256 must be 64 lowercase hexadecimal characters.", call. = FALSE)
  }

  if (file.exists(destination)) {
    entries <- inspect_uci_archive(destination)
    checksum <- sha256_file(destination)

    if (!is.null(expected_sha256) && !identical(checksum, expected_sha256)) {
      stop("Existing archive checksum does not match the recorded checksum.", call. = FALSE)
    }

    return(list(
      path = normalizePath(destination),
      bytes = unname(file.info(destination)$size),
      sha256 = checksum,
      entries = nrow(entries),
      downloaded = FALSE
    ))
  }

  dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
  partial <- paste0(destination, ".part")

  if (file.exists(partial)) {
    unlink(partial, force = TRUE)
  }

  keep_partial <- FALSE
  on.exit({
    if (!keep_partial && file.exists(partial)) {
      unlink(partial, force = TRUE)
    }
  }, add = TRUE)

  status <- downloader(url, partial, mode = "wb", quiet = FALSE)

  if (!is.null(status) && !identical(as.integer(status), 0L)) {
    stop("UCI archive download failed.", call. = FALSE)
  }

  bytes <- unname(file.info(partial)$size)

  if (is.na(bytes) || bytes <= 0) {
    stop("Downloaded file is empty.", call. = FALSE)
  }
  if (bytes > max_bytes) {
    stop("Downloaded archive exceeds the configured size limit.", call. = FALSE)
  }

  entries <- inspect_uci_archive(partial)
  checksum <- sha256_file(partial)

  if (!is.null(expected_sha256) && !identical(checksum, expected_sha256)) {
    stop("Downloaded archive checksum does not match the recorded checksum.", call. = FALSE)
  }
  if (!file.rename(partial, destination)) {
    stop("Validated archive could not be moved into place.", call. = FALSE)
  }

  keep_partial <- TRUE

  list(
    path = normalizePath(destination),
    bytes = bytes,
    sha256 = checksum,
    entries = nrow(entries),
    downloaded = TRUE
  )
}
