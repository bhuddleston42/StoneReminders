-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "1.4.1"},
    {"heading", "New"},
    {"item", "Open What's New in settings to read recent changes in game."},
    {"version", "1.4.0"},
    {"item", "Save named profiles for reminders, targeting and scale. Share future changes or copy settings once."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Stone Reminders for Daylight", notes)
end
