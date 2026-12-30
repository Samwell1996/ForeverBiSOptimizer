local _, NS = ...
local I={}
NS.Items=I
local function number(s) return tonumber(s) end
local function clean(t)
    return (t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub(",(%d%d%d)","%1"))
end
function I.id(value)
    if type(value)=="number" then return value end
    if type(value)~="string" then return nil end
    return number(value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$"))
end
local function conditional(t)
    return t:find(" chance on ",1,true) or t:match("^chance ")
        or t:find("chance to trigger",1,true) or t:find("has a chance",1,true)
        or t:find("when struck",1,true) or t:find("when fighting",1,true)
        or t:find(" against ",1,true) or t:find("proc",1,true)
        or t:match("for [%d%.]+ sec") or t:find("cooldown",1,true)
        or t:find("while ",1,true)
end
function I.parse(lines)
    local s,recognized={},false
    local function add(k,n)
        n=number(n); if n then s[k]=(s[k] or 0)+n; recognized=true end
    end
    local base={intellect="intellect",spirit="spirit",stamina="stamina",strength="strength",agility="agility"}
    for _,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t):lower()
            -- Set bonuses never become item base stats.
            if t:match("^%s*%(%d+%)%s*set") or t:match("^.-%s*%(%d+%s*/%s*%d+%)%s*$") then break end
            t=t:gsub("^%s*equip:%s*","")
            if not conditional(t) then
                local amount,stat=t:match("^%s*%+?(%d+)%s+(%a+)%s*%.?%s*$")
                if not stat then stat,amount=t:match("^%s*increases? (%a+) by (%d+)%s*%.?%s*$") end
                if not stat then stat,amount=t:match("^%s*increased (%a+) %+(%d+)%s*%.?%s*$") end
                if base[stat] then add(base[stat],amount) end
                local armor=t:match("^%s*%+?(%d+) armor") or t:match("increases armor by (%d+)")
                if armor then add("armor",armor) end
                local bh=t:match("increases healing done by up to (%d+)") or t:match("increases healing done by magical spells and effects by up to (%d+)")
                    or t:match("^%s*%+(%d+) healing")
                local combined=t:match("increases damage and healing done by magical spells and effects by up to (%d+)")
                    or t:match("^%s*%+(%d+) spell power")
                local sd=t:match("damage done by up to (%d+)") or t:match("^%s*%+(%d+) spell damage")
                if bh then add("healing",bh); if sd then add("spellDamage",sd) end
                elseif combined then add("healing",combined); add("spellDamage",combined)
                elseif sd then add("spellDamage",sd) end
                local mp=t:match("restores%s*%+?(%d+) mana per 5 sec") or t:match("(%d+) mana regeneration per 5 sec") or t:match("^%s*%+(%d+) mp5")
                if mp then add("mp5",mp) end
                local hp=t:match("restores%s*%+?(%d+) health per 5 sec") or t:match("^%s*%+(%d+) hp5")
                if hp then add("hp5",hp) end
                local resist=t:match("^%s*%+(%d+) all resistances") or t:match("increases all resistances by (%d+)")
                if resist then add("allResistance",resist) end
                local crit=t:match("critical strike by ([%d%.]+)%%")
                if crit then add("crit",crit) end
                local haste=t:match("haste by ([%d%.]+)%%") or t:match("attack and casting speed by ([%d%.]+)%%")
                    or t:match("attack speed and casting speed by ([%d%.]+)%%")
                if haste then add("haste",haste) end
                local hit=t:match("chance to hit by ([%d%.]+)%%"); if hit then add("hit",hit) end
                local ap=t:match("%+(%d+) attack power") or t:match("increases attack power by (%d+)") or t:match("^%s*%+(%d+) ap")
                if ap then add("attackPower",ap) end
                local d=t:match("defense %+(%d+)") or t:match("increases defense by (%d+)") or t:match("^%s*%+(%d+) defense")
                if d then add("defense",d) end
                local dodge=t:match("dodge an attack by ([%d%.]+)%%"); if dodge then add("dodge",dodge) end
                local expertise=t:match("dodged or parried by ([%d%.]+)%%"); if expertise then add("expertise",expertise) end
            end
        end
    end
    return recognized and s or nil
end
-- Extract the complete threshold, merging multiple lines at the same piece count.
function I.parseSet(lines)
    local name,pieces,bonuses=nil,nil,{}
    local seen={}
    for _,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t)
            local title,_,size=t:match("^%s*(.-)%s*%((%d+)%s*/%s*(%d+)%)%s*$")
            if title and title~="" then name,pieces=title,tonumber(size) end
            local count,description=t:match("^%s*%((%d+)%)%s*[Ss]et%s*:%s*(.+)$")
            if not count then count,description=t:match("^%s*(%d+)%s*pc%s*[Ss]et%s*:%s*(.+)$") end
            if count then
                count=tonumber(count)
                seen[count]=seen[count] or {}
                local normalized=description:lower():gsub("%s+"," ")
                if not seen[count][normalized] then
                    seen[count][normalized]=true
                    local stats=I.parse({description})
                    local rule=bonuses[count] or {label="",custom=false}
                    rule.label=rule.label~="" and (rule.label.."; "..description) or description
                    if stats then
                        rule.stats=rule.stats or {}
                        for k,n in pairs(stats) do rule.stats[k]=(rule.stats[k] or 0)+n end
                    else rule.custom=true end
                    bonuses[count]=rule
                end
            end
        end
    end
    return name,pieces,bonuses
end
function I.discoverSet(id,lines,setID,apiName)
    local name,pieces,bonuses=I.parseSet(lines)
    -- Prefer the catalog's canonical name when the game exposes a recognized set ID.
    if setID then
        for key,set in pairs(NS.sets or {}) do
            if set.id==setID then name=key; break end
        end
    end
    name=name or apiName
    if not name or name=="" or not NS.db then return name,pieces end
    local M=NS.Core
    local definition=NS.sets[name]
    local raw=NS.db.discoveredSets[name]
    if not raw then
        raw={mode="cumulative",members={},bonuses={},discovered=true}
        NS.db.discoveredSets[name]=raw
    end
    raw.pieceCount=pieces or raw.pieceCount or (definition and definition.pieceCount)
    raw.id=(definition and definition.id) or raw.id or (not definition and setID)
    raw.class=definition and definition.class or raw.class
    raw.tier=definition and definition.tier or raw.tier
    raw.members[id]=true
    for threshold,rule in pairs(bonuses) do raw.bonuses[threshold]=M.copy(rule) end
    for _,p in pairs(NS.db.profiles) do
        local set=p.sets[name]
        if not set then set=M.copy(raw); p.sets[name]=set end
        set.members[id]=true
        set.pieceCount=raw.pieceCount or set.pieceCount
        set.id=raw.id or set.id
        for threshold,rule in pairs(bonuses) do
            local saved=set.bonuses[threshold]
            if not saved then set.bonuses[threshold]=M.copy(rule)
            elseif not (definition and definition.bonuses[threshold]) then
                -- Reparse previously discovered facts, retaining manually entered points.
                saved.stats=M.copy(rule.stats); saved.label=rule.label; saved.custom=rule.custom
            end
        end
    end
    return name,pieces
end
local equipSlots={
    INVTYPE_HEAD="Head",INVTYPE_NECK="Neck",INVTYPE_SHOULDER="Shoulders",INVTYPE_CLOAK="Back",
    INVTYPE_CHEST="Chest",INVTYPE_ROBE="Chest",INVTYPE_WRIST="Wrists",INVTYPE_HAND="Hands",
    INVTYPE_WAIST="Waist",INVTYPE_LEGS="Legs",INVTYPE_FEET="Feet",INVTYPE_FINGER="Ring",
    INVTYPE_TRINKET="Trinket",INVTYPE_WEAPON="Main hand",INVTYPE_WEAPONMAINHAND="Main hand",
    INVTYPE_2HWEAPON="Main hand",INVTYPE_WEAPONOFFHAND="Off hand",INVTYPE_HOLDABLE="Off hand",
    INVTYPE_SHIELD="Off hand",INVTYPE_RELIC="Relic",INVTYPE_RANGED="Relic",INVTYPE_RANGEDRIGHT="Relic"
}
function I.read(value,data)
    local id=I.id(value)
    if not id then return nil,"Enter an item ID or item link." end
    local known=NS.catalog[id]
    local link=type(value)=="string" and value:find("item:",1,true) and value or ("item:"..id)
    local name,equipLoc,setID
    local getter=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getter then
        local values={pcall(getter,link)}
        if values[1] then name,equipLoc,setID=values[2],values[10],values[17] end
    end
    if issecretvalue and issecretvalue(setID) then setID=nil end
    if type(setID)~="number" or setID<=0 then setID=nil end
    local setName
    if setID and C_Item and C_Item.GetItemSetInfo then
        local ok,value=pcall(C_Item.GetItemSetInfo,setID)
        if ok and type(value)=="string" and not (issecretvalue and issecretvalue(value)) then setName=value end
    end
    if not data and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok,result=pcall(C_TooltipInfo.GetHyperlink,link)
        if ok then data=result end
    end
    if not data and CreateFrame then
        I.scanner=I.scanner or CreateFrame("GameTooltip","ForeverBiSPlannerScanTooltip",UIParent,"GameTooltipTemplate")
        local scan=I.scanner
        scan:SetOwner(UIParent,"ANCHOR_NONE"); scan:ClearLines()
        local ok=pcall(scan.SetHyperlink,scan,link)
        if ok then
            local lines={}
            for i=1,scan:NumLines() do
                local font=_G["ForeverBiSPlannerScanTooltipTextLeft"..i]
                if font then lines[#lines+1]={leftText=font:GetText()} end
            end
            if #lines>1 then data={lines=lines} end
        end
        scan:Hide()
    end
    local slot=equipSlots[equipLoc] or known and known.slot
    if slot then setName=I.discoverSet(id,data and data.lines,setID,setName) end
    local parsed=data and data.lines and I.parse(data.lines)
    local row=known and NS.Core.copy(known) or {id=id,name=name or ("Item #"..id),slot=slot}
    row.name=name or row.name
    row.slot=slot or row.slot
    row.setID=setID; row.setName=setName
    -- For unmodified seeded items, prefer verified base values where available.
    -- For other items the tooltip snapshot is the source of truth.
    row.stats=parsed or row.stats
    if equipLoc=="INVTYPE_2HWEAPON" then row.twoHand=true end
    if equipLoc=="INVTYPE_WEAPON" then row.oneHand=true end
    if data and data.lines then
        for _,line in ipairs(data.lines) do
            local t=line.leftText
            if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
                local group,limit=t:match("Unique%-Equipped:%s*(.-)%s*%((%d+)%)")
                if group then row.uniqueGroup=group; row.uniqueGroupLimit=tonumber(limit)
                elseif t=="Unique" or t=="Unique-Equipped" then row.unique=true end
            end
        end
    end
    if not row.slot then return nil,"Item data not loaded or unsupported slot. Hover it in game and retry." end
    if not row.stats and not row.setID and not row.setName then return nil,"No supported stats found. Hover the item in an English client and retry." end
    return row
end
