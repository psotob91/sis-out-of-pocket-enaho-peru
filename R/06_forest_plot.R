# Figure 2: forest plot of the effects with text columns. Rows: outcome (blocks) x period.
# Columns: mean or risk with SIS | estimated mean or risk without SIS (counterfactual of affiliates) | absolute difference
# (text and whiskers) | relative effect (text and whiskers, log scale).
# Style: black only, Arial, double-column width (190 mm), thin lines (Elsevier artwork guidelines).
# Reads outputs/models/modelos_todos.csv (scenario final). Output: outputs/figures/forest_efectos.{pdf,png,tiff}
# Usage: Rscript R/06_forest_plot.R
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(ggplot2); library(patchwork); library(readr)})

esc <- Sys.getenv("FOREST_ESCENARIO", "final")
lab_o <- c(gbs = "Individual out-of-pocket spending (Int$ per year)", gbs_fam = "Household out-of-pocket spending (Int$ per year)",
           gcs = "Catastrophic health spending (%; difference in percentage points)")
orden_o <- names(lab_o)
lab_p <- c(conjunto = "2007-2022 (pooled)", p1 = "2007-2011", p2 = "2012-2019", p3 = "2020-2022")
d <- read_csv("outputs/models/modelos_todos.csv", show_col_types = FALSE) |>
  filter(escenario == esc, periodo %in% names(lab_p), outcome %in% orden_o, medida %in% c("po_ninguno", "po_sis", "diferencia", "razon")) |>
  pivot_wider(id_cols = c(outcome, periodo), names_from = medida, values_from = c(estimate, conf.low, conf.high)) |>
  mutate(k = ifelse(outcome == "gcs", 100, 1),
         across(c(estimate_po_ninguno, estimate_po_sis, estimate_diferencia, conf.low_diferencia, conf.high_diferencia), ~ .x * k),
         bloque = factor(lab_o[outcome], lab_o), per = factor(lab_p[periodo], rev(lab_p)), pooled = periodo == "conjunto")
f1 <- function(x) formatC(x, format = "f", digits = 1, big.mark = ",")
d <- d |> mutate(
  t_po  = ifelse(outcome == "gcs", sprintf("%.2f", estimate_po_ninguno), f1(estimate_po_ninguno)),
  t_sis = ifelse(outcome == "gcs", sprintf("%.2f", estimate_po_sis), f1(estimate_po_sis)),
  t_dif = ifelse(outcome == "gcs", sprintf("%.2f (%.2f to %.2f)", estimate_diferencia, conf.low_diferencia, conf.high_diferencia),
                 sprintf("%s (%s to %s)", f1(estimate_diferencia), f1(conf.low_diferencia), f1(conf.high_diferencia))),
  t_rat = sprintf("%.2f (%.2f to %.2f)", estimate_razon, conf.low_razon, conf.high_razon))

FUENTE <- "Arial"; TAM <- 7
tema <- theme_classic(base_family = FUENTE, base_size = TAM) +
  theme(text = element_text(colour = "black"), axis.text = element_text(colour = "black", size = TAM),
        axis.title.y = element_blank(), axis.text.y = element_blank(), axis.line.y = element_blank(), axis.ticks.y = element_blank(),
        axis.line.x = element_line(linewidth = 0.25), axis.ticks.x = element_line(linewidth = 0.25),
        strip.background = element_blank(), strip.text = element_text(colour = "transparent", size = TAM, hjust = 0, face = "bold"),
        panel.spacing.y = unit(4, "mm"), plot.title = element_text(size = TAM, face = "bold", colour = "black", hjust = 0.5),
        plot.title.position = "panel", plot.margin = margin(1, 4, 1, 1))
facetas <- facet_wrap(~bloque, ncol = 1, scales = "free")

col_texto <- function(var, titulo, hjust = 0.5, x = 0.5, etiquetas = FALSE) {
  ggplot(d, aes(x = x, y = per)) +
    geom_text(aes(label = .data[[var]], fontface = ifelse(pooled, "bold", "plain")), hjust = hjust, family = FUENTE, size = TAM / .pt) +
    facetas + scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + labs(title = titulo, x = NULL) +
    coord_cartesian(clip = "off") + tema +
    theme(axis.line.x = element_blank(), axis.ticks.x = element_blank(), axis.text.x = element_text(colour = "transparent"),
          strip.text = element_text(colour = "transparent", size = TAM, hjust = 0, face = "bold"))
}
etiquetas <- ggplot(d, aes(x = 0.02, y = per)) +
  geom_text(aes(label = per, fontface = ifelse(pooled, "bold", "plain")), hjust = 0, family = FUENTE, size = TAM / .pt) +
  facetas + scale_x_continuous(limits = c(0, 1), expand = c(0, 0)) + labs(title = " ", x = NULL) + coord_cartesian(clip = "off") + tema +
  theme(axis.line.x = element_blank(), axis.ticks.x = element_blank(), axis.text.x = element_text(colour = "transparent"),
        strip.text = element_text(colour = "black", size = TAM, hjust = 0, face = "bold"), strip.clip = "off")

bigotes <- function(est, lo, hi, ref, titulo, eje, log = FALSE) {
  g <- ggplot(d, aes(x = .data[[est]], y = per)) +
    geom_vline(xintercept = ref, linewidth = 0.25, linetype = "dashed") +
    geom_errorbar(aes(xmin = .data[[lo]], xmax = .data[[hi]]), width = 0, orientation = "y", linewidth = 0.35) +
    geom_point(aes(shape = pooled, size = pooled), fill = "black") +
    scale_shape_manual(values = c(`TRUE` = 23, `FALSE` = 15), guide = "none") +
    scale_size_manual(values = c(`TRUE` = 1.8, `FALSE` = 1.3), guide = "none") +
    facetas + labs(title = titulo, x = eje) + tema
  if (log) g + scale_x_log10(breaks = c(0.6, 0.7, 0.8, 0.9, 1, 1.1, 1.2), limits = lim_r) else g + scale_x_continuous(breaks = scales::breaks_extended(n = 3), expand = expansion(mult = 0.1))
}
lim_r <- c(min(0.68, 0.98 * min(d$conf.low_razon)), max(1.05, 1.02 * max(d$conf.high_razon)))
g <- etiquetas + col_texto("t_sis", "With SIS\n(observed)") + col_texto("t_po", "Without SIS\n(estimated)") + col_texto("t_dif", "Difference\n(95% CI)") +
  bigotes("estimate_diferencia", "conf.low_diferencia", "conf.high_diferencia", 0, "Absolute effect", "Difference (with SIS minus without SIS)") +
  col_texto("t_rat", "Ratio\n(95% CI)") +
  bigotes("estimate_razon", "conf.low_razon", "conf.high_razon", 1, "Relative effect", "Ratio (log scale)", log = TRUE) +
  plot_layout(nrow = 1, widths = c(27, 12, 13, 33, 32, 26, 29))
dir.create("outputs/figures", showWarnings = FALSE, recursive = TRUE)
ancho <- as.numeric(Sys.getenv("FIG_ANCHO_MM", "190")); alto <- 125
ggsave("outputs/figures/forest_efectos.pdf", g, width = ancho, height = alto, units = "mm", device = cairo_pdf)
ggsave("outputs/figures/forest_efectos.png", g, width = ancho, height = alto, units = "mm", dpi = 600, device = ragg::agg_png, bg = "white")
ggsave("outputs/figures/forest_efectos.tiff", g, width = ancho, height = alto, units = "mm", dpi = 1000, device = ragg::agg_tiff, bg = "white",
       compression = "lzw")
message("forest plot listo")
