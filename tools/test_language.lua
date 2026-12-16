-- Run from the repository root with LuaJIT. Checks every isSpanish() copy
-- against the same settings and environment, without loading the apps.
local settings = {}
G_reader_settings = {
    readSetting=function(self,k) return settings[k] end,
}
local gettext = {current_lang="C"}
package.loaded.gettext = gettext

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

local function check(case, kapps, language, current, expected)
    settings = {kapps_language=kapps, language=language}
    gettext.current_lang = current
    for file, isSpanish in pairs(helpers) do
        assert(isSpanish() == expected, file..": "..case)
    end
end

-- Explicit K-Apps choice wins over KOReader.
check("kapps_language es", "es", "en", "en_GB", true)
check("kapps_language en", "en", "es", "es_ES", false)
-- "auto" (or unset) follows KOReader's language setting.
check("language es", "auto", "es", "C", true)
check("language en", nil, "en", "es_ES", false)
-- No language setting: KOReader took it from LANG=es_ES.utf8.
check("gettext es_ES", "auto", nil, "es_ES", true)
check("gettext es_ES, unset kapps_language", nil, nil, "es_ES", true)
check("gettext C", "auto", nil, "C", false)
check("no gettext language", nil, nil, nil, false)

local n = 0
for _ in pairs(helpers) do n = n + 1 end
print("language tests passed ("..n.." helpers)")
