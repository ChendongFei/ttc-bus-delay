# Power BI dashboard

A Power BI dashboard package for the TTC bus delay analysis. The data and
measures are ready in this folder; the `.pbix` file itself is assembled in
Power BI Desktop (free from Microsoft), which takes about ten minutes
following the steps below.

## Files

| File | Purpose |
|---|---|
| `data/analysis_data.csv` | The cleaned analysis dataset (50,039 rows), the same data the R and Python pipelines model |
| `measures.dax` | DAX measures and the two calculated columns to add after import |

## Build steps

1. Open Power BI Desktop. Get Data, Text/CSV, and select
   `powerbi/data/analysis_data.csv`. Load it and rename the table to
   **TTC Incidents**.
2. Check types: `Date` as Date, `delay` as Whole Number, everything else as
   Text. `Time` stays Text; the hour comes from a calculated column.
3. Modeling, New column: add `Hour` and `Day Sort` from `measures.dax`.
   Select the `Day` column and set Sort by column to `Day Sort`.
4. Modeling, New measure: add the six measures from `measures.dax`.
5. Build the two pages below, then save the file as
   `powerbi/ttc-bus-delay.pbix`.

## Page 1: Overview

- **Cards**: Incident Count, Delay Share (as a percentage), Distinct Routes.
- **Line chart**: Delay Share by Hour. The line climbs from about 0.64 at
  04:00 to a 0.94 peak at 07:00 and stays high through the morning.
- **Bar chart**: Incident Count by Incident type, sorted descending.
  Mechanical is the tallest bar by a wide margin.
- **Matrix**: rows Day, values Incident Count and Delay Share.
- **Slicers**: Incident, Direction, and month of Date.

## Page 2: Routes and incident types

- **Bar chart**: Delay Share by Route, with a visual level filter of
  Incident Count of at least 200 so one-off routes do not dominate.
- **Stacked bar**: Incident Count by Incident type, split by delay
  (0/1) so the delayed portion of each bar is visible.
- **Table**: Route, Incident Count, Delay Share, sorted by Delay Share
  descending.

## What the dashboard shows

The same story as the rest of the repository: delays concentrate in the
morning peak, mechanical problems are the single largest incident category,
and a small set of routes run delay shares above 0.96. Every number in the
dashboard traces back to `data/analysis_data.csv`, and the headline figures
match the SQL queries in `../sql/metrics.sql`.
