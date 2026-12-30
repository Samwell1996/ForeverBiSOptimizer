local addonName,NS=...
local M,I=NS.Core,NS.Items
local f=CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
local function current() return NS.db and NS.db.profiles[NS.db.active] end
local seen=setmetatable({},{__mode="k"})
local function addTooltip(tooltip,data)
    local p=current(); if not p or not tooltip or not tooltip.AddLine then return end
    local ok=pcall(function()
        local id=data and data.id
        if id and issecretvalue and issecretvalue(id) then return end
        if not id and tooltip.GetItem then local _,link=tooltip:GetItem(); id=I.id(link) end
        if not id then return end
        -- TooltipData is a new table for each tooltip rebuild.
        if data and seen[tooltip]==data then return end
        local item=I.read(id,data) or p.items[id]
        if not item or not item.stats then return end
        local score=M.itemScore(item,p)
        if not score then return end
        if data then seen[tooltip]=data end
        tooltip:AddLine("Forever BiS Planner • "..p.phase.." / "..p.name,0.36,0.85,0.72,true)
        tooltip:AddLine(string.format("Item score: %.1f",score),0.92,0.94,0.98)
        -- Evaluate a temporary candidate without modifying the saved profile.
        local candidate=p.items[id]
        if candidate then
            for _,slot in ipairs(M.slots) do
                if M.group(slot[1])==item.slot then
                    local result=M.evaluate(p,slot[1],id)
                    if result.valid and result.complete then
                        tooltip:AddLine(string.format("%s plan: %+.1f  (set %+.1f)",slot[1],result.delta,result.bonusDelta),
                            result.delta>=0 and 0.36 or 1,result.delta>=0 and 0.85 or 0.47,0.72)
                    end
                end
            end
        end
    end)
    -- Avoid propagating a client/API compatibility error into another tooltip.
    if not ok then return end
end
f:SetScript("OnEvent",function(self,event,name)
    if name~=addonName then return end
    ForeverBiSPlannerDB=M.init(ForeverBiSPlannerDB,NS.catalog,NS.sets)
    NS.db=ForeverBiSPlannerDB
    SLASH_FOREVERBISPLANNER1="/fbp"
    SLASH_FOREVERBISPLANNER2="/foreverbisplanner"
    SlashCmdList.FOREVERBISPLANNER=function() NS.UI.open() end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,addTooltip)
    end
    self:UnregisterEvent("ADDON_LOADED")
end)
