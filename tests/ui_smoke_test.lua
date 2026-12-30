-- Runs the whole addon against a small stand-in for the WoW client: opens every page, clicks and types.
-- Unknown widget methods raise an error. It cannot prove how the real client renders the window.
local class=UI_TEST_CLASS or os.getenv("UI_TEST_CLASS") or "DRUID"
local methods={}
for name in ([[SetTexture SetColorTexture SetTextColor SetJustifyH SetAutoFocus SetMaxLetters SetCursorPosition
    SetFrameStrata SetMovable SetClampedToScreen EnableMouse EnableMouseWheel RegisterForDrag RegisterForClicks StartMoving
    StopMovingOrSizing SetHighlightTexture SetAlpha SetScale SetUnit Undress TryOn SetHyperlink
    SetTextureSliceMargins SetTextureSliceMode SetFont SetShadowOffset SetWordWrap SetTextInsets SetDrawLayer AddMaskTexture SetTexCoord]]):gmatch("%S+") do methods[name]=function() end end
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
function methods:SetPoint(...)
    local new={...}
    for i,a in ipairs(self.anchors) do if a[1]==new[1] then self.anchors[i]=new; return end end
    self.anchors[#self.anchors+1]=new
end
function methods:CreateMaskTexture() return widget("MaskTexture",self) end
function methods:SetVertexColor(r,g,b,a) assert(r and g and b); self.tint={r,g,b,a or 1} end
function methods:SetFont(path,size) assert(size); self.size,self.bold=size,path:find("ExtraBold")~=nil; return true end
function methods:SetWordWrap(v) self.oneLine=not v end
function methods:SetDrawLayer(l,n) self.layer,self.sub=l,n end
function methods:GetBottom() return self.bottom or 500 end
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
function methods:GetStringWidth() return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""))*(self.size or 12)*0.58 end
function methods:GetStringHeight()
    local lines=0
    for part in ((self.text or "").."\n"):gmatch("(.-)\n") do lines=lines+math.max(1,math.ceil(#part*(self.size or 12)*0.53/(self.w or 9999))) end
    return lines*(self.size or 12)*1.3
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
function UnitFactionGroup() return "Alliance" end
function UnitLevel() return 60 end
function UnitGUID() return "Player-1" end
C_Timer={After=function(_,fn) fn() end}
C_SpecializationInfo={GetSpecializationInfo=function(i) return i,"n","d",1,"r",1,i==3 and 31 or 5 end}
local postCall
Enum={TooltipDataType={Item=0}}
TooltipDataProcessor={AddTooltipPostCall=function(_,fn) postCall=fn end}
ITEM_QUALITY_COLORS={[2]={r=0.12,g=1,b=0},[3]={r=0,g=0.44,b=0.87},[4]={r=0.64,g=0.21,b=0.93}}
-- Not in the built-in database, so it is read from its tooltip.
local items={[999001]={"Test Ring","INVTYPE_FINGER",{"+10 Spirit","Use: Something odd.","Test Pair (0/2)","(2) Set: +24 Attack Power."}}}
local worn={[1]=280977,[3]=280976,[5]=280974,[11]=999001,[14]=19288,[16]=13360}
local bag={278318}
local function id(v) return tonumber(tostring(v):match("item:(%d+)") or v) end
local function link(i) return i and "|Hitem:"..i..":0|h[x]|h" end
function GetInventoryItemLink(_,slot) return link(worn[slot]) end
C_Container={GetContainerNumSlots=function(b) return b==0 and #bag or 0 end,GetContainerItemLink=function(_,i) return link(bag[i]) end}
C_Item={
    GetItemInfo=function(v) local t=items[id(v)]; if t then return t[1],nil,4,65,60,"","",1,t[2] end end,
    GetItemInfoInstant=function(v) local t=items[id(v)]; return id(v),"","",t and t[2] or "INVTYPE_HEAD" end,
    GetItemIconByID=function(v) return "icon"..v end,GetItemQualityByID=function() return 4 end,GetItemNameByID=function() end
}
C_TooltipInfo={GetHyperlink=function(v)
    local t=items[id(v)]; if not t then return end
    local lines={{leftText=t[1]}}; for _,l in ipairs(t[3]) do lines[#lines+1]={leftText=l} end
    return {lines=lines}
end}

local NS={}
for _,file in ipairs({"Core","Specs","ItemData","Data","Rank","Items","Sets","UI","Main"}) do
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
local function dump(name) if UI_TEST_DUMP then UI_TEST_DUMP(name,U.frame,all) end end
local function plus() for _,b in ipairs(U.profiles) do if b.shown and b.label.text=="+" then return b end end end
local function named(n) for _,b in ipairs(U.profiles) do if b.shown and b.label.text==n then return b end end end
local function hover(i) GameTooltip:Show(); postCall(GameTooltip,{hyperlink=link(i)}); return NS.cards[GameTooltip] end
local function choose(label)
    for _,b in ipairs(U.prompt.grid) do if b.shown and b.label.text==label then return click(b) end end
    error("no choice "..label)
end
SlashCmdList.FOREVERBISPLANNER()

-- Only druids start with a profile. Everyone else sees no scores until they add one.
if class~="DRUID" then
    assert(not NS.profile() and U.start.shown and not U.doll.sum.shown and not U.pages.Gear.shown)
    assert(not hover(280977) and not (NS.characterSum and NS.characterSum.shown))
    dump("start")
    click(U.start.create); assert(U.prompt.shown and #U.prompt.grid==9); dump("class")
    choose(class:sub(1,1)..class:sub(2):lower()); dump("spec")
    click(U.prompt.back); choose(class:sub(1,1)..class:sub(2):lower()); choose(NS.specs[class][1].name)
    assert(U.tab=="Weights" and U.pages.Weights.note.text:find("^Starting numbers from ") and NS.profile().name==NS.specs[class][1].name)
    type_(U.pages.Weights.name,"Mine"); assert(named("Mine"))
    assert( NS.profile().role==NS.specs[class][1].role and not U.prompt.shown)
end

-- Everyone: 3 pages render, every slot has upgrades or says why not, and the class's sets are listed.
for _,tab in ipairs({"Weights","Sets","Gear"}) do click(U.tabs[tab]); assert(U.pages[tab].shown); dump(tab:lower()) end
local g=U.pages.Gear
for _,slot in ipairs(NS.Core.slots) do
    click(U.doll.slots[slot[1]]); assert(g.list.rows[1].shown~=g.empty.shown,slot[1])
end
click(U.doll.slots["Trinket 2"]); dump("trinket")
click(U.tabs.Sets)
for _,row in ipairs(U.pages.Sets.list.rows) do if row.shown then
    click(row); assert(not NS.sets[U.setKey] or U.pages.Sets.bonuses[4].shown and U.doll.slots.Head.item,U.setKey)
    if U.setKey:find("Raiment") then dump("sets2") end
end end
click(U.doll.slots.Head); assert(U.tab=="Gear" and U.slot=="Head","a slot leads back to Gear")
if class~="DRUID" then
    -- Deleting the last profile brings back the start page.
    click(named("Mine"),"RightButton"); click(U.prompt.delete); click(U.prompt.delete)
    assert(not NS.profile() and U.start.shown)
    print("UI smoke test passed for "..class); return
end

local p,key=NS.profile()
assert(key=="resto-druid" and p.name=="Resto Druid" and named("Resto Druid") and #NS.Core.visible(NS.db,class)==1)
local sum=number(U.doll.total.text)
assert(number(NS.characterSum.text.text)==sum,"the same sum in Character Info")
-- The card of the worn item, and better ones below it.
assert(g.card.name.text=="Grovekeeper Cover" and g.card.sub.text:find("Onyxia"))
assert(g.list.rows[1].delta.text:find("^%+%d"))
-- Mini tooltip: rank, score and comparison, without touching the item tooltip.
GameTooltip.lines={}
local card=hover(278940)
assert(card.shown and card.title.text:find("^#%d+ for Head$") and card.score.text=="104" and #GameTooltip.lines==0,card.score.text)
assert(card.best.text:find("^Best") and card.delta.text:find("^[+-]%d"))
if UI_TEST_DUMP then card.parent=nil; card.scripts.OnUpdate(card,1); UI_TEST_DUMP("tip",card,all) end
GameTooltip.bottom=20; card.scripts.OnUpdate(card,1); assert(card.anchors[1][1]=="BOTTOMLEFT","moves above without room below")
GameTooltip.bottom=nil
assert(hover(280977).versus.text=="Equipped")
GameTooltip.scripts.OnTooltipCleared(); assert(not card.shown)
hover(280977); assert(not hover(7922).shown,"plate is not for druids")
-- An unknown item is read from its tooltip, its set is learned, and its effect asks for points.
assert(hover(999001).note.text~="" and NS.db.sets["Test Pair"].members[999001])
-- Planning an item changes the sum; going back restores it.
click(g.list.rows[1]); assert(p.plan.Head and g.reset.shown and U.doll.change.text~="" and g.card.sub.text:find("^Planned"))
assert(number(NS.characterSum.text.text)==sum,"plans do not change Character Info")
click(g.reset); assert(not next(p.plan) and number(U.doll.total.text)==sum)
-- Search finds any item, for any slot, by name or ID.
type_(g.search,"darkmoon card"); assert(g.head.text=="Search results" and g.list.rows[1].sub.text:find("^Trinket")); dump("search")
click(g.list.rows[2]); assert(U.slot:find("^Trinket") and g.search.text=="" and next(p.plan)); click(g.reset)
type_(g.search,"278940"); assert(g.list.rows[1].name.text=="Circlet of Preserved Moments" and not g.list.rows[2].shown); type_(g.search,"")
-- The user's points on a trinket and on a set bonus count immediately.
click(U.doll.slots["Trinket 2"]); type_(g.card.points,"25")
assert(p.adjustments[19288]==25 and number(U.doll.total.text)==sum+25)
click(U.tabs.Sets)
for _,row in ipairs(U.pages.Sets.list.rows) do if row.shown and row.label.text=="Grovekeeper Raiment" then click(row) end end
local bonus=U.pages.Sets.bonuses[2]
type_(bonus.points,"40"); assert(p.setPoints["Grovekeeper Raiment"][3]==40)
assert(number(U.doll.total.text)==sum+65)
type_(bonus.points,"abc"); assert(p.setPoints["Grovekeeper Raiment"][3]==40)
-- A background refresh keeps the text being typed.
fire("PLAYER_EQUIPMENT_CHANGED"); assert(bonus.points.text=="abc")
-- Weights save while typing and re-rank everything.
click(U.tabs.Weights); type_(U.pages.Weights.fields.spirit,"0,5"); assert(p.weights.spirit==0.5)
assert(number(U.doll.total.text)<sum+65)
-- "+" adds a button on top; the new profile is active and can be renamed and deleted.
click(plus()); choose("Druid"); choose("Restoration"); type_(U.pages.Weights.name,"My PvP")
assert(NS.profile().name=="My PvP" and NS.profile().weights.spirit==1.5)
fire("PLAYER_EQUIPMENT_CHANGED"); assert(U.pages.Weights.name.text=="My PvP")
U.tab="Gear"; U.refresh(); dump("custom")
click(named("My PvP"),"RightButton"); type_(U.prompt.input,"Raid"); click(U.prompt.save); assert(named("Raid"))
click(named("Raid"),"RightButton"); click(U.prompt.delete); assert(named("Raid")); click(U.prompt.delete)
assert(not named("Raid") and select(2,NS.profile())=="resto-druid")
-- A profile for another class brings that class's stats, sets and items.
click(plus()); choose("Warrior"); choose("Fury")
assert(U.pages.Weights.fields.offhandDps and not U.pages.Weights.fields.healing and U.pages.Weights.fields.strength.text=="2.2")
click(U.tabs.Sets); assert(U.pages.Sets.list.rows[1].label.text=="Battlegear of Valor")
assert(hover(7922).shown and hover(7922).profile.text=="Fury")
click(U.tabs.Gear); assert(g.list.rows[1].shown)
click(named("Resto Druid")); assert(NS.Core.class=="DRUID" and not hover(7922).shown)
for i=1,12 do click(plus()); choose("Druid"); choose("Empty") end
assert(U.frame.h>694 and NS.profile().weights.healing==0,"profile buttons wrap, empty profile")
print("UI smoke test passed for "..class)
