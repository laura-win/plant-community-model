# Diagnostic plots for linear regressions (sourced by the Stage 5 scripts).
#
# Visual check of the model assumptions with the four standard diagnostic plots of an lm() fit:
#   - Residuals vs fitted  -> linearity (no curve) and equal variance (even band around 0)
#   - Normal Q-Q           -> normality of the residuals (points close to the line)
#   - Scale-location       -> equal variance (flat line, even spread)
#   - Residuals vs leverage with Cook's distance -> influential designs (points beyond the 0.5/1 lines)
# Independence is not assessed: the designs of a Pareto front have no natural order.
#
# check_lm(model, file, title)          one model, 2 x 2 panels
# check_lm_grid(models, file, title)    several models (named list), one row of 4 panels per model
# The figures are saved to figures/S7/ (Supplementary Material S7).

dir.create("figures/S7", recursive = TRUE, showWarnings = FALSE)

check_lm <- function(model, file, title = "") {
  png(file, width = 8, height = 8, units = "in", res = 300)
  par(mfrow = c(2, 2), oma = c(0, 0, 2, 0))
  plot(model, which = c(1, 2, 3, 5), sub.caption = paste0(title, " (n = ", nobs(model), ")"))
  dev.off()
  invisible(model)
}

check_lm_grid <- function(models, file, title = "") {
  png(file, width = 14, height = 3.6 * length(models) + 0.6, units = "in", res = 300)
  par(mfrow = c(length(models), 4), oma = c(0, 4, 3, 0), mar = c(4.5, 4.5, 3, 1))
  for (nm in names(models)) {
    plot(models[[nm]], which = c(1, 2, 3, 5), sub.caption = "", caption = list(
      "Residuals vs Fitted", "Q-Q Residuals", "Scale-Location", "", "Residuals vs Leverage"))
    mtext(paste0(nm, " (n = ", nobs(models[[nm]]), ")"), side = 2, outer = TRUE, line = 1.5,
          at = 1 - (match(nm, names(models)) - 0.5) / length(models), cex = 0.9)
  }
  mtext(title, outer = TRUE, line = 1, cex = 1.2, font = 2)
  dev.off()
  invisible(models)
}
