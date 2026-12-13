"""Pull vendor NPCs and spawn points for rogue consumables, and every Auctioneer,
out of QuestieDB (WoW Forever).

Usage: python -I extract_vendors.py <QuestieDB_Forever.toc> <areaIdToUiMapId.lua> <out.json>
"""
import base64, json, re, struct, sys

toc_path, zone_path, out_path = sys.argv[1:4]

ITEMS = {
    5140: "Flash Powder", 5530: "Blinding Powder", 3818: "Fadeleaf",
    2928: "Dust of Decay", 8924: "Dust of Deterioration", 2930: "Essence of Pain",
    8923: "Essence of Agony", 5173: "Deathweed", 3371: "Empty Vial",
    3372: "Leaded Vial", 8925: "Crystal Vial", 7676: "Thistle Tea",
    2452: "Swiftthistle", 159: "Refreshing Spring Water", 5060: "Thieves' Tools",
    6947: "Instant Poison", 2892: "Deadly Poison", 3775: "Crippling Poison",
    5237: "Mind-numbing Poison", 10918: "Wound Poison",
}

meta = {}
with open(toc_path, encoding="utf-8", errors="replace") as fh:
    for line in fh:
        if line.startswith("## X-Item-") or line.startswith("## X-Npc-"):
            k, _, v = line[3:].partition(":")
            meta[k.strip()] = v.strip()


def stored(key):
    v = meta.get(key)
    if v is None:
        return None
    m = re.fullmatch(r"~(\d+)~", v)
    if m:
        return "".join(meta[f"{key}-{i}"] for i in range(1, int(m.group(1)) + 1))
    return v


class CBOR:
    def __init__(self, b):
        self.b, self.i = b, 0

    def arg(self, info):
        if info < 24:
            return info
        n = {24: 1, 25: 2, 26: 4, 27: 8}[info]
        v = int.from_bytes(self.b[self.i:self.i + n], "big")
        self.i += n
        return v

    def item(self):
        ib = self.b[self.i]; self.i += 1
        major, info = ib >> 5, ib & 31
        if major == 0:
            return self.arg(info)
        if major == 1:
            return -1 - self.arg(info)
        if major in (2, 3):
            n = self.arg(info); s = self.b[self.i:self.i + n]; self.i += n
            return s.decode("utf-8", "replace")
        if major == 4:
            return [self.item() for _ in range(self.arg(info))]
        if major == 5:
            return {self._key(self.item()): self.item() for _ in range(self.arg(info))}
        if major == 6:
            self.arg(info); return self.item()
        if info == 20: return False
        if info == 21: return True
        if info in (22, 23): return None
        if info == 25:
            v = struct.unpack(">e", self.b[self.i:self.i + 2])[0]; self.i += 2; return v
        if info == 26:
            v = struct.unpack(">f", self.b[self.i:self.i + 4])[0]; self.i += 4; return v
        if info == 27:
            v = struct.unpack(">d", self.b[self.i:self.i + 8])[0]; self.i += 8; return v
        raise ValueError(f"cbor {major}/{info}")

    @staticmethod
    def _key(k):
        return k


def decode(key):
    s = stored(key)
    return None if s is None else CBOR(base64.b64decode(s)).item()


def field(prefix, id_, idx):
    row = decode(f"X-{prefix}-{id_}-S")
    if row is None:
        return None
    if isinstance(row, list):
        row = {i + 1: v for i, v in enumerate(row)}
    v = row.get(idx)
    if v is not None:
        return v
    return decode(f"X-{prefix}-{id_}-{idx}")


def as_list(v):
    if v is None:
        return []
    if isinstance(v, dict):
        return [v[k] for k in sorted(v)]
    return v


zone_text = open(zone_path, encoding="utf-8").read()
area_to_map = {}
for block in re.findall(r"\[\[return \{(.*?)\}\]\]", zone_text, re.S):
    for a, m in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", block):
        area_to_map.setdefault(int(a), int(m))
# The override table comes first in the file and wins, as in Questie.

def add_npc(npc):
    if npc in out["npcs"]:
        return
    spawns = field("Npc", npc, 7) or {}
    if isinstance(spawns, list):
        spawns = {i + 1: v for i, v in enumerate(spawns)}
    pts = []
    for area, coords in spawns.items():
        ui = area_to_map.get(int(area), 0)
        for c in as_list(coords):
            c = as_list(c)
            if len(c) >= 2 and c[0] >= 0 and c[1] >= 0:
                pts.append([int(area), ui, round(float(c[0]), 1), round(float(c[1]), 1)])
    out["npcs"][npc] = {
        "name": field("Npc", npc, 1), "sub": field("Npc", npc, 14),
        "faction": field("Npc", npc, 13), "spawns": pts,
    }


out = {"items": {}, "npcs": {}, "auctioneers": [], "trainers": [], "bankers": []}
for item_id, label in ITEMS.items():
    vendors = [int(v) for v in as_list(field("Item", item_id, 14))]
    out["items"][item_id] = {"name": field("Item", item_id, 1) or label, "vendors": vendors}
    for npc in vendors:
        add_npc(npc)

# Auctioneers: every NPC named or titled Auctioneer (for buying herbs like Fadeleaf).
npc_ids = sorted({int(m.group(1)) for k in meta for m in [re.fullmatch(r"X-Npc-(\d+)-S", k)] if m})
for npc in npc_ids:
    sub, name = field("Npc", npc, 14), field("Npc", npc, 1)
    # Classic auctioneers have it in their name ("Auctioneer Thathung"), newer ones as a title.
    is_auc = (isinstance(sub, str) and "Auctioneer" in sub) or \
             (isinstance(name, str) and name.startswith("Auctioneer ") and name != "Test Auctioneer")
    if is_auc:
        out["auctioneers"].append(npc)
        add_npc(npc)
    # Rogue trainers teach the poison ranks.
    if isinstance(sub, str) and sub.strip() == "Rogue Trainer":
        out["trainers"].append(npc)
        add_npc(npc)
    # Bankers: where the guide sends you to take supplies out of your bank.
    if isinstance(sub, str) and sub.strip() == "Banker":
        out["bankers"].append(npc)
        add_npc(npc)
print(len(out["auctioneers"]), "auctioneers,", len(out["trainers"]), "rogue trainers,", len(out["bankers"]), "bankers")

json.dump(out, open(out_path, "w", encoding="utf-8"), indent=1)
for item_id, info in out["items"].items():
    print(item_id, info["name"], len(info["vendors"]), "vendors")
