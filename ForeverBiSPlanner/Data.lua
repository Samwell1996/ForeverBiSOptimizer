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
local DUAL_WIELD=77
local function allows(mask,class) return math.floor(mask/2^(CLASS[class]-1))%2==1 end
function D.dualWield(class) return CLASS[class]~=nil and allows(DUAL_WIELD,class) end

-- Choose whose items to load. Loading waits until an item is needed.
function D.setup(class,faction,level)
    faction=faction=="Alliance" and "a" or faction=="Horde" and "h" or nil
    if D.class~=class or D.faction~=faction then D.items=nil end
    if D.items==nil or D.level~=level then D.pools={} end
    D.class,D.faction,D.level=class,faction,level
end
local function stats(text)
    if text=="" then return end
    local out={}
    for key,n in text:gmatch("(%a+)=([%-%d%.]+)") do out[key]=tonumber(n) end
    return out
end
local field="([^\t]*)"
local row="^"..field..("\t"..field):rep(12).."$"
local function load()
    D.items,D.unusable={},{}
    local class=","..CLASS[D.class]..","
    local other=D.faction=="a" and "h" or D.faction=="h" and "a"
    for line in NS.itemData:gmatch("[^\n]+") do
        local id,name,quality,slot,kind,flags,level,classes,group,dps,passive,effect,source=line:match(row)
        id=tonumber(id)
        local two=flags:find("2",1,true)~=nil
        local mask=two and TWO_HAND[kind] or WIELD[kind]
        local dual=slot=="Off hand" and (kind=="W2" or kind=="W3" or kind=="W9")
        local usable=not (mask and not allows(mask,D.class) or dual and not D.dualWield(D.class)
            or classes~="" and not (","..classes..","):find(class,1,true))
        local item={id=id,name=name,quality=tonumber(quality),slot=slot,level=tonumber(level),
            twoHand=two or nil,oneHand=flags:find("1",1,true) and true or nil,unique=flags:find("u",1,true) and true or nil,
            suffix=flags:find("s",1,true)~=nil,unknown=flags:find("?",1,true)~=nil,
            uniqueGroup=group~="" and group or nil,dps=tonumber(dps),stats=stats(passive) or {},effect=stats(effect),
            source=source~="" and source or nil,
            -- Items without a known source are scored but not recommended.
            listed=source~="" and not (other and flags:find(other,1,true))}
        if usable then D.items[id]=item else D.unusable[id]=item end
    end
end
local function ready()
    if not D.class or not CLASS[D.class] or not NS.itemData then return false end
    if not D.items then load() end
    return true
end
function D.get(id) return ready() and D.items[id] or nil end
-- An item the class cannot use, or nil.
function D.cannotUse(id) return ready() and D.unusable[id] or nil end
-- Every recommended item that fits a slot and that the character can equip at this level.
function D.pool(slot)
    if not ready() then return {} end
    if not D.pools[slot] then
        local out={}
        for _,item in pairs(D.items) do
            if item.listed and M.fits(item,slot) and item.level<=(D.level or 60) then out[#out+1]=item end
        end
        D.pools[slot]=out
    end
    return D.pools[slot]
end
-- Items whose name contains the text, for any slot.
function D.search(text)
    local out={}
    if not ready() then return out end
    text=text:lower()
    for _,item in pairs(D.items) do
        local at=item.name:lower():find(text,1,true)
        if at then out[#out+1]={item=item,at=at} end
    end
    return out
end
