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
    {"parry", "Parry (%)", 0}, {"block", "Block (%)", 0},
    {"hp5", "Health / 5 sec", 0}, {"allResistance", "All resistances", 0},
    {"expertise", "Reduced dodge/parry (%)", 0}
}
M.slots = {
    {"Head",1},{"Neck",2},{"Shoulders",3},{"Back",15},{"Chest",5},
    {"Wrists",9},{"Hands",10},{"Waist",6},{"Legs",7},{"Feet",8},
    {"Ring 1",11,"Ring"},{"Ring 2",12,"Ring"},
    {"Trinket 1",13,"Trinket"},{"Trinket 2",14,"Trinket"},
    {"Main hand",16,"Main hand"},{"Off hand",17,"Off hand"},{"Relic",18,"Relic"}
}
M.classes={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
M.specializations={
    WARRIOR={"Arms","Fury","Protection"}, PALADIN={"Holy","Protection","Retribution"},
    HUNTER={"Beast Mastery","Marksmanship","Survival"}, ROGUE={"Assassination","Combat","Subtlety"},
    PRIEST={"Discipline","Holy","Shadow"}, SHAMAN={"Elemental","Enhancement","Restoration"},
    MAGE={"Arcane","Fire","Frost"}, WARLOCK={"Affliction","Demonology","Destruction"},
    DRUID={"Balance","Feral","Restoration"}
}
function M.className(class)
    return class:sub(1,1)..class:sub(2):lower()
end
function M.validSpec(class,spec)
    for _,name in ipairs(M.specializations[class] or {}) do
        if name==spec then return true end
    end
    return false
end
local function specKey(class,spec) return class..":"..spec end
local function defaultID(class,spec) return "spec-"..class.."-"..spec end
local characterKeys=setmetatable({},{__mode="k"})
local function selections(db)
    local key=characterKeys[db]
    if not key then return db.selection end
    return db.characters[key]
end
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
function M.blankWeights()
    local t={}; for _,s in ipairs(M.stats) do t[s[1]]=0 end; return t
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
    entries,sets=entries or {},sets or {}
    db.selection=db.selection or {bySpec={},byClass={}}
    db.selection.bySpec=db.selection.bySpec or {}
    db.selection.byClass=db.selection.byClass or {}
    db.characters=db.characters or {}
    db.discoveredSets=db.discoveredSets or {}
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
    for id,p in pairs(db.profiles) do
        -- All classless profiles from the old planner were Resto Druid presets or copies.
        if not M.validSpec(p.class,p.spec) then
            local class,spec=id:match("^spec%-(%u+)%-(.+)$")
            if not M.validSpec(class,spec) then class,spec="DRUID","Restoration" end
            p.class,p.spec=class,spec
        end
        p.weights=p.weights or {}; for _,s in ipairs(M.stats) do
            if not M.finite(p.weights[s[1]]) then p.weights[s[1]]=0 end
        end
        p.items=p.items or {}; p.sets=p.sets or {}; p.plan=p.plan or {}; p.adjustments=p.adjustments or {}
        for key,set in pairs(p.sets) do
            if (tonumber(db.version) or 0)<2 and set.discovered then
                local raw=db.discoveredSets[key] or {mode="cumulative",members={},bonuses={},discovered=true}
                db.discoveredSets[key]=raw
                for id in pairs(set.members or {}) do raw.members[id]=true end
                for n,rule in pairs(set.bonuses or {}) do
                    if not raw.bonuses[n] then raw.bonuses[n]={label=rule.label,stats=M.copy(rule.stats)} end
                end
            end
        end
        for key,definition in pairs(sets or {}) do
            local set=p.sets[key]
            if not set then p.sets[key]=M.copy(definition)
            else
                set.class=definition.class or set.class
                set.tier=definition.tier or set.tier
                set.id=definition.id or set.id
                set.pieceCount=definition.pieceCount or set.pieceCount
                set.members=set.members or {}; set.bonuses=set.bonuses or {}
                for id in pairs(definition.members or {}) do set.members[id]=true end
                for n,raw in pairs(definition.bonuses or {}) do
                    local saved=set.bonuses[n]
                    if not saved then set.bonuses[n]=M.copy(raw)
                    else
                        -- Update factual stat data and labels, never erase the user's effect score.
                        saved.stats=M.copy(raw.stats)
                        saved.label=raw.label
                        saved.custom=raw.custom
                    end
                end
            end
        end
    end
    for _,class in ipairs(M.classes) do
        for _,spec in ipairs(M.specializations[class]) do
            local key=defaultID(class,spec)
            if not db.profiles[key] then
                local p=M.newProfile("Pre-Raid",spec,{},sets)
                p.class,p.spec=class,spec
                p.weights=M.blankWeights()
                db.profiles[key]=p
            end
        end
    end
    if not db.profiles[db.active] then db.active=defaultID("DRUID","Restoration") end
    db.version=3; db.nextID=tonumber(db.nextID) or 1
    return db
end
function M.profileIDs(db,class,spec)
    local ids={}
    for id,p in pairs(db.profiles) do
        if p.class==class and p.spec==spec then ids[#ids+1]=id end
    end
    table.sort(ids,function(a,b)
        local an,bn=db.profiles[a].name:lower(),db.profiles[b].name:lower()
        if an==bn then return a<b end
        return an<bn
    end)
    return ids
end
function M.selectProfile(db,id)
    local p=db.profiles[id]
    if not p then return nil end
    local sel=selections(db)
    db.active=id
    sel.active=id
    sel.bySpec[specKey(p.class,p.spec)]=id
    sel.byClass[p.class]=id
    return p
end
function M.selectSpec(db,class,spec)
    if not M.validSpec(class,spec) then return nil end
    local id=selections(db).bySpec[specKey(class,spec)]
    local p=db.profiles[id]
    if not p or p.class~=class or p.spec~=spec then id=defaultID(class,spec) end
    return M.selectProfile(db,id)
end
function M.selectClass(db,class)
    if not M.specializations[class] then return nil end
    local id=selections(db).byClass[class]
    local p=db.profiles[id]
    if p and p.class==class then return M.selectProfile(db,id) end
    return M.selectSpec(db,class,M.specializations[class][1])
end
function M.bindCharacter(db,key,class)
    if type(key)~="string" or key=="" or not M.specializations[class] then return end
    if characterKeys[db]==key then return end
    characterKeys[db]=key
    local sel=db.characters[key] or {}
    db.characters[key]=sel
    sel.bySpec=sel.bySpec or {}; sel.byClass=sel.byClass or {}
    if db.profiles[sel.active] then return M.selectProfile(db,sel.active) end
    local old=db.profiles[db.active]
    if old and old.class==class then return M.selectProfile(db,db.active) end
    local last=db.selection.byClass[class]
    if db.profiles[last] and db.profiles[last].class==class then return M.selectProfile(db,last) end
    return M.selectClass(db,class)
end
local function cleanName(name)
    if type(name)~="string" then return nil end
    name=name:match("^%s*(.-)%s*$")
    if name=="" or #name>80 then return nil end
    return name
end
local function nameAvailable(db,class,spec,name,exceptID)
    for id,p in pairs(db.profiles) do
        if id~=exceptID and p.class==class and p.spec==spec and p.name:lower()==name:lower() then
            return false
        end
    end
    return true
end
local function insertProfile(db,p)
    local id
    repeat
        id="custom-"..db.nextID
        db.nextID=db.nextID+1
    until not db.profiles[id]
    db.profiles[id]=p
    M.selectProfile(db,id)
    return p,id
end
function M.createProfile(db,class,spec,name)
    name=cleanName(name)
    if not name or not M.validSpec(class,spec) or not nameAvailable(db,class,spec,name) then return nil end
    local p=M.newProfile("Pre-Raid",name,{},NS.sets)
    p.class,p.spec=class,spec
    p.weights=M.blankWeights()
    for key,set in pairs(db.discoveredSets) do
        if not p.sets[key] then p.sets[key]=M.copy(set)
        else
            for id in pairs(set.members) do p.sets[key].members[id]=true end
            for n,rule in pairs(set.bonuses) do
                if not p.sets[key].bonuses[n] then p.sets[key].bonuses[n]=M.copy(rule) end
            end
        end
    end
    return insertProfile(db,p)
end
function M.duplicate(db,name,phase)
    name=cleanName(name)
    if not name then return nil end
    local p=M.copy(db.profiles[db.active])
    if not nameAvailable(db,p.class,p.spec,name) then return nil end
    p.name=name; p.phase=phase or p.phase
    return insertProfile(db,p)
end
function M.renameProfile(db,id,name)
    name=cleanName(name)
    local p=db.profiles[id]
    if not p or not name or not nameAvailable(db,p.class,p.spec,name,id) then return nil end
    p.name=name
    return p
end
function M.group(slot)
    for _,s in ipairs(M.slots) do if s[1]==slot then return s[3] or s[1] end end
end
function M.fits(slot,item)
    local group=M.group(slot)
    return item and (item.slot==group or (item.oneHand and group=="Off hand"))
end
function M.setValue(rule,weights)
    local statScore = M.score(rule.stats or {}, weights)
    local effectScore = M.finite(rule.points) and rule.points or 0
    return statScore + effectScore
end
function M.total(p,plan)
    local out={raw=0,bonus=0,total=0,unknown=0,counts={},active={},invalid={}}
    local seen,groups,groupLimits={}, {}, {}
    local actualGroups={}
    if p.equipped then
        for _,id in pairs(p.plan) do
            local item=p.items[id]
            if item and item.uniqueGroup then actualGroups[item.uniqueGroup]=(actualGroups[item.uniqueGroup] or 0)+1 end
        end
    end
    for slot,id in pairs(plan or p.plan) do
        local item=p.items[id]
        if not M.fits(slot,item) then
            out.invalid[#out.invalid+1]="Invalid item in "..slot
        else
            local value=M.itemScore(item,p)
            if value then out.raw=out.raw+value else out.unknown=out.unknown+1 end
            if item.unique and seen[id] then out.invalid[#out.invalid+1]="Duplicate unique item: "..item.name end
            if item.uniqueGroup then
                local key=item.uniqueGroup
                groups[key]=(groups[key] or 0)+1
                local limit=math.max(item.uniqueGroupLimit or 1,actualGroups[key] or 0)
                groupLimits[key]=math.max(groupLimits[key] or 1,limit)
            end
            seen[id]=true
        end
    end
    for key,count in pairs(groups) do
        if count>groupLimits[key] then out.invalid[#out.invalid+1]="Unique-equipped conflict: "..key end
    end
    for key,set in pairs(p.sets) do
        local count=0
        -- Count distinct item IDs; live set ID/name covers raid and crafted variants.
        for id in pairs(seen) do
            local item=p.items[id]
            if (set.members and set.members[id]) or (set.id and item.setID==set.id) or item.setName==key then
                count=count+1
            end
        end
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
    local changes={}
    local function collect(from,to,sign)
        local lookup={}
        for _,row in ipairs(to.active) do lookup[row.set..":"..row.threshold]=true end
        for _,row in ipairs(from.active) do
            if not lookup[row.set..":"..row.threshold] then
                changes[#changes+1]={set=row.set,threshold=row.threshold,points=sign*row.points,gained=sign>0}
            end
        end
    end
    collect(after,now,1); collect(now,after,-1)
    table.sort(changes,function(a,b)
        if a.set~=b.set then return a.set<b.set end
        return a.threshold<b.threshold
    end)
    return {item=item,plan=candidate,delta=after.total-now.total,
        bonusDelta=after.bonus-now.bonus,setChanges=changes,result=after,
        valid=#after.invalid==0,complete=after.unknown==0 and now.unknown==0}
end
function M.rank(p,slot)
    local items={}
    for id,item in pairs(p.items) do
        if M.fits(slot,item) then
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
