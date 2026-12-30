local addonName,NS=...
local M,I=NS.Core,NS.Items
local ORANGE="|cffff8000"
local char,class,ready

function NS.score(n) return string.format("%.0f",n or 0) end
function NS.orange(n) return ORANGE..NS.score(n).."|r" end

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
function NS.profile()
    if not ready then return end
    return M.active(NS.db,char,class,NS.specIndex)
end

-- Equipped gear -----------------------------------------------------------

local equipCache
function NS.equipped()
    if equipCache and GetTime()-equipCache.time<5 then return equipCache end
    local out={items={},plan={},missing=0,time=GetTime()}
    for _,slot in ipairs(M.slots) do
        local link=GetInventoryItemLink("player",slot[2])
        if link then
            local item=I.read(link)
            if item then out.items[item.id]=item; out.plan[slot[1]]=item.id
            else out.missing=out.missing+1 end
        end
    end
    equipCache=out
    return out
end

-- Item tooltip ------------------------------------------------------------

local busy=false
local function describe(tip,data)
    local p=NS.profile()
    if not p then return end
    local link=data and data.hyperlink
    if not link and tip.GetItem then local _,l=tip:GetItem(); link=l end
    local value=link or data and data.id
    if not value or (issecretvalue and issecretvalue(value)) then return end
    local id=I.id(value)
    local item=id and (I.read(value,data) or p.items[id])
    local score=item and M.itemScore(item,p)
    if not score then return end
    tip:AddLine("Item Score: "..NS.orange(score),1,0.82,0)
    if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local equip=NS.equipped()
    local q=M.view(p,equip,true)
    if equip.missing>0 then return end
    local items=q.items
    q.items=setmetatable({[id]=item},{__index=items})
    for _,slot in ipairs(M.slots) do
        if M.fits(item,slot[1]) and q.plan[slot[1]]~=id then
            local result=M.evaluate(q,slot[1],id)
            if result.valid and result.complete then
                local d=result.delta
                local text=string.format("%+.1f vs equipped %s",d,slot[1]:lower())
                if result.bonusDelta~=0 then text=text..string.format(" (sets %+.1f)",result.bonusDelta) end
                if d>0.05 then tip:AddLine(text,0.2,1,0.2) elseif d<-0.05 then tip:AddLine(text,1,0.25,0.2) else tip:AddLine(text,0.7,0.7,0.7) end
            end
        end
    end
end
local function addTooltip(tip,data)
    if busy or not tip or tip==I.scanner or not tip.AddLine then return end
    busy=true
    pcall(describe,tip,data)
    busy=false
end

-- Character Info ----------------------------------------------------------

local label
local function refreshCharacter()
    local p=NS.profile()
    -- The game numbers trinkets from zero, so this is the lower one.
    local anchor=_G.CharacterTrinket1Slot
    if not p or not anchor then return end
    if not label then
        label=CreateFrame("Frame",nil,anchor)
        label:SetSize(70,20)
        label:SetPoint("RIGHT",anchor,"LEFT",-10,0)
        label:SetFrameLevel(anchor:GetFrameLevel()+5)
        label.text=label:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        label.text:SetPoint("RIGHT")
        label:EnableMouse(true)
        label:SetScript("OnEnter",function(self)
            local active=NS.profile()
            if not active then return end
            local equip=NS.equipped()
            local total=M.total(M.view(active,equip,true))
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine("Gear score: "..active.name)
            GameTooltip:AddDoubleLine("Items",NS.score(total.raw),1,1,1,1,0.5,0)
            GameTooltip:AddDoubleLine("Set bonuses",NS.score(total.bonus),1,1,1,1,0.5,0)
            if equip.missing>0 then GameTooltip:AddLine(equip.missing.." item(s) could not be read",1,0.25,0.2) end
            GameTooltip:Show()
        end)
        label:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local equip=NS.equipped()
    label.text:SetText(NS.orange(M.total(M.view(p,equip,true)).total)..(equip.missing>0 and "*" or ""))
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
        ForeverBiSPlannerDB=M.init(ForeverBiSPlannerDB,NS.catalog,NS.sets)
        NS.db=ForeverBiSPlannerDB
        SLASH_FOREVERBISPLANNER1="/fbp"
        SLASH_FOREVERBISPLANNER2="/foreverbisplanner"
        SlashCmdList.FOREVERBISPLANNER=function() NS.UI.open() end
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,addTooltip)
        elseif GameTooltip then
            GameTooltip:HookScript("OnTooltipSetItem",function(t) addTooltip(t) end)
        end
        for _,name in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","GET_ITEM_INFO_RECEIVED","MODIFIER_STATE_CHANGED"}) do
            pcall(self.RegisterEvent,self,name)
        end
        if CharacterFrame then CharacterFrame:HookScript("OnShow",refreshCharacter) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        local _,token=UnitClass("player")
        class,char=token,UnitGUID("player")
        ready=class~=nil and char~=nil
        NS.specIndex=specIndex()
        createMinimapButton()
        refreshSoon()
    elseif event=="MODIFIER_STATE_CHANGED" then
        -- Shift shows or hides the comparison without moving the mouse.
        if (arg=="LSHIFT" or arg=="RSHIFT") and GameTooltip:IsShown() and GameTooltip.RefreshData then
            local _,link=GameTooltip:GetItem()
            if link then GameTooltip:RefreshData() end
        end
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        local open=NS.UI.frame and NS.UI.frame:IsShown()
        if open or (equipCache and equipCache.missing>0) then refreshSoon() end
    else
        if event~="PLAYER_EQUIPMENT_CHANGED" then NS.specIndex=specIndex() end
        refreshSoon()
    end
end)
