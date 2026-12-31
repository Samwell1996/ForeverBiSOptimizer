local _, NS = ...
-- Places items among everything the class can wear, by the profile's weights.
local M,D,R=NS.Core,NS.Data,{}
NS.Rank=R
local cache=setmetatable({},{__mode="k"})
local TRY=40 -- items per slot that are checked with set bonuses

-- Call after weights or points change.
function R.clear() cache=setmetatable({},{__mode="k"}); if NS.Builds then NS.Builds.clear() end end

-- Two-handed weapons are ranked apart from one-handed ones.
function R.group(item)
    if item.slot=="Main hand" then return item.twoHand and "Two-hand" or "One-hand" end
    return item.slot
end
local function slotOf(group)
    if group=="Two-hand" or group=="One-hand" then return "Main hand" end
    if group=="Ring" or group=="Trinket" then return group.." 1" end
    return group
end
-- Sorted {item=,score=} rows, best first.
function R.list(p,group)
    local lists=cache[p]
    if not lists then lists={}; cache[p]=lists end
    if lists[group] then return lists[group] end
    local rows,slot={},slotOf(group)
    for _,item in ipairs(D.pool(slot)) do
        if (slot=="Off hand" or R.group(item)==group) and M.suits(p,item,slot) then rows[#rows+1]={item=item,score=M.rankScore(item,p,slot)} end
    end
    table.sort(rows,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        return a.item.id<b.item.id
    end)
    lists[group]=rows
    return rows
end
-- The best pair of a one-handed weapon and an off hand out of two sorted lists: {item=,off=,score=} or nil.
local function bestPair(mains,offs)
    local best
    for i=1,math.min(4,#mains) do
        local a=mains[i]
        if not best or a.score>best.score then best={item=a.item,score=a.score} end
        for j=1,math.min(4,#offs) do
            local b=offs[j]
            local clash=a.item.id==b.item.id and a.item.unique or a.item.uniqueGroup and a.item.uniqueGroup==b.item.uniqueGroup
            if not clash and a.score+b.score>best.score then best={item=a.item,off=b.item,score=a.score+b.score} end
        end
    end
    return best
end
-- Place, count, best row and percent of the best score. A two-handed weapon competes with the other ones and
-- with the best one-handed weapon and off hand together. An item that does not suit the profile has no place.
function R.rate(p,item,slot)
    local group=slot=="Off hand" and slot or R.group(item)
    local rows=R.list(p,group)
    local score=M.rankScore(item,p,slot or slotOf(group))
    if not score then return end
    local place=1
    for _,row in ipairs(rows) do
        if row.score<=score+0.001 or row.item.id==item.id then break end
        place=place+1
    end
    local best=rows[1]
    if group=="Two-hand" then
        local pair=bestPair(R.list(p,"One-hand"),R.list(p,"Off hand"))
        if pair and pair.score>score+0.001 then place=place+1 end
        if pair and (not best or pair.score>best.score) then best=pair end
    end
    if not M.suits(p,item,slot) then place=nil end
    if best and best.score<score then best=nil end
    return {group=group,score=score,place=place,count=#rows,best=best,
        percent=best and best.score>0 and math.max(0,score/best.score*100) or 100}
end
local function with(q,item)
    return setmetatable({items=setmetatable({[item.id]=item},{__index=q.items})},{__index=q})
end
-- Whoever holds a two-handed weapon needs both a one-handed one and an off hand instead: the best other half
-- comes with the item, and is returned as with.
local function otherHalf(q,slot,item)
    local held=q.plan["Main hand"] and q.items[q.plan["Main hand"]]
    if not held or not held.twoHand or item.twoHand or not q.profile then return end
    local other=slot=="Main hand" and "Off hand" or slot=="Off hand" and "Main hand"
    if not other then return end
    for _,row in ipairs(R.list(q.profile,other=="Off hand" and other or "One-hand")) do
        if row.score<=0.05 then return end
        local b=row.item
        if not (b.id==item.id and b.unique) and not (b.uniqueGroup and b.uniqueGroup==item.uniqueGroup) then return b,other end
    end
end
function R.evaluate(q,slot,item)
    local half,other=otherHalf(q,slot,item)
    local e=M.evaluate(with(q,item),slot,item.id,half and {slot=other,id=half.id})
    e.with=half
    return e
end
-- What would raise the total the most in a slot, set bonuses included. After that come the items that have a
-- higher place than the one in the slot but would not help: they break a set, or are worn in the other slot (why).
function R.upgrades(p,q,slot,most)
    local depth=most or TRY
    local out,seen={},{}
    local counts=M.total(q).counts
    local own=q.plan[slot] and q.items[q.plan[slot]]
    local mark=own and M.rankScore(own,p,slot)
    local worn={}
    for _,id in pairs(q.plan) do worn[id]=true end
    local function try(row)
        local item=row.item
        if seen[item.id] or q.plan[slot]==item.id then return end
        seen[item.id]=true
        local e=R.evaluate(q,slot,item)
        local ahead=mark and row.score>mark+0.001 and (slot=="Off hand" or R.group(item)==R.group(own))
        if e.valid and (e.delta>0.05 or ahead) then
            out[#out+1]={item=item,score=row.score,delta=e.delta,lost=e.lost,gained=e.gained,with=e.with}
        elseif ahead and worn[item.id] then
            out[#out+1]={item=item,score=row.score,delta=0,why=e.result.invalid[1]}
        end
    end
    local groups=slot=="Main hand" and {"One-hand","Two-hand"} or {slot=="Off hand" and slot or M.group(slot)}
    for _,group in ipairs(groups) do
        local rows=R.list(p,group)
        for i=1,math.min(depth,#rows) do try(rows[i]) end
        -- A weaker piece can still win by completing a set.
        M.eachSet(function(key,set)
            if (counts[key] or 0)>0 then
                for i=depth+1,#rows do if set.members[rows[i].item.id] then try(rows[i]) end end
            end
        end)
    end
    table.sort(out,function(a,b)
        if (a.why==nil)~=(b.why==nil) then return a.why==nil end
        if a.delta~=b.delta then return a.delta>b.delta end
        return a.item.id<b.item.id
    end)
    return out
end
-- The best change an item brings to the equipped gear, or nil if it cannot be compared.
function R.compare(q,item)
    local best,slot
    for _,s in ipairs(M.slots) do
        if q.plan[s[1]]==item.id then return nil,s[1] end
    end
    for _,s in ipairs(M.slots) do
        if M.fits(item,s[1]) and M.suits(q,item,s[1]) then
            local e=R.evaluate(q,s[1],item)
            if e.valid and (not best or e.delta>best.delta) then best,slot=e,s[1] end
        end
    end
    return best,slot
end
-- What an item's score is made of, largest first: {text, points} rows. Stats read as on the item.
function R.parts(p,item,slot)
    local labels={spellCrit="Crit %",meleeCrit="Crit %",rangedCrit="Crit %",spellHit="Hit %",meleeHit="Hit %",rangedHit="Hit %"}
    for _,s in ipairs(M.stats) do labels[s[1]]=s[2] end
    local out,rest={},M.rankScore(item,p,slot)
    local function add(text,points)
        rest=rest-points
        if math.abs(points)>=0.05 then out[#out+1]={text,points} end
    end
    for key,n in pairs(item.stats) do
        local name,percent=(labels[key] or key):gsub(" %%$","")
        add(string.format("%.4g",n)..(percent>0 and "% " or " ")..name,M.rankScore({slot=item.slot,stats={[key]=n}},p))
    end
    local effect=M.effectScore(item,p)
    local dps=not p.adjustments[item.id] and M.simulated(item,p)
    add(dps and string.format("Effect %.0f DPS",dps) or string.format(p.adjustments[item.id] and "Effect worth %.0f (yours)" or "Effect worth %.0f",effect),effect)
    add(string.format(item.speed and "%.4g DPS, speed %.1f" or "%.4g DPS",item.dps or 0,item.speed),rest)
    table.sort(out,function(a,b)
        if a[2]~=b[2] then return a[2]>b[2] end
        return a[1]<b[1]
    end)
    return out
end

-- Every specialization -------------------------------------------------------

-- The best items of a slot for one specialization with its own weights, for the list in tooltips.
local TOP=10
R.TOP=TOP
local tops,groups={},nil
local function top(class,spec,group)
    local key=class..spec.name..group
    if tops[key] then return tops[key] end
    if not groups then
        groups={}
        D.any(0)
        for _,item in pairs(D.all or {}) do
            if D.offered(item) then
                local g=R.group(item)
                groups[g]=groups[g] or {}; table.insert(groups[g],item)
            end
        end
    end
    local p={weights=spec.weights,role=spec.role,sim=spec.sim,price=spec.price,caps=spec.caps,weapon=spec.weapon,adjustments={}}
    local function insert(rows,item,score)
        if score>0 and (#rows<TOP or score>rows[#rows].score) then
            local at=#rows+1
            while at>1 and (rows[at-1].score<score or rows[at-1].score==score and rows[at-1].id>item.id) do at=at-1 end
            table.insert(rows,at,{id=item.id,item=item,score=score}); rows[TOP+1]=nil
        end
    end
    local function collect(rows,from,slot)
        for _,item in ipairs(groups[from] or {}) do
            if D.usable(item,class) and M.suits(p,item,slot,class) then insert(rows,item,M.rankScore(item,p,slot)) end
        end
        return rows
    end
    local rows=collect({},group,slotOf(group))
    if group=="Two-hand" and rows[1] then
        -- The best pair of one-handed weapon and off hand takes a place, too.
        local offs=collect({},"Off hand","Off hand")
        if D.dualWield(class) then
            for _,item in ipairs(groups["One-hand"] or {}) do
                if item.oneHand and D.usable(item,class) and M.suits(p,item,"Off hand",class) then insert(offs,item,M.rankScore(item,p,"Off hand")) end
            end
        end
        local pair=bestPair(collect({},"One-hand","Main hand"),offs)
        if pair then insert(rows,{id=0},pair.score) end
    end
    local places={}
    for i,row in ipairs(rows) do
        local tie=i>1 and row.score==rows[i-1].score
        places[row.id]={place=tie and places[rows[i-1].id].place or i,percent=row.score/rows[1].score*100}
    end
    tops[key]=places
    return places
end
function R.isBest(group,place) return place==1 or place==2 and (group=="Ring" or group=="Trinket") end
-- The specializations that have the item in their top ten: {class=,spec=,place=,percent=} rows, best first.
function R.specs(item)
    local out={}
    if not item.mask then return out,R.group(item) end
    local group=R.group(item)
    for class,list in pairs(NS.specs) do
        if D.usable(item,class) then
            for i,spec in ipairs(list) do
                local found=top(class,spec,group)[item.id]
                if found then out[#out+1]={class=class,spec=spec,place=found.place,percent=found.percent,order=i} end
            end
        end
    end
    table.sort(out,function(a,b)
        if a.place~=b.place then return a.place<b.place end
        if (a.class==M.class)~=(b.class==M.class) then return a.class==M.class end
        if a.class~=b.class then return a.class<b.class end
        return a.order<b.order
    end)
    return out,group
end
-- One small piece of the lists above, so that hovering never has to wait. Returns false when done.
local jobs
function R.prepare()
    if not jobs then
        jobs={}
        for class,list in pairs(NS.specs) do for _,spec in ipairs(list) do
            for _,group in ipairs({"Head","Neck","Shoulders","Back","Chest","Wrists","Hands","Waist","Legs","Feet","Ring","Trinket","One-hand","Two-hand","Off hand","Relic"}) do
                jobs[#jobs+1]={class,spec,group}
            end
        end end
    end
    local job=table.remove(jobs)
    if job then top(job[1],job[2],job[3]) end
    return #jobs>0
end
