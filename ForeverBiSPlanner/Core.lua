local _, NS = ...
local M = {}
NS.Core = M

M.stats = {
    {"healing", "Bonus healing", 1}, {"spirit", "Spirit", 1.5},
    {"mp5", "Mana / 5 sec", 2}, {"intellect", "Intellect", 0.7},
    {"stamina", "Stamina", 0.2}, {"crit", "Crit (%)", 10},
    {"haste", "Haste (%)", 7},
    {"strength", "Strength", 0}, {"agility", "Agility", 0},
    {"attackPower", "Attack power", 0}, {"armor", "Armor", 0},
    {"spellDamage", "Spell damage", 0}, {"hit", "Hit (%)", 0},
    {"defense", "Defense", 0}, {"dodge", "Dodge (%)", 0},
    {"parry", "Parry (%)", 0}, {"block", "Block (%)", 0}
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
function M.weights()
    local t={}; for _,s in ipairs(M.stats) do t[s[1]]=s[3] end; return t
end
function M.score(stats, weights)
    if not stats then return nil end
    local total=0
    for _,s in ipairs(M.stats) do
        local n,w=stats[s[1]],weights[s[1]]
        if M.finite(n) and M.finite(w) then total=total+n*w end
    end
    return total
end
function M.itemScore(item,p)
    if not item or not item.stats then return nil end
    return M.score(item.stats,p.weights) + (p.adjustments[item.id] or 0)
end
function M.newProfile(phase,name,entries,sets)
    return {phase=phase,name=name,weights=M.weights(),items=M.copy(entries or {}),
        sets=M.copy(sets or {}),plan={},adjustments={}}
end
function M.init(db, entries, sets)
    if type(db)~="table" then db={} end
    if not db.profiles or not next(db.profiles) then
        local pre,tier={},{}
        for id,item in pairs(entries) do
            tier[id]=M.copy(item)
            if item.phase=="Pre-Raid" then pre[id]=M.copy(item) end
        end
        db.profiles={
            ["pre-raid"]=M.newProfile("Pre-Raid","Resto Druid",pre,{["Feralheart Raiment"]=sets["Feralheart Raiment"]}),
            ["tier-1"]=M.newProfile("Tier 1","Resto Druid",tier,sets)
        }
        db.profiles["tier-1"].plan={Head=280977,Shoulders=280976,Chest=280974,Hands=280965,Legs=280971}
        db.profiles["tier-1"].name="Grovekeeper 5-piece"
        db.profiles["tier-1-nonset"]=M.newProfile("Tier 1","Non-set alternatives",tier,sets)
        db.profiles["tier-1-nonset"].plan={Head=278318,Shoulders=279487,Chest=278420,Hands=278947,Legs=278448}
        db.active="pre-raid"; db.nextID=1
    end
    for _,p in pairs(db.profiles) do
        p.weights=p.weights or {}; for _,s in ipairs(M.stats) do
            if not M.finite(p.weights[s[1]]) then p.weights[s[1]]=s[3] end
        end
        p.items=p.items or {}; p.sets=p.sets or {}; p.plan=p.plan or {}; p.adjustments=p.adjustments or {}
        for key,rule in pairs(sets or {}) do
            if not p.sets[key] then p.sets[key]=M.copy(rule) end
            p.sets[key].class=rule.class or p.sets[key].class
            p.sets[key].tier=rule.tier or p.sets[key].tier
        end
    end
    local specs={
        WARRIOR={"Arms","Fury","Protection"}, PALADIN={"Holy","Protection","Retribution"},
        HUNTER={"Beast Mastery","Marksmanship","Survival"}, ROGUE={"Assassination","Combat","Subtlety"},
        PRIEST={"Discipline","Holy","Shadow"}, SHAMAN={"Elemental","Enhancement","Restoration"},
        MAGE={"Arcane","Fire","Frost"}, WARLOCK={"Affliction","Demonology","Destruction"},
        DRUID={"Balance","Feral","Restoration"}
    }
    for class,names in pairs(specs) do
        for _,spec in ipairs(names) do
            local key="spec-"..class.."-"..spec
            if not db.profiles[key] then
                local p=M.newProfile("Pre-Raid",class.." / "..spec,{},sets)
                p.class,p.spec=class,spec
                for _,stat in ipairs(M.stats) do p.weights[stat[1]]=0 end
                db.profiles[key]=p
            end
        end
    end
    if not db.profiles[db.active] then db.active=next(db.profiles) end
    db.version=1; db.nextID=db.nextID or 1
    return db
end
function M.duplicate(db,name,phase)
    local p=M.copy(db.profiles[db.active])
    p.name=name; p.phase=phase or p.phase
    local id="custom-"..db.nextID
    repeat db.nextID=db.nextID+1
        if db.profiles[id] then id="custom-"..db.nextID else break end
    until false
    db.profiles[id]=p; db.active=id; return p
end
function M.group(slot)
    for _,s in ipairs(M.slots) do if s[1]==slot then return s[3] or s[1] end end
end
function M.setValue(rule,weights)
    local statScore = M.score(rule.stats or {}, weights)
    local effectScore = M.finite(rule.points) and rule.points or 0
    return statScore + effectScore
end
function M.total(p,plan)
    local out={raw=0,bonus=0,total=0,unknown=0,counts={},active={},invalid={}}
    local seen,groups={},{}
    for slot,id in pairs(plan or p.plan) do
        local item=p.items[id]
        if not item or (item.slot~=M.group(slot)) then
            out.invalid[#out.invalid+1]="Invalid item in "..slot
        else
            local value=M.itemScore(item,p)
            if value then out.raw=out.raw+value else out.unknown=out.unknown+1 end
            if item.unique and seen[id] then out.invalid[#out.invalid+1]="Duplicate unique item: "..item.name end
            if item.uniqueGroup then
                if groups[item.uniqueGroup] then out.invalid[#out.invalid+1]="Unique-equipped conflict: "..item.uniqueGroup end
                groups[item.uniqueGroup]=true
            end
            seen[id]=true
        end
    end
    for key,set in pairs(p.sets) do
        local count=0
        -- A set piece counts once, even if an item ID is accidentally equipped twice.
        for id in pairs(seen) do if set.members[id] then count=count+1 end end
        out.counts[key]=count
        local highest
        for threshold,rule in pairs(set.bonuses) do
            if count>=threshold then
                if set.mode=="highest" then
                    if not highest or threshold>highest then highest=threshold end
                else
                    local value=M.setValue(rule,p.weights)
                    out.bonus=out.bonus+value
                    out.active[#out.active+1]={set=key,threshold=threshold,points=value}
                end
            end
        end
        if highest then
            local value=M.setValue(set.bonuses[highest],p.weights)
            out.bonus=out.bonus+value
            out.active[#out.active+1]={set=key,threshold=highest,points=value}
        end
    end
    local main=(plan or p.plan)["Main hand"]
    if main and p.items[main] and p.items[main].twoHand and (plan or p.plan)["Off hand"] then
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
function M.rank(p,slot)
    local items={}
    for id,item in pairs(p.items) do
        if item.slot==M.group(slot) then
            local e=M.evaluate(p,slot,id); e.raw=M.itemScore(item,p)
            items[#items+1]=e
        end
    end
    table.sort(items,function(a,b)
        if a.valid~=b.valid then return a.valid end
        if (a.raw~=nil)~=(b.raw~=nil) then return a.raw~=nil end
        if a.delta~=b.delta then return a.delta>b.delta end
        return a.item.id<b.item.id
    end)
    return items
end
