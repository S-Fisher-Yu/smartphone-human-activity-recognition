[English](#english) | [中文](#中文)

<a id="english"></a>

# Smartphone Human Activity Recognition

An R-based comparison of five machine-learning models for recognising six daily activities from smartphone sensor data. The project contrasts a sample-level random split with participant-separated evaluation to measure generalisation to people absent from the training data.

### Overview

This project uses the public [UCI Human Activity Recognition Using Smartphones dataset](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones) to classify six daily activities from accelerometer and gyroscope measurements. It compares Naive Bayes, multinomial Logistic Regression, K-Nearest Neighbours, Decision Tree, and Random Forest under two evaluation designs.

The main question is how well each model generalises to participants who do not appear in the training data. The baseline randomly splits sample rows after stratifying by activity, which allows one participant to appear in both training and test data. The stricter design uses the official participant-disjoint test set, groups cross-validation folds by participant, and refits preprocessing within each training fold.

The repository provides a reproducible five-model workflow, tested rules for data separation, traceable outputs, standalone reports, and one command for the complete analysis.

## Key Results

Random Forest performed best on the official participant-disjoint test set, with Accuracy 0.941 and Macro-F1 0.939. Several models scored lower under participant-separated evaluation than under the sample-level random split. Because windows from the same person are correlated, a sample-level split can overstate performance on new participants.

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

This repository reconstructs and extends the methodology of earlier collaborative academic work using public data and reproducible workflows.

## Methodology

### Evaluation protocol

The two designs keep the model families and metrics fixed while changing how data are separated:

| Evaluation component | Sample-level random split | Participant-separated evaluation |
|---|---|---|
| Test split | Activity-stratified 70/30 random split by sample row | Official UCI participant-disjoint train/test split |
| Participant overlap | Allowed and recorded | Must be zero across protected boundaries |
| Cross-validation | Shared stratified 5-fold CV over sample rows | 5-fold CV grouped by participant |
| Feature filtering | Learned from the baseline training partition | Relearned inside each cross-validation training fold |
| Scaling and PCA | Refitted during baseline resampling | Refitted inside each participant-grouped training fold |
| Evaluation target | May include participants already represented in training | Fixed participants absent from training |

Both designs use seed 5003, the same five model families and tuning grids, and Accuracy as the cross-validation selection metric. Final evaluation reports Accuracy, Cohen's Kappa, and Macro-F1. The participant-separated workflow stops with an error if the same participant crosses a protected boundary or if the `subject` identifier enters the model matrix.

### Training and tuning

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

Hyperparameters are selected only from cross-validation Accuracy. The final holdout metrics reported in Key Finding do not influence model selection.

The selected configurations are checked against the complete tuning records for [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) and [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/).

<!-- TUNING_END -->

## Results and Interpretation

### Figures and error analysis

The Random Forest confusion matrix comes from the same participant-separated run as the headline metrics. Most predictions lie on the diagonal. The largest remaining errors occur between related movements and between sitting and standing.

![Random Forest confusion matrix on the official participant-disjoint test set](artifacts/figures/subjectwise_random_forest_confusion.png)

The principal component analysis (PCA) view centres and scales all 561 engineered predictors, then projects all 10,299 windows onto two components. PC1 and PC2 explain 50.7% and 6.2% of predictor variance. The figure shows activity structure and overlap for exploration only; it does not inform model selection or performance estimates.

![PCA projection of all public UCI HAR windows by activity](artifacts/figures/pca_activity_projection.png)

After the validated UCI data are available locally, `Rscript scripts/update_portfolio_figures.R` regenerates both publication figures without retraining the models.

## Use, Reproduce, and Verify

### Repository guide

Start with the reports, then inspect the supporting outputs and source code:

- [Sample-level random-split report](artifacts/reports/baseline.html): executable reconstruction of the five-model reference design.
- [Participant-separated evaluation report](artifacts/reports/subjectwise.html): grouped cross-validation, participant-boundary checks, model results, and error analysis.
- [Evaluation comparison table](artifacts/results/protocol_comparison.csv): model-level differences in Accuracy and Macro-F1.
- [`R/`](R/): data contracts, splitting, preprocessing, model fitting, metrics, validation, reporting, and figure modules.
- [`scripts/`](scripts/): data retrieval, evaluation runners, README generation, figure generation, report rendering, and end-to-end orchestration.
- [`reports/`](reports/): Quarto source files for both analytical reports.
- [`tests/testthat/`](tests/testthat/): tests for split integrity, participant separation, model fitting, outputs, reports, privacy, and orchestration.

Published results are refreshed only after a run produces every expected metric, tuning table, confusion count, boundary audit, figure, and completion record. The English and Chinese results and tuning sections come from the same validated outputs.

### Environment and commands

Prerequisites are R 4.5.1 and Quarto. The committed `renv.lock` records the R package environment. Analysis scripts do not install packages automatically.

From the repository root:

```powershell
Rscript -e "renv::restore()"
Rscript scripts/run_all.R --download-data --render
```

The second command checks dependencies, runs tests, downloads the approximately 58 MB official archive only when validated local data are absent, validates the data, executes both five-model evaluations, refreshes publication outputs, regenerates the bilingual README, renders both reports, and records session information. The complete run took about 90 minutes on the verified workstation; runtime depends on hardware.

Run tests without model retraining:

```powershell
Rscript tests/testthat.R
```

Regenerate only the publication figures after validated local data are available:

```powershell
Rscript scripts/update_portfolio_figures.R
```

See [data/README.md](data/README.md) for the pinned source, validation checks, attribution requirements, and ignored local-data layout.

## Limitations

- Differences between the two designs combine test-set composition with participant separation; they do not isolate a causal effect of participant overlap.
- The official test set contains only nine participants absent from training, so one split does not quantify population-level uncertainty.
- Overlapping windows remain correlated within each participant.
- Results from this controlled smartphone study may not generalise to other devices, carrying positions, populations, or uncontrolled settings.
- Five model families and limited tuning grids do not constitute state-of-the-art optimisation.
- This repository presents offline analysis, not a deployed real-time, clinical, or safety system.

## Further Documentation

The [sample-level random-split report](artifacts/reports/baseline.html) and [participant-separated evaluation report](artifacts/reports/subjectwise.html) document the two executable analyses. The [evaluation comparison table](artifacts/results/protocol_comparison.csv) provides the model-level Accuracy and Macro-F1 differences, while [`tests/testthat/`](tests/testthat/) contains the verification suite.

## Data and Licensing

The public dataset contains 10,299 labelled windows, 561 engineered predictors, six activities, and 30 participants. It is provided under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) with [DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K).

The terms in [`LICENSE`](LICENSE) apply only to the original software and documentation in this repository; they do not replace the dataset licence. The repository does not redistribute raw participant data, private historical evidence, local source files, or temporary training outputs.

This portfolio repository reconstructs and extends the methodology of earlier collaborative academic work using public data and reproducible workflows.

---

<a id="中文"></a>

# 智能手机人体活动识别

这是一个使用 R 构建的智能手机活动识别项目，重点比较不同数据划分方式对模型评估可信度的影响。项目根据加速度计和陀螺仪数据识别六类日常活动，并评估五种机器学习模型对训练阶段未见参与者的泛化能力。

### 导航

- [项目概述](#项目概述)
- [核心发现](#核心发现)
- [可视化证据](#可视化证据)
- [评估设计](#评估设计)
- [模型训练与超参数调优](#模型训练与超参数调优)
- [项目结构](#项目结构)
- [复现方法](#复现方法)
- [局限性](#局限性)
- [数据与许可](#数据与许可)
- [项目背景](#项目背景)

### 概述

本项目使用公开的 [UCI Human Activity Recognition Using Smartphones 数据集](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones)，根据手机加速度计和陀螺仪测量数据识别六类日常活动。项目在两种评估方案下比较 Naive Bayes、multinomial Logistic Regression、K-Nearest Neighbours、Decision Tree 和 Random Forest。

核心问题是模型能否推广到训练数据中完全没有出现过的参与者。基线方案按活动类别分层后随机划分样本行，因此同一参与者可能同时出现在训练集和测试集中。更严格的参与者隔离方案使用官方参与者互斥测试集，按参与者构建交叉验证折，并在每个训练折内重新拟合预处理步骤。

仓库提供一套可复现的五模型分析流程，包括经过测试的数据隔离规则、可核对的结果文件、独立分析报告，以及一条端到端运行命令。

## 核心成果

Random Forest 在官方参与者互斥测试集上表现最佳，Accuracy 为 0.941，Macro-F1 为 0.939。多种模型在参与者隔离评估中的得分低于按样本随机划分的结果。同一参与者产生的传感器窗口彼此相关，因此按样本划分可能高估模型对新参与者的泛化能力。

<!-- RESULTS_ZH_START -->

| 模型 | 按样本划分 Accuracy | 参与者隔离 Accuracy | Accuracy 差值（百分点） | 按样本划分 Macro-F1 | 参与者隔离 Macro-F1 | Macro-F1 差值（百分点） |
|---|---:|---:|---:|---:|---:|---:|
| Naive Bayes | 0.831 | 0.833 | +0.18 | 0.831 | 0.831 | -0.04 |
| Logistic Regression | 0.966 | 0.919 | -4.74 | 0.967 | 0.917 | -5.06 |
| K-Nearest Neighbours | 0.944 | 0.853 | -9.12 | 0.944 | 0.847 | -9.76 |
| Decision Tree | 0.923 | 0.838 | -8.48 | 0.920 | 0.832 | -8.80 |
| Random Forest | 0.976 | 0.941 | -3.54 | 0.976 | 0.939 | -3.69 |

**参与者隔离评估结果。** Random Forest 在官方参与者互斥测试集上排名第一（Accuracy 0.941；Macro-F1 0.939）。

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

本作品集仓库基于早期协作完成的学术项目进行重建，并使用公开数据和可复现流程扩展原有评估方法。

## 方法设计

Random Forest 的混淆矩阵与核心指标来自同一次参与者隔离评估。大多数预测位于对角线，主要错误出现在相近的动作类别之间，以及坐下（sitting）与站立（standing）之间。


主成分分析（PCA）图先对 561 个经特征工程得到的公开预测变量进行中心化和标准化，再将全部 10,299 个窗口投影到两个主成分。PC1 和 PC2 分别解释 50.7% 和 6.2% 的特征方差。该图只用于观察活动类别的结构和重叠，不参与模型选择或性能评估。


本地准备好经过验证的 UCI 数据后，运行 `Rscript scripts/update_portfolio_figures.R` 即可重新生成两张展示图，无需重新训练模型。

### 评估与调优

### 评估方案

两种评估方案使用相同的模型和指标，只改变数据隔离方式：

| 评估环节 | 按样本随机划分 | 参与者隔离评估 |
|---|---|---|
| 测试集划分 | 按活动类别分层后，以 70/30 随机划分样本行 | 使用 UCI 官方的参与者互斥训练集和测试集 |
| 参与者重叠 | 允许存在并记录实际重叠 | 受保护的数据边界之间必须为零 |
| 交叉验证 | 在样本行上进行共享的 5 折分层交叉验证 | 按参与者分组的 5 折交叉验证 |
| 特征筛选 | 根据基线训练集确定 | 在每个交叉验证训练折内重新确定 |
| 标准化与 PCA | 在基线重采样过程中重新拟合 | 在每个参与者分组训练折内重新拟合 |
| 评估对象 | 可能包含训练阶段已经出现的参与者 | 固定的一组训练阶段未见参与者 |

两种方案都使用随机种子 5003、相同的五种模型和调参网格，并以 Accuracy 作为交叉验证选择指标。最终测试同时报告 Accuracy、Cohen's Kappa 和 Macro-F1。如果同一参与者跨越受保护的数据边界，或者 `subject` 标识进入模型矩阵，参与者隔离流程会立即报错并停止。

### 训练与调优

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

超参数只依据交叉验证 Accuracy 选择，核心发现中报告的最终测试集指标不参与模型选择。

所选配置已与完整调参记录 [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) 和 [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/) 逐项核对。

<!-- TUNING_ZH_END -->

## 结果与解读

### 图表与误差分析

![Random Forest 在官方参与者互斥测试集上的混淆矩阵](artifacts/figures/subjectwise_random_forest_confusion.png)

![按活动着色的公开 UCI HAR 窗口 PCA 投影](artifacts/figures/pca_activity_projection.png)

## 使用、复现与验证

建议先阅读报告，再查看对应的结果文件和源代码：

- [按样本随机划分报告](artifacts/reports/baseline.html)：五模型参考方案的可执行重建。
- [参与者隔离评估报告](artifacts/reports/subjectwise.html)：包含分组交叉验证、参与者边界检查、模型结果和错误分析。
- [评估方案比较表](artifacts/results/protocol_comparison.csv)：记录各模型 Accuracy 和 Macro-F1 的差异。
- [`R/`](R/)：数据约定、数据划分、预处理、模型拟合、指标计算、验证、报告和图表模块。
- [`scripts/`](scripts/)：数据获取、评估流程运行、README 生成、图表生成、报告渲染和端到端编排。
- [`reports/`](reports/)：两份分析报告的 Quarto 源文件。
- [`tests/testthat/`](tests/testthat/)：覆盖数据划分完整性、参与者隔离、模型拟合、结果文件、报告、隐私和流程编排的测试。

只有当一次运行生成全部预期指标、调参表、混淆计数、边界检查记录、图表和完成状态清单后，README 中的发布结果才会更新。中英文结果与调参章节来自同一批经过验证的输出文件。

### 环境与命令

### 仓库导览

环境要求为 R 4.5.1 和 Quarto。仓库中的 `renv.lock` 记录 R 包环境；分析脚本不会自动安装包。

在仓库根目录运行：

```powershell
Rscript -e "renv::restore()"
Rscript scripts/run_all.R --download-data --render
```

第二条命令会检查依赖并运行测试。只有缺少有效本地数据时，流程才会下载约 58 MB 的官方压缩包；随后执行数据验证、两套五模型评估、发布结果更新、双语 README 生成、报告渲染和会话信息记录。在经过验证的工作站上，完整流程约需 90 分钟，实际时间取决于硬件。

不重新训练模型，只运行测试：

```powershell
Rscript tests/testthat.R
```

准备好经过验证的本地数据后，只重新生成展示图：

```powershell
Rscript scripts/update_portfolio_figures.R
```

[data/README.md](data/README.md)记录固定的数据来源、验证规则、署名要求和不会纳入版本控制的本地数据目录结构。

### 运行命令

## 局限性

- 两种评估方案的差值同时受到测试集组成和参与者隔离方式的影响，不能将其单独解释为参与者重叠造成的因果效应。
- 官方测试集只包含九名训练阶段未见参与者，单次划分无法量化总体层面的不确定性。
- 重叠窗口在同一参与者内部仍具有相关性。
- 受控环境中的智能手机实验未必能推广到其他设备、携带位置、人群或非受控场景。
- 本项目只比较五种模型和有限的调参网格，不代表已经达到当前最优性能。
- 本项目进行离线分析，不是已部署的实时系统、临床系统或安全系统。

## 扩展文档

[按样本随机划分报告](artifacts/reports/baseline.html)和[参与者隔离评估报告](artifacts/reports/subjectwise.html)记录两份可执行分析。[评估方案比较表](artifacts/results/protocol_comparison.csv)提供各模型 Accuracy 与 Macro-F1 差异，[`tests/testthat/`](tests/testthat/)包含验证测试套件。

## 数据与许可

公开数据集包含 10,299 个带标签窗口、561 个工程特征、六类活动和 30 名参与者。数据采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，DOI 为 [10.24432/C54S4K](https://doi.org/10.24432/C54S4K)。

[`LICENSE`](LICENSE) 中的条款只适用于本仓库的原创软件和文档，不能替代数据集许可。本仓库不会重新分发原始参与者数据、仅供本地核验的历史资料、本地源文件或临时训练输出。

本作品集仓库基于早期协作完成的学术项目进行重建，并使用公开数据和可复现流程扩展原有评估方法。
