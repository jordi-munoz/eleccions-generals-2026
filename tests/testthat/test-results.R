# Results of 29 November 2026 and the comparison with the polls.

res <- local({
  old <- setwd(ROOT)
  on.exit(setwd(old))
  read_results_2026(base)
})

test_that("the results add up to the official national figures", {
  expect_equal(sum(res$seats), 350)
  expect_equal(unname(rowSums(res$seats)), unname(base$seats))
  # Voters minus invalid votes in the national row of the file.
  expect_equal(sum(res$valid), 28593848 - 359232)
  expect_equal(unname(rowSums(res$votes)), unname(res$valid))
  seats <- colSums(res$seats)
  # PP includes the two seats of UPN-PP; Frente Amplio, Comuns and Aramés.
  expect_equal(seats[c("PP", "PSOE", "VOX", "ERC", "SUMAR", "BILDU", "JUNTS", "AA",
                       "COMPROMIS", "BNG", "PNV", "CC")],
               c(PP = 134, PSOE = 116, VOX = 52, ERC = 11, SUMAR = 10, BILDU = 7, JUNTS = 5,
                 AA = 4, COMPROMIS = 3, BNG = 3, PNV = 3, CC = 2))
  expect_equal(sum(seats), 350)
  expect_equal(res$seats["31", "PP"], 2)  # UPN-PP in Navarra
  expect_equal(res$seats["07", "SUMAR"], 1)  # Aramés-EU-MS in the Balearic Islands
  expect_gt(res$counted, 0.999)
})

test_that("the results go through the views of the projection", {
  s <- results_as_sim(res)
  nat <- summarise_seats(s, base)
  expect_equal(nat$lo, nat$seats)
  expect_equal(nat$hi, nat$seats)
  i <- match("28", base$cpro)
  madrid <- summarise_seats(s, base, i)
  expect_equal(sum(madrid$seats), 38)
  expect_equal(madrid$lo, madrid$seats)
  # PP won 17 seats in Madrid, the most of any party.
  p <- seat_probs(s, i)
  expect_equal(ncol(p), 17)
  expect_equal(unname(p["PP", 17]), 1)
  expect_equal(unname(p["PSOE", 10:11]), c(1, 0))
  expect_true(last_seat(s, base, i)$winner %in% names(which(s$seats[i, ] > 0)))
})

test_that("the result is put in the terms of the poll figures", {
  r <- result_pct(res)
  expect_named(r, COMPARED)
  sh <- 100 * res$nat_share
  expect_equal(r[["SUMAR"]], sh[["SUMAR"]] + sh[["COMPROMIS"]])
  expect_equal(r[["PP"]], sh[["PP"]])
  # A poll's UPN figure is added to its PP figure.
  x <- matrix(NA_real_, 3, length(POLLED), dimnames = list(NULL, POLLED))
  x[, "PP"] <- c(30, 25, 26)
  x[, "UPN"] <- c(1, NA, 0.5)
  out <- as_compared(x)
  expect_equal(unname(out[, "PP"]), c(31, 25, 26.5))
  expect_false("UPN" %in% colnames(out))
  expect_equal(as_compared(x[1, ])[["PP"]], 31)
})

test_that("the total error needs the four main parties", {
  err <- matrix(0, 2, length(COMPARED), dimnames = list(NULL, COMPARED))
  err[1, c("PP", "PSOE", "VOX", "SUMAR", "ERC")] <- c(-1, 2, -0.5, 0.5, 9)
  err[2, "SUMAR"] <- NA
  expect_equal(total_error(err), c(4, NA))
})

test_that("on the last day the estimates are those of the projection", {
  n <- 16
  firm <- rep(c("A", "B", "C", "D"), length.out = n)
  shares <- matrix(NA_real_, n, length(PARTIES$code), dimnames = list(NULL, PARTIES$code))
  set.seed(1)
  shares[, c("PP", "PSOE", "VOX", "SUMAR")] <- matrix(rep(c(33, 27, 16, 7), each = n), n) +
    rnorm(4 * n)
  pl <- list(
    polls = data.frame(date = as.Date("2026-11-28") - 2 * (seq_len(n) - 1), firm = firm,
                       n = 1000),
    shares = shares, pollster = tolower(firm), in_avg = !duplicated(firm)
  )
  est <- poll_estimates(pl, base)
  cmp <- compare_polls(pl, est, res, from = as.Date("2026-11-01"))
  last <- length(cmp$grid)
  expect_equal(cmp$grid[last], as.Date("2026-11-28"))
  expect_equal(cmp$day_err$trend[last, ], cmp$final$trend, ignore_attr = TRUE)
  expect_equal(cmp$day_err$avg[last, ], cmp$final$avg, ignore_attr = TRUE)
  expect_equal(cmp$total, total_error(cmp$err))
  # Each day only uses the polls finished by then: none before the first one
  # (29 October), and on 4 November the four polls of 29 October to 4 November.
  by_day <- estimates_by_day(pl, as.Date(c("2026-10-28", "2026-11-04")))
  expect_true(all(is.na(by_day$avg[1, ])))
  first4 <- pl$polls$date >= as.Date("2026-10-29") & pl$polls$date <= as.Date("2026-11-04")
  expect_equal(by_day$avg[2, "PP"], mean(shares[first4, "PP"]))
})

test_that("a community adds up its provinces", {
  s <- results_as_sim(res)
  cat_rows <- which(base$ccaa == "Cataluña")
  cat <- summarise_seats(s, base, cat_rows)
  expect_equal(sum(cat$seats), 48)
  expect_equal(cat$seats[cat$code == "PSOE"], 15)
  expect_equal(cat$share[cat$code == "ERC"],
               sum(res$votes[cat_rows, "ERC"]) / sum(res$valid[cat_rows]))
  expect_equal(cat$lo, cat$seats)
  # In a projection the shares are weighted by the 2023 valid vote, which the
  # raking keeps for every province.
  prj <- summarise_seats(test_sim, base, cat_rows)
  expect_equal(sum(prj$seats), 48)
  expect_equal(prj$share[prj$code == "ERC"],
               sum(test_sim$share[cat_rows, "ERC"] * base$valid[cat_rows]) / sum(base$valid[cat_rows]))
  draws <- province_draws(test_sim, cat_rows)
  expect_equal(dim(draws), c(200, length(test_sim$cols)))
  expect_equal(ncol(seat_probs(test_sim, cat_rows)), max(draws))
  # One province gives the same as before.
  i <- match("08", base$cpro)
  expect_equal(province_draws(test_sim, i), test_sim$sim_seats[, i, ], ignore_attr = TRUE)
})
