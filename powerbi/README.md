# Power BI dashboard

A two-page Power BI dashboard of the 50,039 TTC bus incidents from January to
October 2024. It shows delay patterns by hour, route and incident type.

It comes in two formats with the same content:

- `ttc-bus-delay.pbix`: open in Power BI Desktop (free from Microsoft). The
  data is already loaded, so no refresh is needed.
- `ttc-bus-delay.pbip`: the same report saved as a Power BI Project, as
  readable text files (`ttc-bus-delay.SemanticModel/model.bim` holds the
  model and its DAX; `ttc-bus-delay.Report/definition/` holds the pages and
  visuals). Opening it in Desktop and choosing Refresh loads the data from
  `data/analysis_data.csv` on GitHub (anonymous access).

## Page 1: Overview

![Overview page](screenshots/overview.png)

- **Cards**: 50,039 logged incidents, 88.6% of them delayed service, 259
  routes.
- **Slicers** (dropdowns): incident type, direction, month. They filter every
  visual on the page.
- **Delay share by hour of day**: the share falls to 64.5% at 04:00,
  climbs steeply after 05:00 and peaks at 94.2% in the 7 o'clock hour.
- **By day of week**: incidents and delay share, Monday to Sunday.
  Weekdays sit at 88 to 89%; Sunday is lowest at 86.6%.
- **Incidents by type**: Mechanical is the largest type by a wide margin
  (16,642 incidents, a third of the total).

## Page 2: Routes and incident types

![Routes and incident types page](screenshots/routes.png)

- **Delay share by route**: the 79 routes with at least 200 incidents,
  lowest first, so the routes that differ most are at the top. Route 600
  (28.9%) and routes 300 and 320 (55 to 58%) are far below the rest; most
  routes are between 85% and 98%.
- **Incidents by type, delayed vs not**: each bar splits into delayed (blue)
  and not delayed (grey). Almost every Mechanical incident delays service,
  while most "General Delay" entries do not.
- **Routes by incident count**: route, incidents and delay share, busiest
  route first.

## Files

| File | Purpose |
|---|---|
| `ttc-bus-delay.pbix` | The dashboard, with data |
| `ttc-bus-delay.pbip`, `ttc-bus-delay.Report/`, `ttc-bus-delay.SemanticModel/` | The same dashboard as a Power BI Project (text files) |
| `screenshots/` | The two pages as PNGs |
| `data/analysis_data.csv` | The cleaned analysis dataset (50,039 rows), the same data the R and Python pipelines model |
| `measures.dax` | The DAX measures and calculated columns used in the model |

The headline figures match the SQL queries in `../sql/metrics.sql` (88.6%
delay share, 94.2% peak at 07:00, 16,642 Mechanical incidents).

## Appendix: building the dashboard from the CSV

The steps below rebuild the same dashboard by hand, for reference.

1. Open Power BI Desktop. Get Data, Text/CSV, and select
   `powerbi/data/analysis_data.csv`. Load it and rename the table to
   **TTC Incidents**.
2. Check types: `Date` as Date, `delay` as Whole Number, everything else as
   Text. `Time` stays Text; the hour comes from a calculated column. In
   Power Query, replace the value `NA` with `Missing` in `Route` and
   `Direction` (500 incidents have no route, 7,808 no direction).
3. Modeling, New column: add `Hour`, `Day Sort`, `Month`, `Month Number`
   and `Delay Status` from `measures.dax`. Sort `Day` by `Day Sort` and
   `Month` by `Month Number`.
4. Modeling, New measure: add the measures from `measures.dax`.
5. Build the two pages described above:
   - Overview: three cards (Incident Count, Delay Share, Distinct Routes),
     dropdown slicers on Incident, Direction and Month, a line chart of
     Delay Share by Hour, a matrix of Day with Incident Count and Delay
     Share, and a bar chart of Incident Count by Incident sorted descending.
   - Routes and incident types: a bar chart of
     `Delay Share (routes with 200+ incidents)` by Route sorted ascending, a
     stacked bar of Incident Count by Incident with Delay Status as the
     legend, and a table of Route, Incident Count and Delay Share sorted by
     Incident Count.
6. Save as `powerbi/ttc-bus-delay.pbix`.
