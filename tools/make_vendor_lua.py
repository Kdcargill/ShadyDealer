"""Turn vendors.json into ShadyDealer's VendorData.lua.

Usage: python -I make_vendor_lua.py <vendors.json> <out.lua>
"""
import json, sys

src, out = sys.argv[1:3]
d = json.load(open(src, encoding="utf-8"))

KEEP = [5140, 2928, 8924, 2930, 8923, 5173, 3371, 3372, 8925, 159, 6947, 2892, 3775, 5237, 10918]


def q(s):
    return '"' + (s or "").replace("\\", "\\\\").replace('"', '\\"') + '"'


used = set()
lines = [
    "-- ShadyDealer: vendor locations for rogue supplies on WoW Forever.",
    "-- Generated from the QuestieDB Forever database (v1.1.14) installed with Questie.",
    "-- VENDORS[npcID] = { name, title, faction (A, H or AH), { uiMapID, x, y }, ... }",
    "-- ITEM_VENDORS[itemID] = { npcID, ... }",
    "-- AUCTIONEERS = { npcID, ... } (Auction House auctioneers, for reagents no vendor sells)",
    "-- TRAINERS = { npcID, ... } (rogue trainers, who teach the poison ranks)",
    "-- BANKERS = { npcID, ... } (bankers, for taking supplies out of the bank)",
    "local _, SD = ...",
    "",
    "SD.ITEM_VENDORS = {",
]
for item in KEEP:
    npcs = [n for n in d["items"][str(item)]["vendors"]
            if d["npcs"].get(str(n), {}).get("faction") in ("A", "H", "AH")
            and any(s[1] for s in d["npcs"][str(n)]["spawns"])]
    used.update(npcs)
    lines.append(f"    [{item}] = {{ {', '.join(map(str, sorted(npcs)))} }}, -- {d['items'][str(item)]['name']}")
auc = [n for n in d.get("auctioneers", [])
       if d["npcs"].get(str(n), {}).get("faction") in ("A", "H", "AH")
       and any(s[1] for s in d["npcs"][str(n)]["spawns"])]
used.update(auc)
tr = [n for n in d.get("trainers", [])
      if d["npcs"].get(str(n), {}).get("faction") in ("A", "H", "AH")
      and any(s[1] for s in d["npcs"][str(n)]["spawns"])]
used.update(tr)
bk = [n for n in d.get("bankers", [])
      if d["npcs"].get(str(n), {}).get("faction") in ("A", "H", "AH")
      and any(s[1] for s in d["npcs"][str(n)]["spawns"])]
used.update(bk)
lines += ["}", "", f"SD.AUCTIONEERS = {{ {', '.join(map(str, sorted(auc)))} }}",
          f"SD.TRAINERS = {{ {', '.join(map(str, sorted(tr)))} }}",
          f"SD.BANKERS = {{ {', '.join(map(str, sorted(bk)))} }}", "", "SD.VENDORS = {"]
for n in sorted(used):
    v = d["npcs"][str(n)]
    pts = ", ".join(f"{{ {s[1]}, {s[2]}, {s[3]} }}" for s in v["spawns"] if s[1])
    sub = v["sub"] if v["sub"] and v["sub"] != "None" else ""
    lines.append(f"    [{n}] = {{ {q(v['name'])}, {q(sub)}, {q(v['faction'])}, {pts} }},")
lines.append("}")
open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
print(len(used), "vendors written,", len(auc), "auctioneers,", len(tr), "trainers,", len(bk), "bankers")
