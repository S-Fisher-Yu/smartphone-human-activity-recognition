write_uci_table <- function(values, path) {
  utils::write.table(
    values,
    file = path,
    row.names = FALSE,
    col.names = FALSE,
    quote = FALSE
  )
}

create_synthetic_uci <- function(overlap = FALSE, missing = FALSE) {
  root <- tempfile("uci-har-")
  dir.create(file.path(root, "train"), recursive = TRUE)
  dir.create(file.path(root, "test"), recursive = TRUE)

  write_uci_table(
    data.frame(id = 1:2, name = c("body-acc.mean()", "body-acc.mean()")),
    file.path(root, "features.txt")
  )
  write_uci_table(
    data.frame(id = 1:2, label = c("WALKING", "SITTING")),
    file.path(root, "activity_labels.txt")
  )

  train_x <- matrix(c(0.1, 1.1, 0.2, 1.2, 0.3, 1.3), ncol = 2, byrow = TRUE)
  test_x <- matrix(c(0.4, 1.4, 0.5, 1.5), ncol = 2, byrow = TRUE)

  if (missing) {
    train_x[1, 1] <- NA_real_
  }

  write_uci_table(train_x, file.path(root, "train", "X_train.txt"))
  write_uci_table(c(1L, 2L, 1L), file.path(root, "train", "y_train.txt"))
  write_uci_table(c(1L, 1L, 2L), file.path(root, "train", "subject_train.txt"))
  write_uci_table(test_x, file.path(root, "test", "X_test.txt"))
  write_uci_table(c(2L, 1L), file.path(root, "test", "y_test.txt"))
  write_uci_table(
    if (overlap) c(2L, 3L) else c(3L, 3L),
    file.path(root, "test", "subject_test.txt")
  )

  root
}

test_that("feature names become stable and unique", {
  raw <- c("angle(tBodyAccMean,gravity)", "angle(tBodyAccMean,gravity)")

  expect_identical(
    canonicalize_feature_names(raw),
    make.names(raw, unique = TRUE)
  )
})

test_that("the loader maps official files into a traceable bundle", {
  root <- create_synthetic_uci()
  bundle <- load_uci_har(root)

  expect_equal(nrow(bundle$train), 3L)
  expect_equal(nrow(bundle$test), 2L)
  expect_equal(nrow(bundle$combined), 5L)
  expect_identical(levels(bundle$train$Activity), c("WALKING", "SITTING"))
  expect_identical(bundle$name_map$original_name, rep("body-acc.mean()", 2L))
  expect_false(anyDuplicated(bundle$name_map$analysis_name) > 0L)
  expect_identical(unique(bundle$train$.partition), "train")
  expect_identical(unique(bundle$test$.partition), "test")
  expect_silent(validate_uci_har(bundle, strict_dimensions = FALSE))
})

test_that("participant-disjoint bundles reject overlap", {
  bundle <- load_uci_har(create_synthetic_uci(overlap = TRUE))

  expect_error(
    validate_uci_har(bundle, strict_dimensions = FALSE),
    "participant overlap"
  )
})

test_that("bundles reject missing predictor values", {
  bundle <- load_uci_har(create_synthetic_uci(missing = TRUE))

  expect_error(
    validate_uci_har(bundle, strict_dimensions = FALSE),
    "missing predictor"
  )
})

test_that("strict validation rejects a dimensionally incomplete bundle", {
  bundle <- load_uci_har(create_synthetic_uci())

  expect_error(validate_uci_har(bundle), "total rows")
})

test_that("SHA-256 uses file bytes rather than serialized R objects", {
  path <- tempfile()
  writeBin(charToRaw("abc"), path)

  expect_identical(
    sha256_file(path),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
  )
})

test_that("the downloader rejects non-ZIP output and removes the partial file", {
  destination <- file.path(tempfile("download-"), "UCI_HAR_Dataset.zip")
  fake_download <- function(url, destfile, mode, quiet) {
    dir.create(dirname(destfile), recursive = TRUE, showWarnings = FALSE)
    writeBin(charToRaw("not a zip"), destfile)
    0L
  }

  expect_error(
    download_uci_archive(
      destination,
      UCI_DOWNLOAD_URL,
      downloader = fake_download
    ),
    "valid ZIP"
  )
  expect_false(file.exists(destination))
  expect_false(file.exists(paste0(destination, ".part")))
})

test_that("archive entries cannot escape the extraction directory", {
  expect_error(
    validate_zip_entry_names(c("UCI HAR Dataset/features.txt", "../private.txt")),
    "unsafe path"
  )
})

test_that("the downloader refuses any source outside the official allowlist", {
  destination <- file.path(tempfile("download-"), "archive.zip")
  should_not_run <- function(...) stop("downloader was called")

  expect_error(
    download_uci_archive(
      destination,
      "https://example.com/archive.zip",
      downloader = should_not_run
    ),
    "allowlisted"
  )
})

test_that("the downloader validates recorded SHA-256 syntax before network I/O", {
  destination <- file.path(tempfile("download-"), "archive.zip")
  should_not_run <- function(...) stop("downloader was called")

  expect_error(
    download_uci_archive(
      destination,
      UCI_DOWNLOAD_URL,
      expected_sha256 = "not-a-sha256",
      downloader = should_not_run
    ),
    "64 lowercase hexadecimal"
  )
})

test_that("the downloader rejects an empty response", {
  destination <- file.path(tempfile("download-"), "archive.zip")
  empty_download <- function(url, destfile, mode, quiet) {
    dir.create(dirname(destfile), recursive = TRUE, showWarnings = FALSE)
    file.create(destfile)
    0L
  }

  expect_error(
    download_uci_archive(
      destination,
      UCI_DOWNLOAD_URL,
      downloader = empty_download
    ),
    "empty"
  )
})

test_that("the downloader rejects a response above its byte limit", {
  destination <- file.path(tempfile("download-"), "archive.zip")
  oversized_download <- function(url, destfile, mode, quiet) {
    dir.create(dirname(destfile), recursive = TRUE, showWarnings = FALSE)
    writeBin(as.raw(c(0x50, 0x4b, 0x03, 0x04, 0x00)), destfile)
    0L
  }

  expect_error(
    download_uci_archive(
      destination,
      UCI_DOWNLOAD_URL,
      downloader = oversized_download,
      max_bytes = 4L
    ),
    "size limit"
  )
})
