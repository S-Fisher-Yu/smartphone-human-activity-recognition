project_root <- normalizePath(
  file.path(testthat::test_path(), "..", ".."),
  mustWork = TRUE
)

options(smartphone.har.project_root = project_root)

r_files <- sort(list.files(
  file.path(project_root, "R"),
  pattern = "[.]R$",
  full.names = TRUE
))

for (r_file in r_files) {
  sys.source(r_file, envir = globalenv())
}
