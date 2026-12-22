#!/usr/bin/env python3
"""Join instruction samples with the windows scenes.luau printed to the Studio log.

usage: report.py PID SAMPLES.jsonl STUDIO.log TAG [--csv]

Prints instructions per frame, in millions, for the main thread and for all threads.
The main thread is the one whose id equals PID.
"""
import bisect, json, re, statistics, sys


def main():
    if len(sys.argv) < 5:
        sys.exit(__doc__)
    pid, samples, log, tag = sys.argv[1:5]
    rows = [json.loads(line) for line in open(samples)]
    times = [r[0] for r in rows]

    def at(ms, main_only):
        i = min(max(bisect.bisect(times, ms), 1), len(times) - 1)
        a, b = rows[i - 1], rows[i]
        k = min(max((ms - a[0]) / (b[0] - a[0]), 0), 1)
        total = (lambda d: d.get(pid, 0)) if main_only else (lambda d: sum(d.values()))
        return total(a[1]) * (1 - k) + total(b[1]) * k

    scenes = {}
    for line in open(log, errors="ignore"):
        m = re.search(r'ABROW,([^\s"]+)', line)
        p = m.group(1).split(",") if m else []
        if len(p) < 5 or p[0] != tag:
            continue
        start, stop, frames = int(p[2]), int(p[3]), int(p[4])
        if start < times[0] or stop > times[-1] + 200 or frames < 3:
            continue
        # keyed by start time: Studio may write a line to its log twice
        scenes.setdefault(p[1], {})[start] = [(at(stop, m) - at(start, m)) / frames / 1e6 for m in (True, False)]

    csv = "--csv" in sys.argv
    if csv:
        print("version,scene,window,main_thread,all_threads")
    for name, windows in sorted(scenes.items()):
        if csv:
            for i, (main_thread, all_threads) in enumerate(windows.values(), 1):
                print(f"{tag},{name},{i},{main_thread:.2f},{all_threads:.2f}")
        else:
            main_thread, all_threads = (statistics.median(w[i] for w in windows.values()) for i in (0, 1))
            print(f"{name:16s} windows {len(windows)}  main {main_thread:6.1f}  all {all_threads:6.1f}")


main()
