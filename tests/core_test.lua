local NS = dofile("tests/load_addon.lua")(function(file) return file:find("^UI/") or file == "Main.lua" end)
local itemText = io.open("ForeverBiSPlanner/Data/ItemData.lua"):read("*a"):match("NS%.itemData=%[%[\n(.-)\n%]%]")
local Cache, Caps, Classes, Context, Database, Parser =
    NS.Cache, NS.Caps, NS.Classes, NS.Context, NS.ItemDatabase, NS.TooltipParser
local Outfit, Profiles, Ranking, SavedData, Scoring, SetBonuses =
    NS.Outfit, NS.Profiles, NS.Ranking, NS.SavedData, NS.Scoring, NS.SetBonuses
local Slots, SpecRanking, Stats, Suitability, TalentProfiles, Upgrades, Util =
    NS.Slots, NS.SpecRanking, NS.Stats, NS.Suitability, NS.TalentProfiles, NS.Upgrades, NS.Util
local sets = NS.SetCatalog.byName
-- Shows the items for another class. Without a side both factions' items are offered.
local function play(class, side, level)
    Context.setup(class, side, level or 60)
    Cache.clear()
end
local function eq(got, expected, msg)
    assert(math.abs(got - expected) < 0.00001, (msg or "Expected") .. ": " .. expected .. ", got " .. tostring(got))
end
local GROVE = "Grovekeeper Raiment"

-- Catalog: every class has all three tiers, and no item is in two sets.
local tiers, owner, count = {}, {}, 0
for name, set in pairs(sets) do
    count = count + 1
    for class in pairs(set.classes or set.class and { [set.class] = true } or {}) do
        tiers[class] = tiers[class] or {}
        tiers[class][set.tier] = true
    end
    assert(next(set.bonuses) and (set.tier and next(set.shown) or not set.tier and not set.shown), name)
    for id in pairs(set.members) do
        assert(not owner[id], name .. " shares " .. id)
        owner[id] = name
    end
    for _, pieces in pairs(set.shown or {}) do
        for _, id in pairs(pieces) do
            assert(set.members[id], name)
        end
    end
end
eq(count, 143)
for class, list in pairs(NS.specs) do
    for _, tier in ipairs({ "T0", "T0.5", "T1", "PvP", "AB" }) do
        assert(tiers[class][tier], class .. tier)
    end
    for _, spec in ipairs(list) do
        local known = {}
        for _, s in ipairs(Stats.list) do
            known[s.key] = true
        end
        for key in pairs(spec.weights) do
            assert(known[key], key)
        end
        assert(next(spec.weights))
    end
end

-- Every number of the database is read, whatever the stat is called.
do
    local n = 0
    Database.all()
    for line in itemText:gmatch("[^\n]+") do
        local id = tonumber(line:match("^%d+"))
        local passive, effect = line:match("\t([^\t]*)\t([^\t]*)\t[^\t]*\t[^\t]*\t[^\t]*$")
        for text, stats in pairs({
            [passive .. " "] = Database.any(id).stats,
            [" " .. effect] = Database.any(id).effect,
        }) do
            for key, value in text:gmatch("([%w]+)=([^,%s]+)") do
                n = n + 1
                assert(stats[key] == tonumber(value), id .. " " .. key)
            end
        end
    end
    assert(n > 10000, n)
end

-- Proc DPS counts for each Mage specialization. A shield-dependent mana buff needs an encounter-specific value.
do
    local staff = Database.any(278229)
    for i, dps in ipairs({ 5.6, 5, 3.9 }) do
        local spec = NS.specs.MAGE[i]
        eq(Scoring.calculatedEffect(staff, spec, "Main hand"), dps * spec.weights.effectDamage)
    end
    local arcane = NS.specs.MAGE[1]
    eq(Scoring.calculatedEffect(Database.any(272438), arcane, "Trinket 1"), 1.1 * arcane.weights.effectDamage)
    local frost = Profiles.fromSpec(NS.specs.MAGE[3])
    eq(Scoring.simulatedDps(Database.any(22268), frost, "Trinket 1"), 6.9)
    eq(Scoring.simulatedDps(Database.any(17780), frost, "Main hand"), 9)

    play("MAGE", "Horde")
    local arcaneProfile = Profiles.fromSpec(arcane)
    local plan = NS.Builds.get(arcaneProfile, "best").plan
    eq(plan["Main hand"], 278229)
    assert(Util.contains(plan, 272438) and Util.contains(plan, 278304))
    local key = Database.any(228166)
    local calibrated = Scoring.item(key, arcaneProfile)
    arcaneProfile.weights = Util.copy(arcaneProfile.weights)
    arcaneProfile.weights.hit = 0
    eq(Scoring.item(key, arcaneProfile) - calibrated, 0.9 * arcane.weights.effectDamage)

    local assassination = Profiles.fromSpec(NS.specs.ROGUE[1])
    local felstriker, secare = Database.any(12590), Database.any(278461)
    assert(Scoring.simulatedDps(secare, assassination, "Off hand") == 5.5)
    assert(Scoring.item(secare, assassination, "Main hand") + Scoring.item(felstriker, assassination, "Off hand")
        > Scoring.item(felstriker, assassination, "Main hand") + Scoring.item(secare, assassination, "Off hand"))

    local holy = { weights = NS.specs.PALADIN[1].weights, role = "HEALER", adjustments = {} }
    local mark = Database.any(13143)
    assert(Scoring.needsPoints(mark, holy))
    eq(Scoring.item(mark, holy), 0)
    holy.adjustments[mark.id] = 15
    eq(Scoring.item(mark, holy), 15)
    assert(not Scoring.needsPoints(mark, holy))
end

-- Updating the built-in Holy Priest weights leaves edited presets and custom profiles intact.
do
    local function old(profile)
        return {
            class = "PRIEST", base = "Holy", role = "HEALER",
            weights = { healing = 1, intellect = 0.35, spirit = profile, mp5 = 0.6, crit = 4.2, haste = 5 },
        }
    end
    local preset, custom = old(0.3), old(0.3)
    preset.name = "My raid healer"
    local db = SavedData.load({
        version = 6,
        profiles = { ["spec-PRIEST-Holy"] = preset, ["custom-1"] = custom },
        chars = { priest = { group = 2, groups = { [2] = { tree = 2, pick = "spec-PRIEST-Holy" } },
            last = { [2] = "spec-PRIEST-Holy" } } },
    })
    eq(preset.weights.mp5, 2.67)
    eq(preset.weights.crit, 8.4)
    eq(custom.weights.mp5, 0.6)
    assert(db.profiles["spec-5-2"] == preset and preset.specID == 2 and preset.name == "My raid healer")
    assert(db.chars.priest.last[2] == "spec-5-2")
    local active, key = TalentProfiles.active(db, "priest", "PRIEST")
    assert(active == preset and key == "spec-5-2")
    Profiles.seed(db, "PALADIN")
    TalentProfiles.follow(db, "paladin", { 1 }, 1)
    assert(select(2, TalentProfiles.active(db, "paladin", "PALADIN")) == "spec-2-1")

    local edited = old(2)
    SavedData.load({ version = 6, profiles = { ["spec-PRIEST-Holy"] = edited } })
    eq(edited.weights.spirit, 2)
    eq(edited.weights.mp5, 0.6)
end

-- Every specialization sees the sets of its role only: one per tier.
for class, list in pairs(NS.specs) do
    for _, spec in ipairs(list) do
        local seen = { T0 = 0, ["T0.5"] = 0, T1 = 0 }
        for _, set in pairs(sets) do
            if set.class == class and set.tier:find("^T") and SetBonuses.suits(spec, set) then
                seen[set.tier] = seen[set.tier] + 1
            end
        end
        for tier, n in pairs(seen) do
            assert(n == 1, class .. " " .. spec.name .. " " .. tier .. ": " .. n)
        end
    end
end

-- PvP: a rare and an epic set for every specialization and faction, all six pieces in their slots.
for _, side in ipairs({ "a", "h" }) do
    for class, list in pairs(NS.specs) do
        for _, spec in ipairs(list) do
            local n = 0
            for name, set in pairs(sets) do
                if set.tier == "PvP" and set.side == side and set.classes[class] and SetBonuses.suits(spec, set) then
                    n = n + 1
                    local _, pieces = next(set.shown)
                    local seen = 0
                    for slot, id in pairs(pieces) do
                        seen = seen + 1
                        assert(Database.any(id).slot == slot and Database.any(id).side == side, name .. " " .. slot)
                    end
                    assert(seen == 6 and Database.any(pieces.Head).classes, name)
                end
            end
            assert(n == 2, side .. " " .. class .. " " .. spec.name .. ": " .. n)
        end
    end
end
eq(
    SetBonuses.value(
        NS.specs.DRUID[3].weights and { weights = NS.specs.DRUID[3].weights, role = "HEALER", setPoints = {} },
        "x",
        2,
        sets["Lieutenant Commander's Refuge"].bonuses[2]
    ),
    44
)

-- New database: one ready profile, for druids only.
local db = SavedData.load(nil)
play("DRUID", "Alliance", 60)
local resto, key = TalentProfiles.active(db, "me", "DRUID")
assert(key == "spec-11-3" and resto.name == "Resto" and #Profiles.visible(db, "DRUID") == 1)
assert(TalentProfiles.active(db, "alt", "WARRIOR") == nil and #Profiles.visible(db, "WARRIOR") == 0)
local fury, furyKey = Profiles.create(db, "alt", NS.specs.WARRIOR[2], "Fury", "WARRIOR")
assert(
    fury.role == "MELEE"
        and fury.weights.weaponDps == 3.2
        and fury.weights.weaponDamage == 3.05
        and TalentProfiles.active(db, "alt", "WARRIOR") == fury
)
fury.weights.strength = 99
assert(NS.specs.WARRIOR[2].weights.strength == 2.2)
fury.weights.strength = 2.2
assert(Profiles.create(db, "alt", nil, "Empty", "WARRIOR").weights.strength == 0)
assert(Profiles.visible(db, "WARRIOR")[1] == furyKey and #Profiles.visible(db, "DRUID") == 1)
Profiles.remove(db, "spec-11-3")
assert(not TalentProfiles.active(SavedData.load(db), "me", "DRUID"), "deleting is final")
db = SavedData.load(nil)
resto = TalentProfiles.active(db, "me", "DRUID")

-- Built-in items: what the class can use, with average effects.
eq(Scoring.item(Database.get(278940), resto), 104.2)
eq(Database.get(19288).effect.spirit, 33.75)
eq(Scoring.item(Database.get(19288), resto), 50.625)
assert(
    Database.get(280977).source:find("Onyxia")
        and not Database.get(7922)
        and Database.cannotUse(7922).name == "Steel Plate Helm"
)
assert(not Database.get(16921), "raids that are not in the game are left out")
assert(
    math.abs(Database.get(2243).dps - 29.7) < 0.2 and math.abs(Database.cannotUse(13952).dps - 20.4) < 0.2,
    "DPS as in the item tooltip"
)
local total = 0
for class, specs in pairs(NS.specs) do
    play(class, "Horde", 60)
    for _, spec in ipairs(specs) do
        local p = { weights = spec.weights, role = spec.role, adjustments = {}, setPoints = {} }
        for _, group in ipairs({
            "Head",
            "Neck",
            "Shoulders",
            "Back",
            "Chest",
            "Wrists",
            "Hands",
            "Waist",
            "Legs",
            "Feet",
            "Ring",
            "Trinket",
            "One-hand",
            "Two-hand",
            "Relic",
        }) do
            local rows = Ranking.list(p, group)
            total = total + #rows
            assert(#rows > 0 or group == "Two-hand" and (class == "ROGUE" or spec.role == "TANK"), class .. group)
            for i = 2, #rows do
                assert(rows[i - 1].score >= rows[i].score)
            end
        end
    end
end
assert(total > 10000)
assert(Classes.dualWield("ROGUE") and not Classes.dualWield("DRUID"))
play("DRUID", "Alliance", 20)
for _, item in ipairs(Database.pool("Head")) do
    assert(item.level <= 20)
end
play("DRUID", "Alliance", 60)

-- Rank, upgrades and comparison.
local worn = { items = {}, plan = { Head = 280977, Shoulders = 280976, Chest = 280974 } }
for _, id in pairs(worn.plan) do
    worn.items[id] = Database.get(id)
end
local q = Outfit.wear(resto, worn.plan, worn.items)
local rate = Ranking.rate(resto, Database.get(280977))
-- Mana from Wrath is for Balance only.
eq(Scoring.effect(Database.get(249441), resto), 0)
assert(
    Scoring.effect(
        Database.get(249441),
        NS.specs.DRUID[1].role and { weights = NS.specs.DRUID[1].weights, role = "CASTER", adjustments = {} }
    )
            >= 0
        and Database.get(249441).effect.casterMp5 == 43.75
)
-- Drinking is no use in a fight.
assert(not Database.any(4696) and not next(Database.any(273137).effect or {}))
local list = Ranking.list(resto, "Head")
assert(
    rate.place > 1
        and rate.place <= rate.count
        and list[rate.place].item.id == 280977
        and rate.best == list[1]
        and rate.percent < 100
)
eq(Ranking.rate(resto, list[1].item).percent, 100)
eq(Ranking.rate(resto, list[1].item).place, 1)
local ups = Upgrades.list(q, "Head")
for i, u in ipairs(ups) do
    assert(u.item.id ~= 280977 and (i == 1 or ups[i - 1].delta >= u.delta))
end
-- Every item with a higher place is listed, even when it breaks a set that is worth more. The same goes for a
-- unique ring that is worn on the other hand.
do
    local key
    for k, n in pairs(Outfit.total(q).counts) do
        if n == 3 then key = k end
    end
    local before = resto.setPoints
    resto.setPoints = { [key] = { [3] = 1000 } }
    local set = Outfit.wear(resto, worn.plan, worn.items)
    local rows = Upgrades.list(set, "Shoulders")
    local at = Ranking.rate(resto, Database.get(280976)).place
    assert(at > 1 and #rows >= math.min(at - 1, 30))
    for _, u in ipairs(rows) do
        assert(u.delta < 0 and u.lost and u.score > Scoring.item(Database.get(280976), resto))
    end
    resto.setPoints = before
    local rings, unique = Ranking.list(resto, "Ring")
    for i, row in ipairs(rings) do
        if row.item.unique and not unique then unique = i end
    end
    local pair = { items = {}, plan = { ["Ring 1"] = rings[unique].item.id, ["Ring 2"] = rings[unique + 1].item.id } }
    for _, id in pairs(pair.plan) do
        pair.items[id] = Database.get(id)
    end
    local found = Upgrades.list(Outfit.wear(resto, pair.plan, pair.items), "Ring 2")
    assert(found[#found].item.id == rings[unique].item.id and found[#found].why)
end
local change, slot = Upgrades.best(q, Database.get(278940))
assert(slot == "Head")
eq(change.delta, Upgrades.evaluate(q, "Head", Database.get(278940)).delta)
assert(Upgrades.best(q, Database.get(280977)) == nil and select(2, Upgrades.best(q, Database.get(280977))) == "Head")
local parts, all = Scoring.parts(Database.get(280977), resto, "Head"), 0
for _, part in ipairs(parts) do
    all = all + part.points
end
assert(math.abs(all - Scoring.item(Database.get(280977), resto)) < 1 and parts[1].text == "34 Healing")
assert(Scoring.parts(Database.get(252561), resto, "Head")[2].text == "14 Spirit", "item stats, not points")
assert(#Database.search("blue dragon") >= 1 and #Database.search("no such item") == 0)

-- Bonuses that need a certain creature or place are shown, not scored. Chances the database keeps apart are read.
do
    local trophy = Database.any(278980)
    assert(
        trophy.note == "+33 Attack power vs Humanoids"
            and not trophy.stats.attackPower
            and Database.any(278203).note == "+22 Healing at night"
    )
    assert(
        Database.any(13255).stats.rangedHit == 3
            and Database.any(13965).stats.rangedCrit == 1
            and Database.any(13968).stats.spellCrit == 1
    )
    assert(
        Database.any(19120).side == "h"
            and Database.any(270275).side == "a"
            and not Database.any(13965).side
            and not Database.any(19970)
    )
    local all = { weights = { agility = 1 }, adjustments = {}, role = "RANGED" }
    assert(Scoring.effect(Database.any(17774), all) == 0)
    all.role = "TANK"
    assert(Scoring.effect(Database.any(17774), all) > 0, "only tanks are struck")
end
-- Hit and expertise stop at a cap.
do
    local function total(role, hit, two, extra)
        local item = { id = 1, slot = "Head", stats = { hit = hit } }
        local p = {
            weights = { hit = 10, expertise = 10 },
            role = role,
            adjustments = {},
            setPoints = {},
            items = {
                item,
                { id = 2, slot = "Main hand", oneHand = true, dps = 10, stats = {} },
                { id = 3, slot = "Off hand", dps = 10, stats = {} },
                { id = 4, slot = "Neck", stats = extra or {} },
            },
            plan = { Head = 1, Neck = 4 },
        }
        if two then
            p.plan["Main hand"], p.plan["Off hand"] = 2, 3
        end
        return Outfit.total(p).total
    end
    eq(total("RANGED", 7), 70)
    eq(total("RANGED", 12), 80)
    eq(total("CASTER", 12), 120)
    eq(total("CASTER", 20), 170)
    eq(total("MELEE", 12), 80)
    eq(total("MELEE", 12, true), 100)
    eq(total("MELEE", 40, true), 175)
    eq(total("RANGED", 7, false, { spellHit = 5 }), 70)
    eq(total("MELEE", 0, false, { expertise = 9 }), 65)
    eq(total("TANK", 0, false, { expertise = 9 }), 90)
    eq(total(nil, 30), 300)
end
-- Ready profiles are tied to the simulated character and the prices of their specialization.
do
    local db = SavedData.load({})
    Profiles.seed(db, "HUNTER")
    local found
    for _, p in pairs(db.profiles) do
        if p.specID == 2 then found = p end
    end
    assert(found.sim == "HUNTER2" and found.rankPrice == NS.specs.HUNTER[2].rankPrice and found.caps.hit == 8)
end
-- Talents that give hit leave less for gear to do. What nobody of the specialization wears is not offered.
do
    local function profile(class, i, extra)
        play(class, "Horde", 60)
        local s = NS.specs[class][i]
        return {
            weights = s.weights,
            role = s.role,
            sim = s.sim,
            caps = s.caps,
            weapon = s.weapon,
            rankPrice = s.rankPrice,
            adjustments = {},
            setPoints = {},
            items = {},
            plan = {},
        }
    end
    local survival = profile("HUNTER", 3)
    assert(
        Caps.of(survival, "hit") == 5
            and Caps.of(profile("HUNTER", 1), "hit") == 8
            and Caps.of(profile("MAGE", 3), "hit") == 4.5
            and Caps.of(profile("PRIEST", 2), "hit") == 17
    )
    for i = 1, 3 do
        local p = profile("HUNTER", i)
        for _, group in ipairs({
            "Head",
            "Neck",
            "Shoulders",
            "Back",
            "Chest",
            "Wrists",
            "Hands",
            "Waist",
            "Legs",
            "Feet",
            "Ring",
            "One-hand",
            "Two-hand",
            "Off hand",
        }) do
            for _, row in ipairs(Ranking.list(p, group)) do
                local s = row.item.stats
                assert(
                    row.item.classes or (s.strength or 0) <= math.max(s.agility or 0, s.intellect or 0),
                    "strength for a hunter: " .. row.item.name
                )
                assert(
                    row.item.classes or (s.healing or 0) <= math.max(s.agility or 0, (s.attackPower or 0) / 2),
                    "healing for a hunter: " .. row.item.name
                )
            end
        end
        for _, id in pairs(NS.Builds.get(p, "best").plan) do
            local s = Database.any(id).stats
            assert((s.strength or 0) <= (s.agility or 0), "BiS " .. id)
        end
    end
    assert(
        select(2, Suitability.check(survival, { slot = "Ring", stats = { strength = 16, agility = 14, hit = 1.6 } }))
            == "Made for strength users"
    )
    assert(
        select(2, Suitability.check(survival, { slot = "Main hand", stats = { healing = 184, crit = 1 } }))
            == "Made for spell power users"
    )
    -- Mutilate needs two daggers, and Fury two weapons.
    local plan = NS.Builds.get(profile("ROGUE", 1), "best").plan
    assert(Database.any(plan["Main hand"]).dagger and Database.any(plan["Off hand"]).dagger)
    plan = NS.Builds.get(profile("WARRIOR", 2), "best").plan
    assert(not Database.any(plan["Main hand"]).twoHand and plan["Off hand"])
    -- A slow weapon hits harder with the same damage per second.
    local ret = profile("PALADIN", 3)
    local function weapon(speed)
        return { id = 1, slot = "Main hand", twoHand = true, dps = 70, speed = speed, stats = {} }
    end
    eq(Scoring.item(weapon(3.5), ret) - Scoring.item(weapon(2.5), ret), 70 * 5.65)
    -- Measured effects and set bonuses count for those the simulator knows, and points of the user still win.
    local combat = profile("ROGUE", 2)
    eq(Scoring.effect(Database.any(17068), combat), 18.9 * 2.5)
    eq(Scoring.effect(Database.any(17068), combat, "Off hand"), 8.4 * 2.5)
    assert(Scoring.effect(Database.any(17067), combat) == 0, "a skeleton once in 15 minutes")
    local five = sets["Shadowcraft Armor"].bonuses[5]
    eq(SetBonuses.value(combat, "Shadowcraft Armor", 5, five), five.sim.ROGUE2 * 2.5)
    assert(five.sim.ROGUE2 > 20 and not SetBonuses.needsPoints(combat, "Shadowcraft Armor", 5, five))
    combat.setPoints["Shadowcraft Armor"] = { [5] = 7 }
    eq(SetBonuses.value(combat, "Shadowcraft Armor", 5, five), 7)
    local dal = sets["Dal'Rend's Arms"]
    eq(SetBonuses.calculated(combat, dal.bonuses[2]), 50)
    assert(sets["Devilsaur Armor"].bonuses[2].stats.hit == 2)
    assert(
        Scoring.item(Database.any(278615), profile("MAGE", 3))
            > Stats.score({ spellDamage = 29, intellect = 18, hit = 1 }, profile("MAGE", 3)),
        "spell piercing counts"
    )
    -- Fewer items to choose from never give a better outfit.
    local mm = profile("HUNTER", 2)
    local before = NS.Builds.get(mm, "best")
    local total, gone = before.total, 0
    local suits = Suitability.check
    for _, slot in ipairs({ "Ring 1", "Chest", "Waist" }) do
        Suitability.check = function(p, item, ...)
            if item.id == before.plan[slot] then return false end
            return suits(p, item, ...)
        end
        Cache.clear()
        gone = gone + 1
        assert(NS.Builds.get(mm, "best").total <= total + 0.01, "without " .. slot)
    end
    Suitability.check = suits
    Cache.clear()
    -- Profiles of older versions: weights that were left alone get the new values, changed ones stay.
    local t = SavedData.load({})
    Profiles.seed(t, "WARRIOR")
    for _, p in pairs(t.profiles) do
        if p.specID == 2 then
            local old = SavedData.oldWeights.WARRIOR.Fury
            for stat, n in pairs(old) do
                p.weights[stat] = n
            end
            p.weights.weaponDamage, p.weights.hit = nil, 40
            SavedData.load(t)
            assert(
                p.weights.weaponDps == 3.2 and p.weights.weaponDamage == 3.05 and p.weights.hit == 40,
                "kept what the user set"
            )
            p.weights.weaponDamage, p.weights.weaponDps = nil, 10
            SavedData.load(t)
            assert(p.weights.weaponDamage == 0 and p.weights.weaponDps == 10)
        end
    end
    play("DRUID", "Alliance", 60)
end
-- What a cap takes away has a reason, for the whole gear and for the item that causes it.
do
    local a, b = { id = 1, slot = "Head", stats = { hit = 7 } }, { id = 2, slot = "Neck", stats = { hit = 3 } }
    local p = {
        weights = { hit = 10 },
        role = "RANGED",
        adjustments = {},
        setPoints = {},
        items = { a, b },
        plan = {
            Head = 1,
            Neck = 2,
        },
    }
    local points, lines = Outfit.excess(p)
    eq(points, 20)
    assert(#lines == 1 and lines[1] == "Hit is over the cap: 10.0%, and 8% is enough. -20 points", lines[1])
    points, lines = Outfit.excess(p, "Neck")
    eq(points, 20)
    assert(lines[1]:find("with this item"))
    p.plan = { Head = 1 }
    points, lines = Outfit.excess(p)
    assert(points == 0 and #lines == 0)
end
-- Trinket effects of damage specializations come from the simulator, and what is at a cap counts less in lists.
do
    local spec = NS.specs.HUNTER[2]
    local p = {
        weights = spec.weights,
        role = spec.role,
        sim = spec.sim,
        rankPrice = spec.rankPrice,
        adjustments = {},
        setPoints = {},
    }
    local heart, prism = Database.any(22321), Database.any(278304)
    assert(
        spec.sim == "HUNTER2" and heart.sim.HUNTER2 > 10 and not NS.specs.DRUID[4].sim and not NS.specs.PRIEST[2].sim
    )
    eq(Scoring.effect(heart, p), heart.sim.HUNTER2 * spec.weights.effectDamage)
    assert(
        Scoring.item(prism, p) > Scoring.rank(prism, p)
            and Scoring.rank(heart, p) == Scoring.item(heart, p)
            and Scoring.rank(heart, p) > Scoring.rank(prism, p)
    )
    assert(
        Database.any(280032).unknown
            and not Scoring.isUnvalued(Database.any(280032), p)
            and Scoring.isUnvalued(Database.any(280032), { weights = {}, role = "HEALER", adjustments = {} })
    )
    p.adjustments[22321] = 3
    eq(Scoring.effect(heart, p), 3)
    assert(
        Database.any(10725).note:find("once in 30 minutes") and not Database.any(10725).sim,
        "a chicken is not there for every boss"
    )
end
-- Hunters shoot with bows, guns and crossbows, and only warriors, hunters and rogues hold two weapons.
do
    local spec = NS.specs.HUNTER[2]
    local p = { weights = spec.weights, role = spec.role, adjustments = {}, setPoints = {} }
    play("HUNTER", "Horde", 60)
    for _, row in ipairs(Ranking.list(p, "Relic")) do
        assert(not row.item.thrown)
    end
    for _, row in ipairs(Ranking.list(p, "Trinket")) do
        assert(row.item.side ~= "a")
    end
    assert(
        NS.Builds.get(p, "best").have.hit <= 8.5 and NS.Builds.get(p, "raw").have.hit > 8.5,
        "the best outfit respects the cap"
    )
    assert(Classes.dualWield("HUNTER") and not Classes.dualWield("SHAMAN"))
    -- Step by step gives the same outfits.
    local kinds = {}
    for _, kind in ipairs(NS.Builds.kinds) do
        kinds[kind] = NS.Builds.get(p, kind).total
    end
    Cache.clear()
    p.outfits = nil
    assert(not NS.Builds.isInBest(p, 13965))
    local steps = 0
    while not NS.Builds.step(p) do
        steps = steps + 1
        assert(steps < 2000)
    end
    for kind, n in pairs(kinds) do
        eq(NS.Builds.get(p, kind).total, n)
    end
    assert(steps > 5 and NS.Builds.isInBest(p, 13965))
    -- They are kept with the profile until a number changes.
    Cache.clear()
    assert(NS.Builds.allReady(p) and NS.Builds.isInBest(p, 13965))
    for kind, n in pairs(kinds) do
        assert(math.abs(NS.Builds.get(p, kind).total - n) < 0.001)
    end
    p.adjustments[13965] = 0
    Cache.clear()
    assert(not NS.Builds.allReady(p), "other points, another search")
    play("DRUID", "Alliance", 60)
end

-- One hand and off hand together against two-handed weapons, and shields for tanks.
do
    local function profile(class, i)
        play(class, "Alliance", 60)
        local spec = NS.specs[class][i]
        return { weights = spec.weights, role = spec.role, adjustments = {}, setPoints = {} }
    end
    for _, class in ipairs({ "PALADIN", "WARRIOR" }) do
        local i = class == "PALADIN" and 2 or 3
        local p = profile(class, i)
        assert(p.role == "TANK")
        assert(
            #Ranking.list(p, "Two-hand") == 0
                and #Ranking.list(p, "One-hand") > 20
                and #Ranking.list(p, "Off hand") > 20
        )
        for _, row in ipairs(Ranking.list(p, "Off hand")) do
            assert(row.item.shield)
        end
        for _, b in ipairs({ "best", "tier", "raw" }) do
            local plan = NS.Builds.get(p, b).plan
            assert(not Database.get(plan["Main hand"]).twoHand and Database.get(plan["Off hand"]).shield)
        end
        -- Whoever tanks with a two-handed weapon is shown the way back to a shield.
        local big
        for _, item in ipairs(Database.pool("Main hand")) do
            if item.twoHand and item.level > 50 then big = item end
        end
        local q = Outfit.wear(p, { ["Main hand"] = big.id })
        assert(Ranking.rate(p, big, "Main hand").place == nil and not Upgrades.best(Outfit.wear(p, {}), big))
        for _, u in ipairs(Upgrades.list(q, "Main hand")) do
            assert(not u.item.twoHand and u.with.shield)
        end
        for _, row in ipairs((SpecRanking.of(big))) do
            assert(row.spec.role ~= "TANK" or row.class == "DRUID")
        end
        assert(
            #Ranking.list(profile(class, class == "PALADIN" and 3 or 1), "Two-hand") > 20,
            "others keep two-handed weapons"
        )
    end
    assert(#Ranking.list(profile("DRUID", 4), "Two-hand") > 20, "bears have no shield")
    local p = profile("DRUID", 3)
    local staff, main, off =
        Ranking.list(p, "Two-hand")[1], Ranking.list(p, "One-hand")[1], Ranking.list(p, "Off hand")[1]
    local pair = main.score + off.score
    local rate = Ranking.rate(p, staff.item, "Main hand")
    assert(pair > staff.score and rate.place == 2 and rate.best.off == off.item)
    eq(rate.percent, staff.score / pair * 100)
    local q = Outfit.wear(p, { ["Main hand"] = staff.item.id })
    local up = Upgrades.list(q, "Main hand")[1]
    assert(up.item == main.item and up.with == off.item)
    eq(up.delta, pair - staff.score)
    up = Upgrades.list(q, "Off hand")[1]
    assert(up.item == off.item and up.with == main.item)
    eq(up.delta, pair - staff.score)
    q = Outfit.wear(p, { ["Main hand"] = main.item.id, ["Off hand"] = off.item.id })
    eq(Upgrades.evaluate(q, "Main hand", staff.item).delta, staff.score - pair)
    for _, row in ipairs((SpecRanking.of(staff.item))) do
        if row.class == "DRUID" and row.spec.name == "Restoration" then
            assert(row.place == 2)
            eq(row.percent, staff.score / pair * 100)
        end
    end
    play("DRUID", "Alliance", 60)
end

-- No one-handed weapon is the best for those who need a two-handed one, in tooltips and on the Gear page.
do
    local function specsOf(id)
        local out = {}
        for _, row in ipairs((SpecRanking.of(Database.any(id)))) do
            out[row.class .. row.spec.name] = row.place
        end
        return out
    end
    play("PALADIN", "Alliance")
    local ret = Profiles.fromSpec(NS.specs.PALADIN[3])
    for i = 1, 3 do
        local axe, staff = Ranking.list(ret, "One-hand")[i].item, Ranking.list(ret, "Two-hand")[i].item
        assert(not specsOf(axe.id).PALADINRetribution and specsOf(staff.id).PALADINRetribution == i)
        assert(
            Ranking.rate(ret, axe).place > 20
                and Ranking.rate(ret, axe).percent < 90
                and Ranking.rate(ret, staff).place == i
        )
    end
    play("WARRIOR", "Alliance")
    assert(
        Ranking.rate(
            Profiles.fromSpec(NS.specs.WARRIOR[2]),
            Ranking.list(Profiles.fromSpec(NS.specs.WARRIOR[2]), "One-hand")[1].item
        ).place == 1
    )
    play("DRUID", "Alliance")
end

-- Outfits: nothing beats the best one, the T1 one has the whole bonus, and the raw one ignores sets.
do
    local B = NS.Builds
    local function check(p, class)
        local best, tier, raw = B.get(p, "best"), B.get(p, "tier"), B.get(p, "raw")
        assert(
            best.percent == 100
                and tier.total <= best.total + 0.01
                and raw.total <= best.total + 0.01
                and raw.raw >= best.raw - 0.01,
            class
        )
        assert(
            tier.counts[tier.set] >= tier.need and sets[tier.set].tier == "T1" and SetBonuses.suits(p, sets[tier.set])
        )
        for _, b in ipairs({ best, tier, raw }) do
            local q = Outfit.wear(p, b.plan)
            assert(#Outfit.total(q).invalid == 0 and b.plan.Head and b.plan["Main hand"] and b.plan["Trinket 2"])
        end
        -- No single change improves it.
        local q = Outfit.wear(p, best.plan)
        for _, s in ipairs(Slots.list) do
            local up = Upgrades.list(q, s.name)[1]
            assert(not up or up.why or up.delta <= 0.05, class .. " " .. s.name)
        end
        return best, tier, raw
    end
    for class, specs in pairs(NS.specs) do
        play(class, "Horde", 60)
        for _, spec in ipairs(specs) do
            check({
                weights = spec.weights,
                role = spec.role,
                sim = spec.sim,
                caps = spec.caps,
                weapon = spec.weapon,
                rankPrice = spec.rankPrice,
                adjustments = {},
                setPoints = {},
                items = {},
                plan = {},
            }, class .. spec.name)
        end
    end
    play("DRUID", "Alliance", 60)
    -- Points for the T1 bonus make it the goal; the best shoulders alone are then not the best for you.
    local spec = NS.specs.DRUID[3]
    local p = {
        weights = spec.weights,
        role = spec.role,
        adjustments = {},
        setPoints = { ["Grovekeeper Raiment"] = { [5] = 500 } },
        items = {},
        plan = {},
    }
    local best, tier = check(p, "points")
    assert(
        best.total == tier.total
            and best.counts["Grovekeeper Raiment"] >= 5
            and B.isInBest(p, best.plan.Head)
            and not B.isInBest(p, 1)
    )
    assert(not best.plan.Relic, "no relic helps this healer")
    -- Three sets at once.
    p = { weights = spec.weights, role = spec.role, adjustments = {}, items = {}, plan = {}, setPoints = {} }
    local n = 0
    SetBonuses.each(function(key, set)
        if set.tier and set.bonuses[2] and SetBonuses.suits(p, set) and n < 3 then
            n = n + 1
            p.setPoints[key] = { [2] = 300 }
        end
    end)
    assert(n == 3 and check(p, "three sets").bonus >= 900)
    play("DRUID", "Alliance", 20)
    assert(B.get(p, "best") and not B.get(p, "tier"))
    play("DRUID", "Alliance", 60)
end

-- Which specializations want an item.
local wants, group = SpecRanking.of(Database.any(252561))
assert(
    group == "Head"
        and wants[1].class == "DRUID"
        and wants[1].spec.name == "Restoration"
        and wants[1].place == 1
        and SpecRanking.isBest(group, 1)
)
for i, w in ipairs(wants) do
    assert(w.place <= 10 and (i == 1 or wants[i - 1].place <= w.place))
    assert(Classes.canUse(w.class, Database.any(252561)))
end
assert(#SpecRanking.of(Database.any(7922)) == 0)
eq(wants[1].percent, 100)
for _, w in ipairs(wants) do
    assert(w.percent > 0 and w.percent <= 100 and (w.place > 1 or w.percent == 100))
end
local covered = {}
for id, item in pairs(Database.all()) do
    for _, w in ipairs(SpecRanking.of(item)) do
        if w.place == 1 then covered[w.class .. w.spec.name] = (covered[w.class .. w.spec.name] or 0) + 1 end
    end
end
for class, list in pairs(NS.specs) do
    for _, spec in ipairs(list) do
        assert((covered[class .. spec.name] or 0) >= 13, class .. spec.name)
    end
end
while SpecRanking.prepare() do
end

-- Every specialization of the class has a profile, and talents choose the active one.
do
    local t = SavedData.load(nil)
    local function active(group) return TalentProfiles.active(t, "d", "DRUID", group).name end
    local function follow(tree) return TalentProfiles.follow(t, "d", { tree }, 1) end
    Profiles.seed(t, "DRUID")
    Profiles.seed(t, "MAGE")
    local names = {}
    for _, k in ipairs(Profiles.visible(t, "DRUID", "d")) do
        names[#names + 1] = t.profiles[k].name
    end
    assert(table.concat(names, ",") == "Balance,Feral,Resto,Bear", table.concat(names, ","))
    follow(2)
    assert(active() == "Feral")
    follow(3)
    assert(active() == "Resto")
    -- The user can pick another profile for the primary or the secondary talents, or go back to the automatic one.
    local bear, cat = "spec-11-4", "spec-11-2"
    TalentProfiles.follow(t, "d", { 3, 2 }, 1)
    assert(active(1) == "Resto" and active(2) == "Feral")
    TalentProfiles.assign(t, "d", "DRUID", 2, bear)
    assert(active() == "Resto" and active(2) == "Bear" and select(3, TalentProfiles.active(t, "d", "DRUID", 2)))
    assert(
        TalentProfiles.follow(t, "d", { 3, 2 }, 2)
            and active() == "Bear"
            and not TalentProfiles.follow(t, "d", { 3, 2 }, 2)
    )
    TalentProfiles.assign(t, "d", "DRUID", 1, "spec-11-1")
    assert(active(1) == "Balance" and active() == "Bear")
    TalentProfiles.assign(t, "d", "DRUID", 1, nil)
    assert(active(1) == "Resto" and not select(3, TalentProfiles.active(t, "d", "DRUID", 1)))
    TalentProfiles.assign(t, "d", "DRUID", 2, cat)
    assert(active(2) == "Feral")
    -- A pick ends when the talents of the group change to another tree; unreadable talents change nothing.
    TalentProfiles.assign(t, "d", "DRUID", 1, bear)
    TalentProfiles.follow(t, "d", {}, 1)
    assert(active(1) == "Bear")
    TalentProfiles.follow(t, "d", { 1, 2 }, 1)
    assert(active(1) == "Balance")
    TalentProfiles.follow(t, "d", { 3, 2 }, 1)
    assert(active() == "Resto")
    -- A specialization keeps at least one profile, whichever it is.
    for _, k in ipairs(Profiles.visible(t, "DRUID", "d")) do
        assert(not Profiles.canRemove(t, k, "DRUID"))
    end
    local own, key = Profiles.create(t, "d", NS.specs.DRUID[2], "Feral", "DRUID")
    assert(active(2) == "Feral" and active(1) == "Resto")
    TalentProfiles.assign(t, "d", "DRUID", 2, nil)
    assert(select(2, TalentProfiles.active(t, "d", "DRUID", 2)) == key)
    assert(own.name == "Feral" and own.weights ~= NS.specs.DRUID[2].weights)
    assert(Profiles.canRemove(t, key, "DRUID") and Profiles.canRemove(t, cat, "DRUID"))
    Profiles.remove(t, cat)
    assert(not Profiles.canRemove(t, key, "DRUID"))
    Profiles.seed(SavedData.load(t), "DRUID")
    assert(not t.profiles[cat] and #Profiles.visible(t, "DRUID", "d") == 4)
    t.profiles[key] = nil
    Profiles.seed(t, "DRUID")
    assert(t.profiles[cat], "a missing specialization comes back")
    local _, empty = Profiles.create(t, "d", nil, "Empty", "DRUID")
    assert(Profiles.canRemove(t, empty, "DRUID"))
end

-- Set bonuses and points.
local function view() return Outfit.wear(resto, resto.plan) end
local function sum() return Outfit.total(view()) end
resto.plan = { Head = 280977, Shoulders = 280976, Chest = 280974, Hands = 280965 }
eq(sum().bonus, 41)
resto.setPoints[GROVE] = { [5] = 60 }
local e = Outfit.change(view(), { ["Legs"] = Database.any(280971) })
eq(e.bonusDelta, 60)
assert(e.valid)
resto.plan = e.plan
eq(sum().bonus, 101)
e = Outfit.change(view(), { ["Head"] = Database.any(278318) })
eq(e.bonusDelta, -60)
assert(#e.lost == 1 and e.lost[1] == 5 and not e.lost.open and not e.gained)
-- The user's number replaces the calculated one; without it the weights decide again.
resto.setPoints[GROVE][4] = 30
eq(SetBonuses.value(resto, GROVE, 4, sets[GROVE].bonuses[4]), 30)
resto.setPoints[GROVE][4] = nil
eq(SetBonuses.value(resto, GROVE, 4, sets[GROVE].bonuses[4]), 26)
do
    local robe = Database.any(18371)
    eq(Scoring.effect(robe, resto), 14.88 * 2 - 17.14 * 0.7)
    local before = Scoring.item(robe, resto)
    resto.adjustments[18371] = 5
    eq(Scoring.item(robe, resto), before - (14.88 * 2 - 17.14 * 0.7) + 5)
    resto.adjustments[18371] = nil
    -- Points from version 3 were added on top, so the total stays the same.
    local t = SavedData.load(nil)
    local p = t.profiles["spec-11-3"]
    t.version = 3
    p.setPoints[GROVE] = { [2] = 0, [4] = 4, [5] = 60 }
    SavedData.load(t)
    assert(p.setPoints[GROVE][2] == nil and p.setPoints[GROVE][4] == 30 and p.setPoints[GROVE][5] == 60)
end
-- Breaking a bonus that has no points yet is still reported.
resto.setPoints = {}
e = Outfit.change(view(), { ["Head"] = Database.any(278318) })
eq(e.bonusDelta, 0)
assert(e.lost[1] == 5 and e.lost.open)
resto.setPoints[GROVE] = { [5] = 60 }
-- Bonuses that work by chance count with their average; resistances never ask for points.
local wild = sets["Wildheart Raiment"]
eq(SetBonuses.value(resto, "Wildheart Raiment", 5, wild.bonuses[5]), 33.4)
eq(sets["The Elements"].bonuses[5].effect.healing, 10.8)
assert(not next(sets["The Elements"].bonuses[5].stats or {}))
assert(
    not SetBonuses.needsPoints(resto, "Wildheart Raiment", 2, wild.bonuses[2])
        and SetBonuses.needsPoints(resto, GROVE, 3, sets[GROVE].bonuses[3])
)
-- Damage of item effects counts for those who can set it off.
local prism = Database.any(278304)
eq(Stats.score(prism.effect, NS.specs.MAGE[3]), 6.77 * 1.45)
eq(Stats.score(prism.effect, NS.specs.WARRIOR[1]), 0)
eq(Stats.score(Database.any(17068).effect, NS.specs.WARRIOR[1]), 4.67 * 3)
assert(not Database.any(17068).unknown)
assert(
    not Database.any(278990).unknown
        and not Database.any(278990).effect
        and Database.any(278990).note == "Its effect works on Demons only"
)
resto.weights.spirit = 2
eq(sum().bonus, 106)
resto.weights.spirit = 1.5
resto.plan["Ring 1"] = 275983
assert(not Outfit.change(view(), { ["Ring 2"] = Database.any(275979) }).valid)

-- Only what is worn counts.
local two = { id = 1, name = "Two", slot = "Main hand", twoHand = true, stats = { healing = 50 } }
local one = { id = 2, name = "One", slot = "Main hand", oneHand = true, dps = 10, stats = { healing = 5 } }
local off = { id = 3, name = "Off", slot = "Off hand", stats = { healing = 7 } }
local equip = { items = { [2] = one, [3] = off }, plan = { ["Main hand"] = 2, ["Off hand"] = 3 } }
local r = Profiles.create(db, "x", NS.specs.DRUID[3], "R", "DRUID")
eq(Outfit.total(Outfit.wear(r, equip.plan, equip.items)).total, 12)
r.plan = { Head = 278940 }
eq(Outfit.total(Outfit.wear(r, equip.plan, equip.items)).total, 12)
SavedData.load(db)
assert(not r.plan, "items tried on in older versions are gone")
eq(Scoring.item(one, fury, "Main hand"), 32)
eq(Scoring.item(one, fury, "Off hand"), 46.4)
Context.dualWield = false
assert(not Slots.fits(one, "Off hand"))
Context.dualWield = true
assert(Slots.fits(one, "Off hand") and not Slots.fits(two, "Off hand"))

-- Tooltip parsing.
local s, dps = Parser.stats({
    "+14 Spirit",
    "+10 Stamina",
    "(45.0 damage per second)",
    "Equip: Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects.",
    "Equip: Restores 6 mana per 5 sec.",
    "Equip: Improves your chance to get a critical strike by 1.0%.",
    "Equip: Improves your chance to get a critical strike with spells by 2%.",
    "Equip: Improves your chance to hit with ranged weapons by 3%.",
    "Equip: Increases your attack speed and casting speed by 1%.",
    "Equip: Increases damage done by Shadow spells and effects by up to 20.",
    "Equip: +24 Attack Power.",
    "Equip: +36 Attack Power against Demons.",
    "Use: Increases attack power by 200 for 20 sec.",
    "Equip: Improves your chance to get a critical strike with all Shock spells by 2%.",
    "Wildheart Raiment (1/8)",
    "(2) Set : Increases Spirit by 10.",
})
for k, v in pairs({
    healing = 33,
    spellDamage = 11,
    spirit = 14,
    stamina = 10,
    mp5 = 6,
    crit = 1,
    spellCrit = 2,
    rangedHit = 3,
    haste = 1,
    shadowDamage = 20,
    attackPower = 24,
}) do
    eq(s[k] or 0, v, k)
end
eq(dps, 45)
eq(Parser.stats({ "Increases Spirit by 10." }).spirit, 10)
eq(Parser.stats({ "Increases Defense by 7." }).defense, 7)
local both = Parser.stats({ "Increases damage and healing done by magical spells and effects by up to 18." })
eq(both.healing, 18)
eq(both.spellDamage, 18)
assert(Parser.stats({ "Reduces the cooldown of your Swiftmend spell by 3.0 sec." }) == nil)
eq(Stats.score({ spellCrit = 1 }, fury), 0)
assert(Stats.score({ meleeCrit = 1 }, fury) > 0)
assert(NS.ItemReader.id("|Hitem:14553:0:0|h[Sash of Mercy]|h") == 14553 and NS.ItemReader.id("text") == nil)

-- Unknown sets are learned, built-in ones are not duplicated.
SavedData.db = db
NS.LearnedSets.learn(5, { "Test Set (0/2)", "(2) Set: +24 Attack Power." })
eq(db.sets["Test Set"].bonuses[2].stats.attackPower, 24)
NS.LearnedSets.learn(6, { GROVE .. " (0/6)", "(2) Set: x" })
assert(not db.sets[GROVE])

-- Version 1 data: edits survive, untouched seeds are hidden, zero weights get defaults.
local function v1(weights, plan, points)
    return {
        name = "Old",
        phase = "Tier 1",
        weights = weights,
        items = { [7] = { id = 7, name = "Kept", slot = "Head", stats = {} } },
        plan = plan,
        adjustments = {},
        sets = {
            [GROVE] = {
                class = "Druid",
                mode = "cumulative",
                members = { [280977] = true },
                bonuses = { [2] = { stats = { spirit = 10 } }, [5] = { points = points } },
            },
            ["My Set"] = {
                class = "Mage",
                members = { [9] = true },
                bonuses = { [2] = { points = 12, label = "Mine" } },
            },
        },
    }
end
local seed = { healing = 1, spirit = 1.5, mp5 = 2, intellect = 0.7, stamina = 0.2, crit = 10, haste = 7, armor = 0 }
local edited = Util.copy(seed)
edited.spirit = 3
local old = {
    version = 1,
    active = "tier-1",
    nextID = 4,
    profiles = {
        ["pre-raid"] = v1(Util.copy(seed), {}, 0),
        ["tier-1"] = v1(edited, { Head = 280977 }, 75),
        ["custom-3"] = v1(Util.copy(seed), {}, 0),
        ["spec-MAGE-Fire"] = {
            name = "MAGE / Fire",
            class = "MAGE",
            spec = "Fire",
            weights = { healing = 0 },
            items = {},
            plan = {},
            adjustments = {},
            sets = {},
        },
        ["spec-MAGE-Frost"] = {
            name = "MAGE / Frost",
            class = "MAGE",
            spec = "Frost",
            weights = { frostDamage = 4 },
            items = {},
            plan = {},
            adjustments = {},
            sets = {},
        },
    },
}
-- Seeds with user points on any set count as edited, so clear the custom one here.
old.profiles["pre-raid"].sets["My Set"] = nil
old = SavedData.load(old)
assert(
    old.version == 8
        and not old.profiles["pre-raid"]
        and old.profiles["tier-1"].class == "DRUID"
        and old.profiles["custom-3"]
)
eq(old.profiles["tier-1"].weights.spirit, 3)
eq(old.profiles["tier-1"].setPoints[GROVE][5], 75)
eq(old.profiles["custom-3"].setPoints["My Set"][2], 12)
assert(old.sets["My Set"].members[9] and old.sets["My Set"].class == "MAGE")
assert(not old.profiles["spec-8-2"])
eq(old.profiles["spec-8-3"].weights.frostDamage, 4)
assert(old.profiles["spec-8-3"].name == "Frost" and not old.profiles["spec-8-3"].spec)
eq(old.profiles["spec-11-3"].weights.spirit, 1.5)
assert(select(2, TalentProfiles.active(old, "me", "DRUID")) == "tier-1", "keeps the active profile")

-- Version 2 data: untouched spec profiles go, changed ones stay, edits to Restoration move to Resto.
local v2 = {
    version = 2,
    nextID = 2,
    sets = {},
    chars = { a = { profile = "spec-DRUID-Restoration", auto = true }, b = { profile = "spec-MAGE-Fire", auto = true } },
    profiles = {},
}
for class, list in pairs(NS.specs) do
    for i, spec in ipairs(list) do
        v2.profiles["spec-" .. class .. "-" .. spec.name] = {
            name = spec.name,
            class = class,
            spec = spec.name,
            order = i,
            role = spec.role,
            weights = Util.copy(spec.weights),
            items = {},
            plan = {},
            adjustments = {},
            setPoints = {},
        }
    end
end
v2.profiles["spec-DRUID-Restoration"].weights.spirit = 2
v2.profiles["spec-DRUID-Restoration"].adjustments[19288] = 5
v2.profiles["spec-DRUID-Bear"].setPoints[GROVE] = { [2] = 1 }
v2 = SavedData.load(v2)
local count2 = 0
for _ in pairs(v2.profiles) do
    count2 = count2 + 1
end
eq(count2, 2)
local kept, keptKey = TalentProfiles.active(v2, "a", "DRUID")
assert(
    keptKey == "spec-11-3"
        and kept.name == "Resto"
        and math.abs(kept.adjustments[19288] - 5 - Stats.score(Database.any(19288).effect, kept)) < 0.001
)
eq(kept.weights.spirit, 2)
assert(TalentProfiles.active(v2, "b", "MAGE") == nil and v2.profiles["spec-11-4"].name == "Bear")

local function ready(class, i)
    play(class, "Horde", 60)
    local spec, copy = NS.specs[class][i], { adjustments = {}, setPoints = {} }
    for _, field in ipairs({ "role", "sim", "caps", "weapon" }) do
        copy[field] = spec[field]
    end
    copy.class, copy.specID, copy.name, copy.weights = class, spec.id, spec.name, Util.copy(spec.weights)
    return copy
end

-- What kind of weapon it is matters: effects are measured for each hand, and only staves take the scrolls of mages.
do
    local fury, fire = ready("WARRIOR", 2), ready("MAGE", 2)
    local sword = Database.any(276786)
    assert(Scoring.item(sword, fury, "Off hand") < Scoring.item(sword, fury, "Main hand"))
    local staff = { dps = 1, staff = true, stats = {} }
    eq(Scoring.item(staff, fire, "Main hand") - Scoring.item({ dps = 1, stats = {} }, fire, "Main hand"), 20)
end

-- Version 7 data: the ready Restoration profile gets its shorter name, names the user gave stay.
for before, after in pairs({ ["Resto Druid"] = "Resto", ["My trees"] = "My trees" }) do
    local v7 = SavedData.load({
        version = 7,
        profiles = { ["spec-11-3"] = { name = before, class = "DRUID", specID = 3, weights = {} } },
    })
    assert(v7.profiles["spec-11-3"].name == after)
end

-- Version 5 data: Destruction gets its corrected weights, but only where nobody changed them.
do
    local data = ready("WARLOCK", 3)
    data.weights.fireDamage, data.weights.shadowDamage, data.weights.intellect = 0.23, 0.73, 0.5
    local v5 = SavedData.load({ version = 5, nextID = 1, sets = {}, profiles = { mine = data } })
    eq(v5.profiles.mine.weights.fireDamage, 0.67)
    eq(v5.profiles.mine.weights.shadowDamage, 0.33)
    eq(v5.profiles.mine.weights.intellect, 0.5)
end
print("All core tests passed.")
