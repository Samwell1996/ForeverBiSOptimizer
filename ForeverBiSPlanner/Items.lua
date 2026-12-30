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
function I.parse(lines)
    local s,recognized={},false
    local function add(k,n)
        n=number(n); if n then s[k]=(s[k] or 0)+n; recognized=true end
    end
    local base={Intellect="intellect",Spirit="spirit",Stamina="stamina",Strength="strength",Agility="agility"}
    for index,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t)
            -- Do not count the displayed set-bonus rows, use explicit set rules.
            if t:match("^%s*%(%d+%)%s*[Ss]et") then break end
            local isSet=t:match("^.-%s*%(%d+/%d+%)%s*$")
            if isSet then break end
            local amount,stat=t:match("^%s*%+(%d+)%s+(%a+)%s*$")
            if base[stat] then add(base[stat],amount) end
            local a=t:match("^%s*(%d+) Armor"); if a then add("armor",a) end
            local bh=t:match("[Ii]ncreases healing done by up to (%d+)") or t:match("[Ii]ncreases healing done by magical spells and effects by up to (%d+)")
            local combined=t:match("[Ii]ncreases damage and healing done by magical spells and effects by up to (%d+)")
            local sd=t:match("damage done by up to (%d+)")
            if bh then add("healing",bh); if sd then add("spellDamage",sd) end
            elseif combined then add("healing",combined); add("spellDamage",combined) end
            local mp=t:match("[Rr]estores %s*%+?(%d+) [Mm]ana per 5 sec")
            if mp then add("mp5",mp) end
            local crit=t:match("[Cc]ritical strike by ([%d%.]+)%%")
            if crit then add("crit",crit) end
            local haste=t:match("[Hh]aste by ([%d%.]+)%%") or t:match("[Aa]ttack and casting speed by ([%d%.]+)%%")
            if haste then add("haste",haste) end
            local hit=t:match("[Cc]hance to hit by ([%d%.]+)%%"); if hit then add("hit",hit) end
            local ap=t:match("%+(%d+) Attack Power") or t:match("[Ii]ncreases attack power by (%d+)")
            if ap then add("attackPower",ap) end
            local d=t:match("[Dd]efense %+(%d+)"); if d then add("defense",d) end
            local dodge=t:match("[Dd]odge an attack by ([%d%.]+)%%"); if dodge then add("dodge",dodge) end
        end
    end
    return recognized and s or nil
end
-- Discover set membership and bonus descriptions from English item tooltips.
function I.discoverSet(id, lines)
    local name, bonuses
    for _,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t)
            local title=t:match("^%s*(.-)%s*%(%d+/%d+%)%s*$")
            if title then name=title; bonuses={} end
            if name then
                local count,description=t:match("^%s*%((%d+)%)%s*[Ss]et%s*:%s*(.+)$")
                if count then
                    local stats=I.parse({description})
                    bonuses[tonumber(count)]={label=description,stats=stats}
                end
            end
        end
    end
    if not name or not next(bonuses) or not NS.db then return end
    local raw=NS.db.discoveredSets[name]
    if not raw then
        raw={mode="cumulative",members={},bonuses={},discovered=true}
        NS.db.discoveredSets[name]=raw
    end
    raw.members[id]=true
    for threshold,rule in pairs(bonuses) do
        if not raw.bonuses[threshold] then raw.bonuses[threshold]=NS.Core.copy(rule) end
    end
    for _,p in pairs(NS.db.profiles) do
        local set=p.sets[name]
        if not set then
            set={mode="cumulative",members={},bonuses={},discovered=true}
            p.sets[name]=set
        end
        set.members[id]=true
        for threshold,rule in pairs(bonuses) do
            if not set.bonuses[threshold] then set.bonuses[threshold]=NS.Core.copy(rule) end
        end
    end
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
    local name,equipLoc
    if C_Item and C_Item.GetItemInfo then
        local ok,n,_,_,_,_,_,_,_,loc=pcall(C_Item.GetItemInfo,link)
        if ok then name,equipLoc=n,loc end
    end
    if not name and GetItemInfo then
        local n,_,_,_,_,_,_,_,loc=GetItemInfo(link)
        name,equipLoc=n,loc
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
        if data and data.lines then I.discoverSet(id,data.lines) end
    local parsed=data and data.lines and I.parse(data.lines)
    local row=known and NS.Core.copy(known) or {id=id,name=name or ("Item #"..id),slot=slot}
    row.name=name or row.name
    row.slot=slot or row.slot
    -- For unmodified seeded items, prefer verified base values where available.
    -- For other items the tooltip snapshot is the source of truth.
    row.stats=parsed or row.stats
    if equipLoc=="INVTYPE_2HWEAPON" then row.twoHand=true end
    if data and data.lines then
        for _,line in ipairs(data.lines) do
            local t=line.leftText
            if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
                local group=t:match("Unique%-Equipped:%s*(.-)%s*%(%d+%)")
                if group then row.uniqueGroup=group
                elseif t=="Unique" or t=="Unique-Equipped" then row.unique=true end
            end
        end
    end
    if not row.slot then return nil,"Item data not loaded or unsupported slot. Hover it in game and retry." end
    if not row.stats then return nil,"No supported stats found. Hover the item in an English client and retry." end
    return row
end
