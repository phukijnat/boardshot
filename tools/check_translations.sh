#!/bin/zsh
# Compares every Resources/<code>.lproj with the UI text in Sources/: fails on
# missing or unused lines, and on placeholders (%@, %lld) that don't match.
set -euo pipefail
cd "$(dirname "$0")/.."
./tools/fetch_sparkle.sh
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
swiftc -swift-version 5 Sources/*.swift -F vendor/Sparkle -module-cache-path build/obj/cache \
  -emit-localized-strings -emit-localized-strings-path "$work" -emit-module -emit-module-path "$work/x.swiftmodule" \
  -module-name Boardshot 2> "$work/log" || { cat "$work/log" >&2; exit 1; }
python3 - "$work" <<'PY'
import glob, json, plistlib, re, subprocess, sys
keys = {e["key"] for f in glob.glob(sys.argv[1] + "/*.stringsdata")
        for t in json.load(open(f))["tables"].values() for e in t}
if not keys: sys.exit("No UI text found: did the compiler stop writing .stringsdata?")

def holders(s):   # {argument number: type}
    found = re.findall(r"%(?:(\d+)\$)?(@|lld)", s.replace("%%", ""))
    return {int(n) if n else i: t for i, (n, t) in enumerate(found, 1)}

bad = 0
for path in sorted(glob.glob("Resources/*.lproj/Localizable.strings")):
    lang = path.split("/")[1][:-len(".lproj")]
    if lang == "en": continue
    have = plistlib.loads(subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", path]))
    problems = [f"missing: {k!r}" for k in sorted(keys - have.keys())]
    problems += [f"unused: {k!r}" for k in sorted(have.keys() - keys)]
    problems += [f"placeholders: {k!r}" for k in sorted(keys & have.keys())
                 if not holders(have[k]).items() <= holders(k).items()]
    print(f"{lang}: {len(keys & have.keys())} of {len(keys)} translated")
    for p in problems: print("  " + p)
    bad += len(problems)
sys.exit(1 if bad else 0)
PY
