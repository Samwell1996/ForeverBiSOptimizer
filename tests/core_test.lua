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
