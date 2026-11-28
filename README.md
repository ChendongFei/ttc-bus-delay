# TTC Bus Delay Operational Analysis

Which TTC bus incidents actually delay service, and when is the network most vulnerable? This project analyses **50,039 TTC bus incident records from January to October 2024** (Toronto Open Data), finds where the delay minutes concentrate, and models the probability that a logged incident involves a real delay with gradient boosting and logistic regression.

**Stack:** SQL (cleaning, feature engineering, metrics) · Python (pandas, scikit-learn) · R (original modelling pipeline and written report) · Power BI (two-page dashboard). Every headline number is produced in at least two tools and the runs check each other.

**Project history:** this started as a university course project in 2024 (the original R analysis and the report in `paper/`). It was reorganized and uploaded to GitHub in 2026, when the SQL and Python pipeline, the Power BI dashboard and the reproducibility checks were added, so the commit history starts in 2026.

## Key findings

- **Delay minutes concentrate in the weekday morning peak.** Weekday incidents between 7 and 9 AM (the 7, 8 and 9 o'clock hours, 07:00 to 09:59) account for **15.6% of all delay minutes** (165,606 of 1,064,488), against 10.2% of incidents. **Routes 935, 35 and 41** lead that window, together 23.8% of its delay minutes. Route 935 gets there with 59 incidents averaging 232 minutes each, so the ranking is driven by long disruptions rather than many small ones (see the sensitivity check below).
- **Gradient boosting reaches 91% accuracy (F1 0.95).** On a stratified 20% holdout the gradient boosting model scores 91.12% accuracy, F1 0.952 and ROC-AUC 0.891; logistic regression scores 92.07% accuracy, F1 0.956 and ROC-AUC 0.889.
- **Read the accuracy against the base rate.** 88.6% of logged incidents involve a delay, so always predicting "delay" already scores 88.6% accuracy and F1 0.940. The models' value is in ranking risk (AUC about 0.89 against 0.5 for the baseline) and in what the coefficients say about which incidents cause delays.
- **Morning peak vulnerability.** The share of incidents that cause a delay climbs steeply after 5 AM and peaks at 94.2% in the 7 o'clock hour.
- **Incident type matters most.** Mechanical issues are the largest category (16,642 incidents, a third of the total) and delay service 98% of the time; "General Delay" entries delay service only 36% of the time.

## Pipeline

```
Toronto Open Data (2024 workbook)
  └─ python/download.py ─ keeps Jan–Oct 2024, verifies a fingerprint of the subset
       └─ sql/clean.sql ─── cleaning + feature engineering in SQL
            │                (target, valid directions, hour, weekday, weekday AM peak,
            │                 month, route incident counts)
            ├─ sql/metrics.sql ── headline metrics, incl. delay-minutes window and top routes
            └─ python/analysis.py ── pandas cross-check of the SQL figures (stops on mismatch),
                                     scikit-learn models, baseline, temporal holdout, sensitivity
R pipeline (scripts/01–05): same cleaning rules, glm + gbm, figures, written report in paper/
Power BI (powerbi/): two-page dashboard (.pbix and PBIP), DAX measures, screenshots
```

## Model results

Stratified 80/20 split, seed 42, threshold 0.5. R results are in `results/model_metrics.csv`; Python results in `python/outputs/`.

| Model | Accuracy | Precision | Recall | F1 | ROC-AUC |
|---|---:|---:|---:|---:|---:|
| Gradient boosting (R gbm) | **0.9112** | 0.9132 | 0.9942 | **0.9520** | 0.8914 |
| Logistic regression (R glm) | 0.9207 | 0.9423 | 0.9708 | 0.9563 | 0.8888 |
| Logistic regression (Python) | 0.9257 | 0.9442 | 0.9736 | 0.9587 | 0.9024 |
| Gradient boosting (Python, same settings) | 0.8982 | 0.8995 | 0.9964 | 0.9455 | 0.8631 |
| Always predict "delay" (baseline) | 0.8861 | 0.8861 | 1.0000 | 0.9396 | 0.5000 |

The scikit-learn gradient boosting model uses the same headline settings as R's gbm (100 trees, learning rate 0.01, depth 3) and lands lower, because the two libraries grow and shrink trees differently. With so few, heavily shrunk trees both models predict "no delay" for only a small number of incidents; their gain over the baseline is in ranking (AUC), not in the 0.5-threshold accuracy.

**Temporal holdout** (train January to August, test September and October), from `python/outputs/model_baseline_and_temporal.csv`:

| Model (Python) | Accuracy | F1 | ROC-AUC |
|---|---:|---:|---:|
| Logistic regression | 0.9052 | 0.9465 | 0.8861 |
| Gradient boosting | 0.8727 | 0.9318 | 0.8333 |
| Always predict "delay" | 0.8696 | 0.9302 | 0.5000 |

Performance holds up on later months for logistic regression; gradient boosting at these settings drops close to the baseline on accuracy while keeping a useful AUC.

## Delay-minutes sensitivity

Delay length is very skewed (median 11 minutes, 99th percentile 264, maximum 975). `python/outputs/delay_minutes_sensitivity.csv` recomputes the weekday 7 to 9 AM share:

| Variant | Window share of delay minutes | Window share of incidents |
|---|---:|---:|
| All incidents (headline) | 15.6% | 10.2% |
| Each incident capped at the 99th percentile (264 min) | 12.8% | 10.2% |
| Incidents of 300 minutes or more excluded | 9.2% | 10.2% |

The concentration of delay minutes in the morning peak comes from a relatively small number of long disruptions in that window. For operations that is the actionable part (those long incidents on routes 935, 35 and 41 are what a response plan would target), but it means the 15.6% figure should be read as "long disruptions cluster in the weekday morning peak", not "every morning incident is longer".

## SQL

- `sql/clean.sql`: builds the model-ready `incidents` table from the raw records in SQLite: types the columns, applies the study window, creates the `delay` target, keeps valid compass directions, and engineers `hour`, `is_weekday`, `weekday_am_peak`, `month` and `route_incidents` (a window function).
- `sql/metrics.sql`: overall delay share, delay share by hour, day and direction, incident mix, highest-delay routes, and the delay-minutes window with its top routes. `python/analysis.py` runs every query and saves each result to `python/outputs/sql/`.

## Power BI

`powerbi/` holds a two-page Power BI dashboard showing delay patterns by hour, route and incident type, as `ttc-bus-delay.pbix` (data included) and as a Power BI Project (`ttc-bus-delay.pbip`, text files). The Overview page has headline cards, slicers for incident type, direction and month, delay share by hour and by day, and incidents by type. The second page compares delay share across routes and splits each incident type into delayed and not delayed. See [powerbi/README.md](powerbi/README.md) for details and the DAX measures.

| Overview | Routes and incident types |
|---|---|
| [![Overview page](powerbi/screenshots/overview.png)](powerbi/screenshots/overview.png) | [![Routes and incident types page](powerbi/screenshots/routes.png)](powerbi/screenshots/routes.png) |

## Reproduce

Python 3.12 (SQL runs in the bundled SQLite):

```bash
python -m pip install -r python/requirements.txt
python python/download.py      # Jan–Oct 2024 subset, fingerprint-checked
python python/analysis.py      # SQL cleaning + metrics, models, checks -> python/outputs/
```

R (tidyverse, arrow, caret, pROC, gbm, broom, testthat, readxl):

```bash
Rscript scripts/01-download_data.R   # downloads if needed, applies the same window and fingerprint
Rscript scripts/02-clean_data.R
Rscript scripts/03-validate_data.R
Rscript scripts/04-eda.R
Rscript scripts/05-model_data.R
```

**Why the study window is pinned.** The portal replaced the January to October 2024 file with a full-year file (59,643 rows) in January 2025. Both download scripts keep 1 January to 31 October 2024 and stop unless the subset has exactly 50,039 incidents, 44,338 with a delay and 1,064,488 delay minutes. Verified on 28 November 2026: both pipelines reproduce every committed result from a fresh download.

## Data

Source: [TTC Bus Delay Data](https://open.toronto.ca/dataset/ttc-bus-delay-data/), City of Toronto Open Data Portal, Open Government Licence for the City of Toronto. Raw files are not redistributed. See [data/README.md](data/README.md) for the data dictionary.

The modelling target is `delay`: 1 when the incident's recorded `Min Delay` is greater than zero, 0 otherwise. Incidents are logged even when no delay resulted, which is what makes the classification meaningful. `Min Delay` and `Min Gap` are removed from the model features because they define (or nearly define) the target.

## Limitations

- January to October 2024 only, as logged by TTC staff; underreporting or inconsistent logging across routes would bias the patterns.
- `delay` collapses severity into yes/no. A severity model on delay minutes is a natural follow-up, and the skew above shows it would need to handle very long incidents explicitly.
- Coefficients describe association within logged incidents, not the causal effect of an operational change.
- Direction is missing for 7,808 incidents and is imputed with the most common direction, following the original pipeline. Missingness is itself informative (75% of those incidents involve a delay against 91% when a direction is recorded), so a "missing" category would be a better choice in a revision.
- Routes with very few incidents get extreme logistic coefficients (about ±10); pooling rare routes would stabilise them.
- 176 rows repeat an earlier row exactly. They are kept, because two identical incidents on the same route, time and vehicle can be genuine, but they are worth checking with TTC.

## Repository structure

- `python/download.py`, `python/analysis.py`, `python/outputs/`: SQL + Python pipeline and its outputs
- `sql/clean.sql`, `sql/metrics.sql`: cleaning, feature engineering and metrics in SQL
- `scripts/01`–`05`: R pipeline (download, clean, validate, EDA, models)
- `results/`: R model metrics and figures
- `paper/`: written report (Quarto source and bibliography)
- `powerbi/`: Power BI dashboard (.pbix and PBIP), DAX measures, screenshots

## License

MIT, see [LICENSE](LICENSE). Data remains under the City of Toronto's Open Government Licence.
