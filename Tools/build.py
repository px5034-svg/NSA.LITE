#!/usr/bin/env python3
"""Build Scripts/NusaRod.lua from Source/*.lua.txt (or *.lua)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ORDER = [
    "00_Core",
    "01_World",
    "02_NpcManager",
    "03_ItemSpawner",
    "04_ItemManager",
    "05_Events",
    "99_Hooks",
]

parts = []
for base in ORDER:
    candidates = [
        ROOT / "Source" / f"{base}.lua.txt",
        ROOT / "Source" / f"{base}.lua",
    ]
    found = None
    for p in candidates:
        if p.is_file():
            found = p
            break
    if found is None:
        raise SystemExit(f"Missing source for {base} (tried .lua.txt and .lua)")
    parts.append(found.read_text(encoding="utf-8"))

out = ROOT / "Scripts" / "NusaRod.lua"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("".join(parts), encoding="utf-8", newline="\n")
print("Built", out, out.stat().st_size, "bytes")
