[English](#english) | [中文](#中文)

<a id="english"></a>

# Smartphone Human Activity Recognition

This project classifies six daily activities from smartphone accelerometer and gyroscope features and asks whether model performance remains reliable when evaluation participants are absent from training. It compares five implemented model families under a sample-level random split and a participant-separated protocol, then provides traceable metrics, tuning records, figures, and reproducible reports from the public UCI HAR dataset.

## Key Results

<!-- RESULTS_START -->

| Model | Sample-level Accuracy | Participant-separated Accuracy | Accuracy difference (pp) | Sample-level Macro-F1 | Participant-separated Macro-F1 | Macro-F1 difference (pp) |
|---|---:|---:|---:|---:|---:|---:|
| Naive Bayes | 0.831 | 0.833 | +0.18 | 0.831 | 0.831 | -0.04 |
| Logistic Regression | 0.966 | 0.919 | -4.74 | 0.967 | 0.917 | -5.06 |
| K-Nearest Neighbours | 0.944 | 0.853 | -9.12 | 0.944 | 0.847 | -9.76 |
| Decision Tree | 0.923 | 0.838 | -8.48 | 0.920 | 0.832 | -8.80 |
| Random Forest | 0.976 | 0.941 | -3.54 | 0.976 | 0.939 | -3.69 |

**Best participant-separated result.** Random Forest ranked first on the official participant-disjoint test set (Accuracy 0.941; Macro-F1 0.939).

**Largest observed Accuracy difference.** The difference for K-Nearest Neighbours was -9.12 percentage points relative to the sample-level random split.

These values come from completed runs `baseline-20260807T223636Z-2045e435-5003` and `subjectwise-20260807T224705Z-2045e435-5003`; UCI archive SHA-256 `2045e435c955214b38145fb5fa00776c72814f01b203fec405152dac7d5bfeb0`.

The two evaluation designs use different test samples. These differences therefore do not isolate the causal effect of participant overlap; they also reflect test-set composition and difficulty.

<!-- RESULTS_END -->

![Metric differences between participant-separated evaluation and the sample-level random split](artifacts/figures/protocol_comparison.png)

## Contents

- [Project Scope and Data](#project-scope-and-data)
- [Methodology](#methodology)
- [Results and Interpretation](#results-and-interpretation)
- [Use, Reproduce, and Verify](#use-reproduce-and-verify)
- [Limitations](#limitations)
- [Further Documentation](#further-documentation)
- [Data and Licensing](#data-and-licensing)

## Project Scope and Data

### Research Question and Objective

The research question is whether performance measured with a conventional sample-level split remains reliable when the model is evaluated on participants absent from training. The objective is to compare five implemented model families under a sample-level random split and participant-separated evaluation, while keeping the model registry, metrics, and tuning process traceable. This repository provides a reproducible comparison built from public data, tested workflows, and traceable artifacts.

### Dataset and Prediction Task

The public [UCI Human Activity Recognition Using Smartphones dataset](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones) contains 10,299 labelled windows from 30 participants, represented by 561 engineered accelerometer and gyroscope features. The multiclass prediction task recognises six daily activities: walking, walking upstairs, walking downstairs, sitting, standing, and laying. The two evaluation protocols use different test samples, so their metric differences cannot estimate a causal effect of participant overlap or data leakage.

## Methodology

### Preprocessing and Feature Boundaries

The workflow excludes the `subject` identifier from the model matrix and treats the 561 engineered sensor features as predictors. Feature filtering, centring, scaling, and principal component analysis (PCA), when configured in a model pipeline, are learned only from the relevant training partition or resampling fold and then applied to its assessment data. This preserves the participant boundary and prevents test information from entering fitted preprocessing steps.

### Why These Five Models

| Model | Role in the comparison |
| --- | --- |
| Naive Bayes | A probabilistic baseline with strong conditional-independence assumptions. |
| Logistic Regression | A regularised linear multiclass boundary; its registered pipeline applies PCA within resampling. |
| K-Nearest Neighbours | A distance-based non-parametric model that tests local structure and sensitivity to scaling. |
| Decision Tree | A single nonlinear and interpretable partitioning baseline. |
| Random Forest | A tree ensemble that tests whether aggregation improves robustness over one tree. |

### Evaluation Protocols

| Evaluation component | Sample-level random split | Participant-separated evaluation |
|---|---|---|
| Test split | Activity-stratified 70/30 random split by sample row | Official UCI participant-disjoint train/test split |
| Participant overlap | Allowed and recorded | Must be zero across protected boundaries |
| Cross-validation | The same activity-stratified 5-fold split for all models | 5-fold CV grouped by participant |
| Feature filtering | Learned from the baseline training partition | Relearned inside each cross-validation training fold |
| Scaling and PCA | Refitted during baseline resampling | Refitted inside each participant-grouped training fold |
| Evaluation target | May include participants already represented in training | Fixed participants absent from training |

Both designs use seed 5003, the same five model families and tuning grids, and Accuracy as the cross-validation selection metric. Final evaluation reports Accuracy, Cohen's Kappa, and Macro-F1. The participant-separated workflow stops with an error if the same participant crosses a protected boundary or if the `subject` identifier enters the model matrix.

### Training and Hyperparameter Tuning

Each model uses the tested `caret::train()` engine and its registered hyperparameter grid. The final test set is never used to choose hyperparameters: selection uses cross-validation Accuracy within the training partition, and the chosen configuration is then refitted before final evaluation.

<!-- TUNING_START -->

The five models use the same tested `caret::train()` engine, and each model has its own registered hyperparameter grid. Both evaluation designs test identical model configurations; only the data split and preprocessing boundaries differ.

| Model | Registered hyperparameter grid | Configurations |
|---|---|---:|
| Naive Bayes | laplace: 0; usekernel: TRUE, FALSE; adjust: 0.5, 1.0, 2.0 | 6 |
| Logistic Regression | decay: 0.000, 0.001, 0.010, 0.100, 0.500 | 5 |
| K-Nearest Neighbours | k: 3, 5, 7, 9, 11, 15, 21 | 7 |
| Decision Tree | cp: 0.0005, 0.0010, 0.0020, 0.0050, 0.0100, 0.0200, 0.0500 | 7 |
| Random Forest | mtry: 8, 15, 25 | 3 |

The registry defines **28 configurations per evaluation design**. With 5-fold cross-validation, the workflow evaluates **140 model-fold combinations per design** before refitting the five selected models on the complete training partition.

| Model | Sample-level split: selected parameters | Sample-level CV Accuracy | Participant-separated: selected parameters | Participant-separated CV Accuracy |
|---|---|---:|---|---:|
| Naive Bayes | adjust=1;laplace=0;usekernel=TRUE | 0.824 | adjust=2;laplace=0;usekernel=TRUE | 0.771 |
| Logistic Regression | decay=0.5 | 0.962 | decay=0.5 | 0.924 |
| K-Nearest Neighbours | k=7 | 0.932 | k=21 | 0.855 |
| Decision Tree | cp=0.0005 | 0.918 | cp=0.0005 | 0.866 |
| Random Forest | mtry=25 | 0.971 | mtry=15 | 0.914 |

Hyperparameters are selected only from cross-validation Accuracy. The final holdout metrics reported in Key Results do not influence model selection.

The selected configurations are checked against the complete tuning records for [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) and [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/).

<!-- TUNING_END -->

## Results and Interpretation

### Protocol and Model Comparison

The generated table and protocol-comparison figure in [Key Results](#key-results) show the five-model outcomes without repeating the quantitative evidence here. Participant-separated evaluation targets generalisation to people absent from training, whereas a sample-level random split can place correlated windows from the same participant on both sides of the split. Because their test samples differ, the observed gaps remain descriptive rather than a causal estimate of participant overlap.

For audit detail, inspect the completed [baseline tuning records](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/), [participant-separated tuning records](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/), [sample-level report](artifacts/reports/baseline.html), and [participant-separated report](artifacts/reports/subjectwise.html).

### Confusion Matrix and Class-Level Errors

The Random Forest confusion matrix comes from the same participant-separated run as the headline metrics. Most predictions lie on the diagonal. The largest remaining errors occur between related movements and between sitting and standing.

![Random Forest confusion matrix on the official participant-disjoint test set](artifacts/figures/subjectwise_random_forest_confusion.png)

### PCA as Exploratory Evidence

The principal component analysis (PCA) view centres and scales all 561 engineered predictors, then projects all 10,299 windows onto two components. PC1 and PC2 explain 50.7% and 6.2% of predictor variance. The figure shows activity structure and overlap for exploration only; it does not inform model selection or performance estimates.

![PCA projection of all public UCI HAR windows by activity](artifacts/figures/pca_activity_projection.png)

## Use, Reproduce, and Verify

### Choose a Reproduction Path

Use this table to choose the smallest path that answers the question. To inspect recorded findings without rerunning anything, start in [Results and Interpretation](#results-and-interpretation), which links the two completed HTML reports directly.

| Path | What it does | Training cost |
| --- | --- | --- |
| Review repository evidence | Opens the recorded CSV, PNG, and HTML outputs from [Results and Interpretation](#results-and-interpretation). | None |
| Run fast checks | Restores packages if needed and runs tests. It does not start the high-cost five-model experiment entry points or update recorded artifacts, but it does run lightweight KNN fits on synthetic test data. | Low |
| Reproduce the core experiments | Runs both evaluation protocols, refreshes figures, and renders reports. | High |
| Run the complete workflow | Runs the complete core analysis workflow; refresh stable README figures separately afterwards. | About 90 minutes on the verified workstation; hardware dependent |

### Environment and Repository Map

Prerequisites are R 4.5.1 and Quarto. The repository's `renv.lock` records the R package environment, and no analysis script installs a missing package automatically. The approximately 58 MB UCI archive and the approximately 90-minute full-run duration are observed values from the verified workstation, not guarantees for another machine or network.

| Path | Purpose |
| --- | --- |
| `R/` | Tested data, split, preprocessing, model, metric, reporting, and artifact logic. |
| `scripts/` | Download, experiment, figure, README, report, and orchestration entry points. |
| `reports/` | Quarto sources for the two analytical reports. |
| `artifacts/results/` | Stable metrics and protocol comparison tables. |
| `artifacts/figures/` | Stable figures referenced by the README. |
| `artifacts/runs/` | Run-specific tuning, confusion, diagnostics, and manifests. |
| `tests/testthat/` | Split-integrity, model, output, privacy, and orchestration tests. |

### Run Fast Checks

From the repository root:

```powershell
Rscript -e "renv::restore()"
```

`renv::restore()` restores the package library recorded by `renv.lock`; it does not train a model or create a result artifact. It is normally a one-off or environment-repair step; its cost depends on which packages are already cached.

Then run the fast tests. They do not start the high-cost five-model experiment entry points or update recorded artifacts, but they do perform lightweight KNN fits on synthetic test data:

```powershell
Rscript tests/testthat.R
```

This invokes the project test runner. It does not start the high-cost five-model experiment entry points or regenerate recorded metrics, figures, reports, or run artifacts. It does perform lightweight KNN fits on synthetic test data. A passing test summary verifies contracts for splits, models, outputs, privacy, and orchestration; it is not evidence that a fresh experiment has been run.

### Reproduce the Core Experiments

With validated local data available, run the sample-level protocol first:

```powershell
Rscript scripts/run_baseline.R --models=all
```

This entry point fits and tunes all five registered models using the sample-level random-split protocol, so it is a high-cost training step. On success it writes `artifacts/results/baseline_metrics.csv`, `artifacts/manifests/baseline_run_manifest.csv`, and a run-specific directory under `artifacts/runs/`. These outputs provide evidence for the sample-level metrics and tuning audit.

Then run the participant-separated protocol:

```powershell
Rscript scripts/run_subjectwise.R --models=all
```

This is the second high-cost training step. It fits the same five model families while preserving participant separation, then writes `artifacts/results/subjectwise_metrics.csv`, refreshes `artifacts/results/protocol_comparison.csv` and `artifacts/figures/protocol_comparison.png`, and records its tuning, confusion, diagnostics, and manifest files under `artifacts/runs/`. These outputs support the participant-separated results and the descriptive protocol comparison in [Results and Interpretation](#results-and-interpretation).

After the participant-separated run has completed, refresh the stable README figures:

```powershell
Rscript scripts/update_portfolio_figures.R
```

This script does not fit models. It validates local data and the completed participant-separated manifest, then refreshes the stable PCA and Random Forest confusion figures. The PCA figure is exploratory only; the confusion matrix shows the class-level errors described in [Results and Interpretation](#results-and-interpretation).

Finally render the two analytical reports:

```powershell
Rscript scripts/render_reports.R --report=all
```

This Quarto entry point does not fit models. It renders the two completed HTML reports linked directly from [Results and Interpretation](#results-and-interpretation).

### Run the Complete Workflow

```powershell
Rscript scripts/run_all.R --download-data --render
```

This high-cost orchestration command checks dependencies, runs tests, downloads the public data only when it is absent, validates the data, runs both model protocols, validates their stable artifacts, renders reports, regenerates the bilingual README, and records session information in its fixed order. It does not install missing packages automatically. `--download-data` permits retrieval of the approximately 58 MB official archive; `--render` requests the report-rendering stage. Its verified-workstation runtime was about 90 minutes and remains hardware- and network-dependent. Run `scripts/update_portfolio_figures.R` afterwards when the stable PCA and copied confusion figures also need to be refreshed.

### Verify Outputs Against Conclusions

Successful reproduction should leave two protocol metric CSVs, tuning CSVs, three publication figures, and two HTML reports. Check the following locations, then interpret them through [Results and Interpretation](#results-and-interpretation):

| Evidence location | What a successful run establishes | Conclusion it supports |
| --- | --- | --- |
| `artifacts/results/baseline_metrics.csv` | Metrics for the completed sample-level protocol. | Sample-level Accuracy and Macro-F1 rows. |
| `artifacts/results/subjectwise_metrics.csv` | Metrics for the completed participant-separated protocol. | Generalisation to official unseen participants. |
| `artifacts/results/protocol_comparison.csv` | Row-aligned differences between the two protocol metric tables. | Differences are descriptive, not a causal estimate of overlap. |
| [Split audit](artifacts/manifests/split_audit.csv) | Participant membership and overlap checks for the protected train, validation, and test boundaries. | The participant-separated protocol preserves the intended split integrity. |
| [Feature audit](artifacts/manifests/feature_audit.csv) | Protocol-level predictor counts and checks that `subject` is excluded. | Model inputs contain only validated sensor features. |
| [Fold-level feature audit](artifacts/manifests/feature_audit_folds.csv) | Per-fold feature-selection and preprocessing boundary checks. | Feature decisions are learned within the appropriate training folds. |
| `artifacts/runs/<run-id>/tuning/*.csv` | Complete candidate-grid scores and selected configurations. | Hyperparameters came from training-partition cross-validation. |
| [Baseline diagnostics](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/diagnostics/) | Class-balance and fold-audit outputs for the completed sample-level run. | The baseline split and resampling structure are inspectable. |
| [Participant-separated diagnostics](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/diagnostics/) | Class-balance and grouped fold-audit outputs for the completed participant-separated run. | Participant-grouped resampling is inspectable at run level. |
| `artifacts/figures/protocol_comparison.png` | Rendered protocol-comparison figure. | Visual summary of the metric differences. |
| Participant-separated Random Forest confusion figure | Confusion matrix copied from the completed participant-separated run. | Evidence for the interpretation of Random Forest class-level errors. |
| PCA activity-projection figure | PCA projection of all public windows. | Exploratory activity structure only, not model selection. |
| Completed baseline HTML report | Rendered analysis for the sample-level protocol. | Traceable detail behind its metrics and tuning. |
| Completed participant-separated HTML report | Rendered analysis for the participant-separated protocol. | Traceable detail behind its metrics and error analysis. |

See [`data/README.md`](data/README.md) for the pinned source, validation checks, attribution requirements, and ignored local-data layout. Published results are refreshed only after a run produces every expected metric, tuning table, confusion count, boundary audit, figure, and completion record. The English and Chinese results and tuning sections come from the same validated outputs.

## Limitations

- Differences between the two designs combine test-set composition with participant separation; they do not isolate a causal effect of participant overlap.
- The official test set contains only nine participants absent from training, so one split does not quantify population-level uncertainty.
- Overlapping windows remain correlated within each participant.
- Results from this controlled smartphone study may not generalise to other devices, carrying positions, populations, or uncontrolled settings.
- Five model families and bounded tuning grids are not a comprehensive search for state-of-the-art performance.
- This repository presents offline analysis, not a deployed real-time, clinical, or safety system.

## Further Documentation

Read [`data/README.md`](data/README.md) before downloading or attributing the UCI data. Read the completed [sample-level report](artifacts/reports/baseline.html) or [participant-separated report](artifacts/reports/subjectwise.html) for the rendered analysis behind each protocol. Use the [protocol comparison CSV](artifacts/results/protocol_comparison.csv) for row-level metric differences, and browse [`artifacts/runs/`](artifacts/runs/) when auditing run-specific tuning, confusion, diagnostics, or manifests.

## Data and Licensing

The public dataset is provided under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) with [DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K). The terms in [`LICENSE`](LICENSE) apply only to the original software and documentation in this repository; they do not replace the dataset licence. The repository does not redistribute raw participant data, ignored local inputs, or temporary training outputs.

---

<a id="中文"></a>

# 智能手机人体活动识别

本项目根据智能手机加速度计和陀螺仪特征识别六类日常活动，并考察模型对训练阶段未见参与者的泛化能力是否仍然可靠。它以按样本随机划分和参与者隔离评估两种方案比较五类已实现模型，并基于公开 UCI HAR 数据集提供可追溯的指标、调优记录、图表和可复现报告。

## 核心成果

<!-- RESULTS_ZH_START -->

| 模型 | 按样本划分 Accuracy | 参与者隔离 Accuracy | Accuracy 差值（百分点） | 按样本划分 Macro-F1 | 参与者隔离 Macro-F1 | Macro-F1 差值（百分点） |
|---|---:|---:|---:|---:|---:|---:|
| Naive Bayes | 0.831 | 0.833 | +0.18 | 0.831 | 0.831 | -0.04 |
| Logistic Regression | 0.966 | 0.919 | -4.74 | 0.967 | 0.917 | -5.06 |
| K-Nearest Neighbours | 0.944 | 0.853 | -9.12 | 0.944 | 0.847 | -9.76 |
| Decision Tree | 0.923 | 0.838 | -8.48 | 0.920 | 0.832 | -8.80 |
| Random Forest | 0.976 | 0.941 | -3.54 | 0.976 | 0.939 | -3.69 |

**最佳参与者隔离结果。** Random Forest 在官方参与者互斥测试集上排名第一（Accuracy 0.941；Macro-F1 0.939）。

**最大的 Accuracy 差值。** 以按样本随机划分为参照，K-Nearest Neighbours 的 Accuracy 差值为 -9.12 个百分点。

这些数值来自已完成的运行 `baseline-20260807T223636Z-2045e435-5003` 和 `subjectwise-20260807T224705Z-2045e435-5003`；UCI 数据归档 SHA-256 为 `2045e435c955214b38145fb5fa00776c72814f01b203fec405152dac7d5bfeb0`。

两种评估方案使用不同的测试样本，因此这些差值不能单独解释为参与者重叠造成的因果影响；测试集组成和任务难度也会影响差值。

<!-- RESULTS_ZH_END -->

![参与者隔离评估与按样本随机划分之间的指标差异](artifacts/figures/protocol_comparison.png)

## 目录

- [项目范围与数据](#项目范围与数据)
- [方法设计](#方法设计)
- [结果与解读](#结果与解读)
- [使用、复现与验证](#使用复现与验证)
- [局限性](#局限性)
- [扩展文档](#扩展文档)
- [数据与许可](#数据与许可)

## 项目范围与数据

### 研究问题与目标

研究问题是：按常规划分得到的活动识别性能，能否泛化到训练阶段未见的参与者。项目目标是在保持模型注册表、指标和调优过程可追溯的前提下，以按样本随机划分和参与者隔离评估比较五类已实现模型。本仓库以公开数据、经过测试的流程和可追溯产物提供可复现比较。

### 数据集与预测任务

公开的 [UCI Human Activity Recognition Using Smartphones 数据集](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones)包含来自 30 名参与者的 10,299 个带标签窗口，每个窗口有 561 个由加速度计和陀螺仪生成的工程特征。多分类预测任务识别 walking、walking upstairs、walking downstairs、sitting、standing 和 laying 六类日常活动。两种评估方案的测试样本不同，因此指标差异不能估计参与者重叠或数据泄漏的因果影响。

## 方法设计

### 预处理与特征边界

流程将 `subject` 标识排除在模型矩阵之外，并以 561 个工程传感器特征作为预测变量。特征筛选、中心化、标准化，以及模型管线中配置的主成分分析（PCA），都只在相应训练划分或重采样训练折中学习，再应用到对应评估数据。这一边界设置避免测试信息进入已拟合的预处理步骤，并保持参与者隔离。

### 为什么比较这五种模型

| 模型 | 在比较中的作用 |
| --- | --- |
| Naive Bayes | 具有较强条件独立性假设的概率基线，用于提供简单的比较参照。 |
| Logistic Regression | 带正则化的线性多分类边界；其已注册管线在重采样内部应用 PCA。 |
| K-Nearest Neighbours | 基于距离的非参数模型，用于检验局部结构及其对特征缩放的敏感性。 |
| Decision Tree | 单棵非线性且可解释的划分树，作为树模型的基线。 |
| Random Forest | 树集成模型，用于检验聚合能否比单棵树提高稳健性。 |

### 评估方案

| 评估环节 | 按样本随机划分 | 参与者隔离评估 |
|---|---|---|
| 测试集划分 | 按活动类别分层后，以 70/30 随机划分样本行 | 使用 UCI 官方的参与者互斥训练集和测试集 |
| 参与者重叠 | 允许存在并记录实际重叠 | 受保护的数据边界之间必须为零 |
| 交叉验证 | 所有模型使用同一组按活动类别分层的 5 折划分 | 按参与者分组的 5 折交叉验证 |
| 特征筛选 | 根据基线训练集确定 | 在每个交叉验证训练折内重新确定 |
| 标准化与 PCA | 在基线重采样过程中重新拟合 | 在每个参与者分组训练折内重新拟合 |
| 评估对象 | 可能包含训练阶段已经出现的参与者 | 固定的一组训练阶段未见参与者 |

两种方案都使用随机种子 5003、相同的五种模型和调参网格，并以 Accuracy 作为交叉验证选择指标。最终测试同时报告 Accuracy、Cohen's Kappa 和 Macro-F1。如果同一参与者跨越受保护的数据边界，或者 `subject` 标识进入模型矩阵，参与者隔离流程会立即报错并停止。

### 训练与超参数调优

每个模型都使用经过测试的 `caret::train()` 流程及其已注册超参数网格。最终测试集不参与超参数选择：只在训练划分内部以交叉验证 Accuracy 选择配置，随后重新拟合所选配置，再进行最终评估。

<!-- TUNING_ZH_START -->

五种模型使用同一个经过测试的 `caret::train()` 训练流程，每种模型都有独立的超参数网格。两种评估方案测试完全相同的模型配置，区别只在于数据划分和预处理边界。

| 模型 | 已注册的超参数网格 | 配置数 |
|---|---|---:|
| Naive Bayes | laplace: 0; usekernel: TRUE, FALSE; adjust: 0.5, 1.0, 2.0 | 6 |
| Logistic Regression | decay: 0.000, 0.001, 0.010, 0.100, 0.500 | 5 |
| K-Nearest Neighbours | k: 3, 5, 7, 9, 11, 15, 21 | 7 |
| Decision Tree | cp: 0.0005, 0.0010, 0.0020, 0.0050, 0.0100, 0.0200, 0.0500 | 7 |
| Random Forest | mtry: 8, 15, 25 | 3 |

每种评估方案包含 **28 组候选配置**。采用 5 折交叉验证后，每种方案需要评估 **140 个“模型配置 × 验证折”组合**，再用完整训练集重新拟合选出的五种模型。

| 模型 | 按样本随机划分：所选参数 | 按样本划分 CV Accuracy | 参与者隔离：所选参数 | 参与者隔离 CV Accuracy |
|---|---|---:|---|---:|
| Naive Bayes | adjust=1;laplace=0;usekernel=TRUE | 0.824 | adjust=2;laplace=0;usekernel=TRUE | 0.771 |
| Logistic Regression | decay=0.5 | 0.962 | decay=0.5 | 0.924 |
| K-Nearest Neighbours | k=7 | 0.932 | k=21 | 0.855 |
| Decision Tree | cp=0.0005 | 0.918 | cp=0.0005 | 0.866 |
| Random Forest | mtry=25 | 0.971 | mtry=15 | 0.914 |

超参数只依据交叉验证 Accuracy 选择，核心成果中报告的最终测试集指标不参与模型选择。

所选配置已与完整调参记录 [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) 和 [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/) 逐项核对。

<!-- TUNING_ZH_END -->

## 结果与解读

### 方案与模型比较

[核心成果](#核心成果)中的生成表格和方案比较图展示了五类模型的量化结果，此处不重复表格或图片。参与者隔离评估考察模型泛化到训练阶段未见参与者的能力；按样本随机划分可能让同一参与者产生的相关窗口同时位于训练集和测试集。由于两种方案使用不同的测试样本，观察到的差异只能作描述性解释，不能视为参与者重叠的因果估计。

如需审计细节，可查看已完成的[按样本随机划分调优记录](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/)、[参与者隔离调优记录](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/)、[按样本随机划分报告](artifacts/reports/baseline.html)和[参与者隔离报告](artifacts/reports/subjectwise.html)。

### 混淆矩阵与类别层面错误

Random Forest 的混淆矩阵与核心指标来自同一次参与者隔离评估。大多数预测位于对角线，主要错误出现在相近的动作类别之间，以及坐下（sitting）与站立（standing）之间。

![Random Forest 在官方参与者互斥测试集上的混淆矩阵](artifacts/figures/subjectwise_random_forest_confusion.png)

### PCA 的探索性证据

主成分分析（PCA）图先对 561 个工程预测变量进行中心化和标准化，再将全部 10,299 个窗口投影到两个主成分。PC1 和 PC2 分别解释 50.7% 和 6.2% 的预测变量方差。该图只用于探索活动类别的结构和重叠，不参与模型选择或性能估计。

![按活动类别展示的全部公开 UCI HAR 窗口 PCA 投影](artifacts/figures/pca_activity_projection.png)

## 使用、复现与验证

### 选择复现路径

请按问题选择成本最低的路径。若只需检查仓库中已有的结论而不重新运行，请从[结果与解读](#结果与解读)开始；其中直接链接了两份已完成的 HTML 报告。

| 路径 | 作用 | 训练成本 |
| --- | --- | --- |
| 查看仓库证据 | 从[结果与解读](#结果与解读)打开仓库中记录的 CSV、PNG 和 HTML 输出。 | 无 |
| 运行快速检查 | 需要时恢复 R 包并运行测试。它不会启动需要训练全部五种模型的高成本实验流程，也不会更新仓库产物；但会对合成测试数据执行轻量 KNN 拟合。 | 低 |
| 复现核心实验 | 运行两种评估方案、刷新图表并渲染报告。 | 高 |
| 运行完整流程 | 执行完整核心分析流程；README 中的稳定图表需要随后单独刷新。 | 在已验证工作站上约 90 分钟；取决于硬件 |

### 环境与仓库地图

前提环境为 R 4.5.1 和 Quarto。仓库中的 `renv.lock` 记录 R 包环境，分析脚本不会自动安装缺失依赖。约 58 MB 的 UCI 归档和约 90 分钟的完整运行时间均来自已验证工作站的观测值，不保证适用于其他机器或网络。

| 路径 | 用途 |
| --- | --- |
| `R/` | 经过测试的数据、划分、预处理、模型、指标、报告和产物逻辑。 |
| `scripts/` | 下载、实验、图表、README、报告和编排入口。 |
| `reports/` | 两份分析报告的 Quarto 源文件。 |
| `artifacts/results/` | 稳定指标和方案比较表。 |
| `artifacts/figures/` | README 引用的稳定图表。 |
| `artifacts/runs/` | 每次运行的调优、混淆矩阵、诊断和清单。 |
| `tests/testthat/` | 划分完整性、模型、输出、隐私和编排测试。 |

### 运行快速检查

```powershell
Rscript -e "renv::restore()"
```

`renv::restore()` 会恢复 `renv.lock` 锁定的包库；它不会训练模型，也不产生独立的结果产物。通常只需在首次配置或修复环境时执行，成本取决于本地缓存中已有的包。

随后运行快速测试。它们不会启动需要训练全部五种模型的高成本实验流程，也不会更新仓库产物；但会对合成测试数据执行轻量 KNN 拟合：

```powershell
Rscript tests/testthat.R
```

该命令调用项目测试运行器。它不会启动需要训练全部五种模型的高成本实验流程，也不会重新生成仓库中记录的指标、图表、报告或运行产物；但会对合成测试数据执行轻量 KNN 拟合。通过的测试摘要验证划分、模型、输出、隐私和编排契约；它不表示刚刚完成了一次新实验。

### 复现核心实验

在已具备验证过的本地数据后，先运行按样本的方案：

```powershell
Rscript scripts/run_baseline.R --models=all
```

该入口以按样本随机划分方案拟合并调优五种已注册模型，属于高成本训练步骤。成功后会写入 `artifacts/results/baseline_metrics.csv`、`artifacts/manifests/baseline_run_manifest.csv` 以及 `artifacts/runs/` 下的运行目录。这些输出为按样本指标和调优记录提供证据。

再运行参与者隔离方案：

```powershell
Rscript scripts/run_subjectwise.R --models=all
```

这也是高成本训练步骤。它在保持参与者隔离的情况下拟合相同的五种模型，并写入 `artifacts/results/subjectwise_metrics.csv`、更新 `artifacts/results/protocol_comparison.csv` 和方案比较图，同时在 `artifacts/runs/` 记录调优、混淆矩阵、诊断和清单。这些输出支持[结果与解读](#结果与解读)中的参与者隔离结果和描述性方案比较。

参与者隔离运行完成后，刷新 README 中的稳定图表：

```powershell
Rscript scripts/update_portfolio_figures.R
```

该脚本不拟合模型。它验证本地数据和已完成的参与者隔离清单，再刷新稳定的 PCA 图和 Random Forest 混淆矩阵。PCA 图只提供探索性证据；混淆矩阵展示[结果与解读](#结果与解读)中描述的类别间误判。

最后渲染两份分析报告：

```powershell
Rscript scripts/render_reports.R --report=all
```

该 Quarto 入口不拟合模型。它渲染两份 HTML 分析报告；可从[结果与解读](#结果与解读)直接打开这些报告。

### 运行完整流程

```powershell
Rscript scripts/run_all.R --download-data --render
```

该高成本编排命令按固定顺序检查依赖、运行测试、仅在数据缺失时下载公开数据、验证数据、运行两种模型方案、验证稳定产物、渲染报告、重新生成双语 README，并记录会话信息。它不会自动安装缺失包。`--download-data` 允许获取约 58 MB 的官方归档，`--render` 请求报告渲染阶段。在已验证工作站上约需 90 分钟，但仍取决于硬件和网络。若还需刷新稳定 PCA 图和复制后的混淆矩阵，请随后运行 `scripts/update_portfolio_figures.R`。

### 按结论核验输出

一次成功复现应留下两份方案指标 CSV、调优 CSV、三张发布图和两份 HTML 报告。请检查下列位置，再通过[结果与解读](#结果与解读)解释其含义：

| 证据位置 | 成功运行所证明的内容 | 支持的结论 |
| --- | --- | --- |
| `artifacts/results/baseline_metrics.csv` | 已完成按样本方案的指标。 | 按样本的 Accuracy 和 Macro-F1 行。 |
| `artifacts/results/subjectwise_metrics.csv` | 已完成参与者隔离方案的指标。 | 面向官方未见参与者的泛化。 |
| `artifacts/results/protocol_comparison.csv` | 两份指标表逐行对应的差异。 | 差异具有描述性，而非参与者重叠的因果估计。 |
| [划分审计](artifacts/manifests/split_audit.csv) | 记录受保护训练、验证与测试边界的参与者分配和重叠检查。 | 参与者隔离方案保持预期的划分完整性。 |
| [特征审计](artifacts/manifests/feature_audit.csv) | 记录方案级预测变量数量，并检查 `subject` 已被排除。 | 模型输入只包含经过验证的传感器特征。 |
| [逐折特征审计](artifacts/manifests/feature_audit_folds.csv) | 记录每一折的特征选择和预处理边界检查。 | 特征决策只在相应训练折内学习。 |
| `artifacts/runs/<run-id>/tuning/*.csv` | 完整候选网格分数和所选配置。 | 超参数来自训练划分内的交叉验证。 |
| [按样本运行诊断](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/diagnostics/) | 已完成按样本运行的类别平衡与折审计输出。 | 可审计基线划分与重采样结构。 |
| [参与者隔离运行诊断](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/diagnostics/) | 已完成参与者隔离运行的类别平衡与分组折审计输出。 | 可在运行层面审计按参与者分组的重采样。 |
| 方案比较图 | 渲染后的方案比较图。 | 指标差异的可视化摘要。 |
| 参与者隔离 Random Forest 混淆矩阵 | 从完成的参与者隔离运行复制的混淆矩阵。 | 支持解读 Random Forest 的类别间误判。 |
| PCA 活动投影图 | 所有公开窗口的 PCA 投影。 | 只支持探索性活动结构，不参与模型选择。 |
| 已完成的按样本 HTML 报告 | 按样本方案的渲染分析。 | 可追溯该方案的指标与调参过程。 |
| 已完成的参与者隔离 HTML 报告 | 参与者隔离方案的渲染分析。 | 可追溯该方案的指标与错误分析。 |

参阅 [`data/README.md`](data/README.md) 了解固定数据来源、验证检查、署名要求和被忽略的本地数据目录。只有一次运行产生全部预期指标、调优表、混淆计数、边界审计、图表和完成记录后，README 中的结果才会刷新；英文与中文的结果及调优部分均来自相同的已验证输出。

## 局限性

- 两种方案的差异同时包含测试集组成与参与者隔离的影响，不能分离参与者重叠的因果效应。
- 官方测试集只有 9 名训练阶段未见参与者，因此一次划分不能量化总体层面的不确定性。
- 同一参与者内的重叠窗口仍然相关。
- 受控的智能手机研究结果未必能推广到其他设备、携带位置、人群或非受控环境。
- 五类模型和有限的调优网格并不代表对最先进性能进行了全面搜索。
- 本仓库展示的是离线分析，而非已部署的实时、临床或安全系统。

## 扩展文档

下载或署名 UCI 数据前，请先阅读 [`data/README.md`](data/README.md)。需要查看每种方案背后的渲染分析时，阅读[按样本报告](artifacts/reports/baseline.html)或[参与者隔离报告](artifacts/reports/subjectwise.html)。需要逐行比较指标差异时，查看[方案比较 CSV](artifacts/results/protocol_comparison.csv)；需要审计每次运行的调优、混淆矩阵、诊断或清单时，浏览 [`artifacts/runs/`](artifacts/runs/)。

## 数据与许可

公开数据集采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 许可，并有 [DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K)。[`LICENSE`](LICENSE) 的条款只适用于本仓库中的原创软件和文档，不替代数据集许可。仓库不再分发原始参与者数据、被忽略的本地输入或临时训练输出。
