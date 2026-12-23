# TTC Bus Delay Analysis

Which TTC bus incidents actually delay service, and where do the delay minutes come from? This project uses 50,039 incidents logged by the TTC from January to October 2024 (Toronto Open Data).

**Tools:** SQL (SQLite), Python (pandas, scikit-learn), R (tidyverse, gbm), Power BI

This started as a university course project in 2024, written in R. It was reorganized for GitHub in 2026: the SQL and Python version and the Power BI dashboard were added, and the report in `paper/` was corrected and shortened.

## Findings

**1. Incident type matters most.** 88.6% of logged incidents cause a delay, but it depends heavily on the type: 98% for Mechanical (the largest group, 16,642 incidents) and only 36% for General Delay.

**2. Weekday incidents between 7 and 9 AM (07:00 to 09:59) account for 15.6% of delay minutes** and 10.2% of incidents. Routes 935, 35 and 41 have the most delay minutes in that window.

**3. That peak comes mostly from diversions.** Diversions make up 62% of the morning-peak minutes. Without them the window has 10.3% of delay minutes and 10.0% of incidents, so there is no real peak left.

For routes 935, 35 and 41, 91% of the morning minutes come from 71 long incidents (300 minutes or more) between 28 February and 15 April 2024. Most are diversions near Pioneer Village Station and along Jane and Keele, and many have the same length on all three routes on the same day. York University [diverted buses off campus during its 2024 strike](https://www.yorku.ca/transportation/important-transportation-updates-during-the-labour-disruption), which fits the dates and places, but the TTC data does not record the reason.

| Weekday 7 to 9 AM | Share of delay minutes | Share of incidents |
|---|---:|---:|
| All incidents | 15.6% | 10.2% |
| Each incident capped at 264 min (99th percentile) | 12.8% | 10.2% |
| Without incidents of 300+ min | 9.2% | 10.0% |
| Without diversions | 10.3% | 10.0% |

**4. Gradient boosting predicts whether an incident causes a delay with 91% accuracy (F1 0.95).** Always guessing "delay" already gets 88.6%, so the gain is small. The model only uses incident type and route; hour, day and direction have no influence in it.

## Models

Random 80/20 split, stratified by outcome, seed 42.

| Model | Accuracy | F1 | ROC-AUC |
|---|---:|---:|---:|
| Gradient boosting (R) | 0.9136 | 0.9532 | 0.8965 |
| Logistic regression (R) | 0.9223 | 0.9569 | 0.9008 |
| Gradient boosting (Python) | 0.8982 | 0.9455 | 0.8631 |
| Logistic regression (Python) | 0.9257 | 0.9587 | 0.9024 |
| Always predict a delay | 0.8861 | 0.9396 | 0.5000 |

The 91% is from the R model. The scikit-learn model with the same settings (100 trees, learning rate 0.01, depth 3) gets 89.8%. Logistic regression does slightly better than boosting in both languages.

The Python models were also trained on January to August and tested on September and October:

| Model (Python) | Accuracy | F1 | ROC-AUC |
|---|---:|---:|---:|
| Logistic regression | 0.9096 | 0.9491 | 0.8875 |
| Gradient boosting | 0.8727 | 0.9318 | 0.8333 |
| Always predict a delay | 0.8696 | 0.9302 | 0.5000 |

## Dashboard

[![Overview page](powerbi/screenshots/overview.png)](powerbi/screenshots/overview.png)

`powerbi/ttc-bus-delay.pbix` has two pages: delays by hour, day and incident type, and delays by route. More in [powerbi/README.md](powerbi/README.md).

## How to run

Python 3.12:

```bash
python -m pip install -r python/requirements.txt
python python/download.py
python python/analysis.py
```

R (needs tidyverse, arrow, caret, pROC, gbm, broom, testthat, readxl):

```bash
Rscript scripts/01-download_data.R
Rscript scripts/02-clean_data.R
Rscript scripts/03-validate_data.R
Rscript scripts/04-eda.R
Rscript scripts/05-model_data.R
```

The report also needs Quarto, knitr and modelsummary: `quarto render paper/paper.qmd`, after scripts 01 and 02.

The city replaced the January to October file with a full-year one in January 2025. Both download scripts keep only January to October and stop if the totals no longer match.

## Files

- `sql/`: cleaning and summary queries, run by `python/analysis.py`
- `python/`: download, models and output tables
- `scripts/`, `results/`: R version and its results
- `paper/`: written report
- `powerbi/`: dashboard

## Limitations

- The model says whether there was a delay, not how long it was.
- Direction is missing for 7,808 incidents and filled with the most common value. Those incidents cause a delay less often (75% against 91%), so a separate "missing" category would be better.
- Some routes have very few incidents, and their logistic coefficients are not reliable.
- 176 rows are exact duplicates. They are kept because the data has no incident ID to tell whether they are errors.

Data: [TTC Bus Delay Data](https://open.toronto.ca/dataset/ttc-bus-delay-data/), Open Government Licence (Toronto). Code: MIT.
