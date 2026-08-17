test_that("README connects Windows commands to public evidence", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  required_commands <- c(
    'Rscript -e "renv::restore()"',
    "Rscript tests/testthat.R",
    "Rscript scripts/run_baseline.R --models=all",
    "Rscript scripts/run_subjectwise.R --models=all",
    "Rscript scripts/update_portfolio_figures.R",
    "Rscript scripts/render_reports.R --report=all",
    "Rscript scripts/run_all.R --download-data --render"
  )
  required_evidence <- c(
    "artifacts/results/protocol_comparison.csv",
    "artifacts/figures/protocol_comparison.png",
    "artifacts/figures/subjectwise_random_forest_confusion.png",
    "artifacts/figures/pca_activity_projection.png",
    "artifacts/reports/baseline.html",
    "artifacts/reports/subjectwise.html",
    "artifacts/runs/"
  )
  required_workflow_limits <- c(
    "| Run the complete workflow | Runs the complete core analysis workflow; refresh stable README figures separately afterwards. |",
    "| 运行完整流程 | 执行完整核心分析流程；README 中的稳定图表需要随后单独刷新。 |"
  )
  required_fast_check_contracts <- c(
    "It does not start the high-cost five-model experiment entry points or update recorded artifacts, but it does run lightweight KNN fits on synthetic test data.",
    "它不会启动需要训练全部五种模型的高成本实验流程，也不会更新仓库产物；但会对合成测试数据执行轻量 KNN 拟合。"
  )
  for (value in c(
    required_commands,
    required_evidence,
    required_workflow_limits,
    required_fast_check_contracts
  )) {
    expect_match(readme, value, fixed = TRUE)
  }
  expect_false(grepl("runs tests without fitting models", readme, fixed = TRUE))
  expect_false(grepl("运行不拟合模型的测试", readme, fixed = TRUE))
  expect_false(grepl("在不拟合模型的情况下验证实现", readme, fixed = TRUE))
})

readme_environment <- new.env(parent = globalenv())
sys.source(
  project_path("scripts", "update_readme.R"),
  envir = readme_environment
)

readme_metric_fixture <- function(protocol, run_id, accuracy_offset = 0) {
  specs <- get_model_specs()
  model_ids <- names(specs)
  labels <- vapply(specs, `[[`, character(1), "label")
  accuracy <- seq(0.82, 0.94, length.out = length(model_ids)) + accuracy_offset

  data.frame(
    run_id = rep(run_id, length(model_ids)),
    protocol = rep(protocol, length(model_ids)),
    model_id = model_ids,
    model_label = labels,
    selected_hyperparameters = rep("parameter=1", length(model_ids)),
    cv_accuracy = accuracy - 0.02,
    test_accuracy = accuracy,
    test_macro_f1 = accuracy - 0.01,
    data_sha256 = rep(paste(rep("a", 64L), collapse = ""), length(model_ids)),
    stringsAsFactors = FALSE
  )
}

test_that("a tuning artifact must match its registered grid and selected CV maximum", {
  specification <- get_model_specs()$knn
  metric <- data.frame(
    run_id = "baseline-run",
    protocol = "baseline",
    model_id = "knn",
    selected_hyperparameters = "k=7",
    cv_accuracy = 0.94,
    stringsAsFactors = FALSE
  )
  tuning <- data.frame(
    run_id = rep("baseline-run", 7L),
    protocol = rep("baseline", 7L),
    model_id = rep("knn", 7L),
    k = c(3, 5, 7, 9, 11, 15, 21),
    Accuracy = c(0.91, 0.92, 0.94, 0.93, 0.92, 0.90, 0.88),
    stringsAsFactors = FALSE
  )

  expect_true(readme_environment$validate_tuning_artifact(
    metric,
    specification,
    tuning
  ))

  incomplete <- tuning[-1, , drop = FALSE]
  expect_error(
    readme_environment$validate_tuning_artifact(
      metric,
      specification,
      incomplete
    ),
    "registered tuning grid"
  )

  unknown_selection <- metric
  unknown_selection$selected_hyperparameters <- "k=99"
  expect_error(
    readme_environment$validate_tuning_artifact(
      unknown_selection,
      specification,
      tuning
    ),
    "selected hyperparameters"
  )

  wrong_accuracy <- metric
  wrong_accuracy$cv_accuracy <- 0.50
  expect_error(
    readme_environment$validate_tuning_artifact(
      wrong_accuracy,
      specification,
      tuning
    ),
    "CV Accuracy"
  )
})

test_that("README tuning summary maps every model to its protocol result", {
  baseline <- readme_metric_fixture("baseline", "baseline-run")
  subjectwise <- readme_metric_fixture("subjectwise", "subjectwise-run")
  baseline$selected_hyperparameters <- c(
    "adjust=1;laplace=0;usekernel=TRUE",
    "decay=0.5",
    "k=7",
    "cp=0.0005",
    "mtry=25"
  )
  baseline$cv_accuracy <- c(0.824, 0.962, 0.932, 0.918, 0.971)
  subjectwise$selected_hyperparameters <- c(
    "adjust=2;laplace=0;usekernel=TRUE",
    "decay=0.5",
    "k=21",
    "cp=0.0005",
    "mtry=15"
  )
  subjectwise$cv_accuracy <- c(0.771, 0.924, 0.855, 0.866, 0.914)

  generated <- readme_environment$build_readme_tuning(
    baseline[c(5, 3, 1, 4, 2), ],
    subjectwise[c(2, 4, 5, 1, 3), ],
    get_model_specs()
  )
  text <- paste(generated, collapse = "\n")

  expect_match(
    text,
    "| K-Nearest Neighbours | k: 3, 5, 7, 9, 11, 15, 21 | 7 |",
    fixed = TRUE
  )
  expect_match(
    text,
    "| K-Nearest Neighbours | k=7 | 0.932 | k=21 | 0.855 |",
    fixed = TRUE
  )
  expect_match(text, "28 configurations", fixed = TRUE)
  expect_match(text, "140 model-fold combinations per design", fixed = TRUE)
})

test_that("stable metrics select maxima from complete registered tuning artifacts", {
  specifications <- get_model_specs()
  baseline <- utils::read.csv(
    project_path("artifacts", "results", "baseline_metrics.csv"),
    stringsAsFactors = FALSE
  )
  subjectwise <- utils::read.csv(
    project_path("artifacts", "results", "subjectwise_metrics.csv"),
    stringsAsFactors = FALSE
  )

  expect_true(readme_environment$validate_protocol_tuning_artifacts(
    baseline,
    specifications
  ))
  expect_true(readme_environment$validate_protocol_tuning_artifacts(
    subjectwise,
    specifications
  ))
})

readme_comparison_fixture <- function(baseline, subjectwise) {
  data.frame(
    baseline_run_id = baseline$run_id,
    subjectwise_run_id = subjectwise$run_id,
    model_id = baseline$model_id,
    model_label = baseline$model_label,
    baseline_test_accuracy = baseline$test_accuracy,
    subjectwise_test_accuracy = subjectwise$test_accuracy,
    accuracy_delta_pp = 100 * (
      subjectwise$test_accuracy - baseline$test_accuracy
    ),
    baseline_test_macro_f1 = baseline$test_macro_f1,
    subjectwise_test_macro_f1 = subjectwise$test_macro_f1,
    macro_f1_delta_pp = 100 * (
      subjectwise$test_macro_f1 - baseline$test_macro_f1
    ),
    data_sha256 = baseline$data_sha256,
    stringsAsFactors = FALSE
  )
}

test_that("README result markers are replaced from artifacts", {
  source <- c(
    "before",
    "<!-- RESULTS_START -->",
    "old",
    "<!-- RESULTS_END -->",
    "after"
  )
  output <- readme_environment$replace_readme_block(
    source,
    "generated table"
  )

  expect_false(any(output == "old"))
  expect_true(any(output == "generated table"))
  expect_identical(output[[1]], "before")
  expect_identical(tail(output, 1L), "after")
})

test_that("missing or duplicated result markers fail", {
  expect_error(
    readme_environment$replace_readme_block("no markers", "result"),
    "result markers"
  )
  expect_error(
    readme_environment$replace_readme_block(
      c(
        "<!-- RESULTS_START -->",
        "<!-- RESULTS_START -->",
        "<!-- RESULTS_END -->"
      ),
      "result"
    ),
    "exactly once"
  )
})

test_that("generated README metrics and run IDs come from compatible inputs", {
  baseline <- readme_metric_fixture(
    "baseline",
    "baseline-20260808T000000Z-aaaaaaaa-5003"
  )
  subjectwise <- readme_metric_fixture(
    "subjectwise",
    "subjectwise-20260808T010000Z-aaaaaaaa-5003",
    accuracy_offset = -0.05
  )
  comparison <- readme_comparison_fixture(baseline, subjectwise)

  generated <- readme_environment$build_readme_results(
    baseline,
    subjectwise,
    comparison
  )

  expect_true(any(grepl("0.940", generated, fixed = TRUE)))
  expect_true(any(grepl("0.890", generated, fixed = TRUE)))
  expect_true(any(grepl("-5.00", generated, fixed = TRUE)))
  expect_true(any(grepl(unique(baseline$run_id), generated, fixed = TRUE)))
  expect_true(any(grepl(unique(subjectwise$run_id), generated, fixed = TRUE)))

  expect_error(
    readme_environment$build_readme_results(
      baseline[-1, ],
      subjectwise,
      comparison
    ),
    "five models"
  )
})

test_that("English and Chinese README results share quantitative evidence", {
  baseline <- readme_metric_fixture(
    "baseline",
    "baseline-20260808T000000Z-aaaaaaaa-5003"
  )
  subjectwise <- readme_metric_fixture(
    "subjectwise",
    "subjectwise-20260808T010000Z-aaaaaaaa-5003",
    accuracy_offset = -0.05
  )
  comparison <- readme_comparison_fixture(baseline, subjectwise)
  english <- readme_environment$build_readme_results(
    baseline,
    subjectwise,
    comparison,
    language = "en"
  )
  chinese <- readme_environment$build_readme_results(
    baseline,
    subjectwise,
    comparison,
    language = "zh-CN"
  )
  labels <- vapply(get_model_specs(), `[[`, character(1), "label")
  model_rows <- function(lines) {
    lines[vapply(lines, function(line) {
      any(startsWith(line, paste0("| ", labels, " |")))
    }, logical(1))]
  }

  expect_identical(model_rows(english), model_rows(chinese))
  expect_match(
    paste(chinese, collapse = "\n"),
    "最佳参与者隔离结果",
    fixed = TRUE
  )
  expect_match(
    paste(chinese, collapse = "\n"),
    unique(baseline$run_id),
    fixed = TRUE
  )
  expect_match(
    paste(chinese, collapse = "\n"),
    unique(subjectwise$run_id),
    fixed = TRUE
  )
})

test_that("English and Chinese tuning blocks share registry evidence", {
  baseline <- readme_metric_fixture("baseline", "baseline-run")
  subjectwise <- readme_metric_fixture("subjectwise", "subjectwise-run")
  baseline$selected_hyperparameters <- c(
    "adjust=1;laplace=0;usekernel=TRUE",
    "decay=0.5",
    "k=7",
    "cp=0.0005",
    "mtry=25"
  )
  subjectwise$selected_hyperparameters <- c(
    "adjust=2;laplace=0;usekernel=TRUE",
    "decay=0.5",
    "k=21",
    "cp=0.0005",
    "mtry=15"
  )
  english <- readme_environment$build_readme_tuning(
    baseline,
    subjectwise,
    get_model_specs(),
    language = "en"
  )
  chinese <- readme_environment$build_readme_tuning(
    baseline,
    subjectwise,
    get_model_specs(),
    language = "zh-CN"
  )
  labels <- vapply(get_model_specs(), `[[`, character(1), "label")
  model_rows <- function(lines) {
    lines[vapply(lines, function(line) {
      any(startsWith(line, paste0("| ", labels, " |")))
    }, logical(1))]
  }

  expect_identical(model_rows(english), model_rows(chinese))
  expect_match(
    paste(chinese, collapse = "\n"),
    "五种模型使用同一个",
    fixed = TRUE
  )
  expect_match(paste(chinese, collapse = "\n"), "140", fixed = TRUE)
  expect_match(
    paste(english, collapse = "\n"),
    "reported in Key Results",
    fixed = TRUE
  )
  expect_match(
    paste(chinese, collapse = "\n"),
    "核心成果中报告的最终测试集指标",
    fixed = TRUE
  )
  expect_false(any(grepl("reported in Key Finding", english, fixed = TRUE)))
  expect_false(any(grepl("核心发现中报告的最终测试集指标", chinese, fixed = TRUE)))
})

test_that("README rendering is atomic and removes stale block content", {
  baseline <- readme_metric_fixture(
    "baseline",
    "baseline-20260808T000000Z-aaaaaaaa-5003"
  )
  subjectwise <- readme_metric_fixture(
    "subjectwise",
    "subjectwise-20260808T010000Z-aaaaaaaa-5003",
    accuracy_offset = -0.05
  )
  comparison <- readme_comparison_fixture(baseline, subjectwise)
  path <- tempfile(fileext = ".md")
  writeLines(
    c(
      "before",
      "<!-- RESULTS_START -->",
      "stale metric",
      "<!-- RESULTS_END -->",
      "<!-- TUNING_START -->",
      "stale tuning",
      "<!-- TUNING_END -->",
      "<!-- RESULTS_ZH_START -->",
      "过期指标",
      "<!-- RESULTS_ZH_END -->",
      "<!-- TUNING_ZH_START -->",
      "过期调参",
      "<!-- TUNING_ZH_END -->",
      "after"
    ),
    path
  )

  readme_environment$render_readme_results(
    path,
    baseline,
    subjectwise,
    comparison,
    tuning = "generated tuning",
    tuning_zh = "生成的调参结果"
  )
  rendered <- readLines(path, warn = FALSE, encoding = "UTF-8")

  expect_false(any(grepl("stale metric", rendered, fixed = TRUE)))
  expect_false(any(grepl("stale tuning", rendered, fixed = TRUE)))
  expect_false(any(grepl("过期指标", rendered, fixed = TRUE)))
  expect_false(any(grepl("过期调参", rendered, fixed = TRUE)))
  expect_true(any(grepl("generated tuning", rendered, fixed = TRUE)))
  expect_true(any(grepl("生成的调参结果", rendered, fixed = TRUE)))
  expect_true(any(grepl("These values come from completed runs", rendered, fixed = TRUE)))
  for (marker in c(
    "<!-- RESULTS_START -->",
    "<!-- RESULTS_END -->",
    "<!-- TUNING_START -->",
    "<!-- TUNING_END -->",
    "<!-- RESULTS_ZH_START -->",
    "<!-- RESULTS_ZH_END -->",
    "<!-- TUNING_ZH_START -->",
    "<!-- TUNING_ZH_END -->"
  )) {
    expect_identical(sum(rendered == marker), 1L)
  }
  expect_false(file.exists(paste0(path, ".part")))
})

readme_section <- function(text, heading, next_heading) {
  start <- regexpr(heading, text, fixed = TRUE)[[1]]
  expect_true(start > 0, info = heading)
  remainder <- substr(text, start, nchar(text))
  end <- regexpr(next_heading, remainder, fixed = TRUE)[[1]]
  expect_true(end > 0, info = next_heading)
  substr(remainder, 1L, end - 1L)
}

readme_h2_headings <- function(text) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  grep("^## [^#]", lines, value = TRUE)
}

readme_rationale_models <- function(text, heading, next_heading) {
  section <- readme_section(text, heading, next_heading)
  rows <- grep("^\\| [^|]+ \\|", strsplit(section, "\n", fixed = TRUE)[[1]], value = TRUE)
  models <- vapply(
    strsplit(rows, "|", fixed = TRUE),
    function(fields) trimws(fields[[2]]),
    character(1)
  )
  models[!models %in% c("Model", "模型", "---")]
}

test_that("README follows the approved compact bilingual information architecture", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  english_anchor <- regexpr('<a id="english"></a>', readme, fixed = TRUE)[[1]]
  chinese_anchor <- regexpr('<a id="中文"></a>', readme, fixed = TRUE)[[1]]
  expect_gt(english_anchor, 0)
  expect_gt(chinese_anchor, english_anchor)

  english <- substr(readme, english_anchor, chinese_anchor - 1L)
  chinese <- substr(readme, chinese_anchor, nchar(readme))
  expected_english_h2 <- c(
    "## Key Results",
    "## Contents",
    "## Project Scope and Data",
    "## Methodology",
    "## Results and Interpretation",
    "## Use, Reproduce, and Verify",
    "## Limitations",
    "## Further Documentation",
    "## Data and Licensing"
  )
  expected_chinese_h2 <- c(
    "## 核心成果",
    "## 目录",
    "## 项目范围与数据",
    "## 方法设计",
    "## 结果与解读",
    "## 使用、复现与验证",
    "## 局限性",
    "## 扩展文档",
    "## 数据与许可"
  )
  expect_identical(readme_h2_headings(english), expected_english_h2)
  expect_identical(readme_h2_headings(chinese), expected_chinese_h2)
  expect_false(grepl("## Project Background", readme, fixed = TRUE))
  expect_false(grepl("## 项目背景", readme, fixed = TRUE))
  for (obsolete in c(
    "## Project Structure",
    "## Reproduction",
    "## Visual Evidence",
    "## Evaluation Design",
    "## Model Training and Hyperparameter Tuning",
    "## 项目结构",
    "## 复现方法",
    "## 可视化证据",
    "## 评估设计",
    "## 模型训练与超参数调优"
  )) {
    expect_false(grepl(obsolete, readme, fixed = TRUE), info = obsolete)
  }
})

test_that("bilingual model rationale tables exactly match the model registry", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  english_anchor <- regexpr('<a id="english"></a>', readme, fixed = TRUE)[[1]]
  chinese_anchor <- regexpr('<a id="中文"></a>', readme, fixed = TRUE)[[1]]
  english <- substr(readme, english_anchor, chinese_anchor - 1L)
  chinese <- substr(readme, chinese_anchor, nchar(readme))
  expected <- unname(vapply(get_model_specs(), `[[`, character(1), "label"))

  expect_identical(
    readme_rationale_models(
      english,
      "### Why These Five Models",
      "### Evaluation Protocols"
    ),
    expected
  )
  expect_identical(
    readme_rationale_models(
      chinese,
      "### 为什么比较这五种模型",
      "### 评估方案"
    ),
    expected
  )
})

test_that("README tuning language points to the current results headings", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )

  expect_match(readme, "reported in Key Results", fixed = TRUE)
  expect_match(readme, "核心成果中报告的最终测试集指标", fixed = TRUE)
  expect_false(grepl("reported in Key Finding", readme, fixed = TRUE))
  expect_false(grepl("核心发现中报告的最终测试集指标", readme, fixed = TRUE))
})

test_that("public documentation is consolidated and contribution-neutral", {
  markdown_files <- sort(gsub(
    "\\\\",
    "/",
    list.files(project_root, pattern = "[.]md$", recursive = TRUE)
  ))
  markdown_files <- markdown_files[!startsWith(markdown_files, "renv/")]
  expect_identical(markdown_files, c("data/README.md", "README.md"))

  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  english_anchor <- regexpr('<a id="english"></a>', readme, fixed = TRUE)[[1]]
  chinese_anchor <- regexpr('<a id="中文"></a>', readme, fixed = TRUE)[[1]]
  expect_gt(english_anchor, 0)
  expect_gt(chinese_anchor, english_anchor)
  expect_match(
    readme,
    "This repository provides a reproducible comparison built from public data",
    fixed = TRUE
  )
  expect_match(
    readme,
    "本仓库以公开数据、经过测试的流程和可追溯产物提供可复现比较",
    fixed = TRUE
  )

  for (phrase in c(
    "防数据泄漏机器学习项目",
    "从未参与模型开发的人员",
    "官方未见参与者测试集",
    "随机行基线",
    "防泄漏评估",
    "稳定图片"
  )) {
    expect_false(grepl(phrase, readme, fixed = TRUE), info = phrase)
  }
  for (phrase in c(
    "participant-separated evaluation",
    "official participant-disjoint test set",
    "参与者隔离评估",
    "官方参与者互斥测试集",
    "对训练阶段未见参与者的泛化能力"
  )) {
    expect_match(readme, phrase, fixed = TRUE)
  }
})

test_that("README surfaces reproducible visual evidence in results and interpretation", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  results_heading <- regexpr("## Results and Interpretation", readme, fixed = TRUE)[[1]]
  use_heading <- regexpr("## Use, Reproduce, and Verify", readme, fixed = TRUE)[[1]]
  figures <- c(
    "artifacts/figures/pca_activity_projection.png",
    "artifacts/figures/subjectwise_random_forest_confusion.png"
  )

  expect_gt(results_heading, 0)
  expect_gt(use_heading, results_heading)
  for (figure in figures) {
    expect_match(readme, figure, fixed = TRUE)
    expect_true(file.exists(project_path(figure)))
  }
})

test_that("README assigns methodology, results, and use content to matching bilingual sections", {
  readme <- paste(
    readLines(project_path("README.md"), warn = FALSE, encoding = "UTF-8"),
    collapse = "\n"
  )
  english_anchor <- regexpr('<a id="english"></a>', readme, fixed = TRUE)[[1]]
  chinese_anchor <- regexpr('<a id="中文"></a>', readme, fixed = TRUE)[[1]]
  english <- substr(readme, english_anchor, chinese_anchor - 1L)
  chinese <- substr(readme, chinese_anchor, nchar(readme))

  english_methodology <- readme_section(
    english, "## Methodology", "## Results and Interpretation"
  )
  english_results <- readme_section(
    english, "## Results and Interpretation", "## Use, Reproduce, and Verify"
  )
  english_use <- readme_section(
    english, "## Use, Reproduce, and Verify", "## Limitations"
  )
  chinese_methodology <- readme_section(
    chinese, "## 方法设计", "## 结果与解读"
  )
  chinese_results <- readme_section(
    chinese, "## 结果与解读", "## 使用、复现与验证"
  )
  chinese_use <- readme_section(
    chinese, "## 使用、复现与验证", "## 局限性"
  )

  for (methodology in list(english_methodology, chinese_methodology)) {
    expect_match(methodology, "TUNING", fixed = TRUE)
    expect_false(grepl("subjectwise_random_forest_confusion.png", methodology, fixed = TRUE))
    expect_false(grepl("artifacts/reports/baseline.html", methodology, fixed = TRUE))
    expect_false(grepl("scripts/update_portfolio_figures.R", methodology, fixed = TRUE))
  }
  for (results in list(english_results, chinese_results)) {
    expect_match(results, "subjectwise_random_forest_confusion.png", fixed = TRUE)
    expect_match(results, "pca_activity_projection.png", fixed = TRUE)
    expect_false(grepl("TUNING", results, fixed = TRUE))
    expect_match(results, "artifacts/reports/baseline.html", fixed = TRUE)
    expect_match(results, "artifacts/reports/subjectwise.html", fixed = TRUE)
    expect_false(grepl("scripts/update_portfolio_figures.R", results, fixed = TRUE))
  }
  expect_match(english_results, "largest remaining errors", fixed = TRUE)
  expect_match(chinese_results, "主要错误出现在", fixed = TRUE)
  for (use in list(english_use, chinese_use)) {
    expect_match(use, "Rscript scripts/run_all.R", fixed = TRUE)
    expect_match(use, "scripts/update_portfolio_figures.R", fixed = TRUE)
    expect_false(grepl("TUNING", use, fixed = TRUE))
    expect_false(grepl("artifacts/reports/baseline.html", use, fixed = TRUE))
    expect_false(grepl("artifacts/reports/subjectwise.html", use, fixed = TRUE))
    expect_false(grepl("subjectwise_random_forest_confusion.png", use, fixed = TRUE))
    for (evidence_path in c(
      "artifacts/manifests/split_audit.csv",
      "artifacts/manifests/feature_audit.csv",
      "artifacts/manifests/feature_audit_folds.csv",
      "artifacts/runs/baseline-20260807T223636Z-2045e435-5003/diagnostics/",
      "artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/diagnostics/"
    )) {
      expect_match(use, evidence_path, fixed = TRUE)
    }
  }
  expect_match(english_use, "#results-and-interpretation", fixed = TRUE)
  expect_match(chinese_use, "#结果与解读", fixed = TRUE)
})
