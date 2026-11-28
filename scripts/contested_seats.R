# Which districts are in play under the default projection (trend estimate),
# and between which parties. Runs the same projection as the app and the daily
# data files, then compares each Monte Carlo draw with the central projection.
# Run from the project root:
#   Rscript scripts/contested_seats.R [output folder, default analysis/data]
# Writes, in that folder:
#   provinces.csv          one row per district
#   pairs.csv              one row per district and pair of parties
#   pair_totals.csv        pairs of parties, summed over Spain
#   national.csv           seats per party: central, mean and 90% interval
#   bloc_distribution.csv  simulated seats of PP + Vox + SALF
#   swing.csv              the right bloc under a national swing to the left
#   meta.json              polls and settings behind the run
# analysis/escons-en-joc.qmd (Catalan) and analysis/escanos-en-juego.qmd
# (Spanish) read these files.

out <- commandArgs(trailingOnly = TRUE)[1]
if (is.na(out)) out <- file.path("analysis", "data")

for (f in list.files("R", pattern = "[.]R$", full.names = TRUE)) {
  source(f, encoding = "UTF-8")
}

RIGHT <- c("PP", "VOX", "SALF")  # in Navarra PP is the UPN-PP list
# Party names are written in Catalan (plain columns) and in Spanish (columns
# ending in _es), for the two versions of the page.

base <- build_baseline()
pl <- load_polls()
if (nrow(pl$polls) == 0) stop("No polls in the last ", WINDOW_DAYS, " days")
est <- poll_estimates(pl, base)
proj <- default_projection(base, pl, est)
sim <- proj$sim

cols <- sim$cols
lab <- function(code, cpro = NULL, lang = "ca") party_label(base$info, code, lang, cpro)
lab_es <- function(code, cpro = NULL) lab(code, cpro, "es")
allocation <- function(alloc, cp, f) paste(f(names(alloc), cp), alloc, collapse = ", ")
S <- dim(sim$sim_seats)[1]
right_j <- match(RIGHT, cols)

prov <- vector("list", length(base$cpro))
pairs <- list()
for (i in seq_along(base$cpro)) {
  cp <- base$cpro[i]
  c0 <- sim$seats[i, ]
  D <- sweep(sim$sim_seats[, i, ], 2, c0)
  gain <- pmax(D, 0)
  loss <- pmax(-D, 0)
  moved <- rowSums(gain)
  ls <- last_seat(sim, base, i)
  rb <- rowSums(sim$sim_seats[, i, right_j, drop = FALSE])
  rb0 <- sum(c0[right_j])
  alloc <- sort(c0[c0 > 0], decreasing = TRUE)
  prov[[i]] <- data.frame(
    cpro = cp, province = base$name[i], ccaa = base$ccaa[i], seats = base$seats[i],
    central = allocation(alloc, cp, lab), central_es = allocation(alloc, cp, lab_es),
    p_same = mean(moved == 0), exp_moved = mean(moved),
    last_winner = lab(ls$winner, cp), next_in_line = lab(ls$runner, cp),
    last_winner_es = lab_es(ls$winner, cp), next_in_line_es = lab_es(ls$runner, cp),
    gap_pts = ls$gap, gap_votes = round(ls$gap / 100 * base$valid[i]),
    right_central = rb0, p_right_up = mean(rb > rb0), p_right_down = mean(rb < rb0),
    stringsAsFactors = FALSE
  )
  # For each pair (a, b): share of draws in which a gains and b loses a seat
  # against the central projection, and the other way round. Expected seats
  # moved between them: losses of one times gains of the other, over the
  # seats moved in that draw.
  lost <- which(colSums(loss) > 0)
  won <- which(colSums(gain) > 0)
  for (a in union(lost, won)) for (b in union(lost, won)) {
    if (cols[a] >= cols[b]) next
    a_takes <- mean(gain[, a] > 0 & loss[, b] > 0)
    b_takes <- mean(gain[, b] > 0 & loss[, a] > 0)
    if (a_takes + b_takes == 0) next
    flow <- (loss[, a] * gain[, b] + loss[, b] * gain[, a]) / pmax(moved, 1)
    pairs[[length(pairs) + 1]] <- data.frame(
      cpro = cp, province = base$name[i], code_a = cols[a], code_b = cols[b],
      party_a = lab(cols[a], cp), party_b = lab(cols[b], cp),
      party_a_es = lab_es(cols[a], cp), party_b_es = lab_es(cols[b], cp),
      a_takes = a_takes, b_takes = b_takes, p_any = a_takes + b_takes,
      exp_seats = sum(flow) / S,
      cross_bloc = (cols[a] %in% RIGHT) != (cols[b] %in% RIGHT),
      stringsAsFactors = FALSE
    )
  }
}
prov <- do.call(rbind, prov)
prov <- prov[order(-prov$exp_moved), ]
pairs <- do.call(rbind, pairs)
pairs <- pairs[order(-pairs$p_any), ]

# National names for the totals (Frente Amplio's Canarian name and UPN-PP
# fold into their national party).
pairs$pair <- paste(lab(pairs$code_a), "–", lab(pairs$code_b))
pairs$pair_es <- paste(lab_es(pairs$code_a), "–", lab_es(pairs$code_b))
totals <- aggregate(exp_seats ~ pair + pair_es + code_a + code_b + cross_bloc, pairs, sum)
totals <- totals[order(-totals$exp_seats), ]

draws <- apply(sim$sim_seats, c(1, 3), sum)
keep <- colSums(sim$seats) > 0 | colMeans(draws) >= 0.5
national <- data.frame(
  party_code = cols[keep], party = lab(cols[keep]), party_es = lab_es(cols[keep]),
  colour = base$info[cols[keep], "colour"],
  seats_central = colSums(sim$seats)[keep],
  seats_mean = colMeans(draws)[keep],
  seats_lo90 = apply(draws[, keep], 2, quantile, 0.05, type = 1),
  seats_hi90 = apply(draws[, keep], 2, quantile, 0.95, type = 1),
  stringsAsFactors = FALSE
)
national <- national[order(-national$seats_central), ]

right_nat <- rowSums(draws[, right_j])
bloc <- as.data.frame(table(seats = right_nat), stringsAsFactors = FALSE)
bloc$seats <- as.integer(bloc$seats)
names(bloc)[2] <- "draws"

# Sensitivity to a polling error shared by every simulation: `x` points of
# the national vote move from the right bloc to the left (negative x: the
# other way), split in proportion to each party's estimate. The usual noise
# is then added on top, with the same seed, so runs differ only by the swing.
# Two definitions of the left: state-wide parties, or also the regional ones.
SWINGS <- seq(-2, 5, by = 0.5)
LEFTS <- list(state = c("PSOE", "SUMAR", "PODEMOS"),
              broad = c("PSOE", "SUMAR", "PODEMOS", "ERC", "BILDU", "BNG", "AA"))
n_poll <- sum(est$poll_n[pl$in_avg])
swing_run <- function(x, left) {
  e <- est$trend
  e[RIGHT] <- e[RIGHT] - x * e[RIGHT] / sum(e[RIGHT])
  e[left] <- e[left] + x * e[left] / sum(e[left])
  s <- simulate_election(base, build_target(e, base)$target, n_poll = n_poll)
  r <- apply(s$sim_seats[, , match(RIGHT, s$cols)], 1, sum)
  pv <- apply(s$sim_seats[, , match(c("PP", "VOX"), s$cols)], 1, sum)
  central <- colSums(s$seats)
  data.frame(
    swing = x, right_pct = sum(e[RIGHT]), left_pct = sum(e[left]),
    right_central = sum(central[RIGHT]), right_median = median(r),
    right_lo90 = quantile(r, 0.05, type = 1, names = FALSE),
    right_hi90 = quantile(r, 0.95, type = 1, names = FALSE),
    p_majority = mean(r >= MAJORITY), p_majority_ppvox = mean(pv >= MAJORITY),
    pp = central[["PP"]], psoe = central[["PSOE"]], vox = central[["VOX"]],
    sumar = central[["SUMAR"]]
  )
}
swing <- do.call(rbind, lapply(names(LEFTS), function(l) {
  cbind(left = l, do.call(rbind, lapply(SWINGS, swing_run, left = LEFTS[[l]])))
}))

stamp <- function(t) format(t, "%Y-%m-%dT%H:%M:%S%z", tz = TIME_ZONE)
meta <- list(
  generated_at = stamp(Sys.time()),
  poll_source = pl$source,
  n_polls = nrow(pl$polls),
  n_pollsters = sum(pl$in_avg),
  first_fieldwork_end = format(min(pl$polls$date)),
  last_fieldwork_end = format(max(pl$polls$date)),
  simulations = S,
  national_error_points_at_30pct = DEFAULT_NAT_ERR,
  provincial_deviation_pct = 100 * DEFAULT_SIGMA,
  seed = SIM_SEED,
  right_bloc = RIGHT,
  majority = MAJORITY,
  right_central = sum(colSums(sim$seats)[right_j]),
  ppvox_p_majority = mean(rowSums(draws[, match(c("PP", "VOX"), cols)]) >= MAJORITY)
)

dir.create(out, showWarnings = FALSE, recursive = TRUE)
files <- list(provinces = prov, pairs = pairs, pair_totals = totals,
              national = national, bloc_distribution = bloc, swing = swing)
for (nm in names(files)) {
  if (!write_csv_utf8(files[[nm]], file.path(out, paste0(nm, ".csv")))) {
    stop("Could not write ", nm, ".csv to ", out)
  }
}
writeLines(enc2utf8(jsonlite::toJSON(meta, auto_unbox = TRUE, pretty = TRUE)),
           file.path(out, "meta.json"), useBytes = TRUE)
cat("Polls:", pl$source, nrow(pl$polls), "up to", meta$last_fieldwork_end, "\n")
cat("Wrote", paste0(names(files), ".csv", collapse = ", "), "and meta.json to", out, "\n")
