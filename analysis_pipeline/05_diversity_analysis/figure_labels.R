# Consistent labels in all saved figures (revision after review, R1/R2).
#
# 1) Design names: the scripts use the Wallacei names {generation;individual} internally (e.g. {49;3}, all
#    designs are from the last generation, 49). In the figures they are shown as in the main text:
#       H_3  = design 3 of the human-only optimization
#       P_3  = design 3 of the plant-only optimization
#       PH_3 = design 3 of the combined (plant + human) optimization
#    Set `design_prefix` ("H_", "P_" or "PH_") before sourcing this file.
# 2) Window-to-wall ratio: shown as WWR (as in the main text) instead of the internal KPI name W2W
#    (also in the design variables nW2W, eW2W, sW2W, wW2W -> nWWR, ...).
#
# The data, tables and file names keep the internal names; only the text drawn in the figures is changed.
# This is done by masking ggsave(): the plot is converted to a grob, and every text label in it (axis
# labels, titles, legends, facet strips, geom_text labels) is relabelled before saving.

if (!exists("design_prefix")) design_prefix <- "PH_"

relabel_text <- function(x, prefix = design_prefix) {
  x <- gsub("\\{49;(\\d+)\\}", paste0(prefix, "\\1"), x)
  x <- gsub("alternative_49_(\\d+)", paste0(prefix, "\\1"), x)   # facet titles of the per-design panels
  gsub("W2W", "WWR", x, fixed = TRUE)
}

relabel_grob <- function(g, prefix = design_prefix) {
  if (!is.null(g$label) && is.character(g$label)) g$label <- relabel_text(g$label, prefix)
  if (inherits(g, "textrepeltree") && is.character(g$lab)) g$lab <- relabel_text(g$lab, prefix)  # ggrepel labels
  if (inherits(g, "gTree") && length(g$children) > 0) {
    for (i in seq_along(g$children)) g$children[[i]] <- relabel_grob(g$children[[i]], prefix)
  }
  if (!is.null(g$grobs) && length(g$grobs) > 0) {
    for (i in seq_along(g$grobs)) g$grobs[[i]] <- relabel_grob(g$grobs[[i]], prefix)
  }
  g
}

ggsave <- function(filename, plot = ggplot2::last_plot(), ...) {
  g <- if (inherits(plot, "patchwork")) patchwork::patchworkGrob(plot)
       else if (inherits(plot, "ggplot")) ggplot2::ggplotGrob(plot)
       else plot
  ggplot2::ggsave(filename, plot = relabel_grob(g), ...)
}
