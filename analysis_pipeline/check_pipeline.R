# =============================================================================
# check_pipeline.R
#
# Runs the scripts of the analysis pipeline one after another and reports
#   (1) whether each script runs with the files in this repository, and
#   (2) whether the files it writes are identical to the files provided.
#
# Everything runs in a temporary copy of analysis_pipeline/, so the files in
# the repository are never overwritten.
#
# Usage (from the analysis_pipeline/ folder):
#   Rscript check_pipeline.R              # all scripts that can run with the provided files
#   Rscript check_pipeline.R --nmds       # additionally the four NMDS runs (slow, several GB)
#   Rscript check_pipeline.R --raw        # additionally calculate_diversity (needs the raw model
#                                         # output from Zenodo in 04_.../raster/*/OUT/)
#   Rscript check_pipeline.R --keep       # keep the temporary copy for inspection
#
# A report is written to check_report.md (in analysis_pipeline/).
# =============================================================================

args      <- commandArgs(trailingOnly = TRUE)
with_nmds <- "--nmds" %in% args
with_raw  <- "--raw"  %in% args
keep      <- "--keep" %in% args

repo <- normalizePath(".", winslash = "/")
if (!file.exists(file.path(repo, "check_pipeline.R"))) stop("Run this script from the analysis_pipeline/ folder.")

for (p in c("knitr", "readxl")) if (!requireNamespace(p, quietly = TRUE)) stop("Package needed for the check: ", p)

# ---- 1. Fresh copy --------------------------------------------------------
work <- file.path(normalizePath(dirname(tempdir()), winslash = "/"), "plant_pipeline_check")  # outside the R session temp dir, so --keep works
unlink(work, recursive = TRUE)
dir.create(work)
invisible(file.copy(list.files(repo, full.names = TRUE, all.files = FALSE), work, recursive = TRUE))

# Prerequisite documented in the README: the ordination scripts read the
# Stage 4 outputs from beta_paper1_input/
ord_in <- file.path(work, "05_diversity_analysis", "ordination", "beta_paper1_input")
invisible(file.copy(file.path(work, "04_plant_model_simulation", "outputs", c("R13_raster.Rds", "R51_raster.Rds")), ord_in))

Sys.sleep(1); t_start <- Sys.time()  # files modified after this were written by the scripts

logdir <- file.path(work, "_logs")
dir.create(logdir)

# ---- 2. Scripts to run ----------------------------------------------------
# type "skip" = cannot run with the files in this repository (reason given)
scripts <- list(
  list("01_parametrization_and_pfg_extraction", "extract_PFGs_cleaned_version_2.Rmd",   "skip", "needs unpublished PFG data (Culshaw & Calbi, in prep.)"),
  list("01_parametrization_and_pfg_extraction", "Parametrization_default_values.Rmd",   "skip", "needs unpublished PFG data (Culshaw & Calbi, in prep.)"),
  list("01_parametrization_and_pfg_extraction", "extract_PFGs_cleaned_version_T19.Rmd", "skip", "needs eunis_with_species_names_TPL.rds (contains unpublished PFG traits)"),
  list("01_parametrization_and_pfg_extraction", "Parametrization_try_out_max_shading.Rmd", "skip", "needs unpublished PFG data (Culshaw & Calbi, in prep.)"),
  list("01_parametrization_and_pfg_extraction", "Parametrization_after_grenoble_january_2024_combine_PFGs_R13_R51_T19_mean.Rmd", "skip", "needs unpublished PFG data (Culshaw & Calbi, in prep.)"),
  list("02_parametrization_model", "make_plots.Rmd", "run", ""),
  list("04_plant_model_simulation", "create_inputs_mod_for_plantmodel_v_1_0_2_raster.Rmd", "run", ""),
  list("04_plant_model_simulation", "create_controlfiles_for_plantmodel_v_1_0_2_paper_1_raster.Rmd", "run", ""),
  list("04_plant_model_simulation", "calculate_diversity_indices_raster-11-11-25.R",
       if (with_raw) "run" else "skip", "needs the raw model output from Zenodo (run with --raw)"),
  list("05_diversity_analysis", "diversity_and_building_characteristics_human.Rmd", "run", ""),
  list("05_diversity_analysis", "diversity_and_building_characteristics_combined_plant_and_human.Rmd", "run", ""),
  list("05_diversity_analysis", "diversity_and_building_characteristics_plant.Rmd", "run", ""),
  list("05_diversity_analysis", "sd_kpis_vs_richness.R", "run", "")
)
ord <- "05_diversity_analysis/ordination"
for (r in c("grassland_only_plant", "forest_fringe_only_plant", "grassland", "forest_fringe")) {
  scripts[[length(scripts) + 1]] <- list(ord, paste0("beta_paper1_monoMDS_", r, ".R"),
                                         if (with_nmds) "run" else "skip", "NMDS run: slow, several GB of memory (run with --nmds)")
}
for (r in c("grassland_only_plant", "forest_fringe_only_plant", "grassland", "forest_fringe")) {
  scripts[[length(scripts) + 1]] <- list(ord, paste0("beta_paper1_monoMDS_", r, "_make_plots.R"), "run", "")
}

# On the HPC the ordination outputs were moved into beta_paper1_output/<run>/ by the batch scripts
ord_run_dir <- c(grassland_only_plant = "only_plant_grassland", forest_fringe_only_plant = "only_plant_forest_fringe",
                 grassland = "equal_grassland", forest_fringe = "equal_forest_fringe")

# ---- 3. Run ---------------------------------------------------------------
run_one <- function(folder, file) {
  wd  <- file.path(work, folder)
  log <- file.path(logdir, paste0(sub("\\.(R|Rmd)$", "", file), ".log"))
  code <- if (grepl("\\.Rmd$", file)) {
    sprintf("knitr::purl('%s', output = '_purled.R', quiet = TRUE); src <- '_purled.R'", file)
  } else sprintf("src <- '%s'", file)
  # non-interactive stand-ins for View() and graphics devices
  expr <- paste0("setwd('", wd, "'); ", code, "; View <- function(...) invisible(NULL); options(rgl.useNULL = TRUE); ",
                 "pdf(NULL); source(src, echo = FALSE)")
  t0 <- Sys.time()
  status <- system2(file.path(R.home("bin"), "Rscript"), c("-e", shQuote(expr)), stdout = log, stderr = log,
                    env = character(0), wait = TRUE)
  if (!is.null(attr(status, "status"))) status <- attr(status, "status")
  elapsed <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")))
  unlink(file.path(wd, "_purled.R"))
  txt <- readLines(log, warn = FALSE)
  err <- grep("^Error|^Fehler", txt, value = TRUE)
  err_full <- if (length(err)) { i <- grep("^Error|^Fehler", txt)[1]; paste(txt[i:min(i + 2, length(txt))], collapse = " ") } else ""
  missing <- unique(regmatches(err_full, gregexpr("'[^']+'", err_full))[[1]])
  list(status = if (status == 0) "OK" else if (status == 137) "KILLED (out of memory)" else "FAILED",
       secs = elapsed, error = substr(err_full, 1, 300),
       missing = if (grepl("cannot open|does not exist|No such file|cannot find", err_full)) paste(missing, collapse = ", ") else "")
}

results <- data.frame()
for (s in scripts) {
  folder <- s[[1]]; file <- s[[2]]; type <- s[[3]]; reason <- s[[4]]
  cat(sprintf("%-60s ", file))
  if (type == "skip") {
    cat("SKIPPED\n")
    results <- rbind(results, data.frame(stage = folder, script = file, result = "SKIPPED", secs = NA, note = reason))
    next
  }
  r <- run_one(folder, file)
  cat(sprintf("%s (%ss)\n", r$status, r$secs))
  note <- if (r$status == "OK") "" else if (nzchar(r$missing)) paste("missing file:", r$missing) else r$error
  results <- rbind(results, data.frame(stage = folder, script = file, result = r$status, secs = r$secs, note = note))
  # move NMDS outputs to where the plot scripts read them (as the batch scripts did)
  m <- regmatches(file, regexpr("(?<=monoMDS_).*(?=\\.R$)", file, perl = TRUE))
  if (length(m) && m %in% names(ord_run_dir) && r$status == "OK") {
    dest <- file.path(work, ord, "beta_paper1_output", ord_run_dir[[m]])
    for (f in c("scores_global.Rds", "vectors_global.Rds", "envfit_stats.Rds", "nmds_global.Rds"))
      file.rename(file.path(work, ord, f), file.path(dest, f))
  }
}

# ---- 4. Compare regenerated files with the provided files -------------------
read_any <- function(f) {
  if (grepl("\\.xlsx$", f)) return(as.data.frame(readxl::read_excel(f)))
  if (grepl("\\.Rds$", f, ignore.case = TRUE)) { x <- readRDS(f); return(if (is.data.frame(x)) as.data.frame(x) else x) }
  gsub("\r", "", readLines(f, warn = FALSE))  # text files: ignore Windows/Linux line endings
}
same_content <- function(a, b) {
  if (is.data.frame(a) && is.data.frame(b) && ncol(a) == ncol(b) && nrow(a) == nrow(b)) {
    fix <- function(d) { for (j in seq_along(d)) if (is.factor(d[[j]])) d[[j]] <- as.character(d[[j]]); d[do.call(order, unname(d)), , drop = FALSE] }
    return(isTRUE(all.equal(fix(a), fix(b), check.attributes = FALSE)))  # ignores row order
  }
  isTRUE(all.equal(a, b, check.attributes = FALSE))
}
exts <- "\\.(xlsx|Rds|json|csv)$"
cand <- list.files(work, pattern = exts, recursive = TRUE, ignore.case = TRUE)
cand <- cand[!grepl("^_logs/", cand)]
changed <- cand[file.info(file.path(work, cand))$mtime > t_start]
cmp <- data.frame()
for (f in changed) {
  orig <- file.path(repo, f)
  res <- if (!file.exists(orig)) "new file (not in repository)" else
    tryCatch(if (same_content(read_any(file.path(work, f)), read_any(orig))) "identical" else "DIFFERENT",
             error = function(e) paste("could not compare:", conditionMessage(e)))
  cmp <- rbind(cmp, data.frame(file = f, comparison = res))
}

# ---- 5. Report ------------------------------------------------------------
rep <- c("# Pipeline check", "",
         paste0("Run: ", format(Sys.time(), "%Y-%m-%d %H:%M"), " | ", R.version.string,
                " | ggplot2 ", tryCatch(as.character(packageVersion("ggplot2")), error = function(e) "-")), "",
         "## Scripts", "", "| Stage | Script | Result | Seconds | Note |", "|---|---|---|---|---|",
         sprintf("| %s | `%s` | %s | %s | %s |", results$stage, results$script, results$result,
                 ifelse(is.na(results$secs), "", results$secs), gsub("\\|", "/", results$note)),
         "", "## Regenerated files compared with the files in the repository", "",
         if (nrow(cmp)) c("| File | Comparison |", "|---|---|", sprintf("| `%s` | %s |", cmp$file, cmp$comparison)) else "No files were regenerated.",
         "", paste("Logs:", if (keep) logdir else "(temporary copy removed; run with --keep to inspect the logs)"))
writeLines(rep, file.path(repo, "check_report.md"))

cat("\n"); print(table(results$result))
if (nrow(cmp)) print(table(cmp$comparison))
cat("\nReport written to check_report.md\n")
if (!keep) unlink(work, recursive = TRUE) else cat("Temporary copy kept in:", work, "\n")
