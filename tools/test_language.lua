-- Run from the repository root with LuaJIT. Checks every isSpanish() copy
-- against the same settings and environment, without loading the apps.
local settings = {}
G_reader_settings = {
    readSetting=function(self,k) return settings[k] end,
}
local env = {}
local getenv = os.getenv
os.getenv = function(k) return env[k] end

local helpers = {}
local list = assert(io.popen("ls -1 *.koplugin/*.lua"))
for file in list:lines() do
    local f = assert(io.open(file))
    local src = f:read("*a")
    f:close()
    local body = src:match("local function isSpanish%(%).-\nend")
    if body then
        helpers[file] = assert(loadstring(body.."\nreturn isSpanish", file))()
    elseif src:find("isSpanish") and not src:find("isSpanish%s*=") then
        error(file..": uses isSpanish() but the helper was not found")
    end
end
list:close()
assert(next(helpers), "no isSpanish() helpers found")

local function check(case, kapps, language, lang, expected)
    settings = {kapps_language=kapps, language=language}
    -- koreader.sh always exports LC_ALL=en_US.UTF-8; it must not win over LANG.
    env = {LANG=lang, LC_ALL="en_US.UTF-8"}
    for file, isSpanish in pairs(helpers) do
        assert(isSpanish() == expected, file..": "..case)
    end
end

-- Explicit K-Apps choice wins over KOReader and the device.
check("kapps_language es", "es", "en", "en_US.utf8", true)
check("kapps_language en", "en", "es", "es_ES.utf8", false)
-- "auto" (or unset) follows KOReader's language setting.
check("language es", "auto", "es", "en_US.utf8", true)
check("language en", nil, "en", "es_ES.utf8", false)
-- No language setting: the device language in LANG, as SimpleUI does.
check("LANG es_ES", "auto", nil, "es_ES.utf8", true)
check("LANG es_ES, unset kapps_language", nil, nil, "es_ES.utf8", true)
check("LANG en_US", "auto", nil, "en_US.utf8", false)
check("no LANG", nil, nil, nil, false)

os.getenv = getenv
local n = 0
for _ in pairs(helpers) do n = n + 1 end
print("language tests passed ("..n.." helpers)")
