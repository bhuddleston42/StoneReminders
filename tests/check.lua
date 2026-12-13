local frames, timers, listeners = {}, {}, {}
local combat, mounted, resting, hardcore = true, false, false, false
local petPresent, petDead = false, false
local targetDead, playerDead = false, false
local bag, spells, auras = { [6265] = 3 }, { [6202] = true, [20752] = true }, {}
local cooldown, now = 0, 100
local testCount = 0
local secure = false
local function check(value, message)
    assert(value, message)
    testCount = testCount + 1
end
local function noCombat()
    assert(not combat or secure, "Protected frame changed insecurely in combat")
end
local function region()
    return {
        SetSize = function() end, SetPoint = function() end, SetTexCoord = function() end,
        SetTexture = function(self, texture) self.texture = texture end,
        SetDesaturated = function() end, SetFont = function() end, SetTextColor = function() end,
        SetText = function(self, text) self.text = text end,
        GetText = function(self) return self.text end,
    }
end
function CreateFrame(_, name, parent, template)
    local frame = { scripts = {}, attributes = {}, refs = {}, parent = parent, shown = true, template = template }
    function frame:SetSize() noCombat() end
    function frame:SetPoint(...) noCombat(); self.point = {...} end
    function frame:ClearAllPoints() noCombat() end
    function frame:SetAllPoints() noCombat() end
    function frame:SetScale() noCombat() end
    function frame:SetClampedToScreen() end
    function frame:EnableMouse() end
    function frame:RegisterForClicks(...) self.clicks = {...} end
    function frame:GetFrameLevel() return 1 end
    function frame:SetFrameLevel() end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:RegisterEvent() end
    function frame:CreateTexture() return region() end
    function frame:SetAttribute(key, value) noCombat(); self.attributes[key] = value end
    function frame:GetAttribute(key) return self.attributes[key] end
    function frame:GetFrameRef(key) return self.refs[key] end
    function frame:Hide() noCombat(); self.shown = false end
    function frame:Show() noCombat(); self.shown = true end
    function frame:IsShown() return self.shown end
    if name then frames[name] = frame end
    return frame
end
function SecureHandlerSetFrameRef(frame, key, value) noCombat(); frame.refs[key] = value end
local function secureClick(frame)
    assert(frame.template == "SecureHandlerClickTemplate", "Click must use the native secure handler template")
    local env = setmetatable({self=frame}, {__index=_G})
    local fn
    if setfenv then fn=assert(loadstring(frame.attributes._onclick));setfenv(fn,env)
    else fn=assert(load(frame.attributes._onclick,"secure click","t",env)) end
    secure = true
    local ok, message = pcall(fn)
    secure = false
    assert(ok, message)
end
local function driveVisibility(frame)
    local hide = (combat and frame.driver:find("[combat]",1,true)) or
        (mounted and frame.driver:find("[mounted]",1,true)) or
        (targetDead and frame.driver:find("[dead]",1,true)) or
        (playerDead and frame.driver:find("[@player,dead]",1,true))
    secure = true
    if hide then frame:Hide() else frame:Show() end
    secure = false
end
UIParent = {}
function InCombatLockdown() return combat end
function UnitClass() return "Warlock", "WARLOCK" end
function IsPlayerSpell(id) return spells[id] == true end
function UnitIsDeadOrGhost(unit) return (unit == "pet" and petDead) or (unit == "player" and playerDead) end
function IsMounted() return mounted end
function UnitOnTaxi() return false end
function IsResting() return resting end
function IsInRaid() return false end
function IsInGroup() return false end
function UnitExists(unit) return unit == "player" or (unit == "pet" and petPresent) end
function GetTime() return now end
function issecretvalue(value) return type(value) == "table" and value.secret == true end
function RegisterStateDriver(frame, state, driver) frame.driver = driver end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
C_GameRules = { IsHardcoreActive = function() return hardcore end }
C_Item = {
    GetItemCount = function(id) return bag[id] or 0 end,
    GetItemCooldown = function() return 1, cooldown, 1 end,
    GetItemIconByID = function(id) return id end,
}
C_Spell = { GetSpellTexture = function(id) return id end }
C_UnitAuras = { GetAuraDataByIndex = function(_, index) return auras[index] end }
local module
local api = { major = 1 }
function api.For()
    return {
        On = function(event, callback) listeners[event] = callback end,
        RegisterMover = function(frame) frame.mover = true end,
        RegisterTestPart = function() end,
    }
end
function api.Colors() return { TEXT = {1,1,1}, LABEL = {1,1,1} } end
function api.Font() return "font" end
function api.Skin() noCombat() end
function api.Text() return region() end
function api.Button(parent) return CreateFrame("Button", nil, parent) end
function api.MainButton() noCombat() end
function api.IsUnlocked() return false end
function api.GetActionBar() return nil end
DaylightUI = { API = api, Movers = { Unlock = function() end }, TestPartShown = function() return false end }
function DaylightUI:RegisterPlugin() end
function DaylightUI:RegisterModule(_, spec)
    module = spec
    spec.db = spec.defaults
    return spec
end
unpack = unpack or table.unpack
local ns = {}
assert((loadstring or load)(TABLE_SOURCE))("DaylightStones", ns)
local plugin = assert((loadstring or load)(ADDON_SOURCE))("DaylightStones", ns)
module:OnEnable()
local function flush()
    local due = timers
    timers = {}
    for _, callback in ipairs(due) do callback() end
end
flush()
check(frames.DaylightStonesReminders == nil, "Combat load must defer protected creation")
combat = false
plugin.Refresh()
local hs, ss = frames.DaylightStones_healthstone, frames.DaylightStones_soulstone
local pet, menu = frames.DaylightStones_pet, frames.DaylightStonesPetMenu
check(not pet.parent.shown, "Pet button waits until a summon spell is learned")
check(hs.attributes.type1 == "spell" and hs.attributes.spell1 == 6202, "Healthstone uses highest learned creation rank")
check(ss.attributes.type1 == "spell" and ss.attributes.spell1 == 20752, "Soulstone uses highest learned creation rank")
check(hs.parent.shown and ss.parent.shown, "Missing stones show both reminders")
check(not frames.DaylightStonesReminders.driver:find("combat", 1, true), "Reminders must not hide when combat begins")
bag[5512] = 1
plugin.Refresh()
check(not hs.parent.shown, "Any Healthstone rank satisfies reminder")
bag[16892] = 1
plugin.Refresh()
check(ss.attributes.type1 == "macro" and ss.attributes.macrotext1:find("[@player] item:16892", 1, true), "Soulstone click applies to self")
module.db.soulTarget = "target"
plugin.Refresh()
check(ss.attributes.macrotext1 == "/use [help,nodead] item:16892; [@player] item:16892", "Friendly-target mode falls back to self")
auras[1] = {spellId = 20762, sourceUnit = "player"}
plugin.Refresh()
check(not ss.parent.shown and ss.attributes.type1 == nil, "Applied Soulstone hides reminder and clears action")
auras = {}
cooldown = 1800
plugin.Refresh()
check(not ss.parent.shown, "Soulstone cooldown suppresses apply reminder")
bag[16892] = nil
plugin.Refresh()
check(not ss.parent.shown, "Soulstone cooldown also suppresses create reminder")
cooldown = 0
bag[5512], bag[6265] = nil, nil
plugin.Refresh()
check(hs.parent.shown and hs.attributes.type1 == nil, "No shards retains noncasting reminder")
check(ss.parent.shown and ss.attributes.type1 == nil, "No shards also blocks Soulstone creation")
bag[6265] = 2
plugin.Refresh()
check(hs.attributes.spell1 == 6202 and ss.attributes.spell1 == 20752, "Getting a shard enables creation")
mounted = true
plugin.Refresh()
check(not hs.parent.shown and not ss.parent.shown, "Mounted reminders are quiet")
mounted = false
resting, module.db.muteResting = true, true
plugin.Refresh()
check(not hs.parent.shown, "Resting preference is respected")
resting, hardcore = false, true
plugin.Refresh()
check(hs.parent.shown and not ss.parent.shown, "Hardcore suppresses Soulstone only")
hardcore = false
module.db.enabled = false
plugin.Refresh()
check(not hs.parent.shown, "Master switch hides reminders")
module.db.enabled = true
plugin.Refresh()
combat = true
plugin.Refresh()
check(hs.parent.shown, "Combat refresh writes no protected frames; state driver controls visibility")
combat = false
local sampleButton
for _, option in ipairs(module.options.pages[1].groups[1].items) do
    if option.label == "Preview reminders" then sampleButton = option end
end
sampleButton.func()
check(hs.parent.shown and ss.parent.shown and hs.attributes.type1 == nil and ss.attributes.type1 == nil,
    "Preview has no spell or item actions")
sampleButton.func()
check(hs.attributes.type1 == "spell", "Leaving preview restores real action")
local secret = { secret = true }
check(plugin.Decide("healthstone", { enabled = true, rank = {spell = 6201, items = {5512}}, unknown = true }) == nil,
    "Unknown bag state does not invent a missing stone")
auras = { secret }
plugin.Refresh()
check(not ss.parent.shown, "Unreadable aura data does not invent a missing Soulstone")

spells[688], spells[697] = true, true
plugin.Refresh()
local imp, voidwalker = frames.DaylightStonesPet_688, frames.DaylightStonesPet_697
check(pet.parent.shown and not menu.shown, "Missing pet shows a closed pet picker")
check(imp.shown and voidwalker.shown and not frames.DaylightStonesPet_691.shown,
    "Picker lists learned pets only")
check(imp.attributes.type1 == "spell" and imp.attributes.spell1 == 688 and
    voidwalker.attributes.spell1 == 697, "Pet choices cast their own summoning spells")
secureClick(pet)
check(menu.shown, "Clicking Pet opens the summon popup")
secureClick(pet)
check(not menu.shown, "Clicking Pet again closes the popup")
bag[6265] = 0
plugin.Refresh()
check(imp.attributes.type1 == "spell" and voidwalker.attributes.type1 == nil,
    "Imp stays available without shards; shard summons are disabled")
secureClick(pet)
petPresent = true
plugin.Refresh()
check(not pet.parent.shown and not menu.shown, "Summoned living pet hides button and popup")
petDead = true
plugin.Refresh()
check(pet.parent.shown, "Dead pet brings summon picker back")
petPresent, petDead = false, false
mounted = true
plugin.Refresh()
check(not pet.parent.shown and not menu.shown, "Pet picker is quiet while mounted")
mounted = false
module.db.pet = false
plugin.Refresh()
check(not pet.parent.shown, "Pet picker has its own off switch")
module.db.pet = true
module.db.enabled = false
plugin.Refresh()
check(not pet.parent.shown, "Master switch also hides pet picker")
module.db.enabled = true
plugin.Refresh()
combat = true
secureClick(pet)
plugin.Refresh()
check(menu.shown, "A hardware click can securely open the prepared pet menu during combat")
secureClick(pet)
check(not menu.shown, "A second secure click can close the pet menu during combat")
combat = false
sampleButton.func()
check(pet.parent.shown and imp.attributes.type1 == nil, "Preview shows Pet without enabling summon actions")
secureClick(pet)
check(not menu.shown, "Preview pet button cannot open a live summon menu")
sampleButton.func()
check(imp.attributes.type1 == "spell", "Leaving preview restores learned pet summon actions")

local function bar(left, right, bottom, top, scale, shown)
    return {
        GetLeft = function() return left end, GetRight = function() return right end,
        GetBottom = function() return bottom end, GetTop = function() return top end,
        GetEffectiveScale = function() return scale or 1 end,
        IsShown = function() return shown ~= false end,
    }
end
UIParent.GetEffectiveScale = function() return 1 end
check(plugin.DefaultPosition()[5] == 140, "No action bar uses the screen fallback")
local bars = { main = bar(100, 600, 20, 50), [2] = bar(100, 600, 56, 86) }
api.GetActionBar = function(key) return bars[key] end
local position = plugin.DefaultPosition()
check(position[4] == 350 and position[5] == 100, "Two rows place reminders above the upper row")
bars[1], bars[2] = bar(100, 600, 92, 122), bars[2]
check(plugin.DefaultPosition()[5] == 136, "Stack detection works regardless of bar numbering")
bars[1] = nil
bars[2] = bar(50, 300, 28, 43, 2)
check(plugin.DefaultPosition()[5] == 100, "Scaled action bar coordinates use UIParent units")
bars[2] = bar(100, 600, 56, 86, 1, false)
check(plugin.DefaultPosition()[5] == 64, "Hidden bars do not displace reminders")
bars[2] = bar(100, 600, 400, 430)
bars[3] = bar(900, 950, 56, 400)
check(plugin.DefaultPosition()[5] == 64, "Distant and side bars do not displace reminders")
bars.pet = bar(200, 500, 56, 76)
check(plugin.DefaultPosition()[5] == 90, "Pet bar is included in the nearby stack")
module.db.display = "table"
auras = {}
spells[706], petPresent, bag[6265] = true, true, 3
plugin.Refresh()
local toggle = frames.DaylightWarlockTableToggle
check(toggle.parent.shown and not pet.parent.shown and not hs.parent.shown, "Table-only suppresses floating reminders")
secureClick(toggle)
local first = frames.DaylightWarlockTableAction1
check(first.parent.shown and first.attributes.spell1 == 688, "Living pet can be replaced from an opened ring")
check(frames.DaylightWarlockTableAction2.attributes.spell1 == 697, "Known voidwalker available")
module.db.display = "reminders"
plugin.Refresh()
check(not toggle.parent.shown and not first.parent.shown, "Reminders-only collapses and hides table")
check(frames.DaylightStones_armor.attributes.spell1 == 706, "Missing armor gives a direct cast")
auras[1] = {spellId=706,sourceUnit="player"}
module.db.display = "both"
plugin.Refresh()
check(toggle.parent.shown and not frames.DaylightStones_armor.parent.shown, "Both mode retains table after armor applied")
bag[6265] = 0
plugin.Refresh()
check(frames.DaylightWarlockTableAction2.attributes.type1 == nil, "Shard-cost table summon unavailable without shards")
local armor = frames.DaylightStones_armor
auras = {secret}
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
plugin.Refresh()
local dock = armor.parent.point[2]
check(armor.parent.shown and armor.attributes.spell1 == 706 and dock.point[2] == toggle and dock.point[5] == 29,
    "Removing armor exposes the recast directly above the closed shard button despite an unrelated restricted aura")
secureClick(toggle)
check(dock.point[5] > 52, "Opening table clears the top spell button")
C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 706 then return {spellId=id} end end
plugin.Refresh()
check(not armor.parent.shown and armor.attributes.type1 == nil, "Recasting armor removes the docked action")
local fire = frames.DaylightStones_firestone
local imbue
GetWeaponEnchantInfo = function() return imbue end
plugin.Refresh()
check(not fire.parent.shown, "Untrained Firestone does not prompt")
spells[6366], bag[6265] = true, 1
plugin.Refresh()
check(fire.parent.shown and fire.attributes.spell1 == 6366 and fire.parent.point[2] == dock, "Missing Firestone can be conjured above the table")
bag[6265] = 0
plugin.Refresh()
check(fire.parent.shown and not fire.attributes.type1, "Shard shortage disables conjuring")
bag[1254] = 1
plugin.Refresh()
check(fire.attributes.type1 == "item" and fire.attributes.item1 == "item:1254" and fire.attributes["target-slot"] == 16, "Carried Firestone applies to main hand without a shard")
imbue, bag[1254] = true, nil
plugin.Refresh()
check(not fire.parent.shown and not fire.attributes.item1, "Applied imbue hides and clears action")
imbue = secret
plugin.Refresh()
check(not fire.parent.shown, "Unreadable imbue does not produce advice")
module.db.display, module.db.enabled = "both", true
resting, mounted, petPresent, petDead = false, false, false, false
spells[688], spells[697], bag[6265] = true, true, 3
plugin.Refresh()
local tableRoot, reminderRoot = frames.DaylightWarlockTable, frames.DaylightStonesReminders
local ring = toggle:GetFrameRef("ring")
if ring:IsShown() then secureClick(toggle) end
check(not tableRoot.driver:find("[combat]",1,true) and not reminderRoot.driver:find("[combat]",1,true), "Both roots remain available in combat")
check(toggle.template=="SecureHandlerClickTemplate" and not toggle.scripts.OnClick, "Table toggle retains the template's secure click handler")
local prepared = first.attributes.spell1
combat = true
driveVisibility(tableRoot);driveVisibility(reminderRoot)
plugin.Refresh()
check(tableRoot.shown and reminderRoot.shown, "Entering combat does not remove either control surface")
secureClick(toggle)
check(ring.shown and dock.point[5] > 52, "Closed table opens and safely moves its reminder dock during combat")
check(first.attributes.spell1==prepared and first.shown, "Preconfigured action is still exposed without rewriting its attributes")
plugin.Refresh()
check(ring.shown, "Combat refresh cannot collapse the opened ring")
secureClick(toggle)
check(not ring.shown and dock.point[5]==29, "Open table closes and restores its reminder dock during combat")
secureClick(toggle)
check(ring.shown, "Combat table can be reopened repeatedly")
secureClick(pet)
check(menu.shown and frames.DaylightStonesPet_688.attributes.spell1==688, "Missing-pet reminder exposes its prepared summon actions in combat")
secureClick(pet)
combat=false
plugin.Refresh()
check(ring.shown, "Leaving combat preserves the user's expanded table")
mounted=true;driveVisibility(tableRoot);driveVisibility(reminderRoot)
check(not tableRoot.shown and not reminderRoot.shown, "Existing mounted visibility remains intact")
mounted=false;driveVisibility(tableRoot);driveVisibility(reminderRoot)
check(tableRoot.shown and reminderRoot.shown, "Dismount restores both roots")
-- A plain [dead] condition addresses the target, not the player. Reproduce a
-- kill with the corpse still selected, including repeated out-of-combat scans.
combat, targetDead, playerDead = true, false, false
driveVisibility(tableRoot);driveVisibility(reminderRoot)
combat, targetDead = false, true
driveVisibility(tableRoot);driveVisibility(reminderRoot)
plugin.Refresh()
check(tableRoot.shown and reminderRoot.shown, "Defeated target must not hide either root after combat")
for _=1,3 do driveVisibility(tableRoot);driveVisibility(reminderRoot);plugin.Refresh() end
check(tableRoot.shown and reminderRoot.shown and toggle.parent.shown and ring.shown, "Keeping a corpse targeted across refreshes preserves the table and expanded ring")
playerDead=true
driveVisibility(tableRoot);driveVisibility(reminderRoot)
check(not tableRoot.shown and not reminderRoot.shown, "Actual player death still hides both roots")
playerDead=false
driveVisibility(tableRoot);driveVisibility(reminderRoot);plugin.Refresh()
check(tableRoot.shown and reminderRoot.shown, "Player recovery restores controls even with a dead target selected")
targetDead=false
driveVisibility(tableRoot);driveVisibility(reminderRoot)
check(tableRoot.shown and reminderRoot.shown, "Clearing the corpse target cannot toggle control availability")
print(testCount .. " reminder, layout and secure-action checks passed")
