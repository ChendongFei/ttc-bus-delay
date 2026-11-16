#### Preamble ####
# Purpose: Exploratory analysis of TTC bus delay patterns: delay share by
#          hour of day, by day of week, and by incident type. Figures are
#          saved to results/.
# Author: Chendong Fei
# Date: 23 November 2024
# Contact: chendongfei0912@gmail.com
# License: MIT

#### Workspace setup ####
library(tidyverse)
library(arrow)

data <- read_parquet("data/processed/analysis_data.parquet")
dir.create("results", showWarnings = FALSE)

# Hour of day from the recorded incident time ("HH:MM" or "HH:MM:SS").
data <- data %>%
  mutate(hour = as.numeric(substr(Time, 1, 2)))

#### Delay share by hour ####
# Delays are already frequent around midnight, fall to a low at 4 to 5 AM,
# then climb steeply into the morning peak (6 to 9 AM), where roughly 92 to
# 94 percent of logged incidents involve an actual delay.
hourly <- data %>%
  group_by(hour) %>%
  summarise(incidents = n(), delay_share = mean(delay), .groups = "drop")

ggplot(hourly, aes(x = hour, y = delay_share)) +
  geom_line(colour = "#176B87", linewidth = 0.9) +
  geom_point(colour = "#176B87", size = 1.4) +
  scale_x_continuous(breaks = seq(0, 23, by = 2)) +
  scale_y_continuous(labels = scales::percent_format(accuracy = 1)) +
  labs(
    title = "Share of incidents involving a delay, by hour of day",
    x = "Hour of day",
    y = "Incidents with delay > 0 min"
  ) +
  theme_minimal()
ggsave("results/delay_share_by_hour.png", width = 8, height = 4.5, dpi = 160)

#### Delay share by day of week ####
daily <- data %>%
  mutate(Day = factor(Day, levels = c("Monday", "Tuesday", "Wednesday",
                                      "Thursday", "Friday", "Saturday", "Sunday"))) %>%
  group_by(Day) %>%
  summarise(incidents = n(), delay_share = mean(delay), .groups = "drop")

write_csv(daily, "results/delay_by_day.csv")

#### Incidents by type ####
by_incident <- data %>%
  count(Incident, sort = TRUE) %>%
  mutate(share = n / sum(n))

write_csv(by_incident, "results/incidents_by_type.csv")

ggplot(by_incident, aes(x = reorder(Incident, n), y = n)) +
  geom_col(fill = "#176B87") +
  coord_flip() +
  labs(
    title = "Logged incidents by type, Jan to Oct 2024",
    x = NULL,
    y = "Incidents"
  ) +
  theme_minimal()
ggsave("results/incidents_by_type.png", width = 8, height = 4.5, dpi = 160)
