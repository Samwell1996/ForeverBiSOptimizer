"""Average damage and mana of item effects, from the wowsims/forever spell data (MIT).

Only plain amounts are read: direct and periodic damage to the target, and mana for the wearer.
Resistances, critical strikes and the extra damage some effects do to one creature type are ignored.
"""
import json
import re

FROM_MELEE, FROM_RANGED, FROM_SPELLS = 0x14, 0x140, 0x15400


def number(key, text):
    found = re.search(rf"\b{key}: (-?[\d.]+)", text)
    return float(found[1]) if found else 0


class Effects:
    def __init__(self, tooltips, spells):
        data = json.load(open(tooltips))
        self.items, self.texts = data["items"], data["spells"]
        self.spells = {}
        text = open(spells).read()
        for m in re.finditer(r'^\t\{ID: (\d+), Name: "(?:\\.|[^"])*"(.*?)(?=^\t\{ID: |\Z)', text, re.M | re.S):
            head, _, rest = m[2].partition("Effects: []Effect{")
            rows = [line for line in rest.split("\n") if line.strip().startswith("{ID:")]
            self.spells[int(m[1])] = (head, rows, "VersusBonus" in rest)

    def descriptions(self, item):
        """The effects of an item as the game describes them; numbers that depend on the character are left out."""
        def flat(x):
            return x if isinstance(x, str) else "".join(map(flat, x)) if isinstance(x, list) else "#"

        spells = [e[1] for e in self.items.get(str(item["id"]), {}).get("e", [])]
        return [t for s in spells if (t := " ".join(map(flat, self.texts.get(str(s), {}).get("d") or [])))]

    def seated(self, spell):
        """Whether it is a drink or food: nobody sits down in a fight."""
        return "remain seated" in json.dumps(self.texts.get(str(spell), {}).get("d", ""))

    def amounts(self, spell, seen=()):
        """(damage, mana, seconds, spells involved) of one activation."""
        if spell not in self.spells or spell in seen or len(seen) > 3:
            return 0, 0, 0, set()
        head, rows, _ = self.spells[spell]
        seen += (spell,)
        lasts = number("DurationMs", head) / 1000
        damage = mana = seconds = 0
        used = {spell}
        for row in rows:
            kind = re.search(r"Type: dbcenums\.(\w+)", row)
            kind = kind and kind[1]
            aura = re.search(r"Aura: dbcenums\.(\w+)", row)
            aura = aura and aura[1]
            amount, own = number("BasePoints", row), "ImplicitTarget{1," in row
            if aura and aura.startswith("A_PERIODIC_") and number("PeriodMs", row):
                amount *= max(0, lasts) * 1000 / number("PeriodMs", row)
            if (kind == "E_SCHOOL_DAMAGE" or aura in ("A_PERIODIC_DAMAGE", "A_PERIODIC_LEECH")) and not own:
                damage += amount
                seconds = max(seconds, lasts if aura else 0)
            elif (kind == "E_ENERGIZE" or aura == "A_PERIODIC_ENERGIZE") and not number("Misc", row):
                mana += amount
            elif kind == "E_TRIGGER_SPELL" or aura == "A_PROC_TRIGGER_SPELL":
                d, m, s, u = self.amounts(int(number("TriggerID", row)), seen)
                damage, mana, seconds, used = damage + d, mana + m, max(seconds, s), used | u
        if not damage and not mana:
            # The game scripts this one. Its spells are alternatives, so take the strongest.
            refs = re.search(r"RefIDs: \[\]int32\{([\d, ]+)\}", head)
            found = [self.amounts(int(n), seen) for n in refs[1].split(",")] if refs else []
            if found:
                damage, mana, seconds, more = max(found, key=lambda f: (f[0], f[1]))
                used |= more
        return damage, mana, seconds, used

    def average(self, item, seconds_per_trigger):
        """Average stats of the item's effects, and the spells they come from."""
        out, valued = {}, set()
        rate = item.get("procRate")
        for kind, spell, cooldown, *_ in ([*e, 0, 0][:3] for e in self.items.get(str(item["id"]), {}).get("e", [])):
            if self.seated(spell):
                continue
            damage, mana, lasts, used = self.amounts(spell)
            if not damage and not mana:
                continue
            head = self.spells[spell][0]
            if kind == 0:
                if not cooldown:
                    continue
                every, key = cooldown / 1000, "effectDamage"
                # The price of Mindtap Talisman and the like: less intellect for a while.
                for used_spell in used:
                    for row in self.spells[used_spell][1]:
                        if "A_MOD_STAT," in row and number("Misc", row) == 3 and number("BasePoints", row) < 0:
                            seconds = number("DurationMs", self.spells[used_spell][0]) / 1000
                            lost = number("BasePoints", row) * min(1, seconds / every)
                            out["intellect"] = out.get("intellect", 0) + lost
            else:
                if not rate or not used & set(rate["spells"]):
                    continue
                if rate["kind"] == 1:
                    every = 60 / rate["rate"]
                else:
                    every = seconds_per_trigger * 100 / rate["rate"]
                every += rate.get("icdMs", 0) / 1000
                creatures = item.get("mobTypes") or item.get("creatureFamilies")
                if creatures and not rate.get("factor") and not any(self.spells[s][2] for s in used):
                    continue  # works against some creatures only
                flags = re.search(r"ProcFlags: \[2\]uint32\{0: (0x[0-9a-f]+)", head)
                flags = int(flags[1], 16) if flags else 0
                if kind == 2:
                    flags = FROM_RANGED if item["type"] == 15 or item.get("rangedWeaponType") else FROM_MELEE
                melee, ranged, spells = flags & FROM_MELEE, flags & FROM_RANGED, flags & FROM_SPELLS
                if melee and spells:
                    key = "effectDamage"
                elif spells:
                    key = "spellEffect"
                elif melee:
                    key = "attackEffect" if ranged else "meleeEffect"
                elif ranged:
                    key = "rangedEffect"
                else:
                    continue  # when struck
                if not spells:
                    mana = 0
            if damage:
                out[key] = out.get(key, 0) + damage / max(every, lasts)
            if mana:
                out["mp5"] = out.get("mp5", 0) + mana / every * 5
            if damage or mana:
                valued |= used
        return out, valued
