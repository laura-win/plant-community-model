# Figure: plant community compositions of the Pareto-front designs (main text)
#
# Bar height = number of vegetated shading x soil-depth combinations of a design (each combination
# counted once, regardless of how many planters share it), split by community composition.
# Colour encodes the composition's depth x light class (hue = soil depth, lightness = light level);
# compositions occurring at two soil depths (F10-25l, F50-100l) get the hue halfway between both depths.
# Compositions of the same class (variants a, b, c) are distinguished by hatching.
#
# Input (written by the plant-only and combined scripts, run them first):
#   plant_only_results/composition_bars_{grassland,forest_fringe}.rds
#   combined_human_and_plants_results/composition_bars_{grassland,forest_fringe}.rds
# Output:
#   figures/main/Figure_compositions.png

suppressMessages({library(ggplot2); library(dplyr); library(cowplot)})

# ---- colours: hue = soil depth, lightness = light level (h light, m medium, l dark) ----------
# compositions spanning two depths (e.g. F50-100l) get the hue halfway between both depths
hue   <- c("10" = 85, "25" = 40, "50" = 250, "100" = 135)
light <- c(h = 80, m = 55, l = 32)
id_pat <- "^[GF]([0-9]+)(-([0-9]+))?([hml])_?([abc]?)$"
# groups: [2] first depth, [4] second depth ("" if none), [5] light level, [6] variant
class_col <- function(cl) {
  m <- regmatches(cl, regexec(id_pat, cl))[[1]]
  if (length(m) == 0) stop("Unknown composition name: ", cl)
  h <- if (m[4] == "") hue[[m[2]]] else mean(c(hue[[m[2]]], hue[[m[4]]]))
  hcl(h = h, c = if (m[5] == "h") 50 else 60, l = light[[m[5]]])
}
# order: deep -> shallow (by the first depth), then h -> m -> l, then variant
id_order <- function(ids) {
  m <- regmatches(ids, regexec(id_pat, ids))
  key <- sapply(m, function(z) sprintf("%03d%d%s", as.integer(z[2]), match(z[5], c("h", "m", "l")), z[6]))
  ids[order(-as.numeric(substr(key, 1, 3)), substr(key, 4, 5))]
}

# ---- hatching of variant b (one direction) and c (both directions), clipped to each bar segment --
hatch <- function(rr, sign, sl, gap) {
  if (nrow(rr) == 0) return(NULL)
  do.call(rbind, lapply(seq_len(nrow(rr)), function(i) {
    q <- rr[i, ]; w <- q$xmax - q$xmin
    do.call(rbind, lapply(seq(q$ymin - sl * w, q$ymax + sl * w, by = gap), function(c0) {
      f  <- function(x) c0 + sign * sl * (x - q$xmin)
      xs <- sort(c(q$xmin, q$xmax, q$xmin + sign * (q$ymin - c0) / sl, q$xmin + sign * (q$ymax - c0) / sl))
      xa <- max(q$xmin, min(xs[2], xs[3])); xb <- min(q$xmax, max(xs[2], xs[3]))
      if (xb <= xa) return(NULL)
      ya <- f(xa); yb <- f(xb)
      if (min(ya, yb) < q$ymin - 1e-9 || max(ya, yb) > q$ymax + 1e-9) return(NULL)
      data.frame(x = xa, y = ya, xend = xb, yend = yb)
    }))
  }))
}

panel <- function(file, title) {
  x <- readRDS(file)
  d <- x$d
  d$id <- if ("matched_community_id" %in% names(d)) d$matched_community_id else d$community_id
  d$building_renamed_2 <- droplevels(factor(d$building_renamed_2))
  lv  <- levels(d$building_renamed_2)
  ids <- id_order(unique(as.character(d$id)))
  cls <- unique(sub("_[abc]$", "", ids))
  r <- d %>%
    mutate(id = factor(id, levels = ids), cls = factor(sub("_[abc]$", "", as.character(id)), levels = cls),
           xi = match(as.character(building_renamed_2), lv)) %>%
    arrange(xi, desc(id)) %>% group_by(xi) %>%
    mutate(ymax = cumsum(n_cells), ymin = ymax - n_cells) %>% ungroup() %>%
    mutate(xmin = xi - 0.4, xmax = xi + 0.4, var = sub("^.*?([abc]?)$", "\\1", as.character(id)))
  lab <- r %>% group_by(xi) %>% summarise(tot = max(ymax), n = first(n_unique), .groups = "drop")
  top <- max(r$ymax); sl <- top / 6; gap <- top / 45
  hb <- rbind(hatch(filter(r, var %in% c("b", "c")), 1, sl, gap), hatch(filter(r, var == "c"), -1, sl, gap))

  ggplot(r) +
    geom_rect(aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = cls), colour = "white", linewidth = 0.25) +
    { if (!is.null(hb)) geom_segment(data = hb, aes(x = x, y = y, xend = xend, yend = yend), colour = "white", linewidth = 0.35) } +
    geom_text(data = lab, aes(xi, tot, label = n), vjust = -0.4, size = 2.6, colour = "grey25") +
    scale_x_continuous(breaks = seq_along(lv), labels = lv, expand = expansion(add = 0.6)) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.08))) +
    scale_fill_manual(values = setNames(sapply(cls, class_col), cls), name = NULL, drop = FALSE,
                      labels = function(x) gsub("-", "\u2013", x)) +
    labs(title = title, x = NULL, y = "Vegetated shading \u00d7\nsoil-depth combinations") +
    theme_minimal(base_size = 9) +
    theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank(),
          axis.text.x = element_text(angle = 90, vjust = 0.5, hjust = 1, size = 7),
          legend.key.size = unit(9, "pt"), legend.text = element_text(size = 7.5),
          plot.title = element_text(size = 10, face = "bold"))
}

# ---- key for the variants (same hatching as in the bars) ------------------------------------
up <- function(c0) data.frame(x = pmax(0, -c0), y = pmax(0, c0), xend = pmin(1, 1 - c0), yend = pmin(1, 1 + c0))
dn <- function(c0) data.frame(x = pmax(0, c0 - 1), y = c0 - pmax(0, c0 - 1), xend = pmin(1, c0), yend = c0 - pmin(1, c0))
sw <- data.frame(k = 1:3, lab = c("a, or only variant", "b", "c"))
segs <- rbind(transform(up(seq(-0.75, 0.75, 0.25)), k = 2), transform(up(seq(-0.75, 0.75, 0.25)), k = 3),
              transform(dn(seq(0.25, 1.75, 0.25)), k = 3))
segs <- do.call(rbind, lapply(1:3, function(k) {
  s <- segs[segs$k == k, ]; o <- -(k - 1) * 1.6; s$y <- s$y + o; s$yend <- s$yend + o; s }))
var_key <- ggplot() +
  geom_rect(data = sw, aes(xmin = 0, xmax = 1, ymin = -(k - 1) * 1.6, ymax = -(k - 1) * 1.6 + 1), fill = "grey55") +
  geom_segment(data = segs, aes(x = x, y = y, xend = xend, yend = yend), colour = "white", linewidth = 0.5) +
  geom_text(data = sw, aes(x = 1.4, y = -(k - 1) * 1.6 + 0.5, label = lab), hjust = 0, size = 2.5) +
  annotate("text", x = 0, y = 1.9, label = "Variant", hjust = 0, size = 2.8) +
  coord_fixed(xlim = c(0, 7), ylim = c(-4, 2.4)) + theme_void()

row <- function(a, b) {
  leg <- get_plot_component(b + theme(legend.position = "right"), "guide-box-right", return_all = TRUE)
  if (is.list(leg) && !inherits(leg, "grob")) leg <- leg[[which(!sapply(leg, inherits, "zeroGrob"))[1]]]
  side <- plot_grid(ggdraw(leg), var_key, ncol = 1, rel_heights = c(1, 0.7))
  plot_grid(a + theme(legend.position = "none"), b + theme(legend.position = "none"), side,
            nrow = 1, rel_widths = c(1, 1, 0.27))
}

pA <- panel("plant_only_results/composition_bars_grassland.rds", "A  Plant-only, grassland")
pB <- panel("combined_human_and_plants_results/composition_bars_grassland.rds", "B  Combined, grassland")
pC <- panel("plant_only_results/composition_bars_forest_fringe.rds", "C  Plant-only, forest fringe")
pD <- panel("combined_human_and_plants_results/composition_bars_forest_fringe.rds", "D  Combined, forest fringe")

fig <- plot_grid(row(pA, pB), row(pC, pD), ncol = 1)
dir.create(file.path("figures", "main"), recursive = TRUE, showWarnings = FALSE)
ggsave(file.path("figures", "main", "Figure_compositions.png"), fig, width = 10.5, height = 6.3, dpi = 600,
       bg = "white", device = ragg::agg_png)
