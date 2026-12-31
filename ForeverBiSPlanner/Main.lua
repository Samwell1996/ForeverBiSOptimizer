local addonName,NS=...
local M,I,D,R=NS.Core,NS.Items,NS.Data,NS.Rank
local char,class,ready,level,equipCache

function NS.score(n) return string.format("%.0f",n or 0) end

-- Class and profile -------------------------------------------------------

-- The points in the three talent trees of a talent group, read like the game's own talent window does it: every
-- class has one trait tree, the talent trees are its groups. Trees without points can be missing in the answer.
local function readPoints(group)
    local config=C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
    local info=config and C_Traits.GetConfigInfo(config)
    if not info then return end
    local shown,ids,place={},{},{}
    for _,tree in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(info.treeIDs[1])) do shown[#shown+1]=tree end
    table.sort(shown,function(a,b) return a.orderIndex<b.orderIndex end)
    for i,tree in ipairs(shown) do ids[i]=tree.groupID; place[tree.groupID]=i end
    local points={0,0,0}
    for _,tree in ipairs(C_Traits.GetGroupCurrencyInfo(config,ids)) do
        local i=place[tree.traitNodeGroupID]
        for _,currency in ipairs(tree.currencyInfos) do
            if points[i] then points[i]=math.max(points[i],currency.spent) end
        end
    end
    return points
end
-- The tree with the most points and the points for primary and secondary talents, and which of them is active.
-- A group that does not exist or cannot be read has neither.
local function readTalents()
    local trees,points,active={},{},1
    local ok,group=pcall(function() return C_SpecializationInfo.GetActiveSpecGroup() end)
    if ok and group==2 then active=2 end
    for n=1,2 do
        local read,spent=pcall(readPoints,n)
        if read and spent then
            points[n]=spent
            local most=0
            for i=1,3 do if spent[i]>most then trees[n],most=i,spent[i] end end
        end
    end
    return trees,points,active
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
-- The profile that the window shows (NS.viewed), or the one for the active talents.
function NS.profile()
    if not ready then return end
    local p,key=M.active(NS.db,char,class)
    if NS.viewed and NS.db.profiles[NS.viewed] then p,key=NS.db.profiles[NS.viewed],NS.viewed end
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

-- A card under the item tooltip: the user's score, and which specializations want the item.
-- The tooltip itself, and what other addons add to it, stays untouched.
local cards={}
local GAP,ROW,HEAD,ROWS=4,18,27,14 -- lines of the card: classes and their specializations
local function place(card)
    local tip=card.tip
    local width,bottom=tip:GetWidth(),tip:GetBottom()
    card:SetWidth(math.max(220,width or 0))
    local above=bottom~=nil and bottom<card:GetHeight()+GAP
    if card.above==above then return end
    card.above=above; card:ClearAllPoints()
    if above then card:SetPoint("BOTTOMLEFT",tip,"TOPLEFT",0,GAP) else card:SetPoint("TOPLEFT",tip,"BOTTOMLEFT",0,-GAP) end
end
local function createCard(tip)
    local U=NS.UI
    local C=U.colors
    local card=CreateFrame("Frame",nil,UIParent)
    card.tip=tip; card:SetFrameStrata("TOOLTIP"); card:SetSize(220,60)
    U.shape(card,"Fill12",C.window,nil,0.97); U.shape(card,"Line12",C.line,"BORDER")
    card.mine=CreateFrame("Frame",nil,card); card.mine:SetHeight(22)
    card.mine:SetPoint("TOPLEFT",12,-9); card.mine:SetPoint("TOPRIGHT",-12,-9)
    local gem=U.diamond(card.mine,16); gem:SetPoint("LEFT")
    card.score=U.text(card.mine,16,C.sum,nil,"LEFT",true); card.score:SetPoint("LEFT",gem,"RIGHT",5,0)
    card.delta=U.text(card.mine,13,C.white,nil,"RIGHT",true); card.delta:SetPoint("RIGHT")
    card.sets=U.text(card,12,C.white); card.sets:SetPoint("TOPLEFT",12,-33); card.sets:SetHeight(15)
    card.rows={}
    for i=1,ROWS do
        local row=CreateFrame("Frame",nil,card); row:SetHeight(ROW)
        row.icon=row:CreateTexture(nil,"ARTWORK"); row.icon:SetSize(16,16); row.icon:SetPoint("LEFT"); row.icon:SetTexCoord(0.07,0.93,0.07,0.93)
        row.place=U.text(row,13,C.white,nil,"RIGHT",true); row.place:SetPoint("RIGHT")
        row.name=U.text(row,12,C.white)
        row.line=row:CreateTexture(nil,"ARTWORK"); row.line:SetHeight(1)
        row.line:SetPoint("BOTTOMLEFT",0,3); row.line:SetPoint("BOTTOMRIGHT",0,3)
        card.rows[i]=row
    end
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
    local value=data and (data.hyperlink or data.id)
    if not value and tip.GetItem then local _,link=tip:GetItem(); value=link end
    if not value or (issecretvalue and issecretvalue(value)) then return end
    local item=p and I.read(value,data)
    local rate=item and R.rate(p,item)
    local known=D.any(I.id(value)) or item
    if not known then return end
    local rows,group=R.specs(known)
    -- One block per class: its name, then its specializations. The class of the user's profile comes first, and
    -- the profile replaces its specialization. The others follow by their best place.
    local blocks,byClass={},{}
    local function want(class,name,place,percent)
        local block=byClass[class]
        if not block then block={class=class}; byClass[class]=block; blocks[#blocks+1]=block end
        block[#block+1]={name=name,place=place,percent=percent}
    end
    local own=p and p.class or NS.class()
    if rate and rate.place and rate.place<=R.TOP then
        -- "Resto Druid" is "Resto" below "Druid".
        local name,class=p.name,NS.UI.className(own)
        if #name>#class+1 and name:sub(-#class-1)==" "..class then name=name:sub(1,-#class-2) end
        want(own,name,rate.place,rate.percent)
    end
    for _,mine in ipairs({true,false}) do
        for _,row in ipairs(rows) do
            if (row.class==own)==mine and not (rate and row.class==p.class and row.spec.name==p.base) then
                want(row.class,row.spec.name,row.place,row.percent)
            end
        end
    end
    local list={}
    for _,block in ipairs(blocks) do
        if #list+2<=ROWS then
            list[#list+1]={class=block.class}
            for _,row in ipairs(block) do if #list<ROWS then list[#list+1]=row end end
        end
    end
    if #list==0 and not rate then return end
    local U,card=NS.UI,cards[tip] or createCard(tip)
    local C=U.colors
    card.mine:SetShown(rate~=nil)
    local sets
    if rate then
        local change,slot=R.compare(M.view(p,NS.equipped()),item)
        local delta=change and change.delta
        sets=change and U.setChange(change)
        if change and change.with then sets=(sets and sets.." · " or "").."With "..U.itemName(change.with) end
        card.score:SetText(NS.score(rate.score))
        if M.unvalued(item,p) and not p.adjustments[item.id] then
            card.delta:SetText("effect not counted"); card.delta:SetTextColor(unpack(C.muted))
        else
            card.delta:SetText(delta and string.format("%+.0f",delta) or slot and "equipped" or "")
            card.delta:SetTextColor(unpack((delta or 0)>0.05 and C.green or (delta or 0)<-0.05 and C.red or C.muted))
        end
    end
    card.sets:SetShown(sets~=nil); card.sets:SetText(sets or "")
    local top=(rate and 34 or 8)+(sets and 23 or 0)
    local y=top
    for i,row in ipairs(card.rows) do
        local entry=list[i]
        row:SetShown(entry~=nil)
        if entry then
            local head=entry.class~=nil
            if head and i>1 then y=y+4 end
            row:SetPoint("TOPLEFT",12,-y); row:SetPoint("TOPRIGHT",-12,-y); row:SetHeight(head and HEAD or ROW)
            y=y+(head and HEAD or ROW)
            row.icon:SetShown(head); row.place:SetShown(not head); row.line:SetShown(head)
            row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT",0,head and 2 or 0)
            row.name:ClearAllPoints(); row.name:SetPoint("LEFT",head and 22 or 0,head and 2 or 0)
            if entry.class then
                row.icon:SetTexture("Interface\\Icons\\ClassIcon_"..entry.class)
                row.name:SetText(U.className(entry.class)); row.name:SetTextColor(unpack(U.classColor(entry.class)))
                local c=U.classColor(entry.class); row.line:SetColorTexture(c[1],c[2],c[3],0.45)
            else
                local best=R.isBest(group,entry.place)
                local percent=math.floor(math.min(100,entry.percent))
                row.name:SetText(entry.name); row.name:SetTextColor(unpack(C.soft))
                row.place:SetText((best and "BiS" or "#"..entry.place)..(percent<100 and string.format(" |cff9a9aa5(%d%%)|r",percent) or ""))
                row.place:SetTextColor(unpack(best and C.sum or entry.place<=5 and C.white or C.muted))
            end
        end
    end
    card:SetHeight(#list==0 and top+6 or y+8)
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
-- Always for the talents that are active in the game, whatever the window shows.
local function wornTotal(equip)
    NS.profile()
    local p=M.active(NS.db,char,class)
    local shown,dual=M.class,M.dualWield
    M.class=p and p.class or class; M.dualWield=D.dualWield(M.class)
    local total=p and M.total(M.view(p,equip))
    M.class,M.dualWield=shown,dual
    return total,p
end
local function refreshCharacter()
    local p=ready and M.active(NS.db,char,class)
    -- The game numbers trinkets from zero, so this is the lower one.
    local anchor=_G.CharacterTrinket1Slot
    if not anchor then return end
    if not p then if sum then sum:Hide() end; return end
    if not sum then
        local U=NS.UI
        sum=CreateFrame("Frame",nil,anchor); NS.characterSum=sum
        sum:SetSize(80,20); sum:SetPoint("TOPRIGHT",anchor,"BOTTOMRIGHT",0,-16)
        sum:SetFrameLevel(anchor:GetFrameLevel()+5)
        sum.text=U.text(sum,17,U.colors.sum,nil,"RIGHT",true); sum.text:SetPoint("RIGHT")
        U.diamond(sum,16):SetPoint("RIGHT",sum.text,"LEFT",-4,0)
        sum:EnableMouse(true)
        sum:SetScript("OnEnter",function(self)
            local equip=NS.equipped()
            local total,active=wornTotal(equip)
            if not active then return end
            GameTooltip:SetOwner(self,"ANCHOR_LEFT")
            GameTooltip:AddLine(active.name)
            GameTooltip:AddDoubleLine("Items",NS.score(total.raw),1,1,1,1,0.5,0)
            GameTooltip:AddDoubleLine("Set bonuses",NS.score(total.bonus),1,1,1,1,0.5,0)
            local shown,dual=M.class,M.dualWield
            M.class=active.class; M.dualWield=D.dualWield(M.class)
            local _,reasons=M.excess(M.view(active,equip))
            M.class,M.dualWield=shown,dual
            for _,line in ipairs(reasons) do GameTooltip:AddLine(line,1,0.42,0.38,true) end
            if equip.missing>0 then GameTooltip:AddLine(equip.missing.." item(s) could not be read",1,0.25,0.2) end
            GameTooltip:Show()
        end)
        sum:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local equip=NS.equipped()
    sum.text:SetText(NS.score(wornTotal(equip).total)..(equip.missing>0 and "*" or ""))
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
    icon:SetTexture("Interface\\AddOns\\ForeverBiSPlanner\\Media\\Logo")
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

local function followTalents()
    if not ready then return end
    NS.trees,NS.points,NS.activeGroup=readTalents()
    if M.follow(NS.db,char,class,NS.trees,NS.activeGroup) then NS.viewed=nil end
end
NS.followTalents=followTalents
local pending=false
local function refreshSoon()
    if pending or not ready then return end
    pending=true
    C_Timer.After(0.3,function()
        pending=false; equipCache=nil
        followTalents()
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
        SlashCmdList.FOREVERBISPLANNER=function(text)
            if text~="talents" then NS.UI.open(); return end
            -- For bug reports: what the game says about the talents.
            local _,points,active=readTalents()
            for group=1,2 do
                local p=M.active(NS.db,char,class,group)
                print("ForeverBiSPlanner: talents "..group..(group==active and " (active)" or "")..", points "
                    ..(points[group] and table.concat(points[group],"/") or "unknown")..", profile "..tostring(p and p.name))
            end
        end
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,onItem)
        elseif GameTooltip then
            GameTooltip:HookScript("OnTooltipSetItem",function(t) onItem(t) end)
        end
        for _,name in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_LIST_UPDATED",
            "ACTIVE_TALENT_GROUP_CHANGED","PLAYER_SPECIALIZATION_CHANGED","CHARACTER_POINTS_CHANGED","GET_ITEM_INFO_RECEIVED","PLAYER_LEVEL_UP"}) do
            pcall(self.RegisterEvent,self,name)
        end
        if CharacterFrame then CharacterFrame:HookScript("OnShow",function() followTalents(); refreshCharacter() end) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        local _,token=UnitClass("player")
        class,char=token,UnitGUID("player")
        ready=class~=nil and char~=nil
        level=UnitLevel and UnitLevel("player")
        M.class=nil
        if ready then M.seed(NS.db,class) end
        createMinimapButton()
        refreshSoon()
        -- Rank items for every specialization in the background, a little at a time.
        if C_Timer.NewTicker and not NS.preparing then
            NS.preparing=C_Timer.NewTicker(0.1,function(ticker)
                if not (InCombatLockdown and InCombatLockdown()) and not R.prepare() then ticker:Cancel() end
            end)
        end
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        local open=NS.UI.frame and NS.UI.frame:IsShown()
        if open or (equipCache and equipCache.missing>0) then refreshSoon() end
    else
        if event=="PLAYER_LEVEL_UP" then level,M.class=arg,nil end
        refreshSoon()
        -- The points can arrive after the event.
        if event~="PLAYER_EQUIPMENT_CHANGED" then C_Timer.After(2,refreshSoon) end
    end
end)
