"""TTC bus delay analysis in SQL and Python.

Cleans the raw incidents with sql/clean.sql, runs the queries in
sql/metrics.sql, then fits logistic regression and gradient boosting.
Results are written to python/outputs/.

Run python/download.py first.
"""

import re
import sqlite3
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
FEATURES = ["Route", "hour", "Day", "Incident", "Direction"]
CATEGORICAL = ["Route", "Day", "Incident", "Direction"]
METRIC_QUERIES = [
    "overview",
    "delay_share_by_hour",
    "incidents_by_type",
    "delay_share_by_day",
    "highest_delay_share_routes",
    "delay_share_by_direction",
    "delay_minutes_window",
    "delay_minutes_window_top_routes",
    "delay_minutes_window_by_type",
    "spring_diversions",
]


def sql_statements(path):
    """Split a .sql file into statements, dropping -- comments."""
    text = re.sub(r"--[^\n]*", "", path.read_text())
    return [s.strip() for s in text.split(";") if s.strip()]


def build_database(raw_path):
    """Load the raw incidents and run the SQL cleaning step."""
    con = sqlite3.connect(":memory:")
    raw = pd.read_csv(raw_path, dtype={"Route": str})
    raw.to_sql("incidents_raw", con, index=False)
    con.executescript((ROOT / "sql" / "clean.sql").read_text())
    return con


def run_metrics_sql(con):
    """Run every query in sql/metrics.sql and save each result."""
    sql_out = OUT / "sql"
    sql_out.mkdir(parents=True, exist_ok=True)
    statements = sql_statements(ROOT / "sql" / "metrics.sql")
    if len(statements) != len(METRIC_QUERIES):
        raise ValueError("sql/metrics.sql and METRIC_QUERIES are out of step")
    results = {}
    for name, statement in zip(METRIC_QUERIES, statements):
        results[name] = pd.read_sql_query(statement, con)
        results[name].to_csv(sql_out / f"{name}.csv", index=False)
    return results


def model_frame(con):
    """Model-ready data from the SQL-cleaned table."""
    d = pd.read_sql_query("SELECT * FROM incidents", con)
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


def delay_minutes_summary(d):
    """Morning-peak share of delay minutes, computed separately from the SQL."""
    total = d["min_delay"].sum()
    window = d[d["weekday_am_peak"] == 1]
    window_minutes = window["min_delay"].sum()
    summary = pd.DataFrame(
        [
            {
                "total_delay_minutes": total,
                "window": "Weekdays, hours 7, 8 and 9",
                "window_delay_minutes": window_minutes,
                "window_share_of_total": window_minutes / total,
                "window_incidents": len(window),
                "window_share_of_incidents": len(window) / len(d),
            }
        ]
    )
    top_routes = (
        window.groupby("Route")["min_delay"]
        .agg(delay_minutes="sum", incidents="size")
        .sort_values("delay_minutes", ascending=False)
        .head(10)
        .reset_index()
    )
    top_routes["share_of_window"] = top_routes["delay_minutes"] / window_minutes
    return summary, top_routes


def delay_minutes_sensitivity(d):
    """Recompute the morning-peak share without the longest incidents or diversions."""
    minutes = d["min_delay"]
    cap = minutes.quantile(0.99)
    everything = pd.Series(True, index=d.index)
    variants = [
        ("All incidents", minutes, everything),
        (f"Each incident capped at the 99th percentile ({cap:.0f} min)", minutes.clip(upper=cap), everything),
        ("Incidents of 300 minutes or more excluded", minutes, minutes < 300),
        ("Diversions excluded", minutes, d["Incident"] != "Diversion"),
    ]
    rows = []
    for label, values, keep in variants:
        peak = keep & (d["weekday_am_peak"] == 1)
        rows.append(
            {
                "variant": label,
                "window_share_of_delay_minutes": values[peak].sum() / values[keep].sum(),
                "window_share_of_incidents": peak.sum() / keep.sum(),
            }
        )
    return pd.DataFrame(rows)


def classification_metrics(y_true, prob):
    pred = (prob >= 0.5).astype(int)
    return {
        "Accuracy": accuracy_score(y_true, pred),
        "Precision": precision_score(y_true, pred),
        "Recall": recall_score(y_true, pred),
        "F1-Score": f1_score(y_true, pred),
        "ROC-AUC": roc_auc_score(y_true, prob),
    }


def fit_models(X_train, y_train):
    # A large C switches off almost all regularization, to match R's glm.
    logit = LogisticRegression(max_iter=1000, C=1e6).fit(X_train, y_train)
    # Same settings as the gbm model in scripts/05-model_data.R.
    gbm = GradientBoostingClassifier(
        n_estimators=100, learning_rate=0.01, max_depth=3, random_state=SEED
    ).fit(X_train, y_train)
    return {"Logistic regression": logit, "Gradient boosting": gbm}


def evaluate(models, X_test, y_test, label):
    rows = []
    for name, model in models.items():
        prob = model.predict_proba(X_test)[:, 1]
        for k, v in classification_metrics(y_test, prob).items():
            rows.append({"split": label, "model": name, "metric": k, "value": v})
    # Baseline: always predict a delay.
    base = y_test.mean()
    for k, v in {
        "Accuracy": base,
        "Precision": base,
        "Recall": 1.0,
        "F1-Score": 2 * base / (1 + base),
        "ROC-AUC": 0.5,
    }.items():
        rows.append({"split": label, "model": "Always predict delay", "metric": k, "value": v})
    return pd.DataFrame(rows)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    raw_path = ROOT / "data" / "raw" / "ttc-bus-delay-data-2024.csv"

    con = build_database(raw_path)
    sql_results = run_metrics_sql(con)
    d = model_frame(con)
    print(f"Rows: {len(d)}  Delay share: {d['delay'].mean():.4f}")

    summary, top_routes = delay_minutes_summary(d)
    sql_window = sql_results["delay_minutes_window"].iloc[0]
    if not (
        np.isclose(sql_window["total_delay_minutes"], summary.total_delay_minutes[0])
        and np.isclose(sql_window["window_delay_minutes"], summary.window_delay_minutes[0])
    ):
        raise ValueError("SQL and pandas delay-minute totals disagree")
    summary.to_csv(OUT / "delay_minutes_summary.csv", index=False)
    top_routes.to_csv(OUT / "delay_minutes_top_routes.csv", index=False)
    delay_minutes_sensitivity(d).to_csv(OUT / "delay_minutes_sensitivity.csv", index=False)
    print(summary.to_string(index=False))

    hourly, by_incident = eda_tables(d)
    hourly.to_csv(OUT / "delay_share_by_hour.csv", index=False)
    by_incident.to_csv(OUT / "incidents_by_type.csv", index=False)

    X = pd.get_dummies(d[FEATURES], columns=CATEGORICAL, dtype=float)
    y = d["delay"].astype(int)

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=SEED, stratify=y
    )
    models = fit_models(X_train, y_train)
    random_split = evaluate(models, X_test, y_test, "Random 80/20")
    headline = random_split[random_split.model != "Always predict delay"].copy()
    headline["model"] = headline["model"] + " (Python)"
    headline[["model", "metric", "value"]].to_csv(OUT / "model_metrics_python.csv", index=False)
    print(headline[["model", "metric", "value"]].to_string(index=False))

    # Train on January to August, test on September and October.
    train_mask = d["month"] <= 8
    temporal = evaluate(
        fit_models(X[train_mask], y[train_mask]), X[~train_mask], y[~train_mask],
        "Temporal: train Jan-Aug, test Sep-Oct",
    )
    pd.concat([random_split, temporal]).to_csv(
        OUT / "model_baseline_and_temporal.csv", index=False
    )

    logit = models["Logistic regression"]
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
