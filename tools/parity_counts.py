#!/usr/bin/env python3
"""Count the rows of PARITY.md by status and print the parity figure and the counts line.

Usage: python3 tools/parity_counts.py [PARITY.md]
"""
import re
import sys
from collections import Counter

STATUSES = ["Same", "Differs", "Missing", "Untested", "Engine-blocked"]
path = sys.argv[1] if len(sys.argv) > 1 else "PARITY.md"
rows = [ln for ln in open(path, encoding="utf-8").read().split("\n") if ln.startswith("| ")]
rows = [r for r in rows if not r.startswith("| Area |") and not r.startswith("|---")]
count = Counter()
for r in rows:
    parts = r[2:-2].split(" | ", 3)
    if parts[2] not in STATUSES:
        sys.exit(f"bad status {parts[2]!r} in: {r[:100]}")
    count[parts[2]] += 1
total = sum(count.values())
same = count["Same"]
print(f"Parity: {round(100 * same / total)}% ({same} of {total} rows are Same)")
print(" · ".join(f"{s} {count[s]}" for s in STATUSES))
