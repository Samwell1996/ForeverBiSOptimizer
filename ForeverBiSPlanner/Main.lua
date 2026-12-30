local addonName,NS=...
local M,I,D,R=NS.Core,NS.Items,NS.Data,NS.Rank
local char,class,ready,level,equipCache

function NS.score(n) return string.format("%.0f",n or 0) end

-- Class and profile -------------------------------------------------------

local function specIndex()
    local info=C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo
    if not info then return end
    local best,most
    for i=1,3 do
        local ok,_,_,_,_,_,_,points=pcall(info,i)
        if ok and type(points)=="number" and points>(most or 0) then best,most=i,points end
    end
    return best
end
function NS.class() return class end
function NS.char() return char end
-- Items and sets follow the class of the active profile, which can be made for another class.
local function useClass(wanted)
    if M.class==wanted then return end
    M.class,M.dualWield=wanted,D.dualWield(wanted)
    D.setup(wanted,UnitFactionGroup and UnitFactionGroup("player"),level)
    R.clear(); I.clear(); equipCache=nil
end
function NS.profile()
    if not ready then return end
    local p,key=M.active(NS.db,char,class)
    useClass(p and p.class or class)
    return p,key
end

-- Equipped gear -----------------------------------------------------------

function NS.equipped()
    if equipCache and GetTime()-equipCache.time<5 then return equipCache end
    local out={items={},plan={},missing=0,time=GetTime()}
    for _,slot in ipairs(M.slots) do
        local link=GetInventoryItemLink("player",slot[2])
        if link then
            -- What is worn is usable, whatever the database says.
            local item=I.read(link) or D.cannotUse(I.id(link))
            if item then out.items[item.id]=item; out.plan[slot[1]]=item.id
            else out.missing=out.missing+1 end
        end
    end
    equipCache=out
    return out
end

-- Mini tooltip ------------------------------------------------------------

-- A card under the item tooltip. The tooltip itself, and what other addons add to it, stays untouched.
local cards={}
local GAP=4
local function place(card)
    local tip=card.tip
    local width,bottom=tip:GetWidth(),tip:GetBottom()
    card:SetWidth(math.max(250,width or 0))
    card.bar:SetWidth(math.max(1,(card:GetWidth()-32)*card.percent/100))
    local above=bottom~=nil and bottom<card:GetHeight()+GAP
    if card.above==above then return end
    card.above=above; card:ClearAllPoints()
    if above then card:SetPoint("BOTTOMLEFT",tip,"TOPLEFT",0,GAP) else card:SetPoint("TOPLEFT",tip,"BOTTOMLEFT",0,-GAP) end
end
local function createCard(tip)
    local U=NS.UI
    local C=U.colors
    local card=CreateFrame("Frame",nil,UIParent)
    card.tip=tip; card:SetFrameStrata("TOOLTIP"); card:SetSize(250,146)
    U.shape(card,"Fill12",C.window,nil,0.97); U.shape(card,"Line12",C.orange,"BORDER")
    local function line(y,size,color,bold)
        local left,right=U.text(card,size,color,nil,"LEFT",bold),U.text(card,size,C.white,nil,"RIGHT",true)
        left:SetPoint("TOPLEFT",16,-y); right:SetPoint("TOPRIGHT",-16,-y); return left,right
    end
    card.title,card.score=line(14,16,C.white,true)
    card.score:SetTextColor(unpack(C.sum))
    U.diamond(card,16):SetPoint("RIGHT",card.score,"LEFT",-4,0)
    card.profile=line(38,12,C.muted)
    local back=CreateFrame("Frame",nil,card); back:SetHeight(8); back:SetPoint("TOPLEFT",16,-62); back:SetPoint("TOPRIGHT",-16,-62)
    U.shape(back,"Fill4",C.line)
    card.bar=CreateFrame("Frame",nil,back); card.bar:SetSize(1,8); card.bar:SetPoint("LEFT")
    U.shape(card.bar,"Fill4",C.orange)
    card.best,card.share=line(80,12,C.soft)
    card.best:SetWordWrap(false); card.best:SetPoint("RIGHT",card.share,"LEFT",-8,0)
    card.versus,card.delta=line(104,12,C.soft)
    card.note=line(126,12,C.score)
    card.wait=0
    -- The tooltip can still grow or move after it is filled.
    card:SetScript("OnUpdate",function(self,elapsed)
        self.wait=self.wait-elapsed
        if self.wait>0 then return end
        self.wait=0.05
        if not self.tip:IsShown() or not pcall(place,self) then self:Hide() end
    end)
    tip:HookScript("OnHide",function() card:Hide() end)
    pcall(tip.HookScript,tip,"OnTooltipCleared",function() card:Hide() end)
    cards[tip]=card
    return card
end
local function describe(tip,data)
    local p=NS.profile()
    if not p then return end
    local value=data and (data.hyperlink or data.id)
    if not value and tip.GetItem then local _,link=tip:GetItem(); value=link end
    if not value or (issecretvalue and issecretvalue(value)) then return end
    local item=I.read(value,data)
    local rate=item and R.rate(p,item)
    if not rate then return end
    local U,card=NS.UI,cards[tip] or createCard(tip)
    local C=U.colors
    local equip=NS.equipped()
    local change,slot=R.compare(M.view(p,equip,true),item)
    card.percent=math.min(100,rate.percent)
    card.title:SetText("#"..rate.place.." for "..U.slotName(rate.group))
    card.score:SetText(NS.score(rate.score))
    card.profile:SetText(p.name)
    card.best:SetText(rate.best and rate.best.item.id~=item.id and "Best: "..U.itemName(rate.best.item) or "Best in slot")
    card.share:SetText(string.format("%.0f%%",math.floor(card.percent)))
    local delta=change and change.delta
    card.versus:SetText(delta and "Compared with equipped" or slot and "Equipped" or "Does not fit your equipped gear")
    card.delta:SetText(delta and string.format("%+.0f",delta) or "")
    card.delta:SetTextColor(unpack((delta or 0)>0.05 and C.green or (delta or 0)<-0.05 and C.red or C.muted))
    local ask=item.unknown and not p.adjustments[item.id]
    card.note:SetText(ask and "Its effect needs your points" or "")
    card:SetHeight(ask and 152 or 130)
    card.above=nil; place(card); card:Show()
end
local busy=false
local function onItem(tip,data)
    if busy or not tip or (tip~=GameTooltip and tip~=ItemRefTooltip) then return end
    busy=true
    if cards[tip] then cards[tip]:Hide() end
    pcall(describe,tip,data)
    busy=false
end
NS.onItem=onItem
NS.cards=cards

-- Character Info ----------------------------------------------------------

local sum
local function refreshCharacter()
    local p=NS.profile()
    -- The game numbers trinkets from zero, so this is the lower one.
    local anchor=_G.CharacterTrinket1Slot
    if not anchor then return end
    if not p then if sum then sum:Hide() end; return end
    if not sum then
        local U=NS.UI
        sum=CreateFrame("Frame",nil,anchor); NS.characterSum=sum
        sum:SetSize(80,20); sum:SetPoint("TOPRIGHT",anchor,"BOTTOMRIGHT",0,-6)
        sum:SetFrameLevel(anchor:GetFrameLevel()+5)
        sum.text=U.text(sum,17,U.colors.sum,nil,"RIGHT",true); sum.text:SetPoint("RIGHT")
        U.diamond(sum,16):SetPoint("RIGHT",sum.text,"LEFT",-4,0)
        sum:EnableMouse(true)
        sum:SetScript("OnEnter",function(self)
            local active=NS.profile()
            if not active then return end
            local equip=NS.equipped()
            local total=M.total(M.view(active,equip,true))
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine(active.name)
            GameTooltip:AddDoubleLine("Items",NS.score(total.raw),1,1,1,1,0.5,0)
            GameTooltip:AddDoubleLine("Set bonuses",NS.score(total.bonus),1,1,1,1,0.5,0)
            if equip.missing>0 then GameTooltip:AddLine(equip.missing.." item(s) could not be read",1,0.25,0.2) end
            GameTooltip:Show()
        end)
        sum:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local equip=NS.equipped()
    sum.text:SetText(NS.score(M.total(M.view(p,equip,true)).total)..(equip.missing>0 and "*" or ""))
    sum:Show()
end
NS.refreshCharacter=refreshCharacter

-- Minimap button ----------------------------------------------------------

local function createMinimapButton()
    if not Minimap or NS.minimapButton then return end
    local b=CreateFrame("Button","ForeverBiSPlannerMinimapButton",Minimap)
    NS.minimapButton=b
    b:SetSize(32,32)
    b:SetFrameLevel(Minimap:GetFrameLevel()+8)
    local icon=b:CreateTexture(nil,"ARTWORK")
    icon:SetSize(20,20); icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    local border=b:CreateTexture(nil,"OVERLAY")
    border:SetSize(54,54); border:SetPoint("TOPLEFT",0,0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local function position()
        local a=math.rad(NS.db.minimapAngle or 225)
        b:ClearAllPoints()
        b:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*(Minimap:GetWidth()/2+5),math.sin(a)*(Minimap:GetHeight()/2+5))
    end
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick",function() NS.UI.open() end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local scale=Minimap:GetEffectiveScale()
            local cx,cy=Minimap:GetCenter()
            NS.db.minimapAngle=math.deg(math.atan2(y/scale-cy,x/scale-cx))
            position()
        end)
    end)
    b:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("ForeverBiSPlanner")
        GameTooltip:AddLine("Click to open. Drag to move.",1,1,1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    position()
end

-- Events ------------------------------------------------------------------

local pending=false
local function refreshSoon()
    if pending or not ready then return end
    pending=true
    C_Timer.After(0.3,function()
        pending=false; equipCache=nil
        refreshCharacter()
        if NS.UI.frame and NS.UI.frame:IsShown() then NS.UI.refresh(true) end
    end)
end
local f=CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent",function(self,event,arg)
    if event=="ADDON_LOADED" then
        if arg~=addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        ForeverBiSPlannerDB=M.init(ForeverBiSPlannerDB,NS.sets)
        NS.db=ForeverBiSPlannerDB
        SLASH_FOREVERBISPLANNER1="/fbp"
        SLASH_FOREVERBISPLANNER2="/foreverbisplanner"
        SlashCmdList.FOREVERBISPLANNER=function() NS.UI.open() end
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,onItem)
        elseif GameTooltip then
            GameTooltip:HookScript("OnTooltipSetItem",function(t) onItem(t) end)
        end
        for _,name in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","GET_ITEM_INFO_RECEIVED","PLAYER_LEVEL_UP"}) do
            pcall(self.RegisterEvent,self,name)
        end
        if CharacterFrame then CharacterFrame:HookScript("OnShow",refreshCharacter) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        local _,token=UnitClass("player")
        class,char=token,UnitGUID("player")
        ready=class~=nil and char~=nil
        level=UnitLevel and UnitLevel("player")
        M.class=nil
        NS.specIndex=specIndex()
        createMinimapButton()
        refreshSoon()
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        local open=NS.UI.frame and NS.UI.frame:IsShown()
        if open or (equipCache and equipCache.missing>0) then refreshSoon() end
    else
        if event=="PLAYER_LEVEL_UP" then level,M.class=arg,nil
        elseif event~="PLAYER_EQUIPMENT_CHANGED" then NS.specIndex=specIndex() end
        refreshSoon()
    end
end)
