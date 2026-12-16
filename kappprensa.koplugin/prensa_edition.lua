--[[--
Prensa: builds an EPUB with the front-page stories of a newspaper.

Reads the front-page RSS. If the text in the RSS is short, it downloads the
story page and extracts its paragraphs. It groups stories by section
(first part of the URL) and generates an EPUB with a cover index and a table of
contents by section. Meant to run in a subprocess.
--]]--

local http = require("socket.http")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local ltn12 = require("ltn12")
local socket = require("socket")
local socketutil = require("socketutil")

local M = {}

local ES = require("kappprensa_es")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or (package.loaded.gettext or {}).current_lang or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate an English source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return ES[s] or s end
    return s
end

M.CATEGORIES = { "News", "Gaming", "Celebrity & fashion", "Tech", "Science", "Motoring", "Cooking" }

M.PAPERS = {
    { id = "elpais", name = "El País", category = "News", feed = "https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/portada" },
    { id = "elmundo", name = "El Mundo", category = "News", feed = "https://e00-elmundo.uecdn.es/elmundo/rss/portada.xml" },
    { id = "abc", name = "ABC", category = "News", feed = "https://www.abc.es/rss/2.0/portada/" },
    { id = "lavanguardia", name = "La Vanguardia", category = "News", feed = "https://www.lavanguardia.com/rss/home.xml" },
    { id = "20minutos", name = "20minutos", category = "News", feed = "https://www.20minutos.es/rss/" },
    { id = "hobbyconsolas", name = "HobbyConsolas", category = "Gaming", feed = "https://www.hobbyconsolas.com/rss" },
    { id = "3djuegos", name = "3DJuegos", category = "Gaming", feed = "https://www.3djuegos.com/feedburner.xml" },
    { id = "hola", name = "¡HOLA!", category = "Celebrity & fashion", feed = "https://www.hola.com/feeds/rss/es/any/any/50.xml" },
    { id = "diezminutos", name = "Diez Minutos", category = "Celebrity & fashion", feed = "https://www.diezminutos.es/rss/all.xml" },
    { id = "vogue", name = "Vogue España", category = "Celebrity & fashion", feed = "https://www.vogue.es/feed/rss" },
    { id = "elle", name = "Elle España", category = "Celebrity & fashion", feed = "https://www.elle.com/es/rss/all.xml" },
    { id = "xataka", name = "Xataka", category = "Tech", feed = "https://www.xataka.com/feedburner.xml" },
    { id = "genbeta", name = "Genbeta", category = "Tech", feed = "https://www.genbeta.com/feedburner.xml" },
    { id = "muyinteresante", name = "Muy Interesante", category = "Science", feed = "https://www.muyinteresante.com/feed/" },
    { id = "motorpasion", name = "Motorpasión", category = "Motoring", feed = "https://www.motorpasion.com/feedburner.xml" },
    { id = "directoalpaladar", name = "Directo al Paladar", category = "Cooking", feed = "https://www.directoalpaladar.com/feedburner.xml" },
}

function M.paper(id)
    for _k, p in ipairs(M.PAPERS) do
        if p.id == id then return p end
    end
end

local USER_AGENT = "Mozilla/5.0 (Linux; Kindle) KOReader Prensa"
local MAX_IMAGES = 4           -- per story
local IMG_MAX_W, IMG_MAX_H = 560, 640
local FULL_TEXT_CHARS = 1200   -- with less text in the RSS, the page is downloaded
local MIN_PARAGRAPH = 60

local DAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local MONTHS = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
    "agosto", "septiembre", "octubre", "noviembre", "diciembre" }
local DAYS_EN = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS_EN = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }

local SECTION_NAMES = {
    espana = "Spain", nacional = "National", internacional = "International",
    economia = "Economy", opinion = "Opinion", deportes = "Sports",
    cultura = "Culture", sociedad = "Society", tecnologia = "Tech",
    ciencia = "Science", salud = "Health", television = "TV",
    gente = "People", motor = "Motoring", ["local"] = "Local", politica = "Politics",
    vida = "Life", estilo = "Style", madrid = "Madrid", catalunya = "Catalonia",
    cronica = "Chronicle", ["la-vanguardia"] = "La Vanguardia", mundo = "World",
}

-- ── Network ────────────────────────────────────────────────────────────────

local function fetch(url)
    local sink = {}
    socketutil:set_timeout(10, 30)
    local code, headers = socket.skip(1, http.request{
        url = url,
        method = "GET",
        sink = ltn12.sink.table(sink),
        headers = { ["user-agent"] = USER_AGENT, ["accept-language"] = "es-ES,es;q=0.9" },
    })
    socketutil:reset_timeout()
    if type(code) ~= "number" or code >= 400 or not headers then
        return nil, tostring(code)
    end
    return table.concat(sink)
end

-- ── Text ───────────────────────────────────────────────────────────────────

local ENTITIES = {
    amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " ",
    aacute = "á", eacute = "é", iacute = "í", oacute = "ó", uacute = "ú",
    Aacute = "Á", Eacute = "É", Iacute = "Í", Oacute = "Ó", Uacute = "Ú",
    ntilde = "ñ", Ntilde = "Ñ", uuml = "ü", Uuml = "Ü", iexcl = "¡", iquest = "¿",
    laquo = "«", raquo = "»", ldquo = "“", rdquo = "”", lsquo = "‘", rsquo = "’",
    mdash = "—", ndash = "–", hellip = "…", middot = "·", ordf = "ª", ordm = "º",
    euro = "€", deg = "°", ccedil = "ç", Ccedil = "Ç", agrave = "à", egrave = "è",
    ograve = "ò", iuml = "ï", bull = "•", copy = "©", reg = "®", shy = "",
}

local function utf8char(n)
    if n < 0x80 then return string.char(n)
    elseif n < 0x800 then
        return string.char(0xC0 + math.floor(n / 0x40), 0x80 + n % 0x40)
    elseif n < 0x10000 then
        return string.char(0xE0 + math.floor(n / 0x1000), 0x80 + math.floor(n / 0x40) % 0x40, 0x80 + n % 0x40)
    end
    return string.char(0xF0 + math.floor(n / 0x40000), 0x80 + math.floor(n / 0x1000) % 0x40,
        0x80 + math.floor(n / 0x40) % 0x40, 0x80 + n % 0x40)
end

-- Windows-1252 bytes 0x80-0x9F and the ISO-8859-15 changes that matter.
local CP1252 = { [0x80] = 0x20AC, [0x85] = 0x2026, [0x91] = 0x2018, [0x92] = 0x2019,
    [0x93] = 0x201C, [0x94] = 0x201D, [0x96] = 0x2013, [0x97] = 0x2014, [0x95] = 0x2022 }

local function toUtf8(s, charset)
    charset = (charset or ""):lower()
    if not (charset:find("8859") or charset:find("1252") or charset:find("latin")) then return s end
    local latin9 = charset:find("8859%-15") ~= nil
    return (s:gsub("[\128-\255]", function(c)
        local b = c:byte()
        if latin9 and b == 0xA4 then return utf8char(0x20AC) end
        return utf8char(CP1252[b] or b)
    end))
end

local function pageCharset(html)
    return html:sub(1, 4000):match("[Cc][Hh][Aa][Rr][Ss][Ee][Tt]=[\"']?([%w%-_]+)")
end

local function decodeEntities(s)
    s = s:gsub("&#[xX](%x+);", function(h) return utf8char(tonumber(h, 16)) end)
    s = s:gsub("&#(%d+);", function(d) return utf8char(tonumber(d)) end)
    s = s:gsub("&(%a+);", function(n) return ENTITIES[n] end)
    return s
end

local function stripTags(s)
    s = s:gsub("<!%[CDATA%[(.-)%]%]>", "%1")
    s = s:gsub("<[^>]*>", "")
    s = decodeEntities(s)
    s = s:gsub("%s+", " ")
    return (s:gsub("^ ", ""):gsub(" $", ""))
end

local function escape(s)
    return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

-- Returns the paragraphs of an HTML chunk (or the whole text if there is no <p>).
-- Real URL of an <img> tag (sites often load it late with data-src).
local function imgSrc(tag_html)
    for _k, attr in ipairs{ "data%-src", "data%-original", "data%-lazy%-src", "src" } do
        local v = tag_html:match("%s" .. attr .. '%s*=%s*"([^"]+)"') or tag_html:match("%s" .. attr .. "%s*=%s*'([^']+)'")
        if v and not v:find("^data:") then return decodeEntities(v) end
    end
    local set = tag_html:match('%ssrcset%s*=%s*"([^"]+)"')
    if set then
        local last
        for u in set:gmatch("([^%s,]+)%s+%d+[wx]") do last = u end
        if last then return decodeEntities(last) end
    end
end

local function absolute(url, base)
    if not url then return end
    if url:find("^https?://") then return url end
    if url:find("^//") then return "https:" .. url end
    local origin = base and base:match("^(https?://[^/]+)")
    if origin and url:find("^/") then return origin .. url end
end

local function isImage(b) return type(b) == "table" end

-- Paragraphs and images in the order they appear.
local function paragraphs(html, min_len, base)
    local out, seen, pos = {}, {}, 1
    local function addImg(t)
        local u = absolute(imgSrc(t), base)
        if u and not seen[u] and not u:lower():find("%.svg") then
            seen[u] = true
            out[#out + 1] = { img = u }
        end
    end
    while true do
        local ps, pe = html:find("<[pP][%s>].-</[pP]>", pos)
        local is, ie = html:find("<img%s[^>]*>", pos)
        if not ps and not is then break end
        if is and (not ps or is < ps) then
            addImg(html:sub(is, ie)); pos = ie + 1
        else
            local p = html:sub(ps, pe)
            for t in p:gmatch("<img%s[^>]*>") do addImg(t) end
            local t = stripTags(p)
            if #t >= (min_len or 1) then out[#out + 1] = t end
            pos = pe + 1
        end
    end
    local has_text = false
    for _k, b in ipairs(out) do if not isImage(b) then has_text = true break end end
    if not has_text then
        local t = stripTags(html)
        if #t > 0 then out[#out + 1] = t end
    end
    return out
end

M.escape = escape

local function textCount(list)
    local n = 0
    for _k, b in ipairs(list) do if not isImage(b) then n = n + 1 end end
    return n
end

local function totalLength(list)
    local n = 0
    for _k, p in ipairs(list) do if not isImage(p) then n = n + #p end end
    return n
end

-- Extracts the body of a story: the <article> block with the most text in
-- long paragraphs; if there is no <article>, the whole page.
local function extractArticle(html, base)
    html = toUtf8(html, pageCharset(html))
    local lead = html:match('<meta[^>]+property="og:image"[^>]+content="([^"]+)"')
        or html:match('<meta[^>]+content="([^"]+)"[^>]+property="og:image"')
    html = html:gsub("<script.-</script>", ""):gsub("<style.-</style>", ""):gsub("<noscript.-</noscript>", "")
    local best, best_len = nil, 0
    for block in html:gmatch("<article[%s>].-</article>") do
        local ps = paragraphs(block, MIN_PARAGRAPH, base)
        local len = totalLength(ps)
        if len > best_len then best, best_len = ps, len end
    end
    if not best then
        best = paragraphs(html, MIN_PARAGRAPH, base)
        -- Without <article>, images from the whole page are mostly ads.
        for i = #best, 1, -1 do if isImage(best[i]) then table.remove(best, i) end end
    end
    return best, absolute(lead and decodeEntities(lead), base)
end

-- ── RSS ───────────────────────────────────────────────────────────────────

local function tag(item, name)
    local v = item:match("<" .. name .. "[^>]*>(.-)</" .. name .. ">")
    if not v then return nil end
    return (v:gsub("^%s*<!%[CDATA%[", ""):gsub("%]%]>%s*$", ""))
end

local function parseFeed(xml)
    local items = {}
    for item in xml:gmatch("<item[%s>].-</item>") do
        local link = tag(item, "link")
        local title = tag(item, "title")
        if link and title then
            local body = tag(item, "content:encoded") or tag(item, "description") or ""
            -- Some RSS feeds (El País) carry escaped HTML: &lt;p&gt;…
            if not body:find("<%a") and body:find("&lt;%a") then body = decodeEntities(body) end
            local lead = item:match('<media:content[^>]-url="([^"]+)"[^>]-medium="image"')
                or item:match('<media:content[^>]-medium="image"[^>]-url="([^"]+)"')
                or item:match('<media:content[^>]-url="([^"]+%.jpe?g[^"]*)"')
                or item:match('<media:thumbnail[^>]-url="([^"]+)"')
                or item:match('<enclosure[^>]-url="([^"]+)"[^>]-type="image/')
                or item:match('<enclosure[^>]-type="image/[^"]*"[^>]-url="([^"]+)"')
            items[#items + 1] = {
                title = stripTags(title),
                link = stripTags(link),
                body = body,
                lead = lead and decodeEntities(lead),
                category = tag(item, "category"),
            }
        end
    end
    return items
end

local SKIP_SEGMENTS = { es = true, ["es-es"] = true, uncategorized = true, noticias = true, news = true }

local function sectionOf(url, category)
    category = category and stripTags(category) or ""
    if category ~= "" and not SKIP_SEGMENTS[category:lower()] and #category <= 30 then
        return (category:gsub("^%l", string.upper))
    end
    local seg
    for part in (url:match("^https?://[^/]+(/.*)$") or ""):gmatch("/([^/]+)/") do
        part = part:lower()
        if not SKIP_SEGMENTS[part] and not part:match("^%d") then seg = part; break end
    end
    if not seg then return _("Front page") end
    if SECTION_NAMES[seg] then return _(SECTION_NAMES[seg]) end
    seg = seg:gsub("-", " ")
    return (seg:gsub("^%l", string.upper))
end

-- ── EPUB ───────────────────────────────────────────────────────────────────

local CSS = [[
body { margin: 0 4%; }
h1 { font-size: 1.5em; line-height: 1.2; margin: 0.6em 0 0.3em; }
h2 { font-size: 1.2em; margin: 1.2em 0 0.4em; border-bottom: 1px solid #000; }
p { text-indent: 0; margin: 0 0 0.7em; text-align: justify; }
.meta { font-size: 0.8em; color: #444; margin-bottom: 1.2em; }
.source { font-size: 0.75em; color: #444; margin-top: 1.5em; word-wrap: break-word; }
ul { padding-left: 1em; }
li { margin-bottom: 0.4em; }
.img { text-align: center; margin: 0.4em 0 0.9em; page-break-inside: avoid; }
.img img { max-width: 100%; height: auto; }
]]

local function xhtml(title, body)
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        .. '<!DOCTYPE html>\n<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="' .. (isSpanish() and "es" or "en") .. '"><head>'
        .. '<meta charset="utf-8"/><title>' .. escape(title) .. '</title>'
        .. '<link rel="stylesheet" type="text/css" href="style.css"/></head><body>'
        .. body .. '</body></html>'
end

function M.longDate(t)
    t = t or os.date("*t")
    if not isSpanish() then
        return string.format("%s, %d %s %d", DAYS_EN[t.wday], t.day, MONTHS_EN[t.month], t.year)
    end
    return string.format("%s, %d de %s de %d", DAYS[t.wday], t.day, MONTHS[t.month], t.year)
end

local function writeEpub(path, paper, articles, sections)
    local Archiver = require("ffi/archiver")
    local epub = Archiver.Writer:new{}
    local tmp = path .. ".tmp"
    if not epub:open(tmp, "epub") then return false, _("could not create the file") end
    local mtime = os.time()
    local title = paper.name .. " · " .. M.longDate()

    epub:setZipCompression("store")
    epub:addFileFromMemory("mimetype", "application/epub+zip", mtime)
    epub:setZipCompression("deflate")
    epub:addFileFromMemory("META-INF/container.xml", [[<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>]], mtime)
    epub:addFileFromMemory("OEBPS/style.css", CSS, mtime)

    -- Cover with the index by section.
    local index = { "<h1>" .. escape(paper.name) .. "</h1>",
        '<p class="meta">' .. escape(M.longDate()) .. " · " .. string.format(_("%d stories"), #articles) .. "</p>" }
    for _k, sec in ipairs(sections) do
        index[#index + 1] = "<h2>" .. escape(sec.name) .. "</h2><ul>"
        for _k, a in ipairs(sec.articles) do
            index[#index + 1] = '<li><a href="' .. a.file .. '">' .. escape(a.title) .. "</a></li>"
        end
        index[#index + 1] = "</ul>"
    end
    epub:addFileFromMemory("OEBPS/index.xhtml", xhtml(title, table.concat(index)), mtime)

    local manifest, spine = {}, {}
    for _k, a in ipairs(articles) do
        local body = { "<h1>" .. escape(a.title) .. "</h1>",
            '<p class="meta">' .. escape(a.section) .. "</p>" }
        for _k, p in ipairs(a.paragraphs) do
            if type(p) == "string" then
                body[#body + 1] = "<p>" .. escape(p) .. "</p>"
            elseif p and p.data then
                body[#body + 1] = '<div class="img"><img src="' .. p.file .. '" alt=""/></div>'
                epub:addFileFromMemory("OEBPS/" .. p.file, p.data, mtime)
                manifest[#manifest + 1] = string.format('<item id="%s" href="%s" media-type="image/jpeg"/>',
                    p.file:gsub("[/.]", "_"), p.file)
                p.data = nil
            end
        end
        if a.partial then
            body[#body + 1] = '<p class="meta">' .. _("Only the summary of this story is available.") .. '</p>'
        end
        body[#body + 1] = '<p class="source">' .. escape(a.link) .. "</p>"
        epub:addFileFromMemory("OEBPS/" .. a.file, xhtml(a.title, table.concat(body)), mtime)
        manifest[#manifest + 1] = string.format('<item id="%s" href="%s" media-type="application/xhtml+xml"/>', a.id, a.file)
        spine[#spine + 1] = string.format('<itemref idref="%s"/>', a.id)
    end

    epub:addFileFromMemory("OEBPS/content.opf", string.format([[<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" xmlns:dc="http://purl.org/dc/elements/1.1/" unique-identifier="bookid" version="2.0">
  <metadata>
    <dc:title>%s</dc:title>
    <dc:creator>%s</dc:creator>
    <dc:language>%s</dc:language>
    <dc:identifier id="bookid">prensa-%s-%s</dc:identifier>
    <dc:date>%s</dc:date>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="css" href="style.css" media-type="text/css"/>
    <item id="index" href="index.xhtml" media-type="application/xhtml+xml"/>
    %s
  </manifest>
  <spine toc="ncx">
    <itemref idref="index"/>
    %s
  </spine>
</package>]], escape(title), escape(paper.name), isSpanish() and "es" or "en", paper.id, os.date("%Y%m%d"), os.date("%Y-%m-%d"),
        table.concat(manifest, "\n    "), table.concat(spine, "\n    ")), mtime)

    -- Table of contents: Cover, and each section with its stories.
    local nav, order = {}, 0
    local function point(label, src, inner)
        order = order + 1
        return string.format('<navPoint id="n%d" playOrder="%d"><navLabel><text>%s</text></navLabel><content src="%s"/>%s</navPoint>',
            order, order, escape(label), src, inner or "")
    end
    nav[#nav + 1] = point(_("Front page"), "index.xhtml")
    for _k, sec in ipairs(sections) do
        order = order + 1
        local sec_order = order
        local children = {}
        for _k, a in ipairs(sec.articles) do children[#children + 1] = point(a.title, a.file) end
        nav[#nav + 1] = string.format('<navPoint id="n%d" playOrder="%d"><navLabel><text>%s</text></navLabel><content src="%s"/>%s</navPoint>',
            sec_order, sec_order, escape(sec.name), sec.articles[1].file, table.concat(children))
    end
    epub:addFileFromMemory("OEBPS/toc.ncx", string.format([[<?xml version="1.0" encoding="utf-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head><meta name="dtb:uid" content="prensa-%s-%s"/></head>
  <docTitle><text>%s</text></docTitle>
  <navMap>%s</navMap>
</ncx>]], paper.id, os.date("%Y%m%d"), escape(title), table.concat(nav)), mtime)

    epub:close()
    os.remove(path)
    local ok, err = os.rename(tmp, path)
    if not ok then return false, err end
    return true
end

-- ── Edition ───────────────────────────────────────────────────────────────

function M.editionPath(dir, paper, date)
    return string.format("%s/%s %s.epub", dir, paper.name, date or os.date("%Y-%m-%d"))
end

-- Downloads and builds today's edition. `progress(n, total)` is optional.
-- Returns: ok, path or error message, number of stories.
-- Front-page headlines, without repeats, with their section.
-- Returns the list, or nil and an error message.
function M.headlines(paper, max)
    local xml, err = fetch(paper.feed)
    if not xml then return nil, string.format(_("Could not download the front page (%s)"), tostring(err)) end
    local out, seen = {}, {}
    for _k, it in ipairs(parseFeed(xml)) do
        if max and #out >= max then break end
        if not seen[it.link] then
            seen[it.link] = true
            it.section = sectionOf(it.link, it.category)
            out[#out + 1] = it
        end
    end
    if #out == 0 then return nil, _("The front page has no stories") end
    return out
end

-- Text of a story as paragraphs. The RSS is enough if it carries the whole text; if
-- not, the story page is tried (some sites block it).
-- Returns: paragraphs, and true if there is only a summary.
function M.article(it, with_images)
    local paras = paragraphs(it.body, nil, it.link)
    local feed_len = totalLength(paras)
    local partial = false
    local lead = it.lead
    if textCount(paras) < 3 or feed_len < FULL_TEXT_CHARS then
        local page = fetch(it.link)
        local extracted, page_lead = {}, nil
        if page then extracted, page_lead = extractArticle(page, it.link) end
        lead = lead or page_lead
        local page_len = totalLength(extracted)
        if textCount(extracted) >= 3 and page_len >= math.max(800, feed_len * 0.5) then
            paras = extracted
        elseif feed_len < FULL_TEXT_CHARS then
            partial = true
        end
    end
    -- Images: the main one on top and at most MAX_IMAGES in total. The same
    -- photo often comes from another server or in another size: the name is compared.
    local function key(u) return (u:gsub("[?#].*$", ""):match("([^/]+)$") or u):lower() end
    local out, n, seen = {}, 0, {}
    if with_images and lead then
        lead = absolute(lead, it.link)
        if lead then out[1] = { img = lead }; seen[key(lead)] = true; n = 1 end
    end
    for _k, b in ipairs(paras) do
        if isImage(b) then
            if with_images and n < MAX_IMAGES and not seen[key(b.img)] then
                seen[key(b.img)] = true; n = n + 1
                out[#out + 1] = b
            end
        else
            out[#out + 1] = b
        end
    end
    return out, partial and totalLength(out) < 600
end

M.isImage = isImage

-- Downloads an image, shrinks it for the screen and saves it as JPEG.
-- Returns width and height, or nil if unusable (failure, icon or tracking pixel).
function M.saveImage(url, path)
    local data = fetch(url)
    if not data or #data < 1500 then return end
    local RenderImage = require("ui/renderimage")
    local Blitbuffer = require("ffi/blitbuffer")
    local ok, bb = pcall(RenderImage.renderImageData, RenderImage, data, #data, false)
    if not ok or not bb then return end
    local w, h = bb:getWidth(), bb:getHeight()
    if w < 300 or h < 150 then bb:free(); return end
    local scale = math.min(1, IMG_MAX_W / w, IMG_MAX_H / h)
    local nw, nh = math.floor(w * scale), math.floor(h * scale)
    if scale < 1 then bb = RenderImage:scaleBlitBuffer(bb, nw, nh, true) end
    local rgb = Blitbuffer.new(nw, nh, Blitbuffer.TYPE_BBRGB24)
    rgb:blitFrom(bb, 0, 0, 0, 0, nw, nh)
    bb:free()
    local done = require("ffi/jpeg").encodeToFile(path, require("ffi").cast("const char *", rgb.data), nw, nh, 3, 70, rgb.stride)
    rgb:free()
    if not done then return end
    return nw, nh
end

local function readFile(path)
    local fh = io.open(path, "rb")
    if not fh then return end
    local d = fh:read("*a")
    fh:close()
    return d
end

function M.build(paper, dir, max_articles, progress, with_images)
    lfs.mkdir(dir)
    local tmpdir = dir .. "/.kiosco-img"
    lfs.mkdir(tmpdir)
    local items, err = M.headlines(paper, max_articles)
    if not items then return false, err end

    local articles = {}
    for i, it in ipairs(items) do
        do
            if progress then progress(i, #items) end
            local paras, partial = M.article(it, with_images)
            if textCount(paras) > 0 then
                local n = #articles + 1
                local k = 0
                for bi, b in ipairs(paras) do
                    if isImage(b) then
                        k = k + 1
                        local name = string.format("img/a%03d_%d.jpg", n, k)
                        local tmp = tmpdir .. "/" .. name:gsub("/", "_")
                        if M.saveImage(b.img, tmp) then
                            paras[bi] = { img = b.img, file = name, data = readFile(tmp) }
                        else
                            paras[bi] = false
                        end
                        os.remove(tmp)
                    end
                end
                articles[n] = {
                    id = "a" .. n,
                    file = string.format("a%03d.xhtml", n),
                    title = it.title,
                    link = it.link,
                    section = it.section,
                    paragraphs = paras,
                    partial = partial,
                }
            end
        end
    end
    lfs.rmdir(tmpdir)
    if #articles == 0 then return false, _("Could not read any story") end

    local sections, by_name = {}, {}
    for _k, a in ipairs(articles) do
        local sec = by_name[a.section]
        if not sec then
            sec = { name = a.section, articles = {} }
            by_name[a.section] = sec
            sections[#sections + 1] = sec
        end
        sec.articles[#sec.articles + 1] = a
    end

    local path = M.editionPath(dir, paper)
    local ok, werr = writeEpub(path, paper, articles, sections)
    if not ok then return false, string.format(_("Could not save the edition (%s)"), tostring(werr)) end
    logger.info("prensa: edition created", path, #articles)
    return true, path, #articles
end

-- Deletes old editions of a newspaper and keeps the most recent `keep`.
function M.prune(dir, paper, keep)
    local files = {}
    if lfs.attributes(dir, "mode") ~= "directory" then return end
    local prefix = paper.name .. " "
    for f in lfs.dir(dir) do
        if f:sub(1, #prefix) == prefix and f:match("%d%d%d%d%-%d%d%-%d%d%.epub$") then
            files[#files + 1] = f
        end
    end
    table.sort(files, function(a, b) return a > b end)
    for i = keep + 1, #files do
        os.remove(dir .. "/" .. files[i])
        local sdr = dir .. "/" .. files[i]:gsub("%.epub$", ".sdr")
        if lfs.attributes(sdr, "mode") == "directory" then
            require("ffi/util").purgeDir(sdr)
        end
    end
end

return M
