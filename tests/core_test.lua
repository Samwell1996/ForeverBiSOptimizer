local NS={}
for _,file in ipairs({"Core","Specs","Catalog","Items","Sets"}) do
    assert(loadfile("ForeverBiSPlanner/"..file..".lua"))("ForeverBiSPlanner",NS)
end
for _,file in ipairs({"UI","Main"}) do assert(loadfile("ForeverBiSPlanner/"..file..".lua")) end
local M,I=NS.Core,NS.Items
local function eq(got,expected,msg)
    assert(math.abs(got-expected)<0.00001,(msg or "Expected")..": "..expected..", got "..tostring(got))
end
local GROVE="Grovekeeper Raiment"

-- Catalog: every class has all three tiers, and no item is in two sets.
local tiers,owner,count={},{},0
for name,set in pairs(NS.sets) do
    count=count+1
    tiers[set.class]=tiers[set.class] or {}; tiers[set.class][set.tier]=true
    assert(next(set.bonuses) and next(set.shown),name)
    for id in pairs(set.members) do assert(not owner[id],name.." shares "..id); owner[id]=name end
    for _,pieces in pairs(set.shown) do for _,id in pairs(pieces) do assert(set.members[id],name) end end
end
eq(count,36)
for class,list in pairs(NS.specs) do
    for _,tier in ipairs({"T0","T0.5","T1"}) do assert(tiers[class][tier],class..tier) end
    for _,spec in ipairs(list) do
        local known={}; for _,s in ipairs(M.stats) do known[s[1]]=true end
        for key in pairs(spec.weights) do assert(known[key],key) end
        assert(next(spec.weights))
    end
end

-- New database.
local db=M.init(nil,NS.catalog,NS.sets)
local resto=db.profiles["spec-DRUID-Restoration"]
eq(M.itemScore(resto.items[14553],resto),73.8)
eq(M.itemScore(resto.items[18510],resto),50.6)
eq(M.itemScore(resto.items[22334],resto),46.3)
local p,key=M.active(db,"me","WARRIOR",2)
assert(key=="spec-WARRIOR-Fury" and p.role=="MELEE")
assert(select(2,M.active(db,"me","WARRIOR",3))=="spec-WARRIOR-Protection","follows talents")
M.select(db,"me","spec-WARRIOR-Arms")
assert(select(2,M.active(db,"me","WARRIOR",3))=="spec-WARRIOR-Arms","manual choice wins")
assert(select(2,M.active(db,"alt","DRUID",3))=="spec-DRUID-Restoration","per character")
eq(#M.visible(db,"WARRIOR"),3); eq(#M.visible(db,"DRUID"),4)

-- Custom profiles are independent copies, and deleting falls back to a spec.
local mine,mineKey=M.create(db,"me",p,"Mine","WARRIOR")
mine.weights.strength=99
assert(p.weights.strength~=99 and #M.visible(db,"WARRIOR")==4 and #M.visible(db,"MAGE")==3)
assert(M.visible(db,"WARRIOR")[4]==mineKey)
assert(not M.remove(db,"spec-WARRIOR-Arms") and M.remove(db,mineKey))
assert(select(2,M.active(db,"me","WARRIOR",2))=="spec-WARRIOR-Fury")

-- Set bonuses and points.
resto.plan={Head=280977,Shoulders=280976,Chest=280974,Hands=280965}
eq(M.total(resto).bonus,41)
resto.setPoints[GROVE]={[5]=60}
local e=M.evaluate(resto,"Legs",280971)
eq(e.bonusDelta,60); assert(e.valid)
resto.plan=e.plan
eq(M.total(resto).bonus,101)
eq(M.evaluate(resto,"Head",278318).bonusDelta,-60)
resto.weights.spirit=2; eq(M.total(resto).bonus,106); resto.weights.spirit=1.5
resto.plan["Ring 1"]=275983
assert(not M.evaluate(resto,"Ring 2",275979).valid)

-- Planned gear over equipped gear.
local two={id=1,name="Two",slot="Main hand",twoHand=true,stats={healing=50}}
local one={id=2,name="One",slot="Main hand",oneHand=true,dps=10,stats={healing=5}}
local off={id=3,name="Off",slot="Off hand",stats={healing=7}}
local equip={items={[2]=one,[3]=off},plan={["Main hand"]=2,["Off hand"]=3}}
local r=M.create(db,"x",resto,"R","DRUID")
eq(M.total(M.view(r,equip)).total,12)
M.choose(r,equip,"Main hand",two)
eq(M.total(M.view(r,equip)).total,50); eq(M.total(M.view(r,equip,true)).total,12)
M.choose(r,equip,"Main hand",one); assert(not next(r.plan))
local fury=db.profiles["spec-WARRIOR-Fury"]
eq(M.itemScore(one,fury,"Main hand"),125.9); eq(M.itemScore(one,fury,"Off hand"),26.6)
assert(M.fits(one,"Off hand") and not M.fits(two,"Off hand"))

-- Tooltip parsing.
local s,dps=I.parse({
    "+14 Spirit","+10 Stamina","(45.0 damage per second)",
    "Equip: Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects.",
    "Equip: Restores 6 mana per 5 sec.","Equip: Improves your chance to get a critical strike by 1.0%.",
    "Equip: Improves your chance to get a critical strike with spells by 2%.",
    "Equip: Improves your chance to hit with ranged weapons by 3%.",
    "Equip: Increases your attack speed and casting speed by 1%.",
    "Equip: Increases damage done by Shadow spells and effects by up to 20.",
    "Equip: +24 Attack Power.","Equip: +36 Attack Power against Demons.",
    "Use: Increases attack power by 200 for 20 sec.",
    "Equip: Improves your chance to get a critical strike with all Shock spells by 2%.",
    "Wildheart Raiment (1/8)","(2) Set : Increases Spirit by 10."
})
for k,v in pairs({healing=33,spellDamage=11,spirit=14,stamina=10,mp5=6,crit=1,spellCrit=2,rangedHit=3,haste=1,shadowDamage=20,attackPower=24}) do eq(s[k] or 0,v,k) end
eq(dps,45)
eq(I.parse({"Increases Spirit by 10."}).spirit,10)
eq(I.parse({"Increases Defense by 7."}).defense,7)
local both=I.parse({"Increases damage and healing done by magical spells and effects by up to 18."})
eq(both.healing,18); eq(both.spellDamage,18)
assert(I.parse({"Reduces the cooldown of your Swiftmend spell by 3.0 sec."})==nil)
eq(M.score({spellCrit=1},fury),0); assert(M.score({meleeCrit=1},fury)>0)
assert(I.id("|Hitem:14553:0:0|h[Sash of Mercy]|h")==14553 and I.id("text")==nil)

-- Unknown sets are learned, built-in ones are not duplicated.
NS.db=db
I.discoverSet(5,{"Test Set (0/2)","(2) Set: +24 Attack Power."})
eq(db.sets["Test Set"].bonuses[2].stats.attackPower,24)
I.discoverSet(6,{GROVE.." (0/6)","(2) Set: x"}); assert(not db.sets[GROVE])

-- Version 1 data: edits survive, untouched seeds are hidden, zero weights get defaults.
local function v1(weights,plan,points)
    return {name="Old",phase="Tier 1",weights=weights,items={[7]={id=7,name="Kept",slot="Head",stats={}}},plan=plan,adjustments={},
        sets={[GROVE]={class="Druid",mode="cumulative",members={[280977]=true},bonuses={[2]={stats={spirit=10}},[5]={points=points}}},
            ["My Set"]={class="Mage",members={[9]=true},bonuses={[2]={points=12,label="Mine"}}}}}
end
local seed={healing=1,spirit=1.5,mp5=2,intellect=0.7,stamina=0.2,crit=10,haste=7,armor=0}
local edited=M.copy(seed); edited.spirit=3
local old={version=1,active="tier-1",nextID=4,profiles={
    ["pre-raid"]=v1(M.copy(seed),{},0),["tier-1"]=v1(edited,{Head=280977},75),["custom-3"]=v1(M.copy(seed),{},0),
    ["spec-MAGE-Fire"]={name="MAGE / Fire",class="MAGE",spec="Fire",weights={healing=0},items={},plan={},adjustments={},sets={}},
    ["spec-MAGE-Frost"]={name="MAGE / Frost",class="MAGE",spec="Frost",weights={frostDamage=4},items={},plan={},adjustments={},sets={}}
}}
-- Seeds with user points on any set count as edited, so clear the custom one here.
old.profiles["pre-raid"].sets["My Set"]=nil
old=M.init(old,NS.catalog,NS.sets)
assert(old.version==2 and old.profiles["pre-raid"].hidden and not old.profiles["tier-1"].hidden and not old.profiles["custom-3"].hidden)
eq(old.profiles["tier-1"].weights.spirit,3); eq(old.profiles["tier-1"].setPoints[GROVE][5],75)
eq(old.profiles["custom-3"].setPoints["My Set"][2],12); assert(old.sets["My Set"].members[9] and old.sets["My Set"].class=="MAGE")
assert(old.profiles["spec-MAGE-Fire"].weights.spellDamage==1 and old.profiles["spec-MAGE-Fire"].name=="Fire")
eq(old.profiles["spec-MAGE-Frost"].weights.frostDamage,4); eq(old.profiles["spec-MAGE-Frost"].weights.spellDamage,0)
assert(old.profiles["spec-DRUID-Restoration"].items[7])
assert(select(2,M.active(old,"me","DRUID",1))=="tier-1","keeps the active profile")
local again=M.init(old,NS.catalog,NS.sets)
eq(again.profiles["tier-1"].weights.spirit,3); assert(again.profiles["pre-raid"].hidden)
print("All core tests passed.")
