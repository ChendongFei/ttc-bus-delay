"""Download the 2024 TTC bus delay release and pin the study window.

The City of Toronto replaced the January to October 2024 file with a
full-year file in January 2025, so downloading "the 2024 data" no longer
gives the dataset this project analysed. This script downloads the current
2024 workbook, keeps 1 January to 31 October 2024, and checks a fingerprint
of that subset (row count, delayed incidents, total delay minutes) before
writing data/raw/ttc-bus-delay-data-2024.csv. If the portal ever edits those
records, it stops instead of letting different data into the analysis.

Run from the repository root:
    python python/download.py
"""

import io
from pathlib import Path
from urllib.request import urlopen

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
URL = (
    "https://ckan0.cf.opendata.inter.prod-toronto.ca/dataset/"
    "e271cdae-8788-4980-96ce-6a5c95bc6618/resource/"
    "7823b829-9952-4e4c-ac8f-0fe2ef53901c/download/ttc-bus-delay-data-2024.xlsx"
)
START, END = "2024-01-01", "2024-11-01"  # end is exclusive
EXPECTED = {"rows": 50039, "delayed_incidents": 44338, "total_delay_minutes": 1064488}


def fingerprint(d):
    minutes = pd.to_numeric(d["Min Delay"], errors="coerce")
    return {
        "rows": len(d),
        "delayed_incidents": int((minutes > 0).sum()),
        "total_delay_minutes": int(minutes.sum()),
    }


def main():
    raw_dir = ROOT / "data" / "raw"
    raw_dir.mkdir(parents=True, exist_ok=True)
    with urlopen(URL, timeout=120) as response:
        content = response.read()
    (raw_dir / "ttc-bus-delay-data-2024.xlsx").write_bytes(content)

    d = pd.read_excel(io.BytesIO(content), sheet_name=0, dtype={"Route": str})
    d["Date"] = pd.to_datetime(d["Date"])
    d = d[(d["Date"] >= START) & (d["Date"] < END)].copy()
    d["Date"] = d["Date"].dt.strftime("%Y-%m-%d")
    # Excel stores times as time objects; write them as HH:MM like the R export.
    d["Time"] = d["Time"].astype(str).str.slice(0, 5)

    found = fingerprint(d)
    if found != EXPECTED:
        raise ValueError(f"Study window changed at the source: {found} != {EXPECTED}")
    d.to_csv(raw_dir / "ttc-bus-delay-data-2024.csv", index=False)
    print(f"Wrote {len(d)} incidents, {START} to 2024-10-31; fingerprint verified.")


if __name__ == "__main__":
    main()
