local ADDON = ...
local DUI = DaylightUI
local API = DUI and DUI.API
if not API or API.major ~= 1 then return end

local Stones = {}
local holder, buttons, module, build, me, petMenu, petRows
local preview, queued = false, false
local WIDTH, HEIGHT, GAP = 132, 30, 6

-- Item and spell identifiers are game data. Ranks run from lowest to highest.
local ranks = {
    healthstone = {
        { spell = 6201, items = { 5512, 19004, 19005 } },
        { spell = 6202, items = { 5511, 19006, 19007 } },
        { spell = 5699, items = { 5509, 19008, 19009 } },
        { spell = 11729, items = { 5510, 19010, 19011 } },
        { spell = 11730, items = { 9421, 19012, 19013 } },
    },
    soulstone = {
        { spell = 693, items = { 5232 } },
        { spell = 20752, items = { 16892 } },
        { spell = 20755, items = { 16893 } },
        { spell = 20756, items = { 16895 } },
        { spell = 20757, items = { 16896 } },
    },
}
local soulAuras = { [20707] = true, [20762] = true, [20763] = true, [20764] = true, [20765] = true }
local petSpells = {
    { id = 688, name = "Imp" },
    { id = 697, name = "Voidwalker", shard = true },
    { id = 712, name = "Succubus", shard = true },
    { id = 691, name = "Felhunter", shard = true },
    { id = 366222, name = "Incubus", shard = true },
    { id = 30146, name = "Felguard", shard = true },
}

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function known(id)
    local fn = IsPlayerSpell or IsSpellKnown
    if not fn then return false end
    local ok, value = pcall(fn, id)
    return ok and readable(value) and value == true
end

local function count(id)
    local ok, value = pcall(C_Item.GetItemCount, id, false, false)
    if ok and readable(value) and type(value) == "number" then return value end
end

local function readStone(list)
    local learned, owned, unknown
    for i = #list, 1, -1 do
        local rank = list[i]
        if not learned and known(rank.spell) then learned = rank end
        for _, id in ipairs(rank.items) do
            local amount = count(id)
            if amount == nil then unknown = true end
            if not owned and amount and amount > 0 then owned = id end
        end
    end
    return learned, owned, unknown
end

local function coolingDown(item)
    local fn = C_Item.GetItemCooldown or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not fn then return nil end
    local ok, start, duration = pcall(fn, item)
    if not ok or not readable(start) or not readable(duration) then return nil end
    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    return duration > 1.5 and start + duration > GetTime()
end

local function soulApplied()
    local units = { "player", "target" }
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    end
    local unknown = false
    for _, unit in ipairs(units) do
        if UnitExists(unit) then
            for index = 1, 80 do
                local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
                if not ok or not readable(aura) then unknown = true; break end
                if not aura then break end
                if not readable(aura.spellId) or not readable(aura.sourceUnit) then
                    unknown = true
                elseif soulAuras[aura.spellId] and (unit == "player" or aura.sourceUnit == "player") then
                    return true
                end
            end
        end
    end
    if unknown then return nil end
    return false
end

-- A pure decision function used by the display and the regression checks.
function Stones.Decide(kind, state)
    if not state.enabled or not state.rank then return nil end
    if kind == "soulstone" and (state.applied ~= false or state.cooldown ~= false) then return nil end
    if state.owned then
        if kind == "healthstone" then return nil end
        return { action = "item", id = state.owned, title = "Apply Soulstone", detail = "Click to protect yourself" }
    end
    if state.unknown then return nil end
    local name = kind == "healthstone" and "Healthstone" or "Soulstone"
    return { action = state.shards and state.shards > 0 and "spell" or nil,
        id = state.rank.spell, icon = state.rank.items[1], title = "Create " .. name,
        detail = state.shards and state.shards > 0 and "Click to create" or "Need a Soul Shard" }
end

local function refreshStyle()
    if not holder or InCombatLockdown() then return end
    local colors = API.Colors()
    for _, button in ipairs(buttons) do
        API.Skin(button.panel, { bgAlpha = 0.35, noBevel = true })
        button.title:SetFont(API.Font(), 12, "OUTLINE")
        button.title:SetTextColor(unpack(colors.TEXT))
    end
    if petMenu then
        API.Skin(petMenu, { window = true })
        for _, row in ipairs(petRows) do
            API.Skin(row, { bgAlpha = 0.35, noBevel = true })
            row.title:SetFont(API.Font(), 12, "OUTLINE")
            row.title:SetTextColor(unpack(colors.TEXT))
        end
    end
end

local function makeButton(kind)
    local panel = CreateFrame("Frame", nil, holder)
    panel:SetSize(WIDTH, HEIGHT)
    panel:EnableMouse(false)
    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local title = API.Text(panel, "body", "LEFT")
    title:SetPoint("LEFT", 32, 0)
    local button = { panel = panel, title = title, icon = icon,
        label = kind == "healthstone" and "Healthstone" or (kind == "pet" and "Pet" or "Soulstone") }
    local click = CreateFrame("Button", "DaylightStones_" .. kind, panel,
        kind ~= "pet" and "SecureActionButtonTemplate" or nil)
    click:SetAllPoints(panel)
    click:SetFrameLevel(panel:GetFrameLevel() + 1)
    if kind == "pet" then
        click:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        click:SetScript("OnClick", function()
            if InCombatLockdown() or button.sample then return end
            if petMenu:IsShown() then petMenu:Hide() else petMenu:Show() end
        end)
    else
        click:RegisterForClicks("AnyUp", "AnyDown")
    end
    click:SetScript("OnEnter", function()
        GameTooltip:SetOwner(click, "ANCHOR_RIGHT")
        GameTooltip:SetText(button.actionTitle)
        GameTooltip:AddLine(button.actionDetail, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    click:SetScript("OnLeave", function() GameTooltip:Hide() end)
    click:SetScript("PostClick", function() Stones.Queue() end)
    panel:Hide()
    button.click = click
    return button
end

local function makePetMenu()
    petMenu = CreateFrame("Frame", "DaylightStonesPetMenu", holder)
    petMenu:SetSize(184, 30)
    petMenu:SetPoint("BOTTOM", buttons[3].panel, "TOP", 0, 8)
    petMenu:SetFrameLevel(holder:GetFrameLevel() + 5)
    petMenu:EnableMouse(true)
    petMenu:SetClampedToScreen(true)
    petRows = {}
    for i, pet in ipairs(petSpells) do
        local row = CreateFrame("Button", "DaylightStonesPet_" .. pet.id, petMenu, "SecureActionButtonTemplate")
        row:SetSize(172, 28)
        row:RegisterForClicks("AnyUp", "AnyDown")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.title = API.Text(row, "body", "LEFT")
        row.title:SetPoint("LEFT", 32, 0)
        row:SetScript("OnEnter", function()
            GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            GameTooltip:SetText(row.spellName)
            GameTooltip:AddLine(row.detail, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("PostClick", function() Stones.Queue() end)
        petRows[i] = row
    end
    petMenu:Hide()
end

local function refreshPets(sample, quiet)
    local slot, first = 0, nil
    local shards = count(6265)
    for i, pet in ipairs(petSpells) do
        local row = petRows[i]
        row:SetAttribute("type1", nil)
        row:SetAttribute("spell1", nil)
        if known(pet.id) then
            first = first or pet.id
            slot = slot + 1
            local ready = not pet.shard or (shards and shards > 0)
            local name = C_Spell.GetSpellName and C_Spell.GetSpellName(pet.id)
            row.spellName = name or ("Summon " .. pet.name)
            row.detail = sample and "Preview" or (ready and "Click to summon" or "Need a Soul Shard")
            row.title:SetText(row.spellName)
            row.icon:SetTexture(C_Spell.GetSpellTexture(pet.id))
            row.icon:SetDesaturated(not ready)
            if ready and not sample then
                row:SetAttribute("type1", "spell")
                row:SetAttribute("spell1", pet.id)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", petMenu, "TOPLEFT", 6, -6 - (slot - 1) * 32)
            row:Show()
        else
            row:Hide()
        end
    end
    local height = math.max(1, slot) * 32 + 8
    if petMenu.height ~= height then
        petMenu.height = height
        petMenu:SetSize(184, height)
        API.Skin(petMenu, { window = true })
    end
    local missing = not UnitExists("pet") or UnitIsDeadOrGhost("pet")
    if quiet or not module.db.pet or not first or not missing or sample then petMenu:Hide() end
    if sample then return { action = "petmenu", id = 688, title = "Summon a pet", detail = "Preview" } end
    if not quiet and module.db.pet and first and missing then
        return { action = "petmenu", id = first, title = "Pet missing", detail = "Click to choose a pet to summon" }
    end
end

local function showButton(button, state, slot, sample)
    local click = button.click
    click:SetAttribute("type1", nil)
    click:SetAttribute("spell1", nil)
    click:SetAttribute("macrotext1", nil)
    if not state then button.panel:Hide(); return end
    if not sample then
        if state.action == "spell" then
            click:SetAttribute("type1", "spell")
            click:SetAttribute("spell1", state.id)
        elseif state.action == "item" then
            local target = module.db.soulTarget == "target" and "[help,nodead]" or "[@player]"
            click:SetAttribute("type1", "macro")
            click:SetAttribute("macrotext1", "/use " .. target .. " item:" .. state.id .. "; [@player] item:" .. state.id)
        end
    end
    if sample then state.detail = "Preview" end
    button.sample = sample
    button.title:SetText(button.label)
    button.actionTitle = state.title
    button.actionDetail = state.detail
    if state.action == "item" and module.db.soulTarget == "target" and not sample then
        button.actionDetail = "Click: friendly target, or yourself"
    end
    button.icon:SetTexture(state.icon and C_Item.GetItemIconByID(state.icon) or
        (state.action == "item" and C_Item.GetItemIconByID(state.id) or C_Spell.GetSpellTexture(state.id)))
    button.icon:SetDesaturated(not sample and state.action == nil)
    button.panel:ClearAllPoints()
    button.panel:SetPoint("TOPLEFT", holder, "TOPLEFT", (slot - 1) * (WIDTH + GAP), 0)
    button.panel:Show()
end

function Stones.Refresh()
    if InCombatLockdown() or not module then return end
    if not holder then build() end
    local db = module.db
    local sample = preview or API.IsUnlocked() or
        (DUI.testMode and DUI.TestPartShown("plugin." .. ADDON .. ".reminders"))
    local _, class = UnitClass("player")
    local quiet = class ~= "WARLOCK" or not db.enabled or UnitIsDeadOrGhost("player") or
        IsMounted() or UnitOnTaxi("player") or (db.muteResting and IsResting())
    local states = {}
    states[3] = refreshPets(sample, quiet)
    if sample then
        states[1] = { action = "spell", id = 6201, title = "Create Healthstone" }
        states[2] = { action = "spell", id = 693, title = "Create Soulstone" }
    elseif not quiet then
        local shards = count(6265)
        local rank, item, unknown = readStone(ranks.healthstone)
        states[1] = Stones.Decide("healthstone", { enabled = db.healthstone, rank = rank, owned = item,
            unknown = unknown, shards = shards })
        rank, item, unknown = readStone(ranks.soulstone)
        local applied, cooldown = false, false
        local hardcore = C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive()
        if db.soulstone and rank and hardcore ~= true then
            applied = soulApplied()
            cooldown = coolingDown(item or rank.items[1])
            states[2] = Stones.Decide("soulstone", { enabled = true, rank = rank, owned = item,
                unknown = unknown, shards = shards, applied = applied, cooldown = cooldown })
        end
    end
    local slot = 0
    for i = 1, 3 do
        if states[i] then slot = slot + 1 end
        showButton(buttons[i], states[i], slot, sample)
    end
    holder:SetSize(math.max(WIDTH, slot * (WIDTH + GAP) - GAP), HEIGHT)
    holder:SetScale(db.scale)
end

function Stones.Queue()
    if queued then return end
    queued = true
    C_Timer.After(0.15, function() queued = false; Stones.Refresh() end)
end

DUI:RegisterPlugin(ADDON, { needs = { 1, 8 }, short = "Stones",
    blurb = "Clickable stone reminders for your warlock." })
me = API.For(ADDON)

-- Bar 1's top is not the top of a stacked layout. Measure the adjoining
-- visible bars in UIParent units, including bars with their own scale.
function Stones.DefaultPosition()
    local main = API.GetActionBar("main")
    if not main or not main:IsShown() or not main:GetTop() then
        return { "BOTTOM", UIParent, "BOTTOM", 0, 140 }
    end
    local function bounds(frame)
        if not frame or not frame:IsShown() then return end
        local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
        if not left or not right or not bottom or not top then return end
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return left * scale, right * scale, bottom * scale, top * scale
    end
    local left, right, _, top = bounds(main)
    if not left then return { "BOTTOM", UIParent, "BOTTOM", 0, 140 } end
    local center = (left + right) / 2
    local halfWidth = (WIDTH * 3 + GAP * 2) * (module and module.db.scale or 1) / 2
    local bars = {}
    for i = 1, 8 do bars[#bars + 1] = API.GetActionBar(i) or false end
    for _, key in ipairs({ "pet", "stance", "possess", "totem" }) do
        bars[#bars + 1] = API.GetActionBar(key) or false
    end
    -- Revisit the list so the result does not depend on the bars' numbering.
    for _ = 1, #bars do
        local previous = top
        for _, bar in ipairs(bars) do
            local l, r, b, t = bounds(bar)
            if l and r > center - halfWidth and l < center + halfWidth and
                b <= top + 24 and t > top then top = t end
        end
        if top == previous then break end
    end
    return { "BOTTOM", UIParent, "BOTTOMLEFT", center, top + 14 }
end

build = function()
    holder = CreateFrame("Frame", "DaylightStonesReminders", UIParent, "SecureHandlerStateTemplate")
    holder:SetSize(WIDTH * 3 + GAP * 2, HEIGHT)
    holder:SetPoint(unpack(Stones.DefaultPosition()))
    holder:SetClampedToScreen(true)
    buttons = { makeButton("healthstone"), makeButton("soulstone"), makeButton("pet") }
    makePetMenu()
    RegisterStateDriver(holder, "visibility", "[combat][dead][mounted] hide; show")
    me.RegisterMover(holder, "reminders", "Stone reminders", Stones.DefaultPosition)
    me.RegisterTestPart("reminders", "Stone reminders")
    refreshStyle()
end
module = DUI:RegisterModule(ADDON, {
    plugin = ADDON, label = "Stone Reminders",
    defaults = { enabled = true, healthstone = true, soulstone = true, soulTarget = "self", muteResting = false, scale = 1, pet = true },
    options = { pages = { { id = "main", label = "Stone Reminders",
        desc = "Click a reminder to create a missing stone or apply a ready Soulstone. Reminders rest during combat and travel.",
        groups = { { label = "Reminders", items = {
            { type = "toggle", key = "enabled", label = "Enable reminders" },
            { type = "toggle", key = "healthstone", label = "Healthstone" },
            { type = "toggle", key = "soulstone", label = "Soulstone" },
            { type = "dropdown", key = "soulTarget", label = "Apply Soulstone to",
                values = { self = "Yourself", target = "Friendly target, otherwise yourself" } },
            { type = "toggle", key = "muteResting", label = "Mute in towns and inns" },
            { type = "slider", key = "scale", label = "Size", min = 0.75, max = 1.5, step = 0.05 },
            { type = "button", label = "Preview reminders", text = "Show / hide sample",
                func = function() preview = not preview; Stones.Refresh() end },
            { type = "button", label = "Position", text = "Move reminders",
                func = function() if not InCombatLockdown() then DUI.Movers.Unlock() end end },
            { type = "toggle", key = "pet", label = "Pet button when missing" },
        } } } } } },
    OnEnable = function(self)
        module = self
        Stones.Queue()
    end,
    OnSettingsChanged = function() refreshStyle(); Stones.Queue() end,
    OnStyleChanged = function() refreshStyle() end,
})

me.On("UnlockChanged", Stones.Queue)
me.On("TestModeChanged", Stones.Queue)
me.On("Login", Stones.Queue)
local events = CreateFrame("Frame")
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "SPELL_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED",
    "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_UNGHOST",
    "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED", "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_PET", "UNIT_HEALTH", "PET_BAR_UPDATE", "PLAYER_ALIVE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_SPELLCAST_SUCCEEDED" and unit ~= "player" then return end
    if event == "UNIT_HEALTH" and unit ~= "pet" then return end
    if event == "PLAYER_REGEN_ENABLED" and petMenu then petMenu:Hide() end
    Stones.Queue()
end)
events:SetScript("OnUpdate", function(_, elapsed)
    events.elapsed = (events.elapsed or 0) + elapsed
    if events.elapsed < 2 then return end
    events.elapsed = 0
    Stones.Queue()
end)

return Stones
