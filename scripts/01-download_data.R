#### Preamble ####
# Purpose: Download the TTC bus delay data published on the Toronto Open
#          Data Portal, keep the January to October 2024 study window, and
#          save it in CSV and Parquet formats.
# Author: Chendong Fei
# Date: 21 November 2024 (study window pinned 28 November 2026)
# Contact: chendongfei0912@gmail.com
# License: MIT
# Data: https://open.toronto.ca/dataset/ttc-bus-delay-data/

#### Workspace setup ####
library(readxl)
library(arrow)

#### Download data ####
# The portal distributes the 2024 delay data as an Excel workbook. In January
# 2025 the January to October file was replaced by a full-year file, so the
# study window is applied here and checked against a fingerprint.
url <- paste0(
  "https://ckan0.cf.opendata.inter.prod-toronto.ca/dataset/",
  "e271cdae-8788-4980-96ce-6a5c95bc6618/resource/",
  "7823b829-9952-4e4c-ac8f-0fe2ef53901c/download/ttc-bus-delay-data-2024.xlsx"
)
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
xlsx_path <- "data/raw/ttc-bus-delay-data-2024.xlsx"
if (!file.exists(xlsx_path)) {
  download.file(url, xlsx_path, mode = "wb")
}

raw_data <- read_excel(xlsx_path, sheet = 1, guess_max = 10000)

#### Study window: 1 January to 31 October 2024 ####
raw_data <- raw_data[as.Date(raw_data$Date) >= as.Date("2024-01-01") &
                       as.Date(raw_data$Date) <= as.Date("2024-10-31"), ]

# Fingerprint of the analysed subset; stop if the source records changed.
minutes <- as.numeric(raw_data$`Min Delay`)
stopifnot(
  nrow(raw_data) == 50039,
  sum(minutes > 0, na.rm = TRUE) == 44338,
  sum(minutes, na.rm = TRUE) == 1064488
)

#### Save data ####
write.csv(raw_data, "data/raw/ttc-bus-delay-data-2024.csv", row.names = FALSE)
write_parquet(raw_data, "data/raw/ttc-bus-delay-data-2024.parquet")
