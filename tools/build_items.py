"""Build ForeverBiSPlanner/Data/ItemData.lua and EnchantData.lua from the wowsims/forever item database (MIT).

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
    "MP5": ("mp5", 1), "SpellPiercing": ("spellPiercing", 1), "AttackPower": ("attackPower", 1), "FeralAttackPower": ("attackPower", 1),
    "RangedAttackPower": ("rangedAttackPower", 1), "CritRating": ("crit", 14), "HitRating": ("hit", 10),
    "HasteRating": ("haste", 10), "ExpertiseRating": ("expertise", 10), "Armor": ("armor", 1),
    "BonusArmor": ("armor", 1), "DefenseRating": ("defense", 1), "DodgeRating": ("dodge", 12),
    "ParryRating": ("parry", 15), "BlockRating": ("block", 5), "BlockValue": ("blockValue", 1),
}
# Chances that the database keeps apart from the stats, in percent.
PSEUDO = {n: name for name, n in enum("PseudoStat").items()}
PSEUDO_STATS = {
    "MeleeCritPercent": "meleeCrit", "SpellCritPercent": "spellCrit", "RangedCritPercent": "rangedCrit",
    "MeleeHitPercent": "meleeHit", "SpellHitPercent": "spellHit", "RangedHitPercent": "rangedHit",
    "MeleeHastePercent": "meleeHaste", "SpellHastePercent": "spellHaste", "RangedHastePercent": "rangedHaste",
    "DodgePercent": "dodge", "ParryPercent": "parry", "BlockPercent": "block", "ExpertisePercent": "expertise",
}
BY_ID = {str(STAT["Stat" + name]): rule for name, rule in STATS.items()}
SLOTS = ["", "Head", "Neck", "Shoulders", "Back", "Chest", "Wrists", "Hands", "Waist", "Legs", "Feet", "Ring", "Trinket"]
PROFESSIONS = {n: label for label, n in enum("Profession").items()}
ZONES = {z["id"]: z["name"] for z in db["zones"]}
NPCS = {n["id"]: n["name"] for n in db["npcs"]}
FACTIONS = {f["id"]: f["name"] for f in db["factions"]}
# Effects that the spell data does not describe as numbers, worked out by hand.
BY_HAND = {
    11815: {"meleeEffect": 1.5},  # Hand of Justice: an extra swing of about 300 damage on 1% of hits
    11832: {"mp5": 10.42},  # Burst of Knowledge: five spells of 150 mana less, every 6 minutes
    13965: {"meleeCrit": 0.33, "rangedCrit": 0.33},  # Blackhand's Breadth: 5% crit for 20 sec every 5 minutes
    13968: {"spellHit": 0.47},  # Eye of the Beast: 7% spell hit for 20 sec every 5 minutes
    17064: {},  # Shard of the Scale: mana for killing dragonkin
    20130: {"strength": 3.33},  # Diamond Flask: 20 strength for 1 minute every 6 minutes
    272438: {},  # Weakness Analyzer: one critical strike every 6 minutes
}
# Effects that never add to damage, healing or survival in a raid. They need no points from the user.
UTILITY = re.compile("|".join((
    r"(movement|run|swim|swimming|mount|Ghost Wolf ability|casting time of all) ?speed", r"Run speed", r"Ghost Wolf",
    r"stealth", r"^Dispels", r"^Remove", r"hit chance of [\w ,]+ effects against you", r"falling|fall speed|less damage from falls",
    r"[Tt]ransport|^Returns you|rips the dimensional|Rips the dimensional", r"^Reflects", r"^Stuns? ", r"^Charm", r"^Fear all",
    r"Knockback", r"treasure chest|look far|enemies detect you", r"Underwater|Water breathing|water breathing", r"[Tt]hreat",
    r"Pick Pocket|Lockpicking|Cooking|Smelt|Disenchant|Skin a|Dig up|additional ore", r"Disarm", r"into a chicken",
    r"kill a \w+ that gives experience", r"Duration of|duration of all", r"revive targets|Revive Pet", r"Unable to be tracked",
    r"Battle Ring", r"[Ww]hile mounted", r"^Horrifying|Raise the severed head", r"Escape all", r"Summon Voidwalker spell",
    r"seated while drinking", r"doubled|tripled",
)))
WORTH = re.compile(r"damage to|dealing|[Dd]eals|causing|inflict|[Rr]estores|healing yourself")
CREATURES = {1: "Beasts", 2: "Demons", 3: "Dragonkin", 4: "Elementals", 5: "Giants", 6: "Humanoids", 7: "Mechanicals", 8: "Undead"}
AREAS = {
    1: "in forests and grassland", 2: "in mountains", 3: "in snow", 4: "in deserts", 5: "in swamps", 6: "in wastelands",
    7: "in haunted areas", 8: "underground", 9: "in volcanic areas", 10: "in cities and strongholds", 11: "by day",
    12: "at night", 13: "on water", 14: "in spring", 15: "in summer", 16: "in autumn", 17: "in winter",
}
NAMES = {
    "healing": "Healing", "spellDamage": "Spell damage", "attackPower": "Attack power", "rangedAttackPower": "Ranged attack power",
    "strength": "Strength", "agility": "Agility", "stamina": "Stamina", "intellect": "Intellect", "spirit": "Spirit", "spellPiercing": "Spell piercing",
    "mp5": "Mana per 5 sec", "armor": "Armor", "defense": "Defense", "blockValue": "Block value", "crit": "% Crit", "hit": "% Hit",
    "haste": "% Haste", "expertise": "% Expertise", "dodge": "% Dodge", "parry": "% Parry", "block": "% Block",
    "arcaneDamage": "Arcane damage", "fireDamage": "Fire damage", "frostDamage": "Frost damage", "holyDamage": "Holy damage",
    "natureDamage": "Nature damage", "shadowDamage": "Shadow damage",
}
DAMAGE_SPELL_MANA = {249441}  # restores mana only when Wrath is cast
def measured(name):
    return json.loads((Path(__file__).parent / name).read_text())


EFFECTS = {**measured("item_dps.json"), **measured("trinket_dps.json")}
SET_EFFECTS = measured("set_dps.json")
# Where items come from that the database has no source for. Without one they are not suggested.
SOURCES = {
    276786: "Umbrinoth, fought with Sonya's Darkened Glaive - The Barrow Deeps",
}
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


def pseudo(values):
    """Chances that hold for every kind of attack become one stat."""
    out = {}
    for n, amount in enumerate(values or []):
        name = PSEUDO_STATS.get(PSEUDO.get(n, "").removeprefix("PseudoStat"))
        if name and amount:
            out[name] = amount
    for kind in ("Crit", "Hit", "Haste"):
        kinds = [out.get(k + kind) for k in ("melee", "ranged", "spell")]
        if kinds[0] and len(set(kinds)) == 1:
            for k in ("melee", "ranged", "spell"):
                del out[k + kind]
            out[kind.lower()] = kinds[0]
    return out


def unit_stats(raw):
    stats = convert({str(n): v for n, v in enumerate(raw.get("stats", [])) if v})
    return {**stats, **pseudo(raw.get("pseudoStats"))}


def conditional(base, texts):
    """What the item gives against some creatures or in some places only, as text. It is shown but not scored."""
    found = []

    def add(stats, when):
        parts = []
        for k, v in stats.items():
            if k == "spellDamage" and "healing" in stats and stats["healing"] >= v:
                continue
            if k in NAMES and v:
                parts.append(f"+{round(v, 1):g}{'' if NAMES[k][0] == '%' else ' '}{NAMES[k]}")
        if parts:
            found.append(", ".join(parts) + " " + when)

    for bonus in base.get("mobTypeStats", []):
        add(unit_stats(bonus["unitStats"]), "vs " + " and ".join(CREATURES[m] for m in bonus["mobTypes"]))
    for bonus in base.get("areaStats", []):
        add(unit_stats(bonus["unitStats"]), AREAS[bonus["areaType"]])
    if not found:
        for text in texts:
            only = re.search(r"(?:casts?|attacks?|Strikes?) against (\w+) (?:have|deal)", text)
            if only:
                found.append("Its effect works on " + only[1] + " only")
    return "; ".join(found)


def uptime(effect):
    """The share of a fight an effect is active, or None if unknown."""
    seconds = effect.get("effectDurationMs", 0) / 1000
    use, proc = effect.get("onUse"), effect.get("proc")
    if use and use.get("cooldownMs"):
        every = use["cooldownMs"] / 1000
    elif proc and proc.get("ppm"):
        every = proc.get("icdMs", 0) / 1000 + 60 / proc["ppm"]
    elif proc and proc.get("procChance"):
        every = proc.get("icdMs", 0) / 1000 +SECONDS_PER_TRIGGER / proc["procChance"]
    else:
        return None
    return min(1, seconds / every) if seconds > 0 else None


def source(item):
    if item.get("id") in SOURCES:
        return SOURCES[item["id"]]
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
        if kind == "trainer":
            return "Trainer"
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
    if item["type"] == 13 and not item.get("weaponType"):  # fishing poles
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
    if not side and item.get("sources") and all("quest" in s for s in item["sources"]):
        factions = {s["quest"].get("faction") for s in item["sources"]}
        if len(factions) == 1:
            side = factions.pop()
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
    average, valued = effects.average(item,SECONDS_PER_TRIGGER)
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
    texts = effects.descriptions(item)
    note = conditional(base, texts)
    if unknown and texts and all(UTILITY.search(t) and not WORTH.search(t) or note.startswith("Its effect") and "against" in t for t in texts):
        unknown = False
    long = max((e[2] for e in effects.items.get(str(item["id"]), {}).get("e", []) if len(e) > 2), default=0) // 60000
    if slot == "Trinket" and long >= 30:  # not there for every boss
        note, unknown = f"Its effect works once in {long} minutes", False
        average = {}
    if item["id"] in BY_HAND:
        average.update(BY_HAND[item["id"]])
        unknown = False
    # Only who is hit in a fight gets these.
    if average and any(re.search(r"when struck", t) for t in texts):
        flags += "t"
    if item["id"] in DAMAGE_SPELL_MANA:
        average["casterMp5"] = average.pop("mp5")
    if unknown:
        flags += "?"
    fields = [
        item["id"], item["name"], item["quality"], slot, kind, flags, item.get("reqLvl", 0),
        ",".join(map(str, item.get("classAllowlist", []))),
        item["limitCategory"] if item.get("limitQuantity") == 1 else "",
        f"{dps(item, base):.4g}" if base.get("weaponDamageMax") else "",
        pack({**convert(base.get("stats")), **pseudo(item.get("pseudoStats"))}), pack(average), source(item), note,
        base.get("weaponSpeed") or item.get("weaponSpeed") or "" if base.get("weaponDamageMax") else "",
    ]
    text = "\t".join(str(f) for f in fields)
    assert "]]" not in text and "\n" not in text
    lines.append(text)

out = Path(__file__).resolve().parents[1] / "ForeverBiSPlanner" / "Data" / "ItemData.lua"
out.write_text(
    "local _, NS = ...\n"
    "-- GENERATED by tools/build_items.py from wowsims/forever (MIT). Do not edit.\n"
    "-- id, name, quality, slot, type, flags, level, classes, unique group, DPS, stats, average effect stats, source, conditional bonus, speed\n"
    "NS.itemData=[[\n" + "\n".join(lines) + "\n]]\n"
    "-- DPS of item effects per specialization, the item's stats not included, measured with the simulator (see CONTRIBUTING.md)\n"
    "NS.effectDps=[[\n" + "\n".join(f"{i}\t" + ",".join(f"{s}={n:g}" for s, n in d.items()) for i, d in EFFECTS.items()) + "\n]]\n"
    "-- The same for set bonuses that are no plain stats: name, pieces, DPS\n"
    "NS.setDps=[[\n" + "\n".join(f"{name}\t{pieces}\t" + ",".join(f"{s}={n:g}" for s, n in d.items())
                                  for name, bonuses in SET_EFFECTS.items() for pieces, d in bonuses.items()) + "\n]]\n")
print(len(lines), "items,", out.stat().st_size // 1024, "KB")

# Enchants. Those of phase 2 are not in the live game; they are kept without a source, so they are never suggested.
ENCHANT_SLOTS = {**dict(enumerate(SLOTS)), 13: "Weapon", 14: "Ranged"}
ENCHANT_KINDS = {1: "Two-hand", 2: "Shield", 5: "Held"}
ENCHANT_EFFECTS = measured("enchant_dps.json")
rows = []
for enchant in sorted(db["enchants"], key=lambda e: (e["effectId"], e["type"], e.get("enchantType", 0))):
    average = {}
    for effect in enchant.get("enchantEffects", []):
        for k, v in convert(effect.get("scalingOptions", {}).get("0", {}).get("stats"), uptime(effect) or 0).items():
            average[k] = average.get(k, 0) + v
    kind = ENCHANT_KINDS.get(enchant.get("enchantType"))
    slots = [kind] if kind else [ENCHANT_SLOTS[t] for t in (enchant["type"], *enchant.get("extraTypes", []))]
    stats = unit_stats(enchant["unitStats"])
    name = re.sub(r"^Enchant .*? - ", "", enchant["name"])
    # One reward lets the player choose a stat, and every choice has the same name.
    if name == "Lesser Arcane Amalgamation" and stats:
        name = " / ".join(f"{amount:g} {stat.capitalize()}" for stat, amount in stats.items()) + " Arcanum"
    fields = [enchant["effectId"], name, ",".join(slots),
              enchant.get("weaponDamage", ""), pack(stats), pack(average),
              source(enchant) if enchant["phase"] == 1 else ""]
    rows.append("\t".join(map(str, fields)))
(out.parent / "EnchantData.lua").write_text(
    "local _, NS = ...\n"
    "-- GENERATED by tools/build_items.py from wowsims/forever (MIT). Do not edit.\n"
    "-- id, name, slots, weapon damage, stats, average effect stats, source\n"
    "NS.enchantData=[[\n" + "\n".join(rows) + "\n]]\n"
    "-- DPS of enchants that work by chance per specialization, measured with the simulator (see CONTRIBUTING.md)\n"
    "NS.enchantDps=[[\n" + "\n".join(f"{i}\t" + ",".join(f"{s}={n:g}" for s, n in d.items())
                                      for i, d in ENCHANT_EFFECTS.items()) + "\n]]\n")
print(len(rows), "enchants")
