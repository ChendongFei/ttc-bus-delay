#### Preamble ####
# Purpose: Sanity tests for the cleaned analysis dataset. Run after
#          02-clean_data.R; the modelling scripts assume these checks pass.
# Author: Chendong Fei
# Date: 23 November 2024
# Contact: chendongfei0912@gmail.com
# License: MIT

#### Workspace setup ####
library(testthat)
library(dplyr)
library(arrow)

analysis_data <- read_parquet("data/processed/analysis_data.parquet")

#### Tests ####
test_that("'delay' column contains only 0 and 1", {
  expect_true(all(analysis_data$delay %in% c(0, 1)))
})

test_that("'Direction' column contains only S, W, N, E, or NA", {
  valid_directions <- c("S", "W", "N", "E", NA)
  invalid <- analysis_data %>% filter(!(Direction %in% valid_directions))
  expect_true(
    nrow(invalid) == 0,
    info = paste("Invalid values found in 'Direction':",
                 paste(unique(invalid$Direction), collapse = ", "))
  )
})

test_that("No NA values in 'Incident' column", {
  expect_true(all(!is.na(analysis_data$Incident)))
})

test_that("Dataset is not empty and covers 2024", {
  expect_gt(nrow(analysis_data), 0)
  expect_true(all(startsWith(as.character(analysis_data$Date), "2024")))
})
