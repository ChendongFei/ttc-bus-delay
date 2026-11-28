# Data

Source: TTC Bus Delay Data, City of Toronto Open Data Portal
(https://open.toronto.ca/dataset/ttc-bus-delay-data/), Open Government
Licence for the City of Toronto. Coverage in this project: incidents dated
1 January to 31 October 2024 (50,039 records).

## Layout

- `raw/`: the portal release, restricted to 1 January to 31 October 2024 and
  fingerprint-checked, written by `python/download.py` or
  `scripts/01-download_data.R` (`ttc-bus-delay-data-2024.csv` / `.parquet`).
  Not tracked in git; download the workbook from the portal and run the
  script to recreate it.
- `processed/`: `analysis_data.csv` / `.parquet`, produced by
  `scripts/02-clean_data.R`. Not tracked in git.

## Columns (raw)

| Column | Description |
|---|---|
| Date | Incident date (2024) |
| Route | TTC bus route number |
| Time | Incident time of day |
| Day | Day of week |
| Location | Reported location (dropped in cleaning; high cardinality free text) |
| Incident | Incident category (Mechanical, Security, Operations - Operator, Diversion, Collision - TTC, General Delay, and others) |
| Min Delay | Delay in minutes attributed to the incident |
| Min Gap | Gap in service in minutes |
| Direction | Compass direction of travel (N, S, E, W; other values set to NA in cleaning) |
| Vehicle | Vehicle identifier |

## Derived column (processed)

| Column | Description |
|---|---|
| delay | 1 if `Min Delay` > 0, else 0. The modelling target. |
