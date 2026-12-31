local _, NS = ...
-- The built-in item database: every item of the live game that the player's class can use.
local M,D=NS.Core,{}
NS.Data=D
local CLASS={WARRIOR=1,PALADIN=2,HUNTER=3,ROGUE=4,PRIEST=5,SHAMAN=7,MAGE=8,WARLOCK=9,DRUID=11}
-- Item type to the class bits (1 for warrior, 2 for paladin, ...) that can learn it.
local WIELD={
    A1=1503,A2=1103,A3=71,A4=3,
    W1=79,W2=1501,W3=1101,W4=1115,W6=1031,W7=67,W8=1493,W9=399,
    R1=13,R2=13,R3=13,R4=13,R5=400,R6=1024,R7=2,R8=64
}
local TWO_HAND={W1=71,W4=1091,W9=7}
local DUAL_WIELD=13
local function allows(mask,class) return math.floor(mask/2^(CLASS[class]-1))%2==1 end
function D.dualWield(class) return CLASS[class]~=nil and allows(DUAL_WIELD,class) end

-- Choose whose items to offer. The database itself is read when the first item is needed.
function D.setup(class,faction,level)
    faction=faction=="Alliance" and "a" or faction=="Horde" and "h" or nil
    D.class,D.faction,D.level,D.pools=class,faction,level,{}
end
local function stats(text)
    if text=="" then return end
    local out={}
    for key,n in text:gmatch("(%w+)=([%-%d%.]+)") do out[key]=tonumber(n) end
    return out
end
local field="([^\t]*)"
local row="^"..field..("\t"..field):rep(14).."$"
local ANYONE=1503
local function load()
    D.all={}
    for line in NS.itemData:gmatch("[^\n]+") do
        local id,name,quality,slot,kind,flags,level,classes,group,dps,passive,effect,source,note,speed=line:match(row)
        id=tonumber(id)
        local two=flags:find("2",1,true)~=nil
        local mask=two and TWO_HAND[kind] or WIELD[kind] or ANYONE
        local dual=slot=="Off hand" and (kind=="W2" or kind=="W3" or kind=="W9")
        local item={id=id,name=name,quality=tonumber(quality),slot=slot,level=tonumber(level),mask=mask,dual=dual,
            twoHand=two or nil,oneHand=flags:find("1",1,true) and true or nil,shield=kind=="W7" or nil,thrown=kind=="R4" or nil,struck=flags:find("t",1,true) and true or nil,
            note=note~="" and note or nil,unique=flags:find("u",1,true) and true or nil,
            suffix=flags:find("s",1,true)~=nil,unknown=flags:find("?",1,true)~=nil,
            side=flags:find("a",1,true) and "a" or flags:find("h",1,true) and "h" or nil,
            uniqueGroup=group~="" and group or nil,dps=tonumber(dps),speed=tonumber(speed),dagger=kind=="W2" or nil,stats=stats(passive) or {},effect=stats(effect),
            source=source~="" and source or nil}
        if classes~="" then
            item.classes={}
            for class in classes:gmatch("%d+") do item.classes[tonumber(class)]=true end
        end
        D.all[id]=item
    end
    for line in (NS.effectDps or ""):gmatch("[^\n]+") do
        local id,list=line:match("^(%d+)\t(.*)$")
        local item=D.all[tonumber(id)]
        if item then item.sim=stats(list) or {} end
    end
end
local function ready()
    if not NS.itemData then return false end
    if not D.all then load() end
    return true
end
function D.usable(item,class)
    return CLASS[class]~=nil and allows(item.mask,class) and (not item.dual or D.dualWield(class))
        and (not item.classes or item.classes[CLASS[class]]==true)
end
-- Items without a known source, or of the other faction, are scored but not recommended.
function D.offered(item) return item.source~=nil and (not item.side or not D.faction or item.side==D.faction) end
-- Any item of the game, whoever can use it.
function D.any(id) return ready() and D.all[id] or nil end
function D.get(id)
    local item=D.class and D.any(id)
    return item and D.usable(item,D.class) and item or nil
end
-- An item the class cannot use, or nil.
function D.cannotUse(id)
    local item=D.class and D.any(id)
    return item and not D.usable(item,D.class) and item or nil
end
-- Every recommended item that fits a slot and that the character can equip at this level.
function D.pool(slot)
    if not D.class or not ready() then return {} end
    if not D.pools[slot] then
        local out={}
        for _,item in pairs(D.all) do
            if M.fits(item,slot) and item.level<=(D.level or 60) and D.offered(item) and D.usable(item,D.class) then out[#out+1]=item end
        end
        D.pools[slot]=out
    end
    return D.pools[slot]
end
-- Items whose name contains the text, for any slot.
function D.search(text)
    local out={}
    if not D.class or not ready() then return out end
    text=text:lower()
    for _,item in pairs(D.all) do
        local at=D.usable(item,D.class) and item.name:lower():find(text,1,true)
        if at then out[#out+1]={item=item,at=at} end
    end
    return out
end
