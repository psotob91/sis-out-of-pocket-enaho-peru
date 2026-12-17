# Codebook

Variables of the analysis file `Data/analisis_final.rds`, built by `R/01_build_analysis_file.R` from the ENAHO zip files
(INEI), 2007-2022. One row per person record (1,875,272 rows). Module numbers refer to the ENAHO modules: 01 dwelling,
02 household members, 03 education, 04 health, 05 employment, 34 *sumaria* (household summary computed by INEI).
Variable names and category labels are in Spanish, as in the code.

## Record universe and keys

| Variable | Definition |
|---|---|
| `a_no`, `mes` | Survey year and month |
| `conglome`, `vivienda`, `hogar`, `codperso` | Cluster, dwelling, household and person codes |
| `ubigeo`, `dominio` | Geographic code of the district; geographic domain (eight categories) |
| `conglome6` | Six-digit cluster code (INEI rule to pad codes before 2015), which links clusters across years |
| `factor` | Population expansion factor (`facpob07`, module 02) |

Persons in modules 02, 03, 04 and 05 are joined by the person keys (year, month, cluster, dwelling, household, ubigeo,
domain, stratum and person code). Some 2007 persons appear twice because month or ubigeo differ between modules; only the
record that comes from module 04 carries insurance and spending.

## Exposure and eligibility

| Variable | Definition |
|---|---|
| `sis` | "Tiene SIS": affiliated with SIS (`p4195`) and with no other insurance (`p4191`-`p4194`, `p4196`-`p4198`). "No tiene seguro": no insurance (`p4199` up to 2011; every `p4191`-`p4198` answered "no" from 2012). Missing for any other combination |
| `sis_y_otro` | Affiliated with SIS and with another insurance (excluded) |
| `crit_elig` | 1 if `sis` and `etnicidad` are not missing |

The analyses use persons aged 14 years or older with `crit_elig` = 1 and no missing covariates (`R/02_models.R`).

## Outcomes

All amounts are annual, in international dollars (Int$) at 2025 prices: deflated with the consumer price index of Peru and
converted with the 2025 PPP conversion factor for private consumption (`config/conversion_factors_int2025.csv`, World Bank
World Development Indicators FP.CPI.TOTL and PA.NUS.PRVT.PP).

| Variable | Definition |
|---|---|
| `gbs` | Individual out-of-pocket health spending: sum of items `p41601`-`p41616` (module 04). Four-week items (1-5) x 12, three-month items (6-12) x 4, twelve-month items (13-16) x 1; item 16 exists from 2012. Missing amounts are zero. For the reduced telephone questionnaire of 2020, the aggregate amounts `p416h01` (four weeks), `p416h06` (three months) and `p416h13` (twelve months) are annualized the same way |
| `gbs_fam` | Household out-of-pocket health spending: sum of `gbs` over the household members |
| `gcs` | Catastrophic health spending: `gbs_fam` of 40% or more of non-food monetary household spending (`gashog1d` minus monetary food spending `gru11hd` + `gru14hd` + `sg23` + `sg25` + `g05hd` + `g05hd1`-`g05hd6`, module 34). Missing if the denominator is zero or negative |
| `sdg10`, `sdg25` | Sustainable Development Goal indicator 3.8.2: `gbs_fam` of 10% or more, and of 25% or more, of total household spending (`gashog2d`) |
| `gbs_pos` | Any individual out-of-pocket spending (`gbs` > 0) |
| `gbs_4s` | Individual spending on four-week items only (x 12) |
| `gbs_s12`, `gbs_fam_s12` | Individual and household spending without item 12 ("other health expenses"), for a sensitivity analysis |
| `cuest` | Questionnaire: full; reduced with aggregate amounts (`tipocuestionario` = 1 and aggregate amounts recorded, or reduced questionnaire in March-August 2020); reduced with itemized amounts |
| `gasto_no_alimentos_fam`, `gasto_total_fam` | Denominators of `gcs` and `sdg10`/`sdg25`, in soles of each year |

## Covariates

| Variable | Module, ENAHO variable | Coding |
|---|---|---|
| `edad` | 02, `p208a` | Years (restricted cubic spline with five knots in the propensity score) |
| `sexo` | 02, `p207` | hombre, mujer |
| `estado_civil` | 02, `p209` | Six categories |
| `educacion` | 03, `p301a` | Eleven categories, from no schooling to postgraduate |
| `etnicidad` | 03, `p300a` | Mother tongue: Castellano; Quechua/Aymara; Otro origen nativo (including the Amazonian languages coded 10-15 from 2020); Extranjero; No escucha o no habla, o lengua de señas |
| `empleo` | 05, `ocu500` | INEI labor force indicator: Ocupado; Desocupado (open or hidden); No PEA |
| `enf_cro` | 04, `p401` | Self-reported chronic disease: Sí, No |
| `ingreso_fam` | 34, `inghog1d` | Annual gross household income, Int$ at 2025 prices (spline with five knots) |
| `n_miembros_c` | 34, `mieperho` | Household members: 1 to 7, 8 or more |
| `n_men5`, `n_5a13` | 02, `p204`, `p208a` | Members younger than 5 years (0, 1, 2 or more) and aged 5-13 years (0, 1, 2, 3 or more) |
| `pared`, `piso` | 01, `p102`, `p103` | Wall and floor material; recorded for the main household and assigned to the other households of the dwelling |
| `agua`, `desague` | 01, `p110`; `p111` (2007-2011), `p111a` (2012-2022) | Water supply; sanitation |
| `electricidad`, `hacinamiento` | 01, `p1121`, `nbi2` | Electricity; overcrowding (INEI unmet basic need) |
| `estrato` | 34, `estrato` | Area: Urbano (strata 1-5, localities of 2,000 or more inhabitants), Rural (strata 6-8) |
| `departamento` | ubigeo | 24 departments and Callao (INEI table of districts in the 2022 module 04 zip); ubigeos 160109 and 120699, not in the table, take the department of their two-digit prefix |
| `pobreza` | 34, `pobreza` | Poverty status; used only to describe the population and check balance, not in the propensity score |
| `discap` | 04, `p401h1`-`p401h6` | Any permanent limitation, from 2014 (sensitivity analysis) |
| `mujer_14_49` | 02 | Woman aged 14-49 years (sensitivity analysis) |

## Names used in the models

`R/02_models.R` renames some variables before modelling, so the result files use these names: `sex` (`sexo`),
`seguro_tto` (`sis`), `educ` (`educacion`), `etnia` (`etnicidad`), `wealth` (`ingreso_fam`), `rique` (`pobreza`),
`ocup` (`empleo`), `comorb` (`enf_cro`), `marital` (`estado_civil`), `area` (`estrato`), `region` (`departamento`),
`estrato` (`dominio`, the geographic domain, used as the survey stratum), `year` (`a_no`). The sampling cluster is
`suppsu` (year and cluster code).

## Values in Spanish

| Value | Meaning |
|---|---|
| `Tiene SIS`, `Solo Seguro SIS` | Affiliated with SIS only |
| `No tiene seguro`, `Ningún seguro` | Uninsured |
| `Sí`, `No` | Yes, no |
| `Urbano`, `Rural` | Urban, rural |
| `Ocupado`, `Desocupado`, `No PEA` | Employed, unemployed, not in the labour force |
| `Castellano` | Spanish (mother tongue) |
| `hombre`, `mujer` | Man, woman |

Most category labels of `outputs/tables/descriptiva.csv` (column `nivel`) are already in English.

## Result files

### Codes shared by the result files

| Column | Values |
|---|---|
| `periodo` | `conjunto` = pooled 2007–2022; `p1` = 2007–2011; `p2` = 2012–2019; `p3` = 2020–2022; `p2014_2022` = 2014–2022 (disability analysis only) |
| `outcome`, `desenlace` | Outcome variables defined above: `gbs`, `gbs_fam`, `gcs`, `sdg10`, `sdg25`, `gbs_pos`, `gbs_4s`, `gbs_s12`, `gbs_fam_s12` |
| `escenario` | `final` = main analysis; `final_2014_2022` = main analysis restricted to 2014–2022; `sens_ps_sin_hogar` = propensity score without household composition and dwelling; `sens_sin_comorb` = without chronic disease; `sens_sin_mujer_14_49` = excluding women aged 14–49; `sens_sin_reducido` = excluding the reduced questionnaire; `sens_sin_item12` = spending without item 12, full questionnaire only; `sens_hogar_homogeneo` = household outcomes in households whose members share insurance status; `sens_trunc99` = weights truncated at the 99th percentile; `sens_winsor99` = spending winsorized at the 99th percentile of each year; `sens_cluster_anio` = standard errors clustered by cluster within year; `sens_discap_2014_2022` = 2014–2022 with disability as a covariate |

### Units of the effects (`outputs/models/modelos_*.csv`)

One row per outcome, measure, period and scenario. `estimate`, `conf.low` and `conf.high` (95% CI), `std.error`,
`p.value`; `n` = persons in the model, `n_sis` = SIS affiliates among them.

| `medida` | Meaning | Unit for spending (`gbs`, `gbs_fam`, `gbs_4s`, `gbs_s12`, `gbs_fam_s12`) | Unit for binary outcomes (`gcs`, `sdg10`, `sdg25`, `gbs_pos`) |
|---|---|---|---|
| `po_sis` | Mean or risk among SIS affiliates, with SIS (observed) | Int$ per year, 2025 prices | Proportion (0–1) |
| `po_ninguno` | Same persons, without SIS (counterfactual) | Int$ per year | Proportion (0–1) |
| `diferencia` | `po_sis` − `po_ninguno` | Int$ per year | Proportion (0–1); × 100 for percentage points |
| `razon` | `po_sis` / `po_ninguno` | Ratio of means (no unit) | Risk ratio (no unit) |
| `ln_razon` | Natural log of `razon` (used for E-values and heterogeneity) | Log scale | Log scale |
| `cruda_sis`, `cruda_ninguno` | Crude survey-weighted mean or proportion by group, without propensity weights | Int$ per year | Proportion (0–1) |

Example, main analysis, pooled: individual spending `po_sis` = 163.95 Int$, `diferencia` = −29.99 Int$, `razon` = 0.85;
catastrophic spending `po_sis` = 0.048 (4.8%), `diferencia` = −0.0057 (−0.57 percentage points), `razon` = 0.89.

### Other files

| File | Content and units |
|---|---|
| `outputs/models/pesos_*.csv` | Weights and balance by period and scenario: sample sizes (`n`, `n_sis`, `n_ninguno`); effective sample sizes (`ess_*`; `ess_ninguno_solo_ps` uses the propensity weights alone); propensity weights of the uninsured (`w_ps_max`, `w_ps_p99`, `w_ps_media`); largest absolute standardized mean difference before and after weighting (`smd_max_cruda`, `smd_max_pond`); number of covariates with SMD > 0.1 (`n_smd_mayor_01`); Kolmogorov-Smirnov statistic for age and income (`ks_edad_*`, `ks_wealth_*`); covariates (`n_cov_ps`) and clusters (`n_conglomerados`) |
| `outputs/models/balance_*.csv` | cobalt balance table, one row per covariate level: `Diff.Un` and `Diff.Adj` = standardized mean difference before and after weighting (SD of SIS affiliates); `KS.Un`, `KS.Adj` = Kolmogorov-Smirnov statistic; `prop.score` = the propensity score |
| `outputs/tables/descriptiva.csv` | One row per variable (`v`), level (`nivel`) and period. `tipo`: `cont` = mean (`est_*`) and SD (`sd_*`) in the variable's unit (years, Int$); `bin` and `cat` = proportion (0–1). Suffix `_ninguno` = uninsured, `_sis` = SIS affiliates, `_pond` = uninsured with propensity weights; `q25`, `q50`, `q75` = quartiles; `smd_cruda`, `smd_pond` = standardized mean difference; `n_*` unweighted counts; `bloque` groups variables (persona, hogar, vivienda, lugar, encuesta, desenlace); `en_ps` = 1 if in the propensity score |
| `outputs/tables/balance_resumen.csv` | Summary of balance and weights by period, as in Table S4: `pct_sis_pond` = weighted % of SIS affiliates; `n_vars_smd_mayor_005`/`_010` = covariates with SMD above 0.05/0.10; `ps_min_*`, `ps_max_*` = range of the propensity score; `pct_sis_ps_sobre_max_ninguno` = % of SIS affiliates above the largest score of the uninsured; `dif_max_con_cobalt` = largest difference between our SMD and cobalt's (check) |
| `outputs/tables/flujograma_conteos.csv` | Persons remaining (`n_*`) and excluded (`ex_*`) at each step, by period; `ex_f_*` = excluded for a missing covariate (mother tongue, employment, education, chronic disease, income, dwelling) |
| `outputs/tables/faltantes.csv` | Missing outcomes in the analytic sample (`*_na`), persons with the reduced questionnaire, households, clusters and households with members of both insurance groups (`*_mixtos`) |
| `outputs/tables/gasto_distribucion.csv` | Distribution of individual and household spending by group: `pct_cero` = % with zero spending; `p50`–`p99` = percentiles, Int$ per year |
| `outputs/tables/valores_e.csv` | E-values of the main ratios: `razon`, `li`, `ls` = ratio and 95% CI; `valor_e` = E-value of the estimate; `valor_e_ic` = of the CI limit closest to 1 |
| `outputs/tables/heterogeneidad.csv` | Cochran's Q test across the three periods: `k` = periods, `q` = statistic, `gl` = degrees of freedom, `p` = p value; `medida` = scale (`ln_razon` or `diferencia`) |
| `outputs/tables/dos_partes.csv` | Two-part decomposition of individual spending: probability of any spending without and with SIS (`p_sin`, `p_con`, proportion 0–1) and their ratio (`razon_p`, CI `_li`, `_ls`); mean among persons who spent (`media_cond_*`, Int$ per year) and its ratio (`razon_cond`); ratio of means (`razon_media`, CI) |
