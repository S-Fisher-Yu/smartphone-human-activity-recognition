[English](#english) | [中文](#中文)

<a id="english"></a>

# Smartphone Human Activity Recognition

This project classifies six daily activities from smartphone accelerometer and gyroscope features and asks whether model performance remains reliable when evaluation participants are absent from training. It compares five implemented model families under a sample-level random split and a participant-separated protocol, then publishes traceable metrics, tuning records, figures, and reproducible reports from the public UCI HAR dataset.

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

The research question is whether apparent activity-recognition performance remains reliable for participants absent from model training. The objective is to compare five implemented model families under a sample-level random split and participant-separated evaluation, while keeping the model registry, metrics, and tuning process traceable. This portfolio repository reconstructs and extends the methodology of earlier collaborative academic work using public data and reproducible workflows.

### Dataset and Prediction Task

The public [UCI Human Activity Recognition Using Smartphones dataset](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones) contains 10,299 labelled windows from 30 participants, represented by 561 engineered accelerometer and gyroscope features. The multiclass prediction task recognises six daily activities: walking, walking upstairs, walking downstairs, sitting, standing, and laying. The two evaluation protocols use different test samples, so their metric differences cannot estimate a causal effect of participant overlap or data leakage.

## Methodology

### Preprocessing and Feature Boundaries

The workflow excludes the `subject` identifier from the model matrix and treats the 561 engineered sensor features as predictors. Feature filtering, centring, scaling, and any pipeline PCA are learned only from the relevant training partition or resampling fold, then applied to its assessment data. This preserves the participant boundary and prevents test information from entering fitted preprocessing steps.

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
| Cross-validation | Shared stratified 5-fold CV over sample rows | 5-fold CV grouped by participant |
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

Hyperparameters are selected only from cross-validation Accuracy. The final holdout metrics reported in Key Finding do not influence model selection.

The selected configurations are checked against the complete tuning records for [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) and [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/).

<!-- TUNING_END -->

## Results and Interpretation

### Protocol and Model Comparison

The generated table and protocol-comparison figure in [Key Results](#key-results) show the five-model outcomes without repeating the quantitative evidence here. Participant-separated evaluation targets generalisation to people absent from training, whereas a sample-level random split can place correlated windows from the same participant on both sides of the split. Because their test samples differ, the observed gaps remain descriptive rather than a causal estimate of participant overlap.

For audit detail, inspect the completed [baseline tuning records](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) and [participant-separated tuning records](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/). The two HTML reports are linked in [Choose a Reproduction Path](#choose-a-reproduction-path).

### Confusion Matrix and Class-Level Errors

The Random Forest confusion matrix comes from the same participant-separated run as the headline metrics. Most predictions lie on the diagonal. The largest remaining errors occur between related movements and between sitting and standing.

![Random Forest confusion matrix on the official participant-disjoint test set](artifacts/figures/subjectwise_random_forest_confusion.png)

### PCA as Exploratory Evidence

The principal component analysis (PCA) view centres and scales all 561 engineered predictors, then projects all 10,299 windows onto two components. PC1 and PC2 explain 50.7% and 6.2% of predictor variance. The figure shows activity structure and overlap for exploration only; it does not inform model selection or performance estimates.

![PCA projection of all public UCI HAR windows by activity](artifacts/figures/pca_activity_projection.png)

## Use, Reproduce, and Verify

### Choose a Reproduction Path

- [Sample-level random-split report](artifacts/reports/baseline.html): executable reconstruction of the five-model reference design.
- [Participant-separated evaluation report](artifacts/reports/subjectwise.html): grouped cross-validation, participant-boundary checks, model results, and error analysis.
- [Evaluation comparison table](artifacts/results/protocol_comparison.csv): model-level differences in Accuracy and Macro-F1.

### Environment and Repository Map

Prerequisites are R 4.5.1 and Quarto. The committed `renv.lock` records the R package environment; analysis scripts do not install packages automatically. [`R/`](R/) contains data contracts, splitting, preprocessing, model fitting, metrics, validation, reporting, and figure modules; [`scripts/`](scripts/) contains the workflow runners and publication generators; [`reports/`](reports/) contains the Quarto sources; and [`tests/testthat/`](tests/testthat/) contains the verification suite.

### Run and Check the Workflow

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

See [data/README.md](data/README.md) for the pinned source, validation checks, attribution requirements, and ignored local-data layout. Published results are refreshed only after a run produces every expected metric, tuning table, confusion count, boundary audit, figure, and completion record. The English and Chinese results and tuning sections come from the same validated outputs.

## Limitations

- Differences between the two designs combine test-set composition with participant separation; they do not isolate a causal effect of participant overlap.
- The official test set contains only nine participants absent from training, so one split does not quantify population-level uncertainty.
- Overlapping windows remain correlated within each participant.
- Results from this controlled smartphone study may not generalise to other devices, carrying positions, populations, or uncontrolled settings.
- Five model families and limited tuning grids do not constitute state-of-the-art optimisation.
- This repository presents offline analysis, not a deployed real-time, clinical, or safety system.

## Further Documentation

The completed HTML reports, run-level tuning records, comparison table, and [`tests/testthat/`](tests/testthat/) suite provide the traceable detail behind this concise README.

## Data and Licensing

The public dataset is provided under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) with [DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K). The terms in [`LICENSE`](LICENSE) apply only to the original software and documentation in this repository; they do not replace the dataset licence. The repository does not redistribute raw participant data, private historical evidence, local source files, or temporary training outputs.

---

<a id="中文"></a>

# 智能手机人体活动识别

本项目根据智能手机加速度计和陀螺仪特征识别六类日常活动，并考察模型对训练阶段未见参与者的泛化能力是否仍然可靠。它以按样本随机划分和参与者隔离评估两种方案比较五类已实现模型，并从公开 UCI HAR 数据集发布可追溯的指标、调优记录、图表和可复现报告。

## 核心成果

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

### 研究问题与目标

研究问题是：活动识别模型面对训练阶段未见参与者时，表面上的性能是否仍然可靠。项目目标是在保持模型注册表、指标和调优过程可追溯的前提下，以按样本随机划分和参与者隔离评估比较五类已实现模型。本作品集仓库基于早期协作完成的学术项目进行重建，并使用公开数据和可复现流程扩展原有评估方法。

### 数据集与预测任务

公开的 [UCI Human Activity Recognition Using Smartphones 数据集](https://archive.ics.uci.edu/dataset/240/human+activity+recognition+using+smartphones)包含来自 30 名参与者的 10,299 个带标签窗口，每个窗口有 561 个由加速度计和陀螺仪生成的工程特征。多分类预测任务识别 walking、walking upstairs、walking downstairs、sitting、standing 和 laying 六类日常活动。两种评估方案的测试样本不同，因此指标差异不能估计参与者重叠或数据泄漏的因果影响。

## 方法设计

### 预处理与特征边界

流程将 `subject` 标识排除在模型矩阵之外，并以 561 个工程传感器特征作为预测变量。特征筛选、中心化、标准化和管线中的 PCA 只在相应训练划分或重采样训练折中学习，再应用到对应评估数据。这一边界设置避免测试信息进入已拟合的预处理步骤，并保持参与者隔离。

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
| 交叉验证 | 在样本行上进行共享的 5 折分层交叉验证 | 按参与者分组的 5 折交叉验证 |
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

超参数只依据交叉验证 Accuracy 选择，核心成果中报告的最终留出集指标不参与模型选择。

所选配置会与 [`baseline-20260807T223636Z-2045e435-5003`](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/) 和 [`subjectwise-20260807T224705Z-2045e435-5003`](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/) 的完整调优记录核对。

<!-- TUNING_ZH_END -->

## 结果与解读

### 方案与模型比较

[核心成果](#核心成果)中的生成表格和方案比较图展示了五类模型的量化结果，此处不重复表格或图片。参与者隔离评估考察模型泛化到训练阶段未见参与者的能力；按样本随机划分可能让同一参与者产生的相关窗口同时位于训练集和测试集。由于两种方案使用不同的测试样本，观察到的差异只能作描述性解释，不能视为参与者重叠的因果估计。

如需审计细节，可查看已完成的[按样本随机划分调优记录](artifacts/runs/baseline-20260807T223636Z-2045e435-5003/tuning/)和[参与者隔离调优记录](artifacts/runs/subjectwise-20260807T224705Z-2045e435-5003/tuning/)。两份 HTML 报告链接见[选择复现路径](#选择复现路径)。

### 混淆矩阵与类别层面错误

Random Forest 的混淆矩阵与核心指标来自同一次参与者隔离评估。大多数预测位于对角线，主要错误出现在相近的动作类别之间，以及坐下（sitting）与站立（standing）之间。

![Random Forest 在官方参与者互斥测试集上的混淆矩阵](artifacts/figures/subjectwise_random_forest_confusion.png)

### PCA 的探索性证据

主成分分析（PCA）图先对 561 个工程预测变量进行中心化和标准化，再将全部 10,299 个窗口投影到两个主成分。PC1 和 PC2 分别解释 50.7% 和 6.2% 的预测变量方差。该图只用于探索活动类别的结构和重叠，不参与模型选择或性能估计。

![按活动类别展示的全部公开 UCI HAR 窗口 PCA 投影](artifacts/figures/pca_activity_projection.png)

## 使用、复现与验证

### 选择复现路径

- [按样本随机划分报告](artifacts/reports/baseline.html)：五模型参考设计的可执行重建。
- [参与者隔离评估报告](artifacts/reports/subjectwise.html)：按参与者分组的交叉验证、参与者边界检查、模型结果和错误分析。
- [评估方案比较表](artifacts/results/protocol_comparison.csv)：模型层面的 Accuracy 和 Macro-F1 差值。

### 环境与仓库地图

前提环境为 R 4.5.1 和 Quarto。已提交的 `renv.lock` 记录 R 包环境；分析脚本不会自动安装依赖。[`R/`](R/) 包含数据契约、划分、预处理、模型拟合、指标、验证、报告和作图模块；[`scripts/`](scripts/) 包含流程运行器和发布生成器；[`reports/`](reports/) 包含 Quarto 源文件；[`tests/testthat/`](tests/testthat/) 包含验证套件。

### 运行与检查流程

在仓库根目录执行：

```powershell
Rscript -e "renv::restore()"
Rscript scripts/run_all.R --download-data --render
```

第二条命令会检查依赖、运行测试、仅在本地缺少已验证数据时下载约 58 MB 的官方归档、验证数据、执行两种五模型评估、刷新发布输出、重新生成双语 README、渲染两份报告并记录会话信息。在已验证的工作站上，完整运行约需 90 分钟；实际时间取决于硬件。

不重新训练模型即可运行测试：

```powershell
Rscript tests/testthat.R
```

在已具备验证过的本地数据后，只重新生成发布图表：

```powershell
Rscript scripts/update_portfolio_figures.R
```

参阅 [data/README.md](data/README.md) 了解固定数据来源、验证检查、署名要求和被忽略的本地数据目录。只有一次运行产生全部预期指标、调优表、混淆计数、边界审计、图表和完成记录后，发布结果才会刷新；英文与中文的结果及调优部分均来自相同的已验证输出。

## 局限性

- 两种方案的差异同时包含测试集组成与参与者隔离的影响，不能分离参与者重叠的因果效应。
- 官方测试集只有 9 名训练阶段未见参与者，因此一次划分不能量化总体层面的不确定性。
- 同一参与者内的重叠窗口仍然相关。
- 受控的智能手机研究结果未必能推广到其他设备、携带位置、人群或非受控环境。
- 五类模型和有限的调优网格不构成最先进优化。
- 本仓库展示的是离线分析，而非已部署的实时、临床或安全系统。

## 扩展文档

完整 HTML 报告、运行级调优记录、比较表和 [`tests/testthat/`](tests/testthat/) 测试套件提供了本 README 背后的可追溯细节。

## 数据与许可

公开数据集采用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 许可，并有 [DOI 10.24432/C54S4K](https://doi.org/10.24432/C54S4K)。[`LICENSE`](LICENSE) 的条款只适用于本仓库中的原创软件和文档，不替代数据集许可。仓库不再分发原始参与者数据、私有历史证据、本地源文件或临时训练输出。
