# Diagnostics for the linear regressions of Stage 5 (sourced by the Stage 5 scripts).
#
# check_lm(model, name, sup) does two things for one lm() fit:
#   1) saves a figure with the four standard diagnostic plots to
#      figures/regression_diagnostics/<name>.png
#        - Residuals vs fitted  -> linearity (no curve) and equal variance (even band)
#        - Normal Q-Q           -> normality of the residuals (points on the line)
#        - Scale-location       -> equal variance (flat line, even spread)
#        - Residuals vs leverage with Cook's distance -> influential designs
#   2) returns one table row with the formal tests:
#        - Shapiro-Wilk test of the residuals (normality; p > 0.05 = no evidence against normality)
#        - Breusch-Pagan test (homoscedasticity; p > 0.05 = no evidence of unequal variance)
#        - Ramsey RESET test (linearity; p > 0.05 = no evidence that a curved relationship fits better)
#        - maximum Cook's distance (> 1, or > 4/n as a stricter rule of thumb, marks influential points)
# Independence is not tested: the designs of a Pareto front have no natural order
# (no time or space sequence), so a Durbin-Watson test would depend on an arbitrary order.

library(lmtest)
library(sandwich)

dir.create("figures/regression_diagnostics", recursive = TRUE, showWarnings = FALSE)

check_lm <- function(model, name, reported_in = "") {
  n <- nobs(model)
  png(file.path("figures/regression_diagnostics", paste0(name, ".png")),
      width = 8, height = 8, units = "in", res = 300)
  par(mfrow = c(2, 2), oma = c(0, 0, 2, 0))
  plot(model, which = c(1, 2, 3, 5), sub.caption = paste0(name, " (n = ", n, ")"))
  dev.off()

  res <- residuals(model)
  sw  <- if (n >= 3 && n <= 5000 && stats::sd(res) > 0) shapiro.test(res)$p.value else NA
  bp  <- tryCatch(bptest(model)$p.value, error = function(e) NA)
  rs  <- tryCatch(resettest(model, power = 2:3, type = "fitted")$p.value, error = function(e) NA)
  cd  <- max(cooks.distance(model), na.rm = TRUE)
  s   <- summary(model)

  # Robustness checks, useful when an assumption is not met:
  #  - slope p-value with heteroscedasticity-robust (HC3) standard errors
  #  - Spearman rank correlation (no assumption of linearity or normality)
  #  - slope and p-value refitted without the most influential design (largest Cook's distance)
  mf  <- model.frame(model)
  hc3 <- tryCatch(coeftest(model, vcov. = sandwich::vcovHC(model, type = "HC3"))[2, 4], error = function(e) NA)
  sp  <- suppressWarnings(cor.test(mf[[1]], mf[[2]], method = "spearman"))
  m2  <- update(model, data = mf[-which.max(cooks.distance(model)), , drop = FALSE])
  s2  <- summary(m2)

  data.frame(
    model             = name,
    formula           = deparse(formula(model)),
    reported_in       = reported_in,
    n                 = n,
    slope             = unname(coef(model)[2]),
    slope_p           = unname(s$coefficients[2, 4]),
    r_squared         = s$r.squared,
    shapiro_p         = sw,
    breusch_pagan_p   = bp,
    reset_p           = rs,
    max_cooks_d       = cd,
    slope_p_robust_hc3       = hc3,
    spearman_rho             = unname(sp$estimate),
    spearman_p               = sp$p.value,
    slope_without_most_infl  = unname(coef(m2)[2]),
    slope_p_without_most_infl = unname(s2$coefficients[2, 4]),
    normality_ok      = !is.na(sw) && sw > 0.05,
    equal_variance_ok = !is.na(bp) && bp > 0.05,
    linearity_ok      = !is.na(rs) && rs > 0.05,
    no_influential_pt = cd < 1
  )
}
