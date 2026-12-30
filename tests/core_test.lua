local NS={}
for _,file in ipairs({"Core","Catalog","Items","UI","Main"}) do
    local chunk,err=loadfile("ForeverBiSPlanner/"..file..".lua")
    assert(chunk,err)
    if file~="UI" and file~="Main" then chunk("ForeverBiSPlanner",NS) end
end
local M=NS.Core
local function eq(got,expected,msg)
    assert(math.abs(got-expected)<0.00001,(msg or "Expected")..": "..expected..", got "..got)
end
local db=M.init(nil,NS.catalog,NS.sets)
local pre,tier=db.profiles["pre-raid"],db.profiles["tier-1"]
eq(M.itemScore(pre.items[14553],pre),73.8)
eq(M.itemScore(pre.items[18510],pre),50.6)
eq(M.itemScore(pre.items[22334],pre),46.3)
assert(not pre.items[280977] and tier.items[280977])
assert(db.profiles["tier-1-nonset"].plan.Head==278318)
tier.plan={Head=280977,Shoulders=280976,Chest=280974,Hands=280965}
eq(M.total(tier).bonus,41)
tier.sets["Grovekeeper Raiment"].bonuses[5].points=60
local e=M.evaluate(tier,"Legs",280971)
eq(e.bonusDelta,60)
assert(e.valid)
tier.plan=e.plan
eq(M.total(tier).bonus,101)
local swap=M.evaluate(tier,"Head",278318)
eq(swap.bonusDelta,-60)
tier.weights.spirit=2
eq(M.total(tier).bonus,106)
eq(pre.weights.spirit,1.5)
tier.sets["Grovekeeper Raiment"].mode="highest"
eq(M.total(tier).bonus,60)
tier.sets["Grovekeeper Raiment"].mode="cumulative"
tier.plan["Ring 1"]=275983
assert(not M.evaluate(tier,"Ring 2",275979).valid)
db.active="tier-1"
local clone=M.duplicate(db,"Alt")
clone.weights.spirit=9; assert(tier.weights.spirit==2)
clone.sets["Grovekeeper Raiment"].bonuses[5].points=99
eq(tier.sets["Grovekeeper Raiment"].bonuses[5].points,60)
assert(M.init(db,NS.catalog,NS.sets).profiles[db.active].weights.spirit==9)
local s=NS.Items.parse({
    "+14 Spirit","+10 Stamina",
    "Equip: Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects.",
    "Restores +6 mana per 5 sec.","Equip: Improves your chance to get a critical strike by 1.0%.",
    "(2) Set : Increases Spirit by 10."
})
eq(s.healing,33); eq(s.spirit,14); eq(s.mp5,6); eq(s.crit,1); eq(s.spellDamage,11)
assert(NS.Items.id("|Hitem:14553:0:0|h[Sash of Mercy]|h")==14553)
assert(NS.Items.id("text")==nil)
print("All core tests passed.")

-- Profiles: all talent trees, legacy migration and independent SavedVariables.
local old=M.newProfile("Tier 1","Legacy custom",NS.catalog,NS.sets)
old.weights.spirit=4.25
old.adjustments[14553]=19
old.sets["Grovekeeper Raiment"].bonuses[5].points=71
local migrated=M.init({version=1,active="custom-1",nextID=1,profiles={["custom-1"]=old}},NS.catalog,NS.sets)
assert(migrated.profiles["custom-1"].class=="DRUID" and old.spec=="Restoration")
eq(old.weights.spirit,4.25)
eq(old.adjustments[14553],19)
eq(old.sets["Grovekeeper Raiment"].bonuses[5].points,71)
local count=0
for _,class in ipairs(M.classes) do
    for _,spec in ipairs(M.specializations[class]) do
        assert(#M.profileIDs(migrated,class,spec)>=1)
        count=count+1
    end
end
assert(count==27)
assert(not M.validSpec("MAGE","Feral"))
assert(not M.createProfile(migrated,"MAGE","Feral","Invalid"))
M.bindCharacter(migrated,"Realm:DruidOne","DRUID")
assert(migrated.active=="custom-1")
local raid,raidID=M.duplicate(migrated,"Raid healing")
assert(raidID~="custom-1" and raid.class=="DRUID" and raid.spec=="Restoration")
raid.weights.spirit=1.5
raid.adjustments[14553]=40
raid.sets["Grovekeeper Raiment"].bonuses[5].points=90
eq(old.weights.spirit,4.25)
eq(old.adjustments[14553],19)
eq(old.sets["Grovekeeper Raiment"].bonuses[5].points,71)
local feral,feralID=M.createProfile(migrated,"DRUID","Feral","Cat DPS")
eq(feral.weights.spirit,0)
assert(not next(feral.adjustments))
feral.weights.agility=2
assert(not M.createProfile(migrated,"DRUID","Feral","cat dps"))
assert(not M.renameProfile(migrated,feralID,"   "))
assert(M.renameProfile(migrated,feralID,"Cat raid"))
M.selectSpec(migrated,"DRUID","Restoration")
assert(migrated.active==raidID)
M.selectSpec(migrated,"DRUID","Feral")
assert(migrated.active==feralID)
M.bindCharacter(migrated,"Realm:MageOne","MAGE")
assert(migrated.profiles[migrated.active].class=="MAGE")
local fire,fireID=M.createProfile(migrated,"MAGE","Fire","Raid")
fire.weights.crit=12
M.bindCharacter(migrated,"Realm:DruidOne","DRUID")
assert(migrated.active==feralID)
local reloaded=M.init(M.copy(migrated),NS.catalog,NS.sets)
M.bindCharacter(reloaded,"Realm:MageOne","MAGE")
assert(reloaded.active==fireID)
M.bindCharacter(reloaded,"Realm:DruidOne","DRUID")
assert(reloaded.active==feralID)
M.selectSpec(reloaded,"DRUID","Restoration")
assert(reloaded.active==raidID)
eq(reloaded.profiles[raidID].weights.spirit,1.5)
eq(reloaded.profiles[feralID].weights.agility,2)
eq(reloaded.profiles[fireID].weights.crit,12)

-- Discovered set facts are shared, user-assigned values are not.
NS.db=reloaded
NS.Items.discoverSet(999001,{"Test Discovery (1/3)","(2) Set : Restores 8 Mana per 5 sec.","(3) Set: Special proc"})
local r1=reloaded.profiles[raidID].sets["Test Discovery"]
local r2=reloaded.profiles[feralID].sets["Test Discovery"]
assert(r1 and r2)
r1.bonuses[3].points=50
assert(r2.bonuses[3].points==nil)
local blank=M.createProfile(reloaded,"DRUID","Restoration","New healing")
assert(blank.sets["Test Discovery"].members[999001])
assert(blank.sets["Test Discovery"].bonuses[3].points==nil)
eq(blank.sets["Test Discovery"].bonuses[2].stats.mp5,8)
assert(blank.sets["Grovekeeper Raiment"].bonuses[5].points==0)
print("All profile tests passed.")

-- Exercise the profile manager's click handlers without a live game client.
local widgets={}
local methods={}
local widgetMT={__index=function(_,key)
    if key=="_fbpBackground" or key=="text" or key=="itemIcon" then return nil end
    return methods[key] or function() end
end}
local function widget(kind,parent)
    local obj=setmetatable({kind=kind,parent=parent,scripts={},visible=true,value=""},widgetMT)
    widgets[#widgets+1]=obj
    return obj
end
function methods:CreateTexture() return widget("Texture",self) end
function methods:CreateFontString() return widget("FontString",self) end
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:SetText(value) self.value=value end
function methods:GetText() return self.value end
function methods:Show() self.visible=true end
function methods:Hide() self.visible=false end
function methods:IsShown() return self.visible end
function methods:SetShown(value) self.visible=value end
function methods:SetParent(parent) self.parent=parent end
function methods:GetWidth() return 1920 end
function methods:GetHeight() return 1080 end
function CreateFrame(kind,_,parent) return widget(kind,parent) end
function GetInventoryItemLink() return nil end
unpack=unpack or table.unpack
UIParent=widget("Frame")
local function click(name)
    for _,obj in ipairs(widgets) do
        if obj.kind=="Button" and obj.visible and rawget(obj,"text") and obj.text:GetText()==name then
            return obj.scripts.OnClick(obj)
        end
    end
    error("Missing button: "..name)
end
local function input(value)
    for _,obj in ipairs(widgets) do
        if obj.kind=="EditBox" and obj.visible then obj:SetText(value); return end
    end
    error("Missing profile name field")
end
local uiDB=M.init(nil,NS.catalog,NS.sets)
NS.db=uiDB
M.bindCharacter(uiDB,"Realm:Test","DRUID")
assert(loadfile("ForeverBiSPlanner/UI.lua"))("ForeverBiSPlanner",NS)
NS.UI.open()
click("Manage profiles")
click("Mage")
click("Fire")
assert(uiDB.profiles[uiDB.active].class=="MAGE" and uiDB.profiles[uiDB.active].spec=="Fire")
click("Druid")
assert(uiDB.profiles[uiDB.active].spec=="Restoration")
click("Feral")
input("Cat UI")
click("New")
assert(uiDB.profiles[uiDB.active].name=="Cat UI" and uiDB.profiles[uiDB.active].spec=="Feral")
local uiFeral=uiDB.active
input("Cat UI Copy")
click("Duplicate")
assert(uiDB.active~=uiFeral and uiDB.profiles[uiDB.active].name=="Cat UI Copy")
click("Restoration")
assert(uiDB.profiles[uiDB.active].spec=="Restoration")
click("Feral")
assert(uiDB.profiles[uiDB.active].name=="Cat UI Copy")
click("Cat UI")
assert(uiDB.active==uiFeral)
input("Cat UI Renamed")
click("Rename")
assert(uiDB.profiles[uiFeral].name=="Cat UI Renamed")
click("Weights")
click("Clear weights")
click("Save weights")
assert(uiDB.profiles[uiFeral].weights.agility==0)
print("All profile UI handler tests passed.")

-- Regression: 36 live-tier definitions, dynamic membership, duplicate thresholds,
-- raw vs custom points, and newly learned set data during a read.
local counts={}
for _,set in pairs(NS.sets) do counts[set.tier]=(counts[set.tier] or 0)+1 end
assert(counts.T0==9 and counts["T0.5"]==9 and counts.T1==18)
eq(NS.sets["Grovekeeper Raiment"].bonuses[4].stats.spellDamage,9)
local name,size,rules=NS.Items.parseSet({
    "Feralheart Raiment (4/8)",
    "(2) Set : +8 All Resistances.",
    "(3) Set : Restores 8 mana per 5 sec.",
    "(6) Set : +40 Attack Power.",
    "(6) Set : Increases damage and healing done by magical spells and effects by up to 23.",
    "(6) Set : +40 Attack Power."
})
assert(name=="Feralheart Raiment" and size==8)
eq(rules[2].stats.allResistance,8)
eq(rules[3].stats.mp5,8)
eq(rules[6].stats.attackPower,40)
eq(rules[6].stats.spellDamage,23)
eq(rules[6].stats.healing,23)
local _,_,mixed=NS.Items.parseSet({
    "Grovekeeper Eclipse (0/6)",
    "(4) Set: Increases damage done by your spells and effects by up to 21 when fighting Demons.",
    "(4) Set: Increases damage and healing done by magical spells and effects by up to 14.",
    "(2) Set: Increases Spirit by 10.",
    "(5) Set: Reduces the cooldown of your Swiftmend spell by 3.0 sec."
})
assert(mixed[4].custom and mixed[5].custom)
eq(mixed[4].stats.spellDamage,14)
eq(mixed[2].stats.spirit,10)
assert(not mixed[5].stats)
eq(NS.Items.parse({"Increases Defense by 7."}).defense,7)
eq(NS.Items.parse({"Increases your attack speed and casting speed by 1%."}).haste,1)
eq(NS.Items.parse({"Reduces the chance for your melee attacks to be Dodged or Parried by 1.2%."}).expertise,1.2)

local regression=M.init(nil,NS.catalog,NS.sets)
local rp=regression.profiles["pre-raid"]
rp.items={}; rp.plan={}; rp.equipped=true
local slotNames={"Head","Shoulders","Chest","Hands","Legs"}
for i,slot in ipairs(slotNames) do
    local id=990000+i
    rp.items[id]={id=id,name="Unseeded set piece "..i,slot=slot,setID=2112,stats={healing=10}}
    rp.plan[slot]=id
end
rp.sets["Grovekeeper Raiment"].bonuses[5].points=60
rp.weights.healing=1; rp.weights.spirit=1.5; rp.weights.spellDamage=0
local total=M.total(rp)
eq(total.counts["Grovekeeper Raiment"],5)
eq(total.raw,50)
eq(total.bonus,101)
rp.items[990099]={id=990099,name="Nonset",slot="Legs",stats={healing=30}}
local change=M.evaluate(rp,"Legs",990099)
eq(change.delta,-40)
eq(change.bonusDelta,-60)
assert(#change.setChanges==1 and not change.setChanges[1].gained and change.setChanges[1].threshold==5)
-- Reverse the change: the fifth piece regains its special points.
rp.plan.Legs=990099
local gain=M.evaluate(rp,"Legs",990005)
eq(gain.delta,40)
assert(gain.setChanges[1].gained)
-- Old profiles gain corrected raw stats and preserve effect values.
rp.sets["Grovekeeper Raiment"].bonuses[4].stats={healing=26}
local migratedAgain=M.init(M.copy(regression),NS.catalog,NS.sets)
eq(migratedAgain.profiles["pre-raid"].sets["Grovekeeper Raiment"].bonuses[4].stats.spellDamage,9)
eq(migratedAgain.profiles["pre-raid"].sets["Grovekeeper Raiment"].bonuses[5].points,60)
-- Live GetItemInfo's sixteenth return provides the real item set ID.
NS.db=regression
C_Item={
    GetItemInfo=function()
        return "Test piece",nil,nil,nil,nil,nil,nil,nil,"INVTYPE_HEAD",nil,nil,nil,nil,nil,nil,2112
    end,
    GetItemSetInfo=function() return "Grovekeeper Raiment" end
}
local live=NS.Items.read(991234,{lines={{leftText="+10 Spirit"},{leftText="Grovekeeper Raiment (0/6)"},{leftText="(2) Set: Increases Spirit by 10."}}})
assert(live.setID==2112 and live.setName=="Grovekeeper Raiment")
eq(live.stats.spirit,10)
assert(regression.profiles["pre-raid"].sets["Grovekeeper Raiment"].members[991234])
C_Item=nil
-- Two actually equipped Artisan's Tier items must not disable every comparison.
rp.items[990001].uniqueGroup="Artisan's Tier"
rp.items[990002].uniqueGroup="Artisan's Tier"
assert(#M.total(rp).invalid==0)
rp.items[990099].uniqueGroup="Artisan's Tier"
rp.plan.Legs=990005
assert(not M.evaluate(rp,"Legs",990099).valid)
rp.items[990099].uniqueGroup=nil
print("All set scoring regression tests passed.")
-- Dual wield is valid for real generic one-handed weapons.
rp.items[992000]={id=992000,name="One hand",slot="Main hand",oneHand=true,stats={attackPower=20}}
rp.plan["Off hand"]=992000
assert(#M.total(rp).invalid==0)
-- The revised editor can navigate all nine class catalogs and save custom points.
NS.db=regression
NS.UI.refresh()
click("Set bonuses")
click("T1")
click("Druid  >")
assert(NS.UI.setClass=="Warrior")
assert(NS.UI.setKey=="Battlegear of Glory" or NS.UI.setKey=="Battleplate of Glory")
click("Save points")
click("T0.5")
assert(NS.UI.setKey=="Battlegear of Heroism")
print("All set editor and equipment tests passed.")
