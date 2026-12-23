# Power BI dashboard

Two pages on the 50,039 incidents from January to October 2024.

- `ttc-bus-delay.pbix`: open this one in Power BI Desktop, the data is included.
- `ttc-bus-delay.pbip`: the same report as text files. Refresh loads `data/analysis_data.csv` from GitHub.
- `measures.dax`: the measures and calculated columns.

## Overview

![Overview page](screenshots/overview.png)

Delay share by hour and by day, incidents by type, and filters for incident type, direction and month. The delay share is lowest at 4 AM (64.5%) and highest at 7 AM (94.2%).

## Routes and incident types

![Routes and incident types page](screenshots/routes.png)

Delay share for the 79 routes with at least 200 incidents, lowest first. Route 600 is the lowest at 28.9%, followed by routes 300 and 320.

The dashboard shows how often incidents cause a delay. The delay minutes are in `../python/outputs/`.
