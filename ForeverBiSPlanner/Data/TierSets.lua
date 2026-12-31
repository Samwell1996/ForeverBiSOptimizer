local _, NS = ...
-- T0, T0.5 and T1 item sets of WoW Forever 1.60.1 (names, item IDs and bonus text are game data).
-- Thresholds were checked against the client's ItemSetSpell table, see README "Data references".
local SetCatalog = NS.SetCatalog

-- The last argument has the pieces to show per role, in the order of SetCatalog.
local function add(name, class, tier, _, members, bonuses, shown)
    SetCatalog.add(name, {
        class = class,
        tier = tier,
        members = members,
        bonuses = bonuses,
        shown = SetCatalog.bySlot(tier, shown),
    })
end

-- name, class, tier, set ID, member IDs, bonuses, pieces to show per role
add("Dreadmist Raiment", "WARLOCK", "T0", 183, { 16698, 16699, 16700, 16701, 16702, 16703, 16704, 16705 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18." },
    [4] = {
        "When struck in combat has a 2% chance of causing the attacker to flee in terror for 2 sec. Can only occur once every 60 sec.",
    },
    [5] = { "Your spellcasts have a 5% chance to heal you for 270 to 330." },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16698, 16701, 16700, 16703, 16705, 16702, 16699, 16704 } })
add("Vestments of the Devout", "PRIEST", "T0", 182, { 16690, 16691, 16692, 16693, 16694, 16695, 16696, 16697 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18." },
    [4] = {
        "When struck in combat has a 2% chance of shielding the wearer in a protective shield which will absorb 488 damage. Can only occur once every 60 sec.",
    },
    [5] = { "Your spellcasts have a 5% chance to energize you for 200 mana." },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16693, 16695, 16690, 16697, 16692, 16696, 16694, 16691 } })
add("Magister's Regalia", "MAGE", "T0", 181, { 16682, 16683, 16684, 16685, 16686, 16687, 16688, 16689 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18." },
    [4] = {
        "When struck in combat has a 2% chance of freezing the attacker in place for 3 sec. Can only occur once every 60 sec.",
    },
    [5] = { "Your spellcasts have a 5% chance to energize you for 200 mana." },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16686, 16689, 16688, 16683, 16684, 16685, 16687, 16682 } })
add("Shadowcraft Armor", "ROGUE", "T0", 184, { 16707, 16708, 16709, 16710, 16711, 16712, 16713, 16721 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "+30 Attack Power." },
    [4] = {
        "When struck in combat, has a 5% chance to remove a Snare effect from yourself. Can only occur once every 60 sec.",
    },
    [5] = { "Chance on melee attack to restore 20 Energy." },
    [6] = { "Restores 15 health per 5 sec." },
}, { ANY = { 16707, 16708, 16721, 16710, 16712, 16713, 16709, 16711 } })
add("Wildheart Raiment", "DRUID", "T0", 185, { 16706, 16714, 16715, 16716, 16717, 16718, 16719, 16720 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18.", "+30 Attack Power." },
    [4] = {
        "When struck in combat, has a 5% chance to increase your movement speed by 10% for 8 sec. Can only occur once every 60 sec.",
    },
    [5] = {
        "Chance on spellcast to restore 200 Mana, on melee attack to regenerate 20 Energy over 5 sec, and when struck by a melee attack to generate 10 Rage.",
    },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16720, 16718, 16706, 16714, 16717, 16716, 16719, 16715 } })
add("Beaststalker Armor", "HUNTER", "T0", 186, { 16674, 16675, 16676, 16677, 16678, 16679, 16680, 16681 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "+30 Attack Power." },
    [4] = {
        "When struck in combat, has a 8% chance to remove a Root effect from yourself. Can only occur once every 60 sec.",
    },
    [5] = { "Your melee and ranged autoattacks have a 5% chance to energize you for 200 mana." },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16677, 16679, 16674, 16681, 16676, 16680, 16678, 16675 } })
add("Battlegear of Valor", "WARRIOR", "T0", 189, { 16730, 16731, 16732, 16733, 16734, 16735, 16736, 16737 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "+15 Strength." },
    [4] = {
        "When struck in combat, has a 10% chance to remove a Disarm effect from yourself. Can only occur once every 60 sec.",
    },
    [5] = { "Chance on melee attack to heal for 88 to 132 and generate 10 Rage" },
    [6] = { "Restores 15 health per 5 sec." },
}, { ANY = { 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734 } })
add("The Elements", "SHAMAN", "T0", 187, { 16666, 16667, 16668, 16669, 16670, 16671, 16672, 16673 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18." },
    [4] = {
        "When struck in melee combat, has a 5% chance of Disarming the attacker for 4 sec. Can only occur once every 60 sec.",
    },
    [5] = {
        "Chance on melee autoattack and spellcast to increase your damage and healing done by magical spells and effects by up to 65 for 10 sec.",
    },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16667, 16669, 16666, 16671, 16672, 16673, 16668, 16670 } })
add("Lightforge Armor", "PALADIN", "T0", 188, { 16722, 16723, 16724, 16725, 16726, 16727, 16728, 16729 }, {
    [2] = { "+8 All Resistances." },
    [3] = { "Increases damage and healing done by magical spells and effects by up to 18." },
    [4] = {
        "When struck by a harmful spell, has a 7% chance of Silencing the caster for 3 sec. Can only occur once every 60 sec.",
    },
    [5] = {
        "Chance on melee autoattack and spellcast to increase your damage and healing done by magical spells and effects by up to 65 for 10 sec.",
    },
    [6] = { "Restores 8 mana per 5 sec." },
}, { ANY = { 16727, 16729, 16726, 16722, 16724, 16723, 16728, 16725 } })
add("Deathmist Raiment", "WARLOCK", "T0.5", 1681, {
    226905,
    226906,
    226907,
    226908,
    226909,
    226910,
    226911,
    226912,
    226913,
    226914,
    226915,
    226916,
    226917,
    226918,
    226919,
    226920,
    226921,
    226922,
    226923,
    226924,
    226925,
    226926,
    226927,
    226928,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = { "Your spellcasts have a 5% chance to heal you for 270 to 330." },
    [5] = {
        "When struck in combat has a 2% chance of causing the attacker to flee in terror for 2 sec. Can only occur once every 60 sec.",
    },
    [6] = { "Increases damage and healing done by magical spells and effects by up to 23." },
}, { ANY = { 226909, 226912, 226906, 226907, 226911, 226905, 226910, 226908 } })
add("Vestments of the Virtuous", "PRIEST", "T0.5", 1675, {
    226945,
    226946,
    226947,
    226948,
    226949,
    226950,
    226951,
    226952,
    226953,
    226954,
    226955,
    226956,
    226957,
    226958,
    226959,
    226960,
    226961,
    226962,
    226963,
    226964,
    226965,
    226966,
    226967,
    226968,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = { "Your spellcasts have a 5% chance to energize you for 200 mana." },
    [5] = {
        "When struck in combat has a 2% chance of shielding the wearer in a protective shield which will absorb 488 damage. Can only occur once every 60 sec.",
    },
    [6] = { "Increases damage and healing done by magical spells and effects by up to 23." },
}, {
    HEALER = { 226947, 226951, 226945, 226949, 226950, 226948, 226946, 226952 },
    CASTER = { 226957, 226955, 226960, 226953, 226958, 226954, 226956, 226959 },
})
add("Sorcerer's Regalia", "MAGE", "T0.5", 1671, {
    226929,
    226930,
    226931,
    226932,
    226933,
    226934,
    226935,
    226936,
    226937,
    226938,
    226939,
    226940,
    226941,
    226942,
    226943,
    226944,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = { "Your spellcasts have a 5% chance to energize you for 200 mana." },
    [5] = {
        "When struck in combat has a 2% chance of freezing the attacker in place for 3 sec. Can only occur once every 60 sec.",
    },
    [6] = { "Increases damage and healing done by magical spells and effects by up to 23." },
}, { ANY = { 226935, 226936, 226932, 226929, 226930, 226934, 226933, 226931 } })
add("Darkmantle Armor", "ROGUE", "T0.5", 1676, {
    226825,
    226826,
    226827,
    226828,
    226829,
    226830,
    226831,
    226832,
    226835,
    226836,
    226837,
    226838,
    226840,
    226841,
    226842,
    226843,
    226845,
    226846,
    226847,
    226848,
    226849,
    226850,
    226851,
    226852,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 15 health per 5 sec." },
    [4] = { "Chance on melee attack to restore 20 Energy." },
    [5] = {
        "When struck in combat, has a 5% chance to remove a Snare effect from yourself. Can only occur once every 60 sec.",
    },
    [6] = { "+40 Attack Power." },
}, { ANY = { 226829, 226826, 226825, 226830, 226828, 226832, 226827, 226831 } })
add("Feralheart Raiment", "DRUID", "T0.5", 1667, {
    226772,
    226773,
    226774,
    226775,
    226776,
    226777,
    226778,
    226779,
    226780,
    226781,
    226782,
    226783,
    226784,
    226785,
    226786,
    226787,
    226788,
    226789,
    226790,
    226791,
    226792,
    226793,
    226794,
    226795,
    226796,
    226797,
    226798,
    226799,
    226801,
    226802,
    226803,
    226804,
    226815,
    226816,
    226817,
    226818,
    226819,
    226820,
    226821,
    226822,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = {
        "Chance on spellcast to restore 200 Mana, on melee attack to regenerate 20 Energy over 5 sec, and when struck by a melee attack to generate 10 Rage.",
    },
    [5] = {
        "When struck in combat, has a 5% chance to increase your movement speed by 10% for 8 sec. Can only occur once every 60 sec.",
    },
    [6] = { "+40 Attack Power.", "Increases damage and healing done by magical spells and effects by up to 23." },
}, {
    HEALER = { 226786, 226785, 226783, 226782, 226784, 226780, 226787, 226781 },
    TANK = { 226801, 226798, 226804, 226796, 226802, 226797, 226799, 226803 },
    CASTER = { 226773, 226778, 226776, 226775, 226777, 226772, 226779, 226774 },
    MELEE = { 226792, 226790, 226795, 226788, 226793, 226789, 226791, 226794 },
})
add("Beastmaster Armor", "HUNTER", "T0.5", 1669, {
    226881,
    226882,
    226883,
    226884,
    226885,
    226886,
    226887,
    226888,
    226889,
    226890,
    226891,
    226892,
    226893,
    226894,
    226895,
    226896,
    226897,
    226898,
    226899,
    226900,
    226901,
    226902,
    226903,
    226904,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = { "Your melee and ranged autoattacks have a 5% chance to energize you for 200 mana." },
    [5] = {
        "When struck in combat, has a 8% chance to remove a Root effect from yourself. Can only occur once every 60 sec.",
    },
    [6] = { "+40 Attack Power." },
}, { ANY = { 226887, 226884, 226886, 226885, 226883, 226888, 226882, 226881 } })
add("Battlegear of Heroism", "WARRIOR", "T0.5", 1778, {
    226857,
    226858,
    226859,
    226860,
    226861,
    226862,
    226863,
    226864,
    226865,
    226866,
    226867,
    226868,
    226869,
    226870,
    226871,
    226872,
    226873,
    226874,
    226875,
    226876,
    226877,
    226878,
    226879,
    226880,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 15 health per 5 sec." },
    [4] = { "Chance on melee attack to heal for 88 to 132 and generate 10 Rage" },
    [5] = {
        "When struck in combat, has a 10% chance to remove a Disarm effect from yourself. Can only occur once every 60 sec.",
    },
    [6] = { "+20 Strength." },
}, {
    MELEE = { 226860, 226858, 226862, 226863, 226861, 226864, 226859, 226857 },
    TANK = { 226869, 226867, 226872, 226865, 226870, 226866, 226868, 226871 },
})
add("The Five Thunders", "SHAMAN", "T0.5", 1679, {
    227001,
    227002,
    227003,
    227004,
    227005,
    227006,
    227007,
    227008,
    227009,
    227010,
    227011,
    227012,
    227013,
    227014,
    227015,
    227016,
    227017,
    227018,
    227019,
    227020,
    227021,
    227022,
    227023,
    227024,
    227025,
    227026,
    227027,
    227028,
    227029,
    227030,
    227031,
    227032,
    227033,
    227034,
    227035,
    227036,
    227037,
    227038,
    227039,
    227040,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = {
        "Chance on melee autoattack and spellcast to increase your damage and healing done by magical spells and effects by up to 65 for 10 sec.",
    },
    [5] = {
        "When struck in melee combat, has a 5% chance of Disarming the attacker for 4 sec. Can only occur once every 60 sec.",
    },
    [6] = { "Increases damage and healing done by magical spells and effects by up to 23." },
}, {
    HEALER = { 227013, 227011, 227016, 227009, 227014, 227010, 227012, 227015 },
    MELEE = { 227021, 227019, 227024, 227017, 227022, 227018, 227020, 227023 },
    CASTER = { 227002, 227003, 227004, 227001, 227006, 227008, 227005, 227007 },
})
add("Soulforge Armor", "PALADIN", "T0.5", 1673, {
    226969,
    226970,
    226971,
    226972,
    226973,
    226974,
    226975,
    226976,
    226977,
    226978,
    226979,
    226980,
    226981,
    226982,
    226983,
    226984,
    226985,
    226986,
    226987,
    226988,
    226989,
    226990,
    226991,
    226992,
    226993,
    226994,
    226995,
    226996,
    226997,
    226998,
    226999,
    227000,
}, {
    [2] = { "+8 All Resistances." },
    [3] = { "Restores 8 mana per 5 sec." },
    [4] = {
        "Chance on melee autoattack and spellcast to increase your damage and healing done by magical spells and effects by up to 65 for 10 sec.",
    },
    [5] = {
        "When struck by a harmful spell, has a 7% chance of Silencing the caster for 3 sec. Can only occur once every 60 sec.",
    },
    [6] = { "Increases damage and healing done by magical spells and effects by up to 23." },
}, {
    MELEE = { 226976, 226969, 226973, 226970, 226975, 226971, 226972, 226974 },
    HEALER = { 226981, 226979, 226984, 226977, 226982, 226978, 226980, 226983 },
    TANK = { 226989, 226987, 226992, 226985, 226990, 226986, 226988, 226991 },
})
add(
    "Manaflare Regalia",
    "MAGE",
    "T1",
    2098,
    { 273904, 273905, 273906, 273907, 280450, 280451, 280452, 280453, 280454, 280455 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Reduces the cooldown of your Counterspell by 5 sec." },
        [4] = {
            "Increases damage and healing done by magical spells and effects by up to 14.",
            "Increases damage done by your spells and effects by up to 21 when fighting Elementals.",
        },
        [5] = {
            "Reduces the cooldown on Arcane Power by 60 sec, causes Combustion to last until you have dealt 4 critical strikes, and increases your chance to trigger Fingers of Frost by 5%.",
        },
    },
    { ANY = { 280455, 280454, 280450, 280451, 280453, 280452 } }
)
add(
    "Demonheart Raiment",
    "WARLOCK",
    "T1",
    2100,
    { 273940, 273941, 273942, 273943, 280882, 280883, 280886, 280887, 280888, 280889 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Reduces the cast time of your Banish spell by 1.5 sec." },
        [4] = {
            "Increases damage and healing done by magical spells and effects by up to 14.",
            "Increases damage done by your spells and effects by up to 21 when fighting Demons.",
        },
        [5] = { "Your Life Tap generates 20% more Mana at no additional Health cost." },
    },
    { ANY = { 280887, 280882, 280883, 280888, 280886, 280889 } }
)
add(
    "Vestments of Conviction",
    "PRIEST",
    "T1",
    2104,
    { 273924, 273925, 273926, 273927, 280912, 280913, 280914, 280915, 280917, 280918 },
    {
        [2] = { "Increases Spirit by 10." },
        [3] = { "Reduces the cooldown of your Fear Ward spell by 60 sec." },
        [4] = { "Increases healing done by up to 26 and damage done by up to 9 for all magical spells and effects." },
        [5] = { "Reduces the cooldown of your Penance and Prayer of Mending spells by 1 sec." },
    },
    { HEALER = { 280918, 280917, 280912, 280913, 280915, 280914 } }
)
add(
    "Raiments of Conviction",
    "PRIEST",
    "T1",
    2105,
    { 273920, 273921, 273922, 273923, 280919, 280920, 280921, 280922, 280923, 280924 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Increases the duration of your Shackle Undead spell by 10 sec." },
        [4] = {
            "Increases damage and healing done by magical spells and effects by up to 14.",
            "Increases damage done by your spells and effects by up to 21 when fighting Undead.",
        },
        [5] = { "Reduces the cooldown of your Shadow Word: Death spell by 3 sec." },
    },
    { CASTER = { 280924, 280923, 280919, 280920, 280922, 280921 } }
)
add(
    "Grimstitch Armor",
    "ROGUE",
    "T1",
    2099,
    { 273928, 273929, 273930, 273931, 280872, 280875, 280876, 280877, 280878, 280879 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Reduces the cooldown of your Kidney Shot ability by 3 sec." },
        [4] = { "+24 Attack Power.", "Increases Attack Power against Humanoids by 36." },
        [5] = { "Reduces the cost of your Eviscerate and Death Mark abilities by 5 Energy." },
    },
    { ANY = { 280877, 280876, 280879, 280875, 280872, 280878 } }
)
add(
    "Grovekeeper Raiment",
    "DRUID",
    "T1",
    2112,
    { 273892, 273893, 273894, 273895, 280965, 280967, 280971, 280974, 280976, 280977 },
    {
        [2] = { "Increases Spirit by 10." },
        [3] = { "Increases the range of your Rebirth spell by 15 yards and reduces its Mana cost by 50%." },
        [4] = { "Increases healing done by up to 26 and damage done by up to 9 for all magical spells and effects." },
        [5] = { "Reduces the cooldown of your Swiftmend spell by 3.0 sec." },
    },
    { HEALER = { 280977, 280976, 280974, 280965, 280971, 280967 } }
)
add(
    "Grovekeeper Rage",
    "DRUID",
    "T1",
    2113,
    { 273896, 273897, 273898, 273899, 280986, 280987, 280988, 280989, 280990, 280991 },
    {
        [2] = { "Increases Defense by 7." },
        [3] = { "Reduces the cooldown on your Challenging Roar ability by 300 sec." },
        [4] = { "Reduces the chance for your melee attacks to be Dodged or Parried by 1.2%." },
        [5] = { "Reduces the cooldown of your Barkskin ability by 20 sec." },
    },
    { TANK = { 280986, 280987, 280988, 280991, 280989, 280990 } }
)
add(
    "Grovekeeper Eclipse",
    "DRUID",
    "T1",
    2114,
    { 273884, 273885, 273886, 273887, 280998, 280999, 281000, 281001, 281002, 281003 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Reduces the cooldown of your Nature's Grasp spell by 15 sec." },
        [4] = {
            "Increases damage and healing done by magical spells and effects by up to 14.",
            "Increases damage done by your spells and effects by up to 21 when fighting Demons.",
        },
        [5] = { "Increases the duration of your Insect Swarm spell by 4 sec." },
    },
    { CASTER = { 280998, 280999, 281000, 281003, 281001, 281002 } }
)
add(
    "Grovekeeper Ferocity",
    "DRUID",
    "T1",
    2115,
    { 273888, 273889, 273890, 273891, 280992, 280993, 280994, 280995, 280996, 280997 },
    {
        [2] = { "Increases your attack speed and casting speed by 1%." },
        [3] = {
            "Your Hibernate spell is now castable in Cat Form and its cast time is reduced by 1.5 sec while you are in Cat Form, but Hibernate gains a cooldown of 15 sec.",
        },
        [4] = { "+24 Attack Power.", "Increases Attack Power against Demons by 36." },
        [5] = { "Reduces the cooldown of your Shifting Power ability by 1.0 sec." },
    },
    { MELEE = { 280992, 280993, 280994, 280997, 280995, 280996 } }
)
add(
    "Wildstalker Armor",
    "HUNTER",
    "T1",
    2101,
    { 273900, 273901, 273902, 273903, 280893, 280894, 280895, 280896, 280897, 280898 },
    {
        [2] = { "Increases your attack speed and casting speed by 1%." },
        [3] = { "Reduces the cooldown of your Trap abilities by 3 sec." },
        [4] = { "Increases Attack Power against Beasts by 36.", "+24 Attack Power." },
        [5] = { "Reduces the cooldown of your Aimed Shot, Multi-Shot, and Strider Kick abilities by 1 sec." },
    },
    { ANY = { 280898, 280897, 280896, 280893, 280895, 280894 } }
)
add(
    "The Spiritcaller",
    "SHAMAN",
    "T1",
    2109,
    { 273936, 273937, 273938, 273939, 280944, 280945, 280947, 280949, 280950, 280951 },
    {
        [2] = { "Increases Spirit by 10." },
        [3] = { "Increases the radius of effect of your beneficial Fire and Water totems by 10 yds." },
        [4] = { "Increases healing done by up to 26 and damage done by up to 9 for all magical spells and effects." },
        [5] = { "Reduces the cooldown of your Riptide spell by 1 sec." },
    },
    { HEALER = { 280951, 280944, 280950, 280949, 280947, 280945 } }
)
add(
    "The Spiritcaller's Rage",
    "SHAMAN",
    "T1",
    2110,
    { 273932, 273933, 273934, 273935, 280952, 280953, 280954, 280955, 280956, 280957 },
    {
        [2] = { "Increases your attack speed and casting speed by 1%." },
        [3] = { "Increases the radius of effect of your beneficial Air and Earth totems by 10 yds." },
        [4] = { "+24 Attack Power.", "Increases Attack Power against Elementals by 36." },
        [5] = { "Reduces the cooldown of your Stormstrike ability by 0.5 sec." },
    },
    { MELEE = { 280957, 280956, 280955, 280952, 280954, 280953 } }
)
add(
    "The Spiritcaller's Storm",
    "SHAMAN",
    "T1",
    2111,
    { 276538, 276539, 276540, 276541, 280958, 280959, 280960, 280961, 280962, 280963 },
    {
        [2] = { "Improves your chance to hit by 1.0%." },
        [3] = { "Reduces the cooldown of your Earthbind Totem spell by 2 sec." },
        [4] = {
            "Increases damage and healing done by magical spells and effects by up to 14.",
            "Increases damage done by your spells and effects by up to 21 when fighting Elementals.",
        },
        [5] = { "Reduces the cooldown of your Lightning Mastery spell by 30 sec." },
    },
    { CASTER = { 280963, 280962, 280961, 280958, 280960, 280959 } }
)
add(
    "Battlegear of Glory",
    "WARRIOR",
    "T1",
    2102,
    { 273944, 273945, 273946, 273947, 280899, 280900, 280901, 280902, 280903, 280904 },
    {
        [2] = { "Increases your attack speed and casting speed by 1%." },
        [3] = { "Reduces the cooldown of your Intimidating Shout ability by 30 sec." },
        [4] = { "Increases Attack Power against Humanoids by 36.", "+24 Attack Power." },
        [5] = { "Reduces the cooldown of your Bloodrage ability by 30 sec." },
    },
    { MELEE = { 280904, 280903, 280902, 280899, 280901, 280900 } }
)
add(
    "Battleplate of Glory",
    "WARRIOR",
    "T1",
    2103,
    { 273948, 273949, 273950, 273951, 280905, 280906, 280907, 280908, 280909, 280910 },
    {
        [2] = { "Increases Defense by 7." },
        [3] = { "Reduces the cooldown of your Challenging Shout ability by 300 sec." },
        [4] = { "Reduces the chance for your melee attacks to be Dodged or Parried by 1.2%." },
        [5] = { "Reduces the cooldown of your Last Stand ability by 60 sec." },
    },
    { TANK = { 280910, 280909, 280908, 280905, 280907, 280906 } }
)
add(
    "Justice Battlegear",
    "PALADIN",
    "T1",
    2106,
    { 273908, 273909, 273910, 273911, 280925, 280926, 280927, 280928, 280929, 280930 },
    {
        [2] = { "Increases your attack speed and casting speed by 1%." },
        [3] = { "Reduces the cooldown of your Hammer of Justice spell by 5 sec." },
        [4] = { "Increases Attack Power against Undead by 36.", "+24 Attack Power." },
        [5] = { "Reduces the cooldown of your Judgement spell by 0.5 sec." },
    },
    { MELEE = { 280930, 280929, 280928, 280925, 280927, 280926 } }
)
add(
    "Justice Armor",
    "PALADIN",
    "T1",
    2107,
    { 273912, 273913, 273914, 273915, 280931, 280932, 280933, 280934, 280935, 280936 },
    {
        [2] = { "Increases Spirit by 10." },
        [3] = { "Reduces the cooldown of your Blessing of Protection spell by 30 sec." },
        [4] = { "Increases healing done by up to 26 and damage done by up to 9 for all magical spells and effects." },
        [5] = { "Reduces the cooldown of your Holy Shock spell by 1 sec." },
    },
    { HEALER = { 280936, 280935, 280934, 280931, 280933, 280932 } }
)
add(
    "Justice Battleplate",
    "PALADIN",
    "T1",
    2108,
    { 273916, 273917, 273918, 273919, 280937, 280938, 280939, 280940, 280941, 280942 },
    {
        [2] = { "Increases Defense by 7." },
        [3] = { "Reduces the cast time on your Turn Undead spell by 1.5 sec." },
        [4] = { "Reduces the chance for your melee attacks to be Dodged or Parried by 1.2%." },
        [5] = { "Reduces the duration of Forbearance any time you gain it by 10.0 sec." },
    },
    { TANK = { 280937, 280942, 280941, 280938, 280940, 280939 } }
)
