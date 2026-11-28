-- TTC bus delay: cleaning and feature engineering in SQL.
-- Input table:  incidents_raw (the portal columns, loaded by python/analysis.py
--               from data/raw/ttc-bus-delay-data-2024.csv).
-- Output table: incidents (one row per logged incident, model-ready columns).
-- Dialect: SQLite. Same rules as scripts/02-clean_data.R, plus the derived
-- time features used by the models and the delay-minutes analysis.

DROP TABLE IF EXISTS incidents;

CREATE TABLE incidents AS
WITH typed AS (
    SELECT
        rowid                                        AS row_id,
        Date,
        CAST(Route AS TEXT)                          AS Route,
        Time,
        Day,
        Incident,
        Direction,
        Vehicle,
        CAST("Min Delay" AS REAL)                    AS min_delay,
        CAST(substr(Time, 1, 2) AS INTEGER)          AS hour
    FROM incidents_raw
    -- Study window: the 2024 release as it stood for January to October.
    WHERE Date >= '2024-01-01' AND Date < '2024-11-01'
)
SELECT
    row_id,
    Date,
    Route,
    Time,
    Day,
    Incident,
    -- Keep valid compass directions only; anything else becomes NULL and is
    -- imputed at modelling time, as in scripts/05-model_data.R.
    CASE WHEN Direction IN ('N', 'S', 'E', 'W') THEN Direction END AS Direction,
    Vehicle,
    -- Target: did the incident delay service at all?
    CASE WHEN min_delay > 0 THEN 1 ELSE 0 END    AS delay,
    -- Delay length is kept for the delay-minutes analysis only. It is never a
    -- model feature: it defines the target.
    min_delay,
    hour,
    CASE WHEN Day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday')
         THEN 1 ELSE 0 END                       AS is_weekday,
    CASE WHEN Day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday')
          AND hour IN (7, 8, 9)
         THEN 1 ELSE 0 END                       AS weekday_am_peak,
    CAST(strftime('%m', Date) AS INTEGER)        AS month,
    -- How many incidents the route logged in the window: lets reports
    -- separate busy routes from routes with a handful of records.
    COUNT(*) OVER (PARTITION BY Route)           AS route_incidents
FROM typed
-- Keep the source order (the window function would otherwise regroup rows
-- by route), so the seeded train/test split matches the R pipeline's input.
ORDER BY row_id;
