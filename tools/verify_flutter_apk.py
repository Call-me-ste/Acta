"""Verify that the ARM64 APK contains the Flutter snapshot from this build."""

import argparse
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("snapshot", type=Path)
    parser.add_argument("llvm_strip", type=Path)
    args = parser.parse_args()

    with TemporaryDirectory() as work:
        expected = Path(work) / "libapp.so"
        subprocess.run(
            [args.llvm_strip, "--strip-unneeded", "-o", expected, args.snapshot],
            check=True,
        )
        with ZipFile(args.apk) as apk:
            if apk.read("lib/arm64-v8a/libapp.so") != expected.read_bytes():
                parser.exit(1, "APK Flutter code differs from the compiled snapshot.\n")

    print("APK Flutter code matches the compiled ARM64 snapshot.")


if __name__ == "__main__":
    main()
