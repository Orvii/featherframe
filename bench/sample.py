#!/usr/bin/env python3
"""Sample retired user-mode CPU instructions of every thread of a process (Linux x86-64, perf_event_open).

usage: sample.py PID SECONDS OUT.jsonl

Instructions are used instead of milliseconds because they barely change with whatever else the computer is doing.
Needs kernel.perf_event_paranoid <= 2 and a process owned by you.
"""
import ctypes, json, os, struct, sys, time

SYS_PERF_EVENT_OPEN = 298
EXCLUDE_KERNEL_AND_HV = (1 << 5) | (1 << 6)
libc = ctypes.CDLL(None, use_errno=True)


def open_counter(tid):
    attr = bytearray(128)
    struct.pack_into("IIQ", attr, 0, 0, 128, 1)  # PERF_TYPE_HARDWARE, size, PERF_COUNT_HW_INSTRUCTIONS
    struct.pack_into("Q", attr, 40, EXCLUDE_KERNEL_AND_HV)
    return libc.syscall(SYS_PERF_EVENT_OPEN, (ctypes.c_char * 128).from_buffer(attr), tid, -1, -1, 0)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    pid, seconds, path = int(sys.argv[1]), float(sys.argv[2]), sys.argv[3]
    counters = {}

    def scan():
        for tid in os.listdir(f"/proc/{pid}/task"):
            if tid not in counters:
                counters[tid] = open_counter(int(tid))
                if counters[tid] < 0 and tid == str(pid):
                    sys.exit("cannot open the counter: " + os.strerror(ctypes.get_errno()))

    scan()
    end, ticks = time.time() + seconds, 0
    with open(path, "w") as out:
        while time.time() < end:
            ticks += 1
            if ticks % 10 == 0:
                scan()
            row = {}
            for tid, fd in counters.items():
                if fd >= 0:
                    try:
                        row[tid] = struct.unpack("Q", os.read(fd, 8))[0]
                    except OSError:
                        pass
            out.write(json.dumps([time.time() * 1000, row]) + "\n")
            time.sleep(0.1)


main()
