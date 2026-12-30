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
NS.sets={
    ["Feralheart Raiment"]={class="Druid",tier="T0.5",mode="cumulative",members={
        [226780]=true,[226785]=true,[226781]=true
    },bonuses={
        [2]={points=0,label="+8 resistances"},
        [3]={stats={mp5=8},label="+8 MP5"},
        [4]={points=0,label="Mana / energy / rage proc"},
        [5]={points=0,label="Movement speed proc"},
        [6]={stats={healing=23,spellDamage=23,attackPower=40},label="+23 Healing / damage, +40 AP"}
    }},
    ["Grovekeeper Raiment"]={class="Druid",tier="T1",mode="cumulative",members={
        [280977]=true,[280976]=true,[280974]=true,[280965]=true,[280971]=true,[280967]=true,
        [273892]=true,[273893]=true,[273894]=true
    },bonuses={
        [2]={stats={spirit=10},label="+10 Spirit"},
        [3]={points=0,label="Rebirth range / mana (custom value)"},
        [4]={stats={healing=26},label="+26 Healing"},
        [5]={points=0,label="Swiftmend cooldown -3 sec (custom value)"}
    }}
}
