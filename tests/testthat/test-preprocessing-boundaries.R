test_that("normalisation is estimated without assessment rows", {
  analysis <- data.frame(
    subject = c(1L, 2L),
    x = c(-1, 1),
    Activity = factor(c("A", "B"))
  )
  assessment <- data.frame(
    subject = 3L,
    x = 100,
    Activity = factor("A", levels = c("A", "B"))
  )
  recipe <- build_leakage_recipe("knn", analysis)
  prepped <- recipes::prep(recipe, training = analysis, retain = TRUE)
  baked <- recipes::bake(prepped, new_data = assessment)

  expect_gt(abs(baked$x), 50)
})

test_that("tree preprocessing leaves numeric scale unchanged", {
  analysis <- data.frame(
    subject = c(1L, 2L, 3L, 4L),
    x = c(-2, -1, 1, 2),
    Activity = factor(c("A", "B", "A", "B"))
  )
  assessment <- data.frame(
    subject = 5L,
    x = 100,
    Activity = factor("A", levels = c("A", "B"))
  )
  recipe <- build_leakage_recipe("decision_tree", analysis)
  prepped <- recipes::prep(recipe, training = analysis)
  baked <- recipes::bake(prepped, new_data = assessment)

  expect_identical(baked$x, 100)
})

test_that("fold feature audits prep each analysis fold independently", {
  data <- expand.grid(
    subject = 1:10,
    Activity = c("A", "B", "C"),
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  data$Activity <- factor(data$Activity, levels = c("A", "B", "C"))
  data$x <- seq_len(nrow(data))
  data$x_correlated <- data$x + 1e-8
  data$noise <- rep(c(-1, 0, 1), 10)
  folds <- build_grouped_cv(data, seed = 5003L, k = 5L)
  recipe <- build_leakage_recipe("knn", data)

  audit <- audit_recipe_feature_counts(
    recipe,
    data,
    folds$index,
    folds$index_out
  )

  expect_equal(nrow(audit$per_fold), 5L)
  expect_equal(audit$minimum, min(audit$per_fold$feature_count))
  expect_equal(audit$median, stats::median(audit$per_fold$feature_count))
  expect_equal(audit$maximum, max(audit$per_fold$feature_count))
  expect_gt(audit$minimum, 0L)
})

test_that("unknown model identifiers cannot build recipes", {
  training <- data.frame(
    subject = c(1L, 2L),
    x = c(0, 1),
    Activity = factor(c("A", "B"))
  )

  expect_error(build_leakage_recipe("xgboost", training), "Unknown model")
})
