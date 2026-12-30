local _,NS=...
local M,I=NS.Core,NS.Items
-- One window: profile buttons, three tabs, a paper doll on the left and the tab's content on the right.
local U={slot="Head",tab="Gear",offset={gear=0,sets=0}}
NS.UI=U
local WIDTH,DOLL,PANEL,BODY=800,376,384,452
local WHITE,MUTED,GOLD,GREEN,RED={1,1,1},{0.6,0.6,0.6},{1,0.82,0},{0.2,1,0.2},{1,0.3,0.25}
local LEFT={"Head","Neck","Shoulders","Back","Chest","Wrists"}
local RIGHT={"Hands","Waist","Legs","Feet","Ring 1","Ring 2","Trinket 1","Trinket 2"}
local BOTTOM={"Main hand","Off hand","Relic"}
local EMPTY={Head="Head",Neck="Neck",Shoulders="Shoulder",Back="Chest",Chest="Chest",Wrists="Wrists",Hands="Hands",
    Waist="Waist",Legs="Legs",Feet="Feet",["Ring 1"]="Finger",["Ring 2"]="Finger",["Trinket 1"]="Trinket",
    ["Trinket 2"]="Trinket",["Main hand"]="MainHand",["Off hand"]="SecondaryHand",Relic="Relic"}

local RELIC={DRUID=true,PALADIN=true,SHAMAN=true}
local function slotName(slot) return slot=="Relic" and not RELIC[NS.class()] and "Ranged" or slot end

-- Widgets -----------------------------------------------------------------

local function fill(f,r,g,b,a,layer)
    local t=f:CreateTexture(nil,layer or "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(r,g,b,a); return t
end
local function text(f,font,color,width,justify)
    local t=f:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    if color then t:SetTextColor(unpack(color)) end
    if width then t:SetWidth(width) end
    t:SetJustifyH(justify or "LEFT"); return t
end
local function button(parent,w,h,onClick)
    local b=CreateFrame("Button",nil,parent); b:SetSize(w,h)
    b.bg=fill(b,1,1,1,0.07)
    local hover=fill(b,1,1,1,0.08,"HIGHLIGHT"); b.hover=hover
    b.label=text(b,"GameFontHighlight",nil,nil,"CENTER"); b.label:SetPoint("CENTER")
    b:SetScript("OnClick",onClick); return b
end
local function mark(b,selected)
    b.bg:SetColorTexture(1,selected and 0.5 or 1,selected and 0 or 1,selected and 0.28 or 0.07)
end
local function edit(parent,w)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetSize(w,22); e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    return e
end
-- A number field that saves while typing.
local function number(parent,w,save)
    local e=edit(parent,w)
    e:SetJustifyH("RIGHT")
    e:SetScript("OnTextChanged",function(self,byUser)
        if not byUser then return end
        local raw=self:GetText():gsub(",","."):gsub("%s","")
        local n=raw=="" and 0 or tonumber(raw)
        if M.finite(n) then self:SetTextColor(1,1,1); save(n); U.refreshScores()
        else self:SetTextColor(unpack(RED)) end
    end)
    function e:SetValue(n) self:ClearFocus(); self:SetTextColor(1,1,1); self:SetText(string.format("%.10g",n or 0)); self:SetCursorPosition(0) end
    return e
end
local function notice(t,color) U.notice:SetText(t or ""); U.notice:SetTextColor(unpack(color or MUTED)) end
local function itemTooltip(owner,id)
    GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:"..id); GameTooltip:Show()
end
local function hideTooltip() GameTooltip:Hide() end
local function quality(id)
    local q=C_Item.GetItemQualityByID(id)
    if not q and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    local c=q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r,c.g,c.b end
    return 1,1,1
end
-- Fixed rows that scroll with the mouse wheel.
local function list(parent,key,visible,height,create)
    local f=CreateFrame("Frame",nil,parent); f:SetSize(PANEL,visible*height); f.rows={}
    for i=1,visible do
        local row=create(f); row:SetPoint("TOPLEFT",0,-(i-1)*height); f.rows[i]=row
    end
    f.bar=f:CreateTexture(nil,"OVERLAY"); f.bar:SetColorTexture(1,0.5,0,0.7); f.bar:SetWidth(2)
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
            f.bar:SetShown(most>0)
            if most>0 then
                local full=visible*height
                f.bar:SetHeight(full*visible/#data); f.bar:ClearAllPoints()
                f.bar:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,-full*U.offset[key]/#data)
            end
        end
        f.draw()
    end
    return f
end

-- Paper doll --------------------------------------------------------------

local function buildDoll(parent)
    local d=CreateFrame("Frame",nil,parent); d:SetSize(DOLL,BODY)
    fill(d,0,0,0,0.35)
    local ok,model=pcall(CreateFrame,"DressUpModel",nil,d)
    if not ok then ok,model=pcall(CreateFrame,"PlayerModel",nil,d) end
    if ok and model then
        model:SetPoint("TOPLEFT",58,-8); model:SetPoint("BOTTOMRIGHT",-58,62)
        model:SetScript("OnModelLoaded",function() U.dress() end)
        d.model=model
    end
    d.slots={}
    local function slot(name,x,y)
        local b=CreateFrame("Button",nil,d); b:SetSize(40,40); b:SetPoint("TOPLEFT",x,-y)
        b:SetFrameLevel(d:GetFrameLevel()+10)
        b.border=fill(b,0.3,0.3,0.3,1)
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("TOPLEFT",2,-2); b.icon:SetPoint("BOTTOMRIGHT",-2,2)
        b.select=fill(b,1,0.5,0,0.3,"OVERLAY")
        b.score=b:CreateFontString(nil,"OVERLAY","NumberFontNormalSmall"); b.score:SetPoint("BOTTOMRIGHT",-2,3)
        b.score:SetTextColor(1,0.5,0)
        fill(b,1,1,1,0.15,"HIGHLIGHT")
        b:SetScript("OnClick",function() if U.tab=="Gear" then U.slot=name; U.offset.gear=0; notice(); U.refresh() end end)
        b:SetScript("OnEnter",function(self)
            if self.item then itemTooltip(self,self.item)
            else GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:AddLine(slotName(name)); GameTooltip:Show() end
        end)
        b:SetScript("OnLeave",hideTooltip)
        d.slots[name]=b
    end
    for i,name in ipairs(LEFT) do slot(name,10,10+(i-1)*46) end
    for i,name in ipairs(RIGHT) do slot(name,DOLL-50,10+(i-1)*46) end
    for i,name in ipairs(BOTTOM) do slot(name,DOLL/2-66+(i-1)*46,BODY-50) end
    -- The sum, next to the lower trinket as in Character Info.
    local last=d.slots["Trinket 2"]
    local above=CreateFrame("Frame",nil,d); above:SetAllPoints(); above:SetFrameLevel(d:GetFrameLevel()+11)
    d.total=above:CreateFontString(nil,"OVERLAY","GameFontNormalHuge"); d.total:SetPoint("RIGHT",last,"LEFT",-8,0)
    d.change=above:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); d.change:SetPoint("TOPRIGHT",d.total,"BOTTOMRIGHT",0,-2)
    return d
end
local function selectedSet()
    return U.setKey and (NS.sets[U.setKey] or NS.db.sets[U.setKey])
end
-- The pieces of a set by slot, preferring the variant made for the profile's role.
local function setPieces(set,p)
    if set.shown then
        local fallback={RANGED="MELEE",TANK="MELEE",MELEE="TANK",HEALER="CASTER",CASTER="HEALER"}
        local _,any=next(set.shown)
        return set.shown[p.role] or set.shown.ANY or set.shown[fallback[p.role]] or any
    end
    local out={}
    for id in pairs(set.members) do
        local group=I.slot(id)
        if group=="Ring" or group=="Trinket" then group=out[group.." 1"] and group.." 2" or group.." 1" end
        if group then out[group]=id end
    end
    return out
end
-- Dress the model in the planned gear, or in the selected set.
function U.dress()
    local model=U.doll.model
    if not model or not model.TryOn then return end
    pcall(function()
        local set=U.tab=="Sets" and selectedSet()
        if set then
            model:Undress()
            for _,id in pairs(setPieces(set,NS.profile())) do model:TryOn("item:"..id) end
        else
            for _,id in pairs(NS.profile().plan) do if id then model:TryOn("item:"..id) end end
        end
    end)
end
local function refreshModel()
    local p,key=NS.profile()
    local parts={U.tab=="Sets" and tostring(U.setKey) or "gear",key or "",p.role or ""}
    if U.tab~="Sets" then
        for _,slot in ipairs(M.slots) do parts[#parts+1]=tostring(p.plan[slot[1]] or NS.equipped().plan[slot[1]]) end
    end
    local state=table.concat(parts,":")
    if state==U.modelState or not U.doll.model then return end
    U.modelState=state
    pcall(U.doll.model.SetUnit,U.doll.model,"player",false,true)
    U.dress()
end
local function refreshDoll(p,equip,q)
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
        if U.tab=="Sets" then id=pieces and (worn[name] or pieces[name]) else id=q.plan[name] end
        b.item=id
        local icon=id and C_Item.GetItemIconByID(id)
        b.icon:SetTexture(icon or "Interface\\PaperDoll\\UI-PaperDoll-Slot-"..EMPTY[name])
        b.select:SetShown(U.tab=="Gear" and U.slot==name)
        b:SetAlpha(U.tab=="Sets" and not id and 0.25 or 1)
        if not id then b.border:SetColorTexture(0.3,0.3,0.3,1)
        elseif U.tab=="Sets" then
            if worn[name] then b.border:SetColorTexture(0.2,1,0.2,1) else b.border:SetColorTexture(0.45,0.45,0.45,1) end
        else
            local r,g,bl=quality(id); b.border:SetColorTexture(r,g,bl,1)
        end
        local item=id and q.items[id]
        local score=item and M.itemScore(item,p,name)
        b.score:SetText(score and NS.score(score) or "")
    end
end

-- Pages -------------------------------------------------------------------

local function buildGear(panel)
    local g=CreateFrame("Frame",nil,panel); g:SetAllPoints()
    g.title=text(g,"GameFontNormalLarge"); g.title:SetPoint("TOPLEFT",0,-4)
    g.reset=button(g,130,24,function()
        local p=NS.profile(); p.plan={}; notice(); U.refresh()
    end)
    g.reset:SetPoint("TOPRIGHT",0,0); g.reset.label:SetText("Back to equipped")
    g.list=list(g,"gear",9,36,function(parent)
        local row=button(parent,PANEL-6,33)
        row.icon=row:CreateTexture(nil,"ARTWORK"); row.icon:SetSize(28,28); row.icon:SetPoint("LEFT",3,0)
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT",38,0); row.label:SetWidth(210); row.label:SetJustifyH("LEFT")
        row.score=text(row,"GameFontNormal",{1,0.5,0},50,"RIGHT"); row.score:SetPoint("RIGHT",-72,0)
        row.delta=text(row,"GameFontHighlightSmall",nil,60,"RIGHT"); row.delta:SetPoint("RIGHT",-8,0)
        row:SetScript("OnLeave",hideTooltip)
        return row
    end)
    g.list:SetPoint("TOPLEFT",0,-32)
    g.empty=text(g,"GameFontHighlight",MUTED,PANEL); g.empty:SetPoint("TOPLEFT",0,-40)
    g.empty:SetText("Nothing for this slot in your bags.\nAdd an item below.")
    g.add=edit(g,150); g.add:SetPoint("BOTTOMLEFT",6,2)
    local function add()
        local p=NS.profile()
        local item,err=I.read(g.add:GetText())
        if not item then notice(err,RED); return end
        p.items[item.id]=item
        if not M.fits(item,U.slot) then
            for _,slot in ipairs(M.slots) do if M.fits(item,slot[1]) then U.slot=slot[1]; break end end
        end
        g.add:SetText(""); g.add:ClearFocus(); notice("Added "..item.name); U.refresh()
    end
    g.add:SetScript("OnEnterPressed",add)
    g.addLabel=text(g,"GameFontHighlightSmall",MUTED); g.addLabel:SetPoint("BOTTOMLEFT",g.add,"TOPLEFT",-4,3); g.addLabel:SetText("Item ID or link")
    local ok=button(g,50,22,add); ok:SetPoint("LEFT",g.add,"RIGHT",6,0); ok.label:SetText("Add")
    g.extra=number(g,60,function(n)
        if g.extraItem then NS.profile().adjustments[g.extraItem]=n~=0 and n or nil end
    end)
    g.extra:SetPoint("BOTTOMRIGHT",-6,2)
    g.extraLabel=text(g,"GameFontHighlightSmall",MUTED); g.extraLabel:SetPoint("BOTTOMRIGHT",g.extra,"TOPRIGHT",2,3)
    g.extraLabel:SetText("Extra points (procs, use)")
    return g
end
local function candidates(p,equip,slot)
    local found={}
    local function offer(item) if item and M.fits(item,slot) and not found[item.id] then found[item.id]=item end end
    for _,item in pairs(equip.items) do offer(item) end
    if C_Container then
        for bag=0,4 do
            for i=1,C_Container.GetContainerNumSlots(bag) or 0 do
                local link=C_Container.GetContainerItemLink(bag,i)
                local group,loc=nil,nil
                if link then group,loc=I.slot(link) end
                if group and (group==M.group(slot) or slot=="Off hand" and loc=="INVTYPE_WEAPON") then offer((I.read(link))) end
            end
        end
    end
    for _,item in pairs(p.items) do offer(item) end
    return found
end
local function drawGear(p,equip,q,full)
    local g=U.pages.Gear
    g.title:SetText(slotName(U.slot))
    local current=q.plan[U.slot]
    local rows={}
    if full then U.found=candidates(p,equip,U.slot) end
    for id,item in pairs(U.found or {}) do
        local view=setmetatable({items=setmetatable({[id]=item},{__index=q.items})},{__index=q})
        local e=M.evaluate(view,U.slot,id)
        rows[#rows+1]={item=item,score=M.itemScore(item,p,U.slot),delta=e.delta,valid=e.valid,why=e.result.invalid[1]}
    end
    table.sort(rows,function(a,b)
        if a.valid~=b.valid then return a.valid end
        if a.delta~=b.delta then return a.delta>b.delta end
        return a.item.id<b.item.id
    end)
    g.empty:SetShown(#rows==0)
    g.list:SetData(rows,function(row,e)
        local id=e.item.id
        row.icon:SetTexture(C_Item.GetItemIconByID(id))
        row.label:SetText(e.item.name); row.label:SetTextColor(quality(id))
        row.score:SetText(NS.score(e.score))
        mark(row,id==current)
        if id==current then row.delta:SetText(equip.plan[U.slot]==id and "equipped" or "planned"); row.delta:SetTextColor(unpack(MUTED))
        elseif not e.valid then row.delta:SetText("conflict"); row.delta:SetTextColor(unpack(RED))
        else
            row.delta:SetText(string.format("%+.1f",e.delta))
            row.delta:SetTextColor(unpack(e.delta>0.05 and GREEN or e.delta<-0.05 and RED or MUTED))
        end
        row:SetScript("OnEnter",function(self) itemTooltip(self,id) end)
        row:SetScript("OnClick",function()
            if not e.valid then notice(e.why,RED); return end
            M.choose(p,equip,U.slot,e.item); notice(); U.refresh()
        end)
    end)
    g.reset:SetShown(next(p.plan)~=nil)
    if full then
        g.extraItem=current
        g.extra:SetShown(current~=nil); g.extraLabel:SetShown(current~=nil)
        if current then g.extra:SetValue(p.adjustments[current]) end
    end
end

local function buildWeights(panel)
    local w=CreateFrame("Frame",nil,panel); w:SetAllPoints(); w.fields={}
    local stats=NS.usefulStats(NS.class())
    local perColumn=math.max(12,math.ceil(#stats/2))
    for i,stat in ipairs(stats) do
        local x=math.floor((i-1)/perColumn)*200; local y=4+((i-1)%perColumn)*30
        local l=text(w,"GameFontHighlight",nil,120); l:SetPoint("TOPLEFT",x,-y-4); l:SetText(stat[2])
        local e=number(w,54,function(n) NS.profile().weights[stat[1]]=n end); e:SetPoint("TOPLEFT",x+124,-y)
        w.fields[stat[1]]=e
    end
    w.reset=button(w,130,24,function()
        local p=NS.profile()
        for _,spec in ipairs(NS.specs[p.class] or {}) do
            if spec.name==p.spec then for _,s in ipairs(M.stats) do p.weights[s[1]]=spec.weights[s[1]] or 0 end end
        end
        U.refresh()
    end)
    w.reset:SetPoint("BOTTOMLEFT"); w.reset.label:SetText("Reset weights")
    return w
end
local function drawWeights(p)
    local w=U.pages.Weights
    for key,e in pairs(w.fields) do e:SetValue(p.weights[key]) end
    w.reset:SetShown(p.spec~=nil)
end

local function buildSets(panel)
    local s=CreateFrame("Frame",nil,panel); s:SetAllPoints(); s.bonuses={}
    s.list=list(s,"sets",6,25,function(parent)
        local row=button(parent,PANEL-6,23)
        row.label:ClearAllPoints(); row.label:SetPoint("LEFT",8,0); row.label:SetJustifyH("LEFT")
        row.count=text(row,"GameFontHighlightSmall",MUTED); row.count:SetPoint("RIGHT",-8,0)
        return row
    end)
    s.list:SetPoint("TOPLEFT",0,0)
    s.head=text(s,"GameFontHighlightSmall",MUTED); s.head:SetPoint("TOPRIGHT",-4,-158); s.head:SetText("Your points")
    s.title=text(s,"GameFontNormal"); s.title:SetPoint("TOPLEFT",0,-158)
    for i=1,6 do
        local row=CreateFrame("Frame",nil,s); row:SetSize(PANEL,46)
        row.need=text(row,"GameFontNormal",nil,24); row.need:SetPoint("TOPLEFT",0,-2)
        row.label=text(row,"GameFontHighlightSmall",nil,230); row.label:SetPoint("TOPLEFT",26,-3)
        row.auto=text(row,"GameFontNormal",{1,0.5,0},48,"RIGHT"); row.auto:SetPoint("TOPRIGHT",-68,-2)
        row.points=number(row,52,function(n)
            local p=NS.profile()
            p.setPoints[U.setKey]=p.setPoints[U.setKey] or {}
            p.setPoints[U.setKey][row.threshold]=n~=0 and n or nil
        end)
        row.points:SetPoint("TOPRIGHT",-8,1)
        s.bonuses[i]=row
    end
    return s
end
local function drawSets(p,q,total,full)
    local s=U.pages.Sets
    local keys={}
    M.eachSet(function(key,set) if set.class==NS.class() or not set.class then keys[#keys+1]=key end end)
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
        local set=get(key)
        row.label:SetText((set.tier and "|cff999999"..set.tier.."|r  " or "")..key)
        local worn,size=total.counts[key] or 0,0
        for _ in pairs(setPieces(set,p)) do size=size+1 end
        row.count:SetText(worn.." / "..size); row.count:SetTextColor(unpack(worn>0 and GREEN or MUTED))
        mark(row,key==U.setKey)
        row:SetScript("OnClick",function() U.setKey=key; U.refresh() end)
    end)
    local set=selectedSet()
    s.title:SetText(U.setKey or ""); s.head:SetShown(set~=nil)
    local thresholds={}
    for n in pairs(set and set.bonuses or {}) do thresholds[#thresholds+1]=n end
    table.sort(thresholds)
    local y=178
    for i,row in ipairs(s.bonuses) do
        local n=thresholds[i]
        row:SetShown(n~=nil)
        if n then
            local rule=set.bonuses[n]
            local on=(total.counts[U.setKey] or 0)>=n
            row.threshold=n
            row.need:SetText("("..n..")"); row.need:SetTextColor(unpack(on and GREEN or GOLD))
            row.label:SetText(rule.label or ""); row.label:SetTextColor(unpack(on and GREEN or WHITE))
            row.auto:SetText(NS.score(M.bonusValue(p,U.setKey,n,rule)))
            if full then row.points:SetValue(p.setPoints[U.setKey] and p.setPoints[U.setKey][n]) end
            row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-y)
            y=y+math.max(28,(row.label:GetStringHeight() or 12)+12)
        end
    end
end

-- Profile bar -------------------------------------------------------------

local function closePrompt() U.prompt:Hide(); U.prompt.key=nil end
local function openPrompt(key)
    local d=U.prompt
    d.key=key; d.sure=false
    d.title:SetText(key and "Rename profile" or "New profile")
    d.input:SetText(key and NS.db.profiles[key].name or "")
    d.delete:SetShown(key~=nil); d.delete.label:SetText("Delete")
    d:Show(); d.input:SetFocus()
end
local function buildPrompt(f)
    local d=CreateFrame("Frame",nil,f); d:SetSize(300,110); d:SetPoint("TOP",0,-70)
    d:SetFrameLevel(f:GetFrameLevel()+100); d:EnableMouse(true)
    fill(d,1,0.5,0,1); local inner=d:CreateTexture(nil,"BORDER"); inner:SetPoint("TOPLEFT",1,-1); inner:SetPoint("BOTTOMRIGHT",-1,1); inner:SetColorTexture(0.06,0.06,0.07,1)
    d.title=text(d,"GameFontNormal"); d.title:SetPoint("TOPLEFT",14,-12)
    d.input=edit(d,266); d.input:SetPoint("TOPLEFT",19,-36); d.input:SetMaxLetters(24)
    local function save()
        local name=d.input:GetText():match("^%s*(.-)%s*$")
        if name=="" then d.input:SetFocus(); return end
        if d.key then NS.db.profiles[d.key].name=name
        else M.create(NS.db,NS.char(),NS.profile(),name,NS.class()) end
        closePrompt(); U.refresh()
    end
    d.input:SetScript("OnEnterPressed",save)
    d.input:SetScript("OnEscapePressed",closePrompt)
    d.save=button(d,80,24,save); d.save:SetPoint("BOTTOMRIGHT",-14,12); d.save.label:SetText("Save")
    d.cancel=button(d,80,24,closePrompt); d.cancel:SetPoint("RIGHT",d.save,"LEFT",-6,0); d.cancel.label:SetText("Cancel")
    d.delete=button(d,90,24,function(self)
        if not d.sure then d.sure=true; self.label:SetText("Really delete?"); return end
        M.remove(NS.db,d.key); closePrompt(); U.refresh()
    end)
    d.delete:SetPoint("BOTTOMLEFT",14,12); d.delete.label:SetTextColor(unpack(RED))
    d:Hide(); return d
end
local function drawProfiles(active)
    local keys=M.visible(NS.db,NS.class()); keys[#keys+1]="+"
    local x,y=16,14
    for i,key in ipairs(keys) do
        local b=U.profiles[i]
        if not b then
            b=button(U.frame,60,26); b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:SetScript("OnLeave",hideTooltip); U.profiles[i]=b
        end
        local p=NS.db.profiles[key]
        b.label:SetText(p and p.name or "+")
        local w=math.max(32,math.ceil(b.label:GetStringWidth() or 0)+22)
        if x+w>WIDTH-50 then x,y=16,y+30 end
        b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPLEFT",x,-y); x=x+w+4
        mark(b,key==active); b:Show()
        b:SetScript("OnClick",function(_,mouse)
            hideTooltip()
            if not p then openPrompt()
            elseif mouse=="RightButton" then if not p.spec then openPrompt(key) end
            else M.select(NS.db,NS.char(),key); notice(); U.refresh() end
        end)
        b:SetScript("OnEnter",function(self)
            if p and p.spec then return end
            GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
            GameTooltip:AddLine(p and "Right-click to rename or delete" or "New profile from the current one",1,1,1); GameTooltip:Show()
        end)
    end
    for i=#keys+1,#U.profiles do U.profiles[i]:Hide() end
    local top=y+34
    U.tabBar:ClearAllPoints(); U.tabBar:SetPoint("TOPLEFT",16,-top)
    U.body:ClearAllPoints(); U.body:SetPoint("TOPLEFT",16,-top-36)
    U.frame:SetHeight(top+36+BODY+34)
end

-- Refresh -----------------------------------------------------------------

local function refreshScores(full)
    local p=NS.profile()
    if not p then return end
    local equip=NS.equipped()
    local q=M.view(p,equip)
    local total=M.total(q)
    local worn=M.total(M.view(p,equip,true)).total
    if U.tab=="Sets" then drawSets(p,q,total,full)
    elseif U.tab=="Gear" then drawGear(p,equip,q,full)
    elseif full then drawWeights(p) end
    refreshDoll(p,equip,q)
    U.doll.total:SetText(NS.orange(total.total)..(equip.missing>0 and "*" or ""))
    local d=total.total-worn
    local planned=math.abs(d)>0.05
    U.doll.change:SetText(planned and string.format("%+.1f",d) or "")
    U.doll.change:SetTextColor(unpack(d>0 and GREEN or RED))
    if #total.invalid>0 then notice(total.invalid[1],RED) end
    if NS.refreshCharacter then NS.refreshCharacter() end
end
function U.refreshScores() refreshScores(false) end
-- Background refreshes must not overwrite a field while the user is typing in it.
function U.refresh(background)
    local _,key=NS.profile()
    if not U.frame or not key then return end
    drawProfiles(key)
    for name,b in pairs(U.tabs) do mark(b,name==U.tab); U.pages[name]:SetShown(name==U.tab) end
    local focus=background and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    refreshScores(not (focus and focus.SetValue))
    refreshModel()
end
local function build()
    local f=CreateFrame("Frame","ForeverBiSPlannerFrame",UIParent)
    U.frame=f; f:SetSize(WIDTH,560); f:SetPoint("CENTER"); f:SetFrameStrata("HIGH")
    f:SetScale(math.min(1,UIParent:GetWidth()/(WIDTH+20),UIParent:GetHeight()/620))
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart",f.StartMoving); f:SetScript("OnDragStop",f.StopMovingOrSizing)
    fill(f,0.05,0.05,0.06,0.96)
    local close=button(f,26,26,function() f:Hide() end); close:SetPoint("TOPRIGHT",-12,-14); close.label:SetText("x")
    U.profiles={}
    U.tabBar=CreateFrame("Frame",nil,f); U.tabBar:SetSize(400,28)
    U.body=CreateFrame("Frame",nil,f); U.body:SetSize(WIDTH-32,BODY)
    U.doll=buildDoll(U.body); U.doll:SetPoint("TOPLEFT")
    local panel=CreateFrame("Frame",nil,U.body); panel:SetSize(PANEL,BODY); panel:SetPoint("TOPRIGHT",4,0)
    U.pages={Gear=buildGear(panel),Weights=buildWeights(panel),Sets=buildSets(panel)}
    U.tabs={}
    for i,name in ipairs({"Gear","Weights","Sets"}) do
        local b=button(U.tabBar,90,26,function() U.tab=name; notice(); U.refresh() end)
        b:SetPoint("TOPLEFT",(i-1)*94,0); b.label:SetText(name); U.tabs[name]=b
    end
    U.notice=text(f,"GameFontHighlightSmall",MUTED,WIDTH-40); U.notice:SetPoint("BOTTOMLEFT",18,11)
    U.prompt=buildPrompt(f)
    if UISpecialFrames then table.insert(UISpecialFrames,"ForeverBiSPlannerFrame") end
end
function U.open()
    if not NS.profile() then return end
    if not U.frame then build()
    elseif U.frame:IsShown() then U.frame:Hide(); return end
    U.frame:Show(); U.refresh()
end
