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
local tiers={"Equipped","T0","T0.5","T1","Other"}
local function currentSet(p,totals)
    local keys={}
    for _,key in ipairs(sortedKeys(p.sets)) do
        local set=p.sets[key]
        local match
        if U.setTier=="Equipped" then match=(totals.counts[key] or 0)>0
        elseif U.setTier=="Other" then match=not set.tier and (not set.class or set.class==U.setClass)
        else match=set.class==U.setClass and set.tier==U.setTier end
        if match then keys[#keys+1]=key end
    end
    local found=false; for _,key in ipairs(keys) do if key==U.setKey then found=true end end
    if not found then U.setKey=keys[1]; U.setPage=1 end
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
    local q=M.copy(p); q.plan={}; q.items={}; q.equipped=true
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
        local rows=math.ceil(#M.stats/2)
        local col=math.floor((i-1)/rows); local row=(i-1)%rows
        local x=col*390; local y=64+row*28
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
local function sets(panel,p,totals)
    U.setClass=U.setClass or M.className(p.class)
    if not U.setTier then
        U.setTier="T1"
        for _,n in pairs(totals.counts) do if n>0 then U.setTier="Equipped"; break end end
    end
    local set,keys=currentSet(p,totals)
    label(panel,"Set bonuses",0,3,200,"GameFontNormalLarge")
    button(panel,U.setClass.."  >",190,0,145,28,function()
        for i,v in ipairs(classes) do if v==U.setClass then U.setClass=classes[i%#classes+1]; break end end
        if U.setTier=="Equipped" then U.setTier="T1" end
        U.setKey=nil; U.refresh()
    end)
    local x=343
    for _,tier in ipairs(tiers) do
        local v=tier
        local width=v=="Equipped" and 95 or 77
        local b=button(panel,v,x,0,width,28,function() U.setTier=v; U.setKey=nil; U.refresh() end)
        if v==U.setTier then b.text:SetTextColor(unpack(C.accent)) end
        x=x+width+4
    end
    local function step(direction)
        if #keys==0 then return end
        local index=1
        for i,k in ipairs(keys) do if k==U.setKey then index=i; break end end
        U.setKey=keys[(index-1+direction)%#keys+1]; U.setPage=1; U.refresh()
    end
    button(panel,"<",0,46,35,30,function() step(-1) end)
    button(panel,">",430,46,35,30,function() step(1) end)
    label(panel,U.setKey or "No sets in this filter",48,54,375,"GameFontNormalLarge")
    local count=0
    if set then
        local members=sortedKeys(set.members)
        count=totals.counts[U.setKey] or 0
        local setTotal=0
        local active={}
        for _,row in ipairs(totals.active) do
            if row.set==U.setKey then active[row.threshold]=true; setTotal=setTotal+row.points end
        end
        label(panel,count.." / "..(set.pieceCount or #members).." equipped   •   "..fmt(setTotal).." pts",480,54,300)
            :SetTextColor(unpack(C.accent))
        for i,id in ipairs(members) do
            if i>12 then break end
            local iconButton=button(panel,"",i*30-30,88,28,28,function() end)
            itemIcon(iconButton,id); hover(iconButton,{id=id})
        end
        if #members==0 then
            label(panel,"Item icons appear when you inspect set pieces.",0,94,400,"GameFontHighlightSmall"):SetTextColor(unpack(C.muted))
        end
        button(panel,"Mode: "..(set.mode or "cumulative"),500,87,278,28,function()
            set.mode=set.mode=="highest" and "cumulative" or "highest"; U.refresh()
        end)
        label(panel,"Threshold / effect",0,135,420)
        label(panel,"Auto",445,135,65)
        label(panel,"Extra",530,135,75)
        label(panel,"Total",630,135,75)
        label(panel,"Active",705,135,75)
        local thresholds=sortedKeys(set.bonuses); table.sort(thresholds)
        local perPage=6; local pages=math.max(1,math.ceil(#thresholds/perPage))
        U.setPage=math.min(U.setPage or 1,pages)
        local fields={}
        for i=1,perPage do
            local n=thresholds[(U.setPage-1)*perPage+i]
            if n then
                local rule=set.bonuses[n]; local y=158+(i-1)*31
                local desc=rule.label or "Custom bonus"
                local short=#desc>76 and (desc:sub(1,73).."...") or desc
                local tag=button(panel,n.." pc  •  "..short,0,y,430,28,function() end)
                tag.text:ClearAllPoints(); tag.text:SetPoint("LEFT",6,0); tag.text:SetWidth(418); tag.text:SetJustifyH("LEFT")
                tag:SetScript("OnEnter",function(self)
                    if GameTooltip then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:AddLine(U.setKey.." ("..n.." pieces)")
                        GameTooltip:AddLine(desc,1,1,1,true)
                        GameTooltip:Show()
                    end
                end)
                tag:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                local auto=M.score(rule.stats or {},p.weights)
                label(panel,fmt(auto),445,y+7,80):SetTextColor(unpack(C.accent))
                if rule.custom or not rule.stats or (rule.points and rule.points~=0) then
                    fields[n]=edit(panel,530,y,82,tostring(rule.points or 0))
                else label(panel,"—",550,y+7,65) end
                label(panel,fmt(M.setValue(rule,p.weights)),630,y+7,75)
                label(panel,active[n] and "Yes" or "—",705,y+7,65):SetTextColor(unpack(active[n] and C.accent or C.muted))
            end
        end
        button(panel,"Save points",0,350,145,30,function()
            local values={}
            for n,input in pairs(fields) do
                local txt=input:GetText():match("^%s*(.-)%s*$")
                local value=txt=="" and 0 or tonumber(txt)
                if not M.finite(value) then message("Invalid points at "..n.." pieces."); return end
                values[n]=value
            end
            for n,value in pairs(values) do set.bonuses[n].points=value end
            U.refresh(); message("Set effect points saved for "..p.name)
        end)
        if pages>1 then
            button(panel,"<",630,350,42,30,function() U.setPage=math.max(1,U.setPage-1); U.refresh() end)
            label(panel,U.setPage.." / "..pages,680,359,60)
            button(panel,">",735,350,42,30,function() U.setPage=math.min(pages,U.setPage+1); U.refresh() end)
        end
        local threshold=edit(panel,5,392,55,"")
        local points=edit(panel,72,392,78,"")
        local description=edit(panel,162,392,325,"")
        button(panel,"Add / update custom",500,390,278,29,function()
            local n,v=tonumber(threshold:GetText()),tonumber(points:GetText())
            if not n or n<1 or n%1~=0 or not M.finite(v) then message("Enter piece count and custom effect points."); return end
            local rule=set.bonuses[n] or {custom=true}
            if description:GetText()~="" then rule.label=description:GetText() end
            rule.points=v; rule.custom=true
            set.bonuses[n]=rule
            U.refresh()
        end)
        label(panel,"Pieces",5,422,56,"GameFontHighlightSmall")
        label(panel,"Points",72,422,78,"GameFontHighlightSmall")
        label(panel,"Optional description",162,422,325,"GameFontHighlightSmall")
    end
    -- Named custom sets are optional; the standard catalog is ready to score.
    if not set then
        label(panel,"Inspect a set item to discover its membership, or create a custom set.",0,96,760)
    end
    if U.setTier=="Other" then
        if set then
            local ids=edit(panel,5,443,260,"")
            button(panel,"Add IDs",275,442,90,28,function()
                local value=ids:GetText()
                if value:find("[^%d%s,]") then message("Use comma-separated item IDs."); return end
                for id in value:gmatch("%d+") do set.members[tonumber(id)]=true end
                U.refresh(); message("Set membership saved.")
            end)
        end
        local name=edit(panel,set and 378 or 5,set and 443 or 139,set and 236 or 420,"")
        button(panel,"Create set",set and 625 or 440,set and 442 or 138,set and 153 or 220,28,function()
            local key=name:GetText():match("^%s*(.-)%s*$")
            if key=="" then message("Enter a set name."); return end
            p.sets[key]=p.sets[key] or {members={},bonuses={},mode="cumulative",class=U.setClass}
            U.setKey=key; U.refresh()
        end)
    end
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
    else sets(panel,p,total) end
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
