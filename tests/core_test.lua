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
