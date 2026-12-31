local _,NS=...
local M,I,D,R,B=NS.Core,NS.Items,NS.Data,NS.Rank,NS.Builds
-- One window: profile buttons, four tabs, a paper doll on the left and the tab's content on the right.
local U={slot="Head",tab="Gear",offset={gear=0,sets=0,bis=0},build="best"}
NS.UI=U
local WIDTH,BODY,DOLL,PANEL=1080,540,430,582
local LEFT={"Head","Neck","Shoulders","Back","Chest","Wrists"}
local RIGHT={"Hands","Waist","Legs","Feet","Ring 1","Ring 2","Trinket 1","Trinket 2"}
local BOTTOM={"Main hand","Off hand","Relic"}
local EMPTY={Head="Head",Neck="Neck",Shoulders="Shoulder",Back="Chest",Chest="Chest",Wrists="Wrists",Hands="Hands",
    Waist="Waist",Legs="Legs",Feet="Feet",["Ring 1"]="Finger",["Ring 2"]="Finger",["Trinket 1"]="Trinket",
    ["Trinket 2"]="Trinket",["Main hand"]="MainHand",["Off hand"]="SecondaryHand",Relic="Relic"}
local RELIC={DRUID=true,PALADIN=true,SHAMAN=true}
function U.slotName(slot) return slot=="Relic" and not RELIC[M.class] and "Ranged" or slot end
local slotName=U.slotName

-- Look --------------------------------------------------------------------

local function hex(s) return {tonumber(s:sub(1,2),16)/255,tonumber(s:sub(3,4),16)/255,tonumber(s:sub(5,6),16)/255} end
local C={
    window=hex"18171b",line=hex"37333c",doll=hex"211f25",slot=hex"2b2930",row=hex"232127",input=hex"121115",
    white=hex"f1ece3",soft=hex"cfc8bd",muted=hex"aaa39a",dim=hex"6f6974",
    glow=hex"5a4f6b",orange=hex"ff8a1f",score=hex"ffb25e",sum=hex"ff9a3d",ink=hex"1a1206",
    green=hex"6fdc6a",darkGreen=hex"1e3a1f",red=hex"ff6b5e"
}
-- Buttons and highlights take the class color of the active profile.
C.accent={C.orange[1],C.orange[2],C.orange[3]}
U.colors=C
local function mix(a,b,n) return {a[1]+(b[1]-a[1])*n,a[2]+(b[2]-a[2])*n,a[3]+(b[3]-a[3])*n} end
local function classColor(class)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and {c.r,c.g,c.b} or C.orange
end
local MEDIA="Interface\\AddOns\\ForeverBiSPlanner\\Media\\"
local MARGIN={Fill18=20,Line18=20,Fill12=13,Line12=13,Ring12=13,Fill4=5,Shadow=30}
local function tint(texture,color,alpha) texture:SetVertexColor(color[1],color[2],color[3],alpha or 1) end
-- A rounded texture from Media that keeps its corners at any size.
local function shape(f,name,color,layer,alpha)
    local t=f:CreateTexture(nil,layer or "BACKGROUND"); t:SetAllPoints(); t:SetTexture(MEDIA..name)
    if t.SetTextureSliceMargins then
        local m=MARGIN[name]; t:SetTextureSliceMargins(m,m,m,m); t:SetTextureSliceMode(0)
    end
    tint(t,color,alpha); return t
end
local function text(f,size,color,width,justify,bold)
    local t=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetFont(MEDIA..(bold and "Manrope-ExtraBold.ttf" or "Manrope-SemiBold.ttf"),size,"")
    t:SetShadowOffset(0,0)
    t:SetTextColor(unpack(color or C.white))
    if width then t:SetWidth(width) end
    t:SetJustifyH(justify or "LEFT"); return t
end
local function oneLine(t) t:SetWordWrap(false); return t end
local function diamond(f,size)
    local t=f:CreateTexture(nil,"OVERLAY"); t:SetTexture(MEDIA.."Points"); t:SetSize(size,size); return t
end
U.shape,U.text,U.tint,U.diamond,U.classColor=shape,text,tint,diamond,classColor

-- Widgets -----------------------------------------------------------------

-- Lighter at the top, darker at the bottom.
local function paint(b,color,ink)
    tint(b.bg,color)
    if b.bg.SetGradient and CreateColor then
        local bright=math.max(color[1],color[2],color[3])
        local low,high=mix(color,{0,0,0},0.14),mix(color,{1,1,1},0.02+0.1*bright)
        b.bg:SetGradient("VERTICAL",CreateColor(low[1],low[2],low[3],1),CreateColor(high[1],high[2],high[3],1))
    end
    b.label:SetTextColor(unpack(ink or C.white))
end
local function button(parent,w,h,label,onClick)
    local b=CreateFrame("Button",nil,parent); b:SetSize(w,h)
    b.bg=shape(b,"Fill12",C.slot)
    shape(b,"Fill12",{1,1,1},"HIGHLIGHT",0.06)
    b.edge=shape(b,"Line12",C.accent,"HIGHLIGHT",0.8)
    b.label=text(b,14,C.white,nil,"CENTER",true); b.label:SetPoint("CENTER"); b.label:SetText(label or "")
    b:SetScript("OnMouseDown",function(self) if self.press then self.label:SetPoint("CENTER",0,-1) end end)
    b:SetScript("OnMouseUp",function(self) if self.press then self.label:SetPoint("CENTER",0,0) end end)
    b.press=true
    paint(b,C.slot)
    b:SetScript("OnClick",onClick); return b
end
-- The chosen button is filled with its color, the others only carry a hint of it.
local function primary(b,on,color)
    local base=color or C.accent
    tint(b.edge,base,0.8)
    if on then paint(b,base,C.ink)
    else paint(b,color and mix(C.slot,color,0.13) or C.slot,color and mix(color,C.white,0.25)) end
end
local function edit(parent,w,h)
    local e=CreateFrame("EditBox",nil,parent); e:SetSize(w,h or 44); e:SetAutoFocus(false)
    e:SetFont(MEDIA.."Manrope-SemiBold.ttf",14,""); e:SetTextColor(unpack(C.white)); e:SetTextInsets(14,14,0,0)
    shape(e,"Fill12",C.input); e.line=shape(e,"Line12",C.line,"BORDER")
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusGained",function(self) tint(self.line,C.accent) end)
    e:SetScript("OnEditFocusLost",function(self) tint(self.line,C.line) end)
    return e
end
-- A number field that saves while typing.
local function number(parent,w,h,save)
    local e=edit(parent,w,h)
    e:SetJustifyH("RIGHT")
    e:SetScript("OnTextChanged",function(self,byUser)
        if not byUser then return end
        local raw=self:GetText():gsub(",","."):gsub("[%s%?]","")
        local n=raw=="" and 0 or tonumber(raw)
        if M.finite(n) then self:SetTextColor(unpack(C.white)); save(n,raw==""); R.clear(); U.refreshScores()
        else self:SetTextColor(unpack(C.red)) end
    end)
    -- Without a value of the user the field shows the calculated one in orange, or "?" if there is none.
    -- Clearing the field brings that back.
    function e:SetValue(n,auto)
        self.auto=auto and NS.score(auto) or "?"
        self:ClearFocus(); self:SetTextColor(unpack(n and C.white or C.score))
        self:SetText(n and string.format("%.10g",n) or self.auto); self:SetCursorPosition(0)
    end
    e:SetScript("OnEditFocusGained",function(self) tint(self.line,C.accent); self:HighlightText() end)
    e:SetScript("OnEditFocusLost",function(self)
        tint(self.line,C.line); self:HighlightText(0,0)
        if self.auto and self:GetText()=="" then self:SetTextColor(unpack(C.score)); self:SetText(self.auto) end
    end)
    return e
end
local function notice(t) U.notice:SetText(t or "") end
local function itemTooltip(owner,id)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:"..id)
    -- Why the item gets fewer points here.
    for _,line in ipairs(owner.reasons or {}) do GameTooltip:AddLine(line,1,0.42,0.38,true) end
    GameTooltip:Show()
end
-- A red minus for points over a cap, and the reasons for the tooltip of its owner.
local function showExcess(owner,label,p,plan,slot)
    local points,lines=0,nil
    if p then points,lines=M.excess(p,plan,slot) end
    owner.reasons=lines
    label:SetText(points>=0.5 and string.format("-%.0f",points) or "")
end
local function hint(owner,t)
    GameTooltip:SetOwner(owner,"ANCHOR_BOTTOM"); GameTooltip:AddLine(t,1,1,1); GameTooltip:Show()
end
local function hideTooltip() GameTooltip:Hide() end
local function qualityColor(id)
    local known=D.get(id)
    local q=known and known.quality or C_Item.GetItemQualityByID(id)
    if not q and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    local c=q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    return c and {c.r,c.g,c.b} or C.white
end
-- Lighter, so that purple and blue names stay readable on the dark window.
local function nameColor(id)
    local c=qualityColor(id)
    return c[1]*0.65+0.35,c[2]*0.65+0.35,c[3]*0.65+0.35
end
-- The client's own name, so other languages see their translation.
local function itemName(item) return C_Item.GetItemNameByID and C_Item.GetItemNameByID(item.id) or item.name end
U.itemName=itemName
-- A rounded item icon with a quality border.
local function icon(b,size)
    b.back=shape(b,"Fill12",C.slot,"BORDER")
    b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("TOPLEFT",1,-1); b.icon:SetPoint("BOTTOMRIGHT",-1,1)
    if b.CreateMaskTexture and b.icon.AddMaskTexture then
        local mask=b:CreateMaskTexture(); mask:SetTexture(MEDIA.."Icon","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon); b.icon:AddMaskTexture(mask)
    end
    b.ring=shape(b,"Ring12",C.line,"OVERLAY")
    b:SetSize(size,size)
    function b:SetItem(id,empty)
        self.item=id
        self.icon:SetTexture(id and C_Item.GetItemIconByID(id) or empty)
        if id then self.icon:SetTexCoord(0.07,0.93,0.07,0.93) else self.icon:SetTexCoord(0,1,0,1) end
        tint(self.ring,id and qualityColor(id) or C.line)
    end
    return b
end
-- Fixed rows that scroll with the mouse wheel.
local function list(parent,key,visible,height,create)
    local f=CreateFrame("Frame",nil,parent); f:SetSize(PANEL,visible*height); f.rows={}
    for i=1,visible do
        local row=create(f); row:SetPoint("TOPLEFT",0,-(i-1)*height); f.rows[i]=row
    end
    f.bar=shape(f,"Fill4",C.accent,"OVERLAY",0.8); f.bar:ClearAllPoints(); f.bar:SetWidth(4)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(_,delta) U.offset[key]=U.offset[key]-delta; f.draw() end)
    function f:SetData(data,update)
        f.draw=function()
            local most=math.max(0,#data-visible)
            U.offset[key]=math.max(0,math.min(U.offset[key],most))
            for i,row in ipairs(f.rows) do
                local entry=data[i+U.offset[key]]
                row:SetShown(entry~=nil)
                if entry then update(row,entry) end
            end
            f.bar:SetShown(most>0); tint(f.bar,C.accent,0.8)
            if most>0 then
                local full=visible*height-8
                local size=math.max(24,full*visible/#data)
                f.bar:SetHeight(size); f.bar:ClearAllPoints()
                f.bar:SetPoint("TOPLEFT",f,"TOPRIGHT",6,-(full-size)*U.offset[key]/most)
            end
        end
        f.draw()
    end
    return f
end

-- Paper doll --------------------------------------------------------------

local function buildDoll(parent)
    local d=CreateFrame("Frame",nil,parent); d:SetSize(DOLL,BODY)
    shape(d,"Fill18",C.doll)
    -- A soft light behind the character.
    local glow=d:CreateTexture(nil,"BORDER"); glow:SetTexture(MEDIA.."Glow"); tint(glow,C.glow,0.55)
    glow:SetPoint("TOPLEFT",20,-30); glow:SetPoint("BOTTOMRIGHT",-20,60)
    local ok,model=pcall(CreateFrame,"DressUpModel",nil,d)
    if not ok then ok,model=pcall(CreateFrame,"PlayerModel",nil,d) end
    if ok and model then
        model:SetPoint("TOPLEFT",72,-14); model:SetPoint("BOTTOMRIGHT",-72,72)
        model:SetScript("OnModelLoaded",function() U.dress() end)
        d.model=model
    end
    d.slots={}
    local function slot(name,x,y)
        local b=icon(CreateFrame("Button",nil,d),48); b:SetPoint("TOPLEFT",x,-y)
        b:SetFrameLevel(d:GetFrameLevel()+10)
        b.select=shape(b,"Ring12",C.accent,"BACKGROUND"); b.select:ClearAllPoints()
        b.select:SetPoint("TOPLEFT",-5,5); b.select:SetPoint("BOTTOMRIGHT",5,-5)
        b.score=text(b,12,C.score,nil,"RIGHT",true); b.score:SetFont(MEDIA.."Manrope-ExtraBold.ttf",12,"OUTLINE")
        b.score:SetPoint("BOTTOMRIGHT",-4,4)
        shape(b,"Fill12",{1,1,1},"HIGHLIGHT",0.12)
        -- How close the item is to the best one for the slot.
        b.track=CreateFrame("Frame",nil,b); b.track:SetSize(36,3); b.track:SetPoint("TOP",b,"BOTTOM",0,-2)
        local track=b.track:CreateTexture(nil,"BACKGROUND"); track:SetAllPoints(); track:SetColorTexture(unpack(C.line))
        b.fill=b.track:CreateTexture(nil,"ARTWORK"); b.fill:SetPoint("LEFT"); b.fill:SetHeight(3)
        b:SetScript("OnClick",function()
            U.tab="Gear"; U.slot=name; U.offset.gear=0; notice()
            if U.pages.Gear.search:GetText()~="" then U.pages.Gear.search:SetText("") end
            U.refresh()
        end)
        b:SetScript("OnEnter",function(self)
            if self.item then itemTooltip(self,self.item)
            else GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:AddLine(slotName(name)); GameTooltip:Show() end
        end)
        b:SetScript("OnLeave",hideTooltip)
        d.slots[name]=b
    end
    for i,name in ipairs(LEFT) do slot(name,18,18+(i-1)*56) end
    for i,name in ipairs(RIGHT) do slot(name,DOLL-66,18+(i-1)*56) end
    for i,name in ipairs(BOTTOM) do slot(name,DOLL/2-78+(i-1)*54,474) end
    -- The sum, under the lower trinket as in Character Info.
    local sum=CreateFrame("Frame",nil,d); sum:SetSize(110,40); sum:SetPoint("TOPRIGHT",-18,-474)
    sum:SetFrameLevel(d:GetFrameLevel()+11)
    d.sum=sum
    d.total=text(sum,22,C.sum,nil,"RIGHT",true); d.total:SetPoint("TOPRIGHT",0,-2)
    diamond(sum,20):SetPoint("RIGHT",d.total,"LEFT",-5,0)
    sum:EnableMouse(true)
    sum:SetScript("OnEnter",function(self) if self.reasons and self.reasons[1] then hint(self,table.concat(self.reasons,"\n")) end end)
    sum:SetScript("OnLeave",hideTooltip)
    d.change=text(sum,13,C.green,nil,"RIGHT",true); d.change:SetPoint("TOPRIGHT",0,-31)
    d.over=text(sum,13,C.red,nil,"RIGHT",true); d.over:SetPoint("TOPRIGHT",0,-31)
    return d
end
local function shareColor(n) return n>=0.9 and C.green or n>=0.6 and C.orange or C.red end
local function selectedSet()
    return U.setKey and (NS.sets[U.setKey] or NS.db.sets[U.setKey])
end
-- The pieces of a set by slot, preferring the variant made for the profile's role.
local function setPieces(set,p)
    if set.shown then
        local fallback={RANGED="MELEE",TANK="MELEE",MELEE="TANK",HEALER="CASTER",CASTER="HEALER"}
        local _,any=next(set.shown)
        local role=p.role or ""
        return set.shown[role] or set.shown.ANY or set.shown[fallback[role] or ""] or any
    end
    local out={}
    for id in pairs(set.members) do
        local group=I.slot(id)
        if group=="Ring" or group=="Trinket" then group=out[group.." 1"] and group.." 2" or group.." 1" end
        if group then out[group]=id end
    end
    return out
end
-- The outfit chosen on the BiS page while that page is open.
local function shownBuild(p) return U.tab=="BiS" and B.ready(p,U.build) and B.get(p,U.build) or nil end
-- Work out the outfits of the shown profile step by step, then show them.
local working=false
local function workOut()
    if working then return end
    working=true
    local function step()
        local p=U.frame:IsShown() and NS.profile()
        if not p or B.step(p) then
            working=false
            if p then U.refresh(true) end
        else C_Timer.After(0.01,step) end
    end
    C_Timer.After(0.01,step)
end
local function outfitsReady(p)
    for _,kind in ipairs(B.kinds) do if not B.ready(p,kind) then return false end end
    return true
end
-- The model wears what the character wears, the selected set or the chosen outfit.
function U.dress()
    local model,p=U.doll.model,NS.profile()
    if not model or not model.TryOn or not p then return end
    pcall(function()
        local set=U.tab=="Sets" and selectedSet()
        local build=shownBuild(p)
        if set or build then
            model:Undress()
            for _,id in pairs(build and build.plan or setPieces(set,p)) do model:TryOn("item:"..id) end
        end
    end)
end
local function refreshModel(p,key,plan)
    local build=shownBuild(p)
    plan=build and build.plan or plan
    local parts={U.tab=="Sets" and tostring(U.setKey) or build and "bis" or "gear",key or "",p.role or ""}
    if U.tab~="Sets" then for _,slot in ipairs(M.slots) do parts[#parts+1]=tostring(plan[slot[1]]) end end
    local state=table.concat(parts,":")
    if state==U.modelState or not U.doll.model then return end
    U.modelState=state
    pcall(U.doll.model.SetUnit,U.doll.model,"player",false,true)
    U.dress()
end
local function refreshDoll(p,q,scored)
    local build=scored and shownBuild(p)
    local set=U.tab=="Sets" and selectedSet()
    local pieces=set and setPieces(set,p)
    local worn={}
    if set then for _,id in pairs(q.plan) do if set.members[id] then
        local item=q.items[id]; if item then worn[item.slot]=id end
    end end end
    for _,entry in ipairs(M.slots) do
        local name=entry[1]
        local b=U.doll.slots[name]
        local id
        if U.tab=="Sets" then id=pieces and (worn[name] or pieces[name]) elseif build then id=build.plan[name] else id=q.plan[name] end
        b:SetItem(id,"Interface\\PaperDoll\\UI-PaperDoll-Slot-"..EMPTY[name])
        if U.tab=="Sets" and worn[name] or build and id and U.wears(q,id) then tint(b.ring,C.green) end
        b.select:SetShown(U.tab=="Gear" and scored and U.slot==name); tint(b.select,C.accent)
        b:SetAlpha(U.tab=="Sets" and not id and 0.3 or 1)
        local item=id and scored and (build and build.items[id] or q.items[id])
        local score=item and M.rankScore(item,p,name)
        b.score:SetText(score and NS.score(score) or "")
        local rate=item and U.tab~="Sets" and not build and R.rate(p,item,name)
        -- Not while weights are typed: working out the outfits takes a moment.
        local share=rate and (U.tab=="Gear" and B.wants(p,id) and 1 or rate.best and math.min(1,rate.percent/100))
        b.track:SetShown(share~=nil and share~=false)
        if share then
            b.fill:SetWidth(math.max(1,36*share))
            b.fill:SetColorTexture(unpack(shareColor(share)))
        end
    end
end

-- Pages -------------------------------------------------------------------

-- Number, icon, name and a second line, used by the item in the slot and by every row of the list.
local function itemRow(row,nameWidth)
    row.place=text(row,15,C.soft,34,"CENTER",true); row.place:SetPoint("LEFT",3,0)
    row.square=icon(CreateFrame("Frame",nil,row),44); row.square:SetPoint("LEFT",44,0)
    row.name=oneLine(text(row,15,nil,nameWidth,"LEFT",true)); row.name:SetPoint("TOPLEFT",row.square,"TOPRIGHT",14,-2)
    row.sub=oneLine(text(row,12,C.muted,nameWidth)); row.sub:SetPoint("TOPLEFT",row.name,"BOTTOMLEFT",0,-5)
    row:SetScript("OnEnter",function(self) if self.square.item then itemTooltip(self,self.square.item) end end)
    row:SetScript("OnLeave",hideTooltip)
end
local function buildGear(panel)
    local g=CreateFrame("Frame",nil,panel); g:SetAllPoints()
    g.title=text(g,24,nil,nil,"LEFT",true); g.title:SetPoint("TOPLEFT",0,0)
    local card=CreateFrame("Button",nil,g); card:SetSize(PANEL,110); card:SetPoint("TOPLEFT",0,-40)
    shape(card,"Line12",C.line)
    itemRow(card,330)
    card.place:SetPoint("LEFT",3,14); card.square:SetPoint("LEFT",44,14)
    card.name:SetPoint("TOPLEFT",card.square,"TOPRIGHT",14,8)
    -- How far the item is behind the best one for the slot.
    card.gap=CreateFrame("Frame",nil,card); card.gap:SetSize(PANEL-28,24); card.gap:SetPoint("BOTTOMLEFT",14,10)
    card.best=oneLine(text(card.gap,12,C.muted,440)); card.best:SetPoint("TOPLEFT")
    card.share=text(card.gap,12,C.white,nil,"RIGHT",true); card.share:SetPoint("TOPRIGHT")
    local track=CreateFrame("Frame",nil,card.gap); track:SetSize(PANEL-28,5); track:SetPoint("BOTTOMLEFT")
    shape(track,"Fill4",C.line)
    card.fill=CreateFrame("Frame",nil,track); card.fill:SetHeight(5); card.fill:SetPoint("LEFT")
    card.fill.bar=shape(card.fill,"Fill4",C.accent)
    card.parts=oneLine(text(card,12,C.soft,430)); card.parts:SetPoint("TOPLEFT",card.sub,"BOTTOMLEFT",0,-5)
    card.score=text(card,22,C.score,nil,"RIGHT",true); card.score:SetPoint("TOPRIGHT",-16,-12)
    card.over=text(card,13,C.red,nil,"RIGHT",true); card.over:SetPoint("TOPRIGHT",card.score,"BOTTOMRIGHT",0,-2)
    card.empty=text(card,14,C.muted); card.empty:SetPoint("CENTER")
    card.points=number(card,64,30,function(n,cleared)
        if card.item then NS.profile().adjustments[card.item]=not cleared and n or nil end
    end)
    card.points:SetTextInsets(8,10,0,0); card.points:SetPoint("BOTTOMRIGHT",-12,38)
    card.pointsLabel=text(card,12,C.muted,nil,"RIGHT"); card.pointsLabel:SetPoint("RIGHT",card.points,"LEFT",-8,0)
    card.pointsLabel:SetText("Effect points")
    g.card=card
    g.head=text(g,15,C.soft,nil,"LEFT",true); g.head:SetPoint("TOPLEFT",0,-166)
    g.empty=text(g,14,C.muted,PANEL); g.empty:SetPoint("TOPLEFT",0,-196)
    g.list=list(g,"gear",4,75,function(parent)
        local row=button(parent,PANEL,69)
        paint(row,C.row); row.press=nil; row.edge:Hide() -- nothing to click
        itemRow(row,390)
        row.name:SetPoint("TOPLEFT",row.square,"TOPRIGHT",14,5)
        row.stats=oneLine(text(row,12,C.soft,430)); row.stats:SetPoint("TOPLEFT",row.name,"BOTTOMLEFT",0,-3)
        row.sub:SetPoint("TOPLEFT",row.stats,"BOTTOMLEFT",0,-3); row.sub:SetWidth(430)
        row.delta=text(row,17,C.green,80,"RIGHT",true); row.delta:SetPoint("TOPRIGHT",-14,-12)
        row.score=text(row,12,C.score,nil,"RIGHT",true); row.score:SetPoint("BOTTOMRIGHT",-14,13)
        row.over=text(row,12,C.red,nil,"RIGHT",true); row.over:SetPoint("RIGHT",row.score,"LEFT",-6,0)
        return row
    end)
    g.list:SetPoint("TOPLEFT",0,-191)
    g.search=edit(g,PANEL); g.search:SetPoint("BOTTOMLEFT")
    g.hint=text(g.search,14,C.dim); g.hint:SetPoint("LEFT",16,0); g.hint:SetText("Find any item")
    g.search:SetScript("OnTextChanged",function(self,byUser)
        g.hint:SetShown(self:GetText()=="")
        if byUser then U.offset.gear=0; notice(); U.refreshScores() end
    end)
    g.search:SetScript("OnEscapePressed",function(self) self:SetText(""); self:ClearFocus(); U.refreshScores() end)
    return g
end
local function inBags()
    local found={}
    for bag=0,4 do
        for i=1,C_Container and C_Container.GetContainerNumSlots(bag) or 0 do
            local id=I.id(C_Container.GetContainerItemLink(bag,i))
            if id then found[id]=true end
        end
    end
    return found
end
local function pretty(source) return (source:gsub(" %- "," · ")) end
local function statLine(p,item,slot)
    local parts={}
    for i,part in ipairs(R.parts(p,item,slot)) do parts[i]=part[1] end
    return table.concat(parts," · ")
end
local function drawCard(p,q,full)
    local g=U.pages.Gear
    local card,id=g.card,q.plan[U.slot]
    local item=id and q.items[id]
    local rate=item and R.rate(p,item,U.slot)
    card.square:SetShown(item~=nil); card.empty:SetText(item and "" or "Nothing equipped")
    for _,key in ipairs({"place","name","sub","parts","score"}) do card[key]:SetShown(item~=nil) end
    if full then card.item=id end
    -- Effects that cannot be turned into stats need the user's own value.
    local ask=item and (M.unvalued(item,p) or p.adjustments[id] or M.group(U.slot)=="Trinket") and true or false
    card.points:SetShown(ask); card.pointsLabel:SetShown(ask)
    if full and ask then card.points:SetValue(p.adjustments[id],not M.unvalued(item,p) and M.calculated(item,p) or nil) end
    card.parts:SetWidth(ask and 285 or 430)
    card.gap:SetShown(rate~=nil)
    showExcess(card,card.over,item and p.weights and q,q.plan,U.slot)
    if not item then card.square.item=nil; return end
    if rate then
        -- With set bonuses the best item for you can be one that is not the best by itself.
        local wanted=B.wants(p,id)
        local percent=wanted and 100 or math.min(100,rate.percent)
        card.best:SetText(wanted and "Part of your BiS" or rate.best and rate.best.item.id~=id and "Best: "..itemName(rate.best.item)..(rate.best.off and " + "..itemName(rate.best.off) or "").."  "..NS.score(rate.best.score) or "Best in slot")
        card.share:SetText(string.format("%d%%",math.floor(percent))); card.share:SetTextColor(unpack(shareColor(percent/100)))
        card.fill:SetWidth(math.max(5,(PANEL-28)*percent/100)); tint(card.fill.bar,shareColor(percent/100))
    end
    card.square:SetItem(id)
    card.place:SetText(rate and rate.place or ""); card.name:SetText(itemName(item)); card.name:SetTextColor(nameColor(id))
    card.sub:SetText("Equipped"..(item.note and " · Not counted: "..item.note or "")..(item.source and " · "..pretty(item.source) or ""))
    card.score:SetText(rate and NS.score(rate.score) or "?")
    local note=M.unvalued(item,p) and not p.adjustments[id] and "|cffffb25eIts effect needs your points|r · " or ""
    card.parts:SetText(note..(rate and statLine(p,item,U.slot) or ""))
end
-- "Breaks 4-, 5-set -26" for an item that changes which set bonuses are active, or nil.
function U.setChange(e)
    local function say(change,verb,sign,color)
        if not change then return end
        local out=color..verb.." "..table.concat(change,", ").."-set"
        if change.points>0.05 then out=out..string.format(" %s%.0f",sign,change.points) end
        return out.."|r"..(change.open and " |cffffb25e(bonus has no points)|r" or "")
    end
    local lost=say(e.lost,"Breaks","-","|cffff6b5e")
    local gained=say(e.gained,"Completes","+","|cff6fdc6a")
    return lost and gained and lost.." · "..gained or lost or gained
end
local function searchRows(p,query)
    local rows,exact={},I.id(query)
    if exact then
        local item,err=I.read(query)
        if item then rows[1]={item=item,at=1} else notice(err) end
    elseif #query>=2 then rows=D.search(query) end
    for _,row in ipairs(rows) do
        row.score=M.rankScore(row.item,p) or 0
    end
    table.sort(rows,function(a,b)
        if (a.at==1)~=(b.at==1) then return a.at==1 end
        if a.score~=b.score then return a.score>b.score end
        return a.item.id<b.item.id
    end)
    return rows
end
local function drawGear(p,q,full)
    local g=U.pages.Gear
    g.title:SetText(slotName(U.slot))
    drawCard(p,q,full)
    if full then U.bags=inBags() end
    local query=g.search:GetText():match("^%s*(.-)%s*$")
    local searching=query~=""
    local rows=searching and searchRows(p,query) or R.upgrades(p,q,U.slot)
    local better=searching or not rows[1] or not rows[1].why and rows[1].delta>0.05
    g.head:SetText(searching and "Search results" or better and "Better for you" or "Higher score, but no gain for you")
    g.empty:SetShown(#rows==0)
    local main=q.plan["Main hand"] and q.items[q.plan["Main hand"]]
    if searching then g.empty:SetText("No item with this name for your class.")
    elseif U.slot=="Off hand" and main and main.twoHand then g.empty:SetText("No weapon and off hand together beat your two-handed weapon.")
    else g.empty:SetText("Nothing scores higher with your weights.") end
    g.list:SetData(rows,function(row,e)
        local item=e.item
        if searching and not e.slot then
            -- Where it is worn already, or where it helps most.
            e.slot=select(2,R.compare(q,item))
            for _,s in ipairs(M.slots) do if not e.slot and M.fits(item,s[1]) then e.slot=s[1] end end
        end
        local slot=e.slot or U.slot
        if not e.delta then
            local result=R.evaluate(q,slot,item)
            e.delta,e.lost,e.gained,e.with,e.why=result.delta,result.lost,result.gained,result.with,result.result.invalid[1]
            local suits,reason=M.suits(p,item,slot)
            if not suits then e.why,e.unsuited=reason,true; e.delta=0 end
        end
        local rate=R.rate(p,item,slot)
        row.square:SetItem(item.id); row.place:SetText(rate and rate.place or "")
        row.name:SetText(itemName(item)); row.name:SetTextColor(nameColor(item.id))
        local sub={}
        if searching then sub[1]=slotName(M.group(slot)) end
        sub[#sub+1]=U.setChange(e)
        if e.with then sub[#sub+1]="With "..itemName(e.with) end
        if e.unsuited then sub[#sub+1]=e.why end
        if item.note then sub[#sub+1]="Not counted: "..item.note end
        if not searching and e.why then sub[#sub+1]="Already equipped" end
        if M.unvalued(item,p) and not p.adjustments[item.id] then sub[#sub+1]="|cffffb25eEffect not counted|r" end
        if U.bags and U.bags[item.id] then sub[#sub+1]="|cff6fdc6aIn your bags|r"
        elseif item.source then sub[#sub+1]=pretty(item.source) end
        row.sub:SetText(table.concat(sub," · ")); row.stats:SetText(statLine(p,item,slot))
        local d=e.delta
        row.delta:SetText((q.plan[slot]==item.id or e.why) and "" or string.format("%+.0f",d))
        row.delta:SetTextColor(unpack(d>0.05 and C.green or d<-0.05 and C.red or C.muted))
        row.score:SetText(NS.score(e.score))
        local worn=q.plan[slot]==item.id
        showExcess(row,row.over,not e.why and q,not e.why and (worn and q.plan or R.evaluate(q,slot,item).plan),slot)
    end)
end

local function buildWeights(panel)
    local w=CreateFrame("Frame",nil,panel); w:SetAllPoints(); w.classes={}
    w.name=edit(w,285,42); w.name:SetPoint("TOPLEFT"); w.name:SetMaxLetters(24)
    w.name:SetScript("OnTextChanged",function(self,byUser)
        local name=self:GetText():match("^%s*(.-)%s*$")
        if byUser and name~="" then NS.profile().name=name; U.drawProfiles() end
    end)
    function w.name:SetValue(t) self:ClearFocus(); self:SetText(t); self:SetCursorPosition(0) end
    w.note=text(w,12,C.muted,285); w.note:SetPoint("LEFT",w.name,"RIGHT",14,0)
    return w
end
-- One group of fields per class: a profile can be made for any class.
local function weightFields(w)
    local group=w.classes[M.class]
    if group then return group end
    group=CreateFrame("Frame",nil,w); group:SetAllPoints(); group.fields={}
    for i,stat in ipairs(NS.usefulStats(M.class)) do
        local row=CreateFrame("Frame",nil,group); row:SetSize(285,38)
        row:SetPoint("TOPLEFT",math.floor((i-1)/11)*297,-56-((i-1)%11)*44)
        shape(row,"Fill12",C.row)
        local l=text(row,14); l:SetPoint("LEFT",14,0); l:SetText(stat[2])
        local e=number(row,80,30,function(n) NS.profile().weights[stat[1]]=n end); e:SetPoint("RIGHT",-4,0)
        group.fields[stat[1]]=e
    end
    w.classes[M.class]=group
    return group
end
local function drawWeights(p)
    local w=U.pages.Weights
    local group=weightFields(w)
    for _,other in pairs(w.classes) do other:SetShown(other==group) end
    w.name:SetValue(p.name)
    w.note:SetText(p.source and "Starting numbers from "..p.source..". Change any of them." or "Set what each stat is worth to you.")
    for key,e in pairs(group.fields) do e:SetValue(p.weights[key] or 0) end
    w.fields=group.fields
end

local function buildSets(panel)
    local s=CreateFrame("Frame",nil,panel); s:SetAllPoints(); s.bonuses={}
    s.list=list(s,"sets",5,43,function(parent)
        local row=button(parent,PANEL,38)
        row.line=shape(row,"Line12",C.accent,"BORDER"); row.press=nil
        row.tier=text(row,12,C.muted,nil,"LEFT",true); row.tier:SetPoint("LEFT",14,0)
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT",60,0)
        row.count=text(row,13,C.muted,nil,"RIGHT",true); row.count:SetPoint("RIGHT",-14,0)
        return row
    end)
    s.list:SetPoint("TOPLEFT",0,0)
    s.title=text(s,18,nil,nil,"LEFT",true); s.title:SetPoint("TOPLEFT",0,-270)
    s.head=text(s,12,C.muted,nil,"RIGHT"); s.head:SetPoint("TOPRIGHT",0,-276); s.head:SetText("Points")
    for i=1,6 do
        local row=CreateFrame("Frame",nil,s); row:SetSize(PANEL,42)
        local badge=CreateFrame("Frame",nil,row); badge:SetSize(26,26); badge:SetPoint("LEFT")
        row.badge=shape(badge,"Fill12",C.slot)
        row.need=text(badge,13,nil,nil,"CENTER",true); row.need:SetPoint("CENTER")
        row.label=text(row,13,nil,450); row.label:SetPoint("LEFT",38,0)
        row.points=number(row,68,36,function(n,cleared)
            local p=NS.profile()
            p.setPoints[U.setKey]=p.setPoints[U.setKey] or {}
            p.setPoints[U.setKey][row.threshold]=not cleared and n or nil
        end)
        row.points:SetPoint("RIGHT")
        s.bonuses[i]=row
    end
    return s
end
local function drawSets(p,total,full)
    local s=U.pages.Sets
    local keys={}
    -- Only sets made for the profile's role, plus any whose bonus is already part of the total.
    -- Sets that were learned from tooltips can be anyone's, so they are listed while a piece is worn.
    M.eachSet(function(key,set)
        local worn=total.counts[key] or 0
        if set.shown and M.setSuits(p,set) or worn>=(set.shown and 2 or 1) then keys[#keys+1]=key end
    end)
    local function get(key) return NS.sets[key] or NS.db.sets[key] end
    table.sort(keys,function(a,b)
        local x,y=get(a).order or math.huge,get(b).order or math.huge
        if x~=y then return x<y end
        return a<b
    end)
    local known=false
    for _,key in ipairs(keys) do if key==U.setKey then known=true end end
    if not known then U.setKey=keys[1] end
    s.list:SetData(keys,function(row,key)
        local set,on=get(key),key==U.setKey
        row.tier:SetText(set.tier or ""); row.label:SetText(key)
        local worn,size=total.counts[key] or 0,0
        for _ in pairs(setPieces(set,p)) do size=size+1 end
        row.count:SetText(worn.." / "..size); row.count:SetTextColor(unpack(worn>0 and C.green or C.muted))
        paint(row,on and mix(C.row,C.accent,0.16) or C.row); row.line:SetShown(on); tint(row.line,C.accent)
        row:SetScript("OnClick",function() U.setKey=key; U.refresh() end)
    end)
    local set=selectedSet()
    -- The bonuses follow right under the list.
    local top=math.min(5,#keys)*43+12
    s.title:SetPoint("TOPLEFT",0,-top); s.head:SetPoint("TOPRIGHT",0,-top-6)
    s.title:SetText(U.setKey or ""); s.head:SetShown(set~=nil)
    local thresholds={}
    for n in pairs(set and set.bonuses or {}) do thresholds[#thresholds+1]=n end
    table.sort(thresholds)
    local y=top+34
    for i,row in ipairs(s.bonuses) do
        local n=thresholds[i]
        row:SetShown(n~=nil)
        if n then
            local rule=set.bonuses[n]
            local on=(total.counts[U.setKey] or 0)>=n
            row.threshold=n
            row.need:SetText(n); row.need:SetTextColor(unpack(on and C.green or C.muted)); tint(row.badge,on and C.darkGreen or C.slot)
            row.label:SetText(rule.label or ""); row.label:SetTextColor(unpack(on and C.white or C.soft))
            local open=M.needsPoints(p,U.setKey,n,rule)
            if full then row.points:SetValue(p.setPoints[U.setKey] and p.setPoints[U.setKey][n],not open and M.bonusScore(p,rule) or nil) end
            local h=math.max(42,(row.label:GetStringHeight() or 16)+8)
            row:SetHeight(h); row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-y); y=y+h+4
        end
    end
end

-- Three outfits to aim for. The first one is the 100% for the others and for the gear you wear.
function U.wears(q,id)
    for _,worn in pairs(q.plan) do if worn==id then return true end end
    return false
end
local BUILD={best="Your BiS",tier="With T1 set",raw="Raw stats"}
local function buildBis(panel)
    local s=CreateFrame("Frame",nil,panel); s:SetAllPoints(); s.cards={}
    for i,kind in ipairs(B.kinds) do
        local b=button(s,187,76,"",function() U.build=kind; U.offset.bis=0; notice(); U.refresh() end)
        b:SetPoint("TOPLEFT",(i-1)*197.5,0); b.press=nil
        b.line=shape(b,"Line12",C.accent,"BORDER")
        b.label:ClearAllPoints(); b.label:SetPoint("TOPLEFT",16,-14); b.label:SetText(BUILD[kind])
        b.score=text(b,20,C.score,nil,"LEFT",true); b.score:SetPoint("BOTTOMLEFT",16,12)
        b.share=text(b,14,C.white,nil,"RIGHT",true); b.share:SetPoint("BOTTOMRIGHT",-16,14)
        s.cards[kind]=b
    end
    s.wait=text(s,14,C.muted,PANEL,"CENTER"); s.wait:SetPoint("TOP",0,-220); s.wait:SetText("Comparing outfits…")
    s.about=text(s,12,C.muted,PANEL); s.about:SetPoint("TOPLEFT",0,-88)
    s.yours=text(s,13,C.soft,nil,"LEFT",true); s.yours:SetPoint("TOPLEFT",0,-126)
    s.share=text(s,13,C.white,nil,"RIGHT",true); s.share:SetPoint("TOPRIGHT",0,-126)
    s.track=CreateFrame("Frame",nil,s); s.track:SetSize(PANEL,5); s.track:SetPoint("TOPLEFT",0,-148); shape(s.track,"Fill4",C.line)
    s.fill=CreateFrame("Frame",nil,s.track); s.fill:SetHeight(5); s.fill:SetPoint("LEFT"); s.fill.bar=shape(s.fill,"Fill4",C.accent)
    s.list=list(s,"bis",7,53,function(parent)
        local row=button(parent,PANEL,48)
        paint(row,C.row); row.press=nil
        itemRow(row,370)
        row.place:Hide(); row.square:SetSize(38,38); row.square:SetPoint("LEFT",6,0)
        row.name:SetPoint("TOPLEFT",row.square,"TOPRIGHT",12,-1)
        row.score=text(row,15,C.score,nil,"RIGHT",true); row.score:SetPoint("TOPRIGHT",-14,-8)
        row.state=text(row,12,C.muted,nil,"RIGHT"); row.state:SetPoint("BOTTOMRIGHT",-14,8)
        return row
    end)
    s.list:SetPoint("TOPLEFT",0,-168)
    return s
end
local function drawBis(p,q,total)
    local s=U.pages.BiS
    local ready=outfitsReady(p)
    s.wait:SetShown(not ready)
    for _,part in ipairs({s.about,s.yours,s.share,s.track,s.list}) do part:SetShown(ready) end
    for _,b in pairs(s.cards) do b:SetShown(ready) end
    if not ready then return end
    if not B.get(p,U.build) then U.build="best" end
    for kind,b in pairs(s.cards) do
        local build=B.get(p,kind)
        local on=kind==U.build
        b:SetAlpha(build and 1 or 0.4)
        paint(b,on and mix(C.row,C.accent,0.16) or C.row); b.line:SetShown(on); tint(b.line,C.accent)
        b.score:SetText(build and NS.score(build.total) or "–")
        b.share:SetText(build and string.format("%d%%",math.floor(build.percent+0.001)) or "")
    end
    local build=B.get(p,U.build)
    local about={}
    if U.build=="raw" then about[1]="The best item for every slot by its own stats. Sets are not looked at."
    else
        about[1]=U.build=="best" and "The highest total you can reach, set bonuses included." or build.need.." pieces of "..build.set.." and the best items around it."
        table.sort(build.active,function(a,b) return a.set==b.set and a.threshold<b.threshold or a.set<b.set end)
        local sum=build.bonus>0.5 and string.format("Set bonuses: |cffffb25e+%.0f|r.",build.bonus) or nil
        about[2]=sum
        local open={}
        for _,a in ipairs(build.active) do if a.open and a.set==build.set then open[#open+1]=a.threshold end end
        if open[1] then about[#about+1]="|cffffb25eIts "..table.concat(open," and ").."-piece bonus has no points yet, see Sets.|r" end
    end
    for _,stat in ipairs({"hit","expertise"}) do
        local cap=M.cap(p,stat)
        if cap and (p.weights[stat] or 0)>0 and build.have[stat]>0 then
            about[#about+1]=string.format("%s %.1f%% (cap %g%%).",stat=="hit" and "Hit" or "Expertise",build.have[stat],cap)
        end
    end
    s.about:SetText(table.concat(about," "))
    local rows,have={},0
    for _,entry in ipairs(M.slots) do
        local id=build.plan[entry[1]]
        if id then
            local worn=U.wears(q,id)
            rows[#rows+1]={slot=entry[1],item=build.items[id],worn=worn}; if worn then have=have+1 end
        end
    end
    local share=build.total>0 and math.max(0,math.min(1,total.total/build.total)) or 0
    s.yours:SetText(string.format("You: %s |cffaaa39a· %d of %d items|r",NS.score(total.total),have,#rows))
    s.share:SetText(string.format("%d%%",math.floor(share*100+0.001))); s.share:SetTextColor(unpack(shareColor(share)))
    s.fill:SetWidth(math.max(5,PANEL*share)); tint(s.fill.bar,shareColor(share))
    s.list:SetData(rows,function(row,e)
        local item=e.item
        row.square:SetItem(item.id); row.name:SetText(itemName(item)); row.name:SetTextColor(nameColor(item.id))
        local set
        M.eachSet(function(key,other) if other.members[item.id] then set=key end end)
        local source=U.bags and U.bags[item.id] and "|cff6fdc6aIn your bags|r" or item.source and pretty(item.source)
        row.sub:SetText(slotName(e.slot)..(set and " · "..set or "")..(source and " · "..source or ""))
        row.score:SetText(NS.score(M.rankScore(item,p,e.slot)))
        row.state:SetText(e.worn and "Equipped" or ""); row.state:SetTextColor(unpack(C.green))
        row:SetScript("OnClick",function()
            U.tab="Gear"; U.slot=e.slot; U.offset.gear=0; hideTooltip(); notice()
            U.pages.Gear.search:SetText(""); U.refresh()
        end)
    end)
end

-- Profiles ----------------------------------------------------------------

local CLASSES={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
function U.className(class)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class:sub(1,1)..class:sub(2):lower()
end
local className=U.className
local function closePrompt() U.prompt:Hide(); U.prompt.key=nil end
-- Fill the grid of the prompt with {label=,color=,on=,pick=} choices, three in a row.
local function choices(d,rows)
    for i=1,math.max(#rows,#d.grid) do
        local b,row=d.grid[i],rows[i]
        if not b then
            b=button(d,133,48); b:SetPoint("TOPLEFT",22+((i-1)%3)*141,-88-math.floor((i-1)/3)*56); d.grid[i]=b
        end
        b:SetShown(row~=nil)
        if row then
            b.label:SetText(row.label); primary(b,row.on,row.color)
            b:SetScript("OnClick",row.pick)
        end
    end
    d:SetHeight(88+math.ceil(#rows/3)*56+72)
end
local function promptMode(d,step,title,about)
    primary(d.save,true); d.step=step; d.title:SetText(title); d.about:SetText(about or "")
    d.input:SetShown(step=="edit"); d.delete:SetShown(step=="edit"); d.save:SetShown(step=="edit"); d.back:SetShown(step=="spec")
end
-- "+" asks for a class, then a specialization, and opens the weights that came with it.
local askClass
local function askSpec(class)
    local d=U.prompt
    promptMode(d,"spec",className(class),"Choose a specialization")
    local rows={}
    local function add(spec,on)
        rows[#rows+1]={label=spec and spec.name or "Empty",color=spec and classColor(class),on=on,pick=function()
            NS.viewed=select(2,M.create(NS.db,NS.char(),spec,spec and spec.name or className(class),class))
            closePrompt(); U.tab="Weights"; notice(); U.refresh()
        end}
    end
    for i,spec in ipairs(NS.specs[class]) do add(spec,class==NS.class() and i==(NS.trees or {})[NS.activeGroup or 1]) end
    add(nil,false)
    choices(d,rows)
end
function askClass()
    promptMode(U.prompt,"class","New profile","Choose a class")
    local rows={}
    for i,class in ipairs(CLASSES) do
        rows[i]={label=className(class),color=classColor(class),on=class==NS.class(),pick=function() askSpec(class) end}
    end
    choices(U.prompt,rows)
    U.prompt:Show()
end
-- Secondary talents are left out until the character has them.
local function dualTalents()
    if NS.activeGroup==2 or (NS.points or {})[2] then return true end
    local ok,n=pcall(function() return GetNumSpecGroups() end)
    return ok and type(n)=="number" and n>1
end
-- Asks which profile scores the gear with the primary or secondary talents. With first set, it is the
-- introduction: the question for the secondary talents follows.
local function askTalents(group,first)
    local d=U.prompt
    local points=(NS.points or {})[group]
    promptMode(d,"talents",(group==1 and "Primary" or "Secondary").." talents"..(points and "  "..table.concat(points," / ") or ""),
        "Which profile scores your gear with these talents?")
    local _,current,picked=M.active(NS.db,NS.char(),NS.class(),group)
    local rows={}
    local function add(label,color,key)
        rows[#rows+1]={label=label,color=color,on=picked and key==current or not picked and not key,pick=function()
            M.assign(NS.db,NS.char(),NS.class(),group,key)
            closePrompt(); NS.viewed=nil; notice()
            if group~=(NS.activeGroup or 1) then NS.viewed=select(2,M.active(NS.db,NS.char(),NS.class(),group)) end
            U.refresh()
            if first and group==1 and dualTalents() then askTalents(2,true) end
        end}
    end
    add("By talents",C.accent)
    for _,key in ipairs(M.visible(NS.db,NS.class(),NS.char())) do
        local p=NS.db.profiles[key]
        add(p.name,classColor(p.class),key)
    end
    choices(d,rows); d:Show()
end
U.askTalents=askTalents
local function editProfile(key)
    local d=U.prompt
    promptMode(d,"edit","Edit profile")
    choices(d,{}); d:SetHeight(174)
    d.key=key; d.sure=false; d.delete.label:SetText("Delete")
    d.delete:SetShown(M.canRemove(NS.db,key,NS.class()))
    d.input:SetText(NS.db.profiles[key].name)
    d:Show(); d.input:SetFocus()
end
local function buildPrompt(f)
    local shade=CreateFrame("Frame",nil,f); shade:SetAllPoints(); shade:SetFrameLevel(f:GetFrameLevel()+100); shade:EnableMouse(true)
    shape(shade,"Fill18",{0,0,0},nil,0.6)
    local d=CreateFrame("Frame",nil,shade); d:SetWidth(460); d:SetPoint("TOP",0,-120); d:EnableMouse(true); d.grid={}
    shape(d,"Fill18",C.window); shape(d,"Line18",C.line,"BORDER")
    -- The shade shows and hides together with the prompt.
    local show,hide=d.Show,d.Hide
    function d:Show() shade:Show(); show(self) end
    function d:Hide() hide(self); shade:Hide() end
    d.title=text(d,18,nil,nil,"LEFT",true); d.title:SetPoint("TOPLEFT",22,-20)
    d.about=text(d,13,C.muted); d.about:SetPoint("TOPLEFT",22,-52)
    d.input=edit(d,416); d.input:SetPoint("TOPLEFT",22,-54); d.input:SetMaxLetters(24)
    local function save()
        local name=d.input:GetText():match("^%s*(.-)%s*$")
        if name=="" then d.input:SetFocus(); return end
        NS.db.profiles[d.key].name=name
        closePrompt(); U.refresh()
    end
    d.input:SetScript("OnEnterPressed",save)
    d.input:SetScript("OnEscapePressed",closePrompt)
    d.cancel=button(d,100,40,"Cancel",closePrompt); d.cancel:SetPoint("BOTTOMRIGHT",-22,20)
    d.save=button(d,100,40,"Save",save); d.save:SetPoint("RIGHT",d.cancel,"LEFT",-8,0)
    d.back=button(d,100,40,"Back",function() askClass() end); d.back:SetPoint("BOTTOMLEFT",22,20)
    d.delete=button(d,130,40,"Delete",function(self)
        if not d.sure then d.sure=true; self.label:SetText("Really delete?"); return end
        M.remove(NS.db,d.key); closePrompt(); U.refresh()
    end)
    d.delete:SetPoint("BOTTOMLEFT",22,20); primary(d.delete,false,C.red)
    d:Hide(); return d
end
local function drawTalents()
    local dual,x=dualTalents(),22
    for group=2,1,-1 do
        local b=U.talents[group]
        local p=M.active(NS.db,NS.char(),NS.class(),group)
        b:SetShown(p~=nil and (group==1 or dual))
        if p and b:IsShown() then
            b.label:SetText((group==1 and "Primary" or "Secondary").." · "..p.name)
            local active=group==(NS.activeGroup or 1)
            b.dot:SetShown(active); b.label:ClearAllPoints(); b.label:SetPoint("CENTER",active and 7 or 0,0)
            local w=math.ceil(b.label:GetStringWidth() or 60)+(active and 40 or 26)
            b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPRIGHT",-x,-6); x=x+w+8
            paint(b,active and mix(C.slot,C.accent,0.28) or C.slot,active and C.white or C.muted); tint(b.edge,C.accent,0.8)
        end
    end
end
function U.drawProfiles()
    local profile,active=NS.profile()
    local accent=classColor(profile and profile.class or NS.class())
    for i=1,3 do C.accent[i]=accent[i] end
    local keys=M.visible(NS.db,NS.class(),NS.char()); keys[#keys+1]="+"
    local x,y=22,18
    for i,key in ipairs(keys) do
        local b=U.profiles[i]
        if not b then
            b=button(U.frame,60,44); b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:SetScript("OnLeave",hideTooltip); U.profiles[i]=b
        end
        local p=NS.db.profiles[key]
        b.label:SetText(p and p.name or "+")
        local w=math.max(44,math.ceil(b.label:GetStringWidth() or 0)+40)
        if x+w>WIDTH-76 then x,y=22,y+52 end
        b:SetWidth(p and w or 44); b:ClearAllPoints(); b:SetPoint("TOPLEFT",x,-y); x=x+w+10
        primary(b,key==active,p and classColor(p.class) or C.accent)
        b.label:SetFont(MEDIA.."Manrope-ExtraBold.ttf",p and 14 or 20,"")
        b:Show()
        b:SetScript("OnClick",function(_,mouse)
            hideTooltip()
            if not p then askClass()
            elseif mouse=="RightButton" then editProfile(key)
            else NS.viewed=key; notice(); U.refresh() end
        end)
        b:SetScript("OnEnter",function(self) hint(self,not p and "New profile"
                or M.canRemove(NS.db,key,NS.class()) and "Right-click to rename or delete" or "Right-click to rename") end)
    end
    for i=#keys+1,#U.profiles do U.profiles[i]:Hide() end
    local top=y+50
    U.tabBar:ClearAllPoints(); U.tabBar:SetPoint("TOPLEFT",0,-top)
    U.body:ClearAllPoints(); U.body:SetPoint("TOPLEFT",22,-top-65)
    U.frame:SetHeight(top+65+BODY+22)
    drawTalents()
end

-- Refresh -----------------------------------------------------------------

local BLANK={weights={},items={},plan={},adjustments={},setPoints={}}
local function refreshScores(full)
    local p,key=NS.profile()
    local scored=p~=nil
    p=p or BLANK
    local equip=NS.equipped()
    local q=M.view(p,equip)
    local total=M.total(q)
    U.start:SetShown(not scored); primary(U.start.create,true); U.doll.sum:SetShown(scored)
    for name,page in pairs(U.pages) do page:SetShown(scored and name==U.tab) end
    if scored then
        if U.tab=="Sets" then drawSets(p,total,full)
        elseif U.tab=="Gear" then drawGear(p,q,full)
        elseif U.tab=="BiS" then if full then U.bags=inBags() end; drawBis(p,q,total)
        elseif full then drawWeights(p) end
        U.doll.total:SetText(NS.score(total.total)..(equip.missing>0 and "*" or ""))
        U.doll.change:SetText("")
        showExcess(U.doll.sum,U.doll.over,q,q.plan)
        local build=shownBuild(p)
        if build then
            -- The character on the left wears the outfit, so the sum is that of the outfit.
            local d=build.total-total.total
            U.doll.total:SetText(NS.score(build.total)); U.doll.change:SetText(math.abs(d)>0.5 and string.format("%+.0f",d) or "")
            U.doll.change:SetTextColor(unpack(d>0 and C.green or C.red))
            showExcess(U.doll.sum,U.doll.over,q,build.plan)
            U.doll.over:SetText("") -- the search has weighed it already; the reason stays in the tooltip
        end
        if #total.invalid>0 then notice(total.invalid[1]) end
    end
    refreshDoll(p,q,scored)
    if full then refreshModel(p,key,q.plan) end
    if scored and (U.tab=="Gear" or U.tab=="BiS") and not outfitsReady(p) then workOut() end
    NS.refreshCharacter()
end
function U.refreshScores() refreshScores(false) end
-- Background refreshes must not overwrite a field while the user is typing in it.
function U.refresh(background)
    if not U.frame then return end
    U.drawProfiles()
    for name,b in pairs(U.tabs) do
        b.label:SetTextColor(unpack(name==U.tab and C.white or C.muted)); b.under:SetShown(name==U.tab); b.under:SetColorTexture(unpack(C.accent))
    end
    local focus=background and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    refreshScores(not (focus and focus.SetValue))
end
local function build()
    local f=CreateFrame("Frame","ForeverBiSPlannerFrame",UIParent)
    U.frame=f; f:SetSize(WIDTH,694); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH")
    f:SetScale(math.min(1,UIParent:GetWidth()*0.95/WIDTH,UIParent:GetHeight()*0.85/694))
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    local shadow=shape(f,"Shadow",{0,0,0},"BACKGROUND",0.7); shadow:SetDrawLayer("BACKGROUND",-8); shadow:ClearAllPoints()
    shadow:SetPoint("TOPLEFT",-22,18); shadow:SetPoint("BOTTOMRIGHT",22,-26)
    shape(f,"Fill18",C.window); shape(f,"Line18",C.line,"BORDER")
    local close=button(f,44,44,"×",function() f:Hide() end); close:SetPoint("TOPRIGHT",-22,-18)
    close.bg:Hide(); close.label:SetTextColor(unpack(C.muted)); close.label:SetFont(MEDIA.."Manrope-SemiBold.ttf",22,"")
    U.profiles={}
    U.tabBar=CreateFrame("Frame",nil,f); U.tabBar:SetSize(WIDTH,45)
    local rule=U.tabBar:CreateTexture(nil,"BACKGROUND"); rule:SetColorTexture(unpack(C.line)); rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT",1,0); rule:SetPoint("BOTTOMRIGHT",-1,0)
    U.body=CreateFrame("Frame",nil,f); U.body:SetSize(WIDTH-44,BODY)
    U.doll=buildDoll(U.body); U.doll:SetPoint("TOPLEFT")
    local panel=CreateFrame("Frame",nil,U.body); panel:SetSize(PANEL,BODY); panel:SetPoint("TOPRIGHT")
    U.pages={Gear=buildGear(panel),Weights=buildWeights(panel),Sets=buildSets(panel),BiS=buildBis(panel)}
    -- Shown instead of the pages while the class has no profile.
    U.start=CreateFrame("Frame",nil,panel); U.start:SetAllPoints()
    local title=text(U.start,24,nil,PANEL,"CENTER",true); title:SetPoint("TOP",0,-190); title:SetText("Create your profile")
    local about=text(U.start,14,C.muted,400,"CENTER"); about:SetPoint("TOP",0,-228)
    about:SetText("Say what each stat is worth to you, and every item in the game gets a score.")
    local create=button(U.start,180,44,"New profile",function() askClass() end); create:SetPoint("TOP",0,-286)
    U.start.create=create
    U.tabs={}
    local x=26
    for _,name in ipairs({"Gear","Weights","Sets","BiS"}) do
        local b=CreateFrame("Button",nil,U.tabBar)
        b.label=text(b,15,C.muted,nil,"CENTER",true); b.label:SetPoint("CENTER"); b.label:SetText(name)
        local w=math.ceil(b.label:GetStringWidth() or 50)+8
        b:SetSize(w,44); b:SetPoint("TOPLEFT",x,0); x=x+w+28
        b.under=b:CreateTexture(nil,"OVERLAY"); b.under:SetColorTexture(unpack(C.orange)); b.under:SetHeight(3)
        b.under:SetPoint("BOTTOMLEFT"); b.under:SetPoint("BOTTOMRIGHT")
        b:SetScript("OnClick",function() U.tab=name; notice(); U.refresh() end)
        b:SetScript("OnEnter",function(self) self.label:SetTextColor(unpack(C.white)) end)
        b:SetScript("OnLeave",function(self) self.label:SetTextColor(unpack(U.tab==name and C.white or C.muted)) end)
        U.tabs[name]=b
    end
    -- Which profile goes with the primary and the secondary talents.
    U.talents={}
    for group=1,2 do
        local b=button(U.tabBar,60,32,"",function() hideTooltip(); askTalents(group) end)
        b.dot=shape(b,"Fill12",C.green); b.dot:ClearAllPoints(); b.dot:SetSize(8,8); b.dot:SetPoint("LEFT",12,0)
        b.label:SetFont(MEDIA.."Manrope-SemiBold.ttf",12,""); b.press=nil
        b:SetScript("OnEnter",function(self)
            local points=(NS.points or {})[group]
            hint(self,(group==1 and "Primary" or "Secondary").." talents"..(points and " "..table.concat(points,"/") or "")
                ..(group==(NS.activeGroup or 1) and ", active now" or "")..".\nClick to choose the profile that scores your gear with them.")
        end)
        b:SetScript("OnLeave",hideTooltip); U.talents[group]=b
    end
    f:SetScript("OnHide",function() NS.viewed=nil end)
    U.notice=text(f,12,C.red,PANEL,"RIGHT"); U.notice:SetPoint("BOTTOMRIGHT",-22,4)
    U.prompt=buildPrompt(f)
    if UISpecialFrames then table.insert(UISpecialFrames,"ForeverBiSPlannerFrame") end
end
function U.open()
    if not NS.class() then return end
    if not U.frame then build()
    elseif U.frame:IsShown() then U.frame:Hide(); return end
    NS.viewed=nil; NS.followTalents(); U.frame:Show(); U.refresh()
    -- Once per character: use the talents, or choose.
    local saved=NS.db.chars[NS.char()]
    if saved and not saved.asked and NS.profile() then saved.asked=true; askTalents(1,true) end
end
