# Data

[TTC Bus Delay Data](https://open.toronto.ca/dataset/ttc-bus-delay-data/), City of Toronto Open Data, incidents from 1 January to 31 October 2024. The data files are not in git; run the download scripts to get them.

- `raw/`: written by `python/download.py` or `scripts/01-download_data.R`
- `processed/`: written by `scripts/02-clean_data.R`

| Column | Description |
|---|---|
| Date, Time, Day | When the incident was logged |
| Route | Bus route (missing for 500 incidents) |
| Location | Free text, not used in the models |
| Incident | Incident type |
| Min Delay | Delay in minutes |
| Min Gap | Gap between buses in minutes |
| Direction | N, S, E or W; other values are treated as missing |
| Vehicle | Bus number |
| delay | Added in cleaning: 1 if `Min Delay` is above 0, otherwise 0 |

`Min Delay` and `Min Gap` are not used in the models because `delay` is defined from the delay length.
