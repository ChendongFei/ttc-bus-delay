-- TTC bus delay: core metrics in SQL.
-- Table: incidents (the cleaned analysis dataset; see data/README.md).
-- Columns: Date, Route, Time, Day, Incident, Direction, Vehicle, delay
-- These queries reproduce the headline numbers reported from the R and
-- Python pipelines. Dialect: standard SQL, verified against SQLite.

-- 1. Overview -------------------------------------------------------------
SELECT
    COUNT(*)                                   AS incidents,
    SUM(delay)                                 AS incidents_with_delay,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share,
    MIN(Date)                                  AS first_date,
    MAX(Date)                                  AS last_date
FROM incidents;

-- 2. Delay share by hour of day -------------------------------------------
-- Delay share climbs steeply after 05:00 and peaks in the 06:00 to 09:00
-- morning rush window.
SELECT
    CAST(substr(Time, 1, 2) AS INTEGER)        AS hour_of_day,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- 3. Incidents by type ------------------------------------------------------
SELECT
    Incident,
    COUNT(*)                                   AS incidents,
    ROUND(COUNT(*) * 1.0 / (SELECT COUNT(*) FROM incidents), 4) AS share,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Incident
ORDER BY incidents DESC;

-- 4. Delay share by day of week ---------------------------------------------
SELECT
    Day,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Day
ORDER BY CASE Day
    WHEN 'Monday' THEN 1 WHEN 'Tuesday' THEN 2 WHEN 'Wednesday' THEN 3
    WHEN 'Thursday' THEN 4 WHEN 'Friday' THEN 5 WHEN 'Saturday' THEN 6
    WHEN 'Sunday' THEN 7 END;

-- 5. Highest-delay routes (at least 200 logged incidents) ---------------------
SELECT
    Route,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Route
HAVING COUNT(*) >= 200
ORDER BY delay_share DESC
LIMIT 15;

-- 6. Delay share by direction -------------------------------------------------
SELECT
    Direction,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Direction
ORDER BY incidents DESC;

-- 7. Where the delay minutes sit ------------------------------------------------
-- The cleaned table models delay as yes or no, so delay length needs the raw
-- records. Table: incidents_raw (the portal columns, including "Min Delay").
-- Weekday incidents in the 7, 8 and 9 o'clock hours account for 15.6% of all
-- delay minutes in 2024 (165,606 of 1,064,488 minutes).
SELECT
    SUM("Min Delay")                           AS total_delay_minutes,
    SUM(CASE WHEN Day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday')
              AND CAST(substr(Time, 1, 2) AS INTEGER) IN (7, 8, 9)
             THEN "Min Delay" ELSE 0 END)      AS window_delay_minutes,
    ROUND(SUM(CASE WHEN Day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday')
              AND CAST(substr(Time, 1, 2) AS INTEGER) IN (7, 8, 9)
             THEN "Min Delay" ELSE 0 END) * 1.0 / SUM("Min Delay"), 4)
                                               AS window_share_of_total
FROM incidents_raw;

-- Top routes inside that weekday morning window, by delay minutes.
SELECT
    Route,
    SUM("Min Delay")                           AS delay_minutes
FROM incidents_raw
WHERE Day IN ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday')
  AND CAST(substr(Time, 1, 2) AS INTEGER) IN (7, 8, 9)
GROUP BY Route
ORDER BY delay_minutes DESC
LIMIT 10;
