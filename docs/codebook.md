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
