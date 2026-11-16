FROM rocker/r-ver:4.5.2

# System libraries for sf (maps) and for reading web pages
RUN apt-get update && apt-get install -y --no-install-recommends \
      libgdal-dev libgeos-dev libproj-dev libudunits2-dev \
      libxml2-dev libcurl4-openssl-dev libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# R packages (the same list as run_app.R)
RUN install2.r --error --skipinstalled \
      shiny bslib leaflet sf readxl jsonlite httr2 rvest xml2 plotly

# Spaces run the container as user ID 1000
RUN useradd -m -u 1000 user
USER user
WORKDIR /home/user/app
COPY --chown=user . /home/user/app

EXPOSE 7860
CMD ["R", "--quiet", "-e", "shiny::runApp('.', host = '0.0.0.0', port = 7860)"]
