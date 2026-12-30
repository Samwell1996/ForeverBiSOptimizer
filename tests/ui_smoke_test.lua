-- Runs the whole addon against a small stand-in for the WoW client: opens every page, clicks and types.
-- Unknown widget methods raise an error. It cannot prove how the real client renders the window.
local class=UI_TEST_CLASS or os.getenv("UI_TEST_CLASS") or "DRUID"
local methods={}
for name in ([[SetTexture SetColorTexture SetTextColor SetJustifyH SetAutoFocus SetMaxLetters SetCursorPosition
    SetFrameStrata SetMovable SetClampedToScreen EnableMouse EnableMouseWheel RegisterForDrag RegisterForClicks StartMoving
    StopMovingOrSizing SetHighlightTexture SetAlpha SetScale SetUnit Undress TryOn SetHyperlink]]):gmatch("%S+") do methods[name]=function() end end
local all={}
local focus
local function widget(kind,parent)
    local w={kind=kind,parent=parent,shown=true,scripts={},anchors={},level=parent and parent.level or 0}
    all[#all+1]=w
    return setmetatable(w,{__index=function(_,k)
        if type(k)=="string" and k:match("^%u") and k~="SetValue" and k~="SetData" and k~="RefreshData" then
            return methods[k] or error("Unknown widget method "..k,2)
        end
    end})
end
function methods:CreateTexture(_,layer) local t=widget("Texture",self); t.layer=layer; return t end
function methods:CreateFontString(_,layer,font) local t=widget("FontString",self); t.layer,t.font=layer,font; return t end
function methods:SetColorTexture(r,g,b,a) self.color={r,g,b,a or 1} end
function methods:SetTexture(t) self.texture=t end
function methods:SetTextColor(r,g,b) assert(type(r)=="number" and b); self.textColor={r,g,b} end
function methods:SetJustifyH(j) self.justify=j end
function methods:SetAlpha(a) self.alpha=a end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetWidth(w) self.w=w end
function methods:SetHeight(h) self.h=h end
function methods:GetWidth() return self.w or 1920 end
function methods:GetHeight() return self.h or 1080 end
function methods:SetPoint(...) self.anchors[#self.anchors+1]={...} end
function methods:ClearAllPoints() self.anchors={} end
function methods:SetAllPoints() self.anchors={{"TOPLEFT"},{"BOTTOMRIGHT"}} end
function methods:SetFrameLevel(n) self.level=n end
function methods:GetFrameLevel() return self.level end
function methods:GetEffectiveScale() return 1 end
function methods:GetCenter() return 0,0 end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(v) assert(type(v)=="boolean"); self.shown=v end
function methods:IsShown() return self.shown end
function methods:SetScript(name,fn) self.scripts[name]=fn end
function methods:HookScript(name,fn) self.scripts[name]=fn end
function methods:RegisterEvent(e) self.events=self.events or {}; self.events[e]=true end
function methods:UnregisterEvent(e) self.events[e]=nil end
function methods:SetText(t) assert(type(t)=="string" or type(t)=="number"); self.text=tostring(t) end
function methods:GetText() return self.text or "" end
function methods:GetStringWidth() return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""))*6.6 end
function methods:GetStringHeight()
    local lines=0
    for part in ((self.text or "").."\n"):gmatch("(.-)\n") do lines=lines+math.max(1,math.ceil(#part*5.6/(self.w or 9999))) end
    return lines*12
end
function methods:SetFocus() focus=self end
function methods:ClearFocus() if focus==self then focus=nil end end

unpack=unpack or table.unpack
UIParent=widget("Frame"); Minimap=widget("Frame",UIParent); Minimap.w,Minimap.h=140,140
CharacterFrame=widget("Frame",UIParent); CharacterTrinket1Slot=widget("Button",CharacterFrame)
GameTooltip=widget("GameTooltip",UIParent); GameTooltip.lines={}
function GameTooltip:SetOwner() self.lines={} end
function GameTooltip:AddLine(t) assert(type(t)=="string"); self.lines[#self.lines+1]=t end
function GameTooltip:AddDoubleLine(a,b) self.lines[#self.lines+1]=a..": "..b end
function GameTooltip:GetItem() end
UISpecialFrames,SlashCmdList={},{}
function CreateFrame(kind,name,parent) local w=widget(kind,parent); if name then _G[name]=w end; return w end
function GetCurrentKeyBoardFocus() return focus end
function GetLocale() return "enUS" end
local clock=0; function GetTime() clock=clock+10; return clock end
local shift=false; function IsShiftKeyDown() return shift end
function UnitClass() return class,class end
function UnitGUID() return "Player-1" end
C_Timer={After=function(_,fn) fn() end}
C_SpecializationInfo={GetSpecializationInfo=function(i) return i,"n","d",1,"r",1,i==3 and 31 or 5 end}
local postCall
Enum={TooltipDataType={Item=0}}
TooltipDataProcessor={AddTooltipPostCall=function(_,fn) postCall=fn end}
ITEM_QUALITY_COLORS={[4]={r=0.64,g=0.21,b=0.93}}
local items={
    [280977]={"Grovekeeper Cover","INVTYPE_HEAD",{"+17 Spirit","Equip: Increases healing done by up to 34 and damage done by up to 12 for all magical spells and effects."}},
    [280976]={"Grovekeeper Pauldrons","INVTYPE_SHOULDER",{"+13 Spirit","+14 Intellect"}},
    [280974]={"Grovekeeper Chestguard","INVTYPE_ROBE",{"+17 Spirit","+20 Intellect"}},
    [278318]={"Headdress of Enduring Faith","INVTYPE_HEAD",{"+30 Spirit","+22 Intellect","Equip: Increases healing done by up to 31."}},
    [13360]={"Gift of the Elven Magi","INVTYPE_WEAPON",{"(41.0 damage per second)","+10 Intellect"}},
    [19288]={"Darkmoon Card: Blue Dragon","INVTYPE_TRINKET",{"Equip: 2% chance on successful spellcast to regain mana."}}
}
local worn={[1]=280977,[3]=280976,[5]=280974,[16]=13360,[14]=19288}
local bag={278318}
local function id(v) return tonumber(tostring(v):match("item:(%d+)") or v) end
local function link(i) return i and "|Hitem:"..i..":0|h[x]|h" end
function GetInventoryItemLink(_,slot) return link(worn[slot]) end
C_Container={GetContainerNumSlots=function(b) return b==0 and #bag or 0 end,GetContainerItemLink=function(_,i) return link(bag[i]) end}
C_Item={
    GetItemInfo=function(v) local t=items[id(v)]; if t then return t[1],nil,4,65,60,"","",1,t[2] end end,
    GetItemInfoInstant=function(v) local t=items[id(v)]; return id(v),"","",t and t[2] or "INVTYPE_HEAD" end,
    GetItemIconByID=function(v) return "icon"..v end,GetItemQualityByID=function() return 4 end
}
C_TooltipInfo={GetHyperlink=function(v)
    local t=items[id(v)]; if not t then return end
    local lines={{leftText=t[1]}}; for _,l in ipairs(t[3]) do lines[#lines+1]={leftText=l} end
    return {lines=lines}
end}

local NS={}
for _,file in ipairs({"Core","Specs","Catalog","Items","Sets","UI","Main"}) do
    assert(loadfile("ForeverBiSPlanner/"..file..".lua"))("ForeverBiSPlanner",NS)
end
local events
for _,w in ipairs(all) do if w.events and w.events.ADDON_LOADED then events=w end end
local function fire(e,...) events.scripts.OnEvent(events,e,...) end
fire("ADDON_LOADED","ForeverBiSPlanner"); fire("PLAYER_ENTERING_WORLD")
local U=NS.UI
local function click(b,mouse) assert(b.shown,"hidden button"); b.scripts.OnClick(b,mouse or "LeftButton") end
local function type_(e,t) e:SetFocus(); e:SetText(t); if e.scripts.OnTextChanged then e.scripts.OnTextChanged(e,true) end end
local function number(t) return tonumber((t:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("%*",""))) end
SlashCmdList.FOREVERBISPLANNER()
if UI_TEST_DUMP then UI_TEST_DUMP("gear",U.frame,all) end

-- Everyone: 3 pages render, and the class's sets are listed.
for _,tab in ipairs({"Weights","Sets","Gear"}) do
    click(U.tabs[tab]); assert(U.pages[tab].shown)
    if UI_TEST_DUMP then UI_TEST_DUMP(tab:lower(),U.frame,all) end
end
click(U.tabs.Sets)
for _,row in ipairs(U.pages.Sets.list.rows) do if row.shown then
    click(row); assert(U.pages.Sets.bonuses[4].shown and U.doll.slots.Head.item,U.setKey)
    if UI_TEST_DUMP and U.setKey:find("Eclipse") then UI_TEST_DUMP("sets2",U.frame,all) end
end end
click(U.tabs.Gear)
if class~="DRUID" then print("UI smoke test passed for "..class); return end

local p,key=NS.profile()
assert(key=="spec-DRUID-Restoration","spec from talents")
local sum=number(U.doll.total.text)
-- Two Grovekeeper pieces give +10 Spirit (15 points); the tooltip shows a plain orange number.
GameTooltip.lines={}; postCall(GameTooltip,{hyperlink=link(280976)})
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]=="Item Score: |cffff800029|r",GameTooltip.lines[1])
shift=true; GameTooltip.lines={}; postCall(GameTooltip,{hyperlink=link(278318)}); shift=false
assert(#GameTooltip.lines==2 and GameTooltip.lines[2]:find("vs equipped head"),GameTooltip.lines[2])
-- Planning an item changes the sum; going back restores it.
local rows=U.pages.Gear.list.rows
local other; for _,row in ipairs(rows) do if row.shown and row.label.text:find("Headdress") then other=row end end
click(other); assert(p.plan.Head==278318 and U.pages.Gear.reset.shown and U.doll.change.text~="")
click(U.pages.Gear.reset); assert(not next(p.plan) and number(U.doll.total.text)==sum)
-- Extra points on a proc trinket and on a set bonus count immediately.
click(U.doll.slots["Trinket 2"]); type_(U.pages.Gear.extra,"25")
assert(p.adjustments[19288]==25 and number(U.doll.total.text)==sum+25)
click(U.tabs.Sets)
for _,row in ipairs(U.pages.Sets.list.rows) do if row.shown and row.label.text:find("Grovekeeper Raiment") then click(row) end end
type_(U.pages.Sets.bonuses[2].points,"40"); assert(p.setPoints["Grovekeeper Raiment"][3]==40)
assert(number(U.doll.total.text)==sum+65)
type_(U.pages.Sets.bonuses[2].points,"abc"); assert(p.setPoints["Grovekeeper Raiment"][3]==40)
-- A background refresh keeps the text being typed.
fire("PLAYER_EQUIPMENT_CHANGED"); assert(U.pages.Sets.bonuses[2].points.text=="abc")
-- Weights save while typing.
click(U.tabs.Weights); type_(U.pages.Weights.fields.spirit,"0,5"); assert(p.weights.spirit==0.5)
click(U.pages.Weights.reset); assert(p.weights.spirit==1.5 and U.pages.Weights.fields.spirit.text=="1.5")
-- "+" adds a button on top; the new profile is active and can be renamed and deleted.
local function plus() for _,b in ipairs(U.profiles) do if b.shown and b.label.text=="+" then return b end end end
local function named(n) for _,b in ipairs(U.profiles) do if b.shown and b.label.text==n then return b end end end
click(plus()); type_(U.prompt.input,"My PvP"); click(U.prompt.save)
assert(named("My PvP") and NS.profile().name=="My PvP" and not U.prompt.shown)
if UI_TEST_DUMP then U.tab="Gear"; U.refresh(); UI_TEST_DUMP("custom",U.frame,all) end
click(named("My PvP"),"RightButton"); type_(U.prompt.input,"Raid"); click(U.prompt.save); assert(named("Raid"))
click(named("Raid"),"RightButton"); click(U.prompt.delete); assert(named("Raid")); click(U.prompt.delete)
assert(not named("Raid") and select(2,NS.profile())=="spec-DRUID-Restoration")
click(named("Balance"),"RightButton"); assert(not U.prompt.shown)
for i=1,12 do click(plus()); type_(U.prompt.input,"Profile number "..i); click(U.prompt.save) end
assert(U.frame.h>560,"profile buttons wrap")
-- The sum in Character Info is the equipped gear.
local found; for _,w in ipairs(all) do if w.parent and w.parent.parent==CharacterTrinket1Slot and w.text then found=w.text end end
assert(found and found:find("|cffff8000"),"character sum")
print("UI smoke test passed for "..class)
