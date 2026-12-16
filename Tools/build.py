#!/usr/bin/env python3
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
ORDER = [
    "00_Core.lua", "01_World.lua", "02_NpcManager.lua",
    "03_ItemSpawner.lua", "04_ItemManager.lua", "05_Events.lua", "99_Hooks.lua",
]
parts = [(ROOT / "Source" / n).read_text(encoding="utf-8") for n in ORDER]
out = ROOT / "Scripts" / "NusaRod.lua"
out.write_text("".join(parts), encoding="utf-8", newline="")
print("Built", out, out.stat().st_size)
