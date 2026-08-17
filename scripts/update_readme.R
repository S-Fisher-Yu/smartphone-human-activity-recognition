replace_readme_block <- function(
    lines,
    generated_lines,
    start_marker = "<!-- RESULTS_START -->",
    end_marker = "<!-- RESULTS_END -->",
    block_label = "result") {

  if (!is.character(lines) || !is.character(generated_lines) ||
      anyNA(lines) || anyNA(generated_lines)) {
    stop("README lines and generated result lines must be text.", call. = FALSE)
  }
  start <- which(lines == start_marker)
  end <- which(lines == end_marker)

  if (!length(start) || !length(end)) {
    stop(paste("README", block_label, "markers are missing."), call. = FALSE)
  }
  if (length(start) != 1L || length(end) != 1L) {
    stop(
      paste("README", block_label, "markers must occur exactly once."),
      call. = FALSE
    )
  }
  if (start >= end) {
    stop(
      paste("README", block_label, "markers are out of order."),
      call. = FALSE
    )
  }

  c(
    lines[seq_len(start)],
    generated_lines,
    lines[seq.int(end, length(lines))]
  )
}

validate_readme_inputs <- function(baseline, subjectwise, comparison) {
  metric_columns <- c(
    "run_id",
    "protocol",
    "model_id",
    "model_label",
    "test_accuracy",
    "test_macro_f1",
    "data_sha256"
  )
  comparison_columns <- c(
    "baseline_run_id",
    "subjectwise_run_id",
    "model_id",
    "model_label",
    "baseline_test_accuracy",
    "subjectwise_test_accuracy",
    "accuracy_delta_pp",
    "baseline_test_macro_f1",
    "subjectwise_test_macro_f1",
    "macro_f1_delta_pp",
    "data_sha256"
  )

  if (!is.data.frame(baseline) || !all(metric_columns %in% names(baseline)) ||
      !is.data.frame(subjectwise) || !all(metric_columns %in% names(subjectwise)) ||
      !is.data.frame(comparison) ||
      !all(comparison_columns %in% names(comparison))) {
    stop("README inputs are missing required columns.", call. = FALSE)
  }

  model_ids <- names(get_model_specs())
  complete_models <- function(frame) {
    nrow(frame) == length(model_ids) &&
      !anyDuplicated(frame$model_id) &&
      setequal(frame$model_id, model_ids)
  }
  if (!complete_models(baseline) || !complete_models(subjectwise) ||
      !complete_models(comparison)) {
    stop("README inputs must contain exactly the five models.", call. = FALSE)
  }
  if (length(unique(baseline$run_id)) != 1L ||
      length(unique(subjectwise$run_id)) != 1L ||
      !identical(unique(baseline$protocol), "baseline") ||
      !identical(unique(subjectwise$protocol), "subjectwise")) {
    stop("README metric inputs must identify one run per protocol.", call. = FALSE)
  }

  baseline <- baseline[match(model_ids, baseline$model_id), , drop = FALSE]
  subjectwise <- subjectwise[match(model_ids, subjectwise$model_id), , drop = FALSE]
  comparison <- comparison[match(model_ids, comparison$model_id), , drop = FALSE]

  checksum <- unique(c(
    baseline$data_sha256,
    subjectwise$data_sha256,
    comparison$data_sha256
  ))
  if (length(checksum) != 1L || is.na(checksum) || !grepl("^[a-f0-9]{64}$", checksum)) {
    stop("README inputs have incompatible data checksums.", call. = FALSE)
  }
  if (!all(comparison$baseline_run_id == unique(baseline$run_id)) ||
      !all(comparison$subjectwise_run_id == unique(subjectwise$run_id)) ||
      !identical(baseline$model_label, subjectwise$model_label) ||
      !identical(baseline$model_label, comparison$model_label)) {
    stop("README inputs have incompatible run or model identities.", call. = FALSE)
  }

  numeric_columns <- c(
    "baseline_test_accuracy",
    "subjectwise_test_accuracy",
    "accuracy_delta_pp",
    "baseline_test_macro_f1",
    "subjectwise_test_macro_f1",
    "macro_f1_delta_pp"
  )
  numeric_valid <- vapply(
    comparison[numeric_columns],
    function(column) is.numeric(column) && !anyNA(column) && all(is.finite(column)),
    logical(1)
  )
  if (!all(numeric_valid)) {
    stop("README comparison metrics must be finite numeric values.", call. = FALSE)
  }
  if (!isTRUE(all.equal(
    comparison$baseline_test_accuracy,
    baseline$test_accuracy,
    tolerance = 1e-12,
    check.attributes = FALSE
  )) || !isTRUE(all.equal(
    comparison$subjectwise_test_accuracy,
    subjectwise$test_accuracy,
    tolerance = 1e-12,
    check.attributes = FALSE
  )) || !isTRUE(all.equal(
    comparison$baseline_test_macro_f1,
    baseline$test_macro_f1,
    tolerance = 1e-12,
    check.attributes = FALSE
  )) || !isTRUE(all.equal(
    comparison$subjectwise_test_macro_f1,
    subjectwise$test_macro_f1,
    tolerance = 1e-12,
    check.attributes = FALSE
  ))) {
    stop("README comparison scores do not match protocol metrics.", call. = FALSE)
  }

  expected_accuracy_delta <- 100 * (
    subjectwise$test_accuracy - baseline$test_accuracy
  )
  expected_macro_f1_delta <- 100 * (
    subjectwise$test_macro_f1 - baseline$test_macro_f1
  )
  if (!isTRUE(all.equal(
    comparison$accuracy_delta_pp,
    expected_accuracy_delta,
    tolerance = 1e-10,
    check.attributes = FALSE
  )) || !isTRUE(all.equal(
    comparison$macro_f1_delta_pp,
    expected_macro_f1_delta,
    tolerance = 1e-10,
    check.attributes = FALSE
  ))) {
    stop("README comparison deltas do not match protocol metrics.", call. = FALSE)
  }

  list(
    baseline = baseline,
    subjectwise = subjectwise,
    comparison = comparison,
    checksum = checksum
  )
}

tuning_parameter_keys <- function(frame, parameter_names) {
  if (!is.data.frame(frame) || !length(parameter_names) ||
      !all(parameter_names %in% names(frame))) {
    stop("Tuning parameters are missing from their artifact.", call. = FALSE)
  }

  vapply(seq_len(nrow(frame)), function(index) {
    serialize_parameters(frame[index, parameter_names, drop = FALSE])
  }, character(1))
}

validate_tuning_artifact <- function(metric, specification, tuning) {
  metric_columns <- c(
    "run_id",
    "protocol",
    "model_id",
    "selected_hyperparameters",
    "cv_accuracy"
  )
  if (!is.data.frame(metric) || nrow(metric) != 1L ||
      !all(metric_columns %in% names(metric))) {
    stop("A single model metric row is required for tuning validation.", call. = FALSE)
  }
  if (!is.list(specification) || !is.data.frame(specification$tune_grid) ||
      !nrow(specification$tune_grid)) {
    stop("A registered model tuning grid is required.", call. = FALSE)
  }

  parameter_names <- names(specification$tune_grid)
  tuning_columns <- c(
    "run_id",
    "protocol",
    "model_id",
    parameter_names,
    "Accuracy"
  )
  if (!is.data.frame(tuning) || !all(tuning_columns %in% names(tuning)) ||
      !nrow(tuning)) {
    stop("The model tuning artifact is incomplete.", call. = FALSE)
  }
  if (any(tuning$run_id != metric$run_id) ||
      any(tuning$protocol != metric$protocol) ||
      any(tuning$model_id != metric$model_id)) {
    stop("The model tuning artifact has incompatible identities.", call. = FALSE)
  }
  if (!is.numeric(tuning$Accuracy) || anyNA(tuning$Accuracy) ||
      any(!is.finite(tuning$Accuracy)) ||
      !is.numeric(metric$cv_accuracy) || length(metric$cv_accuracy) != 1L ||
      is.na(metric$cv_accuracy) || !is.finite(metric$cv_accuracy)) {
    stop("Tuning CV Accuracy values must be finite numbers.", call. = FALSE)
  }

  expected_keys <- tuning_parameter_keys(
    specification$tune_grid,
    parameter_names
  )
  observed_keys <- tuning_parameter_keys(tuning, parameter_names)
  if (anyDuplicated(expected_keys) || anyDuplicated(observed_keys) ||
      !identical(sort(observed_keys), sort(expected_keys))) {
    stop("The artifact does not match the registered tuning grid.", call. = FALSE)
  }

  selected <- which(observed_keys == metric$selected_hyperparameters)
  if (length(selected) != 1L) {
    stop(
      "The selected hyperparameters do not identify one tuning row.",
      call. = FALSE
    )
  }
  selected_accuracy <- tuning$Accuracy[[selected]]
  if (!isTRUE(all.equal(
    selected_accuracy,
    metric$cv_accuracy,
    tolerance = 1e-12,
    check.attributes = FALSE
  ))) {
    stop("The selected tuning row does not match the recorded CV Accuracy.", call. = FALSE)
  }
  if (!isTRUE(all.equal(
    selected_accuracy,
    max(tuning$Accuracy),
    tolerance = 1e-12,
    check.attributes = FALSE
  ))) {
    stop("The selected hyperparameters do not maximize CV Accuracy.", call. = FALSE)
  }

  TRUE
}

validate_protocol_tuning_artifacts <- function(metrics, specifications) {
  required_columns <- c(
    "run_id",
    "protocol",
    "model_id",
    "selected_hyperparameters",
    "cv_accuracy"
  )
  model_ids <- names(specifications)
  if (!is.data.frame(metrics) || !all(required_columns %in% names(metrics)) ||
      !is.list(specifications) || !length(model_ids) ||
      nrow(metrics) != length(model_ids) || anyDuplicated(metrics$model_id) ||
      !setequal(metrics$model_id, model_ids)) {
    stop("Protocol tuning inputs must contain every registered model.", call. = FALSE)
  }
  if (length(unique(metrics$run_id)) != 1L ||
      !grepl("^[A-Za-z0-9-]+$", unique(metrics$run_id))) {
    stop("Protocol tuning inputs have an unsafe run identifier.", call. = FALSE)
  }

  metrics <- metrics[match(model_ids, metrics$model_id), , drop = FALSE]
  for (index in seq_along(model_ids)) {
    model_id <- model_ids[[index]]
    path <- project_path(
      "artifacts",
      "runs",
      metrics$run_id[[index]],
      "tuning",
      paste0(model_id, ".csv")
    )
    if (!file.exists(path)) {
      stop(
        paste("A registered model tuning artifact is missing:", model_id),
        call. = FALSE
      )
    }
    tuning <- utils::read.csv(path, stringsAsFactors = FALSE)
    validate_tuning_artifact(
      metrics[index, , drop = FALSE],
      specifications[[model_id]],
      tuning
    )
  }

  TRUE
}

format_tuning_value <- function(value) {
  if (is.logical(value)) {
    return(ifelse(value, "TRUE", "FALSE"))
  }
  if (is.numeric(value)) {
    return(format(
      value,
      scientific = FALSE,
      trim = TRUE,
      digits = 15
    ))
  }

  as.character(value)
}

format_tuning_grid <- function(grid) {
  parts <- vapply(names(grid), function(parameter) {
    values <- unique(grid[[parameter]])
    paste0(
      parameter,
      ": ",
      paste(format_tuning_value(values), collapse = ", ")
    )
  }, character(1))

  paste(parts, collapse = "; ")
}

build_readme_tuning <- function(
    baseline,
    subjectwise,
    specifications,
    fold_count = 5L,
    language = c("en", "zh-CN")) {
  language <- match.arg(language)
  required_columns <- c(
    "run_id",
    "protocol",
    "model_id",
    "model_label",
    "selected_hyperparameters",
    "cv_accuracy"
  )
  if (!is.list(specifications) || !length(specifications) ||
      is.null(names(specifications)) || any(!nzchar(names(specifications)))) {
    stop("Named model specifications are required for README tuning.", call. = FALSE)
  }
  model_ids <- names(specifications)
  valid_metrics <- function(frame, protocol) {
    is.data.frame(frame) &&
      all(required_columns %in% names(frame)) &&
      nrow(frame) == length(model_ids) &&
      !anyDuplicated(frame$model_id) &&
      setequal(frame$model_id, model_ids) &&
      length(unique(frame$run_id)) == 1L &&
      identical(unique(frame$protocol), protocol) &&
      is.character(frame$selected_hyperparameters) &&
      all(nzchar(frame$selected_hyperparameters)) &&
      is.numeric(frame$cv_accuracy) &&
      !anyNA(frame$cv_accuracy) &&
      all(is.finite(frame$cv_accuracy)) &&
      all(frame$cv_accuracy >= 0 & frame$cv_accuracy <= 1)
  }
  if (!valid_metrics(baseline, "baseline") ||
      !valid_metrics(subjectwise, "subjectwise")) {
    stop("README tuning metrics are incomplete or incompatible.", call. = FALSE)
  }
  if (length(fold_count) != 1L || is.na(fold_count) ||
      fold_count < 2 || fold_count != as.integer(fold_count)) {
    stop("README tuning fold count must be an integer of at least two.", call. = FALSE)
  }

  baseline <- baseline[match(model_ids, baseline$model_id), , drop = FALSE]
  subjectwise <- subjectwise[
    match(model_ids, subjectwise$model_id),
    ,
    drop = FALSE
  ]
  labels <- unname(vapply(specifications, `[[`, character(1), "label"))
  if (!identical(baseline$model_label, labels) ||
      !identical(subjectwise$model_label, labels)) {
    stop("README tuning model labels do not match the registry.", call. = FALSE)
  }

  grid_rows <- vapply(model_ids, function(model_id) {
    specification <- specifications[[model_id]]
    if (!is.data.frame(specification$tune_grid) ||
        !nrow(specification$tune_grid)) {
      stop("Every model must define a non-empty tuning grid.", call. = FALSE)
    }
    sprintf(
      "| %s | %s | %d |",
      specification$label,
      format_tuning_grid(specification$tune_grid),
      nrow(specification$tune_grid)
    )
  }, character(1))
  selected_rows <- vapply(seq_along(model_ids), function(index) {
    sprintf(
      "| %s | %s | %.3f | %s | %.3f |",
      baseline$model_label[[index]],
      baseline$selected_hyperparameters[[index]],
      baseline$cv_accuracy[[index]],
      subjectwise$selected_hyperparameters[[index]],
      subjectwise$cv_accuracy[[index]]
    )
  }, character(1))
  configuration_count <- sum(vapply(
    specifications,
    function(specification) nrow(specification$tune_grid),
    integer(1)
  ))

  if (identical(language, "en")) {
    return(c(
      "",
      "The five models use the same tested `caret::train()` engine, and each model has its own registered hyperparameter grid. Both evaluation designs test identical model configurations; only the data split and preprocessing boundaries differ.",
      "",
      "| Model | Registered hyperparameter grid | Configurations |",
      "|---|---|---:|",
      grid_rows,
      "",
      sprintf(
        "The registry defines **%d configurations per evaluation design**. With %d-fold cross-validation, the workflow evaluates **%d model-fold combinations per design** before refitting the five selected models on the complete training partition.",
        configuration_count,
        as.integer(fold_count),
        configuration_count * as.integer(fold_count)
      ),
      "",
      "| Model | Sample-level split: selected parameters | Sample-level CV Accuracy | Participant-separated: selected parameters | Participant-separated CV Accuracy |",
      "|---|---|---:|---|---:|",
      selected_rows,
      "",
      "Hyperparameters are selected only from cross-validation Accuracy. The final holdout metrics reported in Key Results do not influence model selection.",
      "",
      paste0(
        "The selected configurations are checked against the complete tuning records for [`",
        unique(baseline$run_id),
        "`](artifacts/runs/",
        unique(baseline$run_id),
        "/tuning/) and [`",
        unique(subjectwise$run_id),
        "`](artifacts/runs/",
        unique(subjectwise$run_id),
        "/tuning/)."
      ),
      ""
    ))
  }

  c(
    "",
    "五种模型使用同一个经过测试的 `caret::train()` 训练流程，每种模型都有独立的超参数网格。两种评估方案测试完全相同的模型配置，区别只在于数据划分和预处理边界。",
    "",
    "| 模型 | 已注册的超参数网格 | 配置数 |",
    "|---|---|---:|",
    grid_rows,
    "",
    sprintf(
      "每种评估方案包含 **%d 组候选配置**。采用 %d 折交叉验证后，每种方案需要评估 **%d 个“模型配置 × 验证折”组合**，再用完整训练集重新拟合选出的五种模型。",
      configuration_count,
      as.integer(fold_count),
      configuration_count * as.integer(fold_count)
    ),
    "",
    "| 模型 | 按样本随机划分：所选参数 | 按样本划分 CV Accuracy | 参与者隔离：所选参数 | 参与者隔离 CV Accuracy |",
    "|---|---|---:|---|---:|",
    selected_rows,
    "",
    "超参数只依据交叉验证 Accuracy 选择，核心成果中报告的最终测试集指标不参与模型选择。",
    "",
    paste0(
      "所选配置已与完整调参记录 [`",
      unique(baseline$run_id),
      "`](artifacts/runs/",
      unique(baseline$run_id),
      "/tuning/) 和 [`",
      unique(subjectwise$run_id),
      "`](artifacts/runs/",
      unique(subjectwise$run_id),
      "/tuning/) 逐项核对。"
    ),
    ""
  )
}

build_readme_results <- function(
    baseline,
    subjectwise,
    comparison,
    language = c("en", "zh-CN")) {
  language <- match.arg(language)
  inputs <- validate_readme_inputs(baseline, subjectwise, comparison)
  comparison <- inputs$comparison
  rows <- vapply(seq_len(nrow(comparison)), function(index) {
    row <- comparison[index, , drop = FALSE]
    sprintf(
      "| %s | %.3f | %.3f | %+.2f | %.3f | %.3f | %+.2f |",
      row$model_label,
      row$baseline_test_accuracy,
      row$subjectwise_test_accuracy,
      row$accuracy_delta_pp,
      row$baseline_test_macro_f1,
      row$subjectwise_test_macro_f1,
      row$macro_f1_delta_pp
    )
  }, character(1))

  best <- comparison[which.max(comparison$subjectwise_test_macro_f1), , drop = FALSE]
  largest_drop <- comparison[which.min(comparison$accuracy_delta_pp), , drop = FALSE]

  if (identical(language, "en")) {
    return(c(
      "",
      "| Model | Sample-level Accuracy | Participant-separated Accuracy | Accuracy difference (pp) | Sample-level Macro-F1 | Participant-separated Macro-F1 | Macro-F1 difference (pp) |",
      "|---|---:|---:|---:|---:|---:|---:|",
      rows,
      "",
      sprintf(
        "**Best participant-separated result.** %s ranked first on the official participant-disjoint test set (Accuracy %.3f; Macro-F1 %.3f).",
        best$model_label,
        best$subjectwise_test_accuracy,
        best$subjectwise_test_macro_f1
      ),
      "",
      sprintf(
        "**Largest observed Accuracy difference.** The difference for %s was %+.2f percentage points relative to the sample-level random split.",
        largest_drop$model_label,
        largest_drop$accuracy_delta_pp
      ),
      "",
      paste0(
        "These values come from completed runs `",
        unique(comparison$baseline_run_id),
        "` and `",
        unique(comparison$subjectwise_run_id),
        "`; UCI archive SHA-256 `",
        inputs$checksum,
        "`."
      ),
      "",
      "The two evaluation designs use different test samples. These differences therefore do not isolate the causal effect of participant overlap; they also reflect test-set composition and difficulty.",
      ""
    ))
  }

  c(
    "",
    "| 模型 | 按样本划分 Accuracy | 参与者隔离 Accuracy | Accuracy 差值（百分点） | 按样本划分 Macro-F1 | 参与者隔离 Macro-F1 | Macro-F1 差值（百分点） |",
    "|---|---:|---:|---:|---:|---:|---:|",
    rows,
    "",
    sprintf(
      "**最佳参与者隔离结果。** %s 在官方参与者互斥测试集上排名第一（Accuracy %.3f；Macro-F1 %.3f）。",
      best$model_label,
      best$subjectwise_test_accuracy,
      best$subjectwise_test_macro_f1
    ),
    "",
    sprintf(
      "**最大的 Accuracy 差值。** 以按样本随机划分为参照，%s 的 Accuracy 差值为 %+.2f 个百分点。",
      largest_drop$model_label,
      largest_drop$accuracy_delta_pp
    ),
    "",
    paste0(
      "这些数值来自已完成的运行 `",
      unique(comparison$baseline_run_id),
      "` 和 `",
      unique(comparison$subjectwise_run_id),
      "`；UCI 数据归档 SHA-256 为 `",
      inputs$checksum,
      "`。"
    ),
    "",
    "两种评估方案使用不同的测试样本，因此这些差值不能单独解释为参与者重叠造成的因果影响；测试集组成和任务难度也会影响差值。",
    ""
  )
}

render_readme_results <- function(
    readme_path,
    baseline,
    subjectwise,
    comparison,
    tuning = NULL,
    tuning_zh = NULL) {
  if (length(readme_path) != 1L || is.na(readme_path) ||
      !file.exists(readme_path)) {
    stop("README path must identify an existing file.", call. = FALSE)
  }
  lines <- readLines(readme_path, warn = FALSE, encoding = "UTF-8")
  generated_en <- build_readme_results(
    baseline, subjectwise, comparison, language = "en"
  )
  generated_zh <- build_readme_results(
    baseline, subjectwise, comparison, language = "zh-CN"
  )
  rendered <- replace_readme_block(lines, generated_en)
  rendered <- replace_readme_block(
    rendered,
    generated_zh,
    start_marker = "<!-- RESULTS_ZH_START -->",
    end_marker = "<!-- RESULTS_ZH_END -->",
    block_label = "Chinese result"
  )
  if (xor(is.null(tuning), is.null(tuning_zh))) {
    stop("English and Chinese README tuning blocks must be supplied together.", call. = FALSE)
  }
  if (!is.null(tuning) && !is.null(tuning_zh)) {
    rendered <- replace_readme_block(
      rendered,
      tuning,
      start_marker = "<!-- TUNING_START -->",
      end_marker = "<!-- TUNING_END -->",
      block_label = "tuning"
    )
    rendered <- replace_readme_block(
      rendered,
      tuning_zh,
      start_marker = "<!-- TUNING_ZH_START -->",
      end_marker = "<!-- TUNING_ZH_END -->",
      block_label = "Chinese tuning"
    )
  }
  partial <- paste0(readme_path, ".part")
  writeLines(rendered, partial, useBytes = TRUE)

  if (!file.copy(partial, readme_path, overwrite = TRUE)) {
    unlink(partial, force = TRUE)
    stop("README could not be updated.", call. = FALSE)
  }
  unlink(partial, force = TRUE)

  invisible(normalizePath(readme_path))
}

update_readme_main <- function() {
  project_root <- normalizePath(".", mustWork = TRUE)
  options(smartphone.har.project_root = project_root)
  r_files <- sort(list.files(
    file.path(project_root, "R"),
    pattern = "[.]R$",
    full.names = TRUE
  ))
  invisible(lapply(r_files, sys.source, envir = globalenv()))

  baseline <- utils::read.csv(
    project_path("artifacts", "results", "baseline_metrics.csv"),
    stringsAsFactors = FALSE
  )
  subjectwise <- utils::read.csv(
    project_path("artifacts", "results", "subjectwise_metrics.csv"),
    stringsAsFactors = FALSE
  )
  comparison <- utils::read.csv(
    project_path("artifacts", "results", "protocol_comparison.csv"),
    stringsAsFactors = FALSE
  )
  baseline_manifest <- utils::read.csv(
    project_path("artifacts", "manifests", "baseline_run_manifest.csv"),
    stringsAsFactors = FALSE
  )
  subjectwise_manifest <- utils::read.csv(
    project_path("artifacts", "manifests", "subjectwise_run_manifest.csv"),
    stringsAsFactors = FALSE
  )
  model_ids <- names(get_model_specs())

  validate_report_inputs(
    baseline,
    baseline_manifest,
    "baseline",
    model_ids
  )
  validate_report_inputs(
    subjectwise,
    subjectwise_manifest,
    "subjectwise",
    model_ids
  )
  validate_protocol_tuning_artifacts(baseline, get_model_specs())
  validate_protocol_tuning_artifacts(subjectwise, get_model_specs())
  expected <- build_protocol_comparison(
    baseline,
    subjectwise,
    baseline_manifest,
    subjectwise_manifest,
    model_ids
  )
  if (!identical(names(comparison), names(expected)) ||
      !isTRUE(all.equal(
        comparison,
        expected,
        tolerance = 1e-12,
        check.attributes = FALSE
      ))) {
    stop("README comparison artifact is stale or incompatible.", call. = FALSE)
  }

  fold_counts <- c(baseline_manifest$fold_count, subjectwise_manifest$fold_count)
  if (anyNA(fold_counts) || length(unique(fold_counts)) != 1L) {
    stop("README tuning protocols must use one shared fold count.", call. = FALSE)
  }
  tuning_en <- build_readme_tuning(
    baseline,
    subjectwise,
    get_model_specs(),
    fold_count = unique(fold_counts),
    language = "en"
  )
  tuning_zh <- build_readme_tuning(
    baseline,
    subjectwise,
    get_model_specs(),
    fold_count = unique(fold_counts),
    language = "zh-CN"
  )
  path <- render_readme_results(
    project_path("README.md"),
    baseline,
    subjectwise,
    comparison,
    tuning = tuning_en,
    tuning_zh = tuning_zh
  )
  message("Updated README results: ", path)
}

if (sys.nframe() == 0L) {
  update_readme_main()
}
