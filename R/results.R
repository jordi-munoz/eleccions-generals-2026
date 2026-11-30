# Polls against the result of 29 November 2026: how far each poll, and the
# trend estimate and average as they stood on each day, fell from the result.
# Errors are poll minus result, in points of the valid vote (blank included).

# Parties compared: those with a poll figure. UPN ran with PP in Navarra, so a
# poll's UPN figure is added to its PP figure (see as_compared) and UPN is not
# compared on its own.
COMPARED <- setdiff(POLLED, "UPN")
# The total error adds up the absolute errors of the four parties nearly
# every poll publishes, so that all polls are measured on the same parties.
TOTAL_PARTIES <- c("PP", "PSOE", "VOX", "SUMAR")

# National result in the terms of the poll figures (percent, per compared
# party): PP includes UPN-PP, and Frente Amplio includes Compromís-Front
# Valencià and Unidad del Pueblo Canario, as the polls' figure does.
result_pct <- function(res) {
  sh <- 100 * res$nat_share
  out <- sh[COMPARED]
  out["SUMAR"] <- sh[["SUMAR"]] + sh[["COMPROMIS"]]
  out
}

# Poll figures (matrix or named vector, percent, with a UPN column) on the
# compared parties, with UPN added to PP where given.
as_compared <- function(x) {
  m <- if (is.matrix(x)) x else t(x)
  upn <- ifelse(is.na(m[, "UPN"]), 0, m[, "UPN"])
  m[, "PP"] <- m[, "PP"] + upn
  m <- m[, COMPARED, drop = FALSE]
  if (is.matrix(x)) m else m[1, ]
}

# Total error: sum of absolute errors over TOTAL_PARTIES (NA if a poll leaves
# one of them out).
total_error <- function(err) {
  m <- if (is.matrix(err)) err else t(err)
  rowSums(abs(m[, TOTAL_PARTIES, drop = FALSE]))
}

# Trend estimate and average as they stood on each day of `grid`, using only
# the polls whose fieldwork had ended by then (pl as in load_polls(), newest
# first). Matrices grid x polled parties, in percent.
estimates_by_day <- function(pl, grid) {
  dates <- pl$polls$date
  shares <- pl$shares[, POLLED, drop = FALSE]
  empty <- matrix(NA_real_, length(grid), length(POLLED),
                  dimnames = list(as.character(grid), POLLED))
  trend <- avg <- empty
  for (k in seq_along(grid)) {
    idx <- which(dates <= grid[k])
    if (!length(idx)) next
    latest <- idx[!duplicated(pl$pollster[idx])]  # the latest poll of each pollster
    a <- colMeans(shares[latest, , drop = FALSE], na.rm = TRUE)
    a[is.nan(a)] <- NA
    avg[k, ] <- a
    trend[k, ] <- trend_estimate(dates[idx], pl$pollster[idx], shares[idx, , drop = FALSE], a)
  }
  list(trend = trend, avg = avg)
}

# Everything the "Polls vs result" tab shows. `est` is poll_estimates(pl, base)
# and `res` read_results_2026().
compare_polls <- function(pl, est, res, from = CHART_START) {
  result <- result_pct(res)
  err <- sweep(as_compared(pl$shares[, POLLED, drop = FALSE]), 2, result)
  dates <- pl$polls$date
  grid <- seq(max(from, min(dates)), max(dates), by = 1)
  by_day <- estimates_by_day(pl, grid)
  day_err <- lapply(by_day, function(m) sweep(as_compared(m), 2, result))
  final <- list(trend = as_compared(est$trend) - result, avg = as_compared(est$avg) - result)
  list(
    result = result,
    err = err, total = total_error(err),
    grid = grid, day_err = day_err,
    day_total = lapply(day_err, total_error),
    final = final, final_total = vapply(final, total_error, numeric(1))
  )
}
