#!/usr/bin/env python3
"""Local download-size estimate for the store hand-off (M14 item 4, used by M15).

    scripts/size_estimate.py [build/game-debug.apk]

An APK on disk is not what a player downloads: Play serves per-ABI, per-density and per-language
splits built from the AAB, and it re-compresses with its own settings. This reads the built package's
zip directory and reports the three numbers that can be measured here without a bundletool run:

  * the package on disk,
  * its compressed payload split by what it is (native libs per ABI, assets, res, other),
  * an estimate for one arm64 device: everything except the native libraries of other ABIs.

That estimate is a ceiling, not an install size: it keeps every density and both locales, and the
debug package carries symbols the release build drops. Say so wherever it is quoted.
"""
import collections
import os
import sys
import zipfile

GROUPS = (("lib/arm64-v8a", "arm64 libs"), ("lib/armeabi-v7a", "armv7 libs"),
          ("lib/x86_64", "x86_64 libs"), ("lib/x86", "x86 libs"),
          ("assets", "assets"), ("res", "res"), ("classes", "dex"))


def group_of(name):
    for prefix, label in GROUPS:
        if name.startswith(prefix):
            return label
    return "other"


def main(path):
    if not os.path.exists(path):
        sys.exit("%s: no such file; build it with ./scripts/build_android.sh" % path)
    z = zipfile.ZipFile(path)
    info = z.infolist()
    g = collections.defaultdict(lambda: [0, 0])
    for i in info:
        row = g[group_of(i.filename)]
        row[0] += i.compress_size
        row[1] += i.file_size
    total_c = sum(i.compress_size for i in info)
    print("%s: %d bytes on disk (%.1f MB), %d entries, %.1f MB uncompressed" % (
        path, os.path.getsize(path), os.path.getsize(path) / 1e6, len(info),
        sum(i.file_size for i in info) / 1e6))
    print("%-14s %10s %10s" % ("group", "compressed", "unpacked"))
    for label in sorted(g, key=lambda k: -g[k][0]):
        c, u = g[label]
        print("%-14s %9.2f MB %9.2f MB" % (label, c / 1e6, u / 1e6))
    other_abi = sum(g[k][0] for k in g if k.endswith("libs") and k != "arm64 libs")
    est = total_c - other_abi
    print()
    print("one arm64 device, estimated download: %.1f MB (package %.1f MB minus %.1f MB of other-ABI "
          "native libraries)" % (est / 1e6, total_c / 1e6, other_abi / 1e6))
    print("ceiling, not an install size: every density and both locales are still counted, and this is "
          "the debug package. The M15 number comes from the signed AAB through bundletool.")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "build/game-debug.apk")
