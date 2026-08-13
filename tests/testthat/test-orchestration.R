orchestration_environment <- new.env(parent = globalenv())
sys.source(
  project_path("scripts", "run_all.R"),
  envir = orchestration_environment
)

test_that("download and render flags are explicit", {
  parsed <- orchestration_environment$parse_run_args(
    c("--download-data", "--render")
  )

  expect_true(parsed$download_data)
  expect_true(parsed$render)

  defaults <- orchestration_environment$parse_run_args(character())
  expect_false(defaults$download_data)
  expect_false(defaults$render)
})

test_that("unknown or repeated arguments fail", {
  expect_error(
    orchestration_environment$parse_run_args("--install-packages"),
    "Unknown argument"
  )
  expect_error(
    orchestration_environment$parse_run_args(
      c("--download-data", "--download-data")
    ),
    "repeated"
  )
})

test_that("the orchestration plan has a fixed fail-fast order", {
  with_data <- orchestration_environment$plan_run_steps(
    orchestration_environment$parse_run_args("--render"),
    data_available = TRUE
  )
  expect_identical(
    with_data,
    c(
      "dependencies",
      "tests",
      "validate_data",
      "baseline",
      "subjectwise",
      "validate_artifacts",
      "render_reports",
      "update_readme",
      "session_info"
    )
  )

  without_data <- orchestration_environment$plan_run_steps(
    orchestration_environment$parse_run_args("--download-data"),
    data_available = FALSE
  )
  expect_identical(
    without_data,
    c(
      "dependencies",
      "tests",
      "download_data",
      "validate_data",
      "baseline",
      "subjectwise",
      "validate_artifacts",
      "update_readme",
      "session_info"
    )
  )

  expect_error(
    orchestration_environment$plan_run_steps(
      orchestration_environment$parse_run_args(character()),
      data_available = FALSE
    ),
    "--download-data"
  )
})

test_that("runtime checks never install a missing namespace", {
  expect_error(
    orchestration_environment$assert_runtime_dependencies(
      required_packages = "smartphoneHarPackageThatCannotExist",
      check_quarto = FALSE
    ),
    "Missing required R package"
  )

  script <- readLines(
    project_path("scripts", "run_all.R"),
    warn = FALSE,
    encoding = "UTF-8"
  )
  expect_false(any(grepl("install[.]packages", script)))
})

test_that("the root Quarto project renders only the two analysis reports", {
  config <- readLines(
    project_path("_quarto.yml"),
    warn = FALSE,
    encoding = "UTF-8"
  )

  expect_true(any(grepl("reports/baseline[.]qmd", config)))
  expect_true(any(grepl("reports/subjectwise[.]qmd", config)))
  expect_true(any(grepl("output-dir: artifacts", config, fixed = TRUE)))
  expect_false(file.exists(project_path("reports", "_quarto.yml")))
})
