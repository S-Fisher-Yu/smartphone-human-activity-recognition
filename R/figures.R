plot_model_comparison <- function(metrics, protocol) {
  validate_metrics_schema(metrics)

  if (length(protocol) != 1L || !protocol %in% c("baseline", "subjectwise")) {
    stop("Figure protocol must be baseline or subjectwise.", call. = FALSE)
  }
  if (length(unique(metrics$run_id)) != 1L ||
      length(unique(metrics$protocol)) != 1L ||
      !identical(unique(metrics$protocol), protocol)) {
    stop("Metrics run or protocol does not match the requested figure.", call. = FALSE)
  }

  ranked <- metrics[order(metrics$test_macro_f1, decreasing = TRUE), , drop = FALSE]
  plot_data <- rbind(
    data.frame(
      model_label = ranked$model_label,
      metric = "Accuracy",
      value = ranked$test_accuracy,
      stringsAsFactors = FALSE
    ),
    data.frame(
      model_label = ranked$model_label,
      metric = "Macro-F1",
      value = ranked$test_macro_f1,
      stringsAsFactors = FALSE
    )
  )
  plot_data$model_label <- factor(
    plot_data$model_label,
    levels = rev(ranked$model_label)
  )

  ggplot2::ggplot(
    plot_data,
    ggplot2::aes(x = model_label, y = value, fill = metric)
  ) +
    ggplot2::geom_col(
      position = ggplot2::position_dodge(width = 0.72),
      width = 0.64
    ) +
    ggplot2::geom_text(
      ggplot2::aes(label = sprintf("%.3f", value)),
      position = ggplot2::position_dodge(width = 0.72),
      hjust = -0.08,
      size = 3
    ) +
    ggplot2::coord_flip(ylim = c(0, 1.08), clip = "off") +
    ggplot2::scale_fill_manual(
      values = c("Accuracy" = "#2563EB", "Macro-F1" = "#F97316")
    ) +
    ggplot2::labs(
      title = paste("Model comparison —", protocol),
      x = NULL,
      y = "Score",
      fill = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      legend.position = "top",
      plot.title = ggplot2::element_text(face = "bold"),
      plot.margin = ggplot2::margin(5.5, 24, 5.5, 5.5)
    )
}

plot_confusion_matrix <- function(counts, model_label, protocol) {
  required <- c(
    "run_id", "protocol", "model_id", "truth", "prediction", "n"
  )

  if (!is.data.frame(counts) || !all(required %in% names(counts))) {
    stop("Confusion counts are missing required columns.", call. = FALSE)
  }
  if (length(model_label) != 1L || is.na(model_label) || !nzchar(model_label)) {
    stop("Confusion figure model label must be non-empty.", call. = FALSE)
  }
  if (length(protocol) != 1L || !protocol %in% c("baseline", "subjectwise") ||
      length(unique(counts$protocol)) != 1L ||
      !identical(unique(counts$protocol), protocol)) {
    stop("Confusion counts protocol does not match the requested figure.", call. = FALSE)
  }
  if (length(unique(counts$run_id)) != 1L ||
      length(unique(counts$model_id)) != 1L) {
    stop("Confusion counts must contain exactly one run and model.", call. = FALSE)
  }
  if (!is.numeric(counts$n) || anyNA(counts$n) ||
      any(!is.finite(counts$n)) || any(counts$n < 0) ||
      any(counts$n != as.integer(counts$n))) {
    stop("Confusion counts must be finite non-negative integers.", call. = FALSE)
  }

  activity_levels <- unique(c(as.character(counts$truth), as.character(counts$prediction)))
  counts$truth <- factor(counts$truth, levels = rev(activity_levels))
  counts$prediction <- factor(counts$prediction, levels = activity_levels)

  ggplot2::ggplot(
    counts,
    ggplot2::aes(x = prediction, y = truth, fill = n)
  ) +
    ggplot2::geom_tile(colour = "white", linewidth = 0.35) +
    ggplot2::geom_text(ggplot2::aes(label = n), size = 3) +
    ggplot2::scale_fill_gradient(low = "#EFF6FF", high = "#1D4ED8") +
    ggplot2::labs(
      title = paste(model_label, "confusion matrix —", protocol),
      x = "Predicted activity",
      y = "Observed activity",
      fill = "Count"
    ) +
    ggplot2::theme_minimal(base_size = 10) +
    ggplot2::theme(
      axis.text.x = ggplot2::element_text(angle = 35, hjust = 1),
      panel.grid = ggplot2::element_blank(),
      plot.title = ggplot2::element_text(face = "bold")
    )
}

plot_pca_activity_projection <- function(data) {
  if (!is.data.frame(data) || !"Activity" %in% names(data) || nrow(data) < 3L) {
    stop(
      "PCA activity data must contain Activity and at least three rows.",
      call. = FALSE
    )
  }
  if (anyNA(data$Activity) || length(unique(data$Activity)) < 2L) {
    stop("PCA activity labels must contain at least two classes.", call. = FALSE)
  }

  predictors <- setdiff(names(data), c("Activity", "subject", ".partition"))
  if (length(predictors) < 2L ||
      any(!vapply(data[, predictors, drop = FALSE], is.numeric, logical(1)))) {
    stop("PCA activity predictors must contain at least two numeric columns.", call. = FALSE)
  }

  predictor_data <- data[, predictors, drop = FALSE]
  finite_predictors <- vapply(
    predictor_data,
    function(column) !anyNA(column) && all(is.finite(column)),
    logical(1)
  )
  if (!all(finite_predictors)) {
    stop("PCA activity predictors must be finite and complete.", call. = FALSE)
  }

  variable_predictors <- vapply(
    predictor_data,
    function(column) stats::sd(column) > 0,
    logical(1)
  )
  predictor_data <- predictor_data[, variable_predictors, drop = FALSE]
  if (ncol(predictor_data) < 2L) {
    stop("PCA activity data must contain at least two variable predictors.", call. = FALSE)
  }

  pca <- stats::prcomp(
    predictor_data,
    center = TRUE,
    scale. = TRUE,
    rank. = 2L
  )
  if (ncol(pca$x) < 2L || length(pca$sdev) < 2L) {
    stop("PCA activity projection did not produce two components.", call. = FALSE)
  }

  variance <- pca$sdev^2 / sum(pca$sdev^2)
  variance <- c(PC1 = unname(variance[[1L]]), PC2 = unname(variance[[2L]]))
  activity <- factor(as.character(data$Activity), levels = levels(factor(data$Activity)))
  plot_data <- data.frame(
    PC1 = pca$x[, 1L],
    PC2 = pca$x[, 2L],
    Activity = activity,
    stringsAsFactors = FALSE
  )

  palette <- c(
    "#0072B2",
    "#E69F00",
    "#009E73",
    "#CC79A7",
    "#D55E00",
    "#56B4E9"
  )
  if (nlevels(activity) > length(palette)) {
    stop("PCA activity projection supports at most six classes.", call. = FALSE)
  }

  plot <- ggplot2::ggplot(
    plot_data,
    ggplot2::aes(x = PC1, y = PC2, colour = Activity)
  ) +
    ggplot2::geom_point(size = 0.75, alpha = 0.32) +
    ggplot2::scale_colour_manual(
      values = stats::setNames(palette[seq_len(nlevels(activity))], levels(activity))
    ) +
    ggplot2::labs(
      title = "Activity structure in the public UCI feature space",
      subtitle = paste(
        "All",
        format(nrow(data), big.mark = ",", scientific = FALSE),
        "windows projected onto the first two principal components"
      ),
      x = sprintf("PC1 (%.1f%%)", 100 * variance[["PC1"]]),
      y = sprintf("PC2 (%.1f%%)", 100 * variance[["PC2"]]),
      colour = "Activity"
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      legend.position = "bottom",
      legend.box = "vertical",
      legend.key.width = grid::unit(1.2, "lines"),
      panel.grid.minor = ggplot2::element_blank(),
      plot.title = ggplot2::element_text(face = "bold")
    ) +
    ggplot2::guides(
      colour = ggplot2::guide_legend(
        nrow = 2L,
        byrow = TRUE,
        override.aes = list(alpha = 1, size = 2.4)
      )
    )

  attr(plot, "pca_variance") <- variance
  plot
}

plot_protocol_comparison <- function(comparison) {
  required <- c(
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

  if (!is.data.frame(comparison) || !nrow(comparison) ||
      !all(required %in% names(comparison))) {
    stop("Protocol comparison is missing required columns.", call. = FALSE)
  }
  if (anyDuplicated(comparison$model_id) || anyDuplicated(comparison$model_label)) {
    stop("Protocol comparison must contain one row per model.", call. = FALSE)
  }
  if (length(unique(comparison$baseline_run_id)) != 1L ||
      length(unique(comparison$subjectwise_run_id)) != 1L ||
      length(unique(comparison$data_sha256)) != 1L) {
    stop("Protocol comparison must identify one compatible run pair.", call. = FALSE)
  }

  numeric_columns <- c(
    "baseline_test_accuracy",
    "subjectwise_test_accuracy",
    "accuracy_delta_pp",
    "baseline_test_macro_f1",
    "subjectwise_test_macro_f1",
    "macro_f1_delta_pp"
  )
  valid_numeric <- vapply(
    comparison[numeric_columns],
    function(column) is.numeric(column) && !anyNA(column) && all(is.finite(column)),
    logical(1)
  )
  if (!all(valid_numeric)) {
    stop("Protocol comparison scores must be finite numeric values.", call. = FALSE)
  }

  expected_accuracy_delta <- 100 * (
    comparison$subjectwise_test_accuracy - comparison$baseline_test_accuracy
  )
  expected_macro_f1_delta <- 100 * (
    comparison$subjectwise_test_macro_f1 - comparison$baseline_test_macro_f1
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
    stop("Protocol comparison deltas do not match the generated scores.", call. = FALSE)
  }

  plot_data <- rbind(
    data.frame(
      model_label = comparison$model_label,
      metric = "Accuracy",
      delta_pp = comparison$accuracy_delta_pp,
      stringsAsFactors = FALSE
    ),
    data.frame(
      model_label = comparison$model_label,
      metric = "Macro-F1",
      delta_pp = comparison$macro_f1_delta_pp,
      stringsAsFactors = FALSE
    )
  )
  ranking <- comparison$model_label[
    order(comparison$accuracy_delta_pp, decreasing = FALSE)
  ]
  plot_data$model_label <- factor(plot_data$model_label, levels = ranking)
  plot_data$direction <- ifelse(plot_data$delta_pp >= 0, "Higher", "Lower")
  plot_data$label_position <- ifelse(
    abs(plot_data$delta_pp) >= 1,
    plot_data$delta_pp / 2,
    plot_data$delta_pp + ifelse(plot_data$delta_pp >= 0, 0.12, -0.12)
  )
  plot_data$label_colour <- ifelse(
    abs(plot_data$delta_pp) >= 1,
    "white",
    "#111827"
  )
  plot_data$label_hjust <- ifelse(
    abs(plot_data$delta_pp) >= 1,
    0.5,
    ifelse(plot_data$delta_pp >= 0, 0, 1)
  )

  ggplot2::ggplot(
    plot_data,
    ggplot2::aes(x = model_label, y = delta_pp, fill = direction)
  ) +
    ggplot2::geom_hline(yintercept = 0, colour = "#6B7280", linewidth = 0.4) +
    ggplot2::geom_col(width = 0.68) +
    ggplot2::geom_text(
      ggplot2::aes(
        y = label_position,
        label = sprintf("%+.2f pp", delta_pp),
        hjust = label_hjust,
        colour = label_colour
      ),
      size = 3
    ) +
    ggplot2::coord_flip(clip = "off") +
    ggplot2::facet_wrap(~metric, ncol = 1L, scales = "free_y") +
    ggplot2::scale_fill_manual(
      values = c("Higher" = "#059669", "Lower" = "#DC2626")
    ) +
    ggplot2::scale_colour_identity() +
    ggplot2::scale_y_continuous(
      expand = ggplot2::expansion(mult = c(0.04, 0.08))
    ) +
    ggplot2::labs(
      title = "Participant-wise change relative to random-row baseline",
      subtitle = "Signed percentage-point difference on each protocol's test set",
      x = NULL,
      y = "Subject-wise minus baseline (percentage points)",
      fill = NULL
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      legend.position = "top",
      panel.grid.major.y = ggplot2::element_blank(),
      plot.title = ggplot2::element_text(face = "bold"),
      plot.margin = ggplot2::margin(5.5, 28, 5.5, 5.5)
    )
}
