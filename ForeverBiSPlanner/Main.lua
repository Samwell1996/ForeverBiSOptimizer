local addonName,NS=...
local M,I=NS.Core,NS.Items
local f=CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
local function current() return NS.db and NS.db.profiles[NS.db.active] end
local function equipped(p)
    local q=M.copy(p)
    q.plan={}; q.items=M.copy(p.items); q.equipped=true
    local missing=0
    for _,slot in ipairs(M.slots) do
        local link=GetInventoryItemLink("player",slot[2])
        if link then
            local id=I.id(link)
            local item=id and (I.read(link) or q.items[id])
            if item then q.items[id]=item; q.plan[slot[1]]=id
            else missing=missing+1 end
        end
    end
    -- Scanning may discover set IDs and membership after the profile was copied.
    q.sets=p.sets
    return q,missing
end
local overlays=setmetatable({},{__mode="k"})
local function overlay(owner)
    if overlays[owner] then return overlays[owner] end
    local tip=CreateFrame("GameTooltip",nil,UIParent,"GameTooltipTemplate")
    tip:SetFrameStrata("TOOLTIP")
    owner:HookScript("OnHide",function() tip:Hide() end)
    overlays[owner]=tip
    return tip
end
local function addTooltip(owner,data)
    local p=current()
    if not p or not owner or owner==I.scanner or not owner.GetItem then return end
    if NS.scoringTooltip then return end
    NS.scoringTooltip=true
    local ok=pcall(function()
        local tip=overlay(owner)
        tip:Hide()
        local _,link=owner:GetItem()
        local id=I.id(link) or (data and data.id)
        if not id or (issecretvalue and issecretvalue(id)) then return end
        local item=I.read(link or id,data) or p.items[id]
        if not item then return end
        local score=M.itemScore(item,p)
        if not score then return end
        local q,missing=equipped(p)
        local before=M.total(q)
        q.items[id]=item
        tip:SetOwner(owner,"ANCHOR_NONE")
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT",owner,"BOTTOMLEFT",0,-3)
        tip:ClearLines()
        tip:AddLine("ForeverGearScore - "..p.spec.." / "..p.name,0.9,0.75,0.35)
        tip:AddDoubleLine("Item Score",string.format("%.1f",score),1,1,1,1,1,1)
        if missing==0 and before.unknown==0 and #before.invalid==0 then
            for _,slot in ipairs(M.slots) do
                if M.fits(slot[1],item) then
                    local result=M.evaluate(q,slot[1],id)
                    if result.valid and result.complete then
                        local d=result.delta
                        local oldID=q.plan[slot[1]]
                        local baseline=oldID and M.itemScore(q.items[oldID],p) or 0
                        if item.twoHand and slot[1]=="Main hand" and q.plan["Off hand"] then
                            baseline=baseline+(M.itemScore(q.items[q.plan["Off hand"]],p) or 0)
                        end
                        local percent=baseline>0 and string.format(" (%+.1f%%)",100*d/baseline) or ""
                        local suffix=(item.slot=="Ring" or item.slot=="Trinket" or item.oneHand) and (" ["..slot[1].."]") or ""
                        tip:AddLine(string.format("%+.1f pts%s vs equipped%s",d,percent,suffix),d>0 and 0.2 or d<0 and 1 or 0.7,d>0 and 1 or d<0 and 0.25 or 0.7,d==0 and 0.7 or 0.2)
                        if #result.setChanges>0 then
                            tip:AddLine(string.format("Set bonus change: %+.1f",result.bonusDelta),0.9,0.75,0.35)
                            for _,change in ipairs(result.setChanges) do
                                tip:AddLine(string.format("%s %dpc %s (%+.1f pts)",change.set,change.threshold,
                                    change.gained and "gained" or "lost",change.points),
                                    change.gained and 0.3 or 1,change.gained and 0.9 or 0.4,0.3)
                            end
                        end
                    end
                end
            end
        else
            tip:AddLine("Equipped score incomplete",0.7,0.7,0.7)
        end
        if IsShiftKeyDown and IsShiftKeyDown() then
            for _,stat in ipairs(M.stats) do
                local value=item.stats[stat[1]]
                if value and value~=0 then
                    tip:AddDoubleLine(stat[2],string.format("%.1f",value*(p.weights[stat[1]] or 0)),0.8,0.8,0.8,1,1,1)
                end
            end
        end
        tip:Show()
    end)
    NS.scoringTooltip=false
    if not ok and overlays[owner] then overlays[owner]:Hide() end
end
local label
local function refreshCharacter()
    local p=current()
    local anchor=_G.CharacterTrinket1Slot
    anchor=_G.CharacterTrinket2Slot or anchor
    if not p or not anchor then return end
    if not label then
        label=CreateFrame("Button",nil,anchor)
        label:SetSize(64,18)
        label:SetPoint("RIGHT",anchor,"LEFT",-3,0)
        label.text=label:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        label.text:SetPoint("RIGHT")
        label:SetScript("OnEnter",function(self)
            local active=current()
            if not active then return end
            local q,missing=equipped(active)
            local total=M.total(q)
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine("ForeverGearScore - "..active.spec.." / "..active.name)
            GameTooltip:AddDoubleLine("Equipment",string.format("%.1f",total.raw))
            GameTooltip:AddDoubleLine("Set bonuses",string.format("%.1f",total.bonus))
            for _,row in ipairs(total.active) do
                GameTooltip:AddDoubleLine(row.set.." ("..row.threshold.."pc)",string.format("%.1f",row.points))
            end
            if missing>0 or total.unknown>0 or #total.invalid>0 then GameTooltip:AddLine("Incomplete score",1,0.5,0) end
            GameTooltip:Show()
        end)
        label:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local q,missing=equipped(p)
    local total=M.total(q)
    label.text:SetText(string.format("%.1f%s",total.total,(missing>0 or total.unknown>0 or #total.invalid>0) and "*" or ""))
end
NS.refreshCharacter=refreshCharacter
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
f:SetScript("OnEvent",function(self,event,name)
    if event=="ADDON_LOADED" then
        if name~=addonName then return end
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
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        if CharacterFrame then CharacterFrame:HookScript("OnShow",refreshCharacter) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        local _,class=UnitClass("player")
        local name,realm=UnitName("player")
        realm=(realm and realm~="" and realm) or GetRealmName()
        if name and realm then M.bindCharacter(NS.db,realm..":"..name,class) end
        if NS.UI.frame and NS.UI.frame:IsShown() then NS.UI.refresh() end
    elseif event=="PLAYER_EQUIPMENT_CHANGED" then
        if NS.UI.frame and NS.UI.frame:IsShown() then NS.UI.refresh() end
    end
    createMinimapButton()
    refreshCharacter()
end)
