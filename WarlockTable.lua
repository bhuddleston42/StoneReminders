local _, ns = ...
local API = DaylightUI and DaylightUI.API
if not API or API.major ~= 1 then return end

-- Configure actions outside combat; secure clicks keep the table accessible
-- when combat starts, including when its ring was initially closed.
function ns.NewWarlockTable(me)
    local root = CreateFrame("Frame", "DaylightWarlockTable", UIParent, "SecureHandlerStateTemplate")
    local function home() return { "CENTER", UIParent, "CENTER", -260, -105 } end
    root:SetSize(46, 46)
    root:SetPoint(unpack(home()))
    root:SetClampedToScreen(true)
    local content = CreateFrame("Frame", nil, root)
    content:SetAllPoints(root)
    RegisterStateDriver(root, "visibility", "[@player,dead][mounted] hide; show")
    me.RegisterMover(root, "warlockTable", "Warlock table", home)
    local center = CreateFrame("Button", "DaylightWarlockTableToggle", content, "SecureHandlerClickTemplate")
    center:RegisterForClicks("LeftButtonUp")
    center:SetAllPoints(content)
    local art = center:CreateTexture(nil, "ARTWORK")
    art:SetSize(34, 34)
    art:SetPoint("CENTER")
    art:SetTexture(C_Item.GetItemIconByID(6265))
    local badge = API.Text(center, "body", "RIGHT")
    badge:SetPoint("BOTTOMRIGHT", -2, 2)
    local pool = {}
    local ring = CreateFrame("Frame", nil, content)
    ring:SetAllPoints(content)
    ring:Hide()
    local dock = CreateFrame("Frame", nil, content)
    local radius = 52
    local function positionDock()
        dock:ClearAllPoints()
        dock:SetPoint("BOTTOM", center, "CENTER", 0, ring:IsShown() and radius + 24 or 29)
        center:SetAttribute("dockExpanded", radius + 24)
    end
    positionDock()
    local function collapse()
        ring:Hide()
        positionDock()
    end
    SecureHandlerSetFrameRef(center, "ring", ring)
    SecureHandlerSetFrameRef(center, "dock", dock)
    center:SetAttribute("_onclick", [[
        local ring = self:GetFrameRef("ring")
        local dock = self:GetFrameRef("dock")
        local expanded = not ring:IsShown()
        if expanded then ring:Show() else ring:Hide() end
        dock:ClearAllPoints()
        dock:SetPoint("BOTTOM", self, "CENTER", 0, expanded and self:GetAttribute("dockExpanded") or 29)
    ]])
    center:SetScript("OnEnter", function()
        GameTooltip:SetOwner(center, "ANCHOR_RIGHT")
        GameTooltip:SetText("Warlock table")
        GameTooltip:AddLine("Click to open or close. The number shows carried Soul Shards.")
        GameTooltip:Show()
    end)
    center:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local function makeAction(i)
        local b = CreateFrame("Button", "DaylightWarlockTableAction" .. i, ring, "SecureActionButtonTemplate")
        b:SetSize(36, 36)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("CENTER")
        b.icon:SetSize(30, 30)
        b.icon:SetTexCoord(.07, .93, .07, .93)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetText(b.title)
            if b.blocked then GameTooltip:AddLine("Need a Soul Shard") end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        API.Skin(b, { window = true })
        pool[i] = b
        return b
    end
    local tableUI = { reminderDock = dock }
    function tableUI.Style()
        API.Skin(center, { window = true })
        for _, b in ipairs(pool) do API.Skin(b, { window = true }) end
    end
    function tableUI.Refresh(show, shards, actions, scale)
        if InCombatLockdown() then return end
        if not show then collapse(); content:Hide(); return end
        content:Show()
        root:SetScale(scale)
        badge:SetText(tostring(shards or "?"))
        local n = #actions
        local newRadius = math.max(52, math.ceil(n * 43 / (2 * math.pi)))
        if radius ~= newRadius then radius = newRadius; positionDock() end
        for i, action in ipairs(actions) do
            local b = pool[i] or makeAction(i)
            local angle = (i - 1) * 2 * math.pi / n
            b:ClearAllPoints()
            b:SetPoint("CENTER", root, "CENTER", radius * math.sin(angle), radius * math.cos(angle))
            b.title, b.blocked = action.title, action.blocked
            b.icon:SetTexture(action.texture)
            b.icon:SetDesaturated(action.blocked == true)
            b:SetAttribute("spell1", action.spell)
            b:SetAttribute("macrotext1", action.macro)
            b:SetAttribute("type1", not action.blocked and (action.macro and "macro" or "spell") or nil)
            b:Show()
        end
        for i = n + 1, #pool do pool[i]:Hide() end
    end
    tableUI.Style()
    return tableUI
end
