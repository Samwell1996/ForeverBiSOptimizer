local _, NS = ...
local M = {}
NS.Core = M

-- Crit, hit, haste, dodge, parry, block and expertise are per percentage point.
M.stats = {
    {"healing","Healing"}, {"spellDamage","Spell damage"},
    {"arcaneDamage","Arcane damage"}, {"fireDamage","Fire damage"}, {"frostDamage","Frost damage"},
    {"holyDamage","Holy damage"}, {"natureDamage","Nature damage"}, {"shadowDamage","Shadow damage"},
    {"spellPiercing","Spell piercing"},
    {"strength","Strength"}, {"agility","Agility"}, {"stamina","Stamina"},
    {"intellect","Intellect"}, {"spirit","Spirit"}, {"mp5","Mana per 5 sec"},
    {"attackPower","Attack power"}, {"rangedAttackPower","Ranged attack power"},
    {"crit","Crit %"}, {"hit","Hit %"}, {"haste","Haste %"}, {"expertise","Expertise %"},
    {"weaponDps","Weapon DPS"}, {"weaponDamage","Weapon damage"}, {"offhandDps","Off hand DPS"},
    {"rangedDps","Ranged DPS"}, {"rangedDamage","Ranged damage"},
    {"armor","Armor"}, {"defense","Defense"}, {"dodge","Dodge %"}, {"parry","Parry %"},
    {"block","Block %"}, {"blockValue","Block value"}, {"effectDamage","Effect DPS"}
}
M.slots = {
    {"Head",1},{"Neck",2},{"Shoulders",3},{"Back",15},{"Chest",5},
    {"Wrists",9},{"Hands",10},{"Waist",6},{"Legs",7},{"Feet",8},
    {"Ring 1",11,"Ring"},{"Ring 2",12,"Ring"},
    {"Trinket 1",13,"Trinket"},{"Trinket 2",14,"Trinket"},
    {"Main hand",16,"Main hand"},{"Off hand",17,"Off hand"},{"Relic",18,"Relic"}
}
function M.copy(t)
    if type(t) ~= "table" then return t end
    local out = {}; for k,v in pairs(t) do out[k] = M.copy(v) end; return out
end
function M.finite(x)
    return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- Scoring -----------------------------------------------------------------

-- Stats that only help one kind of character. A profile without a role counts them all.
local restricted = {
    spellCrit={"crit",{HEALER=true,CASTER=true}}, meleeCrit={"crit",{MELEE=true,TANK=true}},
    rangedCrit={"crit",{RANGED=true}}, spellHit={"hit",{HEALER=true,CASTER=true}},
    meleeHit={"hit",{MELEE=true,TANK=true}}, rangedHit={"hit",{RANGED=true}},
    casterMp5={"mp5",{CASTER=true}}, -- mana from a damage spell
    -- Damage of item effects, by what sets them off.
    meleeEffect={"effectDamage",{MELEE=true,TANK=true}}, rangedEffect={"effectDamage",{RANGED=true}},
    attackEffect={"effectDamage",{MELEE=true,TANK=true,RANGED=true}}, spellEffect={"effectDamage",{HEALER=true,CASTER=true}}
}
function M.score(stats,p)
    local total=0
    for key,n in pairs(stats or {}) do
        local rule=restricted[key]
        local w=p.weights[rule and rule[1] or key]
        if M.finite(n) and M.finite(w) and (not rule or not p.role or rule[2][p.role]) then total=total+n*w end
    end
    return total
end
local dpsWeight={["Off hand"]="offhandDps",Relic="rangedDps"}
-- Abilities hit with the whole weapon, so the damage of one swing or shot matters besides the damage per second.
local damageWeight={["Main hand"]="weaponDamage",Relic="rangedDamage"}
-- What a weapon is worth, not counting its stats and effect. p.weapon has what a kind of weapon means to the
-- specialization besides that, see Specs.lua.
local function weaponScore(item,p,slot)
    if not item.dps then return 0 end
    slot=slot or item.slot
    local w,own,score=p.weights,p.weapon,item.dps*(p.weights[dpsWeight[slot] or "weaponDps"] or 0)
    if damageWeight[slot] and item.speed then score=score+item.dps*item.speed*(w[damageWeight[slot]] or 0) end
    if own and slot=="Main hand" then score=score+(item.twoHand and own.two or not item.twoHand and own.one or 0)+(item.dagger and own.dagger or 0)
    elseif own and slot=="Off hand" and item.dagger then score=score+(own.offDagger or 0) end
    return score
end
-- The DPS that the simulator measured for an item's effect with this specialization, or nil if it did not run one.
function M.simulated(item,p)
    if p.sim and item.sim then return item.sim[p.sim] or 0 end
    if p.sim and item.slot=="Trinket" and not item.unknown then return 0 end
end
-- What an effect is worth without a number from the user. Only tanks are struck in a fight.
function M.calculated(item,p)
    local dps=M.simulated(item,p)
    if dps then return dps*(p.weights.effectDamage or 0) end
    return item.struck and p.role and p.role~="TANK" and 0 or M.score(item.effect,p)
end
-- The user's number for an effect replaces the calculated one.
function M.effectScore(item,p) return p.adjustments[item.id] or M.calculated(item,p) end
-- Nobody could turn the effect into a number, neither the database nor the simulator.
function M.unvalued(item,p) return item.unknown and not M.simulated(item,p) or false end
-- Hit and expertise stop helping once nothing misses, in percent against a raid boss (level 63), from
-- wowsims/forever. Talents and buffs that give hit lower what gear needs: damage specializations have their own caps
-- in Specs.lua, and these are for everybody else. With two weapons hit goes on helping the automatic attacks for
-- another 19%; that counts half.
local CAPS={RANGED={hit=8},MELEE={hit=8,expertise=6.5},TANK={hit=8,expertise=14},CASTER={hit=17},HEALER={hit=17}}
local TWO_WEAPONS=19
M.capped={hit={"hit","meleeHit","rangedHit","spellHit"},expertise={"expertise"}}
function M.cap(p,stat) return p.caps and p.caps[stat] or p.role and CAPS[p.role][stat] end
-- How much of a stat does nothing, for so much of it from gear.
function M.beyond(p,stat,n,twoWeapons)
    local cap=M.cap(p,stat)
    if not cap or n<=cap then return 0 end
    if stat=="hit" and twoWeapons and p.role~="CASTER" and p.role~="HEALER" then
        return math.max(0,n-cap-TWO_WEAPONS)+math.min(n-cap,TWO_WEAPONS)*0.5
    end
    return n-cap
end
local function sumOf(stats,keys,p)
    local n=0
    for _,key in ipairs(keys) do
        local rule=restricted[key]
        if stats and stats[key] and (not rule or rule[2][p.role]) then n=n+stats[key] end
    end
    return n
end
function M.cappedStat(p,stats,stat) return sumOf(stats,M.capped[stat],p) end
function M.itemScore(item,p,slot)
    if not item or not item.stats then return nil end
    return M.score(item.stats,p)+M.effectScore(item,p)+weaponScore(item,p,slot)
end
-- What an item is worth when it is ranked among others: points for a stat with a cap count less, see Specs.lua.
function M.rankScore(item,p,slot)
    local score=M.itemScore(item,p,slot)
    for stat,price in pairs(score and p.price or {}) do
        score=score-sumOf(item.stats,M.capped[stat],p)*(p.weights[stat] or 0)*(1-price)
    end
    return score
end
function M.group(slot)
    for _,s in ipairs(M.slots) do if s[1]==slot then return s[3] or s[1] end end
end
function M.fits(item,slot)
    return item.slot==M.group(slot) or (slot=="Off hand" and item.oneHand and M.dualWield) or false
end
-- The stat an item is made for, if it is worth nothing to the profile: a ring with more strength than agility goes to
-- those who use strength, however good its hit is for a hunter. Items of the class itself and ranged weapons are fine.
local MAIN={"strength","agility","intellect"}
local function madeForOthers(p,item)
    local w,stats=p.weights,item.stats
    if not w or not stats or item.classes or item.slot=="Relic" then return end
    local most,useful=nil,0
    for _,stat in ipairs(MAIN) do
        local n=stats[stat] or 0
        local wanted=(w[stat] or 0)>0 or stat=="intellect" and ((w.spellDamage or 0)>0 or (w.healing or 0)>0)
        if wanted then useful=math.max(useful,n) elseif n>0 and (not most or n>stats[most]) then most=stat end
    end
    -- Spell power instead of what a fighter can use: a healer's sword is no hunter's weapon.
    local spell=math.max(stats.healing or 0,stats.spellDamage or 0)
    if (w.healing or 0)<=0 and (w.spellDamage or 0)<=0
        and spell>math.max((w.strength or 0)>0 and stats.strength or 0,(w.agility or 0)>0 and stats.agility or 0,(stats.attackPower or 0)/2) then return "spell power" end
    local any=(w.strength or 0)>0 or (w.agility or 0)>0 or (w.intellect or 0)>0
    if any and most and stats[most]>useful then return most end
end
-- Tanks that can use a shield need one: no two-handed weapon, and nothing else in the off hand. Hunters cannot
-- shoot with thrown weapons. Returns false and the reason if an item does not suit.
local SHIELD_TANK={WARRIOR=true,PALADIN=true}
function M.suits(p,item,slot,class)
    if p.role=="RANGED" and item.thrown then return false,"You cannot shoot with it" end
    if p.weapon and p.weapon.daggers and (item.dps or 0)>0 and item.slot~="Relic" and not item.dagger then return false,"You need daggers for Mutilate" end
    local other=madeForOthers(p,item)
    if other then return false,"Made for "..other.." users" end
    if p.role~="TANK" or not SHIELD_TANK[class or M.class or ""] then return true end
    if item.twoHand or (slot or item.slot)=="Off hand" and not item.shield then return false,"Tanks need a shield" end
    return true
end
-- The sets of the player's class.
function M.eachSet(fn)
    local side=NS.Data and NS.Data.faction
    local function offer(key,set)
        if (not M.class or (not set.class or set.class==M.class) and (not set.classes or set.classes[M.class]))
            and (not side or not set.side or set.side==side) then fn(key,set) end
    end
    for key,set in pairs(M.builtin or {}) do offer(key,set) end
    for key,set in pairs(M.db and M.db.sets or {}) do
        if not (M.builtin and M.builtin[key]) then offer(key,set) end
    end
end
-- A set learned from one tooltip gets all its members from the database.
function M.complete(name,set)
    for _,id in ipairs(NS.setMembers and NS.setMembers[name] or {}) do set.members[id]=true end
end
-- Whether a set was made for the profile's role. Sets learned from tooltips have no known role.
function M.setSuits(p,set)
    return not p.role or not set.shown or set.shown.ANY~=nil or set.shown[p.role]~=nil
end
-- What the weights say a set bonus is worth.
-- The simulator's number is used for a bonus that is no plain stat.
function M.bonusScore(p,rule)
    local dps=p.sim and rule.sim and (rule.sim[p.sim] or 0)
    if dps then return M.score(rule.stats,p)+dps*(p.weights.effectDamage or 0) end
    return M.score(rule.stats,p)+M.score(rule.effect,p)
end
-- The user's number for a set bonus replaces the calculated one.
function M.bonusValue(p,key,threshold,rule)
    local points=p.setPoints[key] and p.setPoints[key][threshold]
    return M.finite(points) and points or M.bonusScore(p,rule)
end
-- A bonus that no stat describes, such as a shorter cooldown, is worth nothing until the user gives it points.
function M.needsPoints(p,key,threshold,rule)
    local points=p.setPoints[key] and p.setPoints[key][threshold]
    if points or next(rule.stats or {}) or next(rule.effect or {}) or p.sim and rule.sim then return false end
    local label=rule.label or ""
    return not label:find("All Resistances",1,true) and not label:find("^When struck")
end
function M.total(p,plan)
    plan=plan or p.plan
    local out={raw=0,bonus=0,total=0,unknown=0,counts={},active={},invalid={}}
    local seen,groups={},{}
    local have,weapons={hit=0,expertise=0},0
    for slot,id in pairs(plan) do
        local item=id and p.items[id]
        if not id then -- An emptied slot.
        elseif not item or not M.fits(item,slot) then
            out.invalid[#out.invalid+1]="Invalid item in "..slot
        else
            local value=M.itemScore(item,p,slot)
            if value then out.raw=out.raw+value else out.unknown=out.unknown+1 end
            for stat,keys in pairs(M.capped) do have[stat]=have[stat]+sumOf(item.stats,keys,p) end
            if (slot=="Main hand" or slot=="Off hand") and (item.dps or 0)>0 then weapons=weapons+1 end
            if item.unique and seen[id] then out.invalid[#out.invalid+1]="Duplicate unique item: "..item.name end
            if item.uniqueGroup then
                if groups[item.uniqueGroup] then out.invalid[#out.invalid+1]="Unique-equipped conflict: "..item.uniqueGroup end
                groups[item.uniqueGroup]=true
            end
            seen[id]=true
        end
    end
    M.eachSet(function(key,set)
        local count=0
        -- A set piece counts once, even if the same item ID is equipped twice.
        for id in pairs(seen) do if set.members[id] then count=count+1 end end
        out.counts[key]=count
        for threshold,rule in pairs(set.bonuses) do
            if count>=threshold then
                local value=M.bonusValue(p,key,threshold,rule)
                out.bonus=out.bonus+value
                if not (p.setPoints[key] and p.setPoints[key][threshold]) then
                    for stat,keys in pairs(M.capped) do have[stat]=have[stat]+sumOf(rule.stats,keys,p) end
                end
                out.active[#out.active+1]={set=key,threshold=threshold,points=value,
                    open=M.needsPoints(p,key,threshold,rule)}
            end
        end
    end)
    local main=plan["Main hand"] and p.items[plan["Main hand"]]
    if main and main.twoHand and plan["Off hand"] then
        out.invalid[#out.invalid+1]="Two-handed weapon conflicts with off hand"
    end
    -- What is over a cap is taken off again.
    out.have,out.over,out.loss,out.wasted=have,{},{},0
    for stat,n in pairs(have) do
        local over,w=M.beyond(p,stat,n,weapons==2),p.weights[stat]
        if over>0 and M.finite(w) and w>0 then
            out.over[stat],out.loss[stat]=over,over*w; out.wasted=out.wasted+over*w
        end
    end
    out.total=out.raw+out.bonus-out.wasted; return out
end
-- Why points are taken off: one line for each stat over its cap, and the points. With a slot, only what the item in
-- it adds to the excess. Points under 0.5 are not worth a word.
function M.excess(p,plan,slot)
    local now,lines,points=M.total(p,plan),{},0
    local without
    if slot then
        local rest=M.copy(plan or p.plan); rest[slot]=nil
        without=M.total(p,rest)
    end
    for _,stat in ipairs({"hit","expertise"}) do
        local lost=(now.loss[stat] or 0)-(without and without.loss[stat] or 0)
        if lost>=0.5 then
            points=points+lost
            lines[#lines+1]=string.format("%s is over the cap: %.1f%%%s, and %g%% is enough. -%.0f points",
                stat=="hit" and "Hit" or "Expertise",now.have[stat],slot and " with this item" or "",M.cap(p,stat),lost)
        end
    end
    return points,lines
end
-- The bonuses that are active in one result and not in the other, or nil.
local function missing(from,other)
    local has,out={},nil
    for _,b in ipairs(other.active) do has[b.set..b.threshold]=true end
    for _,b in ipairs(from.active) do
        if not has[b.set..b.threshold] and (b.open or math.abs(b.points)>0.05) then
            out=out or {points=0,open=false}
            out[#out+1]=b.threshold; out.points=out.points+b.points; out.open=out.open or b.open
        end
    end
    if out then table.sort(out) end
    return out
end
-- also={slot=,id=} is a second item that comes with it.
function M.evaluate(p,slot,id,also)
    local candidate=M.copy(p.plan); candidate[slot]=id
    if also then candidate[also.slot]=also.id end
    local item=p.items[id]
    if slot=="Main hand" and item and item.twoHand then candidate["Off hand"]=nil end
    local now,after=M.total(p),M.total(p,candidate)
    return {item=item,plan=candidate,delta=after.total-now.total,
        bonusDelta=after.bonus-now.bonus,result=after,lost=missing(now,after),gained=missing(after,now),
        valid=#after.invalid==0,complete=after.unknown==0 and now.unknown==0}
end
-- Equipped gear, {items=,plan={[slot]=item ID}}, as a profile sees it.
function M.view(p,equip)
    return {profile=p,weights=p.weights,role=p.role,sim=p.sim,price=p.price,caps=p.caps,weapon=p.weapon,adjustments=p.adjustments,setPoints=p.setPoints,plan=equip.plan,
        items=setmetatable({},{__index=function(_,id) return equip.items[id] or NS.Data.get(id) end})}
end

-- Profiles ----------------------------------------------------------------

local function template(class,name)
    for _,spec in ipairs(NS.specs[class] or {}) do if spec.name==name then return spec end end
end
-- What a profile takes from its specialization besides the weights: see Specs.lua.
local function link(p)
    local spec=p.base and template(p.class,p.base)
    p.sim,p.price,p.caps,p.weapon=nil,nil,nil,nil
    if spec then p.sim,p.price,p.caps,p.weapon=spec.sim,spec.price,spec.caps,spec.weapon end
    return spec
end
local function fill(p)
    p.weights=p.weights or {}
    -- A stat that is new in this version starts with the value of the profile's specialization.
    local spec=link(p)
    if spec and p.weights.effectDamage==nil and next(p.weights) then p.weights.effectDamage=spec.weights.effectDamage end
    -- The weights of older versions, which knew no weapon damage: those that the user did not change get the new values.
    if spec and p.weights.weaponDamage==nil and next(p.weights) then
        for stat,old in pairs(spec.before or {}) do
            if math.abs((p.weights[stat] or 0)-old)<0.001 then p.weights[stat]=spec.weights[stat] end
        end
        for damage,dps in pairs({weaponDamage="weaponDps",rangedDamage="rangedDps"}) do
            if p.weights[dps]~=spec.weights[dps] then p.weights[damage]=0 end
        end
    end
    for _,s in ipairs(M.stats) do if not M.finite(p.weights[s[1]]) then p.weights[s[1]]=0 end end
    p.items=p.items or {}; p.plan=p.plan or {}; p.adjustments=p.adjustments or {}; p.setPoints=p.setPoints or {}
    return p
end
local function empty(t) return not next(t or {}) end
-- Version 1 shipped three Restoration Druid plans. Hide the ones the user never touched.
local seededPlans={
    ["pre-raid"]={},
    ["tier-1"]={Head=280977,Shoulders=280976,Chest=280974,Hands=280965,Legs=280971},
    ["tier-1-nonset"]={Head=278318,Shoulders=279487,Chest=278420,Hands=278947,Legs=278448}
}
local seededWeights={healing=1,spirit=1.5,mp5=2,intellect=0.7,stamina=0.2,crit=10,haste=7}
local function untouched(key,p)
    local plan=seededPlans[key]
    if not plan or not empty(p.adjustments) or not empty(p.setPoints) then return false end
    for stat,w in pairs(p.weights) do if w~=(seededWeights[stat] or 0) then return false end end
    for slot,id in pairs(p.plan) do if plan[slot]~=id then return false end end
    for slot,id in pairs(plan) do if p.plan[slot]~=id then return false end end
    return true
end
local function migrate(db)
    db.sets=db.sets or {}
    for key,p in pairs(db.profiles) do
        p.setPoints=p.setPoints or {}
        for name,set in pairs(p.sets or {}) do
            local builtin=M.builtin[name]
            if not builtin then
                local own=db.sets[name] or {members={},bonuses={},class=set.class and set.class:upper(),tier=set.tier}
                for id in pairs(set.members or {}) do own.members[id]=true end
                for n,rule in pairs(set.bonuses or {}) do
                    own.bonuses[n]=own.bonuses[n] or {label=rule.label,stats=rule.stats}
                end
                db.sets[name]=own
            end
            for n,rule in pairs(set.bonuses or {}) do
                if M.finite(rule.points) and rule.points~=0 then
                    p.setPoints[name]=p.setPoints[name] or {}; p.setPoints[name][n]=rule.points
                end
            end
        end
        p.sets=nil
        fill(p)
        if untouched(key,p) then p.hidden=true end
    end
    db.legacyActive=db.active; db.active=nil
end
-- Version 2 had a profile for every specialization. Keep the ones that were changed as own profiles.
local PRESET="resto-druid"
local function weightsChanged(p,spec)
    local zero,same=true,true
    for stat,w in pairs(p.weights) do
        if w~=0 then zero=false end
        if w~=(spec and spec.weights[stat] or 0) then same=false end
    end
    return not zero and not same
end
local function dropSpecs(db)
    local keys={}
    for key in pairs(db.profiles) do keys[#keys+1]=key end
    for _,key in ipairs(keys) do
        local p=fill(db.profiles[key])
        if p.hidden then db.profiles[key]=nil
        elseif seededPlans[key] then p.class=p.class or "DRUID"
        elseif p.spec then
            local spec=template(p.class,p.spec)
            local changed=weightsChanged(p,spec)
            local used=changed or not empty(p.adjustments) or not empty(p.setPoints) or not empty(p.plan)
            local resto=p.class=="DRUID" and p.spec=="Restoration"
            if used then
                if not changed then p.weights=fill{weights=M.copy(spec.weights)}.weights end
                p.name,p.role,p.spec,p.order=p.spec,spec and spec.role,nil,nil
            end
            db.profiles[key]=nil
            if used then db.profiles[resto and PRESET or key]=p end
        end
    end
    for _,saved in pairs(db.chars) do
        if saved.profile=="spec-DRUID-Restoration" then saved.profile=PRESET end
        saved.auto=nil
    end
end
-- Before version 4 the user's points were added to the calculated value. Keep the same totals.
local function pointsToValues(db)
    local function convert(own,key,auto)
        if own[key]==0 and auto~=0 then own[key]=nil elseif own[key] then own[key]=own[key]+auto end
    end
    for _,p in pairs(db.profiles) do
        for name,points in pairs(p.setPoints) do
            local set=M.builtin[name] or db.sets[name]
            for n,rule in pairs(set and set.bonuses or {}) do convert(points,n,M.bonusScore(p,rule)) end
        end
        for id in pairs(M.copy(p.adjustments)) do
            local item=NS.Data.any(id) or p.items[id]
            convert(p.adjustments,id,item and M.score(item.effect,p) or 0)
        end
    end
end
function M.init(db,sets)
    if type(db)~="table" then db={} end
    M.db,M.builtin=db,sets or {}
    db.profiles=db.profiles or {}; db.chars=db.chars or {}
    if (db.version or 0)<2 then migrate(db) end
    if (db.version or 0)<3 then
        dropSpecs(db)
        -- The other specializations come from M.seed.
        local spec=template("DRUID","Restoration")
        local p=db.profiles[PRESET] or {class="DRUID",role=spec.role,weights=M.copy(spec.weights)}
        p.name,p.order,p.source,p.base="Resto Druid",0,spec.source,spec.name
        db.profiles[PRESET]=p
    end
    db.sets=db.sets or {}; db.nextID=db.nextID or 1
    for name,set in pairs(db.sets) do M.complete(name,set) end
    -- Older versions let the user try items on.
    for _,p in pairs(db.profiles) do fill(p); p.plan,p.items={},{} end
    if (db.version or 0)<4 then
        pointsToValues(db)
    elseif db.version<5 then
        -- Version 4 read the talents wrongly and changed the profile of a group by merely looking at another.
        for _,saved in pairs(db.chars) do saved.groups,saved.group,saved.last=nil,nil,nil end
    end
    db.version=5
    return db
end
-- Whether another profile was made for the same specialization.
local function hasOther(db,key,class,base)
    for k,p in pairs(db.profiles) do if k~=key and p.class==class and p.base==base then return true end end
    return false
end
-- Every specialization of a class always has a profile, in talent order.
function M.seed(db,class)
    for i,spec in ipairs(NS.specs[class] or {}) do
        local resto=class=="DRUID" and spec.name=="Restoration"
        local key=resto and PRESET or "spec-"..class.."-"..spec.name
        if not db.profiles[key] and not hasOther(db,key,class,spec.name) then
            db.profiles[key]=fill{name=resto and "Resto Druid" or spec.name,class=class,role=spec.role,
                source=spec.source or "WoWSims Forever",weights=M.copy(spec.weights)}
        end
        local p=db.profiles[key]
        if p then p.order,p.base=i/10,spec.name; link(p) end
    end
end
-- A profile belongs to its class, and to the character that made it for another class.
local function usable(p,class,char) return p~=nil and (p.class==class or not p.class or p.char~=nil and p.char==char) end
function M.visible(db,class,char)
    local keys={}
    for key,p in pairs(db.profiles) do if usable(p,class,char) then keys[#keys+1]=key end end
    table.sort(keys,function(a,b)
        local x,y=db.profiles[a].order or 0,db.profiles[b].order or 0
        if x~=y then return x<y end
        return a<b
    end)
    return keys
end
-- The talent tree a profile was made for, if any. Bear shares the tree of Feral.
local function treeOf(p,class)
    if not p or p.class~=class or not p.base then return end
    for i,spec in ipairs(NS.specs[class] or {}) do
        if spec.name==p.base then return spec.tree or i end
    end
end
-- Each character has primary (1) and secondary (2) talents, saved in groups[n]={tree=,pick=}: the talent tree
-- with the most points, and the profile the user picked, if any. group is the active one, and last[tree] the
-- profile that was made or picked last for a tree.
local function talents(db,char,group)
    local saved=db.chars[char]
    if not saved then
        saved={profile=db.legacyActive}; db.chars[char]=saved; db.legacyActive=nil
    end
    saved.groups=saved.groups or {}
    if saved.profile then
        -- Before version 4 there was one profile per character. One without a specialization was a choice.
        local p=db.profiles[saved.profile]
        local tree=treeOf(p,p and p.class)
        if tree then saved.last={[tree]=saved.profile} else saved.groups[1]={pick=saved.profile} end
        saved.profile=nil
    end
    group=group or saved.group or 1
    saved.groups[group]=saved.groups[group] or {}
    return saved.groups[group],saved
end
-- The profile that belongs to a talent tree, or the first one if there is none.
local function byTalents(db,char,class,tree)
    local keys,last=M.visible(db,class,char),db.chars[char].last
    local key=tree and last and last[tree]
    if key and treeOf(db.profiles[key],class)==tree then return key end
    for _,k in ipairs(keys) do if tree and treeOf(db.profiles[k],class)==tree then return k end end
    return keys[1]
end
-- The profile for a talent group, the active one by default: the user's pick, or else the one that belongs to
-- its talents. The third value tells whether it was picked. Returns nil if the class has no profile.
function M.active(db,char,class,group)
    local own=talents(db,char,group)
    local picked=usable(db.profiles[own.pick or ""],class,char)
    local key=picked and own.pick or byTalents(db,char,class,own.tree)
    return key and db.profiles[key],key,picked
end
-- Use a profile for a talent group, or the one that belongs to its talents if key is nil.
function M.assign(db,char,class,group,key)
    local own,saved=talents(db,char,group)
    own.pick=key
    local tree=key and treeOf(db.profiles[key],class)
    if tree then saved.last=saved.last or {}; saved.last[tree]=key end
end
-- Call with the talent tree of each group and the active group. A pick ends when its talents change to another
-- tree. Returns true if anything changed.
function M.follow(db,char,class,trees,active)
    local changed=false
    for group=1,2 do
        local own=talents(db,char,group)
        local tree=trees[group]
        if tree and own.tree~=tree then
            if own.tree then own.pick=nil end
            own.tree=tree; changed=true
        end
    end
    local _,saved=talents(db,char,1)
    if (saved.group or 1)~=active then changed=true end
    saved.group=active
    return changed
end
-- spec is a starting point from NS.specs, or nil for an empty profile.
function M.create(db,char,spec,name,class)
    while db.profiles["custom-"..db.nextID] do db.nextID=db.nextID+1 end
    local key="custom-"..db.nextID
    local taken,plain,n={},name,1
    for _,k in ipairs(M.visible(db,class,char)) do taken[db.profiles[k].name]=true end
    while taken[name] do n=n+1; name=plain.." "..n end
    local p=fill{name=name,class=class,char=char,base=spec and spec.name,role=spec and spec.role,
        source=spec and (spec.source or "WoWSims Forever"),weights=M.copy(spec and spec.weights),order=db.nextID}
    db.nextID=db.nextID+1
    db.profiles[key]=p
    -- From now on it is used for its talents.
    local _,saved=talents(db,char)
    local tree=treeOf(p,class)
    if tree then saved.last=saved.last or {}; saved.last[tree]=key end
    return p,key
end
-- The last profile of a specialization stays.
function M.canRemove(db,key,class)
    local p=db.profiles[key]
    return p.class~=class or not p.base or hasOther(db,key,class,p.base)
end
function M.remove(db,key)
    db.profiles[key]=nil
    for _,saved in pairs(db.chars) do
        for _,own in pairs(saved.groups or {}) do if own.pick==key then own.pick=nil end end
    end
end
