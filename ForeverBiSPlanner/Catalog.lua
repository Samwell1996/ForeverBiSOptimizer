local _, NS = ...
NS.catalog = {}
local function add(id,name,slot,phase,bh,sp,int,sta,mp5,crit,extra)
    local row={id=id,name=name,slot=slot,phase=phase,stats={healing=bh,spirit=sp,intellect=int,stamina=sta,mp5=mp5,crit=crit}}
    for k,v in pairs(extra or {}) do row[k]=v end
    NS.catalog[id]=row
end
local P,T="Pre-Raid","Tier 1"
add(18510,"Hide of the Wild","Back",P,42,0,10,8)
-- The suffix-specific entry is removed below: a base item ID cannot identify a random suffix.
add(272413,"Drape of Recovery","Back",P,31,0,0,8,4)
add(19526,"Battle Healer's Cloak","Back",P,26,8,0,11)
add(276072,"Soulwoven Drape","Back",P,20,12,0,8)
add(18350,"Amplifying Cloak","Back",P,15,14,0,0)
add(14553,"Sash of Mercy","Waist",P,53,12,0,14)
add(19162,"Corehound Belt","Waist",T,62,0,16,0)
add(272398,"Caretaker's Cord","Waist",P,23,24,0,14)
add(279252,"Elderwild Waistcord","Waist",P,30,18,0,21)
add(19047,"Wisdom of the Timbermaw","Waist",P,31,9,14,0)
add(226780,"Feralheart Cord","Waist",P,20,12,13,12,2)
add(18327,"Whipvine Cord","Waist",P,29,0,9,0,6)
add(22334,"Band of Mending","Ring",P,31,6,7,7,0,0,{unique=true})
add(272407,"Blessed Band of Light","Ring",P,31,8,0,10,0,0,{unique=true})
add(16058,"Fordring's Seal","Ring",P,37,0,6,5,0,0,{unique=true})
add(275740,"Ring of Nature's Cycles","Ring",P,20,14,0,0,0,0,{unique=true})
add(284079,"High Clerist's Seal","Ring",P,16,14,0,11)
add(18395,"Emerald Flame Ring","Ring",P,15,8,12,7)
add(13178,"Rosewine Circle","Ring",P,24,0,0,0,6,0,{unique=true})
add(275983,"Warden's Signet of Resolve","Ring",T,39,15,0,10,0,0,{uniqueGroup="Watcher's Ring"})
add(275979,"Watcher's Signet of Resolve","Ring",T,33,13,0,10,0,0,{uniqueGroup="Watcher's Ring"})
add(275974,"Tracker's Signet of Resolve","Ring",T,26,11,0,10,0,0,{uniqueGroup="Watcher's Ring"})
add(275970,"Initiate's Signet of Resolve","Ring",T,22,10,0,10,0,0,{uniqueGroup="Watcher's Ring"})
add(280977,"Grovekeeper Cover","Head",T,34,17,18,21,5)
add(280976,"Grovekeeper Pauldrons","Shoulders",T,29,13,14,16,4)
add(280974,"Grovekeeper Chestguard","Chest",T,35,17,20,21)
add(280965,"Grovekeeper Handguards","Hands",T,20,8,16,17,0,1)
add(280971,"Grovekeeper Legguards","Legs",T,37,19,22,23)
add(280967,"Grovekeeper Boots","Feet",T,29,0,24,16)
add(278318,"Headdress of Enduring Faith","Head",T,31,30,22,15)
add(278272,"Belt of Restorative Gales","Waist",T,59,15,15,0)
add(252561,"Living Crown","Head",P,73,14,18,0)
add(18723,"Animated Chain Necklace","Neck",P,33,7,0,8)
add(13960,"Heart of the Fiend","Neck",P,22,10,0,10)
add(226785,"Feralheart Mantle","Shoulders",P,22,12,13,12)
add(12462,"Embrace of the Wind Serpent","Chest",P,33,30,10,0)
add(13208,"Bleak Howler Armguards","Wrists",P,15,14,9,0)
add(279254,"Elderwild Pants","Legs",P,40,24,0,27)
add(226781,"Feralheart Sandals","Feet",P,20,20,13,11,2)
add(13360,"Gift of the Elven Magi","Main hand",P,135,7,10,6)
add(272439,"Serenity Field","Trinket",P,21,0,0,0,0,0,{uniqueGroup="Undermine Trinkets"})
add(19288,"Darkmoon Card: Blue Dragon","Trinket",P,0,0,0,0,0,0,{unique=true})
add(279250,"Idol of Swiftness","Relic",P,0,0,0,0)
add(279487,"Shoulders of the First Priestess","Shoulders",T,35,24,10,11)
add(278420,"Robe of Unseen Whispers","Chest",T,51,19,18,18)
add(278947,"Hands of the Ancestors","Hands",T,53,16,16,0)
add(278448,"Lucid Slumber Leggings","Legs",T,64,19,18,17)
add(12554,"Hands of the Exalted Herald","Hands",P,31,12,13,0)
add(15805,"Penelope's Rose","Off hand",P,22,10,11,0)
-- Pre-verified item IDs; other IDs are discovered from the game's set ID/name.
NS.sets={
    ["Feralheart Raiment"]={members={[226780]=true,[226785]=true,[226781]=true}},
    ["Grovekeeper Raiment"]={members={
        [280977]=true,[280976]=true,[280974]=true,[280965]=true,[280971]=true,[280967]=true,
        [273892]=true,[273893]=true,[273894]=true
    }}
}

-- Tier 1 IDs and permanent stats: Wowhead Forever Season 1 set overview and
-- individual /forever/item-set pages (2098–2115).
-- Dungeon thresholds: https://www.aotc.gg/forever/tier-sets
-- Names are also recognized from the live tooltip; item IDs are learned in game.
local function stat(label,values,conditional)
    return {label=label,stats=values,custom=conditional or nil}
end
local function effect(label) return {label=label,points=0,custom=true} end
local function seed(name,class,tier,id,bonuses)
    local set=NS.sets[name] or {members={}}
    set.class=class; set.tier=tier; set.id=id
    set.pieceCount=tier=="T1" and 6 or 8
    set.mode="cumulative"; set.bonuses=bonuses
    NS.sets[name]=set
end
local function raid(name,class,id,kind,three,five,target)
    local two,four
    if kind=="heal" then
        two=stat("+10 Spirit",{spirit=10})
        four=stat("+26 Healing / +9 Spell damage",{healing=26,spellDamage=9})
    elseif kind=="tank" then
        two=stat("+7 Defense",{defense=7})
        four=stat("1.2% less chance to be dodged or parried",{expertise=1.2})
    elseif kind=="melee" then
        two=stat("+1% attack and casting speed",{haste=1})
        four=stat("+24 AP; +36 AP against "..target,{attackPower=24},true)
    elseif kind=="physicalhit" then
        two=stat("+1% Hit",{hit=1})
        four=stat("+24 AP; +36 AP against "..target,{attackPower=24},true)
    else
        two=stat("+1% Hit",{hit=1})
        four=stat("+14 spell damage/healing; +21 damage against "..target,{spellDamage=14,healing=14},true)
    end
    seed(name,class,"T1",id,{[2]=two,[3]=effect(three),[4]=four,[5]=effect(five)})
end
raid("Grovekeeper Raiment","Druid",2112,"heal","Rebirth: +15 yd range; half mana cost","Swiftmend: -3 sec cooldown")
raid("Grovekeeper Eclipse","Druid",2114,"caster","Nature's Grasp: -15 sec cooldown","Insect Swarm: +4 sec duration","Demons")
raid("Grovekeeper Ferocity","Druid",2115,"melee","Hibernate usable in Cat Form; faster cast; gains cooldown","Shifting Power: -1 sec cooldown","Demons")
raid("Grovekeeper Rage","Druid",2113,"tank","Challenging Roar: -300 sec cooldown","Barkskin: -20 sec cooldown")
raid("Wildstalker Armor","Hunter",2101,"melee","Traps: -3 sec cooldown","Aimed Shot, Multi-Shot, Strider Kick: -1 sec cooldown","Beasts")
raid("Manaflare Regalia","Mage",2098,"caster","Counterspell: -5 sec cooldown","Arcane Power, Combustion and Fingers of Frost bonuses","Elementals")
raid("Justice Armor","Paladin",2107,"heal","Blessing of Protection: -30 sec cooldown","Holy Shock: -1 sec cooldown")
raid("Justice Battleplate","Paladin",2108,"tank","Turn Undead: -1.5 sec cast time","Forbearance: -10 sec duration")
raid("Justice Battlegear","Paladin",2106,"melee","Hammer of Justice: -5 sec cooldown","Judgement: -0.5 sec cooldown","Undead")
raid("Vestments of Conviction","Priest",2104,"heal","Fear Ward: -60 sec cooldown","Penance and Prayer of Mending: -1 sec cooldown")
raid("Raiments of Conviction","Priest",2105,"caster","Shackle Undead: +10 sec duration","Shadow Word: Death: -3 sec cooldown","Undead")
raid("Grimstitch Armor","Rogue",2099,"physicalhit","Kidney Shot: -3 sec cooldown","Eviscerate and Death Mark: -5 Energy","Humanoids")
raid("The Spiritcaller's Storm","Shaman",2111,"caster","Earthbind Totem: -2 sec cooldown","Lightning Mastery: -30 sec cooldown","Elementals")
raid("The Spiritcaller's Rage","Shaman",2110,"melee","Air/Earth buff totems: +10 yd radius","Stormstrike: -0.5 sec cooldown","Elementals")
raid("The Spiritcaller","Shaman",2109,"heal","Fire/Water buff totems: +10 yd radius","Riptide: -1 sec cooldown")
raid("Demonheart Raiment","Warlock",2100,"caster","Banish: -1.5 sec cast time","Life Tap: +20% mana at same health cost","Demons")
raid("Battlegear of Glory","Warrior",2102,"melee","Intimidating Shout: -30 sec cooldown","Bloodrage: -30 sec cooldown","Humanoids")
raid("Battleplate of Glory","Warrior",2103,"tank","Challenging Shout: -300 sec cooldown","Last Stand: -60 sec cooldown")

local function dungeon(class,t0,t05,three,six,utility,proc,regen)
    local resist=stat("+8 All Resistances",{allResistance=8})
    seed(t0,class,"T0",nil,{[2]=NS.Core.copy(resist),[3]=three,[4]=effect(utility),
        [5]=effect(proc),[6]=NS.Core.copy(regen)})
    seed(t05,class,"T0.5",nil,{[2]=NS.Core.copy(resist),[3]=NS.Core.copy(regen),
        [4]=effect(proc),[5]=effect(utility),[6]=six})
end
local function magic(n) return stat("+"..n.." Spell damage and healing",{healing=n,spellDamage=n}) end
local function ap(n) return stat("+"..n.." Attack Power",{attackPower=n}) end
local mp5=stat("+8 MP5",{mp5=8})
local hp5=stat("+15 HP5",{hp5=15})
dungeon("Paladin","Lightforge Armor","Soulforge Armor",magic(18),magic(23),
    "Silence harmful spell attacker proc","Melee/spell proc: +65 spell damage and healing for 10 sec",mp5)
dungeon("Druid","Wildheart Raiment","Feralheart Raiment",
    stat("+18 Spell damage/healing; +30 AP",{spellDamage=18,healing=18,attackPower=30}),
    stat("+23 Spell damage/healing; +40 AP",{spellDamage=23,healing=23,attackPower=40}),
    "Movement speed proc","Mana / energy / rage proc",mp5)
dungeon("Hunter","Beaststalker Armor","Beastmaster Armor",ap(30),ap(40),
    "Root removal proc","Autoattack mana proc",mp5)
dungeon("Warrior","Battlegear of Valor","Battlegear of Heroism",stat("+15 Strength",{strength=15}),
    stat("+20 Strength",{strength=20}),"Disarm removal proc","Melee heal and rage proc",hp5)
dungeon("Shaman","The Elements","The Five Thunders",magic(18),magic(23),
    "Disarm melee attacker proc","Melee/spell proc: +65 spell damage and healing for 10 sec",mp5)
dungeon("Priest","Vestments of the Devout","Vestments of the Virtuous",magic(18),magic(23),
    "Absorb shield proc","Spellcast mana proc",mp5)
dungeon("Rogue","Shadowcraft Armor","Darkmantle Armor",ap(30),ap(40),
    "Snare removal proc","Melee energy proc",hp5)
dungeon("Mage","Magister's Regalia","Sorcerer's Regalia",magic(18),magic(23),
    "Freeze attacker proc","Spellcast mana proc",mp5)
dungeon("Warlock","Dreadmist Raiment","Deathmist Raiment",magic(18),magic(23),
    "Fear attacker proc","Spellcast self-heal proc",mp5)
