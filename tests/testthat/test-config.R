test_that("project paths use the configured root instead of the caller", {
  old <- options(smartphone.har.project_root = "C:/tmp/smartphone-har-test")
  on.exit(options(old), add = TRUE)

  expect_identical(
    project_path("artifacts", "results"),
    file.path("C:/tmp/smartphone-har-test", "artifacts", "results")
  )
})

test_that("Quarto resolution prefers an explicit executable", {
  fake <- tempfile(fileext = ".exe")
  file.create(fake)

  expect_identical(
    resolve_quarto(c(QUARTO_PATH = fake)),
    normalizePath(fake)
  )
})

test_that("project root discovery works from a nested report directory", {
  root <- tempfile("smartphone-har-root-")
  nested <- file.path(root, "reports")
  dir.create(nested, recursive = TRUE)
  file.create(file.path(root, "DESCRIPTION"))
  file.create(file.path(root, "renv.lock"))

  expect_identical(
    discover_project_root(nested),
    normalizePath(root)
  )
})
