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
local base={Intellect="intellect",Spirit="spirit",Stamina="stamina",Strength="strength",Agility="agility",Armor="armor"}
local schools={Arcane="arcaneDamage",Fire="fireDamage",Frost="frostDamage",Holy="holyDamage",Nature="natureDamage",Shadow="shadowDamage"}
-- Temporary, triggered and situational effects are not passive stats.
local ignored={"^%s*Use:","^%s*Chance on hit","for %d[%d%.]* sec","against ","when fighting"," areas","your pet","[Cc]hance on "}
-- pattern, stat
local passive={
    {"critical strike by ([%d%.]+)%%","crit"},
    {"critical strike with spells by ([%d%.]+)%%","spellCrit"},
    {"critical strike with melee attacks by ([%d%.]+)%%","meleeCrit"},
    {"critical strike with ranged %a+ by ([%d%.]+)%%","rangedCrit"},
    {"[Cc]hance to hit by ([%d%.]+)%%","hit"},
    {"[Cc]hance to hit with spells by ([%d%.]+)%%","spellHit"},
    {"[Cc]hance to hit with melee attacks by ([%d%.]+)%%","meleeHit"},
    {"[Cc]hance to hit with ranged %a+ by ([%d%.]+)%%","rangedHit"},
    {"[Hh]aste by ([%d%.]+)%%","haste"},
    {"[Aa]ttack speed and casting speed by ([%d%.]+)%%","haste"},
    {"[Aa]ttack and casting speed by ([%d%.]+)%%","haste"},
    {"[Dd]odged or [Pp]arried by ([%d%.]+)%%","expertise"},
    {"[Dd]odge an attack by ([%d%.]+)%%","dodge"},
    {"[Pp]arry an attack by ([%d%.]+)%%","parry"},
    {"[Bb]lock attacks with a shield by ([%d%.]+)%%","block"},
    {"[Bb]lock value of your shield by (%d+)","blockValue"},
    {"^%s*(%d+) Block%s*$","blockValue"},
    {"^%s*(%d+) Armor","armor"},
    {"[Rr]estores %+?(%d+) [Mm]ana per 5 sec","mp5"},
    {"magical resistances of your spell targets by (%d+)","spellPiercing"},
    {"%+(%d+) [Ss]pell [Pp]iercing","spellPiercing"},
    {"[Ss]pell [Pp]iercing by (%d+)","spellPiercing"},
    {"[Dd]efense %+(%d+)","defense"},
    {"[Dd]efense by (%d+)","defense"},
    {"%+(%d+) Ranged Attack Power","rangedAttackPower"},
    {"[Ii]ncreases ranged attack power by (%d+)","rangedAttackPower"},
    {"%+(%d+) Attack Power","attackPower"},
    {"[Ii]ncreases attack power by (%d+)","attackPower"}
}
-- Returns the passive stats and weapon DPS, or nil if no line was understood.
function I.parse(lines)
    local s,dps,recognized={},nil,false
    local function add(k,n)
        n=number(n); if n then s[k]=(s[k] or 0)+n; recognized=true end
    end
    for _,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t)
            -- Set bonuses are scored by explicit set rules, not per item.
            if t:match("^%s*%(%d+%)%s*[Ss]et") or t:match("^.-%s*%(%d+/%d+%)%s*$") then break end
            local skip=false
            for _,pattern in ipairs(ignored) do if t:find(pattern) then skip=true; break end end
            if not skip then
                local amount,stat=t:match("^%s*%+(%d+)%s+(%a+)%.?%s*$")
                if base[stat] then add(base[stat],amount) end
                local named,by=t:match("^%a*:?%s*[Ii]ncreases (%a+) by (%d+)%.?%s*$")
                if base[named] then add(base[named],by) end
                local perSecond=t:match("%(([%d%.]+) damage per second%)")
                if perSecond then dps=number(perSecond); recognized=true end
                local both=t:match("[Dd]amage and healing done by magical spells and effects by up to (%d+)")
                    or t:match("[Ss]pell damage and healing by up to (%d+)")
                local healing=t:match("[Hh]ealing done by up to (%d+)")
                    or not both and t:match("[Hh]ealing done by [%a ]*spells and effects by up to (%d+)")
                if both then add("healing",both); add("spellDamage",both)
                elseif healing then
                    add("healing",healing); add("spellDamage",t:match("damage done by up to (%d+)"))
                end
                local school,power=t:match("[Dd]amage done by (%a+) spells and effects by up to (%d+)")
                if schools[school] then add(schools[school],power) end
                power,school=t:match("%+(%d+) (%a+) Spell Damage")
                if schools[school] then add(schools[school],power) end
                for _,rule in ipairs(passive) do
                    local n=t:match(rule[1]); if n then add(rule[2],n) end
                end
            end
        end
    end
    return recognized and s or nil,dps
end
-- Learn sets that are not in the built-in catalog from English item tooltips.
function I.discoverSet(id,lines)
    local name,bonuses
    for _,line in ipairs(lines or {}) do
        local t=type(line)=="table" and line.leftText or line
        if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
            t=clean(t)
            local title=t:match("^%s*(.-)%s*%(%d+/%d+%)%s*$")
            if title then name=title; bonuses={} end
            if name then
                local count,description=t:match("^%s*%((%d+)%)%s*[Ss]et%s*:%s*(.+)$")
                count=number(count)
                if count then
                    local texts=bonuses[count] or {}; bonuses[count]=texts
                    texts[#texts+1]=description
                end
            end
        end
    end
    if not name or not next(bonuses) or not NS.db or NS.sets[name] then return end
    local set=NS.db.sets[name] or {members={},bonuses={}}
    NS.db.sets[name]=set; set.members[id]=true; NS.Core.complete(name,set)
    for threshold,texts in pairs(bonuses) do
        if not set.bonuses[threshold] then
            set.bonuses[threshold]={label=table.concat(texts,"\n"),stats=I.parse(texts)}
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
function I.slot(link)
    local known=NS.Data.get(I.id(link))
    if known then return known.slot end
    if not (C_Item and C_Item.GetItemInfoInstant) then return end
    local _,_,_,equipLoc=C_Item.GetItemInfoInstant(link)
    return equipSlots[equipLoc]
end
-- Tooltip text can arrive late, so results are only reused briefly.
local cache,learned={},{}
function I.clear() cache={} end
function I.read(value,data)
    local now=GetTime and GetTime()
    local hit=now and cache[value]
    if hit and now-hit.time<5 then return hit.item end
    local item,err=I.scan(value,data)
    if item and now then cache[value]={item=item,time=now} end
    return item,err
end
function I.scan(value,data)
    local id=I.id(value)
    if not id then return nil,"Enter an item ID or item link." end
    if NS.Data.cannotUse(id) then return nil,"Your class cannot use this item." end
    local known=NS.Data.get(id)
    -- The database is complete except for random suffixes. The tooltip is still read once for its set.
    if known and not known.suffix and (learned[id] or not data and not C_TooltipInfo) then return known end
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
    if data and not data.lines then data=nil end
    if not data and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok,result=pcall(C_TooltipInfo.GetHyperlink,link)
        if ok then data=result end
    end
    if not data and not C_TooltipInfo and CreateFrame then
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
    if data and data.lines then
        I.discoverSet(id,data.lines)
        if #data.lines>1 then learned[id]=true end
    end
    if known and not known.suffix then return known end
    local parsed,dps
    if data and data.lines then parsed,dps=I.parse(data.lines) end
    local row=known and NS.Core.copy(known) or {id=id,name=name or ("Item #"..id),slot=slot}
    row.name=name or row.name
    row.stats=parsed or row.stats
    local locale=GetLocale and GetLocale()
    -- A loaded item without passive stats, such as a proc trinket, is worth its extra points only.
    if not row.stats and name and (locale=="enUS" or locale=="enGB") then row.stats={} end
    row.dps=dps or row.dps
    if equipLoc=="INVTYPE_WEAPON" then row.oneHand=true end
    if equipLoc=="INVTYPE_SHIELD" then row.shield=true end
    if equipLoc=="INVTYPE_2HWEAPON" then row.twoHand=true end
    if data and data.lines then
        for _,line in ipairs(data.lines) do
            local t=line.leftText
            if type(t)=="string" and not (issecretvalue and issecretvalue(t)) then
                if not known and (t:find("^%s*Use:") or t:find("[Cc]hance on ")) then row.unknown=true end
                local group=t:match("Unique%-Equipped:%s*(.-)%s*%(%d+%)")
                if group then row.uniqueGroup=group
                elseif t=="Unique" or t=="Unique-Equipped" then row.unique=true end
            end
        end
    end
    if not row.slot then return nil,"Item data not loaded or unsupported slot. Hover it in game and try again." end
    if not row.stats then return nil,"No supported stats found. Items missing from the database need an English client." end
    return row
end
