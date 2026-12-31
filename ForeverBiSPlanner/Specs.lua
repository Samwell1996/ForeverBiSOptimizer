local _, NS = ...
-- Starting weights per specialization; users edit them in the addon.
-- Most are from the open-source simulator wowsims/forever (MIT), whose weights are per rating
-- point. Specs with a source of their own have no weights there.
-- Specs are in talent tree order. Extra entries after the third are never picked automatically.
local perPercent={crit=14,hit=10,haste=10,expertise=10,dodge=12,parry=15,block=5}
local function w(t)
    for key,rating in pairs(perPercent) do
        if t[key] then t[key]=math.floor(t[key]*rating*100+0.5)/100 end
    end
    return t
end
local function rogue(agi,crit,haste,hit,expertise,mh,oh)
    return w{agility=agi,strength=1.1,stamina=0.01,attackPower=1,crit=crit,haste=haste,hit=hit,expertise=expertise,weaponDps=mh,offhandDps=oh}
end
local function hunter(haste)
    return w{agility=1,intellect=0.81,spirit=0.21,attackPower=0.34,rangedAttackPower=0.34,hit=1.32,crit=0.87,haste=haste,mp5=0.66,rangedDps=2.63}
end
-- Mages and warlocks: published results of the same simulator. Intellect, spirit and crit (per percent)
-- are from Swing Timer, December 28, 2026; hit and haste (per rating point) from BisBeard, v1.0.56.
local SIMS="WoWSims Forever results by Swing Timer and BisBeard"
local function caster(int,spirit,critPercent,hit,haste,schools)
    local t=w{spellDamage=1,intellect=int,spirit=spirit,stamina=0.05,hit=hit,haste=haste,mp5=0.05}
    t.crit=critPercent
    for school,value in pairs(schools) do t[school]=value end
    return t
end
NS.specs={
    WARRIOR={
        {name="Arms",effect=3.3,role="MELEE",weights=w{strength=2.2,agility=1.76,attackPower=1,hit=5.03,haste=1.29,crit=2.32,expertise=1.57,weaponDps=16.71}},
        {name="Fury",effect=3,role="MELEE",weights=w{strength=2.2,agility=1.7,attackPower=1,hit=1.69,haste=1.76,crit=2.26,expertise=2.35,weaponDps=12.59,offhandDps=2.66}},
        {name="Protection",effect=0.9,role="TANK",weights=w{stamina=1.15,strength=0.62,agility=0.56,attackPower=0.27,hit=0.04,crit=0.44,haste=0.27,expertise=2.16,defense=0.32,blockValue=0.74,dodge=0.09,parry=0.11,armor=0.07,weaponDps=1.39}}
    },
    PALADIN={
        -- Haste is an estimate.
        {name="Holy",role="HEALER",source="BisBeard and Swing Timer",weights=w{healing=1,intellect=1.79,spirit=0.48,mp5=2.61,crit=1.69,haste=0.5}},
        -- Published on a scale ten times larger.
        {name="Protection",effect=0.2,role="TANK",weights=w{stamina=0.034,strength=0.141,spellDamage=0.425,holyDamage=0.425,agility=1.38,attackPower=0.046,hit=0.172,haste=0.402,crit=0.308,expertise=1.478,defense=3.034,block=0.577,blockValue=1.127,dodge=1.558,parry=1.29,armor=0.1,weaponDps=0.585}},
        {name="Retribution",effect=4.8,role="MELEE",weights=w{strength=2.4,agility=1.79,intellect=1.11,spellDamage=1.46,holyDamage=1.46,attackPower=1,hit=6.726,crit=2.458,haste=2.067,expertise=5.341,mp5=0.03,weaponDps=14.25}}
    },
    HUNTER={
        {name="Beast Mastery",effect=1.55,role="RANGED",weights=hunter(0.84)},
        {name="Marksmanship",effect=1.4,role="RANGED",weights=hunter(0.84)},
        {name="Survival",effect=1.5,role="RANGED",weights=hunter(0.68)}
    },
    ROGUE={
        {name="Assassination",effect=3.2,role="MELEE",weights=rogue(2.06,2.02,1.93,2.8,2.77,8.44,4.16)},
        {name="Combat",effect=2.5,role="MELEE",weights=rogue(1.96,1.7,1.72,2.42,2.55,10.57,2.93)},
        {name="Subtlety",effect=2.5,role="MELEE",weights=rogue(1.93,1.63,1.43,2.12,2.42,10.47,2.27)}
    },
    PRIEST={
        {name="Discipline",role="HEALER",weights=w{healing=1,crit=0.7,haste=0.15,intellect=0.2,spirit=0.15,mp5=0.4}},
        {name="Holy",role="HEALER",weights=w{healing=1,crit=0.3,haste=0.5,intellect=0.35,spirit=0.3,mp5=0.6}},
        {name="Shadow",effect=1.8,role="CASTER",weights=w{spellDamage=1,shadowDamage=1,intellect=0.26,hit=1.2,crit=0.99,mp5=0.01}}
    },
    SHAMAN={
        {name="Elemental",effect=1.6,role="CASTER",weights=w{spellDamage=1,fireDamage=0.31,natureDamage=0.69,intellect=0.19,spirit=0.02,hit=1.18,crit=0.61,haste=1.23,mp5=0.04}},
        {name="Enhancement",effect=4.5,role="MELEE",weights=w{strength=2.2,agility=1.54,intellect=2.21,spirit=0.28,attackPower=1,hit=7.7,crit=2.91,haste=2.52,expertise=5.02,spellDamage=1.38,fireDamage=0.69,natureDamage=0.69,weaponDps=14.44}},
        -- Haste is an estimate.
        {name="Restoration",role="HEALER",source="BisBeard and Swing Timer",weights=w{healing=1,intellect=2.5,spirit=0.79,mp5=2.68,crit=1.16,haste=0.5}}
    },
    MAGE={
        {name="Arcane",effect=1.8,role="CASTER",source=SIMS,weights=caster(1.15,0.28,12.1,1.87,1.08,{arcaneDamage=1})},
        {name="Fire",effect=1.4,role="CASTER",source=SIMS,weights=caster(0.38,0.02,12.8,1.74,0.84,{fireDamage=1})}, -- haste is an estimate
        {name="Frost",effect=1.45,role="CASTER",source=SIMS,weights=caster(0.2,0.02,10.1,1.77,1.03,{frostDamage=1})}
    },
    WARLOCK={
        {name="Affliction",effect=1.15,role="CASTER",source=SIMS,weights=caster(0.33,0.01,10.8,0.59,0.7,{shadowDamage=1})}, -- haste is an estimate
        {name="Demonology",effect=1.2,role="CASTER",source=SIMS,weights=caster(0.53,0.1,13.2,1.42,0.7,{shadowDamage=0.91,fireDamage=0.09})}, -- haste is an estimate
        {name="Destruction",effect=1.25,role="CASTER",source=SIMS,weights=caster(0.43,0.15,10.1,1.1,0.74,{shadowDamage=0.73,fireDamage=0.23})}
    },
    DRUID={
        {name="Balance",effect=1.2,role="CASTER",weights=w{spellDamage=1,arcaneDamage=0.62,natureDamage=0.38,intellect=0.23,spirit=0.02,hit=1.15,crit=0.72,haste=1,mp5=0.08}},
        {name="Feral",effect=0.83,role="MELEE",weights=w{strength=0.6,agility=0.68,intellect=0.05,spirit=0.02,attackPower=0.24,hit=0.58,crit=0.53,haste=0.21,expertise=0.55,mp5=0.07,weaponDps=2.17}},
        -- The addon author's own numbers, already per percent.
        {name="Restoration",role="HEALER",source="the addon's author",weights={healing=1,spirit=1.5,mp5=2,intellect=0.7,stamina=0.2,crit=10,haste=7}},
        {name="Bear",tree=2,effect=0.7,role="TANK",weights=w{strength=0.46,agility=0.44,stamina=1.11,attackPower=0.21,hit=0.73,crit=0.35,haste=0.15,expertise=2.15,defense=1.87,dodge=0.22,armor=0.2,weaponDps=2.92}}
    }
}
-- The best gear reaches the caps of hit and expertise without trying, so an item with more of them helps less than
-- its weight says. This share of the weight counts when items are ranked. It is the price at which the best outfit
-- of the specialization ends at the cap, found with Builds.lua. Specs that stay below their caps count in full.
local price={
    WARRIOR={{hit=0.3},{},{expertise=0.8}}, PALADIN={{},{},{hit=0.55,expertise=0.75}}, HUNTER={{hit=0.6},{hit=0.6},{hit=0.6}},
    ROGUE={{hit=0.5,expertise=0.8},{hit=0.5,expertise=0.75},{hit=0.55,expertise=0.75}}, SHAMAN={{hit=0.75},{hit=0.45,expertise=0.8},{}},
    MAGE={{},{},{hit=0.85}}, DRUID={{hit=0.8},{hit=0.95}}
}
for class,list in pairs(price) do for i,t in ipairs(list) do NS.specs[class][i].price=next(t) and t or nil end end
-- "effect" is what 1 damage per second of an item effect is worth: the weight of attack power or spell
-- damage divided by the DPS that one point of it brings, from the results published by Swing Timer.
-- "sim" names the simulated character whose trinket effects count for the specialization (NS.trinketDps).
for class,list in pairs(NS.specs) do for i,spec in ipairs(list) do
    spec.weights.effectDamage=spec.effect
    if spec.effect and spec.role~="TANK" then spec.sim=class..i end
end end
-- The Weights page lists only what a class can use.
local caster={"spellDamage","intellect","spirit","stamina","mp5","crit","hit","haste"}
local heal={"healing"}
local melee={"strength","agility","attackPower","crit","hit","haste","expertise","weaponDps","stamina"}
local tank={"armor","defense","dodge"}
local shield={"parry","block","blockValue"}
local useful={
    WARRIOR={melee,{"offhandDps"},tank,shield},
    PALADIN={heal,caster,{"holyDamage"},melee,tank,shield},
    HUNTER={{"agility","intellect","spirit","stamina","mp5","attackPower","rangedAttackPower","crit","hit","haste","rangedDps","strength","weaponDps"}},
    ROGUE={melee,{"offhandDps"}},
    PRIEST={heal,caster,{"shadowDamage","holyDamage"}},
    SHAMAN={heal,caster,{"natureDamage","fireDamage","frostDamage"},melee,{"armor"}},
    MAGE={caster,{"arcaneDamage","fireDamage","frostDamage"}},
    WARLOCK={caster,{"shadowDamage","fireDamage"}},
    DRUID={heal,caster,{"arcaneDamage","natureDamage"},melee,tank}
}
function NS.usefulStats(class)
    local wanted,out={},{}
    wanted.effectDamage=true
    for _,list in ipairs(useful[class] or {}) do for _,key in ipairs(list) do wanted[key]=true end end
    for _,stat in ipairs(NS.Core.stats) do
        if wanted[stat[1]] or not useful[class] then out[#out+1]=stat end
    end
    return out
end
