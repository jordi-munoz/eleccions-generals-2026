# Publishes the app to its Hugging Face Space. Run from the project root:
#   Rscript scripts/deploy.R
# Needs the Hugging Face command-line tool (`hf`), logged in once with
# `hf auth login`. The Space rebuilds by itself after the upload (a few
# minutes; longer if the Dockerfile changed).
SPACE <- "jordimunoz/eleccions-generals-2026"

hf <- Sys.which("hf")
if (!nzchar(hf)) stop("The `hf` tool is not installed or not on PATH.")

# Only what the app needs at run time: the 2019 results, the launcher and the
# helper scripts stay out. The local copy of POLITICO's polls stays out too,
# because a public Space would redistribute it.
files <- c(
  "app.R",
  list.files("R", full.names = TRUE),
  list.files(pattern = "^(method|dhondt)_.*[.]md$"),
  file.path("data", c("provinces.rds", "aa_prior.csv", "totales_escrutinio_2_268.csv",
                      "candidaturas_2.csv")),
  file.path("PROV_02_202307_1", "PROV_02_202307_1.xlsx")
)
stopifnot(all(file.exists(files)))

# The Space folder: those files, plus the Space's own Dockerfile and README
# (its settings header) from space/.
dir <- file.path(tempdir(), "space")
unlink(dir, recursive = TRUE)
for (d in unique(dirname(files))) dir.create(file.path(dir, d), recursive = TRUE, showWarnings = FALSE)
stopifnot(file.copy(files, file.path(dir, files)))
stopifnot(file.copy(list.files("space", full.names = TRUE), dir))

# --delete removes files of these kinds that are on the Space but no longer
# in the folder; files being uploaded are kept.
status <- system2(hf, c(
  "upload", SPACE, shQuote(normalizePath(dir)), ".",
  "--repo-type=space",
  "--commit-message", shQuote(paste("Deploy", format(Sys.time(), "%Y-%m-%d %H:%M"))),
  "--delete", shQuote("*.R"), "--delete", shQuote("*.md"),
  "--delete", shQuote("data/*"), "--delete", shQuote("PROV_*/*")
))
if (status != 0) stop("Upload failed.")
cat("Uploaded. Build status and logs: https://huggingface.co/spaces/", SPACE, "\n", sep = "")
