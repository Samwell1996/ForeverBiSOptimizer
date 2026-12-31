local _, NS = ...
-- Whole outfits for a profile, out of every item the character can get:
--   best  the highest total, set bonuses included: what the addon measures your gear against
--   tier  the highest total with the complete T1 bonus
--   raw   the best item of every slot, whatever sets they are from
local M,D,R=NS.Core,NS.Data,NS.Rank
local unpack=unpack or table.unpack
local B={kinds={"best","tier","raw"}}
NS.Builds=B
local cache=setmetatable({},{__mode="k"})
function B.clear() cache=setmetatable({},{__mode="k"}) end

local SINGLE={"Head","Neck","Shoulders","Back","Chest","Wrists","Hands","Waist","Legs","Feet","Relic"}

-- Sets that can add to the total: {key=,members=,most=highest bonus in reach,at={[pieces]=points}}, and the T1 set.
local function usefulSets(p,has)
    local out,tier={},nil
    M.eachSet(function(key,set)
        local pieces,have={},0
        for id in pairs(set.members) do
            local item=has[id]
            if item then
                -- Two rings, trinkets or weapons fit at once, one piece of anything else.
                local n=(pieces[item.slot] or 0)+1
                if n<=((item.slot=="Ring" or item.slot=="Trinket") and 2 or 1) then pieces[item.slot]=n; have=have+1 end
            end
        end
        local most,worth=0,false
        for n,rule in pairs(set.bonuses) do
            if n<=have then
                most=math.max(most,n)
                if M.bonusValue(p,key,n,rule)>0 then worth=true end
            end
        end
        local entry={key=key,members=set.members,most=most,at={}}
        for count=0,most do
            local sum=0
            for n,rule in pairs(set.bonuses) do if n<=count then sum=sum+M.bonusValue(p,key,n,rule) end end
            entry.at[count]=sum
        end
        if worth then out[#out+1]=entry end
        if set.tier=="T1" and M.setSuits(p,set) then
            local full=0
            for n in pairs(set.bonuses) do full=math.max(full,n) end
            if most==full and full>0 then tier=entry end
        end
    end)
    table.sort(out,function(a,b) return a.key<b.key end)
    return out,tier
end

-- The choices for each place, best first: {score=,plan={[slot]=item ID},ids={...}}. A pair of rings, of trinkets
-- and the weapons are one place each, because their items exclude each other.
local function places(p,sets)
    local function shortlist(group,free)
        local out,left={},{}
        for i,row in ipairs(R.list(p,group)) do
            local take=i<=free and row.score>0.05 -- nothing is as good as an item without use
            for _,set in ipairs(sets) do
                if set.members[row.item.id] and (left[set] or 0)<2 then left[set]=(left[set] or 0)+1; take=true end
            end
            if take then out[#out+1]=row end
        end
        return out
    end
    local out={}
    local function place(options)
        if #options==0 then return end
        table.sort(options,function(a,b)
            if a.score~=b.score then return a.score>b.score end
            return a.order<b.order
        end)
        out[#out+1]=options
    end
    local function option(options,score,plan,...) options[#options+1]={score=score,plan=plan,ids={...},order=#options} end
    for _,slot in ipairs(SINGLE) do
        local options={}
        for _,row in ipairs(shortlist(slot,1)) do option(options,row.score,{[slot]=row.item.id},row.item.id) end
        place(options)
    end
    for _,group in ipairs({"Ring","Trinket"}) do
        local options,rows={},shortlist(group,6)
        for i,a in ipairs(rows) do for j=i,#rows do
            local b=rows[j]
            local clash=i==j and a.item.unique or a.item.uniqueGroup and a.item.uniqueGroup==b.item.uniqueGroup
            if not clash then
                option(options,a.score+b.score,{[group.." 1"]=a.item.id,[group.." 2"]=b.item.id},a.item.id,i~=j and b.item.id or nil)
            end
        end end
        place(options)
    end
    local options,main,off={},shortlist("One-hand",4),shortlist("Off hand",4)
    for _,a in ipairs(main) do
        for _,b in ipairs(off) do
            local same=a.item.id==b.item.id
            if not (same and a.item.unique) and not (a.item.uniqueGroup and a.item.uniqueGroup==b.item.uniqueGroup) then
                option(options,a.score+b.score,{["Main hand"]=a.item.id,["Off hand"]=b.item.id},a.item.id,not same and b.item.id or nil)
            end
        end
        option(options,a.score,{["Main hand"]=a.item.id},a.item.id)
    end
    for _,a in ipairs(shortlist("Two-hand",1)) do option(options,a.score,{["Main hand"]=a.item.id},a.item.id) end
    place(options)
    return out
end

-- The best outfit that minds the bonuses of up to three sets. With need, the first set must reach that count.
local function solve(all,sets,need)
    local STEP=16
    local states={[0]={score=0}}
    for _,options in ipairs(all) do
        -- Of the options with the same number of pieces only the best matters.
        local kept,seen={},{}
        for _,o in ipairs(options) do
            local counts,key={0,0,0},0
            for i,set in ipairs(sets) do
                for _,id in ipairs(o.ids) do if set.members[id] then counts[i]=counts[i]+1 end end
                key=key*STEP+counts[i]
            end
            if not seen[key] then seen[key]=true; kept[#kept+1]={o=o,counts=counts} end
        end
        local after={}
        for key,state in pairs(states) do
            local have,rest={},key
            for i=#sets,1,-1 do have[i]=rest%STEP; rest=math.floor(rest/STEP) end
            for _,k in ipairs(kept) do
                local new=0
                for i,set in ipairs(sets) do new=new*STEP+math.min(set.most,have[i]+k.counts[i]) end
                local score,old=state.score+k.o.score,after[new]
                if not old or score>old.score then after[new]={score=score,from=state,o=k.o} end
            end
        end
        states=after
    end
    local best,top
    for key,state in pairs(states) do
        local score,rest,ok=state.score,key,true
        for i=#sets,1,-1 do
            local n=rest%STEP; rest=math.floor(rest/STEP)
            score=score+sets[i].at[n]
            if i==1 and need and n<need then ok=false end
        end
        if ok and (not best or score>top or score==top and state.score>best.score) then best,top=state,score end
    end
    return best,top
end
local function planOf(state)
    local plan={}
    while state and state.o do
        for slot,id in pairs(state.o.plan) do plan[slot]=id end
        state=state.from
    end
    return plan
end
-- Sets are tried in pairs, and then every third one with the best pair.
local function search(all,sets,first)
    local best,top,used
    local function try(list)
        local state,score=solve(all,list,first and first.most)
        if state and (not top or score>top+0.001) then best,top,used=state,score,list end
    end
    if first then
        try({first})
        for _,set in ipairs(sets) do if set~=first then try({first,set}) end end
    else
        try({})
        for i,a in ipairs(sets) do try({a}); for j=i+1,#sets do try({a,sets[j]}) end end
    end
    if used and #used==2 then
        local a,b=used[1],used[2]
        for _,set in ipairs(sets) do if set~=a and set~=b then try({a,b,set}) end end
    end
    return best and planOf(best)
end

-- {plan=,total=,raw=,bonus=,active=,percent=of the best,set=T1 set} or nil if the character cannot have it.
function B.get(p,kind)
    local found=cache[p]
    if not found then
        found={}; cache[p]=found
        local has={}
        for _,slot in ipairs(M.slots) do for _,item in ipairs(D.pool(slot[1])) do has[item.id]=item end end
        local sets,tier=usefulSets(p,has)
        local marked={unpack(sets)}
        if tier then
            local known=false
            for _,set in ipairs(sets) do known=known or set==tier end
            if not known then marked[#marked+1]=tier end
        end
        local all=places(p,marked)
        local function result(plan)
            if not plan then return end
            local q=M.view(p,{items={},plan=plan})
            local total=M.total(q)
            return {plan=plan,items=q.items,total=total.total,raw=total.raw,bonus=total.bonus,active=total.active,counts=total.counts}
        end
        found.best=result(search(all,sets))
        found.tier=tier and result(search(all,sets,tier))
        if found.tier then found.tier.set,found.tier.need=tier.key,tier.most end
        found.raw=result(planOf((solve(all,{}))))
        for _,b in pairs(found) do
            b.percent=found.best.total>0 and math.min(100,b.total/found.best.total*100) or 100
        end
    end
    return found[kind]
end
-- Whether an item is part of the best outfit.
function B.wants(p,id)
    local best=B.get(p,"best")
    for _,wanted in pairs(best and best.plan or {}) do if wanted==id then return true end end
    return false
end
