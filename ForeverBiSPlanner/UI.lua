local _, NS=...
local M=NS.Core
local U={slot="Head",tab="Gear",page=1}
NS.UI=U
local C={bg={0.055,0.071,0.10,0.98},panel={0.09,0.115,0.155,1},muted={0.57,0.65,0.75},accent={0.36,0.85,0.72},white={0.91,0.94,0.98},danger={1,0.47,0.42}}
local function bg(f,color)
    local t=f._fbpBackground
    if not t then t=f:CreateTexture(nil,"BACKGROUND"); t:SetAllPoints(); f._fbpBackground=t end
    t:SetColorTexture(unpack(color)); return t
end
local function pooled(kind,parent,creator)
    if not U.rendering then return creator() end
    U.pool=U.pool or {}; U.pool[kind]=U.pool[kind] or {}
    local pool=U.pool[kind]
    local index=(U.used[kind] or 0)+1; U.used[kind]=index
    local obj=pool[index]
    if not obj then obj=creator(); pool[index]=obj end
    obj:SetParent(parent); obj:ClearAllPoints(); obj:Show(); return obj
end
local function label(f,txt,x,y,w,font)
    local t=pooled("label",f,function() return f:CreateFontString(nil,"ARTWORK",font or "GameFontNormal") end)
    t:SetFontObject(_G[font or "GameFontNormal"])
    t:SetPoint("TOPLEFT",x,-y); if w then t:SetWidth(w) end
    t:SetJustifyH("LEFT"); t:SetText(txt); t:SetTextColor(unpack(C.white)); return t
end
local function button(f,txt,x,y,w,h,fn)
    local b=pooled("button",f,function() return CreateFrame("Button",nil,f) end); b:SetPoint("TOPLEFT",x,-y); b:SetSize(w,h or 28)
    local fill=bg(b,C.panel)
    b.text=b.text or b:CreateFontString(nil,"ARTWORK","GameFontNormal"); b.text:ClearAllPoints(); b.text:SetWidth(w-8); b.text:SetJustifyH("CENTER"); b.text:SetPoint("CENTER"); b.text:SetText(txt); b.text:SetTextColor(unpack(C.white))
    b:SetScript("OnEnter",function() fill:SetColorTexture(0.17,0.22,0.29,1) end)
    b:SetScript("OnLeave",function() fill:SetColorTexture(unpack(C.panel)) end)
    if b.itemIcon then b.itemIcon:Hide() end
    b:SetScript("OnClick",fn); return b
end
local function edit(f,x,y,w,text)
    local e=pooled("edit",f,function() return CreateFrame("EditBox",nil,f,"InputBoxTemplate") end); e:SetScript("OnEnterPressed",nil); e:ClearFocus(); e:SetPoint("TOPLEFT",x,-y)
    e:SetSize(w,26); e:SetAutoFocus(false); e:SetText(text or "")
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end); return e
end
local function message(txt)
    if U.notice then U.notice:SetText(txt or "") end
end
local function profile() return NS.db.profiles[NS.db.active] end
local function fmt(n) return string.format("%.1f",n or 0) end
local function signed(n) return string.format("%+.1f",n or 0) end
local function group(name) return M.group(name) end
local function clearPanel()
    for _,list in pairs(U.pool or {}) do for _,obj in ipairs(list) do obj:Hide() end end
    U.used={}
    if not U.panel then
        U.panel=CreateFrame("Frame",nil,U.frame); U.panel:SetPoint("TOPLEFT",190,-153); U.panel:SetSize(790,463)
    end
    U.rendering=true
    return U.panel
end
local function sortedKeys(t)
    local keys={}; for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys,function(a,b) return tostring(a)<tostring(b) end); return keys
end
local classes={"Warrior","Paladin","Hunter","Rogue","Priest","Shaman","Mage","Warlock","Druid"}
local tiers={"T0","T0.5","T1"}
local function currentSet(p)
    local keys={}
    for _,key in ipairs(sortedKeys(p.sets)) do
        local set=p.sets[key]
        if (not set.class or set.class==U.setClass) and (not set.tier or set.tier==U.setTier) then keys[#keys+1]=key end
    end
    local found=false; for _,key in ipairs(keys) do if key==U.setKey then found=true end end
    if not found then U.setKey=keys[1] end
    return U.setKey and p.sets[U.setKey],keys
end
local function itemIcon(button,id)
    if not id then if button.itemIcon then button.itemIcon:Hide() end; return end
    local texture
    if C_Item and C_Item.GetItemIconByID then texture=C_Item.GetItemIconByID(id) end
    if not texture and GetItemIcon then texture=GetItemIcon(id) end
    if not texture then if button.itemIcon then button.itemIcon:Hide() end; return end
    local icon=button.itemIcon or button:CreateTexture(nil,"ARTWORK")
    button.itemIcon=icon; icon:SetSize(22,22); icon:ClearAllPoints(); icon:SetPoint("LEFT",3,0); icon:SetTexture(texture); icon:Show()
end
local function hover(button,item)
    if not GameTooltip then return end
    button:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:"..item.id); GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
end
local function planFromCharacter()
    local p=profile()
    local missing=0; local nextPlan={}
    for _,s in ipairs(M.slots) do
        local link=GetInventoryItemLink and GetInventoryItemLink("player",s[2])
        if link then
            local item=NS.Items.read(link)
            if item then
                item.phase=p.phase
                -- Retain the equipped snapshot; avoid losing saved rules.
                p.items[item.id]=item; nextPlan[s[1]]=item.id
            else missing=missing+1 end
        end
    end
    p.plan=nextPlan; U.refresh()
    message(missing>0 and (missing.." equipped items could not be read.") or "Equipped gear imported into this plan.")
end
local function gear(panel,p)
    local total=M.total(p)
    local id=p.plan[U.slot]; local current=id and p.items[id]
    label(panel,U.slot,0,0,340,"GameFontNormalLarge")
    label(panel,"Planned: "..(current and current.name or "None"),0,27,500)
    button(panel,"Import equipped",535,0,125,28,planFromCharacter)
    button(panel,"Clear slot",665,0,115,28,function() p.plan[U.slot]=nil; U.refresh() end)
    local input=edit(panel,5,57,480,"")
    local function add()
        local item,err=NS.Items.read(input:GetText())
        if not item then message(err); return end
        if item.slot~=group(U.slot) then message("Item belongs to "..tostring(item.slot)..". Select that slot."); return end
        item.phase=p.phase; p.items[item.id]=item; input:ClearFocus(); U.page=1; U.refresh(); message("Added "..item.name)
    end
    input:SetScript("OnEnterPressed",add)
    button(panel,"Add item",500,56,110,28,add)
    local hint=label(panel,"Item ID or link",5,83,400,"GameFontHighlightSmall"); hint:SetTextColor(unpack(C.muted))
    if current then
        local adjustment=edit(panel,620,56,70,tostring(p.adjustments[current.id] or 0))
        button(panel,"Effect +",695,56,85,28,function()
            local value=tonumber(adjustment:GetText())
            if not M.finite(value) then message("Enter a numeric effect value."); return end
            p.adjustments[current.id]=value; U.refresh(); message("Custom effect points saved.")
        end)
    end
    label(panel,"Candidate",8,111,330)
    label(panel,"Raw",430,111,67); label(panel,"Set Δ",505,111,66); label(panel,"Plan Δ",585,111,80)
    local rows=M.rank(p,U.slot)
    local pageCount=math.max(1,math.ceil(#rows/8)); U.page=math.min(U.page,pageCount)
    for i=1,8 do
        local row=rows[(U.page-1)*8+i]
        if row then
            local y=133+(i-1)*34
            local line=pooled("row",panel,function() return CreateFrame("Frame",nil,panel) end); line:SetPoint("TOPLEFT",0,-y); line:SetSize(780,31); bg(line,C.panel)
            local number=(U.page-1)*8+i
            local itemButton=button(line,number..". "..row.item.name,3,2,415,27,function()
                if not row.valid then message(table.concat(row.result.invalid,"; ")); return end
                p.plan=row.plan; U.refresh(); message("Planned "..row.item.name)
            end)
            itemButton.text:ClearAllPoints(); itemButton.text:SetPoint("LEFT",30,0); itemButton.text:SetWidth(380); itemButton.text:SetJustifyH("LEFT")
            itemIcon(itemButton,row.item.id)
            local quality
            if C_Item and C_Item.GetItemInfo then
                local _,_,q=C_Item.GetItemInfo(row.item.id); quality=q
            elseif GetItemInfo then
                local _,_,q=GetItemInfo(row.item.id); quality=q
            end
            local color=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if color then itemButton.text:SetTextColor(color.r,color.g,color.b) end
            hover(itemButton,row.item)
            local raw=label(line,row.raw and fmt(row.raw) or "?",430,8,66)
            local bonus=label(line,row.complete and signed(row.bonusDelta) or "?",505,8,70)
            local delta=label(line,row.complete and signed(row.delta) or "?",585,8,70)
            delta:SetTextColor(unpack(row.delta>=0 and C.accent or C.danger))
            local action=button(line,p.plan[U.slot]==row.item.id and "Selected" or "Choose",665,2,108,27,function()
                if not row.valid then message(table.concat(row.result.invalid,"; ")); return end
                p.plan=row.plan; U.refresh()
            end)
            if not row.valid then action.text:SetText("Conflict"); action.text:SetTextColor(unpack(C.danger)) end
        end
    end
    if #rows==0 then
        local t=label(panel,"No candidates yet. Add an item ID or link above.",8,155,720); t:SetTextColor(unpack(C.muted))
    end
    label(panel,string.format("%d items   •   Page %d / %d",#rows,U.page,pageCount),0,423,420)
    button(panel,"Previous",560,416,107,28,function() U.page=math.max(1,U.page-1); U.refresh() end)
    button(panel,"Next",673,416,107,28,function() U.page=math.min(pageCount,U.page+1); U.refresh() end)
end
local function weights(panel,p)
    label(panel,"Stat weights",0,0,500,"GameFontNormalLarge")
    local h=label(panel,"Each profile saves its own scale. Crit and haste are per percentage point.",0,27,760); h:SetTextColor(unpack(C.muted))
    local fields={}
    for i,stat in ipairs(M.stats) do
        local col=math.floor((i-1)/9); local row=(i-1)%9
        local x=col*390; local y=64+row*34
        label(panel,stat[2],x,y+5,220)
        fields[stat[1]]=edit(panel,x+245,y,110,tostring(p.weights[stat[1]] or 0))
    end
    button(panel,"Save weights",0,389,155,32,function()
        local result={}
        for key,input in pairs(fields) do
            local n=tonumber(input:GetText())
            if not M.finite(n) then message("Invalid number for "..key); return end
            result[key]=n
        end
        p.weights=result; U.refresh(); message("Weights saved for "..p.name.." / "..p.phase)
    end)
    button(panel,"Reset defaults",165,389,150,32,function() p.weights=M.weights(); U.refresh(); message("Default Resto Druid weights restored.") end)
end
local function sets(panel,p)
    U.setClass=U.setClass or "Druid"; U.setTier=U.setTier or "T1"
    local set,keys=currentSet(p)
    label(panel,"Set bonus rules",0,0,300,"GameFontNormalLarge")
    button(panel,"Class: "..U.setClass,330,0,180,25,function()
        for i,v in ipairs(classes) do if v==U.setClass then U.setClass=classes[i%#classes+1]; break end end
        U.setKey=nil; U.refresh()
    end)
    for i,tier in ipairs(tiers) do
        local b=button(panel,tier,520+(i-1)*80,0,75,25,function() U.setTier=tier; U.setKey=nil; U.refresh() end)
        if tier==U.setTier then b.text:SetTextColor(unpack(C.accent)) end
    end
    label(panel,"Points apply once per unlocked threshold, not per item.",0,26,750):SetTextColor(unpack(C.muted))
    local name=edit(panel,5,57,300,U.setKey or "")
    button(panel,"Create / select",320,56,145,28,function()
        local key=name:GetText():match("^%s*(.-)%s*$")
        if key=="" then message("Enter a set name."); return end
        p.sets[key]=p.sets[key] or {members={},bonuses={},mode="cumulative",class=U.setClass,tier=U.setTier}
        U.setKey=key; U.refresh()
    end)
    button(panel,"Next set",470,56,110,28,function()
        if #keys==0 then return end
        local i=1; for n,k in ipairs(keys) do if k==U.setKey then i=n; break end end
        U.setKey=keys[i%#keys+1]; U.refresh()
    end)
    if not set then label(panel,"No verified sets loaded for this class and tier. Add a custom set above.",0,110,740); return end
    local totals=M.total(p)
    local members=sortedKeys(set.members)
    label(panel,(U.setKey or "").."   •   "..(totals.counts[U.setKey] or 0).." / "..#members.." pieces selected",0,101,520)
    button(panel,"Mode: "..set.mode,535,94,245,30,function() set.mode=set.mode=="highest" and "cumulative" or "highest"; U.refresh() end)
    for i,id in ipairs(members) do
        if i>12 then break end
        local iconButton=button(panel,"",5+(i-1)*32,132,30,28,function() end)
        itemIcon(iconButton,id); hover(iconButton,{id=id})
    end
    local input=edit(panel,5,163,400,table.concat(members,", "))
    button(panel,"Save item IDs",420,162,145,28,function()
        local updated={}
        local raw=input:GetText()
        if raw:find("[^%d%s,]") then message("Use comma-separated numeric item IDs."); return end
        for id in raw:gmatch("%d+") do updated[tonumber(id)]=true end
        set.members=updated; U.refresh(); message("Set membership saved.")
    end)
    label(panel,"Threshold",0,200,100); label(panel,"Rule / description",115,200,390); label(panel,"Points",515,200,100)
    local thresholds=sortedKeys(set.bonuses); table.sort(thresholds)
    local ruleFields={}
    for i,n in ipairs(thresholds) do
        if i>5 then break end
        local rule=set.bonuses[n]; local y=222+(i-1)*28
        label(panel,n.." pieces",0,y+6,110)
        label(panel,rule.label or (rule.stats and "Weighted stats" or "Custom bonus"),115,y+6,375,"GameFontHighlightSmall")
        local field=edit(panel,515,y,95,rule.points~=nil and tostring(rule.points) or "")
        if rule.points==nil then label(panel,"Auto "..fmt(M.setValue(rule,p.weights)),620,y+6,145,"GameFontHighlightSmall") end
        ruleFields[n]=field
    end
    button(panel,"Save values",0,373,135,28,function()
        local values={}
        for threshold,field in pairs(ruleFields) do
            local text=field:GetText()
            if text=="" then
                if not set.bonuses[threshold].stats then message("Custom bonus needs a numeric value."); return end
                values[threshold]=false
            else
                local n=tonumber(text); if not M.finite(n) then message("Invalid points."); return end
                values[threshold]=n
            end
        end
        for threshold,n in pairs(values) do set.bonuses[threshold].points=n==false and nil or n
            if n==false then set.bonuses[threshold].points=nil end
        end
        U.refresh(); message("Set values saved.")
    end)
    local threshold=edit(panel,155,368,65,"")
    local points=edit(panel,232,368,85,"")
    local description=edit(panel,335,368,290,"")
    button(panel,"Add / update",640,368,140,28,function()
        local n,v=tonumber(threshold:GetText()),tonumber(points:GetText())
        if not n or n<1 or n%1~=0 or not M.finite(v) then message("Enter a whole threshold and numeric points."); return end
        if not set.bonuses[n] and #thresholds>=5 then message("This version supports five thresholds per set."); return end
        set.bonuses[n]={points=v,label=description:GetText()~="" and description:GetText() or "Custom bonus"}
        U.refresh()
    end)
    label(panel,"Threshold",155,398,80,"GameFontHighlightSmall")
    label(panel,"Points",232,398,80,"GameFontHighlightSmall")
    label(panel,"Description",335,398,260,"GameFontHighlightSmall")
    label(panel,"Blank points keep a built-in stat rule automatic.",0,432,740,"GameFontHighlightSmall"):SetTextColor(unpack(C.muted))
end
local function profileList(phase)
    local list={}
    for key,p in pairs(NS.db.profiles) do if p.phase==phase then list[#list+1]=key end end
    table.sort(list); return list
end
local function plans(panel,p)
    label(panel,"Saved plans",0,0,500,"GameFontNormalLarge")
    label(panel,"Compare variants: each total uses that profile's own weights and set rules.",0,27,760):SetTextColor(unpack(C.muted))
    label(panel,"Profile",8,63,330); label(panel,"Items",410,63,90); label(panel,"Sets",510,63,90); label(panel,"Total",610,63,90)
    local ids=sortedKeys(NS.db.profiles)
    local active={}
    for _,id in ipairs(ids) do if NS.db.profiles[id].phase==p.phase then active[#active+1]=id end end
    local maxPage=math.max(1,math.ceil(#active/9)); U.planPage=math.min(U.planPage or 1,maxPage)
    for i=1,9 do
        local id=active[(U.planPage-1)*9+i]
        if id then
            local plan=NS.db.profiles[id]; local t=M.total(plan); local y=91+(i-1)*34
            local row=pooled("row",panel,function() return CreateFrame("Frame",nil,panel) end)
            row:SetPoint("TOPLEFT",0,-y); row:SetSize(780,31); bg(row,C.panel)
            button(row,plan.name,4,2,395,27,function() NS.db.active=id; U.page=1; U.setKey=nil; U.refresh() end)
            label(row,fmt(t.raw),410,8,90); label(row,fmt(t.bonus),510,8,90)
            label(row,(t.unknown>0 and "~" or "")..fmt(t.total),610,8,90):SetTextColor(unpack(C.accent))
            label(row,id==NS.db.active and "Active" or "",710,8,65)
        end
    end
    button(panel,"Previous",560,416,107,28,function() U.planPage=math.max(1,U.planPage-1); U.refresh() end)
    button(panel,"Next",673,416,107,28,function() U.planPage=math.min(maxPage,U.planPage+1); U.refresh() end)
    label(panel,"Only compare totals directly if weights and bonus rules match.",0,423,550,"GameFontHighlightSmall")
end
function U.refresh()
    if not U.frame then return end
    local p=profile(); local total=M.total(p)
    U.profileButton.text:SetText(p.phase.."  /  "..p.name)
    U.summary:SetText("ITEMS  "..fmt(total.raw).."     +     SETS  "..fmt(total.bonus).."     =     "..(total.unknown>0 and "~" or "")..fmt(total.total))
    U.summary:SetTextColor(unpack(#total.invalid>0 and C.danger or C.accent))
    for slot,b in pairs(U.slotButtons) do
        b.text:SetText(slot..(p.plan[slot] and ("  "..fmt(M.itemScore(p.items[p.plan[slot]],p))) or ""))
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT",28,0); b.text:SetWidth(120); b.text:SetJustifyH("LEFT")
        itemIcon(b,p.plan[slot])
        local selected=p.plan[slot] and p.items[p.plan[slot]]
        if selected then hover(b,selected) else b:SetScript("OnEnter",nil); b:SetScript("OnLeave",nil) end
        b.text:SetTextColor(unpack(U.slot==slot and C.accent or C.white))
        b:SetShown(U.tab=="Gear")
    end
    for tab,b in pairs(U.tabs) do b.text:SetTextColor(unpack(tab==U.tab and C.accent or C.white)) end
    if NS.refreshCharacter then NS.refreshCharacter() end
    local panel=clearPanel()
    if U.tab=="Gear" then gear(panel,p) elseif U.tab=="Weights" then weights(panel,p) elseif U.tab=="Sets" then sets(panel,p) else plans(panel,p) end
    U.rendering=false
    if #total.invalid>0 then message(table.concat(total.invalid,"; "))
    elseif total.unknown>0 then message("Some planned items have no score.") else message("") end
end
function U.open()
    if U.frame then U.frame:SetShown(not U.frame:IsShown()); if U.frame:IsShown() then U.refresh() end; return end
    local f=CreateFrame("Frame","ForeverBiSPlannerFrame",UIParent)
    U.frame=f; f:SetSize(1010,690); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetScale(math.min(1,UIParent:GetWidth()/1040,UIParent:GetHeight()/720))
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); bg(f,C.bg)
    local title=label(f,"Forever BiS Planner",22,19,450,"GameFontNormalLarge"); title:SetTextColor(unpack(C.accent))
    local drag=CreateFrame("Frame",nil,f); drag:SetPoint("TOPLEFT",0,0); drag:SetSize(950,49)
    drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() f:StartMoving() end); drag:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    button(f,"×",963,13,30,30,function() f:Hide() end)
    button(f,"Pre-Raid",20,56,106,32,function() NS.db.active=profileList("Pre-Raid")[1]; U.page=1; U.setKey=nil; U.refresh() end)
    button(f,"Tier 1",130,56,90,32,function() NS.db.active=profileList("Tier 1")[1]; U.page=1; U.setKey=nil; U.refresh() end)
    U.profileButton=button(f,"",230,56,260,32,function()
        local list=profileList(profile().phase); for i,key in ipairs(list) do
            if key==NS.db.active then NS.db.active=list[i%#list+1]; break end end
        U.page=1; U.setKey=nil; U.refresh()
    end)
    local custom=edit(f,507,58,209,"")
    button(f,"Duplicate profile",728,56,152,32,function()
        local name=custom:GetText():match("^%s*(.-)%s*$"); if name=="" then message("Enter profile name."); return end
        M.duplicate(NS.db,name); custom:SetText(""); U.page=1; U.setKey=nil; U.refresh()
    end)
    U.summary=label(f,"",375,107,615,"GameFontNormalLarge")
    U.slotButtons={}
    for i,slot in ipairs(M.slots) do
        local name=slot[1]
        local b=button(f,name,20,149+(i-1)*27,152,25,function() U.slot=name; U.page=1; U.refresh() end)
        b.text:ClearAllPoints(); b.text:SetPoint("LEFT",6,0)
        U.slotButtons[name]=b
    end
    U.tabs={}
    for i,tab in ipairs({"Gear","Weights","Set bonuses","Plans"}) do
        local key=tab=="Set bonuses" and "Sets" or tab
        U.tabs[key]=button(f,tab,20+(i-1)*85,99,80,30,function() U.tab=key; U.refresh() end)
    end
    U.notice=label(f,"",20,655,960,"GameFontHighlightSmall"); U.notice:SetTextColor(unpack(C.muted))
    if UISpecialFrames then table.insert(UISpecialFrames,"ForeverBiSPlannerFrame") end
    U.refresh()
end
