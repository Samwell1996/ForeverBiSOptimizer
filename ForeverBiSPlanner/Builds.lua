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
local worker
function B.clear() cache=setmetatable({},{__mode="k"}); worker=nil end
-- In the background the work is done in small steps, so that the game never has to wait for it.
local function rest() if worker and coroutine.running()==worker then coroutine.yield() end end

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
        local entry={key=key,members=set.members,most=most,at={},capped={}}
        for count=0,most do
            local sum,capped=0,{hit=0,expertise=0}
            for n,rule in pairs(set.bonuses) do if n<=count then
                sum=sum+M.bonusValue(p,key,n,rule)
                if not (p.setPoints[key] and p.setPoints[key][n]) then
                    for stat in pairs(capped) do capped[stat]=capped[stat]+M.cappedStat(p,rule.stats,stat) end
                end
            end end
            entry.at[count],entry.capped[count]=sum,capped -- hit and expertise of the bonuses share the caps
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
    if best then return planOf(best),used end
end

-- The profile with other prices for stats that have a cap, and with its full weights otherwise.
local function cheaper(p,prices)
    local weights=M.copy(p.weights)
    for stat,price in pairs(prices) do weights[stat]=(weights[stat] or 0)*price end
    return {weights=weights,role=p.role,sim=p.sim,caps=p.caps,weapon=p.weapon,adjustments=p.adjustments,setPoints=p.setPoints}
end
local function result(p,plan)
    local q=M.view(p,{items={},plan=plan})
    local t=M.total(q)
    return {plan=plan,items=q.items,total=t.total,raw=t.raw,bonus=t.bonus,active=t.active,counts=t.counts,have=t.have,over=t.over}
end
-- The outfit with the highest total for up to three sets, caps included. Hit and expertise are counted apart from the
-- other points, so an item or a half-filled outfit can be left out only if another one has at least as much of all three.
local function front(list,layers,keep)
    table.sort(list,function(a,b)
        if a.base~=b.base then return a.base>b.base end
        if a.hit~=b.hit then return a.hit>b.hit end
        if a.expertise~=b.expertise then return a.expertise>b.expertise end
        return a.order<b.order
    end)
    local out={}
    for _,x in ipairs(list) do
        local better=0
        for _,y in ipairs(out) do
            if y.hit>=x.hit and y.expertise>=x.expertise and y.base>=x.base then better=better+1; if better>=layers then break end end
        end
        if better<layers or keep and keep(x) then out[#out+1]=x end
    end
    return out
end
-- floor is a total that is already known, and prices are what the capped stats were worth in the search for it. They
-- tell how much a half-filled outfit can still reach, and those that cannot beat the floor are dropped.
local function exact(p,sets,need,floor,prices)
    local full,w,limit=cheaper(p,{}),{},{}
    for stat in pairs(M.capped) do
        w[stat]=prices[stat] and math.max(0,p.weights[stat] or 0) or 0 -- a stat below its cap is like any other
        limit[stat]=(M.cap(p,stat) or 1000)+(stat=="hit" and M.dualWield and 19 or 0)
    end
    local function amount(stats,stat) return w[stat]>0 and M.cappedStat(p,stats,stat) or 0 end
    local function shortlist(group,layers)
        local rows={}
        for i,row in ipairs(R.list(full,group)) do
            local hit,expertise=amount(row.item.stats,"hit"),amount(row.item.stats,"expertise")
            rows[i]={item=row.item,hit=hit,expertise=expertise,base=row.score-hit*w.hit-expertise*w.expertise,order=i}
        end
        local left={}
        return front(rows,layers,function(x)
            local take=false
            for _,set in ipairs(sets) do
                if set.members[x.item.id] and (left[set] or 0)<2 then left[set]=(left[set] or 0)+1; take=true end
            end
            return take
        end)
    end
    local function key(counts) return (counts[1] or 0)*256+(counts[2] or 0)*16+(counts[3] or 0) end
    -- Of the options with the same number of set pieces only the best ones matter.
    local function sift(list)
        local groups,out={},{}
        for i,x in ipairs(list) do
            x.order=i
            local k=key(x.counts)*2+(x.two and 1 or 0); groups[k]=groups[k] or {}; table.insert(groups[k],x)
        end
        local keys={}; for k in pairs(groups) do keys[#keys+1]=k end; table.sort(keys)
        for _,k in ipairs(keys) do for _,x in ipairs(front(groups[k],1)) do out[#out+1]=x end end
        return out
    end
    local function worth(stat,n,two) return w[stat]*(n-M.beyond(p,stat,n,two)) end
    local ahead=0.01-floor
    for stat in pairs(M.capped) do if w[stat]>0 then
        local most=0
        for _,n in ipairs({M.cap(p,stat) or 0,limit[stat]}) do most=math.max(most,worth(stat,n,true)-prices[stat]*w[stat]*n) end
        ahead=ahead+most
    end end
    for _,set in ipairs(sets) do
        local most=0
        for count=0,set.most do most=math.max(most,set.at[count]) end
        ahead=ahead+most
    end
    local function priced(x) return x.base+(prices.hit or 0)*w.hit*x.hit+(prices.expertise or 0)*w.expertise*x.expertise end
    local all={}
    local function place(options)
        if #options==0 then return end
        for _,o in ipairs(options) do
            o.counts={0,0,0}
            for i,set in ipairs(sets) do
                for _,id in ipairs(o.ids) do if set.members[id] then o.counts[i]=o.counts[i]+1 end end
            end
        end
        rest(); options=sift(options); all[#all+1]=options
        options.most=0
        for _,o in ipairs(options) do o.priced=priced(o); options.most=math.max(options.most,o.priced) end
        ahead=ahead+options.most
    end
    local states={{base=0,hit=0,expertise=0,counts={0,0,0},order=1,priced=0}}
    local function fill(options)
        local after={}
        ahead=ahead-options.most
        for i,s in ipairs(states) do if i%40==0 then rest() end; for _,o in ipairs(options) do if s.priced+o.priced+ahead>0 then
            local counts={}
            for i=1,3 do counts[i]=sets[i] and math.min(sets[i].most,s.counts[i]+o.counts[i]) or 0 end
            after[#after+1]={base=s.base+o.base,hit=math.min(limit.hit,s.hit+o.hit),expertise=math.min(limit.expertise,s.expertise+o.expertise),
                counts=counts,from=s,o=o,two=s.two or o.two,priced=s.priced+o.priced}
        end end end
        rest(); states=sift(after); rest()
    end
    local function option(options,plan,a,b,two)
        options[#options+1]={plan=plan,ids={a.item.id,b and b.item.id~=a.item.id and b.item.id or nil},two=two,
            base=a.base+(b and b.base or 0),hit=a.hit+(b and b.hit or 0),expertise=a.expertise+(b and b.expertise or 0)}
    end
    for _,slot in ipairs(SINGLE) do
        local options={}
        for _,a in ipairs(shortlist(slot,1)) do option(options,{[slot]=a.item.id},a) end
        place(options)
    end
    for _,group in ipairs({"Ring","Trinket"}) do
        local options,rows={},shortlist(group,3)
        for i,a in ipairs(rows) do for j=i,#rows do
            local b=rows[j]
            if not (i==j and a.item.unique or a.item.uniqueGroup and a.item.uniqueGroup==b.item.uniqueGroup) then
                option(options,{[group.." 1"]=a.item.id,[group.." 2"]=b.item.id},a,b)
            end
        end end
        place(options)
    end
    local options,main,off={},shortlist("One-hand",3),shortlist("Off hand",3)
    for _,a in ipairs(main) do
        for _,b in ipairs(off) do
            if not (a.item.id==b.item.id and a.item.unique) and not (a.item.uniqueGroup and a.item.uniqueGroup==b.item.uniqueGroup) then
                option(options,{["Main hand"]=a.item.id,["Off hand"]=b.item.id},a,b,(a.item.dps or 0)>0 and (b.item.dps or 0)>0)
            end
        end
        option(options,{["Main hand"]=a.item.id},a)
    end
    for _,a in ipairs(shortlist("Two-hand",1)) do option(options,{["Main hand"]=a.item.id},a) end
    place(options)
    for _,options in ipairs(all) do fill(options) end
    local best,top
    for _,s in ipairs(states) do
        local score,have=s.base,{hit=s.hit,expertise=s.expertise}
        for i,set in ipairs(sets) do
            score=score+set.at[s.counts[i]]
            for stat,n in pairs(set.capped[s.counts[i]]) do have[stat]=have[stat]+n; score=score-w[stat]*n end
        end
        for stat,n in pairs(have) do score=score+worth(stat,n,s.two) end
        if (not need or s.counts[1]>=need) and (not top or score>top) then best,top=s,score end
    end
    return best and planOf(best)
end
-- The best outfit of a kind. Which sets are worth wearing is found without the caps, and again with a lower price for
-- a stat that ends up over its cap. The outfit itself is then the best one that these sets allow.
local function find(p,has,kind)
    local best
    local tried={}
    local function keep(plan,tier)
        if not plan then return end
        local build=result(p,plan)
        if tier then build.set,build.need=tier.key,tier.most end
        if not best or build.total>best.total+0.001 then best=build end
        return build
    end
    local function try(prices)
        rest()
        local priced=cheaper(p,prices)
        local sets,tier=usefulSets(priced,has)
        if kind~="tier" then tier=nil elseif not tier then return end
        local marked={unpack(sets)}
        if tier then
            local known=false
            for _,set in ipairs(sets) do known=known or set==tier end
            if not known then marked[#marked+1]=tier end
        end
        local plan,with=search(places(priced,marked),sets,tier)
        local build=keep(plan,tier)
        if not build then return end
        local names={}
        for i,set in ipairs(with) do names[i]=set.key end
        tried[table.concat(names,"|")]={sets=with,tier=tier}
        return build
    end
    local build=try({})
    if not build then return end
    local prices={}
    for _,stat in ipairs({"hit","expertise"}) do
        if build.over[stat] then
            local low,high=0,1
            for _=1,4 do
                prices[stat]=(low+high)/2
                build=try(prices) or build
                if build.over[stat] then high=prices[stat] else low=prices[stat] end
            end
            prices[stat]=low; build=try(prices) or build
        end
    end
    best.prices=prices
    if next(prices) then
        local valued={}
        for _,set in ipairs((usefulSets(p,has))) do valued[set.key]=set end
        local names={}; for name in pairs(tried) do names[#names+1]=name end; table.sort(names)
        -- Sets that were all tried together with others need no search of their own.
        local function part(name)
            for _,other in ipairs(names) do if #tried[other].sets>#tried[name].sets then
                local all=true
                for _,set in ipairs(tried[name].sets) do
                    local found=false
                    for _,s in ipairs(tried[other].sets) do found=found or s.key==set.key end
                    all=all and found
                end
                if all then return true end
            end end
        end
        for _,name in ipairs(names) do if not part(name) then
            local sets,tier=tried[name].sets,tried[name].tier
            for i,set in ipairs(sets) do sets[i]=valued[set.key] or set end
            keep(exact(p,sets,tier and tier.most,best.total,prices),tier)
        end end
        best.prices=prices
    end
    return best
end
-- {plan=,total=,raw=,bonus=,active=,have=,percent=of the best,set=T1 set} or nil if the character cannot have it.
function B.get(p,kind)
    local found=cache[p]
    if not found then found={}; cache[p]=found end
    if found[kind]==nil then
        local has={}
        for _,slot in ipairs(M.slots) do for _,item in ipairs(D.pool(slot[1])) do has[item.id]=item end end
        if kind=="raw" then found.raw=result(p,planOf((solve(places(cheaper(p,{}),{}),{}))))
        else found[kind]=find(p,has,kind) or false end
        local b,best=found[kind],kind=="best" and found.best or B.get(p,"best")
        -- The search is not exhaustive near a cap.
        if b and b.total>best.total then best.plan,best.items,best.total,best.raw,best.bonus,best.active,best.counts,best.have,best.over=
            b.plan,b.items,b.total,b.raw,b.bonus,b.active,b.counts,b.have,b.over end
        if b then b.percent=best.total>0 and math.min(100,b.total/best.total*100) or 100 end
    end
    return found[kind] or nil
end
function B.ready(p,kind) return cache[p]~=nil and cache[p][kind]~=nil end
-- One step of working out the outfits of a profile. Returns true when all are done.
function B.step(p)
    if not worker or coroutine.status(worker)=="dead" then
        local missing=false
        for _,kind in ipairs(B.kinds) do missing=missing or not B.ready(p,kind) end
        if not missing then return true end
        worker=coroutine.create(function() for _,kind in ipairs(B.kinds) do B.get(p,kind) end end)
    end
    local job=worker
    local ok,err=coroutine.resume(job)
    if not ok then worker=nil; error(err) end
    return false
end
-- Whether an item is part of the best outfit, as soon as that is known.
function B.wants(p,id)
    local best=B.ready(p,"best") and B.get(p,"best")
    for _,wanted in pairs(best and best.plan or {}) do if wanted==id then return true end end
    return false
end
