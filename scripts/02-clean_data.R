#### Preamble ####
# Purpose: Clean the raw TTC bus delay data and build the analysis dataset.
# Author: Chendong Fei
# Date: 21 November 2024
# Contact: chendongfei0912@gmail.com
# License: MIT

#### Workspace setup ####
library(tidyverse)
library(arrow)


#### Load data ####
data <- read_csv("data/raw/ttc-bus-delay-data-2024.csv", show_col_types = FALSE)

#### Clean data ####
data <- data %>%
  mutate(
    `Min Delay` = as.numeric(`Min Delay`),
    `Min Gap` = as.numeric(`Min Gap`)
  )

# 1 if the incident caused a delay. Incidents with 0 minutes are logged too.
data <- data %>%
  mutate(delay = ifelse(`Min Delay` > 0, 1, 0))

data <- data %>%
  select(-`Min Delay`, -`Min Gap`, -Location) %>%
  mutate(
    # anything that is not a compass direction becomes NA
    Direction = ifelse(Direction %in% c("N", "S", "W", "E"), Direction, NA)
  )

#### Save data ####
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
write.csv(data, "data/processed/analysis_data.csv", row.names = FALSE)
write_parquet(data, "data/processed/analysis_data.parquet")

