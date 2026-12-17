# SIS affiliation and out-of-pocket health spending in Peru (ENAHO 2007–2022)

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25330633.svg)](https://doi.org/10.5281/zenodo.25330633)
[![Code licence: MIT](https://img.shields.io/badge/code%20licence-MIT-blue.svg)](LICENSE)
[![Results licence: CC BY 4.0](https://img.shields.io/badge/results%20licence-CC%20BY%204.0-lightgrey.svg)](LICENSE-CC-BY-4.0.md)

Code and aggregated results for the article:

> Soto-Becerra P, Urrunaga-Pastor D, Espinola Sánchez M, Jumpa Santamaría M, Maguiña Quispe JL, Segundo Paredes J,
> Espinoza O, Ugarte Ubilluz O. *Effect of Peru's Comprehensive Health Insurance (SIS) on out-of-pocket and catastrophic
> health spending: A propensity score analysis of the National Household Survey, 2007–2022.* Manuscript under review.

With this repository and the public ENAHO files you can rebuild the analysis file, re-estimate every effect and
regenerate every table, figure and number of the article and its supplement, and check them against the published results.

## The study at a glance

| | |
|---|---|
| Question | Does affiliation with Peru's subsidized Comprehensive Health Insurance (SIS) reduce out-of-pocket and catastrophic health spending among its affiliates? |
| Data | National Household Survey on Living Conditions and Poverty (ENAHO), INEI, 2007–2022; modules 01, 02, 03, 04, 05 and 34 |
| Population | Persons aged 14 years or older affiliated only with SIS or uninsured, with complete covariates: 975,443 person-year observations (561,646 SIS affiliates, 413,797 uninsured) |
| Comparison | Affiliation with SIS only versus no health insurance |
| Outcomes | Annual individual out-of-pocket health spending (primary); household spending; catastrophic spending (40% of non-food spending); SDG 3.8.2 (10% and 25% of total spending); any spending |
| Estimand | Average effect among SIS affiliates (ATT): mean or risk with and without SIS, difference and ratio; pooled and for 2007–2011, 2012–2019 and 2020–2022 |
| Method | Propensity score weights (logistic regression, ATT) combined with the survey weights; weighted generalized linear models; variance by M-estimation, clustered by sampling cluster pooled across years; ten sensitivity analyses; E-values |
| Software | R 4.6.0 (WeightIt, cobalt, marginaleffects, rms, EValue), targets, renv, Quarto 1.11.9 |
| Time to reproduce | About 3.5 hours from the zip files (8 logical cores, 32 GB of memory); minutes after a change to the text |

## Contents

| Path | Content |
|---|---|
| `R/01_build_analysis_file.R` | Analysis file from the ENAHO zip files |
| `R/02_models.R` | Propensity score, outcome models and effects; main analysis and sensitivity analyses |
| `R/03_flow_diagram.R` | Participant flow (Figure 1, Table S1) |
| `R/04_descriptive_outputs.R` | Descriptive table, balance, weights and common support |
| `R/05_robustness.R` | E-values, heterogeneity between periods, two-part decomposition |
| `R/06_forest_plot.R` | Forest plot of the effects (Figure 2) |
| `R/check_results.R` | Compares the regenerated results with the published ones |
| `R/download_enaho.R` | Downloads the 96 ENAHO zip files from INEI and checks their sha256 |
| `R/check_recall_periods.R` | Optional check of the recall period of each spending item |
| `_targets.R`, `run_all.R` | Pipeline and single entry point |
| `config/` | Conversion factors to international dollars; list of the ENAHO files used, with sha256 |
| `docs/codebook.md` | Definition of every variable of the analysis file |
| `manuscript/` | Quarto sources of the manuscript and the supplement; every number is read from `outputs/` |
| `outputs/` | Aggregated results produced by the pipeline (no individual records) |
| `checks/published/` | Frozen copy of the published results, used by `R/check_results.R` |
| `renv.lock` | Exact versions of R and of every R package |

## Data

| | |
|---|---|
| Source | ENAHO, Instituto Nacional de Estadística e Informática (INEI), Peru |
| Access | Public and free, without registration: <https://proyectos.inei.gob.pe/microdatos/> (Stata format) |
| In this repository | No individual data; only aggregated results |
| Files used | 96 zip files (6 modules × 16 years, 2007–2022), 1.12 GB |
| Exact versions | `config/enaho_inputs_sha256.csv`: path, size, sha256, download URL and date (November 2026) of each file |
| Variables | `docs/codebook.md`, which also explains the columns, codes and units of every result file |

`R/download_enaho.R` downloads every file from INEI and checks its sha256 (see step 3 below). To place the files by hand,
put each one as `Data/raw/enaho/<year>/<code>-ModuloXX.zip` (for example `Data/raw/enaho/2007/283-Modulo04.zip`), or
set the environment variable `ENAHO_RAW` to the folder that contains the year folders, for example in a `.Renviron` file:

```
ENAHO_RAW=D:/enaho/raw
```

Before using the files, the pipeline checks the sha256 of each one and stops if a file differs from the list. INEI
occasionally replaces files; with a replaced file the results may differ from the published ones.

## Requirements

- R 4.6.0 and the packages in `renv.lock` (installed by `renv::restore()`). On Windows, Rtools 4.6 if a package has to be
  compiled.
- Quarto 1.11 or later, only to render the manuscript and the supplement.
- About 32 GB of memory: each model scenario uses 8 to 10 GB and two run at a time.
- About 1.2 GB of disk for the zip files and the analysis file, plus the R packages.
- Internet only to install the packages and download the data.
- Tested on Windows 10 Pro for Workstations (build 19045), Intel Xeon E3-1575M (4 cores, 8 threads), 32 GB of memory.
- Not tested on macOS, Linux, Windows 11, other versions of R, or computers with less than 32 GB of memory. With less
  memory, run one model scenario at a time: set `workers = 1` in the `crew_controller_local()` call of `_targets.R`.

## Reproduce the analysis

1. Get the code and open `sis-out-of-pocket-enaho-peru.Rproj` in RStudio (or start R in the folder).

   ```sh
   git clone https://github.com/psotob91/sis-out-of-pocket-enaho-peru
   ```

2. Install the package versions recorded in `renv.lock`.

   ```r
   renv::restore()
   ```

3. Download the 96 ENAHO zip files (1.12 GB). The script skips files that are already there with the right sha256 and
   stops with an error if a file cannot be downloaded or differs from the list.

   ```sh
   Rscript R/download_enaho.R
   ```

   The script waits 5 seconds after each download. It was tested on 17 December 2026 with the six files of 2007, in an
   empty folder: one file already present was skipped and five were downloaded from INEI with the expected sha256. The
   other years were not downloaded in that test.

4. Run everything, from the repository root.

   ```sh
   Rscript run_all.R
   ```

   `run_all.R` checks that the package library matches `renv.lock`, runs the pipeline (`targets::tar_make()`), writes
   `outputs/session_info.txt` and compares the results with the published ones (`R/check_results.R`).

| Step (target) | Script | Time | Output |
|---|---|---|---|
| `enaho_ok` | `_targets.R` | 10 s | sha256 check of the 96 zip files |
| `base` | `R/01_build_analysis_file.R` | 5-7 min | `Data/analisis_final.rds`, `outputs/analysis_file_diagnostics.txt` |
| `modelo_<scenario>` (12) | `R/02_models.R <scenario>` | 12-73 min each, two at a time; about 3.4 h in total | `outputs/models/{modelos,pesos,balance}_<scenario>.csv` |
| `modelos_todos` | `R/02_models.R combine` | 10 s | `outputs/models/modelos_todos.csv`, `pesos_todos.csv` |
| `flujo` | `R/03_flow_diagram.R` | 1 min | `outputs/tables/flujograma_conteos.csv`, `outputs/figures/flujograma.*` |
| `descriptivas` | `R/04_descriptive_outputs.R` | 11 min | `outputs/tables/{descriptiva,balance_resumen,faltantes,gasto_distribucion}.csv`, `outputs/figures/{love_plot,soporte_comun}.*` |
| `robustez` | `R/05_robustness.R` | 10 s | `outputs/tables/{valores_e,heterogeneidad,dos_partes}.csv` |
| `forest` | `R/06_forest_plot.R` | 20 s | `outputs/figures/forest_efectos.*` |
| `manuscrito`, `suplemento` | Quarto | 20-30 s each | `manuscript/manuscript.docx`, `manuscript/supplement.docx` |

The scripts can also be run one by one with `Rscript`, in the order of the table.

### What to expect

`R/check_results.R` ends with `All results match the published ones.` Three numbers of the article, pooled period
2007–2022, scenario `final` of `outputs/models/modelos_todos.csv` (rows `medida == "razon"`):

| Outcome | Ratio with/without SIS (95% CI) |
|---|---|
| Individual out-of-pocket spending (`gbs`) | 0.85 (0.82 to 0.87) |
| Household out-of-pocket spending (`gbs_fam`) | 0.85 (0.83 to 0.87) |
| Catastrophic health spending (`gcs`) | 0.89 (0.86 to 0.93) |

The analytic sample has 975,443 persons (`n_final` in `outputs/tables/flujograma_conteos.csv`).

### Random numbers

The analysis uses no random numbers: there is no bootstrap, sampling or simulation, so no seed is needed. Repeated runs
give the same results up to about 1e-7 (relative), from the numerical optimization of the models.

### What is saved and when steps are repeated

`targets` stores the state of each step in `_targets/`. A later `Rscript run_all.R` re-runs only the steps whose script,
inputs or outputs changed, and everything downstream of them: editing `manuscript/supplement.qmd` re-renders only the
supplement; editing `R/02_models.R` re-estimates the twelve scenarios and everything after them. Nothing is cached by hand,
so no step can reuse an outdated result. `targets::tar_outdated()` lists what would run and `targets::tar_visnetwork()`
shows the dependency graph.

## Tables and figures of the article

| Table or figure | File | Script |
|---|---|---|
| Table 1. Characteristics of the study population | `outputs/tables/descriptiva.csv` | `R/04_descriptive_outputs.R` |
| Figure 1. Selection of the study population | `outputs/figures/flujograma.{pdf,png,svg}` | `R/03_flow_diagram.R` |
| Figure 2. Effect of SIS affiliation (forest plot) | `outputs/figures/forest_efectos.{pdf,png,tiff}` | `R/06_forest_plot.R` |
| Table S1. Selection of the study population, by period | `outputs/tables/flujograma_conteos.csv` | `R/03_flow_diagram.R` |
| Table S2. Consumer price index and PPP conversion factors | `config/conversion_factors_int2025.csv` | (input) |
| Table S3. Covariates: source and coding | `manuscript/supplement.qmd` | (text) |
| Table S4. Balance, weights and effective sample size | `outputs/tables/balance_resumen.csv` | `R/04_descriptive_outputs.R` |
| Table S5. Domain, department, year and questionnaire | `outputs/tables/descriptiva.csv` | `R/04_descriptive_outputs.R` |
| Table S6. Effects for all outcomes, pooled and by period | `outputs/models/modelos_todos.csv` (scenario `final`) | `R/02_models.R` |
| Table S7. Crude outcomes by insurance status | `outputs/tables/descriptiva.csv`, `gasto_distribucion.csv` | `R/04_descriptive_outputs.R` |
| Table S8. Sensitivity analyses | `outputs/models/modelos_todos.csv` (scenarios `sens_*`) | `R/02_models.R` |
| Table S9. With and without permanent disability, 2014–2022 | `outputs/models/modelos_todos.csv` (`final_2014_2022`, `sens_discap_2014_2022`) | `R/02_models.R` |
| Table S10. E-values | `outputs/tables/valores_e.csv` | `R/05_robustness.R` |
| Table S11. Heterogeneity across periods | `outputs/tables/heterogeneidad.csv` | `R/05_robustness.R` |
| Table S12. Two-part decomposition of individual spending | `outputs/tables/dos_partes.csv` | `R/05_robustness.R` |
| Figure S1. Covariate balance | `outputs/figures/love_plot.{pdf,png,tiff}` | `R/04_descriptive_outputs.R` |
| Figure S2. Distribution of the propensity score | `outputs/figures/soporte_comun.{pdf,png,tiff}` | `R/04_descriptive_outputs.R` |

Every number in the text of the manuscript and the supplement is inline code that reads these files
(`manuscript/_helpers.R`); none is typed by hand.

## How the results were checked

On 17 December 2026 the whole pipeline was run from the 96 zip files, with no cached step, on the computer described in
[Requirements](#requirements) (about 3.5 hours). The results were compared with those of the submitted manuscript:

- the analysis file had the same 1,875,272 rows, in the same order, with identical values in every column used by the
  analysis;
- the 22 result tables (effects, weights and balance of the 12 scenarios, and the descriptive, flow and robustness
  tables) had no number that differed by more than 1e-6 (relative; largest difference 3e-7);
- the rendered text of the manuscript and of the supplement was identical, character by character.

Those results are frozen in `checks/published/`; `R/check_results.R` repeats the comparison after any new run.

## Cite

Please cite the article and the archived code:

> Soto-Becerra P, Espinoza O. *Effect of Peru's Comprehensive Health Insurance (SIS) on out-of-pocket and catastrophic
> health spending, 2007-2022: analysis code and aggregated results* (version 1.0.0). Zenodo; 2026.
> https://doi.org/10.5281/zenodo.25330634

That DOI identifies version 1.0.0, the one used for the article. https://doi.org/10.5281/zenodo.25330633 always leads to
the latest version. GitHub also shows the citation under "Cite this repository" (from `CITATION.cff`).

## Contributions

- Percy Soto-Becerra designed the analysis and wrote and validated the pipeline.
- Oswaldo Espinoza wrote the original code to extract health spending from ENAHO, annualize it and convert it to
  international dollars, on which `R/01_build_analysis_file.R` and `config/conversion_factors_int2025.csv` are based.

The code was written with the assistance of an AI coding assistant (Claude Code, Anthropic); the authors reviewed it and
validated every result against the submitted manuscript.

## Questions and errors

Please open an issue at <https://github.com/psotob91/sis-out-of-pocket-enaho-peru/issues>. Maintainer: Percy
Soto-Becerra.

## Licence

Code: MIT (`LICENSE`). Aggregated results, figures, conversion factors and text of the manuscript and the supplement:
CC BY 4.0 (`LICENSE-CC-BY-4.0.md`). ENAHO microdata: INEI, subject to INEI's terms of use.
