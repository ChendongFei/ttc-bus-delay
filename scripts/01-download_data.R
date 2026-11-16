#### Preamble ####
# Purpose: Download the TTC bus delay data published on the Toronto Open
#          Data Portal and save it in CSV and Parquet formats.
# Author: Chendong Fei
# Date: 21 November 2024
# Contact: chendongfei0912@gmail.com
# License: MIT
# Data: https://open.toronto.ca/dataset/ttc-bus-delay-data/

#### Workspace setup ####
library(opendatatoronto)
library(readxl)
library(arrow)

#### Download data ####
# The portal distributes the 2024 delay data as an Excel workbook.
# Download it from the link above and place it at:
#   data/raw/ttc-bus-delay-data-2024.xlsx
raw_data <- read_excel("data/raw/ttc-bus-delay-data-2024.xlsx",
                       sheet = 1, guess_max = 10000)

#### Save data ####
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
write.csv(raw_data, "data/raw/ttc-bus-delay-data-2024.csv", row.names = FALSE)
write_parquet(raw_data, "data/raw/ttc-bus-delay-data-2024.parquet")
