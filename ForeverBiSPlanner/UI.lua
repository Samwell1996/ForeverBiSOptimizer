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
        U.panel=CreateFrame("Frame",nil,U.frame); U.panel:SetPoint("TOPLEFT",110,-153); U.panel:SetSize(790,463)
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
local function equipped(p)
    local q=M.copy(p); q.plan={}; q.items={}
    local missing=0
    for _,slot in ipairs(M.slots) do
        local link=GetInventoryItemLink("player",slot[2])
        if link then
            local item=NS.Items.read(link)
            if item then q.items[item.id]=item; q.plan[slot[1]]=item.id
            else missing=missing+1 end
        end
    end
    q.sets=p.sets
    return q,missing
end
local function gear(panel,p,q)
    label(panel,"Equipped gear",0,0,350,"GameFontNormalLarge")
    label(panel,"Hover an item for its tooltip. Select an item to edit effect points.",0,27,760)
    for i,slot in ipairs(M.slots) do
        local col=math.floor((i-1)/9); local row=(i-1)%9
        local x,y=col*390,62+row*36
        local id=q.plan[slot[1]]; local item=id and q.items[id]
        local link=GetInventoryItemLink("player",slot[2])
        local btn=button(panel,item and item.name or slot[1].." - Empty / unavailable",x,y,300,32,function()
            U.selectedID=id; U.refresh()
        end)
        btn.text:ClearAllPoints(); btn.text:SetPoint("LEFT",30,0); btn.text:SetWidth(265); btn.text:SetJustifyH("LEFT")
        itemIcon(btn,id)
        if item then
            local getter=(C_Item and C_Item.GetItemInfo) or GetItemInfo
            local _,_,quality=getter(link)
            local color=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if color then btn.text:SetTextColor(color.r,color.g,color.b) end
            btn:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetHyperlink(link); GameTooltip:Show() end)
            btn:SetScript("OnLeave",function() GameTooltip:Hide() end)
        end
        label(panel,item and fmt(M.itemScore(item,p)) or "-",x+310,y+8,75):SetTextColor(unpack(C.accent))
    end
    if U.selectedID and q.items[U.selectedID] then
        local id=U.selectedID
        label(panel,q.items[id].name,0,404,420)
        local field=edit(panel,430,398,100,tostring(p.adjustments[id] or 0))
        button(panel,"Save effect points",545,398,220,28,function()
            local n=tonumber(field:GetText())
            if M.finite(n) then p.adjustments[id]=n; U.refresh() else message("Invalid points") end
        end)
    end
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
        p.weights=result; U.refresh(); message("Weights saved for "..p.spec.." / "..p.name)
    end)
    button(panel,"Clear weights",165,389,150,32,function()
        for _,input in pairs(fields) do input:SetText("0") end
        message("Weights cleared in editor. Save to apply.")
    end)
end
local function sets(panel,p)
    U.setClass=U.setClass or M.className(p.class); U.setTier=U.setTier or "T1"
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
    local totals=M.total(equipped(p))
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
local function changedProfile()
    U.selectedID=nil; U.setKey=nil; U.setClass=M.className(profile().class)
    U.profilePage=nil
    U.refresh()
end
local function profiles(panel,p)
    label(panel,"Profiles",0,0,500,"GameFontNormalLarge")
    label(panel,"Choose a class and talent tree.",0,27,760):SetTextColor(unpack(C.muted))
    for i,class in ipairs(M.classes) do
        local token=class
        local col=(i-1)%5; local row=math.floor((i-1)/5)
        local b=button(panel,M.className(token),col*155,49+row*30,150,26,function()
            M.selectClass(NS.db,token); changedProfile()
        end)
        if p.class==token then b.text:SetTextColor(unpack(C.accent)) end
    end
    for i,spec in ipairs(M.specializations[p.class]) do
        local tree=spec
        local b=button(panel,tree,(i-1)*260,115,250,27,function()
            M.selectSpec(NS.db,p.class,tree); changedProfile()
        end)
        if p.spec==tree then b.text:SetTextColor(unpack(C.accent)) end
    end
    label(panel,"Saved profiles",0,158,500,"GameFontNormal")
    local ids=M.profileIDs(NS.db,p.class,p.spec)
    local perPage=5
    local maxPage=math.max(1,math.ceil(#ids/perPage))
    if not U.profilePage then
        U.profilePage=1
        for i,id in ipairs(ids) do
            if id==NS.db.active then U.profilePage=math.ceil(i/perPage); break end
        end
    end
    U.profilePage=math.min(U.profilePage,maxPage)
    for i=1,perPage do
        local id=ids[(U.profilePage-1)*perPage+i]
        if id then
            local selected=id==NS.db.active
            local b=button(panel,NS.db.profiles[id].name,0,180+(i-1)*30,605,27,function()
                M.selectProfile(NS.db,id); changedProfile()
            end)
            b.text:ClearAllPoints(); b.text:SetPoint("LEFT",8,0); b.text:SetWidth(585); b.text:SetJustifyH("LEFT")
            if selected then b.text:SetTextColor(unpack(C.accent)) end
            label(panel,selected and "Active" or "",620,187+(i-1)*30,110,"GameFontHighlightSmall")
        end
    end
    button(panel,"<",620,331,60,26,function() U.profilePage=math.max(1,U.profilePage-1); U.refresh() end)
    button(panel,">",690,331,60,26,function() U.profilePage=math.min(maxPage,U.profilePage+1); U.refresh() end)
    label(panel,U.profilePage.." / "..maxPage,535,338,80,"GameFontHighlightSmall")
    label(panel,"Profile name",0,340,500)
    local name=edit(panel,5,362,330,"")
    local function apply(action)
        local value=name:GetText()
        local result
        if action=="new" then result=M.createProfile(NS.db,p.class,p.spec,value)
        elseif action=="copy" then result=M.duplicate(NS.db,value)
        else result=M.renameProfile(NS.db,NS.db.active,value) end
        if not result then message("Enter a unique profile name (1–80 bytes) for this spec."); return end
        changedProfile(); message("Saved: "..result.name)
    end
    button(panel,"New",350,360,120,30,function() apply("new") end)
    button(panel,"Duplicate",480,360,130,30,function() apply("copy") end)
    button(panel,"Rename",620,360,130,30,function() apply("rename") end)
    label(panel,"New starts with zero weights. Duplicate copies weights, item effects and set rules.",0,407,760,"GameFontHighlightSmall"):SetTextColor(unpack(C.muted))
end
function U.refresh()
    if not U.frame then return end
    local p=profile(); local q,missing=equipped(p); local total=M.total(q)
    U.classButton.text:SetText(M.className(p.class))
    U.specButton.text:SetText(p.spec.."  >")
    U.profileButton.text:SetText(p.name.."  >")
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
    if U.tab=="Gear" then gear(panel,p,q)
    elseif U.tab=="Weights" then weights(panel,p)
    elseif U.tab=="Profiles" then profiles(panel,p)
    else sets(panel,p) end
    U.rendering=false
    if #total.invalid>0 then message(table.concat(total.invalid,"; "))
    elseif total.unknown>0 or missing>0 then message("Some equipped items have no score.") else message("") end
end
function U.open()
    if U.frame then U.frame:SetShown(not U.frame:IsShown()); if U.frame:IsShown() then U.refresh() end; return end
    local f=CreateFrame("Frame","ForeverBiSPlannerFrame",UIParent)
    U.frame=f; f:SetSize(1010,690); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f:SetScale(math.min(1,UIParent:GetWidth()/1040,UIParent:GetHeight()/720))
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); bg(f,C.bg)
    local title=label(f,"ForeverGearScore  |  Alpha",22,19,450,"GameFontNormalLarge"); title:SetTextColor(unpack(C.accent))
    local drag=CreateFrame("Frame",nil,f); drag:SetPoint("TOPLEFT",0,0); drag:SetSize(950,49)
    drag:EnableMouse(true); drag:RegisterForDrag("LeftButton"); drag:SetScript("OnDragStart",function() f:StartMoving() end); drag:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    button(f,"×",963,13,30,30,function() f:Hide() end)
    U.classButton=button(f,"",20,56,145,32,function() U.tab="Profiles"; U.refresh() end)
    U.specButton=button(f,"",175,56,180,32,function()
        local p=profile(); local trees=M.specializations[p.class]
        for i,spec in ipairs(trees) do
            if spec==p.spec then M.selectSpec(NS.db,p.class,trees[i%#trees+1]); break end
        end
        changedProfile()
    end)
    U.profileButton=button(f,"",365,56,470,32,function()
        local p=profile(); local ids=M.profileIDs(NS.db,p.class,p.spec)
        for i,id in ipairs(ids) do
            if id==NS.db.active then M.selectProfile(NS.db,ids[i%#ids+1]); break end
        end
        changedProfile()
    end)
    button(f,"Manage profiles",845,56,145,32,function() U.tab="Profiles"; U.refresh() end)
    U.summary=label(f,"",490,107,500,"GameFontNormalLarge")
    U.slotButtons={}
    U.tabs={}
    for i,tab in ipairs({"Gear","Weights","Set bonuses","Profiles"}) do
        local key=tab=="Set bonuses" and "Sets" or tab
        U.tabs[key]=button(f,tab,20+(i-1)*115,99,110,30,function() U.tab=key; U.refresh() end)
    end
    U.notice=label(f,"",20,655,960,"GameFontHighlightSmall"); U.notice:SetTextColor(unpack(C.muted))
    if UISpecialFrames then table.insert(UISpecialFrames,"ForeverBiSPlannerFrame") end
    U.refresh()
end
