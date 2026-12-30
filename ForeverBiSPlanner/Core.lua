local _, NS = ...
local M = {}
NS.Core = M

-- Crit, hit, haste, dodge, parry, block and expertise are per percentage point.
M.stats = {
    {"healing","Healing"}, {"spellDamage","Spell damage"},
    {"arcaneDamage","Arcane damage"}, {"fireDamage","Fire damage"}, {"frostDamage","Frost damage"},
    {"holyDamage","Holy damage"}, {"natureDamage","Nature damage"}, {"shadowDamage","Shadow damage"},
    {"strength","Strength"}, {"agility","Agility"}, {"stamina","Stamina"},
    {"intellect","Intellect"}, {"spirit","Spirit"}, {"mp5","Mana per 5 sec"},
    {"attackPower","Attack power"}, {"rangedAttackPower","Ranged attack power"},
    {"crit","Crit %"}, {"hit","Hit %"}, {"haste","Haste %"}, {"expertise","Expertise %"},
    {"weaponDps","Weapon DPS"}, {"offhandDps","Off hand DPS"}, {"rangedDps","Ranged DPS"},
    {"armor","Armor"}, {"defense","Defense"}, {"dodge","Dodge %"}, {"parry","Parry %"},
    {"block","Block %"}, {"blockValue","Block value"}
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
    meleeHit={"hit",{MELEE=true,TANK=true}}, rangedHit={"hit",{RANGED=true}}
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
function M.itemScore(item,p,slot)
    if not item or not item.stats then return nil end
    local dps=(item.dps or 0)*(p.weights[dpsWeight[slot or item.slot] or "weaponDps"] or 0)
    return M.score(item.stats,p)+dps+(p.adjustments[item.id] or 0)
end
function M.group(slot)
    for _,s in ipairs(M.slots) do if s[1]==slot then return s[3] or s[1] end end
end
function M.fits(item,slot)
    return item.slot==M.group(slot) or (slot=="Off hand" and item.oneHand) or false
end
function M.eachSet(fn)
    for key,set in pairs(M.builtin or {}) do fn(key,set) end
    for key,set in pairs(M.db and M.db.sets or {}) do
        if not (M.builtin and M.builtin[key]) then fn(key,set) end
    end
end
-- Stat bonuses follow the weights; the user's points are added on top.
function M.bonusValue(p,key,threshold,rule)
    local points=p.setPoints[key] and p.setPoints[key][threshold]
    return M.score(rule.stats,p)+(M.finite(points) and points or 0)
end
function M.total(p,plan)
    plan=plan or p.plan
    local out={raw=0,bonus=0,total=0,unknown=0,counts={},active={},invalid={}}
    local seen,groups={},{}
    for slot,id in pairs(plan) do
        local item=id and p.items[id]
        if not id then -- An emptied slot.
        elseif not item or not M.fits(item,slot) then
            out.invalid[#out.invalid+1]="Invalid item in "..slot
        else
            local value=M.itemScore(item,p,slot)
            if value then out.raw=out.raw+value else out.unknown=out.unknown+1 end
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
                out.active[#out.active+1]={set=key,threshold=threshold,points=value}
            end
        end
    end)
    local main=plan["Main hand"] and p.items[plan["Main hand"]]
    if main and main.twoHand and plan["Off hand"] then
        out.invalid[#out.invalid+1]="Two-handed weapon conflicts with off hand"
    end
    out.total=out.raw+out.bonus; return out
end
function M.evaluate(p,slot,id)
    local candidate=M.copy(p.plan); candidate[slot]=id
    local item=p.items[id]
    if slot=="Main hand" and item and item.twoHand then candidate["Off hand"]=nil end
    local now,after=M.total(p),M.total(p,candidate)
    return {item=item,plan=candidate,delta=after.total-now.total,
        bonusDelta=after.bonus-now.bonus,result=after,
        valid=#after.invalid==0,complete=after.unknown==0 and now.unknown==0}
end
-- The profile's planned items laid over what is equipped.
-- plan[slot]=item ID replaces the equipped item, plan[slot]=false empties the slot.
function M.view(p,equip,ignorePlan)
    local plan=M.copy(equip.plan)
    if not ignorePlan then
        for slot,id in pairs(p.plan) do
            if id==false then plan[slot]=nil elseif p.items[id] then plan[slot]=id end
        end
    end
    return {weights=p.weights,role=p.role,adjustments=p.adjustments,setPoints=p.setPoints,plan=plan,
        items=setmetatable({},{__index=function(_,id) return equip.items[id] or p.items[id] end})}
end
function M.choose(p,equip,slot,item)
    p.items[item.id]=item
    if equip.plan[slot]==item.id then p.plan[slot]=nil else p.plan[slot]=item.id end
    if slot=="Main hand" then
        if item.twoHand and equip.plan["Off hand"] then p.plan["Off hand"]=false
        elseif item.twoHand then p.plan["Off hand"]=nil
        elseif p.plan["Off hand"]==false then p.plan["Off hand"]=nil end
    end
end

-- Profiles ----------------------------------------------------------------

local function fill(p)
    p.weights=p.weights or {}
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
function M.specKey(class,name) return "spec-"..class.."-"..name end
function M.init(db,entries,sets)
    if type(db)~="table" then db={} end
    M.db,M.builtin=db,sets or {}
    db.profiles=db.profiles or {}
    local old=(db.version or 0)<2
    if old then migrate(db) end
    db.sets=db.sets or {}; db.chars=db.chars or {}; db.nextID=db.nextID or 1
    for class,list in pairs(NS.specs) do
        for i,spec in ipairs(list) do
            local key=M.specKey(class,spec.name)
            local p=db.profiles[key]
            local blank=not p
            if p and old then
                blank=true
                for _,w in pairs(p.weights) do if w~=0 then blank=false end end
            end
            p=p or {}; db.profiles[key]=p
            p.name,p.class,p.spec,p.order,p.role=spec.name,class,spec.name,i,spec.role
            if blank then p.weights=M.copy(spec.weights) end
            fill(p)
        end
    end
    local resto=db.profiles[M.specKey("DRUID","Restoration")]
    if old then
        for id,item in pairs(entries or {}) do resto.items[id]=resto.items[id] or M.copy(item) end
        for key in pairs(seededPlans) do
            local p=db.profiles[key]
            if p and p.hidden then
                for id,item in pairs(p.items) do resto.items[id]=resto.items[id] or item end
            end
        end
    end
    for _,p in pairs(db.profiles) do fill(p) end
    db.version=2
    return db
end
function M.visible(db,class)
    local keys={}
    for key,p in pairs(db.profiles) do
        if not p.hidden and (p.class==class or not p.class) then keys[#keys+1]=key end
    end
    local function custom(key) return not db.profiles[key].spec end
    table.sort(keys,function(a,b)
        if custom(a)~=custom(b) then return custom(b) end
        local x,y=db.profiles[a].order or 0,db.profiles[b].order or 0
        if x~=y then return x<y end
        return a<b
    end)
    return keys
end
-- The active profile is stored per character. It follows talents until the user picks one.
function M.active(db,char,class,specIndex)
    local saved=db.chars[char]
    if not saved then
        saved={auto=true}; db.chars[char]=saved
        local legacy=db.legacyActive and db.profiles[db.legacyActive]
        if legacy and not legacy.hidden and (legacy.class==class or not legacy.class) then
            saved.profile,saved.auto=db.legacyActive,false
        end
        db.legacyActive=nil
    end
    local p=saved.profile and db.profiles[saved.profile]
    local usable=p and not p.hidden and (p.class==class or not p.class)
    if saved.auto or not usable then
        local list=NS.specs[class]
        local spec=list and (list[specIndex or 0] or (not usable and list[1]))
        if spec then saved.profile=M.specKey(class,spec.name) end
        if not usable then saved.auto=true end
    end
    return saved.profile and db.profiles[saved.profile],saved.profile
end
function M.select(db,char,key) db.chars[char]={profile=key,auto=false} end
function M.create(db,char,source,name,class)
    local p=fill({name=name,class=class,role=source.role,weights=M.copy(source.weights),
        items=M.copy(source.items),adjustments=M.copy(source.adjustments),setPoints=M.copy(source.setPoints)})
    while db.profiles["custom-"..db.nextID] do db.nextID=db.nextID+1 end
    local key="custom-"..db.nextID
    p.order=db.nextID; db.nextID=db.nextID+1
    db.profiles[key]=p; M.select(db,char,key)
    return p,key
end
function M.remove(db,key)
    local p=db.profiles[key]
    if not p or p.spec then return false end
    db.profiles[key]=nil
    for _,saved in pairs(db.chars) do if saved.profile==key then saved.profile,saved.auto=nil,true end end
    return true
end
