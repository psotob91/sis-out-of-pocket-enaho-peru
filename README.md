# Effect of Peru's Comprehensive Health Insurance (SIS) on out-of-pocket and catastrophic health spending, 2007–2022

Code and aggregated results that reproduce the analyses of the article *Effect of Peru's Comprehensive Health Insurance
(SIS) on out-of-pocket and catastrophic health spending: A propensity score analysis of the National Household Survey,
2007–2022* (manuscript under review).

The study uses the Peruvian National Household Survey (ENAHO) of the National Institute of Statistics and Informatics
(INEI) to estimate the average effect of SIS affiliation among affiliates aged 14 years or older (ATT) on individual and
household out-of-pocket health spending and on catastrophic health spending. Propensity score weights are combined with
the survey weights; variances are obtained by M-estimation and clustered by sampling cluster pooled across years.
Spending is annualized and expressed in international dollars at 2025 prices.

**How to cite:** see `CITATION.cff` (GitHub shows it under "Cite this repository") and the DOI badge of the archived
release on Zenodo.

## Contents

| Path | Content |
|---|---|
| `R/01_build_analysis_file.R` | Person-level analysis file from the ENAHO zip files (all variable definitions) |
| `R/02_models.R` | Propensity score, outcome models and effects; main analysis and ten sensitivity analyses |
| `R/03_flow_diagram.R` | Participant flow (Figure 1) |
| `R/04_descriptive_outputs.R` | Descriptive table, balance, weights and common support (Table 1, Figures S1-S2) |
| `R/05_robustness.R` | E-values, heterogeneity between periods, two-part decomposition |
| `R/06_forest_plot.R` | Forest plot of the effects (Figure 2) |
| `R/check_recall_periods.R` | Optional check of the recall period of each spending item against INEI's annualized amounts |
| `_targets.R`, `run_all.R` | Pipeline (targets) and single entry point |
| `config/conversion_factors_int2025.csv` | CPI and PPP factors to international dollars at 2025 prices |
| `config/enaho_inputs_sha256.csv` | The 96 ENAHO zip files used: path, size, sha256, download URL and date |
| `manuscript/` | Sources of the manuscript and the supplement (Quarto); every number is read from `outputs/` |
| `outputs/` | Aggregated results produced by the pipeline (no individual records) |
| `renv.lock` | Exact versions of R and of every R package |

## Data

The microdata are not redistributed here. They are public and free to download from INEI
(<https://proyectos.inei.gob.pe/microdatos/>): ENAHO 2007-2022, Stata format, modules 01 (dwelling), 02 (household
members), 03 (education), 04 (health), 05 (employment) and 34 (*sumaria*). Place each file as
`Data/raw/enaho/<year>/<code>-ModuloXX.zip` (for example `Data/raw/enaho/2007/283-Modulo04.zip`), or set the environment
variable `ENAHO_RAW` to the folder that contains the year folders (for example in a `.Renviron` file:
`ENAHO_RAW=D:/enaho/raw`). `config/enaho_inputs_sha256.csv` lists the download URL of each file.

The pipeline checks the sha256 of every zip file before using it and stops if a file differs from the ones used for the
published results (INEI occasionally replaces files). The department names come from the ubigeo table that INEI
distributes inside the 2022 module 04 zip.

## Reproducing the results

Requirements: R 4.6.0, Quarto 1.11 or later (for the manuscript and the supplement) and about 32 GB of memory.

```r
# in R, from the repository root (open sis-out-of-pocket-enaho-peru.Rproj)
renv::restore()        # installs the package versions recorded in renv.lock
```

```sh
Rscript run_all.R
```

`run_all.R` checks that the package library matches `renv.lock`, runs the pipeline with `targets::tar_make()` and writes
`outputs/session_info.txt`. A full run from scratch takes 3 to 4 hours on a computer with 8 cores; the twelve model
scenarios run two at a time. Afterwards, `targets` re-runs only the steps whose script, inputs or outputs changed: for
example, editing `manuscript/supplement.qmd` re-renders only the supplement, and editing `R/02_models.R` re-estimates the
models and everything downstream of them. Nothing is cached by hand, so no step can reuse an outdated result.
`targets::tar_visnetwork()` shows the dependency graph and `targets::tar_outdated()` lists what would run.

| Step (target) | Script | Output |
|---|---|---|
| `enaho_ok` | `_targets.R` | sha256 check of the 96 zip files |
| `base` | `R/01_build_analysis_file.R` | `Data/analisis_final.rds`, `outputs/analysis_file_diagnostics.txt` |
| `modelo_<scenario>` (12) | `R/02_models.R <scenario>` | `outputs/models/{modelos,pesos,balance}_<scenario>.csv` |
| `modelos_todos` | `R/02_models.R combine` | `outputs/models/modelos_todos.csv`, `pesos_todos.csv` |
| `flujo` | `R/03_flow_diagram.R` | `outputs/tables/flujograma_conteos.csv`, `outputs/figures/flujograma.*` |
| `descriptivas` | `R/04_descriptive_outputs.R` | `outputs/tables/{descriptiva,balance_resumen,faltantes,gasto_distribucion}.csv`, `outputs/figures/{love_plot,soporte_comun}.*` |
| `robustez` | `R/05_robustness.R` | `outputs/tables/{valores_e,heterogeneidad,dos_partes}.csv` |
| `forest` | `R/06_forest_plot.R` | `outputs/figures/forest_efectos.*` |
| `manuscrito`, `suplemento` | Quarto | `manuscript/manuscript.docx`, `manuscript/supplement.docx` |

The scripts can also be run one by one with `Rscript` in the order of the table.

## Main definitions

Out-of-pocket spending is the sum of the sixteen health spending items of module 04: amounts with a four-week recall
period are multiplied by 12, those with a three-month recall period by 4, and twelve-month amounts are kept (INEI
convention; `R/check_recall_periods.R` verifies it against INEI's own annualized amounts). For the reduced telephone
questionnaire of 2020 the three aggregate amounts are annualized the same way. Catastrophic health spending is household
out-of-pocket spending of 40% or more of non-food monetary household spending; the Sustainable Development Goal
indicator 3.8.2 uses 10% and 25% of total household spending. Exposure is affiliation with SIS only, compared with no
insurance. Employment comes from the INEI labor force indicator `ocu500`, urban area is strata 1-5, and clusters are
linked across years with six-digit codes. All definitions are documented at the top of `R/01_build_analysis_file.R`.

Amounts are deflated with the consumer price index of Peru and converted with the 2025 PPP conversion factor for private
consumption (World Bank, World Development Indicators: FP.CPI.TOTL, PA.NUS.FCRF and PA.NUS.PRVT.PP, retrieved
November 2026); the factors are in `config/conversion_factors_int2025.csv`.

## Software

R 4.6.0 and Quarto 1.11.9; key packages WeightIt, cobalt, marginaleffects, rms, EValue and targets (exact versions in
`renv.lock`; the session of the last run is in `outputs/session_info.txt`).

## Licence

Code: MIT (`LICENSE`). Aggregated results, figures, conversion factors and manuscript text: CC BY 4.0
(`LICENSE-CC-BY-4.0.md`). ENAHO microdata: INEI, subject to INEI's terms of use.
