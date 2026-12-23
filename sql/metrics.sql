-- Summary queries on the incidents table built by clean.sql (SQLite).
-- python/analysis.py runs them in order and saves each result to
-- python/outputs/sql/.

-- 1. Overview
SELECT
    COUNT(*)                                   AS incidents,
    SUM(delay)                                 AS incidents_with_delay,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share,
    MIN(Date)                                  AS first_date,
    MAX(Date)                                  AS last_date
FROM incidents;

-- 2. Delay share by hour of day
SELECT
    hour                                       AS hour_of_day,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY hour
ORDER BY hour;

-- 3. Incidents by type
SELECT
    Incident,
    COUNT(*)                                   AS incidents,
    ROUND(COUNT(*) * 1.0 / (SELECT COUNT(*) FROM incidents), 4) AS share,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Incident
ORDER BY incidents DESC;

-- 4. Delay share by day of week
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

-- 5. Routes with the highest delay share (at least 200 incidents)
SELECT
    Route,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
WHERE route_incidents >= 200
GROUP BY Route
ORDER BY delay_share DESC
LIMIT 15;

-- 6. Delay share by direction
SELECT
    Direction,
    COUNT(*)                                   AS incidents,
    ROUND(AVG(delay * 1.0), 4)                 AS delay_share
FROM incidents
GROUP BY Direction
ORDER BY incidents DESC;

-- 7. Share of delay minutes in the weekday morning peak (07:00 to 09:59)
SELECT
    CAST(SUM(min_delay) AS INTEGER)                    AS total_delay_minutes,
    CAST(SUM(min_delay * weekday_am_peak) AS INTEGER)  AS window_delay_minutes,
    ROUND(SUM(min_delay * weekday_am_peak) / SUM(min_delay), 4)
                                                       AS window_share_of_total
FROM incidents;

-- 8. Top routes in the morning peak, by delay minutes
SELECT
    Route,
    CAST(SUM(min_delay) AS INTEGER)            AS delay_minutes
FROM incidents
WHERE weekday_am_peak = 1
GROUP BY Route
ORDER BY delay_minutes DESC
LIMIT 10;

-- 9. What kind of incident the morning-peak minutes come from
SELECT
    Incident,
    COUNT(*)                                   AS incidents,
    CAST(SUM(min_delay) AS INTEGER)            AS delay_minutes,
    ROUND(SUM(min_delay) / SUM(SUM(min_delay)) OVER (), 4) AS share_of_minutes
FROM incidents
WHERE weekday_am_peak = 1
GROUP BY Incident
ORDER BY delay_minutes DESC;

-- 10. Why routes 935, 35 and 41 lead: incidents of 300+ minutes logged
--     between 28 February and 15 April 2024
WITH peak AS (
    SELECT
        Route,
        min_delay,
        CASE WHEN min_delay >= 300
              AND Date BETWEEN '2024-02-28' AND '2024-04-15'
             THEN 1 ELSE 0 END                 AS long_spring
    FROM incidents
    WHERE weekday_am_peak = 1 AND Route IN ('935', '35', '41')
)
SELECT
    Route,
    CAST(SUM(min_delay) AS INTEGER)               AS delay_minutes,
    SUM(long_spring)                              AS long_spring_incidents,
    CAST(SUM(min_delay * long_spring) AS INTEGER) AS long_spring_minutes,
    ROUND(SUM(min_delay * long_spring) / SUM(min_delay), 4) AS long_spring_share
FROM peak
GROUP BY Route
ORDER BY delay_minutes DESC;
