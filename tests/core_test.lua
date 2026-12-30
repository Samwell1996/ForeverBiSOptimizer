local NS={}
for _,file in ipairs({"Core","Specs","ItemData","Data","Rank","Items","Sets"}) do
    assert(loadfile("ForeverBiSPlanner/"..file..".lua"))("ForeverBiSPlanner",NS)
end
for _,file in ipairs({"UI","Main"}) do assert(loadfile("ForeverBiSPlanner/"..file..".lua")) end
local M,I,D,R=NS.Core,NS.Items,NS.Data,NS.Rank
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

-- New database: one ready profile, for druids only.
local db=M.init(nil,NS.sets)
D.setup("DRUID","Alliance",60)
local resto,key=M.active(db,"me","DRUID")
assert(key=="resto-druid" and resto.name=="Resto Druid" and #M.visible(db,"DRUID")==1)
assert(M.active(db,"alt","WARRIOR")==nil and #M.visible(db,"WARRIOR")==0)
local fury,furyKey=M.create(db,"alt",NS.specs.WARRIOR[2],"Fury","WARRIOR")
assert(fury.role=="MELEE" and fury.weights.weaponDps==12.59 and M.active(db,"alt","WARRIOR")==fury)
fury.weights.strength=99; assert(NS.specs.WARRIOR[2].weights.strength==2.2); fury.weights.strength=2.2
assert(M.create(db,"alt",nil,"Empty","WARRIOR").weights.strength==0)
assert(M.visible(db,"WARRIOR")[1]==furyKey and #M.visible(db,"DRUID")==1)
M.remove(db,"resto-druid"); assert(not M.active(M.init(db,NS.sets),"me","DRUID"),"deleting is final")
db=M.init(nil,NS.sets); resto=M.active(db,"me","DRUID")

-- Built-in items: what the class can use, with average effects.
eq(M.itemScore(D.get(278940),resto),104.2)
eq(D.get(19288).effect.spirit,33.75); eq(M.itemScore(D.get(19288),resto),50.625)
assert(D.get(280977).source:find("Onyxia") and not D.get(7922) and D.cannotUse(7922).name=="Steel Plate Helm")
assert(not D.get(16921),"raids that are not in the game are left out")
local total=0
for class,specs in pairs(NS.specs) do
    D.setup(class,"Horde",60); M.dualWield=D.dualWield(class); R.clear()
    for _,spec in ipairs(specs) do
        local p={weights=spec.weights,role=spec.role,adjustments={},setPoints={}}
        for _,group in ipairs({"Head","Neck","Shoulders","Back","Chest","Wrists","Hands","Waist","Legs","Feet","Ring","Trinket","One-hand","Two-hand","Relic"}) do
            local rows=R.list(p,group); total=total+#rows
            assert(#rows>0 or class=="ROGUE" and group=="Two-hand",class..group)
            for i=2,#rows do assert(rows[i-1].score>=rows[i].score) end
        end
    end
end
assert(total>10000)
assert(D.dualWield("ROGUE") and not D.dualWield("DRUID"))
D.setup("DRUID","Alliance",20); for _,item in ipairs(D.pool("Head")) do assert(item.level<=20) end
D.setup("DRUID","Alliance",60); R.clear(); M.class="DRUID"

-- Rank, upgrades and comparison.
local worn={items={},plan={Head=280977,Shoulders=280976,Chest=280974}}
for _,id in pairs(worn.plan) do worn.items[id]=D.get(id) end
local q=M.view(resto,worn)
local rate=R.rate(resto,D.get(280977))
local list=R.list(resto,"Head")
assert(rate.place>1 and rate.place<=rate.count and list[rate.place].item.id==280977 and rate.best==list[1] and rate.percent<100)
eq(R.rate(resto,list[1].item).percent,100); eq(R.rate(resto,list[1].item).place,1)
local ups=R.upgrades(resto,q,"Head")
for i,u in ipairs(ups) do
    assert(u.delta>0 and u.item.id~=280977 and (i==1 or ups[i-1].delta>=u.delta))
end
local change,slot=R.compare(q,D.get(278940)); assert(slot=="Head"); eq(change.delta,R.evaluate(q,"Head",D.get(278940)).delta)
assert(R.compare(q,D.get(280977))==nil and select(2,R.compare(q,D.get(280977)))=="Head")
local parts,all=R.parts(resto,D.get(280977),"Head"),0
for _,part in ipairs(parts) do all=all+part[2] end
assert(math.abs(all-M.itemScore(D.get(280977),resto))<1 and parts[1][1]=="Healing")
assert(#D.search("blue dragon")>=1 and #D.search("no such item")==0)

-- Set bonuses and points.
local function view() return M.view(resto,{items={},plan={}}) end
local function sum() return M.total(view()) end
resto.plan={Head=280977,Shoulders=280976,Chest=280974,Hands=280965}
eq(sum().bonus,41)
resto.setPoints[GROVE]={[5]=60}
local e=M.evaluate(view(),"Legs",280971)
eq(e.bonusDelta,60); assert(e.valid)
resto.plan=e.plan
eq(sum().bonus,101)
eq(M.evaluate(view(),"Head",278318).bonusDelta,-60)
resto.weights.spirit=2; eq(sum().bonus,106); resto.weights.spirit=1.5
resto.plan["Ring 1"]=275983
assert(not M.evaluate(view(),"Ring 2",275979).valid)

-- Planned gear over equipped gear.
local two={id=1,name="Two",slot="Main hand",twoHand=true,stats={healing=50}}
local one={id=2,name="One",slot="Main hand",oneHand=true,dps=10,stats={healing=5}}
local off={id=3,name="Off",slot="Off hand",stats={healing=7}}
local equip={items={[2]=one,[3]=off},plan={["Main hand"]=2,["Off hand"]=3}}
local r=M.create(db,"x",NS.specs.DRUID[3],"R","DRUID")
eq(M.total(M.view(r,equip)).total,12)
M.choose(r,equip,"Main hand",two)
eq(M.total(M.view(r,equip)).total,50); eq(M.total(M.view(r,equip,true)).total,12)
M.choose(r,equip,"Main hand",one); assert(not next(r.plan))
M.choose(r,equip,"Head",D.get(278940)); assert(not r.items[278940] and M.view(r,equip).items[278940])
eq(M.itemScore(one,fury,"Main hand"),125.9); eq(M.itemScore(one,fury,"Off hand"),26.6)
M.dualWield=false; assert(not M.fits(one,"Off hand")); M.dualWield=true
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
old=M.init(old,NS.sets)
assert(old.version==3 and not old.profiles["pre-raid"] and old.profiles["tier-1"].class=="DRUID" and old.profiles["custom-3"])
eq(old.profiles["tier-1"].weights.spirit,3); eq(old.profiles["tier-1"].setPoints[GROVE][5],75)
eq(old.profiles["custom-3"].setPoints["My Set"][2],12); assert(old.sets["My Set"].members[9] and old.sets["My Set"].class=="MAGE")
assert(not old.profiles["spec-MAGE-Fire"]); eq(old.profiles["spec-MAGE-Frost"].weights.frostDamage,4)
assert(old.profiles["spec-MAGE-Frost"].name=="Frost" and not old.profiles["spec-MAGE-Frost"].spec)
eq(old.profiles["resto-druid"].weights.spirit,1.5)
assert(select(2,M.active(old,"me","DRUID"))=="tier-1","keeps the active profile")

-- Version 2 data: untouched spec profiles go, changed ones stay, edits to Restoration move to Resto Druid.
local v2={version=2,nextID=2,sets={},chars={a={profile="spec-DRUID-Restoration",auto=true},b={profile="spec-MAGE-Fire",auto=true}},profiles={}}
for class,list in pairs(NS.specs) do for i,spec in ipairs(list) do
    v2.profiles["spec-"..class.."-"..spec.name]={name=spec.name,class=class,spec=spec.name,order=i,role=spec.role,
        weights=M.copy(spec.weights),items={},plan={},adjustments={},setPoints={}}
end end
v2.profiles["spec-DRUID-Restoration"].weights.spirit=2; v2.profiles["spec-DRUID-Restoration"].adjustments[19288]=5
v2.profiles["spec-DRUID-Bear"].setPoints[GROVE]={[2]=1}
v2=M.init(v2,NS.sets)
local count2=0; for _ in pairs(v2.profiles) do count2=count2+1 end; eq(count2,2)
local kept,keptKey=M.active(v2,"a","DRUID")
assert(keptKey=="resto-druid" and kept.name=="Resto Druid" and kept.adjustments[19288]==5); eq(kept.weights.spirit,2)
assert(M.active(v2,"b","MAGE")==nil and v2.profiles["spec-DRUID-Bear"].name=="Bear")
print("All core tests passed.")
