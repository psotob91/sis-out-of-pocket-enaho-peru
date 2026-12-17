# Robustness of the main analysis. Reads outputs/models/modelos_todos.csv (R/02_models.R).
#   outputs/tables/valores_e.csv      E-value of the ratio and of the confidence limit closest to 1 (VanderWeele & Ding, 2017)
#   outputs/tables/heterogeneidad.csv Cochran's Q test across the three periods (log ratio and difference)
#   outputs/tables/dos_partes.csv     two-part decomposition of individual spending: probability of any spending and mean among spenders
# Usage: Rscript R/05_robustness.R
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(readr)})
mod <- read_csv("outputs/models/modelos_todos.csv", show_col_types = FALSE)
dir.create("outputs/tables", showWarnings = FALSE, recursive = TRUE)

# ---- valores E ---------------------------------------------------------------------------------------------
# Para una razon RR < 1 se usa 1/RR. E = RR + sqrt(RR (RR - 1)). Para el intervalo: limite mas cercano a 1; si lo cruza, 1.
# En el gasto (desenlace no negativo) la razon de medias ocupa el lugar de la razon de riesgos (Ding y VanderWeele, 2016).
ev <- function(rr) { rr <- ifelse(rr < 1, 1 / rr, rr); rr + sqrt(rr * (rr - 1)) }
ve <- mod |> filter(escenario == "final", medida == "razon") |>
  transmute(periodo, outcome, razon = estimate, li = conf.low, ls = conf.high,
            valor_e = ev(estimate),
            valor_e_ic = case_when(conf.low <= 1 & conf.high >= 1 ~ 1, conf.high < 1 ~ ev(conf.high), TRUE ~ ev(conf.low)))
stopifnot(all.equal(ve$valor_e[1], unname(EValue::evalues.RR(ve$razon[1])[2, 1])))   # misma cifra que el paquete EValue
write_csv(ve, "outputs/tables/valores_e.csv")

# ---- heterogeneidad entre periodos ------------------------------------------------------------------------
# Q de Cochran con las tres estimaciones por periodo tratadas como independientes. Los periodos comparten conglomerados
# (visitas repetidas), lo que induce correlacion positiva entre estimaciones: la prueba es entonces conservadora.
het <- mod |> filter(escenario == "final", periodo %in% c("p1", "p2", "p3"), medida %in% c("ln_razon", "diferencia"), !is.na(std.error)) |>
  group_by(outcome, medida) |>
  summarise(k = n(), q = { w <- 1 / std.error^2; sum(w * (estimate - sum(w * estimate) / sum(w))^2) }, .groups = "drop") |>
  mutate(gl = k - 1, p = pchisq(q, gl, lower.tail = FALSE))
write_csv(het, "outputs/tables/heterogeneidad.csv")

# ---- dos partes -------------------------------------------------------------------------------------------
# media = P(gasto > 0) x media entre quienes gastan; la razon de medias es el producto de las dos razones.
dp <- mod |> filter(escenario == "final", outcome %in% c("gbs", "gbs_pos"), medida %in% c("po_ninguno", "po_sis", "razon")) |>
  select(periodo, outcome, medida, estimate, conf.low, conf.high) |>
  pivot_wider(names_from = c(outcome, medida), values_from = c(estimate, conf.low, conf.high)) |>
  transmute(periodo,
            p_sin = estimate_gbs_pos_po_ninguno, p_con = estimate_gbs_pos_po_sis,
            razon_p = estimate_gbs_pos_razon, razon_p_li = conf.low_gbs_pos_razon, razon_p_ls = conf.high_gbs_pos_razon,
            media_cond_sin = estimate_gbs_po_ninguno / p_sin, media_cond_con = estimate_gbs_po_sis / p_con,
            razon_cond = media_cond_con / media_cond_sin,
            razon_media = estimate_gbs_razon, razon_media_li = conf.low_gbs_razon, razon_media_ls = conf.high_gbs_razon)
stopifnot(all(abs(dp$razon_p * dp$razon_cond - dp$razon_media) < 1e-6))
write_csv(dp, "outputs/tables/dos_partes.csv")
print(as.data.frame(ve)); print(as.data.frame(het)); print(as.data.frame(dp))
