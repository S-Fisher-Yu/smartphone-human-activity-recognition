publication_text <- function(path) {
  paste(
    readLines(path, warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
}

test_that("the tracked publication set omits private identities and non-public context", {
  tracked <- system2(
    "git",
    c("-C", project_root, "ls-files"),
    stdout = TRUE
  )
  binary_suffixes <- c("png")
  suffixes <- tolower(tools::file_ext(tracked))
  text_paths <- tracked[!suffixes %in% binary_suffixes]
  contents <- setNames(
    lapply(text_paths, function(relative) {
      publication_text(project_path(relative))
    }),
    text_paths
  )

  forbidden_context_hex <- c(
    "7374617435303033",
    "756e6976657273697479206f66207379646e6579",
    "7465616d206173736573736d656e74",
    "636f75727365776f726b",
    "61737369676e6d656e74",
    "636f75727365206d6174657269616c73",
    "61636164656d696320776f726b",
    "e5ada6e69cafe9a1b9e79bae",
    "7072697661746520686973746f726963616c",
    "70726976617465206d657267656420686973746f726963616c",
    "696e646976696475616c20636f6e747269627574696f6e",
    "706572736f6e616c20636f6e747269627574696f6e",
    "7465616d20636f6e747269627574696f6e"
  )
  decode_hex <- function(value) {
    positions <- seq.int(1L, nchar(value), by = 2L)
    rawToChar(as.raw(strtoi(substring(value, positions, positions + 1L), 16L)))
  }
  forbidden_context_patterns <- vapply(
    forbidden_context_hex,
    decode_hex,
    character(1)
  )
  context_flags <- vapply(names(contents), function(relative) {
    text <- tolower(paste(relative, contents[[relative]]))
    any(vapply(
      forbidden_context_patterns,
      grepl,
      logical(1),
      x = text,
      fixed = TRUE
    ))
  }, logical(1))
  context_offenders <- names(contents)[context_flags]

  email_pattern <- "[A-Z0-9._%+\\-]+@[A-Z0-9.\\-]+\\.[A-Z]{2,}"
  email_offenders <- character()
  home_path_offenders <- character()
  secret_offenders <- character()
  users_directory <- paste0("Us", "ers")
  unix_home <- paste0("/ho", "me/")
  home_roots <- c(
    paste0("C:", "\\", users_directory, "\\"),
    paste0("C:/", users_directory, "/"),
    paste0("/", users_directory, "/"),
    unix_home
  )
  home_pattern <- paste0(
    "(?:[A-Z]:[\\\\/](?:",
    users_directory,
    "|Documents and Settings)[\\\\/][^\\\\/\\s\"']+|/",
    users_directory,
    "/[^/\\s\"']+|",
    unix_home,
    "[^/\\s\"']+)"
  )
  secret_prefixes <- c(
    "ghp_",
    "gho_",
    "ghu_",
    "ghs_",
    "ghr_",
    "github_pat_",
    "sk-",
    "AIza",
    "-----BEGIN "
  )

  for (relative in names(contents)) {
    if (startsWith(relative, "artifacts/reports/")) {
      next
    }
    text <- contents[[relative]]
    if (relative != "renv.lock" && grepl("@", text, fixed = TRUE)) {
      matches <- gregexpr(
        email_pattern,
        text,
        perl = TRUE,
        ignore.case = TRUE
      )
      emails <- regmatches(text, matches)[[1]]
      unsafe_emails <- emails[
        !grepl("@users[.]noreply[.]github[.]com$", emails, ignore.case = TRUE)
      ]
      if (length(unsafe_emails)) {
        email_offenders <- c(email_offenders, relative)
      }
    }

    if (any(vapply(
      home_roots,
      grepl,
      logical(1),
      x = text,
      fixed = TRUE
    )) && grepl(
      home_pattern,
      text,
      perl = TRUE,
      ignore.case = TRUE
    )) {
      home_path_offenders <- c(home_path_offenders, relative)
    }

    if (any(vapply(
      secret_prefixes,
      grepl,
      logical(1),
      x = text,
      fixed = TRUE
    )) && grepl(
      "(?:gh[pousr]_[A-Za-z0-9_]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|AIza[0-9A-Za-z_-]{20,}|-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----)",
      text,
      perl = TRUE,
      ignore.case = TRUE
    )) {
      secret_offenders <- c(secret_offenders, relative)
    }
  }

  # Store only hashed adjacent-name pairs so the public regression can detect
  # source identities without preserving those identities in the repository.
  forbidden_identity_hashes <- c(
    "-382329518:901108498",
    "783551232:838882448",
    "1028859474:-352867268",
    "591762879:-220805548",
    "-204220392:1725375775",
    "557598843:1379265400",
    "1786625790:-1936072510"
  )
  identity_suffixes <- c("r", "qmd", "md", "yml", "yaml", "")
  identity_paths <- text_paths[
    suffixes[!suffixes %in% binary_suffixes] %in% identity_suffixes &
      text_paths != "renv.lock" &
      !startsWith(text_paths, "artifacts/reports/")
  ]
  identity_offenders <- character()

  for (relative in identity_paths) {
    text <- paste(relative, contents[[relative]])
    tokens <- regmatches(
      text,
      gregexpr("[A-Za-z][A-Za-z'\\-]+", text, perl = TRUE)
    )[[1]]
    if (length(tokens) < 2L) {
      next
    }
    pairs <- tolower(paste(head(tokens, -1L), tail(tokens, -1L)))
    pair_hashes <- paste0(
      digest::digest2int(pairs),
      ":",
      digest::digest2int(pairs, seed = 17L)
    )
    if (any(pair_hashes %in% forbidden_identity_hashes)) {
      identity_offenders <- c(identity_offenders, relative)
    }
  }

  expect_identical(sort(unique(context_offenders)), character())
  expect_identical(sort(unique(identity_offenders)), character())
  expect_identical(sort(unique(email_offenders)), character())
  expect_identical(sort(unique(home_path_offenders)), character())
  expect_identical(sort(unique(secret_offenders)), character())
})

test_that("the licence describes third-party materials without source-specific provenance", {
  licence <- publication_text(project_path("LICENSE"))
  licence_one_line <- gsub("\\s+", " ", licence)

  expect_match(
    licence_one_line,
    "datasets, APIs, documentation, software, and other external materials",
    fixed = TRUE
  )
})

test_that("standalone reports are excluded from GitHub language statistics", {
  reports <- c(
    "artifacts/reports/baseline.html",
    "artifacts/reports/subjectwise.html"
  )
  attributes <- system2(
    "git",
    c(
      "-C",
      project_root,
      "check-attr",
      "linguist-generated",
      "--",
      reports
    ),
    stdout = TRUE
  )

  expect_identical(
    attributes,
    paste0(reports, ": linguist-generated: true")
  )
})

test_that("stable portfolio visuals are generated from public run artifacts", {
  pca_figure <- project_path(
    "artifacts", "figures", "pca_activity_projection.png"
  )
  stable_confusion <- project_path(
    "artifacts", "figures", "subjectwise_random_forest_confusion.png"
  )
  manifest <- utils::read.csv(
    project_path("artifacts", "manifests", "subjectwise_run_manifest.csv"),
    stringsAsFactors = FALSE
  )
  run_confusion <- project_path(
    "artifacts",
    "runs",
    manifest$run_id,
    "figures",
    "confusion_random_forest.png"
  )

  expect_true(file.exists(pca_figure))
  expect_gt(unname(file.info(pca_figure)$size), 0)
  expect_true(file.exists(stable_confusion))
  expect_identical(sha256_file(stable_confusion), sha256_file(run_confusion))
})
