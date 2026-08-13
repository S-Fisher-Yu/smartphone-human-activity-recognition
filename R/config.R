PROJECT_SEED <- 5003L

UCI_PAGE_URL <- paste0(
  "https://archive.ics.uci.edu/dataset/240/",
  "human+activity+recognition+using+smartphones"
)

UCI_DOWNLOAD_URL <- paste0(
  "https://archive.ics.uci.edu/ml/machine-learning-databases/00240/",
  "UCI%20HAR%20Dataset.zip"
)

EXPECTED_TOTAL_ROWS <- 10299L
EXPECTED_FEATURES <- 561L
EXPECTED_TRAIN_ROWS <- 7352L
EXPECTED_TEST_ROWS <- 2947L

discover_project_root <- function(
    start = ".",
    markers = c("DESCRIPTION", "renv.lock")) {
  if (length(start) != 1L || is.na(start) || !dir.exists(start)) {
    stop("Project root discovery must start from an existing directory.", call. = FALSE)
  }
  if (!is.character(markers) || !length(markers) ||
      anyNA(markers) || any(!nzchar(markers))) {
    stop("Project root markers must be non-empty filenames.", call. = FALSE)
  }

  current <- normalizePath(start, mustWork = TRUE)

  repeat {
    if (all(file.exists(file.path(current, markers)))) {
      return(current)
    }

    parent <- normalizePath(dirname(current), mustWork = TRUE)

    if (identical(parent, current)) {
      stop("Smartphone HAR project root could not be discovered.", call. = FALSE)
    }

    current <- parent
  }
}

project_path <- function(...) {
  root <- getOption(
    "smartphone.har.project_root",
    normalizePath(".", mustWork = TRUE)
  )

  file.path(root, ...)
}

resolve_quarto <- function(env = Sys.getenv()) {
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

  normalizePath(existing[[1]])
}
