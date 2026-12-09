"""Run Flutter on Windows with one job, bounded workers and RAM monitoring."""

import argparse
import ctypes as c
from ctypes import wintypes as w
import os
from pathlib import Path
import subprocess
import sys
import time


class MemoryStatus(c.Structure):
    _fields_ = [
        ("length", w.DWORD),
        ("load", w.DWORD),
        ("total", c.c_uint64),
        ("available", c.c_uint64),
        ("commit_limit", c.c_uint64),
        ("commit_available", c.c_uint64),
        ("virtual_total", c.c_uint64),
        ("virtual_available", c.c_uint64),
        ("virtual_available_extended", c.c_uint64),
    ]


class BasicLimits(c.Structure):
    _fields_ = [
        ("process_time", c.c_int64),
        ("job_time", c.c_int64),
        ("flags", w.DWORD),
        ("min_working_set", c.c_size_t),
        ("max_working_set", c.c_size_t),
        ("active_process_limit", w.DWORD),
        ("affinity", c.c_size_t),
        ("priority", w.DWORD),
        ("scheduling", w.DWORD),
    ]


class JobLimits(c.Structure):
    _fields_ = [
        ("basic", BasicLimits),
        ("io_counters", c.c_uint64 * 6),
        ("process_memory", c.c_size_t),
        ("job_memory", c.c_size_t),
        ("peak_process_memory", c.c_size_t),
        ("peak_job_memory", c.c_size_t),
    ]


def windows_api():
    api = c.WinDLL("kernel32", use_last_error=True)
    declarations = {
        "GlobalMemoryStatusEx": (w.BOOL, [c.POINTER(MemoryStatus)]),
        "CreateMutexW": (w.HANDLE, [c.c_void_p, w.BOOL, w.LPCWSTR]),
        "CreateJobObjectW": (w.HANDLE, [c.c_void_p, w.LPCWSTR]),
        "SetInformationJobObject": (
            w.BOOL, [w.HANDLE, c.c_int, c.c_void_p, w.DWORD]
        ),
        "AssignProcessToJobObject": (w.BOOL, [w.HANDLE, w.HANDLE]),
        "CloseHandle": (w.BOOL, [w.HANDLE]),
    }
    for name, (result, arguments) in declarations.items():
        function = getattr(api, name)
        function.restype = result
        function.argtypes = arguments
    return api


def checked(result):
    if not result:
        raise c.WinError(c.get_last_error())
    return result


def memory(api):
    status = MemoryStatus(length=c.sizeof(MemoryStatus))
    checked(api.GlobalMemoryStatusEx(c.byref(status)))
    return status


def run(api, command, limit):
    baseline = memory(api)
    stop_at = limit - 2
    usage = (1 - baseline.available / baseline.total) * 100
    if usage >= stop_at:
        print(f"RAM {usage:.1f}%. Flutter non avviato (arresto preventivo {stop_at}%).",
              file=sys.stderr)
        return 95

    job = checked(api.CreateJobObjectW(None, None))
    process = None
    peak = usage
    try:
        limits = JobLimits()
        # JOB_OBJECT_LIMIT_JOB_MEMORY | JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE.
        limits.basic.flags = 0x0200 | 0x2000
        limits.job_memory = int(baseline.total * stop_at / 100) - (
            baseline.total - baseline.available
        )
        checked(api.SetInformationJobObject(job, 9, c.byref(limits), c.sizeof(limits)))
        environment = os.environ.copy()
        environment["GRADLE_OPTS"] = (
            environment.get("GRADLE_OPTS", "") +
            " -Dorg.gradle.daemon=false -Dorg.gradle.workers.max=2"
        )
        # The child waits for the job assignment before it can start Flutter.
        bootstrap = (
            "import subprocess,sys;"
            "sys.exit(subprocess.call(sys.argv[1:]) if sys.stdin.buffer.read(1) else 95)"
        )
        process = subprocess.Popen(
            [sys.executable, "-c", bootstrap, *command],
            stdin=subprocess.PIPE, env=environment,
        )
        checked(api.AssignProcessToJobObject(job, int(process._handle)))
        process.stdin.write(b"1")
        process.stdin.close()
        while process.poll() is None:
            status = memory(api)
            usage = (1 - status.available / status.total) * 100
            peak = max(peak, usage)
            if usage >= stop_at:
                print(f"RAM {usage:.1f}%. Arresto del job Flutter.", file=sys.stderr)
                return 95
            time.sleep(0.1)
        return process.returncode
    finally:
        # Closing the job terminates its surviving children on every exit path.
        api.CloseHandle(job)
        if process is not None:
            if not process.stdin.closed:
                process.stdin.close()
            process.wait()
        print(f"RAM host campionata: iniziale {100 * (1 - baseline.available / baseline.total):.1f}%"
              f", picco {peak:.1f}%. Soglia preventiva {stop_at}% su limite {limit}%.",
              flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--limit", type=int, default=95, choices=range(5, 96),
                        metavar="5–95")
    parser.add_argument("flutter", type=Path)
    parser.add_argument("action", choices=["test", "analyze", "build"])
    parser.add_argument("args", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("Il limite usa i job di Windows.")
    if not args.flutter.is_file():
        parser.error("Specificare il percorso di flutter.bat.")
    if args.action == "test" and any(
        option.startswith(("--concurrency", "-j")) for option in args.args
    ):
        parser.error("La concorrenza è gestita dal limite RAM.")
    workers = ["--concurrency=2"] if args.action == "test" else []
    api = windows_api()
    c.set_last_error(0)
    mutex = checked(api.CreateMutexW(None, False, r"Local\ActaFlutterGuard"))
    busy = c.get_last_error() == 183
    try:
        if busy:
            print("Un altro job Flutter è già in esecuzione.", file=sys.stderr)
            return 95
        return run(api, [str(args.flutter.resolve()), args.action, *workers, *args.args],
                   args.limit)
    finally:
        api.CloseHandle(mutex)


if __name__ == "__main__":
    sys.exit(main())
