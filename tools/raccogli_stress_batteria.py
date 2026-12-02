"""Recupera via ADB i report dello stress test batteria di Acta Test."""

import argparse
import csv
import io
import json
import re
import statistics
import subprocess
import time
from pathlib import Path


REMOTE = "/sdcard/Android/data/com.callmeste.planner.qa/files/battery-stress"
NAME = re.compile(r"acta-stress-(\d{13})\.csv")
FIELDS = (
    "run,kind,point,block,mode,due_elapsed_ms,seen_elapsed_ms,seen_wall_ms,"
    "delay_ms,percent,charge_uah,energy_nwh,plugged,temp_tenths,screen_on,idle,note"
).split(",")
MODES = ("STANDARD", "MAXIMUM", "MAXIMUM", "STANDARD")


def parse_report(data, run):
    if not data.endswith(b"\n"):
        raise ValueError("CSV troncato")
    reader = csv.DictReader(io.StringIO(data.decode("utf-8")))
    if reader.fieldnames != FIELDS:
        raise ValueError("Schema CSV non riconosciuto")
    rows = list(reader)
    if not rows or rows[0]["kind"] != "start":
        raise ValueError("Misura iniziale mancante")
    if any(
        row["run"] != run or None in row or None in row.values()
        or row["kind"] not in {"start", "alert", "boundary", "finish"}
        for row in rows
    ):
        raise ValueError("Righe CSV non valide")
    return rows


def rate(first, last, key):
    if not first[key] or not last[key]:
        return None
    elapsed = int(last["seen_elapsed_ms"]) - int(first["seen_elapsed_ms"])
    if elapsed <= 0 or first["plugged"] != "0" or last["plugged"] != "0":
        return None
    return round((int(first[key]) - int(last[key])) * 3600000 / elapsed, 2)


def summarize(rows):
    terminal = rows[-1]["note"] if rows[-1]["kind"] == "finish" else "partial"
    result = {"state": terminal, "blocks": [], "alerts": {}}
    boundaries = {0: rows[0]}
    boundaries.update(
        (int(row["block"]), row) for row in rows if row["kind"] == "boundary"
    )
    for block, mode in enumerate(MODES, 1):
        first, last = boundaries.get(block - 1), boundaries.get(block)
        if first and last:
            result["blocks"].append({
                "block": block,
                "mode": mode,
                "charge_uah_per_hour": rate(first, last, "charge_uah"),
                "energy_nwh_per_hour": rate(first, last, "energy_nwh"),
                "screen_on_at_samples": sum(
                    row["screen_on"] == "true"
                    for row in rows if row["block"] == str(block)
                ),
            })
    for mode in set(MODES):
        alerts = [row for row in rows if row["kind"] == "alert" and row["mode"] == mode]
        delays = [int(row["delay_ms"]) for row in alerts if not row["note"]]
        result["alerts"][mode] = {
            "expected": 4,
            "posted": len(delays),
            "delays_ms": delays,
            "median_ms": statistics.median(delays) if delays else None,
        }
    return result


def save(path, data):
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_bytes(data)
    temporary.replace(path)


def collect(args):
    def adb(*command):
        return subprocess.run(
            [args.adb, "-s", args.device, *command],
            timeout=8, capture_output=True, check=True,
        ).stdout

    args.output_dir.mkdir(parents=True, exist_ok=True)
    deadline = time.monotonic() + args.hours * 3600
    print("In attesa della prova e del ricollegamento USB.", flush=True)
    while time.monotonic() < deadline:
        try:
            entries = adb("shell", "ls", "-1", REMOTE).decode().splitlines()
            candidates = [
                (name.strip(), match[1]) for name in entries
                if (match := NAME.fullmatch(name.strip()))
                and int(match[1]) >= args.from_ms
            ]
            for name, run in sorted(candidates, reverse=True):
                data = adb("exec-out", "cat", f"{REMOTE}/{name}")
                rows = parse_report(data, run)
                report = summarize(rows)
                path = args.output_dir / name
                save(path, data)
                save(path.with_suffix(".json"), json.dumps(
                    report, indent=2, sort_keys=True,
                ).encode("utf-8") + b"\n")
                print(f"{path} ({report['state']})", flush=True)
                return 0
        except (subprocess.SubprocessError, ValueError, UnicodeError):
            pass
        time.sleep(8)
    print("Tempo di attesa esaurito, nessun report recuperato.", flush=True)
    return 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--device", required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--from-ms", type=int, default=int(time.time() * 1000))
    parser.add_argument("--hours", type=float, default=24)
    return collect(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
