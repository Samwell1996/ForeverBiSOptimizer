"""Build ForeverBiSPlanner/ItemData.lua from the wowsims/forever item database (MIT).

python3 tools/build_items.py path/to/wowsims-forever
Source: a checkout of https://github.com/wowsims/forever
"""
import json
import re
import sys
from pathlib import Path

from spell_effects import Effects

repo = Path(sys.argv[1])
db = json.load(open(repo / "assets/database/db.json"))
proto = open(repo / "proto/common.proto").read()
effects = Effects(repo / "assets/database/tooltips.json", repo / "sim/core/spelldata/spells_auto_gen.go")


def enum(name):
    body = proto[proto.index(f"enum {name} {{"):]
    body = body[:body.index("\n}")]
    return {label: int(n) for label, n in re.findall(r"^\s*(\w+) = (\d+);", body, re.M)}


STAT = enum("Stat")
# database stat -> addon stat, rating points per percent
STATS = {
    "HealingPower": ("healing", 1), "SpellDamage": ("spellDamage", 1), "ArcaneDamage": ("arcaneDamage", 1),
    "FireDamage": ("fireDamage", 1), "FrostDamage": ("frostDamage", 1), "HolyDamage": ("holyDamage", 1),
    "NatureDamage": ("natureDamage", 1), "ShadowDamage": ("shadowDamage", 1), "Strength": ("strength", 1),
    "Agility": ("agility", 1), "Stamina": ("stamina", 1), "Intellect": ("intellect", 1), "Spirit": ("spirit", 1),
    "MP5": ("mp5", 1), "AttackPower": ("attackPower", 1), "FeralAttackPower": ("attackPower", 1),
    "RangedAttackPower": ("rangedAttackPower", 1), "CritRating": ("crit", 14), "HitRating": ("hit", 10),
    "HasteRating": ("haste", 10), "ExpertiseRating": ("expertise", 10), "Armor": ("armor", 1),
    "BonusArmor": ("armor", 1), "DefenseRating": ("defense", 1), "DodgeRating": ("dodge", 12),
    "ParryRating": ("parry", 15), "BlockRating": ("block", 5), "BlockValue": ("blockValue", 1),
}
BY_ID = {str(STAT["Stat" + name]): rule for name, rule in STATS.items()}
SLOTS = ["", "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet", "Ring", "Trinket"]
PROFESSIONS = {n: label for label, n in enum("Profession").items()}
ZONES = {z["id"]: z["name"] for z in db["zones"]}
NPCS = {n["id"]: n["name"] for n in db["npcs"]}
FACTIONS = {f["id"]: f["name"] for f in db["factions"]}
DAMAGE_SPELL_MANA = {249441}  # restores mana only when Wrath is cast
LEFT_OUT = {4696}  # useless in a fight, never suggested
SECONDS_PER_TRIGGER = 2  # assumed time between casts or hits, for "x% chance on ..." effects


def convert(raw, factor=1.0):
    out = {}
    for key, amount in (raw or {}).items():
        if key in BY_ID:
            name, per = BY_ID[key]
            out[name] = out.get(name, 0) + amount * factor / per
    # Attack power is listed for ranged as well; keep only what is on top of it.
    if "rangedAttackPower" in out:
        out["rangedAttackPower"] = max(0, out["rangedAttackPower"] - out.get("attackPower", 0))
    return out


def pack(stats):
    return ",".join(f"{k}={round(v, 2):g}" for k, v in sorted(stats.items()) if round(v, 2))


def uptime(effect):
    """The share of a fight an effect is active, or None if unknown."""
    seconds = effect.get("effectDurationMs", 0) / 1000
    use, proc = effect.get("onUse"), effect.get("proc")
    if use and use.get("cooldownMs"):
        every = use["cooldownMs"] / 1000
    elif proc and proc.get("ppm"):
        every = proc.get("icdMs", 0) / 1000 + 60 / proc["ppm"]
    elif proc and proc.get("procChance"):
        every = proc.get("icdMs", 0) / 1000 + SECONDS_PER_TRIGGER / proc["procChance"]
    else:
        return None
    return min(1, seconds / every) if seconds > 0 else None


def source(item):
    for s in item.get("sources", []):
        kind, v = next(iter(s.items()))
        if kind == "drop":
            who = NPCS.get(v.get("npcId")) or v.get("otherName")
            return " - ".join(x for x in (who, ZONES.get(v.get("zoneId"))) if x) or "Drop"
        if kind == "quest":
            return "Quest: " + v.get("name", "?")
        if kind == "soldBy":
            return "Vendor: " + v.get("npcName", "?")
        if kind == "crafted":
            return "Crafted: " + PROFESSIONS.get(v.get("profession"), "?")
        if kind == "rep":
            return "Reputation: " + FACTIONS.get(v.get("repFactionId"), "?")
        if kind == "pvp":
            return "PvP"
    return ""


def dps(item, base):
    """As in the item tooltip. The database's own DPS field ignores special damage and rounding."""
    return (base.get("weaponDamageMin", 0) + base["weaponDamageMax"]) / 2 / item["weaponSpeed"]


lines = []
for item in sorted(db["items"], key=lambda i: i["id"]):
    # Phase 2 marks Classic items that are not in the live game.
    if item["phase"] != 1 or "type" not in item or item["id"] in LEFT_OUT:
        continue
    kind, flags, slot = "", "", ""
    base = item["scalingOptions"]["0"]
    if item["type"] <= 12:
        slot = SLOTS[item["type"]]
        if slot not in ("Neck", "Back", "Ring", "Trinket") and item.get("armorType"):
            kind = f"A{item['armorType']}"
    elif item["type"] == 14:
        slot, kind = "Relic", f"R{item.get('rangedWeaponType', 0)}"
    else:
        hand, kind = item.get("handType", 0), f"W{item.get('weaponType', 0)}"
        slot = "Off hand" if hand == 3 else "Main hand"
        flags += {2: "1", 4: "2"}.get(hand, "")
    # PvP gear belongs to one faction, which the database does not say.
    side = item.get("factionRestriction")
    title = " ".join((item["name"], item.get("setName", "")))
    if not side and (title.startswith("Premier ") or any("pvp" in s for s in item.get("sources", []))):
        if re.search(r"(Marshal|Lieutenant Commander|Knight-[A-Z][a-z]+)'s", title):
            side = 1
        elif re.search(r"(Warlord|General|Champion|Centurion|Legionnaire|Blood Guard|Stone Guard)'s", title):
            side = 2
    if item.get("unique"):
        flags += "u"
    if item.get("randomSuffixOptions"):
        flags += "s"
    flags += {1: "a", 2: "h"}.get(side, "")
    average, valued = effects.average(item, SECONDS_PER_TRIGGER)
    unknown = False
    for effect in item.get("itemEffects", []):
        share = 0 if effects.seated(effect.get("buffId")) else uptime(effect)
        gained = convert(effect.get("scalingOptions", {}).get("0", {}).get("stats"), share or 0)
        spells = {effect.get("buffId"), *map(int, re.findall(r"\((\d+)\)$", effect.get("buffName", "")))}
        if "mp5" in gained and spells & valued:
            average.pop("mp5", None)  # already in the database
        if not any(v > 0 for v in gained.values()) and not spells & valued:
            unknown = True
        for k, v in gained.items():
            average[k] = average.get(k, 0) + v
    if item["id"] in DAMAGE_SPELL_MANA:
        average["casterMp5"] = average.pop("mp5")
    if unknown:
        flags += "?"
    fields = [
        item["id"], item["name"], item["quality"], slot, kind, flags, item.get("reqLvl", 0),
        ",".join(map(str, item.get("classAllowlist", []))),
        item["limitCategory"] if item.get("limitQuantity") == 1 else "",
        f"{dps(item, base):.4g}" if base.get("weaponDamageMax") else "",
        pack(convert(base.get("stats"))), pack(average), source(item),
    ]
    text = "\t".join(str(f) for f in fields)
    assert "]]" not in text and "\n" not in text
    lines.append(text)

out = Path(__file__).resolve().parents[1] / "ForeverBiSPlanner" / "ItemData.lua"
out.write_text(
    "local _, NS = ...\n"
    "-- GENERATED by tools/build_items.py from wowsims/forever (MIT). Do not edit.\n"
    "-- id, name, quality, slot, type, flags, level, classes, unique group, DPS, stats, average effect stats, source\n"
    "NS.itemData=[[\n" + "\n".join(lines) + "\n]]\n")
print(len(lines), "items,", out.stat().st_size // 1024, "KB")
