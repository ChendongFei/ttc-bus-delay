# TTC Bus Delay Analysis

Which TTC bus incidents actually delay service, and when is the network most vulnerable? This project analyses 50,039 TTC bus incident records from January to October 2024 (Toronto Open Data) and models the probability that a logged incident involves a real delay, using logistic regression as the main model and gradient boosting as a predictive benchmark.

The analysis is implemented in R (the primary pipeline), with the headline metrics also written in SQL, an independent Python implementation of the full pipeline, and a Power BI dashboard package, so the same results can be checked in each tool.

## Key findings

- **Morning peak vulnerability.** The share of incidents involving a delay climbs steeply after 5 AM and peaks between 6 and 9 AM (about 92 to 94 percent of logged incidents in those hours involve a delay), consistent with higher demand and tighter headways during the morning rush.
- **Delay minutes concentrate in the same window.** Weekday incidents in the 7, 8 and 9 o'clock hours account for 15.6% of all delay minutes in the data (165,606 of 1,064,488 minutes), led by routes 935, 35 and 41. See query 7 in `sql/metrics.sql` and `python/outputs/delay_minutes_summary.csv`.
- **Incident type matters most.** Mechanical issues are the single largest category (16,642 incidents, a third of the total), followed by operator related operations incidents and security incidents. Incident type, route, and direction all carry significant signal about delay risk.
- **The logistic model performs well.** On a held out test set it reaches 92.07% accuracy (precision 94.23%, recall 97.08%, F1 95.63%, ROC-AUC 0.8888). Gradient boosting scores a slightly higher AUC (0.8914) but is harder to interpret, so the logistic model is the primary result: its coefficients say which factors raise or lower delay risk, not just that risk is high.
- **Read the accuracy with the base rate.** 88.6% of logged incidents involve a delay, so a trivial model that always predicts "delay" already scores 88.6% accuracy. The model's value is in ranking and explaining risk (AUC, per factor coefficients), not in the headline accuracy alone.

Full write up, diagnostics, and discussion: [paper/paper.qmd](paper/paper.qmd).

## Results

| Model | Metric | Value |
|---|---|---|
| Logistic regression | Accuracy | 0.9207 |
| Logistic regression | Precision | 0.9423 |
| Logistic regression | Recall | 0.9708 |
| Logistic regression | F1-Score | 0.9563 |
| Logistic regression | ROC-AUC | 0.8888 |
| Gradient boosting | Accuracy | 0.9112 |
| Gradient boosting | Precision | 0.9132 |
| Gradient boosting | Recall | 0.9942 |
| Gradient boosting | F1-Score | 0.9520 |
| Gradient boosting | ROC-AUC | 0.8914 |

Test set: stratified 20% holdout, split seed 42. See `results/model_metrics.csv`.

## SQL

`sql/metrics.sql` computes the headline numbers directly from the cleaned dataset: overall delay share, delay share by hour of day, incident mix by type, delay share by day of week, the highest delay routes, and delay share by direction. The queries are standard SQL (verified against SQLite) and reproduce the R pipeline's figures exactly, including the 07:00 delay share peak of 0.942 and Mechanical as the largest category at 16,642 incidents. A final pair of queries works on the raw records to total the delay minutes themselves, which is where the 15.6% morning peak figure comes from.

## Python implementation

`python/analysis.py` reimplements the whole pipeline in Python (pandas and scikit-learn): the same cleaning rules, the same features, a stratified 80/20 split with seed 42, and the same two models. Its logistic regression lands close to the R model; the gradient boosting run is weaker at the same headline settings, which is reported as is.

| Model (Python) | Accuracy | Precision | Recall | F1 | ROC-AUC |
|---|---|---|---|---|---|
| Logistic regression | 0.9257 | 0.9443 | 0.9735 | 0.9587 | 0.9020 |
| Gradient boosting | 0.8982 | 0.8995 | 0.9964 | 0.9455 | 0.8631 |

See `python/outputs/` for the full metrics, EDA tables, and the largest logistic coefficients.

## Power BI

`powerbi/` holds a dashboard package: the cleaned dataset as a CSV, the DAX measures (incident count, delay share, distinct routes, and the hour and day sort columns), and a step by step guide to assembling the two page dashboard in Power BI Desktop. See [powerbi/README.md](powerbi/README.md).

## Data

Source: [TTC Bus Delay Data](https://open.toronto.ca/dataset/ttc-bus-delay-data/), City of Toronto Open Data Portal, released under the Open Government Licence for the City of Toronto. The raw file is not redistributed here; `scripts/01-download_data.R` documents how it was obtained and converted. See [data/README.md](data/README.md) for the data dictionary.

The modelling target is `delay`: 1 when the incident's recorded `Min Delay` is greater than zero, 0 otherwise. Incidents are logged even when no delay resulted, which is what makes the classification meaningful.

## Repository structure

- `scripts/01-download_data.R`: converts the portal's Excel release to CSV and Parquet
- `scripts/02-clean_data.R`: builds the analysis dataset and the `delay` target
- `scripts/03-validate_data.R`: sanity tests for the analysis dataset (testthat)
- `scripts/04-eda.R`: delay patterns by hour, day of week, and incident type; figures to `results/`
- `scripts/05-model_data.R`: preprocessing, train/test split, logistic regression and gradient boosting, metrics and ROC figure
- `paper/`: full report (Quarto source and bibliography)
- `results/`: model metrics and figures
- `models/`: fitted model objects (created by `scripts/05-model_data.R`, not tracked)
- `sql/metrics.sql`: the headline metrics as SQL queries
- `python/`: independent Python implementation (`analysis.py`, `requirements.txt`, `outputs/`)
- `powerbi/`: dashboard package (dataset CSV, DAX measures, build guide)

## Reproduce

Requires R with the tidyverse, arrow, caret, pROC, gbm, broom, testthat, and opendatatoronto packages.

```bash
# 1. Download the 2024 workbook from the Toronto Open Data link above and
#    save it as data/raw/ttc-bus-delay-data-2024.xlsx
Rscript scripts/01-download_data.R
Rscript scripts/02-clean_data.R
Rscript scripts/03-validate_data.R
Rscript scripts/04-eda.R
Rscript scripts/05-model_data.R
```

The Python implementation runs from the raw CSV produced by step 1:

```bash
python -m pip install -r python/requirements.txt
python python/analysis.py
```

## Limitations

- The data cover January to October 2024 only, and reflect what TTC staff logged; underreporting or inconsistent logging across routes would bias the patterns.
- `delay` collapses delay severity into a yes/no outcome. A one minute delay and a one hour delay count the same; the data support a severity model as a follow up.
- Predictors are observational attributes of the incident, so coefficients describe association within logged incidents, not the causal effect of changing an operational policy.
- The model is evaluated on a random holdout from the same period. Performance on a later period (temporal holdout) would be a stronger test.

## License

MIT, see [LICENSE](LICENSE). Data remains under the City of Toronto's Open Government Licence.
