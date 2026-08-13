[English](#english) | [中文](#中文)

<a id="english"></a>

# Smartphone Human Activity Recognition

An R-based, leakage-aware comparison of five machine-learning models for
classifying six daily activities from smartphone accelerometer and gyroscope
measurements.

## Contents

- [Project Overview](#project-overview)
- [Key Finding](#key-finding)
- [Visual Evidence](#visual-evidence)
- [Evaluation Design](#evaluation-design)
- [Model Training and Hyperparameter Tuning](#model-training-and-hyperparameter-tuning)
- [Project Structure](#project-structure)
- [Reproduction](#reproduction)
- [Limitations](#limitations)
- [Data and Licensing](#data-and-licensing)
- [Project Background](#project-background)

## Project Overview

This project classifies six daily activities using the public
[UCI Human Activity Recognition Using Smartphones dataset](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones).
It compares Naive Bayes, multinomial Logistic Regression, K-Nearest Neighbours,
Decision Tree, and Random Forest across two evaluation protocols.

The central question is whether performance remains strong for people who were
absent from model development. The project therefore reconstructs a random-row
baseline and contrasts it with a stricter workflow that uses the official
participant-disjoint test split, participant-grouped cross-validation, and
fold-contained preprocessing.

The result is a reproducible five-model pipeline with tested data boundaries,
traceable artifacts, standalone reports, and one end-to-end command.

## Key Finding

Random Forest performed best on the official unseen-participant test set, with
Accuracy 0.941 and Macro-F1 0.939. Several models scored materially lower under
the participant-wise protocol than under the random-row baseline, demonstrating
why the evaluation boundary matters when each person contributes many correlated
sensor windows.

<!-- RESULTS_START -->

| Model | Random-row Accuracy | Participant-wise Accuracy | Accuracy delta (pp) | Random-row Macro-F1 | Participant-wise Macro-F1 | Macro-F1 delta (pp) |
|---|---:|---:|---:|---:|---:|---:|
| Naive Bayes | 0.831 | 0.833 | +0.18 | 0.831 | 0.831 | -0.04 |
| Logistic Regression | 0.966 | 0.919 | -4.74 | 0.967 | 0.917 | -5.06 |
| K-Nearest Neighbours | 0.944 | 0.853 | -9.12 | 0.944 | 0.847 | -9.76 |
| Decision Tree | 0.923 | 0.838 | -8.48 | 0.920 | 0.832 | -8.80 |
| Random Forest | 0.976 | 0.941 | -3.54 | 0.976 | 0.939 | -3.69 |

**Participant-wise headline.** Random Forest ranked first on the official unseen-participant test set (Accuracy 0.941; Macro-F1 0.939).

**Largest observed Accuracy change.** K-Nearest Neighbours changed by -9.12 percentage points relative to the random-row baseline.

Generated from completed runs `baseline-20260807T223636Z-2045e435-5003` and `subjectwise-20260807T224705Z-2045e435-5003`; UCI archive SHA-256 `2045e435c955214b38145fb5fa00776c72814f01b203fec405152dac7d5bfeb0`.

The two protocols use different test rows, so these deltas are not a causal estimate of leakage alone. They combine the stricter participant boundary with holdout composition and difficulty.

<!-- RESULTS_END -->

![Participant-wise metric change relative to the random-row baseline](artifacts/figures/protocol_comparison.png)

## Visual Evidence

The participant-wise Random Forest confusion matrix comes from the same
completed run as the headline metrics. Most predictions lie on the diagonal;
the largest remaining errors occur between related movements and between sitting
and standing.

![Random Forest confusion matrix on the official unseen-participant test set](artifacts/figures/subjectwise_random_forest_confusion.png)

The PCA view centres and scales all 561 public engineered predictors and
projects all 10,299 windows onto two components. PC1 and PC2 explain 50.7% and
6.2% of predictor variance. This figure provides exploratory context for
activity structure and overlap; it is not used for model selection or
performance evaluation.

![PCA projection of all public UCI HAR windows by activity](artifacts/figures/pca_activity_projection.png)

Both stable images can be regenerated without model training by running
`Rscript scripts/update_portfolio_figures.R` after validated UCI data are
available locally.

## Evaluation Design

The two protocols hold the model families and metrics constant while changing
the evaluation boundary:

| Boundary | Random-row baseline | Leakage-aware evaluation |
|---|---|---|
| External split | Activity-stratified random 70/30 rows | Official UCI train/test split |
| Participant overlap | Recorded and expected | Must be zero |
| Cross-validation | Shared stratified 5-fold row CV | 5-fold CV grouped by participant |
| Feature filtering | Learned from baseline training rows | Learned inside every analysis fold |
| Scaling and PCA | Fitted through baseline resampling | Fitted inside grouped folds |
| Evaluation target | Familiar and mixed participants | One fixed set of unseen participants |

Both protocols use seed 5003, the same five model families and tuning grids,
Accuracy for cross-validation selection, and Accuracy, Cohen's Kappa, and
Macro-F1 for final evaluation. The leakage-aware pipeline fails if a participant
crosses a protected boundary or if the `subject` identifier reaches a model
matrix.

## Model Training and Hyperparameter Tuning

<!-- TUNING_START -->

The five models share one tested `caret::train()` engine. Each model keeps its own registered hyperparameter grid; both protocols evaluate the same model configurations while enforcing different data and preprocessing boundaries.

| Model | Registered hyperparameter grid | Configurations |
|---|---|---:|
| Naive Bayes | laplace: 0; usekernel: TRUE, FALSE; adjust: 0.5, 1.0, 2.0 | 6 |
| Logistic Regression | decay: 0.000, 0.001, 0.010, 0.100, 0.500 | 5 |
| K-Nearest Neighbours | k: 3, 5, 7, 9, 11, 15, 21 | 7 |
| Decision Tree | cp: 0.0005, 0.0010, 0.0020, 0.0050, 0.0100, 0.0200, 0.0500 | 7 |
| Random Forest | mtry: 8, 15, 25 | 3 |

The registry contains **28 configurations per protocol**. With 5-fold cross-validation, this produces **140 fold fits per protocol** before the five selected models are refitted.

| Model | Random-row selected | Random-row CV Accuracy | Participant-wise selected | Participant-wise CV Accuracy |
|---|---|---:|---|---:|
| Naive Bayes | adjust=1;laplace=0;usekernel=TRUE | 0.824 | adjust=2;laplace=0;usekernel=TRUE | 0.771 |
| Logistic Regression | decay=0.5 | 0.962 | decay=0.5 | 0.924 |
| K-Nearest Neighbours | k=7 | 0.932 | k=21 | 0.855 |
| Decision Tree | cp=0.0005 | 0.918 | cp=0.0005 | 0.866 |
| Random Forest | mtry=25 | 0.971 | mtry=15 | 0.914 |

Hyperparameters are selected using cross-validation Accuracy only. The final holdout metrics in the Key Finding section are not used for tuning.

The selected rows are validated against the complete tuning artifacts for [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) and [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/).

<!-- TUNING_END -->

## Project Structure

Start with the reports, then inspect the generated evidence and source:

- [Random-row baseline report](artifacts/reports/baseline.html) — executable
  reconstruction of the five-model reference protocol.
- [Leakage-aware evaluation report](artifacts/reports/subjectwise.html) — grouped
  cross-validation, participant-boundary audits, model results, and error
  analysis.
- [Protocol comparison table](artifacts/results/protocol_comparison.csv) —
  traceable model-level Accuracy and Macro-F1 differences.
- [`R/`](R/) — data contracts, splitting, preprocessing, model fitting, metrics,
  validation, reporting, and figure modules.
- [`scripts/`](scripts/) — data retrieval, protocol runners, README generation,
  figure generation, report rendering, and full-flow orchestration.
- [`reports/`](reports/) — Quarto sources for both analytical reports.
- [`tests/testthat/`](tests/testthat/) — split-integrity, leakage-boundary,
  fitting, artifact, reporting, privacy, and orchestration tests.

Stable results are refreshed only after a run has produced the complete expected
set of metrics, tuning tables, confusion counts, audits, figures, and a completed
manifest. The English and Chinese result/tuning sections are generated from the
same validated artifacts.

## Reproduction

Prerequisites are R 4.5.1 and Quarto. The committed `renv.lock` records the R
package environment; analysis scripts never install packages automatically.

From the repository root:

```powershell
Rscript -e "renv::restore()"
Rscript scripts/run_all.R --download-data --render
```

The second command runs the complete workflow: dependency checks, tests,
conditional download of the approximately 58 MB official archive, data
validation, both five-model protocols, stable-artifact refresh, bilingual README
generation, report rendering, and session capture. On the verified workstation,
the complete run took about 90 minutes; runtime varies by hardware.

Run tests without model retraining:

```powershell
Rscript tests/testthat.R
```

Regenerate only the stable portfolio figures after validated local data are
available:

```powershell
Rscript scripts/update_portfolio_figures.R
```

See [data/README.md](data/README.md) for the fixed source, validation checks,
attribution, and ignored local-data layout.

## Limitations

- Protocol deltas combine different test composition with a stricter participant
  boundary; they do not isolate a causal leakage effect.
- The official holdout contains only nine unseen participants, so one split does
  not quantify population uncertainty.
- Overlapping windows remain correlated within each participant.
- A scripted smartphone study may not generalise to other devices, placements,
  populations, or uncontrolled settings.
- The five model families and bounded tuning grids do not constitute a claim of
  state-of-the-art optimisation.
- This is an offline analytical project, not a deployed real-time, clinical, or
  safety system.

## Data and Licensing

The public dataset contains 10,299 labelled windows, 561 engineered predictors,
six activities, and 30 participants. It is provided under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) with
[DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K).

The terms in [`LICENSE`](LICENSE) apply only to the original software and
documentation in this repository; they do not replace the dataset licence. Raw
participant data, private historical evidence, local source files, and temporary
training outputs are not redistributed.

## Project Background

This repository is a portfolio-focused reconstruction and methodological
extension of earlier collaborative academic work, rebuilt using public data and
reproducible workflows.

---

<a id="中文"></a>

# 智能手机人体活动识别

这是一个基于 R 的防数据泄漏机器学习项目，使用智能手机加速度计和陀螺仪测量数据，对六类日常活动进行识别，并比较五种模型的表现。

## 目录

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

## 项目概述

本项目使用公开的 [UCI Human Activity Recognition Using Smartphones 数据集](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones)，对六类日常活动进行分类。比较的模型包括 Naive Bayes、multinomial Logistic Regression、K-Nearest Neighbours、Decision Tree 和 Random Forest，并采用两种评估协议。

项目的核心问题是：对于从未参与模型开发的人员，模型是否仍能保持较高表现。为此，项目先重建随机行基线，再与更严格的流程进行比较；严格流程使用官方参与者互斥测试集、按参与者分组的交叉验证，以及完全限制在每个训练折内部的预处理。

最终交付是一套可复现的五模型管道，包括经过测试的数据边界、可追踪产物、独立分析报告和一条端到端运行命令。

## 核心发现

Random Forest 在官方未见参与者测试集上表现最佳，Accuracy 为 0.941，Macro-F1 为 0.939。与随机行基线相比，多种模型在按参与者划分的协议下明显下降，说明当同一参与者贡献大量相关传感器窗口时，评估边界会直接影响结果可信度。

<!-- RESULTS_ZH_START -->

| 模型 | 随机行 Accuracy | 按参与者 Accuracy | Accuracy 差值（百分点） | 随机行 Macro-F1 | 按参与者 Macro-F1 | Macro-F1 差值（百分点） |
|---|---:|---:|---:|---:|---:|---:|
| Naive Bayes | 0.831 | 0.833 | +0.18 | 0.831 | 0.831 | -0.04 |
| Logistic Regression | 0.966 | 0.919 | -4.74 | 0.967 | 0.917 | -5.06 |
| K-Nearest Neighbours | 0.944 | 0.853 | -9.12 | 0.944 | 0.847 | -9.76 |
| Decision Tree | 0.923 | 0.838 | -8.48 | 0.920 | 0.832 | -8.80 |
| Random Forest | 0.976 | 0.941 | -3.54 | 0.976 | 0.939 | -3.69 |

**按参与者划分的核心结果。** Random Forest 在官方未见参与者测试集上排名第一（Accuracy 0.941；Macro-F1 0.939）。

**观察到的最大 Accuracy 变化。** 与随机行基线相比，K-Nearest Neighbours 的 Accuracy 变化为 -9.12 个百分点。

结果生成自已完成的运行 `baseline-20260807T223636Z-2045e435-5003` 和 `subjectwise-20260807T224705Z-2045e435-5003`；UCI 数据归档 SHA-256 为 `2045e435c955214b38145fb5fa00776c72814f01b203fec405152dac7d5bfeb0`。

两种协议使用不同的测试样本，因此这些差值不能单独视为数据泄漏的因果估计；它们同时反映了更严格的参与者边界、留出集组成和任务难度。

<!-- RESULTS_ZH_END -->

![按参与者协议相对随机行基线的指标变化](artifacts/figures/protocol_comparison.png)

## 可视化证据

按参与者协议下的 Random Forest confusion matrix 与核心指标来自同一次完整运行。大多数预测集中在对角线上；主要剩余错误出现在相近的运动类别之间，以及 sitting 与 standing 之间。

![Random Forest 在官方未见参与者测试集上的 confusion matrix](artifacts/figures/subjectwise_random_forest_confusion.png)

PCA 图对 561 个公开工程特征进行中心化与标准化，并将全部 10,299 个窗口投影到两个主成分。PC1 和 PC2 分别解释 50.7% 和 6.2% 的特征方差。该图只用于探索活动结构与重叠，不用于模型选择或性能评估。

![按活动着色的公开 UCI HAR 窗口 PCA 投影](artifacts/figures/pca_activity_projection.png)

在本地具备经过验证的 UCI 数据后，可以运行 `Rscript scripts/update_portfolio_figures.R` 重新生成这两张稳定图片，无需重新训练模型。

## 评估设计

两种协议保持模型族和指标不变，只改变评估边界：

| 边界 | 随机行基线 | 防泄漏评估 |
|---|---|---|
| 外部数据划分 | 按活动分层后随机划分 70/30 行 | 官方 UCI train/test 划分 |
| 参与者重叠 | 记录并允许存在 | 必须为零 |
| 交叉验证 | 共享的 5 折分层行级 CV | 按参与者分组的 5 折 CV |
| 特征筛选 | 从基线训练行学习 | 在每个分析折内部学习 |
| 标准化与 PCA | 通过基线重采样拟合 | 在每个分组折内部拟合 |
| 评估目标 | 熟悉且混合的参与者 | 一组固定的未见参与者 |

两种协议都使用随机种子 5003、相同的五类模型和调参网格，并以 Accuracy 作为交叉验证选择指标；最终评估使用 Accuracy、Cohen's Kappa 和 Macro-F1。如果受保护边界两侧出现同一参与者，或 `subject` 标识进入模型矩阵，防泄漏管道会直接失败。

## 模型训练与超参数调优

<!-- TUNING_ZH_START -->

五个模型共用一个经过测试的 `caret::train()` 引擎。每个模型保留独立注册的超参数网格；两种协议评估相同的模型配置，但采用不同的数据划分与预处理边界。

| 模型 | 已注册的超参数网格 | 配置数 |
|---|---|---:|
| Naive Bayes | laplace: 0; usekernel: TRUE, FALSE; adjust: 0.5, 1.0, 2.0 | 6 |
| Logistic Regression | decay: 0.000, 0.001, 0.010, 0.100, 0.500 | 5 |
| K-Nearest Neighbours | k: 3, 5, 7, 9, 11, 15, 21 | 7 |
| Decision Tree | cp: 0.0005, 0.0010, 0.0020, 0.0050, 0.0100, 0.0200, 0.0500 | 7 |
| Random Forest | mtry: 8, 15, 25 | 3 |

每种协议的注册表共包含 **28 个配置**。配合 5 折交叉验证，在重新拟合五个最终模型之前，每种协议会执行 **140 次折内拟合**。

| 模型 | 随机行协议选择 | 随机行 CV Accuracy | 按参与者协议选择 | 按参与者 CV Accuracy |
|---|---|---:|---|---:|
| Naive Bayes | adjust=1;laplace=0;usekernel=TRUE | 0.824 | adjust=2;laplace=0;usekernel=TRUE | 0.771 |
| Logistic Regression | decay=0.5 | 0.962 | decay=0.5 | 0.924 |
| K-Nearest Neighbours | k=7 | 0.932 | k=21 | 0.855 |
| Decision Tree | cp=0.0005 | 0.918 | cp=0.0005 | 0.866 |
| Random Forest | mtry=25 | 0.971 | mtry=15 | 0.914 |

超参数只依据交叉验证 Accuracy 进行选择；核心发现中的最终留出集指标不参与调参。

所选配置已与完整调参产物 [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) 和 [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/) 逐项核对。

<!-- TUNING_ZH_END -->

## 项目结构

建议先阅读报告，再检查生成证据和源代码：

- [随机行基线报告](artifacts/reports/baseline.html)——五模型参考协议的可执行重建。
- [防泄漏评估报告](artifacts/reports/subjectwise.html)——包含分组交叉验证、参与者边界审计、模型结果和错误分析。
- [协议比较表](artifacts/results/protocol_comparison.csv)——可追踪的模型级 Accuracy 与 Macro-F1 差异。
- [`R/`](R/)——数据约定、数据划分、预处理、模型拟合、指标、验证、报告和图片模块。
- [`scripts/`](scripts/)——数据获取、协议运行、README 生成、图片生成、报告渲染和完整流程编排。
- [`reports/`](reports/)——两份分析报告的 Quarto 源文件。
- [`tests/testthat/`](tests/testthat/)——数据划分完整性、泄漏边界、模型拟合、产物、报告、隐私和流程编排测试。

只有当一次运行生成完整的指标、调参表、混淆计数、审计、图片和完成状态清单后，稳定结果才会更新。中英文结果与调参章节都由同一批经过验证的产物生成。

## 复现方法

环境要求为 R 4.5.1 和 Quarto。仓库中的 `renv.lock` 记录 R 包环境；分析脚本不会自动安装包。

在仓库根目录运行：

```powershell
Rscript -e "renv::restore()"
Rscript scripts/run_all.R --download-data --render
```

第二条命令执行完整流程：依赖检查、测试、仅在缺少有效本地数据时下载约 58 MB 官方压缩包、数据验证、两套五模型协议、稳定产物更新、双语 README 生成、报告渲染和会话信息记录。在已验证工作站上，完整运行约需 90 分钟；实际时间取决于硬件。

不重新训练模型，只运行测试：

```powershell
Rscript tests/testthat.R
```

具备经过验证的本地数据后，只重新生成稳定作品集图片：

```powershell
Rscript scripts/update_portfolio_figures.R
```

[data/README.md](data/README.md)记录固定数据源、验证检查、署名要求和被忽略的本地数据目录结构。

## 局限性

- 协议差值同时包含测试集组成变化与更严格的参与者边界，不能单独解释为数据泄漏的因果影响。
- 官方留出集只包含九名未见参与者，单次划分无法量化总体不确定性。
- 重叠窗口在同一参与者内部仍具有相关性。
- 脚本化智能手机实验未必能够推广到其他设备、佩戴位置、人群或非受控环境。
- 五类模型和有限调参网格不构成最先进优化的声明。
- 本项目是离线分析项目，不是已经部署的实时、临床或安全系统。

## 数据与许可

公开数据集包含 10,299 个带标签窗口、561 个工程特征、六类活动和 30 名参与者。数据采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，DOI 为 [10.24432/C54S4K](https://doi.org/10.24432/C54S4K)。

[`LICENSE`](LICENSE) 中的条款只适用于本仓库的原创软件和文档，不能替代数据集许可。原始参与者数据、私人历史证据、本地源文件和临时训练产物均不会重新分发。

## 项目背景

本仓库是在早期协作型学术项目基础上，以作品集呈现为目标的重新构建与方法扩展，使用公开数据和可复现流程完成。
