# Challenge Project: Sports Data ------------------------------------------
# CIS-3901 · Challenge Project
# Script: scripts/cp_sports.R
# Report: reports/cp_sports_report.qmd
# Slides: presentations/cp_sports_slides.qmd
#
# Edit the code in the script. The report and the slides only read it.
# Your words (questions, findings, limits) live in the report and the slides.
#
# How to work
# - Run section by section: select a section's lines, then Ctrl/Cmd + Enter.
# - No PASS / TO DO checks here: the checklist on the project page is your
#   check.
# - The script runs as is from day one. Figures you haven't made yet are
#   NULL and show "Not done yet.", so your report and slides render before
#   you start.
# - If R restarted and an object is "not found": run the script from the top
#   (Ctrl/Cmd + Shift + Enter).
# - Keep the "## ---- name ----" lines as they are: the report and the
#   slides read the code by those names.
# - Keep the code chunks in the report and the slides empty. On render, each
#   one runs this script's code: code typed into them is ignored.
# - Your data file: data/sports.csv (the same file as GP13).

## ---- setup ----
library(tidyverse)

# Colors that color-blind viewers can tell apart
options(
  ggplot2.discrete.fill = function() scale_fill_viridis_d(end = 0.8),
  ggplot2.discrete.colour = function() scale_color_viridis_d(end = 0.8)
)


# 0 · Setup (run first) -----------------------------------------------------
# Prepared helpers: run them, no need to change or read them.

## ---- helpers ----
# Your data file must be at data/sports.csv (project page). If it is in
# the top folder, in data/tidy/ or data/sports/, or renamed by a download
# (e.g. "sports (1).csv"), this moves it into data/ and says so.
put_in_place <- function(file) {
  target <- file.path("data", file)
  if (file.exists(target)) return(invisible(TRUE))
  stem <- sub(".csv", "", file, fixed = TRUE)
  renamed <- list.files(c(".", "data", "data/tidy", "data/sports"),
                        pattern = paste0("^", stem, " ?\\([0-9]+\\)\\.csv$"),
                        full.names = TRUE)
  found <- c(file.path(c("data/tidy", "data/sports"), file), file, renamed)
  found <- found[file.exists(found)]
  if (length(found) > 0) {
    dir.create("data", showWarnings = FALSE)
    file.rename(found[1], target)
    message("Moved ", sub("^\\./", "", found[1]), " to ", target, ".")
    return(invisible(TRUE))
  }
  stop("Can't find ", target, ". In the Files pane, open the data folder, ",
       "click Upload, and choose your file; it must be named exactly ",
       file, " (project page).", call. = FALSE)
}
# A file saved again by a spreadsheet app can end up with each whole row in
# the first column and the other columns mostly empty. If so, get a fresh
# copy instead of fixing it by hand.
looks_damaged <- function(d) {
  ncol(d) < 3 ||
    (mean(grepl(",", d[[1]], fixed = TRUE)) > 0.5 &&
       mean(is.na(d[[ncol(d)]])) > 0.5)
}

# show_plot(): a figure, or "Not done yet." while it is still NULL.
show_plot <- function(p) {
  if (inherits(p, c("ggplot", "htmlwidget"))) p else cat("Not done yet.\n")
}

# Your columns: name, type, how many different values, how many missing.
# No values are printed: your report is public.
show_columns <- function(d) {
  tibble(
    column = names(d),
    type = map_chr(d, function(x) class(x)[1]),
    values = map_int(d, n_distinct),
    missing = map_int(d, function(x) sum(is.na(x)))
  ) %>%
    print(n = Inf)
}

# show_change(before, after, group): what a data move did. Prints the rows
# before -> after and, with group = a column, the n in each group before and
# after (a group that disappears shows 0). Use it after each data move.
# Example: show_change(move1, move2, group = some_column)
show_change <- function(before, after, group = NULL) {
  removed <- nrow(before) - nrow(after)
  cat("Rows: ", format(nrow(before), big.mark = ","), " -> ",
      format(nrow(after), big.mark = ","),
      if (removed > 0) paste0(" (", format(removed, big.mark = ","),
                              " removed)"),
      if (removed < 0) paste0(" (", format(-removed, big.mark = ","),
                              " added)"),
      "\n", sep = "")
  g <- substitute(group)
  if (is.null(g)) return(invisible(NULL))
  col <- if (is.character(g)) g else deparse(g)
  n_by <- function(d, name) {
    if (!col %in% names(d)) return(NULL)
    d %>%
      count(group = as.character(.data[[col]]), name = name)
  }
  n_before <- n_by(before, "before")
  n_after <- n_by(after, "after")
  if (is.null(n_before) && is.null(n_after)) {
    cat("No column named", col, "before or after.\n")
    return(invisible(NULL))
  }
  if (is.null(n_before)) {
    cat(col, "is a new column: n in each group after.\n")
    out <- n_after
  } else if (is.null(n_after)) {
    cat(col, "was removed: n in each group before.\n")
    out <- n_before
  } else {
    out <- full_join(n_before, n_after, by = "group") %>%
      mutate(
        before = replace_na(before, 0L),
        after = replace_na(after, 0L),
        change = after - before
      )
  }
  out %>%
    rename(!!col := group) %>%
    print(n = 30)
  invisible(NULL)
}

# color_check(): can every reader tell your colors apart? We simulate how
# the plotted colors look to readers with three types of color blindness,
# then measure how far apart the two closest colors are (delta E, CIELAB).
# Bigger is easier to tell apart; 20 is the course's line for clearly
# different. Simulation: Machado, Oliveira & Fernandes (2009), severity 1.
# The red-green simulations come from a validated model; the blue-yellow
# one is an approximation.
cvd_matrices <- list(
  "Red-green (deuteranopia)" = matrix(c(
    0.367322, 0.860646, -0.227968,
    0.280085, 0.672501, 0.047413,
    -0.011820, 0.042940, 0.968881), 3, byrow = TRUE),
  "Red-green (protanopia)" = matrix(c(
    0.152286, 1.052583, -0.204868,
    0.114503, 0.786281, 0.099216,
    -0.003882, -0.048116, 1.051998), 3, byrow = TRUE),
  "Blue-yellow (approximate)" = matrix(c(
    1.255528, -0.076749, -0.178779,
    -0.078411, 0.930809, 0.147602,
    0.004733, 0.691367, 0.303900), 3, byrow = TRUE)
)
to_linear <- function(x) {
  ifelse(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055)^2.4)
}
to_srgb <- function(x) {
  x <- pmin(pmax(x, 0), 1)
  ifelse(x <= 0.0031308, 12.92 * x, 1.055 * x^(1 / 2.4) - 0.055)
}
# The simulated colors (one row per color, red, green and blue from 0 to 1)
simulate_colors <- function(colors, cvd) {
  rgb <- t(grDevices::col2rgb(colors)) / 255
  to_srgb(to_linear(rgb) %*% t(cvd))
}
min_delta_e <- function(colors, cvd) {
  lab <- grDevices::convertColor(simulate_colors(colors, cvd),
                                 from = "sRGB", to = "Lab")
  min(dist(lab))
}
# The colors a plot draws for its categories (color or fill)
color_aes <- standardise_aes_names(c("color", "fill"))
plotted_colors <- function(p) {
  if (!inherits(p, "ggplot")) return(character(0))
  scales_used <- ggplot_build(p)$plot$scales
  out <- character(0)
  for (aes_name in color_aes) {
    sc <- scales_used$get_scales(aes_name)
    if (!is.null(sc) && inherits(sc, "ScaleDiscrete")) {
      mapped <- sc$map(sc$get_limits())
      # Missing values are drawn in the scale's na.value, if it has one
      mapped[is.na(mapped)] <- sc$na.value
      out <- c(out, mapped)
    }
  }
  unique(out[!is.na(out)])
}
color_check <- function(p) {
  colors <- plotted_colors(p)
  if (length(colors) < 2) {
    cat("Not done yet: map a column with a few categories to color or",
        "fill,\nwith a different color for each.\n")
    return(invisible(NULL))
  }
  result <- tibble(
    view = names(cvd_matrices),
    smallest_difference = map_dbl(cvd_matrices, function(m) {
      min_delta_e(colors, m)
    }),
    at_least_20 = if_else(smallest_difference >= 20, "Yes", "No")
  ) %>%
    mutate(smallest_difference = round(smallest_difference, 1))
  cat(length(colors), "colors. The red-green simulations come from a",
      "validated model;\nthe blue-yellow one is an approximation.\n")
  if (any(result$at_least_20 == "No")) {
    cat("Below 20: choose a column with fewer categories, group rare ones",
        "with care\n(keep small groups visible and say so), or use",
        "panels.\n")
  }
  result
}

# simulate_plot(p, view): your plot redrawn with each color replaced by the
# same simulated color color_check() measures, so you can see it, not only
# read the numbers. view is one of the three rows of color_check().
simulate_plot <- function(p, view = "Red-green (deuteranopia)") {
  if (!inherits(p, "ggplot")) return(NULL)
  view <- match.arg(view, names(cvd_matrices))
  built <- ggplot_build(p)$plot$scales
  out <- p
  for (aes_name in color_aes) {
    sc <- built$get_scales(aes_name)
    if (is.null(sc) || !inherits(sc, "ScaleDiscrete")) next
    limits <- sc$get_limits()
    limits <- limits[!is.na(limits)]
    simulated <- grDevices::rgb(simulate_colors(sc$map(limits),
                                                cvd_matrices[[view]]))
    new_scale <- sc$clone()
    new_scale$palette <- local({
      values <- set_names(simulated, limits)
      function(n) values
    })
    new_scale$palette.cache <- NULL
    new_scale$n.breaks.cache <- NULL
    if (!is.na(sc$na.value)) {
      new_scale$na.value <- grDevices::rgb(
        simulate_colors(sc$na.value, cvd_matrices[[view]]))
    }
    out <- suppressMessages(out + new_scale)
  }
  out + labs(caption = paste("Simulated:", view))
}

## ---- data ----
put_in_place("sports.csv")

sports <- read_csv("data/sports.csv", show_col_types = FALSE)

if (looks_damaged(sports)) {
  stop("Your data file looks damaged (each row in one column): it may ",
       "have been re-saved by a spreadsheet app. Ask your instructor for a ",
       "fresh copy.", call. = FALSE)
}

# Your columns (name, type, how many different values, how many missing).
# Never put a name, bib, team or judge column in a figure, table or
# slide: those are private people (project page, Privacy).
show_columns(sports)


## ---- about-moves ----
# 1 · Data moves ------------------------------------------------------------
# Make the groups, years or subsets your questions need (project page,
# task 2): mutate() a year or a group, filter(), or lump groups with care.
# - Each move starts from the one before: move1 from sports, move2 from
#   move1, move3 from move2. Unused moves pass the data on unchanged.
# - After each move, run show_change() to print the rows and the n in each
#   group before and after. Never drop or combine a group silently: say
#   what you removed or lumped, and how many rows that was.
# - Fill in "Why my question needs this" for each move you use.
#
# Hints (generic: use the column names in your own summary above)
# - Rates within groups, with n (GP12): count the rows and the share with
#   the outcome in each group, and show both:
#     group_by(group_column) %>%
#       summarize(n = n(), rate = mean(outcome_column == "yes"))
#   then put n in the labels, e.g. paste0(group_column, " (n = ", n, ")").
# - A year from a date: year(date_column) if R reads it as a date;
#   as.numeric(str_sub(date_column, 1, 4)) if it is text or a number such
#   as 20190527.
# - Lumping with care: fct_lump_n(column, n = 5) keeps the 5 largest groups
#   and puts the rest in "Other". Keep small groups visible when you can;
#   if you lump, say which groups and how many rows (show_change() shows
#   it).

## ---- move1 ----
# Why my question needs this: Both questions require finishing times.

move1 <- sports %>%
  filter(!is.na(finish_net_minutes))

show_change(sports, move1, group = age_group)
show_change(sports, move1, group = gender)

## ---- move2 ----
# Why my question needs this: Order the age groups from youngest to oldest.

move2 <- move1 %>%
  mutate(age_group = factor(age_group, levels = c(
    "18-39", "40-44", "45-49", "50-54", "55-59",
    "60-64", "65-69", "70-74", "75-79", "80+"
  )))

show_change(move1, move2, group = age_group)

## ---- move3 ----
# Why my question needs this: Make gender labels easier to understand.

move3 <- move2 %>%
  mutate(gender_label = recode(gender,
                               "M" = "Men",
                               "W" = "Women"))

show_change(move2, move3, group = gender_label)

## ---- prepared ----
# Your figures use prepared: the data after your moves (as is until then).
prepared <- move3


## ---- about-figures ----
# 2 · Figures ---------------------------------------------------------------
# One figure per chunk, made from prepared (or from a summary of it). Each
# starts as NULL: replace NULL with your ggplot code. Across the project: at
# least one figure with facets, and at least one with a deliberate scale or
# coordinate choice (log or percent scale, coord_cartesian(), flipped axes).
# You may copy and revise code from scripts/gp13_scales_facets.R.
#
# Every figure needs (project page, task 3):
# - a headline that states the finding, in labs(title = ...);
# - n for every group, in labels, strips or the subtitle;
# - if it is colored: color_check(figN) in the Console (at least 20 in all
#   three rows), and a second cue, since color is never the only cue;
# - groups that differ in size: rates within groups with each group's
#   n, not counts. Keep small groups visible and say so.
# - no private person's name: never a name, bib, team or judge column.
# The figure chunks also run on your slides: keep color_check() and other
# checks out of them (the report shows every color check for you).

## ---- fig1 ----
fig1_data <- prepared %>%
  add_count(age_group, name = "group_n") %>%
  mutate(age_label = paste0(age_group, " (n = ", group_n, ")"),
         age_label = fct_rev(factor(age_label)))

fig1 <- ggplot(fig1_data,
               aes(x = age_label, y = finish_net_minutes)) +
  geom_boxplot(fill = "steelblue", alpha = 0.7) +
  coord_flip() +
  theme_minimal() +
  labs(
    title = "Marathon Finishing Times by Age Group",
    x = "Age group",
    y = "Net finishing time (minutes)"
  )

show_plot(fig1)

## ---- fig2 ----
fig2_data <- prepared %>%
  add_count(gender_label, name = "group_n") %>%
  mutate(group_label = paste0(gender_label,
                              " (n = ", group_n, ")"))

fig2 <- ggplot(fig2_data,
               aes(x = group_label, y = finish_net_minutes,
                   fill = gender_label)) +
  geom_boxplot() +
  scale_fill_viridis_d(end = 0.8) +
  theme_minimal() +
  theme(legend.position = "none") +
  labs(
    title = "Marathon Finishing Times by Gender",
    x = "Gender",
    y = "Net finishing time (minutes)"
  )

show_plot(fig2)

## ---- fig3 ----
fig3_data <- prepared %>%
  add_count(age_group, gender_label, name = "group_n") %>%
  mutate(age_label = paste0(age_group, " (n = ", group_n, ")"),
         age_label = fct_rev(factor(age_label)))

fig3 <- ggplot(fig3_data,
               aes(x = finish_net_minutes, y = age_label,
                   fill = gender_label)) +
  geom_boxplot() +
  facet_wrap(~ gender_label, scales = "free_y") +
  scale_fill_viridis_d(end = 0.8) +
  theme_minimal() +
  theme(legend.position = "none") +
  labs(
    title = "Finishing Times by Age Group and Gender",
    x = "Net finishing time (minutes)",
    y = "Age group"
  )

show_plot(fig3)

## ---- fig4 ----
# Optional: a fourth figure, if your questions need it.
fig4 <- NULL
show_plot(fig4)

## ---- fig_before ----
# Before and after (task 4): the earlier version of one of your figures
# (your GP13 version counts). The report shows it beside the final one.

fig_before <- ggplot(prepared,
                     aes(x = age_group, y = finish_net_minutes)) +
  geom_boxplot() +
  labs(
    title = "Finishing Times by Age Group",
    x = "Age group",
    y = "Net finishing time (minutes)"
  )

show_plot(fig_before)

## ---- color-checks ----
# The color check for every colored figure (the report shows it).
for (name in c("fig1", "fig2", "fig3")) {
  if (length(plotted_colors(get(name))) >= 2) {
    cat("\n", name, ": ", sep = "")
    print(color_check(get(name)))
  }
}


## ---- pathb ----
# 3 · Path B (optional) -----------------------------------------------------
# Only if you chose Path B: your figure made with the new package.
# - Install the package once, in the Console (not here, or it installs on
#   every render): install.packages("name"). Then add library(name) at the
#   top of this chunk.
# - Keep the course rules: %>%, color_check() passes, color is never the
#   only cue, alt text in the report.
# - Cite the package in your Sources, and log any AI help with it.
