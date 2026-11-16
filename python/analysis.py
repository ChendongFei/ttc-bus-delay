"""TTC bus delay analysis in Python: cleaning, EDA tables, and modelling.

This is an independent Python implementation of the same pipeline as the R
scripts in ../scripts. It starts from the raw CSV produced by
scripts/01-download_data.R, applies the same cleaning rules, and fits the
same two models (logistic regression and gradient boosting) on a stratified
80/20 split with seed 42. Results land in python/outputs/ and are close to,
but not numerically identical to, the R results: the split and the model
implementations differ in detail.

Run from the repository root:
    python -m pip install -r python/requirements.txt
    python python/analysis.py
"""

from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.ensemble import GradientBoostingClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    accuracy_score,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import train_test_split

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "python" / "outputs"
SEED = 42


def load_and_clean(raw_path):
    """Mirror scripts/02-clean_data.R."""
    d = pd.read_csv(raw_path)
    d["Min Delay"] = pd.to_numeric(d["Min Delay"], errors="coerce")
    d["Min Gap"] = pd.to_numeric(d["Min Gap"], errors="coerce")
    d["delay"] = (d["Min Delay"] > 0).astype(int)
    d = d.drop(columns=["Min Delay", "Min Gap", "Location"])
    d["Direction"] = d["Direction"].where(d["Direction"].isin(["N", "S", "W", "E"]))
    return d


def add_features(d):
    d = d.copy()
    # Hour of day from "HH:MM" / "HH:MM:SS".
    d["hour"] = d["Time"].astype(str).str.slice(0, 2).astype(int)
    # Impute the most frequent Direction, as in the R pipeline.
    d["Direction"] = d["Direction"].fillna(d["Direction"].mode()[0])
    return d


def eda_tables(d):
    hourly = (
        d.groupby("hour")["delay"]
        .agg(incidents="size", delay_share="mean")
        .reset_index()
    )
    by_incident = (
        d.groupby("Incident")["delay"]
        .agg(incidents="size", delay_share="mean")
        .reset_index()
        .sort_values("incidents", ascending=False)
    )
    return hourly, by_incident


def classification_metrics(y_true, prob):
    pred = (prob >= 0.5).astype(int)
    return {
        "Accuracy": accuracy_score(y_true, pred),
        "Precision": precision_score(y_true, pred),
        "Recall": recall_score(y_true, pred),
        "F1-Score": f1_score(y_true, pred),
        "ROC-AUC": roc_auc_score(y_true, prob),
    }


def delay_minutes_summary(raw_path):
    """Where the delay minutes sit (uses Min Delay before it is dropped).

    The models use a yes or no delay target, but the raw records also carry
    the delay length. Weekday incidents in the 7, 8 and 9 o'clock hours turn
    out to hold a disproportionate share of the total delay minutes.
    """
    raw = pd.read_csv(raw_path)
    raw["Min Delay"] = pd.to_numeric(raw["Min Delay"], errors="coerce").fillna(0)
    raw["hour"] = raw["Time"].astype(str).str.slice(0, 2).astype(int)
    total = raw["Min Delay"].sum()
    weekday = raw["Day"].isin(
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]
    )
    window = raw[weekday & raw["hour"].isin([7, 8, 9])]
    window_minutes = window["Min Delay"].sum()
    summary = pd.DataFrame(
        [
            {
                "total_delay_minutes": total,
                "window": "Weekdays, hours 7, 8 and 9",
                "window_delay_minutes": window_minutes,
                "window_share_of_total": window_minutes / total,
                "window_incidents": len(window),
            }
        ]
    )
    top_routes = (
        window.groupby("Route")["Min Delay"]
        .sum()
        .sort_values(ascending=False)
        .head(10)
        .rename("delay_minutes")
        .reset_index()
    )
    top_routes["share_of_window"] = top_routes["delay_minutes"] / window_minutes
    return summary, top_routes


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    raw_path = ROOT / "data" / "raw" / "ttc-bus-delay-data-2024.csv"
    summary, top_routes = delay_minutes_summary(raw_path)
    summary.to_csv(OUT / "delay_minutes_summary.csv", index=False)
    top_routes.to_csv(OUT / "delay_minutes_top_routes.csv", index=False)
    print(summary.to_string(index=False))

    d = add_features(load_and_clean(raw_path))
    print(f"Rows: {len(d)}  Delay share: {d['delay'].mean():.4f}")

    hourly, by_incident = eda_tables(d)
    hourly.to_csv(OUT / "delay_share_by_hour.csv", index=False)
    by_incident.to_csv(OUT / "incidents_by_type.csv", index=False)

    features = ["Route", "hour", "Day", "Incident", "Direction"]
    X = pd.get_dummies(d[features], columns=["Route", "Day", "Incident", "Direction"],
                       dtype=float)
    y = d["delay"].astype(int)
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=SEED, stratify=y
    )

    # Logistic regression, effectively unpenalized to mirror R's glm.
    logit = LogisticRegression(max_iter=1000, C=1e6)
    logit.fit(X_train, y_train)
    logit_metrics = classification_metrics(y_test, logit.predict_proba(X_test)[:, 1])

    # Gradient boosting with the same headline settings as the R gbm model.
    gbm = GradientBoostingClassifier(
        n_estimators=100, learning_rate=0.01, max_depth=3, random_state=SEED
    )
    gbm.fit(X_train, y_train)
    gbm_metrics = classification_metrics(y_test, gbm.predict_proba(X_test)[:, 1])

    rows = [
        {"model": "Logistic regression (Python)", "metric": k, "value": v}
        for k, v in logit_metrics.items()
    ] + [
        {"model": "Gradient boosting (Python)", "metric": k, "value": v}
        for k, v in gbm_metrics.items()
    ]
    metrics = pd.DataFrame(rows)
    metrics.to_csv(OUT / "model_metrics_python.csv", index=False)
    print(metrics.to_string(index=False))

    # Largest logistic coefficients, for a sense of what drives delay risk.
    coefs = pd.DataFrame({"feature": X.columns, "coefficient": logit.coef_[0]})
    coefs = (
        coefs.assign(abs_coef=coefs["coefficient"].abs())
        .sort_values("abs_coef", ascending=False)
        .head(15)
        .drop(columns="abs_coef")
    )
    coefs.to_csv(OUT / "logit_coefficients_top.csv", index=False)


if __name__ == "__main__":
    main()
