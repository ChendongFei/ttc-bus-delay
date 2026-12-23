-- Cleaning and feature engineering for the TTC bus delay data (SQLite).
-- In:  incidents_raw, the portal columns loaded by python/analysis.py
-- Out: incidents, one row per logged incident
-- Same cleaning rules as scripts/02-clean_data.R.

DROP TABLE IF EXISTS incidents;

CREATE TABLE incidents AS
WITH typed AS (
    SELECT
        rowid                                AS row_id,
        Date,
        CAST(Route AS TEXT)                  AS Route,
        Time,
        Day,
        Incident,
        Direction,
        Vehicle,
        CAST("Min Delay" AS REAL)            AS min_delay,
        CAST(substr(Time, 1, 2) AS INTEGER)  AS hour
    FROM incidents_raw
    WHERE Date >= '2024-01-01' AND Date < '2024-11-01'
)
SELECT
    row_id,
    Date,
    Route,
    Time,
    Day,
    Incident,
    -- anything that is not a compass direction becomes NULL
    CASE WHEN Direction IN ('N', 'S', 'E', 'W') THEN Direction END AS Direction,
    Vehicle,
    CASE WHEN min_delay > 0 THEN 1 ELSE 0 END  AS delay,
    min_delay,  -- not a model feature, since it defines delay
    hour,
    CASE WHEN Day NOT IN ('Saturday', 'Sunday') AND hour IN (7, 8, 9)
         THEN 1 ELSE 0 END                     AS weekday_am_peak,
    CAST(strftime('%m', Date) AS INTEGER)      AS month,
    COUNT(*) OVER (PARTITION BY Route)         AS route_incidents
FROM typed
-- keep the source order so the seeded train/test split does not change
ORDER BY row_id;
