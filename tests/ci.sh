set -eu
lua5.1 -e 'local function read(path) local file = assert(io.open(path)); local text = assert(file:read("*a")); file:close(); return text end; ADDON_SOURCE = read("Stones.lua"); TABLE_SOURCE = read("WarlockTable.lua")' tests/check.lua
