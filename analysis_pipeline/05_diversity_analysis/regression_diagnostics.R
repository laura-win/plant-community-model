# Diagnostic plots for linear regressions (sourced by the Stage 5 scripts).
#
# Visual check of the model assumptions with the four standard diagnostic plots of an lm() fit:
#   - Residuals vs fitted  -> linearity (no curve) and equal variance (even band around 0)
#   - Normal Q-Q           -> normality of the residuals (points close to the line)
#   - Scale-location       -> equal variance (flat line, even spread)
#   - Residuals vs leverage with Cook's distance -> influential designs (points beyond the 0.5/1 lines)
# Independence is not assessed: the designs of a Pareto front have no natural order.
#
# check_lm(model, file, title, ids)          one model, 2 x 2 panels
# check_lm_grid(models, file, title, ids)    several models (named list), one row of 4 panels per model
# `ids` = design IDs ({generation;individual}) in the order of the observations of the fit; the most
# extreme points in the plots are then labelled with their design ID instead of the row number.
# The figures are saved to figures/S7/ (Supplementary Material S7).

dir.create("figures/S7", recursive = TRUE, showWarnings = FALSE)

lab_ids <- function(ids) if (exists("relabel_text")) relabel_text(ids) else ids  # P_3 / PH_3 (figure_labels.R)

check_lm <- function(model, file, title = "", ids = NULL) {
  if (is.null(ids)) ids <- names(residuals(model))
  ids <- lab_ids(ids)
  png(file, width = 8, height = 8, units = "in", res = 300)
  par(mfrow = c(2, 2), oma = c(0, 0, 2, 0))
  plot(model, which = c(1, 2, 3, 5), labels.id = ids,
       sub.caption = paste0(title, " (n = ", nobs(model), ")"))
  dev.off()
  invisible(model)
}

check_lm_grid <- function(models, file, title = "", ids = NULL) {
  png(file, width = 14, height = 3.6 * length(models) + 0.6, units = "in", res = 300)
  par(mfrow = c(length(models), 4), oma = c(0, 4, 3, 0), mar = c(4.5, 4.5, 3, 1))
  for (nm in names(models)) {
    lab <- if (!is.null(ids[[nm]])) lab_ids(ids[[nm]]) else names(residuals(models[[nm]]))
    plot(models[[nm]], which = c(1, 2, 3, 5), labels.id = lab, sub.caption = "", caption = list(
      "Residuals vs Fitted", "Q-Q Residuals", "Scale-Location", "", "Residuals vs Leverage"))
    mtext(paste0(lab_ids(nm), " (n = ", nobs(models[[nm]]), ")"), side = 2, outer = TRUE, line = 1.5,
          at = 1 - (match(nm, names(models)) - 0.5) / length(models), cex = 0.9)
  }
  mtext(lab_ids(title), outer = TRUE, line = 1, cex = 1.2, font = 2)
  dev.off()
  invisible(models)
}

# sensitivity_lm(model, data, id_col, file): refits the model without the design with the largest
# Cook's distance and writes one table row (all designs vs. without that design) to `file`.
# No design is excluded from the main analysis; this only shows whether a single design drives the result.
# With diag_file, the diagnostic plots of the refitted model are saved as well (check_lm()).
sensitivity_lm <- function(model, data, id_col, file, diag_file = NULL, diag_title = "") {
  cd   <- cooks.distance(model)
  used <- as.integer(names(cd))            # rows of `data` used in the fit
  i    <- which.max(cd)
  data <- as.data.frame(data)
  m2   <- update(model, data = data[setdiff(used, used[i]), , drop = FALSE])
  s1   <- summary(model)$coefficients
  s2   <- summary(m2)$coefficients
  out  <- data.frame(
    formula                 = deparse(formula(model)),
    n                       = nobs(model),
    slope                   = s1[2, 1],
    slope_se                = s1[2, 2],
    slope_p                 = s1[2, 4],
    r_squared               = summary(model)$r.squared,
    most_influential_design = data[[id_col]][used[i]],
    max_cooks_distance      = unname(cd[i]),
    n_without_it            = nobs(m2),
    slope_without_it        = s2[2, 1],
    slope_p_without_it      = s2[2, 4]
  )
  writexl::write_xlsx(out, file)
  if (!is.null(diag_file)) {
    check_lm(m2, diag_file, paste0(diag_title, ", without ", data[[id_col]][used[i]]),
             ids = data[[id_col]][setdiff(used, used[i])])
  }
  # data of the fit, with the influential design marked (used for Figure S7-6 in sd_kpis_vs_richness.R)
  fit_data <- model.frame(model)
  fit_data$design <- data[[id_col]][used]
  fit_data$most_influential <- seq_len(nrow(fit_data)) == i
  write.csv(fit_data, sub("\\.xlsx$", "_data.csv", file), row.names = FALSE)
  print(out)
  invisible(out)
}

# sequential_sensitivity(model, data, id_col, steps, file, xlsx, title): removes the design with the
# largest Cook's distance, refits, and repeats `steps` times. Saves the diagnostic plots of all refits
# (one row per step, check_lm_grid()) and a table of slope and p after each step.
sequential_sensitivity <- function(model, data, id_col, steps, file, xlsx, title = "") {
  data    <- as.data.frame(data)
  used    <- as.integer(names(cooks.distance(model)))
  current <- data[used, , drop = FALSE]
  removed <- character(0)
  fits    <- list()
  fit_ids <- list()
  rows    <- list()
  m <- model
  for (k in seq_len(steps)) {
    cd      <- cooks.distance(m)
    i       <- which.max(cd)
    removed <- c(removed, current[[id_col]][i])
    current <- current[-i, , drop = FALSE]
    m       <- update(model, data = current)
    s       <- summary(m)$coefficients
    label   <- paste0("Without ", paste(removed, collapse = ", "))
    fits[[label]] <- m
    fit_ids[[label]] <- current[[id_col]]
    rows[[k]] <- data.frame(
      step = k, removed = paste(removed, collapse = ", "), n = nobs(m),
      slope = s[2, 1], slope_se = s[2, 2], slope_p = s[2, 4], r_squared = summary(m)$r.squared,
      next_most_influential = current[[id_col]][which.max(cooks.distance(m))],
      next_max_cooks_distance = max(cooks.distance(m))
    )
  }
  check_lm_grid(fits, file, title, ids = fit_ids)
  out <- do.call(rbind, rows)
  writexl::write_xlsx(out, xlsx)
  print(out)
  invisible(out)
}
