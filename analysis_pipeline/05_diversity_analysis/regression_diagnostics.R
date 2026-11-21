# Diagnostic plots for the linear regressions reported in the paper (sourced by the Stage 5 scripts).
#
# check_lm(model, name, reported_in) saves the four standard diagnostic plots of one lm() fit to
# figures/regression_diagnostics/<name>.png, for a visual check of the model assumptions:
#   - Residuals vs fitted  -> linearity (no curve) and equal variance (even band around 0)
#   - Normal Q-Q           -> normality of the residuals (points close to the line)
#   - Scale-location       -> equal variance (flat line, even spread)
#   - Residuals vs leverage with Cook's distance -> influential designs (points beyond the 0.5/1 lines)
# Independence is not assessed: the designs of a Pareto front have no natural order.

dir.create("figures/regression_diagnostics", recursive = TRUE, showWarnings = FALSE)

check_lm <- function(model, name, reported_in = "") {
  png(file.path("figures/regression_diagnostics", paste0(name, ".png")),
      width = 8, height = 8, units = "in", res = 300)
  par(mfrow = c(2, 2), oma = c(0, 0, 2, 0))
  plot(model, which = c(1, 2, 3, 5),
       sub.caption = paste0(name, " (n = ", nobs(model), "; ", reported_in, ")"))
  dev.off()
  invisible(model)
}
