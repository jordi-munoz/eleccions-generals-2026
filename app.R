# Seat projection for the Spanish general election of 29 November 2026.
# Run with shiny::runApp() from this folder. Helpers live in R/ (sourced by shiny).

library(shiny)
library(bslib)
library(leaflet)
library(plotly)
library(sf)

base <- build_baseline()
geo  <- load_map()
geo$ccaa <- ccaa_map(geo, base)
pl   <- load_polls()

info <- base$info
# Party names (see party_label; `cpro` is the province, if any).
lab <- function(code, lang, cpro = NULL) party_label(info, code, lang, cpro)
party_choices <- function(lang) setNames(PARTIES$code, lab(PARTIES$code, lang))
# Label of a poll figure: it names the parties it contains (plain "Compromís",
# not the name of the 2026 joint list).
poll_lab <- function(code, lang) {
  inside <- vapply(code, function(p) {
    paste(c("", info[names(INSIDE)[INSIDE == p], "label"]), collapse = " + ")
  }, "")
  paste0(lab(code, lang), inside)
}
col <- function(code) info[code, "colour"]

# Poll average, trend estimate and sample sizes (see poll_estimates).
est <- poll_estimates(pl, base)
has_polls <- est$has_polls
avg <- est$avg
trend <- est$trend
poll_n <- est$poll_n
start_value <- round(ifelse(is.na(trend), 100 * base$nat23[POLLED], trend), 1)
names(start_value) <- POLLED
rest23 <- 100 * (1 - sum(base$nat23[PARTIES$code]))

# Default projection: what the app shows on opening. It is computed once here
# and also published as data files (R/export.R), so the files change exactly
# when the polls do, at the start of the R process.
default <- default_projection(base, pl, est)
DEFAULT_POLL <- default$poll
default_sim <- default$sim
export_bytes <- default$bytes
write_export(export_bytes, export_dir())

# Results of 29 November: the view on opening, and the comparison with polls.
res <- read_results_2026(base)
res_sim <- results_as_sim(res)
cmp <- compare_polls(pl, est, res)

SOURCE_LINK <- as.character(
  if (pl$source == "wikipedia") {
    tags$a(href = WIKI_URL, target = "_blank", rel = "noopener", "Wikipedia")
  } else {
    tags$a(href = "https://www.politico.eu/europe-poll-of-polls/spain/", target = "_blank",
           rel = "noopener", "POLITICO Poll of Polls")
  }
)

poll_choices <- function(lang) {
  if (!has_polls) return(setNames("avg", tr("no_polls", lang)))
  c(
    setNames("trend", tr("poll_trend", lang, nrow(pl$polls),
                         fmt_date(min(pl$polls$date)), fmt_date(max(pl$polls$date)))),
    setNames("avg", tr("poll_avg", lang, sum(pl$in_avg),
                       fmt_date(min(pl$polls$date)), fmt_date(max(pl$polls$date)))),
    setNames(as.character(seq_len(nrow(pl$polls))),
             sprintf("%s · %s (n = %s)", fmt_date(pl$polls$date), pl$polls$firm,
                     ifelse(is.na(pl$polls$n), "?", fmt_int(pl$polls$n, lang))))
  )
}

# --- Small HTML builders -----------------------------------------------------

chip <- function(code, lang, size = 12, cpro = NULL) {
  tags$span(class = "sq", title = lab(code, lang, cpro),
            style = sprintf("background:%s;width:%dpx;height:%dpx", col(code), size, size))
}
squares <- function(code, n, size, lang) {
  if (n <= 0) return(NULL)
  lapply(seq_len(n), function(k) chip(code, lang, size))
}
signed <- function(x, lang, digits = 1) {
  s <- fmt_num(abs(x), lang, digits)
  ifelse(round(x, digits) > 0, paste0("+", s), ifelse(round(x, digits) < 0, paste0("−", s), s))
}
# One square per seat the party wins in at least 10% of simulations, shaded by
# how often it wins it. `p` is P(at least k seats) for k = 1, 2, ...
TIERS <- c(safe = "FF", likely = "8C", possible = "2E")  # fill opacity (hex alpha)
tier <- function(p) ifelse(p >= 0.9, "safe", ifelse(p >= 0.5, "likely", "possible"))
tier_square <- function(colour, tier, title = NULL) {
  tags$span(class = "sq tier", title = title,
            style = sprintf("background:%s%s;border-color:%s", colour, TIERS[[tier]], colour))
}
prob_squares <- function(code, p, lang, cpro = NULL) {
  lapply(which(p >= 0.1), function(k) {
    tier_square(col(code), tier(p[k]), tr("tier_tip", lang, lab(code, lang, cpro), k, prob(p[k])))
  })
}
tier_legend <- function(lang) {
  div(class = "small text-muted mt-3", lapply(names(TIERS), function(t) {
    tags$span(class = "me-3 text-nowrap", tier_square("#555555", t), " ", tr(paste0("tier_", t), lang))
  }))
}

interval <- function(lo, hi) ifelse(lo == hi, as.character(lo), paste0(lo, "–", hi))
prob <- function(p) {
  ifelse(p > 0 & p < 0.01, "<1%", ifelse(p < 1 & p > 0.99, ">99%", sprintf("%.0f%%", 100 * p)))
}

# Table with one row per party. With `probs` (see seat_probs) each party's
# seats are drawn as squares shaded by probability. `cpro` is the province the
# table is about, if any. With `result` (the election results) there is no
# interval column. With `share29n` and `seats29n` columns in `df` (see
# with_29n), the vote and seats are compared with the result of 29 November
# instead of 2023.
party_table <- function(df, lang, probs = NULL, show_p = FALSE, cpro = NULL, result = FALSE) {
  row_squares <- !is.null(probs)
  vs_29n <- "share29n" %in% names(df)
  ref_seats <- if (vs_29n) df$seats29n else df$seats23
  df <- df[df$seats > 0 | ref_seats > 0 | df$hi > 0 | df$share >= 0.01, ]
  ref <- if (vs_29n) df$share29n else df$share23
  ref_seats <- if (vs_29n) df$seats29n else df$seats23
  head <- tags$tr(
    tags$th(tr("th_party", lang)), tags$th(class = "num", tr("th_vote", lang)),
    tags$th(class = "num", tr(if (vs_29n) "th_vs29n" else "th_vs23", lang)),
    if (row_squares) tags$th(tr("th_projected", lang)),
    tags$th(class = "num", tr("th_seats", lang)),
    tags$th(class = "num", if (vs_29n) tr("th_29n", lang) else "2023"),
    if (!result) tags$th(class = "num", tr("th_interval", lang)),
    if (show_p) tags$th(class = "num", tr("th_pseat", lang))
  )
  rows <- lapply(seq_len(nrow(df)), function(k) {
    r <- df[k, ]
    tags$tr(
      tags$td(chip(r$code, lang, cpro = cpro), " ", lab(r$code, lang, cpro)),
      tags$td(class = "num", fmt_num(100 * r$share, lang)),
      tags$td(class = "num muted", signed(100 * (r$share - ref[k]), lang)),
      if (row_squares) tags$td(class = "sqcell", prob_squares(r$code, probs[r$code, ], lang, cpro)),
      tags$td(class = "num strong", r$seats),
      tags$td(class = "num muted", ref_seats[k]),
      if (!result) tags$td(class = "num", interval(r$lo, r$hi)),
      if (show_p) tags$td(class = "num", prob(r$p_any))
    )
  })
  tags$table(class = "seat-table", tags$thead(head), tags$tbody(rows))
}

# Adds the result of 29 November (vote share and seats) to a summarise_seats()
# table, nationally (i = NULL) or for province i or a group of provinces, for
# party_table().
with_29n <- function(df, i = NULL) {
  if (is.null(i)) i <- seq_along(base$cpro)
  df$share29n <- colSums(res$votes[i, df$code, drop = FALSE]) / sum(res$valid[i])
  df$seats29n <- colSums(res$seats[i, df$code, drop = FALSE])
  df
}

# Area shown on the map and in the detail panel: a province (its INE code) or
# an autonomous community (an id of geo$ccaa). `rows` are its province rows in
# `base`; `cpro` names the parties (Frente Amplio and PP change name in the
# Canary Islands and Navarra, which are whole communities).
area_of <- function(id, lang) {
  k <- match(id, geo$ccaa$id)
  if (is.na(k)) {
    i <- match(id, base$cpro)
    list(rows = i, name = base$name[i], cpro = id, ccaa = FALSE)
  } else {
    rows <- geo$ccaa$rows[[k]]
    list(rows = rows, name = ccaa_label(geo$ccaa$name[k], lang), cpro = base$cpro[rows[1]],
         ccaa = TRUE)
  }
}

# --- UI ----------------------------------------------------------------------

sidebar_ui <- function(lang) sidebar(
  width = 340,
  radioButtons("source", tr("source", lang),
               setNames(c("results", "polls", "custom"),
                        c(tr("src_results", lang, fmt_date(ELECTION_DATE)), tr("src_polls", lang),
                          tr("src_custom", lang)))),
  conditionalPanel(
    "input.source == 'polls'",
    selectInput("poll", tr("poll", lang), poll_choices(lang))
  ),
  conditionalPanel(
    "input.source == 'custom'",
    div(class = "hyp-grid", lapply(POLLED, function(p) {
      numericInput(paste0("h_", p), poll_lab(p, lang), value = start_value[[p]],
                   min = 0, max = 100, step = 0.1)
    })),
    actionButton("reset", tr("reset", lang), class = "btn-sm btn-outline-secondary")
  ),
  uiOutput("scenario_note"),
  conditionalPanel(
    "input.source != 'results'",
    accordion(
      open = FALSE,
      accordion_panel(
        tr("uncertainty", lang),
        selectInput("sims", tr("sims", lang), c(500, 1000, 2000), selected = DEFAULT_SIMS),
        p(class = "param-help", tr("help_sims", lang)),
        sliderInput("nat_err", tr("nat_err", lang), min = 0, max = 4, value = DEFAULT_NAT_ERR,
                    step = 0.25),
        p(class = "param-help", tr("help_nat_err", lang)),
        sliderInput("sigma", tr("sigma", lang), min = 0, max = 25,
                    value = round(100 * DEFAULT_SIGMA), step = 1),
        p(class = "param-help", tr("help_sigma", lang))
      )
    )
  ),
  div(
    class = "small text-muted",
    p(HTML(tr(if (pl$live) "polls_live" else "polls_cached", lang,
              SOURCE_LINK, fmt_date(pl$retrieved, time = TRUE)))),
    p(HTML(sprintf(
      "%s: Jordi Muñoz, Universitat de Barcelona (<a href='https://www.jordimunoz.cat' target='_blank' rel='noopener'>www.jordimunoz.cat</a>)",
      tr("author", lang)
    )))
  )
)

# The language selector reloads the page with ?lang=xx.
lang_picker <- function(lang) {
  tags$select(
    class = "form-select form-select-sm", style = "width:auto",
    `aria-label` = tr("language", lang),
    onchange = "window.location.search = '?lang=' + this.value;",
    lapply(names(LANGS), function(n) {
      tags$option(value = LANGS[[n]], selected = if (LANGS[[n]] == lang) NA, n)
    })
  )
}

ui <- function(req) {
  # The data files are answered here (see uiPattern at the end of the file).
  file <- export_response(export_bytes, req$PATH_INFO)
  if (!is.null(file)) return(file)
  lang <- pick_lang(req$QUERY_STRING, req$HTTP_ACCEPT_LANGUAGE)
  page_navbar(
    title = tr("title", lang),
    lang = lang,
    theme = bs_theme(version = 5, bootswatch = "flatly"),
    sidebar = sidebar_ui(lang),
    fillable = FALSE,
    header = tags$head(tags$style(HTML("
      /* Header in the corporate blue of the Universitat de Barcelona (Pantone 285 C) */
      .navbar { background-color:#0073CF !important; }
      .navbar .nav-link { color:rgba(255,255,255,.85) !important; }
      .navbar .nav-link.active, .navbar .nav-link:hover { color:#fff !important; }
      .navbar .nav-link.active { font-weight:700; border-bottom-color:#fff !important; }
      .sq { display:inline-block; margin:1px; border-radius:3px; vertical-align:middle; }
      .sq.tier { width:15px; height:15px; border:1.5px solid; }
      .param-help { font-size:.8rem; color:#6c757d; margin-top:-.5rem; }
      .seat-table { width:100%; font-size:.9rem; }
      .seat-table th { font-weight:600; font-size:.75rem; color:#6c757d; padding:.2rem .35rem;
                       border-bottom:1px solid #dee2e6; white-space:nowrap; }
      .seat-table td { padding:.25rem .35rem; vertical-align:middle; border-bottom:1px solid #f0f0f0; }
      .seat-table .num { text-align:right; font-variant-numeric:tabular-nums; white-space:nowrap; }
      .seat-table td:first-child { white-space:nowrap; }
      .seat-table .strong { font-weight:700; }
      .seat-table .muted { color:#6c757d; }
      .seat-table .sqcell { line-height:1; min-width:120px; }
      .strip { line-height:0; margin-bottom:.75rem; }
      .hyp-grid { display:grid; grid-template-columns:1fr 1fr; column-gap:.75rem; }
      .hyp-grid .form-group { margin-bottom:.5rem; }
      .leaflet-container { background:#fff; }
      #map_level, #map_view-label { margin-bottom:0; }
      #map_level .form-check { margin-bottom:0; }
      .card-header .form-group { margin-bottom:0; }
      #province { overflow-x:auto; }
      .map-tip { font-size:.8rem; line-height:1.5; }
      .method { max-width:820px; }
      .method table { margin:1rem 0; font-variant-numeric:tabular-nums; }
      .method th, .method td { padding:.3rem .8rem; border-bottom:1px solid #dee2e6; text-align:right; }
      .method th:first-child, .method td:first-child { text-align:left; }
      .method h2 { font-size:1.6rem; } .method h3 { font-size:1.15rem; margin-top:1.5rem; }
      #polls_tbl, #cmp_tbl { overflow-x:auto; font-size:.9rem; }
      #polls_tbl td:nth-child(2), #cmp_tbl td:nth-child(2) { white-space:nowrap; }
      #cmp_tbl tr:first-child td { font-weight:600; }
    "))),
    nav_panel(
      tr("tab_proj", lang), value = "projection",
      layout_columns(
        col_widths = c(7, 5),
        div(
          card(
            card_header(
              class = "d-flex flex-wrap justify-content-between align-items-center gap-2",
              radioButtons("map_level", NULL, inline = TRUE,
                           setNames(c("prov", "ccaa"), c(tr("lvl_prov", lang), tr("lvl_ccaa", lang)))),
              div(style = "width:230px", selectInput(
                "map_view", NULL, width = "100%",
                c(setNames("lead", tr("map_lead", lang)),
                  setNames(PARTIES$code, tr("map_seats_of", lang, lab(PARTIES$code, lang))))
              ))
            ),
            leafletOutput("map", height = 430),
            card_footer(class = "small text-muted", tr("map_hint", lang))
          ),
          card(
            card_header(textOutput("prov_title", inline = TRUE)),
            uiOutput("province")
          )
        ),
        card(
          card_header(tr("congress", lang, MAJORITY)),
          uiOutput("national"),
          hr(),
          checkboxGroupInput("coal", tr("coalition", lang), inline = TRUE,
                             choices = party_choices(lang),
                             selected = c("PP", "VOX")),
          uiOutput("coal_out")
        )
      )
    ),
    nav_panel(
      tr("tab_polls", lang), value = "polls",
      card(
        card_header(tr("plot_head", lang, fmt_date(CHART_START))),
        plotlyOutput("polls_plot", height = 480),
        card_footer(class = "small text-muted", tr("plot_foot", lang))
      ),
      card(
        card_header(tr("polls_head", lang)),
        tableOutput("polls_tbl"),
        card_footer(class = "small text-muted", HTML(tr("polls_foot", lang, SOURCE_LINK)),
                    if (pl$source == "wikipedia") tr("polls_excl", lang))
      )
    ),
    nav_panel(
      tr("tab_cmp", lang), value = "compare",
      card(
        card_header(
          class = "d-flex flex-wrap justify-content-between align-items-center gap-2",
          tr("cmp_head", lang),
          div(style = "width:340px; max-width:100%", selectInput(
            "cmp_view", NULL, width = "100%",
            c(setNames("total", tr("cmp_total", lang)),
              setNames(COMPARED, tr("cmp_party", lang, poll_lab(COMPARED, lang))))
          ))
        ),
        plotlyOutput("cmp_plot", height = 480),
        card_footer(class = "small text-muted", tr("cmp_foot", lang))
      ),
      card(
        card_header(tr("cmp_tbl_head", lang)),
        tableOutput("cmp_tbl"),
        card_footer(class = "small text-muted", tr("cmp_tbl_foot", lang))
      )
    ),
    nav_panel(
      tr("tab_dhondt", lang), value = "dhondt",
      div(class = "method",
          markdown(readLines(sprintf("dhondt_%s.md", lang), encoding = "UTF-8")))
    ),
    nav_panel(
      tr("tab_method", lang), value = "method",
      div(class = "method",
          markdown(readLines(sprintf("method_%s.md", lang), encoding = "UTF-8")))
    ),
    nav_spacer(),
    nav_item(lang_picker(lang))
  )
}

# --- Server ------------------------------------------------------------------

server <- function(input, output, session) {

  lang <- pick_lang(isolate(session$clientData$url_search), session$request$HTTP_ACCEPT_LANGUAGE)

  observeEvent(input$reset, {
    for (p in POLLED) {
      updateNumericInput(session, paste0("h_", p), value = start_value[[p]])
    }
  })

  # Scenario figure of each party.
  box_value <- function(id) {
    v <- input[[paste0("h_", id)]]
    if (is.null(v) || is.na(v)) 0 else max(v, 0)
  }
  scenario_pct <- function() vapply(POLLED, box_value, numeric(1))

  scenario <- reactive({
    if (input$source == "results") {
      list(results = TRUE, custom = FALSE, default = FALSE, imputed = character(0),
           rescaled = FALSE)
    } else if (input$source == "custom") {
      c(build_target(scenario_pct(), base), list(n = NA_real_, custom = TRUE, default = FALSE))
    } else if (input$poll %in% c("trend", "avg")) {
      n <- if (has_polls) sum(poll_n[pl$in_avg]) else NA_real_
      c(build_target(if (input$poll == "trend") trend else avg, base),
        list(n = n, custom = FALSE, default = input$poll == DEFAULT_POLL))
    } else {
      k <- as.integer(input$poll)
      c(build_target(pl$shares[k, POLLED], base, fallback = avg),
        list(n = poll_n[k], custom = FALSE, default = FALSE))
    }
  }) |> debounce(500)

  # Results view: the official count, with no simulation.
  showing_results <- reactive(isTRUE(scenario()$results))

  # The default projection reuses the run computed at start-up (the exported
  # one).
  sim <- reactive({
    sc <- scenario()
    if (isTRUE(sc$results)) return(res_sim)
    if (sc$default && as.integer(input$sims) == DEFAULT_SIMS &&
        isTRUE(all.equal(input$nat_err, DEFAULT_NAT_ERR)) &&
        isTRUE(all.equal(input$sigma / 100, DEFAULT_SIGMA))) {
      return(default_sim)
    }
    simulate_election(base, sc$target, n_poll = sc$n, sims = as.integer(input$sims),
                      nat_err = input$nat_err, sigma_prov = input$sigma / 100)
  })

  output$scenario_note <- renderUI({
    sc <- scenario()
    msg <- character(0)
    if (isTRUE(sc$results)) {
      # Rounded down, so that an incomplete count never reads as 100%.
      msg <- tr("note_results", lang, fmt_num(floor(10000 * res$counted) / 100, lang, 2))
    } else if (sc$custom) {
      msg <- tr("note_custom", lang, fmt_num(100 * sc$entered, lang), fmt_num(rest23, lang))
    } else if (length(sc$imputed)) {
      msg <- tr("note_imputed", lang, paste(lab(sc$imputed, lang), collapse = ", "))
    }
    if (sc$rescaled) msg <- c(msg, tr("note_rescaled", lang))
    if (length(msg)) div(class = "small text-muted", lapply(msg, tags$p))
  })

  # Map -----------------------------------------------------------------------

  selected <- reactiveVal(NULL)
  observeEvent(input$map_shape_click, selected(input$map_shape_click$id))
  # A province stays selected when switching to communities only through its
  # community, and the other way round there is nothing to keep.
  observeEvent(input$map_level, {
    id <- selected()
    if (is.null(id)) return()
    in_ccaa <- id %in% geo$ccaa$id
    if (input$map_level == "ccaa" && !in_ccaa) {
      i <- match(id, base$cpro)
      selected(geo$ccaa$id[vapply(geo$ccaa$rows, function(r) i %in% r, logical(1))])
    } else if (input$map_level == "prov" && in_ccaa) {
      selected(NULL)
    }
  }, ignoreInit = TRUE)

  output$map <- renderLeaflet({
    bb <- unname(st_bbox(geo$prov))
    leaflet(options = leafletOptions(zoomSnap = 0.25, minZoom = 5, maxZoom = 9,
                                     attributionControl = FALSE)) |>
      fitBounds(bb[1], bb[2], bb[3], bb[4])
  })

  observe({
    s <- sim()
    view <- input$map_view
    eligible <- setdiff(s$cols, OTHERS)
    # Map units: provinces, or communities with their provinces added up.
    shapes <- if (identical(input$map_level, "ccaa")) geo$ccaa else geo$prov
    ids <- if (identical(input$map_level, "ccaa")) geo$ccaa$id else geo$prov$cpro
    areas <- lapply(ids, area_of, lang = lang)
    w <- if (is.null(s$valid)) base$valid else s$valid
    seats <- t(vapply(areas, function(a) colSums(s$seats[a$rows, , drop = FALSE]),
                      numeric(length(s$cols))))
    share <- t(vapply(areas, function(a) {
      colSums(s$share[a$rows, , drop = FALSE] * w[a$rows]) / sum(w[a$rows])
    }, numeric(length(s$cols))))
    colnames(seats) <- colnames(share) <- s$cols

    tips <- vapply(seq_along(areas), function(k) {
      a <- areas[[k]]
      st <- seats[k, ]
      st <- sort(st[st > 0], decreasing = TRUE)
      sprintf(
        "<div class='map-tip'><b>%s</b> · %d %s<br>%s</div>", a$name, sum(base$seats[a$rows]),
        tr("seats_word", lang),
        paste(sprintf("<span class='sq' style='background:%s;width:10px;height:10px'></span> %s %d",
                      col(names(st)), lab(names(st), lang, a$cpro), st), collapse = "<br>")
      )
    }, "")

    proxy <- leafletProxy("map") |> clearShapes() |> clearControls()
    if (view == "lead") {
      lead <- eligible[max.col(share[, eligible, drop = FALSE], ties.method = "first")]
      fill <- col(lead)
      shown <- intersect(info$code, lead)
      proxy <- proxy |> addLegend("bottomright", colors = col(shown), labels = lab(shown, lang),
                                  opacity = 0.9, title = tr("most_voted", lang))
    } else {
      st <- seats[, view]
      pal <- colorNumeric(c("#F2F2F2", col(view)), c(0, max(st, 1)))
      fill <- pal(st)
      brk <- unique(round(seq(0, max(st, 1), length.out = min(max(st, 1) + 1, 5))))
      proxy <- proxy |> addLegend("bottomright", colors = pal(brk), labels = brk,
                                  opacity = 0.9, title = tr("legend_seats", lang, lab(view, lang)))
    }
    is_sel <- ids %in% selected()
    proxy |>
      addPolygons(
        data = shapes, layerId = ids, fillColor = fill, fillOpacity = 0.85,
        color = "#ffffff", weight = 1, opacity = 1,
        label = lapply(tips, HTML),
        highlightOptions = highlightOptions(weight = 2.5, color = "#333333", bringToFront = TRUE)
      ) |>
      addPolygons(data = shapes[is_sel, ], fill = FALSE, color = "#111111", weight = 3,
                  opacity = 1, options = pathOptions(interactive = FALSE)) |>
      addPolylines(data = geo$can_box, color = "#999999", weight = 1,
                   options = pathOptions(interactive = FALSE))
  })

  # National panel --------------------------------------------------------------

  national <- reactive(summarise_seats(sim(), base))

  output$national <- renderUI({
    df <- national()
    won <- df[df$seats > 0, ]
    tagList(
      div(class = "strip", lapply(seq_len(nrow(won)), function(k) squares(won$code[k], won$seats[k], 9, lang))),
      # A projection is compared with the result of 29 November; the result
      # itself, with 2023.
      if (showing_results()) party_table(df, lang, result = TRUE) else
        tagList(party_table(with_29n(df), lang), p(class = "small text-muted mt-2", tr("vs29n_note_nat", lang)))
    )
  })

  output$coal_out <- renderUI({
    req(length(input$coal) > 0)
    s <- sim()
    k <- match(input$coal, s$cols)
    if (showing_results()) {
      n <- sum(s$seats[, k])
      return(p(
        tags$b(tr("coal_head", lang, paste(lab(input$coal, lang), collapse = " + "), n)),
        if (n >= MAJORITY) tr("coal_res_yes", lang, MAJORITY) else
          tr("coal_res_no", lang, MAJORITY - n, MAJORITY)
      ))
    }
    draws <- rowSums(apply(s$sim_seats[, , k, drop = FALSE], c(1, 3), sum))
    q <- quantile(draws, c(0.05, 0.95), type = 1, names = FALSE)
    p(
      tags$b(tr("coal_head", lang, paste(lab(input$coal, lang), collapse = " + "), sum(s$seats[, k]))),
      tr("coal_body", lang, interval(q[1], q[2]), MAJORITY, prob(mean(draws >= MAJORITY)))
    )
  })

  # Province panel ----------------------------------------------------------------

  output$prov_title <- renderText({
    if (is.null(selected())) return(tr("prov_default", lang))
    a <- area_of(selected(), lang)
    now <- sum(base$seats[a$rows])
    before <- sum(base$seats_2023[a$rows])
    paste0(tr("prov_head", lang, a$name, now), if (now != before) tr("prov_was", lang, before))
  })

  output$province <- renderUI({
    if (is.null(selected())) return(p(class = "text-muted", tr("prov_empty", lang)))
    a <- area_of(selected(), lang)
    i <- a$rows
    s <- sim()
    # The last seat is a province matter; a community only adds its provinces up.
    last <- if (a$ccaa) tr("ccaa_note", lang) else {
      ls <- last_seat(s, base, i)
      tr("last_seat", lang, lab(ls$winner, lang, a$cpro), lab(ls$runner, lang, a$cpro),
         fmt_num(ls$gap, lang, 2))
    }
    if (showing_results()) {
      df <- summarise_seats(s, base, i)
      won <- df[df$seats > 0, ]
      return(tagList(
        div(class = "strip", lapply(seq_len(nrow(won)), function(k) {
          lapply(seq_len(won$seats[k]), function(m) chip(won$code[k], lang, 15, cpro = a$cpro))
        })),
        party_table(df, lang, cpro = a$cpro, result = TRUE),
        p(class = "small text-muted mt-2", last)
      ))
    }
    # The projection is compared with what the party got here on 29 November.
    df <- with_29n(summarise_seats(s, base, i), i)
    tagList(
      party_table(df, lang, probs = seat_probs(s, i), show_p = TRUE, cpro = a$cpro),
      tier_legend(lang),
      p(class = "small text-muted mt-2", tr("tier_note", lang)),
      p(class = "small text-muted", last, tr("pseat_note", lang), tr("vs29n_note", lang))
    )
  })

  # Polls tab -----------------------------------------------------------------------

  output$polls_plot <- renderPlotly({
    validate(need(has_polls, tr("polls_none", lang)))
    dates <- pl$polls$date
    # Shown from CHART_START; the curves are still fitted on every poll.
    span <- c(max(CHART_START, min(dates)), max(dates))
    grid <- seq(span[1], span[2], by = 1)
    curves <- trend_curve(dates, pl$pollster, pl$shares[, POLLED, drop = FALSE], grid)
    in_view <- dates >= span[1]
    fig <- plot_ly()
    for (p in POLLED[order(-ifelse(is.na(trend), 0, trend))]) {
      y <- ifelse(in_view, pl$shares[, p], NA)
      if (all(is.na(y))) next
      name <- poll_lab(p, lang)
      # Parties around 1% or less crowd the bottom of the chart: off until asked for.
      show <- if (isTRUE(trend[[p]] >= 1)) TRUE else "legendonly"
      has_line <- any(!is.na(curves[, p]))
      fig <- add_markers(
        fig, x = dates[!is.na(y)], y = y[!is.na(y)], name = name, legendgroup = p,
        showlegend = !has_line, visible = show, hoverinfo = "text",
        text = sprintf("%s · %s<br>%s: %s%%", fmt_date(dates), pl$polls$firm, name,
                       fmt_num(y, lang))[!is.na(y)],
        marker = list(color = col(p), size = 8, opacity = 0.5,
                      line = list(color = "#ffffff", width = 1))
      )
      if (has_line) {
        line_y <- curves[, p]
        fig <- add_lines(
          fig, x = grid, y = line_y, name = name, legendgroup = p, visible = show,
          hoverinfo = "text", connectgaps = FALSE,
          text = tr("plot_trend", lang, name, fmt_date(grid), fmt_num(line_y, lang)),
          line = list(color = col(p), width = 2)
        )
      }
    }
    fig |>
      layout(
        xaxis = list(title = "", showgrid = FALSE, tickformat = "%d-%m",
                     # Half a day of margin on the left, so dots on the first
                     # day are not cut; a little room on the right.
                     range = c(paste(span[1] - 1, "12:00"), as.character(span[2] + 3))),
        yaxis = list(title = "", ticksuffix = "%", rangemode = "tozero", gridcolor = "#eeeeee",
                     zeroline = FALSE),
        legend = list(orientation = "h", y = -0.12), hovermode = "closest",
        margin = list(l = 40, r = 20, t = 10, b = 10),
        separators = if (lang == "en") ".," else ",."
      ) |>
      config(displayModeBar = FALSE)
  })

  output$polls_tbl <- renderTable({
    validate(need(has_polls, tr("polls_none", lang)))
    sh <- rbind(trend, avg, pl$shares[, POLLED, drop = FALSE])
    sh <- matrix(ifelse(is.na(sh), "", fmt_num(sh, lang)), nrow(sh),
                 dimnames = list(NULL, poll_lab(POLLED, lang)))
    out <- data.frame(c("", "", ifelse(pl$in_avg, "●", "")),
                      c(tr("trend", lang), tr("average", lang), fmt_date(pl$polls$date)),
                      c("", "", pl$polls$firm),
                      c("", "", fmt_int(pl$polls$n, lang)),
                      sh, check.names = FALSE)
    names(out)[1:4] <- c(" ", tr("col_date", lang), tr("col_firm", lang), tr("col_sample", lang))
    out
  }, striped = TRUE, spacing = "s", align = paste0("lll", strrep("r", length(POLLED) + 1)))

  # Polls vs result tab ----------------------------------------------------------

  output$cmp_plot <- renderPlotly({
    validate(need(has_polls, tr("polls_none", lang)))
    view <- input$cmp_view
    total <- view == "total"
    dates <- pl$polls$date
    # Per-party errors of a poll, for the tooltip of the total view.
    detail <- function(e) {
      paste(sprintf("%s %s", poll_lab(TOTAL_PARTIES, lang), signed(e[TOTAL_PARTIES], lang)),
            collapse = " · ")
    }
    if (total) {
      y <- cmp$total
      tip <- vapply(seq_along(y), function(k) {
        paste0(tr("cmp_tip_total", lang, fmt_num(y[k], lang)), "<br>", detail(cmp$err[k, ]))
      }, "")
      day <- cmp$day_total
    } else {
      y <- cmp$err[, view]
      tip <- tr("cmp_tip_party", lang, poll_lab(view, lang),
                fmt_num(y + cmp$result[[view]], lang), fmt_num(cmp$result[[view]], lang),
                signed(y, lang))
      day <- lapply(cmp$day_err, function(m) m[, view])
    }
    head <- sprintf("%s · %s (n = %s)", fmt_date(dates), pl$polls$firm,
                    ifelse(is.na(pl$polls$n), "?", fmt_int(pl$polls$n, lang)))
    # Shown from CHART_START, like the Polls tab.
    shown <- !is.na(y) & dates >= cmp$grid[1]
    fig <- plot_ly()
    for (latest in c(FALSE, TRUE)) {
      k <- shown & pl$in_avg == latest
      fig <- add_markers(
        fig, x = dates[k], y = y[k], hoverinfo = "text", text = paste0(head[k], "<br>", tip[k]),
        name = tr(if (latest) "cmp_latest" else "cmp_earlier", lang),
        marker = list(color = if (latest) "#333333" else "#AAAAAA", size = if (latest) 9 else 7,
                      opacity = if (latest) 0.85 else 0.6, line = list(color = "#ffffff", width = 1))
      )
    }
    lines <- list(trend = list(key = "cmp_trend", colour = "#0073CF", dash = "solid"),
                  avg = list(key = "cmp_avg", colour = "#E2620E", dash = "dash"))
    for (s in names(lines)) {
      v <- day[[s]]
      name <- tr(lines[[s]]$key, lang)
      fig <- add_lines(
        fig, x = cmp$grid, y = v, name = name, hoverinfo = "text",
        text = paste0(tr("cmp_tip_day", lang, name, fmt_date(cmp$grid)), "<br>",
                      if (total) tr("cmp_tip_total", lang, fmt_num(v, lang)) else
                        sprintf("%s (%s)", fmt_num(v + cmp$result[[view]], lang), signed(v, lang))),
        line = list(color = lines[[s]]$colour, width = 2.5, dash = lines[[s]]$dash)
      )
    }
    fig |>
      layout(
        xaxis = list(title = "", showgrid = FALSE, tickformat = "%d-%m",
                     range = c(paste(cmp$grid[1] - 1, "12:00"), as.character(max(cmp$grid) + 2))),
        yaxis = list(title = tr(if (total) "cmp_y_total" else "cmp_y_party", lang),
                     rangemode = if (total) "tozero" else "normal", gridcolor = "#eeeeee",
                     zeroline = !total, zerolinecolor = "#888888", zerolinewidth = 1.5),
        legend = list(orientation = "h", y = -0.12), hovermode = "closest",
        margin = list(l = 50, r = 20, t = 10, b = 10),
        separators = if (lang == "en") ".," else ",."
      ) |>
      config(displayModeBar = FALSE)
  })

  output$cmp_tbl <- renderTable({
    validate(need(has_polls, tr("polls_none", lang)))
    latest <- which(pl$in_avg)
    latest <- latest[order(cmp$total[latest], na.last = TRUE)]
    err <- rbind(cmp$final$trend, cmp$final$avg, cmp$err[latest, , drop = FALSE])
    fmt_err <- function(x) ifelse(is.na(x), "", signed(x, lang))
    out <- data.frame(
      c(tr("result_row", lang), tr("trend", lang), tr("average", lang), pl$polls$firm[latest]),
      c("", "", "", fmt_date(pl$polls$date[latest])),
      c("", "", "", fmt_int(pl$polls$n[latest], lang)),
      c("", fmt_num(c(cmp$final_total, cmp$total[latest]), lang)),
      rbind(fmt_num(cmp$result, lang), matrix(fmt_err(err), nrow(err))),
      check.names = FALSE
    )
    out[[4]][out[[4]] == "NA"] <- ""
    names(out) <- c(tr("col_firm", lang), tr("col_date", lang), tr("col_sample", lang),
                    tr("col_total", lang), poll_lab(COMPARED, lang))
    out
  }, striped = TRUE, spacing = "s", align = paste0("lll", strrep("r", length(COMPARED) + 1)))
}

# ui() also answers the two data files (Shiny matches the whole path).
shinyApp(ui, server, uiPattern = "/(export/projection[.](json|csv))?")
