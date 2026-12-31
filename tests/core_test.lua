local NS={}
for _,file in ipairs({"Core","Specs","ItemData","Data","Rank","Items","Sets","PvpSets","Builds"}) do
    assert(loadfile("ForeverBiSPlanner/"..file..".lua"))("ForeverBiSPlanner",NS)
end
for _,file in ipairs({"UI","Main"}) do assert(loadfile("ForeverBiSPlanner/"..file..".lua")) end
local M,I,D,R=NS.Core,NS.Items,NS.Data,NS.Rank
local function eq(got,expected,msg)
    assert(math.abs(got-expected)<0.00001,(msg or "Expected")..": "..expected..", got "..tostring(got))
end
local GROVE="Grovekeeper Raiment"

-- Catalog: every class has all three tiers, and no item is in two sets.
local tiers,owner,count={},{},0
for name,set in pairs(NS.sets) do
    count=count+1
    for class in pairs(set.classes or set.class and {[set.class]=true} or {}) do tiers[class]=tiers[class] or {}; tiers[class][set.tier]=true end
    assert(next(set.bonuses) and (set.tier and next(set.shown) or not set.tier and not set.shown),name)
    for id in pairs(set.members) do assert(not owner[id],name.." shares "..id); owner[id]=name end
    for _,pieces in pairs(set.shown or {}) do for _,id in pairs(pieces) do assert(set.members[id],name) end end
end
eq(count,143)
for class,list in pairs(NS.specs) do
    for _,tier in ipairs({"T0","T0.5","T1","PvP","AB"}) do assert(tiers[class][tier],class..tier) end
    for _,spec in ipairs(list) do
        local known={}; for _,s in ipairs(M.stats) do known[s[1]]=true end
        for key in pairs(spec.weights) do assert(known[key],key) end
        assert(next(spec.weights))
    end
end

-- Every number of the database is read, whatever the stat is called.
do
    local n=0
    D.any(0)
    for line in NS.itemData:gmatch("[^\n]+") do
        local id=tonumber(line:match("^%d+"))
        local passive,effect=line:match("\t([^\t]*)\t([^\t]*)\t[^\t]*\t[^\t]*\t[^\t]*$")
        for text,stats in pairs({[passive.." "]=D.any(id).stats,[" "..effect]=D.any(id).effect}) do
            for key,value in text:gmatch("([%w]+)=([^,%s]+)") do n=n+1; assert(stats[key]==tonumber(value),id.." "..key) end
        end
    end
    assert(n>10000,n)
end

-- Every specialization sees the sets of its role only: one per tier.
for class,list in pairs(NS.specs) do for _,spec in ipairs(list) do
    local seen={T0=0,["T0.5"]=0,T1=0}
    for _,set in pairs(NS.sets) do if set.class==class and set.tier:find("^T") and M.setSuits(spec,set) then seen[set.tier]=seen[set.tier]+1 end end
    for tier,n in pairs(seen) do assert(n==1,class.." "..spec.name.." "..tier..": "..n) end
end end

-- PvP: a rare and an epic set for every specialization and faction, all six pieces in their slots.
for _,side in ipairs({"a","h"}) do for class,list in pairs(NS.specs) do for _,spec in ipairs(list) do
    local n=0
    for name,set in pairs(NS.sets) do if set.tier=="PvP" and set.side==side and set.classes[class] and M.setSuits(spec,set) then
        n=n+1
        local _,pieces=next(set.shown)
        local seen=0
        for slot,id in pairs(pieces) do seen=seen+1; assert(D.any(id).slot==slot and D.any(id).side==side,name.." "..slot) end
        assert(seen==6 and D.any(pieces.Head).classes,name)
    end end
    assert(n==2,side.." "..class.." "..spec.name..": "..n)
end end end
eq(M.bonusValue(NS.specs.DRUID[3].weights and {weights=NS.specs.DRUID[3].weights,role="HEALER",setPoints={}},"x",2,NS.sets["Lieutenant Commander's Refuge"].bonuses[2]),44)

-- New database: one ready profile, for druids only.
local db=M.init(nil,NS.sets)
D.setup("DRUID","Alliance",60)
local resto,key=M.active(db,"me","DRUID")
assert(key=="resto-druid" and resto.name=="Resto Druid" and #M.visible(db,"DRUID")==1)
assert(M.active(db,"alt","WARRIOR")==nil and #M.visible(db,"WARRIOR")==0)
local fury,furyKey=M.create(db,"alt",NS.specs.WARRIOR[2],"Fury","WARRIOR")
assert(fury.role=="MELEE" and fury.weights.weaponDps==3.2 and fury.weights.weaponDamage==3.05 and M.active(db,"alt","WARRIOR")==fury)
fury.weights.strength=99; assert(NS.specs.WARRIOR[2].weights.strength==2.2); fury.weights.strength=2.2
assert(M.create(db,"alt",nil,"Empty","WARRIOR").weights.strength==0)
assert(M.visible(db,"WARRIOR")[1]==furyKey and #M.visible(db,"DRUID")==1)
M.remove(db,"resto-druid"); assert(not M.active(M.init(db,NS.sets),"me","DRUID"),"deleting is final")
db=M.init(nil,NS.sets); resto=M.active(db,"me","DRUID")

-- Built-in items: what the class can use, with average effects.
eq(M.itemScore(D.get(278940),resto),104.2)
eq(D.get(19288).effect.spirit,33.75); eq(M.itemScore(D.get(19288),resto),50.625)
assert(D.get(280977).source:find("Onyxia") and not D.get(7922) and D.cannotUse(7922).name=="Steel Plate Helm")
assert(not D.get(16921),"raids that are not in the game are left out")
assert(math.abs(D.get(2243).dps-29.7)<0.2 and math.abs(D.cannotUse(13952).dps-20.4)<0.2,"DPS as in the item tooltip")
local total=0
for class,specs in pairs(NS.specs) do
    D.setup(class,"Horde",60); M.dualWield=D.dualWield(class); R.clear()
    for _,spec in ipairs(specs) do
        local p={weights=spec.weights,role=spec.role,adjustments={},setPoints={}}
        for _,group in ipairs({"Head","Neck","Shoulders","Back","Chest","Wrists","Hands","Waist","Legs","Feet","Ring","Trinket","One-hand","Two-hand","Relic"}) do
            local rows=R.list(p,group); total=total+#rows
            assert(#rows>0 or class=="ROGUE" and group=="Two-hand",class..group)
            for i=2,#rows do assert(rows[i-1].score>=rows[i].score) end
        end
    end
end
assert(total>10000)
assert(D.dualWield("ROGUE") and not D.dualWield("DRUID"))
D.setup("DRUID","Alliance",20); for _,item in ipairs(D.pool("Head")) do assert(item.level<=20) end
D.setup("DRUID","Alliance",60); R.clear(); M.class="DRUID"

-- Rank, upgrades and comparison.
local worn={items={},plan={Head=280977,Shoulders=280976,Chest=280974}}
for _,id in pairs(worn.plan) do worn.items[id]=D.get(id) end
local q=M.view(resto,worn)
local rate=R.rate(resto,D.get(280977))
-- Mana from Wrath is for Balance only.
eq(M.effectScore(D.get(249441),resto),0); assert(M.effectScore(D.get(249441),NS.specs.DRUID[1].role and {weights=NS.specs.DRUID[1].weights,role="CASTER",adjustments={}})>=0 and D.get(249441).effect.casterMp5==43.75)
-- Drinking is no use in a fight.
D.any(0); assert(not D.any(4696) and not next(D.any(273137).effect or {}))
local list=R.list(resto,"Head")
assert(rate.place>1 and rate.place<=rate.count and list[rate.place].item.id==280977 and rate.best==list[1] and rate.percent<100)
eq(R.rate(resto,list[1].item).percent,100); eq(R.rate(resto,list[1].item).place,1)
local ups=R.upgrades(resto,q,"Head")
for i,u in ipairs(ups) do
    assert(u.item.id~=280977 and (i==1 or ups[i-1].delta>=u.delta))
end
-- Every item with a higher place is listed, even when it breaks a set that is worth more. The same goes for a
-- unique ring that is worn on the other hand.
do
    local key
    for k,n in pairs(M.total(q).counts) do if n==3 then key=k end end
    local before=resto.setPoints
    resto.setPoints={[key]={[3]=1000}}
    local set=M.view(resto,worn)
    local rows=R.upgrades(resto,set,"Shoulders")
    local at=R.rate(resto,D.get(280976)).place
    assert(at>1 and #rows>=math.min(at-1,30))
    for _,u in ipairs(rows) do assert(u.delta<0 and u.lost and u.score>M.itemScore(D.get(280976),resto)) end
    resto.setPoints=before
    local rings,unique=R.list(resto,"Ring")
    for i,row in ipairs(rings) do if row.item.unique and not unique then unique=i end end
    local pair={items={},plan={["Ring 1"]=rings[unique].item.id,["Ring 2"]=rings[unique+1].item.id}}
    for _,id in pairs(pair.plan) do pair.items[id]=D.get(id) end
    local found=R.upgrades(resto,M.view(resto,pair),"Ring 2")
    assert(found[#found].item.id==rings[unique].item.id and found[#found].why)
end
local change,slot=R.compare(q,D.get(278940)); assert(slot=="Head"); eq(change.delta,R.evaluate(q,"Head",D.get(278940)).delta)
assert(R.compare(q,D.get(280977))==nil and select(2,R.compare(q,D.get(280977)))=="Head")
local parts,all=R.parts(resto,D.get(280977),"Head"),0
for _,part in ipairs(parts) do all=all+part[2] end
assert(math.abs(all-M.itemScore(D.get(280977),resto))<1 and parts[1][1]=="34 Healing")
assert(R.parts(resto,D.get(252561),"Head")[2][1]=="14 Spirit","item stats, not points")
assert(#D.search("blue dragon")>=1 and #D.search("no such item")==0)

-- Bonuses that need a certain creature or place are shown, not scored. Chances the database keeps apart are read.
do
    local trophy=D.any(278980)
    assert(trophy.note=="+33 Attack power vs Humanoids" and not trophy.stats.attackPower and D.any(278203).note=="+22 Healing at night")
    assert(D.any(13255).stats.rangedHit==3 and D.any(13965).stats.rangedCrit==1 and D.any(13968).stats.spellCrit==1)
    assert(D.any(19120).side=="h" and D.any(270275).side=="a" and not D.any(13965).side and not D.any(19970))
    local all={weights={agility=1},adjustments={},role="RANGED"}
    assert(M.effectScore(D.any(17774),all)==0); all.role="TANK"; assert(M.effectScore(D.any(17774),all)>0,"only tanks are struck")
end
-- Hit and expertise stop at a cap.
do
    local function total(role,hit,two,extra)
        local item={id=1,slot="Head",stats={hit=hit}}
        local p={weights={hit=10,expertise=10},role=role,adjustments={},setPoints={},items={item,{id=2,slot="Main hand",oneHand=true,dps=10,stats={}},
            {id=3,slot="Off hand",dps=10,stats={}},{id=4,slot="Neck",stats=extra or {}}},plan={Head=1,Neck=4}}
        if two then p.plan["Main hand"],p.plan["Off hand"]=2,3 end
        return M.total(p).total
    end
    eq(total("RANGED",7),70); eq(total("RANGED",12),80); eq(total("CASTER",12),120); eq(total("CASTER",20),170)
    eq(total("MELEE",12),80); eq(total("MELEE",12,true),100); eq(total("MELEE",40,true),175)
    eq(total("RANGED",7,false,{spellHit=5}),70); eq(total("MELEE",0,false,{expertise=9}),65); eq(total("TANK",0,false,{expertise=9}),90)
    eq(total(nil,30),300)
end
-- Ready profiles are tied to the simulated character and the prices of their specialization.
do
    local db=M.init({},NS.sets); M.seed(db,"HUNTER")
    local found
    for _,p in pairs(db.profiles) do if p.base=="Marksmanship" then found=p end end
    assert(found.sim=="HUNTER2" and found.price==NS.specs.HUNTER[2].price and found.caps.hit==8)
end
-- Talents that give hit leave less for gear to do. What nobody of the specialization wears is not offered.
do
    local function profile(class,i,extra)
        D.setup(class,"Horde",60); M.class,M.dualWield=class,D.dualWield(class); R.clear()
        local s=NS.specs[class][i]
        return {weights=s.weights,role=s.role,sim=s.sim,caps=s.caps,weapon=s.weapon,price=s.price,adjustments={},setPoints={},items={},plan={}}
    end
    local survival=profile("HUNTER",3)
    assert(M.cap(survival,"hit")==5 and M.cap(profile("HUNTER",1),"hit")==8 and M.cap(profile("MAGE",3),"hit")==4.5 and M.cap(profile("PRIEST",2),"hit")==17)
    for i=1,3 do
        local p=profile("HUNTER",i)
        for _,group in ipairs({"Head","Neck","Shoulders","Back","Chest","Wrists","Hands","Waist","Legs","Feet","Ring","One-hand","Two-hand","Off hand"}) do
            for _,row in ipairs(R.list(p,group)) do
                local s=row.item.stats
                assert(row.item.classes or (s.strength or 0)<=math.max(s.agility or 0,s.intellect or 0),"strength for a hunter: "..row.item.name)
                assert(row.item.classes or (s.healing or 0)<=math.max(s.agility or 0,(s.attackPower or 0)/2),"healing for a hunter: "..row.item.name)
            end
        end
        for _,id in pairs(NS.Builds.get(p,"best").plan) do local s=D.any(id).stats; assert((s.strength or 0)<=(s.agility or 0),"BiS "..id) end
    end
    assert(select(2,M.suits(survival,{slot="Ring",stats={strength=16,agility=14,hit=1.6}}))=="Made for strength users")
    assert(select(2,M.suits(survival,{slot="Main hand",stats={healing=184,crit=1}}))=="Made for spell power users")
    -- Mutilate needs two daggers, and Fury two weapons.
    local plan=NS.Builds.get(profile("ROGUE",1),"best").plan
    assert(D.any(plan["Main hand"]).dagger and D.any(plan["Off hand"]).dagger)
    plan=NS.Builds.get(profile("WARRIOR",2),"best").plan; assert(not D.any(plan["Main hand"]).twoHand and plan["Off hand"])
    -- A slow weapon hits harder with the same damage per second.
    local ret=profile("PALADIN",3)
    local function weapon(speed) return {id=1,slot="Main hand",twoHand=true,dps=70,speed=speed,stats={}} end
    eq(M.itemScore(weapon(3.5),ret)-M.itemScore(weapon(2.5),ret),70*5.65)
    -- Measured effects and set bonuses count for those the simulator knows, and points of the user still win.
    local combat=profile("ROGUE",2)
    eq(M.effectScore(D.any(17068),combat),22.8*2.5); assert(M.effectScore(D.any(17067),combat)==0,"a skeleton once in 15 minutes")
    local five=NS.sets["Shadowcraft Armor"].bonuses[5]
    eq(M.bonusValue(combat,"Shadowcraft Armor",5,five),five.sim.ROGUE2*2.5); assert(five.sim.ROGUE2>20 and not M.needsPoints(combat,"Shadowcraft Armor",5,five))
    combat.setPoints["Shadowcraft Armor"]={[5]=7}; eq(M.bonusValue(combat,"Shadowcraft Armor",5,five),7)
    local dal=NS.sets["Dal'Rend's Arms"]; eq(M.bonusScore(combat,dal.bonuses[2]),50); assert(NS.sets["Devilsaur Armor"].bonuses[2].stats.hit==2)
    assert(M.itemScore(D.any(278615),profile("MAGE",3))>M.score({spellDamage=29,intellect=18,hit=1},profile("MAGE",3)),"spell piercing counts")
    -- Fewer items to choose from never give a better outfit.
    local mm=profile("HUNTER",2)
    local before=NS.Builds.get(mm,"best"); local total,gone=before.total,0
    local suits=M.suits
    for _,slot in ipairs({"Ring 1","Chest","Waist"}) do
        M.suits=function(p,item,...) if item.id==before.plan[slot] then return false end return suits(p,item,...) end
        R.clear(); NS.Builds.clear(); gone=gone+1
        assert(NS.Builds.get(mm,"best").total<=total+0.01,"without "..slot)
    end
    M.suits=suits; R.clear(); NS.Builds.clear()
    -- Profiles of older versions: weights that were left alone get the new values, changed ones stay.
    local t=M.init({},NS.sets); M.seed(t,"WARRIOR")
    for _,p in pairs(t.profiles) do if p.base=="Fury" then
        local old=NS.specs.WARRIOR[2].before
        for stat,n in pairs(old) do p.weights[stat]=n end
        p.weights.weaponDamage,p.weights.hit=nil,40
        M.init(t,NS.sets)
        assert(p.weights.weaponDps==3.2 and p.weights.weaponDamage==3.05 and p.weights.hit==40,"kept what the user set")
        p.weights.weaponDamage,p.weights.weaponDps=nil,10; M.init(t,NS.sets); assert(p.weights.weaponDamage==0 and p.weights.weaponDps==10)
    end end
    D.setup("DRUID","Alliance",60); M.class,M.dualWield="DRUID",D.dualWield("DRUID"); R.clear()
end
-- What a cap takes away has a reason, for the whole gear and for the item that causes it.
do
    local a,b={id=1,slot="Head",stats={hit=7}},{id=2,slot="Neck",stats={hit=3}}
    local p={weights={hit=10},role="RANGED",adjustments={},setPoints={},items={a,b},plan={Head=1,Neck=2}}
    local points,lines=M.excess(p); eq(points,20); assert(#lines==1 and lines[1]=="Hit is over the cap: 10.0%, and 8% is enough. -20 points",lines[1])
    points,lines=M.excess(p,p.plan,"Neck"); eq(points,20); assert(lines[1]:find("with this item"))
    p.plan={Head=1}; points,lines=M.excess(p); assert(points==0 and #lines==0)
end
-- Trinket effects of damage specializations come from the simulator, and what is at a cap counts less in lists.
do
    local spec=NS.specs.HUNTER[2]
    local p={weights=spec.weights,role=spec.role,sim=spec.sim,price=spec.price,adjustments={},setPoints={}}
    local heart,prism=D.any(22321),D.any(278304)
    assert(spec.sim=="HUNTER2" and heart.sim.HUNTER2>10 and not NS.specs.DRUID[4].sim and not NS.specs.PRIEST[2].sim)
    eq(M.effectScore(heart,p),heart.sim.HUNTER2*spec.weights.effectDamage)
    assert(M.itemScore(prism,p)>M.rankScore(prism,p) and M.rankScore(heart,p)==M.itemScore(heart,p) and M.rankScore(heart,p)>M.rankScore(prism,p))
    assert(D.any(280032).unknown and not M.unvalued(D.any(280032),p) and M.unvalued(D.any(280032),{weights={},role="HEALER",adjustments={}}))
    p.adjustments[22321]=3; eq(M.effectScore(heart,p),3)
    assert(D.any(10725).note:find("once in 30 minutes") and not D.any(10725).sim,"a chicken is not there for every boss")
end
-- Hunters shoot with bows, guns and crossbows, and only warriors, hunters and rogues hold two weapons.
do
    local spec=NS.specs.HUNTER[2]
    local p={weights=spec.weights,role=spec.role,adjustments={},setPoints={}}
    D.setup("HUNTER","Horde",60); M.class,M.dualWield="HUNTER",D.dualWield("HUNTER"); R.clear()
    for _,row in ipairs(R.list(p,"Relic")) do assert(not row.item.thrown) end
    for _,row in ipairs(R.list(p,"Trinket")) do assert(row.item.side~="a") end
    assert(NS.Builds.get(p,"best").have.hit<=8.5 and NS.Builds.get(p,"raw").have.hit>8.5,"the best outfit respects the cap")
    assert(D.dualWield("HUNTER") and not D.dualWield("SHAMAN"))
    -- Step by step gives the same outfits.
    local kinds={}; for _,kind in ipairs(NS.Builds.kinds) do kinds[kind]=NS.Builds.get(p,kind).total end
    R.clear(); assert(not NS.Builds.wants(p,13965)); local steps=0
    while not NS.Builds.step(p) do steps=steps+1; assert(steps<2000) end
    for kind,n in pairs(kinds) do eq(NS.Builds.get(p,kind).total,n) end
    assert(steps>5 and NS.Builds.wants(p,13965))
    D.setup("DRUID","Alliance",60); M.class,M.dualWield="DRUID",D.dualWield("DRUID"); R.clear()
end

-- One hand and off hand together against two-handed weapons, and shields for tanks.
do
    local function profile(class,i)
        D.setup(class,"Alliance",60); M.class,M.dualWield=class,D.dualWield(class); R.clear()
        local spec=NS.specs[class][i]
        return {weights=spec.weights,role=spec.role,adjustments={},setPoints={}}
    end
    for _,class in ipairs({"PALADIN","WARRIOR"}) do
        local i=class=="PALADIN" and 2 or 3
        local p=profile(class,i); assert(p.role=="TANK")
        assert(#R.list(p,"Two-hand")==0 and #R.list(p,"One-hand")>20 and #R.list(p,"Off hand")>20)
        for _,row in ipairs(R.list(p,"Off hand")) do assert(row.item.shield) end
        for _,b in ipairs({"best","tier","raw"}) do
            local plan=NS.Builds.get(p,b).plan
            assert(not D.get(plan["Main hand"]).twoHand and D.get(plan["Off hand"]).shield)
        end
        -- Whoever tanks with a two-handed weapon is shown the way back to a shield.
        local big; for _,item in ipairs(D.pool("Main hand")) do if item.twoHand and item.level>50 then big=item end end
        local q=M.view(p,{items={},plan={["Main hand"]=big.id}})
        assert(R.rate(p,big,"Main hand").place==nil and not R.compare(M.view(p,{items={},plan={}}),big))
        for _,u in ipairs(R.upgrades(p,q,"Main hand")) do assert(not u.item.twoHand and u.with.shield) end
        for _,row in ipairs((R.specs(big))) do assert(row.spec.role~="TANK" or row.class=="DRUID") end
        assert(#R.list(profile(class,class=="PALADIN" and 3 or 1),"Two-hand")>20,"others keep two-handed weapons")
    end
    assert(#R.list(profile("DRUID",4),"Two-hand")>20,"bears have no shield")
    local p=profile("DRUID",3)
    local staff,main,off=R.list(p,"Two-hand")[1],R.list(p,"One-hand")[1],R.list(p,"Off hand")[1]
    local pair=main.score+off.score
    local rate=R.rate(p,staff.item,"Main hand")
    assert(pair>staff.score and rate.place==2 and rate.best.off==off.item); eq(rate.percent,staff.score/pair*100)
    local q=M.view(p,{items={},plan={["Main hand"]=staff.item.id}})
    local up=R.upgrades(p,q,"Main hand")[1]
    assert(up.item==main.item and up.with==off.item); eq(up.delta,pair-staff.score)
    up=R.upgrades(p,q,"Off hand")[1]; assert(up.item==off.item and up.with==main.item); eq(up.delta,pair-staff.score)
    q=M.view(p,{items={},plan={["Main hand"]=main.item.id,["Off hand"]=off.item.id}})
    eq(R.evaluate(q,"Main hand",staff.item).delta,staff.score-pair)
    for _,row in ipairs((R.specs(staff.item))) do if row.class=="DRUID" and row.spec.name=="Restoration" then assert(row.place==2); eq(row.percent,staff.score/pair*100) end end
    D.setup("DRUID","Alliance",60); M.class,M.dualWield="DRUID",D.dualWield("DRUID"); R.clear()
end

-- Outfits: nothing beats the best one, the T1 one has the whole bonus, and the raw one ignores sets.
do
    local B=NS.Builds
    local function check(p,class)
        local best,tier,raw=B.get(p,"best"),B.get(p,"tier"),B.get(p,"raw")
        assert(best.percent==100 and tier.total<=best.total+0.01 and raw.total<=best.total+0.01 and raw.raw>=best.raw-0.01,class)
        assert(tier.counts[tier.set]>=tier.need and NS.sets[tier.set].tier=="T1" and M.setSuits(p,NS.sets[tier.set]))
        for _,b in ipairs({best,tier,raw}) do
            local q=M.view(p,{items={},plan=b.plan})
            assert(#M.total(q).invalid==0 and b.plan.Head and b.plan["Main hand"] and b.plan["Trinket 2"])
        end
        -- No single change improves it.
        local q=M.view(p,{items={},plan=best.plan})
        for _,s in ipairs(M.slots) do
            local up=R.upgrades(p,q,s[1])[1]
            assert(not up or up.why or up.delta<=0.05,class.." "..s[1])
        end
        return best,tier,raw
    end
    for class,specs in pairs(NS.specs) do
        D.setup(class,"Horde",60); M.class,M.dualWield=class,D.dualWield(class); R.clear()
        for _,spec in ipairs(specs) do check({weights=spec.weights,role=spec.role,sim=spec.sim,caps=spec.caps,weapon=spec.weapon,price=spec.price,adjustments={},setPoints={},items={},plan={}},class..spec.name) end
    end
    D.setup("DRUID","Alliance",60); M.class,M.dualWield="DRUID",false; R.clear()
    -- Points for the T1 bonus make it the goal; the best shoulders alone are then not the best for you.
    local spec=NS.specs.DRUID[3]
    local p={weights=spec.weights,role=spec.role,adjustments={},setPoints={["Grovekeeper Raiment"]={[5]=500}},items={},plan={}}
    local best,tier=check(p,"points")
    assert(best.total==tier.total and best.counts["Grovekeeper Raiment"]>=5 and B.wants(p,best.plan.Head) and not B.wants(p,1))
    assert(not best.plan.Relic,"no relic helps this healer")
    -- Three sets at once.
    p={weights=spec.weights,role=spec.role,adjustments={},items={},plan={},setPoints={}}
    local n=0
    M.eachSet(function(key,set) if set.tier and set.bonuses[2] and M.setSuits(p,set) and n<3 then n=n+1; p.setPoints[key]={[2]=300} end end)
    assert(n==3 and check(p,"three sets").bonus>=900)
    D.setup("DRUID","Alliance",20); R.clear(); assert(B.get(p,"best") and not B.get(p,"tier"))
    D.setup("DRUID","Alliance",60); R.clear()
end

-- Which specializations want an item.
local wants,group=R.specs(D.any(252561))
assert(group=="Head" and wants[1].class=="DRUID" and wants[1].spec.name=="Restoration" and wants[1].place==1 and R.isBest(group,1))
for i,w in ipairs(wants) do assert(w.place<=10 and (i==1 or wants[i-1].place<=w.place)); assert(D.usable(D.any(252561),w.class)) end
assert(#R.specs(D.any(7922))==0)
eq(wants[1].percent,100); for _,w in ipairs(wants) do assert(w.percent>0 and w.percent<=100 and (w.place>1 or w.percent==100)) end
local covered={}
for id,item in pairs(D.all) do for _,w in ipairs(R.specs(item)) do if w.place==1 then covered[w.class..w.spec.name]=(covered[w.class..w.spec.name] or 0)+1 end end end
for class,list in pairs(NS.specs) do for _,spec in ipairs(list) do assert((covered[class..spec.name] or 0)>=13,class..spec.name) end end
while R.prepare() do end

-- Every specialization of the class has a profile, and talents choose the active one.
do
    local t=M.init(nil,NS.sets)
    local function active(group) return M.active(t,"d","DRUID",group).name end
    local function follow(tree) return M.follow(t,"d","DRUID",{tree},1) end
    M.seed(t,"DRUID"); M.seed(t,"MAGE")
    local names={}
    for _,k in ipairs(M.visible(t,"DRUID","d")) do names[#names+1]=t.profiles[k].name end
    assert(table.concat(names,",")=="Balance,Feral,Resto Druid,Bear",table.concat(names,","))
    follow(2); assert(active()=="Feral")
    follow(3); assert(active()=="Resto Druid")
    -- The user can pick another profile for the primary or the secondary talents, or go back to the automatic one.
    local bear,cat="spec-DRUID-Bear","spec-DRUID-Feral"
    M.follow(t,"d","DRUID",{3,2},1); assert(active(1)=="Resto Druid" and active(2)=="Feral")
    M.assign(t,"d","DRUID",2,bear); assert(active()=="Resto Druid" and active(2)=="Bear" and select(3,M.active(t,"d","DRUID",2)))
    assert(M.follow(t,"d","DRUID",{3,2},2) and active()=="Bear" and not M.follow(t,"d","DRUID",{3,2},2))
    M.assign(t,"d","DRUID",1,"spec-DRUID-Balance"); assert(active(1)=="Balance" and active()=="Bear")
    M.assign(t,"d","DRUID",1,nil); assert(active(1)=="Resto Druid" and not select(3,M.active(t,"d","DRUID",1)))
    M.assign(t,"d","DRUID",2,cat); assert(active(2)=="Feral")
    -- A pick ends when the talents of the group change to another tree; unreadable talents change nothing.
    M.assign(t,"d","DRUID",1,bear); M.follow(t,"d","DRUID",{},1); assert(active(1)=="Bear")
    M.follow(t,"d","DRUID",{1,2},1); assert(active(1)=="Balance"); M.follow(t,"d","DRUID",{3,2},1); assert(active()=="Resto Druid")
    -- A specialization keeps at least one profile, whichever it is.
    for _,k in ipairs(M.visible(t,"DRUID","d")) do assert(not M.canRemove(t,k,"DRUID")) end
    local own,key=M.create(t,"d",NS.specs.DRUID[2],"Feral","DRUID")
    assert(active(2)=="Feral" and active(1)=="Resto Druid"); M.assign(t,"d","DRUID",2,nil)
    assert(active(2)=="Feral 2")
    assert(own.name=="Feral 2" and own.weights~=NS.specs.DRUID[2].weights)
    assert(M.canRemove(t,key,"DRUID") and M.canRemove(t,cat,"DRUID"))
    M.remove(t,cat); assert(not M.canRemove(t,key,"DRUID"))
    M.seed(M.init(t,NS.sets),"DRUID"); assert(not t.profiles[cat] and #M.visible(t,"DRUID","d")==4)
    t.profiles[key]=nil; M.seed(t,"DRUID"); assert(t.profiles[cat],"a missing specialization comes back")
    local _,empty=M.create(t,"d",nil,"Empty","DRUID"); assert(M.canRemove(t,empty,"DRUID"))
end

-- Set bonuses and points.
local function view() return M.view(resto,{items={},plan=resto.plan}) end
local function sum() return M.total(view()) end
resto.plan={Head=280977,Shoulders=280976,Chest=280974,Hands=280965}
eq(sum().bonus,41)
resto.setPoints[GROVE]={[5]=60}
local e=M.evaluate(view(),"Legs",280971)
eq(e.bonusDelta,60); assert(e.valid)
resto.plan=e.plan
eq(sum().bonus,101)
e=M.evaluate(view(),"Head",278318)
eq(e.bonusDelta,-60); assert(#e.lost==1 and e.lost[1]==5 and not e.lost.open and not e.gained)
-- The user's number replaces the calculated one; without it the weights decide again.
resto.setPoints[GROVE][4]=30; eq(M.bonusValue(resto,GROVE,4,NS.sets[GROVE].bonuses[4]),30)
resto.setPoints[GROVE][4]=nil; eq(M.bonusValue(resto,GROVE,4,NS.sets[GROVE].bonuses[4]),26)
do
    local robe=D.any(18371)
    eq(M.effectScore(robe,resto),14.88*2-17.14*0.7)
    local before=M.itemScore(robe,resto); resto.adjustments[18371]=5
    eq(M.itemScore(robe,resto),before-(14.88*2-17.14*0.7)+5); resto.adjustments[18371]=nil
    -- Points from version 3 were added on top, so the total stays the same.
    local t=M.init(nil,NS.sets); local p=t.profiles["resto-druid"]
    t.version=3; p.setPoints[GROVE]={[2]=0,[4]=4,[5]=60}; M.init(t,NS.sets)
    assert(p.setPoints[GROVE][2]==nil and p.setPoints[GROVE][4]==30 and p.setPoints[GROVE][5]==60)
end
-- Breaking a bonus that has no points yet is still reported.
resto.setPoints={}
e=M.evaluate(view(),"Head",278318)
eq(e.bonusDelta,0); assert(e.lost[1]==5 and e.lost.open)
resto.setPoints[GROVE]={[5]=60}
-- Bonuses that work by chance count with their average; resistances never ask for points.
local wild=NS.sets["Wildheart Raiment"]
eq(M.bonusValue(resto,"Wildheart Raiment",5,wild.bonuses[5]),33.4)
eq(NS.sets["The Elements"].bonuses[5].effect.healing,10.8); assert(not next(NS.sets["The Elements"].bonuses[5].stats or {}))
assert(not M.needsPoints(resto,"Wildheart Raiment",2,wild.bonuses[2]) and M.needsPoints(resto,GROVE,3,NS.sets[GROVE].bonuses[3]))
-- Damage of item effects counts for those who can set it off.
local prism=D.any(278304)
eq(M.score(prism.effect,NS.specs.MAGE[3]),6.77*1.45); eq(M.score(prism.effect,NS.specs.WARRIOR[1]),0)
eq(M.score(D.any(17068).effect,NS.specs.WARRIOR[1]),4.67*3); assert(not D.any(17068).unknown)
assert(not D.any(278990).unknown and not D.any(278990).effect and D.any(278990).note=="Its effect works on Demons only")
resto.weights.spirit=2; eq(sum().bonus,106); resto.weights.spirit=1.5
resto.plan["Ring 1"]=275983
assert(not M.evaluate(view(),"Ring 2",275979).valid)

-- Only what is worn counts.
local two={id=1,name="Two",slot="Main hand",twoHand=true,stats={healing=50}}
local one={id=2,name="One",slot="Main hand",oneHand=true,dps=10,stats={healing=5}}
local off={id=3,name="Off",slot="Off hand",stats={healing=7}}
local equip={items={[2]=one,[3]=off},plan={["Main hand"]=2,["Off hand"]=3}}
local r=M.create(db,"x",NS.specs.DRUID[3],"R","DRUID")
eq(M.total(M.view(r,equip)).total,12)
r.plan={Head=278940}; eq(M.total(M.view(r,equip)).total,12); assert(not M.choose)
M.init(db,NS.sets); assert(not next(r.plan),"items tried on in older versions are gone")
eq(M.itemScore(one,fury,"Main hand"),32); eq(M.itemScore(one,fury,"Off hand"),46.4)
M.dualWield=false; assert(not M.fits(one,"Off hand")); M.dualWield=true
assert(M.fits(one,"Off hand") and not M.fits(two,"Off hand"))

-- Tooltip parsing.
local s,dps=I.parse({
    "+14 Spirit","+10 Stamina","(45.0 damage per second)",
    "Equip: Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects.",
    "Equip: Restores 6 mana per 5 sec.","Equip: Improves your chance to get a critical strike by 1.0%.",
    "Equip: Improves your chance to get a critical strike with spells by 2%.",
    "Equip: Improves your chance to hit with ranged weapons by 3%.",
    "Equip: Increases your attack speed and casting speed by 1%.",
    "Equip: Increases damage done by Shadow spells and effects by up to 20.",
    "Equip: +24 Attack Power.","Equip: +36 Attack Power against Demons.",
    "Use: Increases attack power by 200 for 20 sec.",
    "Equip: Improves your chance to get a critical strike with all Shock spells by 2%.",
    "Wildheart Raiment (1/8)","(2) Set : Increases Spirit by 10."
})
for k,v in pairs({healing=33,spellDamage=11,spirit=14,stamina=10,mp5=6,crit=1,spellCrit=2,rangedHit=3,haste=1,shadowDamage=20,attackPower=24}) do eq(s[k] or 0,v,k) end
eq(dps,45)
eq(I.parse({"Increases Spirit by 10."}).spirit,10)
eq(I.parse({"Increases Defense by 7."}).defense,7)
local both=I.parse({"Increases damage and healing done by magical spells and effects by up to 18."})
eq(both.healing,18); eq(both.spellDamage,18)
assert(I.parse({"Reduces the cooldown of your Swiftmend spell by 3.0 sec."})==nil)
eq(M.score({spellCrit=1},fury),0); assert(M.score({meleeCrit=1},fury)>0)
assert(I.id("|Hitem:14553:0:0|h[Sash of Mercy]|h")==14553 and I.id("text")==nil)

-- Unknown sets are learned, built-in ones are not duplicated.
NS.db=db
I.discoverSet(5,{"Test Set (0/2)","(2) Set: +24 Attack Power."})
eq(db.sets["Test Set"].bonuses[2].stats.attackPower,24)
I.discoverSet(6,{GROVE.." (0/6)","(2) Set: x"}); assert(not db.sets[GROVE])

-- Version 1 data: edits survive, untouched seeds are hidden, zero weights get defaults.
local function v1(weights,plan,points)
    return {name="Old",phase="Tier 1",weights=weights,items={[7]={id=7,name="Kept",slot="Head",stats={}}},plan=plan,adjustments={},
        sets={[GROVE]={class="Druid",mode="cumulative",members={[280977]=true},bonuses={[2]={stats={spirit=10}},[5]={points=points}}},
            ["My Set"]={class="Mage",members={[9]=true},bonuses={[2]={points=12,label="Mine"}}}}}
end
local seed={healing=1,spirit=1.5,mp5=2,intellect=0.7,stamina=0.2,crit=10,haste=7,armor=0}
local edited=M.copy(seed); edited.spirit=3
local old={version=1,active="tier-1",nextID=4,profiles={
    ["pre-raid"]=v1(M.copy(seed),{},0),["tier-1"]=v1(edited,{Head=280977},75),["custom-3"]=v1(M.copy(seed),{},0),
    ["spec-MAGE-Fire"]={name="MAGE / Fire",class="MAGE",spec="Fire",weights={healing=0},items={},plan={},adjustments={},sets={}},
    ["spec-MAGE-Frost"]={name="MAGE / Frost",class="MAGE",spec="Frost",weights={frostDamage=4},items={},plan={},adjustments={},sets={}}
}}
-- Seeds with user points on any set count as edited, so clear the custom one here.
old.profiles["pre-raid"].sets["My Set"]=nil
old=M.init(old,NS.sets)
assert(old.version==5 and not old.profiles["pre-raid"] and old.profiles["tier-1"].class=="DRUID" and old.profiles["custom-3"])
eq(old.profiles["tier-1"].weights.spirit,3); eq(old.profiles["tier-1"].setPoints[GROVE][5],75)
eq(old.profiles["custom-3"].setPoints["My Set"][2],12); assert(old.sets["My Set"].members[9] and old.sets["My Set"].class=="MAGE")
assert(not old.profiles["spec-MAGE-Fire"]); eq(old.profiles["spec-MAGE-Frost"].weights.frostDamage,4)
assert(old.profiles["spec-MAGE-Frost"].name=="Frost" and not old.profiles["spec-MAGE-Frost"].spec)
eq(old.profiles["resto-druid"].weights.spirit,1.5)
assert(select(2,M.active(old,"me","DRUID"))=="tier-1","keeps the active profile")

-- Version 2 data: untouched spec profiles go, changed ones stay, edits to Restoration move to Resto Druid.
local v2={version=2,nextID=2,sets={},chars={a={profile="spec-DRUID-Restoration",auto=true},b={profile="spec-MAGE-Fire",auto=true}},profiles={}}
for class,list in pairs(NS.specs) do for i,spec in ipairs(list) do
    v2.profiles["spec-"..class.."-"..spec.name]={name=spec.name,class=class,spec=spec.name,order=i,role=spec.role,
        weights=M.copy(spec.weights),items={},plan={},adjustments={},setPoints={}}
end end
v2.profiles["spec-DRUID-Restoration"].weights.spirit=2; v2.profiles["spec-DRUID-Restoration"].adjustments[19288]=5
v2.profiles["spec-DRUID-Bear"].setPoints[GROVE]={[2]=1}
v2=M.init(v2,NS.sets)
local count2=0; for _ in pairs(v2.profiles) do count2=count2+1 end; eq(count2,2)
local kept,keptKey=M.active(v2,"a","DRUID")
assert(keptKey=="resto-druid" and kept.name=="Resto Druid" and math.abs(kept.adjustments[19288]-5-M.score(D.any(19288).effect,kept))<0.001); eq(kept.weights.spirit,2)
assert(M.active(v2,"b","MAGE")==nil and v2.profiles["spec-DRUID-Bear"].name=="Bear")
print("All core tests passed.")
