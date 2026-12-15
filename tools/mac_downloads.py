"""Split Godot's ad hoc signed universal ZIP for the downloads branch.

Usage: python3 tools/mac_downloads.py ../build/WhatCanCross-downloads.zip ../build [--local]
Each executable slice already has its own signature. Keep the executable
mode, bundle metadata and signed resources exactly as Godot exported them.
"""
from pathlib import Path
import copy
import plistlib
import struct
import argparse
import zipfile


def split(archive, out, *, local=False):
    out.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive) as source:
        plist = next(p for p in source.namelist() if p.endswith(".app/Contents/Info.plist"))
        info = plistlib.loads(source.read(plist))
        version = info["CFBundleShortVersionString"]
        name = plist[:-len("Info.plist")] + "MacOS/" + info["CFBundleExecutable"]
        data = source.read(name)
        magic, count = struct.unpack_from(">II", data)
        if magic != 0xCAFEBABE or count != 2:
            raise ValueError("Expected the universal Godot 4.6 macOS template")
        for i in range(count):
            cpu, _, offset, size, _ = struct.unpack_from(">5I", data, 8 + 20 * i)
            label = {0x100000C: "AppleSilicon", 0x1000007: "Intel"}[cpu]
            binary = data[offset:offset + size]
            if struct.unpack_from("<II", binary) != (0xFEEDFACF, cpu):
                raise ValueError(f"Incorrect Mach-O header for {label}")
            target = out / f"WhatCanCross-{version}-macOS-{label}.zip"
            with zipfile.ZipFile(target, "w") as dest:
                for entry in source.infolist():
                    payload = binary if entry.filename == name else source.read(entry)
                    dest.writestr(copy.copy(entry), payload, compress_type=zipfile.ZIP_DEFLATED,
                                  compresslevel=9)
            print(target, target.stat().st_size)
            if not local and target.stat().st_size >= 100 * 1024**2:
                raise ValueError("Build exceeds the GitHub file limit")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--local", action="store_true",
                        help="Package local downloads without the GitHub branch file size limit")
    args = parser.parse_args()
    split(args.archive, args.out, local=args.local)
