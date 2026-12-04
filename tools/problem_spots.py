#!/usr/bin/env python3
"""Rank the turns where you most often fall off the recorded run's timing.

Reads the trainer's run logs (pactrainer/runs/*.txt).  For every attempt (a log is
split into attempts at each rewind or replay), it finds the first frame your timing
reached SLIP frames off the recording, and credits that to the last turn of the
route at or before it.  Deaths are listed by where they happened.

    python3 tools/problem_spots.py [runs dir] [--level N]
"""
import glob
import os
import re
import sys
from collections import defaultdict

SLIP = 2  # frames off the recording that counts as falling off the pattern
HERE = os.path.dirname(os.path.abspath(__file__))
PLUGIN = os.path.join(HERE, "..", "pactrainer")


def wrap(d):
    return d - 256 if d > 128 else d + 256 if d < -128 else d


def direction(dx, dy):
    if dx:
        return "LEFT" if dx > 0 else "RIGHT"  # x grows to the left on screen
    return "DOWN" if dy > 0 else "UP"


def turns_of(pattern_file):
    """[(elapsed frame to press, direction, x, y)] for the recorded run."""
    points = [l.strip() for l in open(pattern_file) if re.fullmatch(r"\d{6}", l.strip())]
    points = [(int(p[3:]), int(p[:3])) for p in points]
    first = next((i for i in range(1, len(points)) if points[i] != points[0]), None)
    if first is None:
        return []
    turns, held, axis = [], None, None
    for i in range(first, len(points)):
        dx, dy = wrap(points[i][0] - points[i - 1][0]), points[i][1] - points[i - 1][1]
        if dx and dy:
            want = direction(0, dy) if axis == "x" else direction(dx, 0)
        elif dx or dy:
            want, axis = direction(dx, dy), ("x" if dx else "y")
        else:
            continue
        if want != held:
            if held:
                turns.append((i - 1 - first, want, points[i][0], points[i][1]))
            held = want
    return turns


def where(x, y):
    across = "left" if x > 150 else "right" if x < 106 else "middle"
    down = "top" if y < 90 else "bottom" if y > 170 else "middle"
    return "centre" if across == down == "middle" else f"{down} {across}".replace("middle ", "").replace(" middle", "")


def attempts(log_file):
    """(header dict, [frame rows]) for each stretch between state loads."""
    header, rows, out = {}, [], []
    for line in open(log_file):
        if line.startswith("# state loaded"):
            out.append(rows)
            rows = []
        elif line.startswith("# level ") and "dat" in line:
            m = re.search(r"\((\d+_\d+\.dat)\)", line)
            header["pattern"] = m and m.group(1)
            header["folder"] = line.split(",")[1].split()[0]
        elif line.startswith("# died"):
            rows.append("DIED")
        elif not line.startswith("#"):
            f = line.split()
            if len(f) >= 17 and f[1] != "-" and f[3] == "3":
                rows.append((int(f[1]), int(f[2]), int(f[5]), int(f[6]), f[16]))
    out.append(rows)
    return header, [r for r in out if r]


def main():
    args = sys.argv[1:]
    only = None
    if "--level" in args:
        i = args.index("--level")
        only = int(args[i + 1])
        del args[i:i + 2]
    runs = args[0] if args else os.path.join(PLUGIN, "runs")
    slips = defaultdict(list)    # (level, turn number) -> [timing at the slip]
    deaths = defaultdict(int)    # (level, region) -> count
    turn_info, attempts_seen = {}, defaultdict(int)
    for log_file in sorted(glob.glob(os.path.join(runs, "*.txt"))):
        if os.path.basename(log_file) == "index.txt":
            continue
        header, stretches = attempts(log_file)
        if not header.get("pattern"):
            continue
        path = os.path.join(PLUGIN, "patterns", header["folder"], header["pattern"])
        turns = turns_of(path) if os.path.exists(path) else []
        for rows in stretches:
            frames = [r for r in rows if r != "DIED"]
            if not frames or (only and frames[0][1] != only):
                continue
            level = frames[0][1]
            attempts_seen[level] += 1
            for r in frames:
                if r[4] != "-" and abs(int(r[4])) >= SLIP:
                    before = [k for k, t in enumerate(turns) if t[0] <= r[0]]
                    if before:
                        k = before[-1]
                        slips[(level, k + 1)].append(int(r[4]))
                        turn_info[(level, k + 1)] = turns[k]
                    break
            if "DIED" in rows:
                last = frames[-1]
                deaths[(level, where(last[2], last[3]))] += 1
    if not attempts_seen:
        print("No attempts found in", runs)
        return
    print(f"{sum(attempts_seen.values())} attempts: " +
          ", ".join(f"level {l} x{n}" for l, n in sorted(attempts_seen.items())))
    print(f"\nWhere your timing first slipped {SLIP}+ frames (most often first):")
    for (level, k), hits in sorted(slips.items(), key=lambda kv: -len(kv[1]))[:12]:
        at, d, x, y = turn_info[(level, k)]
        late = sum(1 for h in hits if h > 0)
        print(f"  level {level:2d}  turn {k:2d}: {d:5s} at frame ~{at:4d}, {where(x, y):12s} (x={x}, y={y})"
              f"  {len(hits)} of {attempts_seen[level]} attempts  ({late} late, {len(hits) - late} early)")
    if deaths:
        print("\nDeaths:")
        for (level, region), n in sorted(deaths.items(), key=lambda kv: -kv[1]):
            print(f"  level {level:2d}  {region}: {n}")


if __name__ == "__main__":
    main()
