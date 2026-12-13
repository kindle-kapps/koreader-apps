--[[--
Prensa: construye un EPUB con las noticias de la portada de un periódico.

Lee el RSS de portada. Si el texto que trae el RSS es corto, descarga la
página de la noticia y extrae sus párrafos. Agrupa las noticias por sección
(primer tramo de la URL) y genera un EPUB con portada-índice y tabla de
contenidos por secciones. Pensado para ejecutarse en un subproceso.
--]]--

local http = require("socket.http")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local ltn12 = require("ltn12")
local socket = require("socket")
local socketutil = require("socketutil")

local M = {}

local EN = require("kappprensa_en")
local function isSpanish()
    local pref = G_reader_settings:readSetting("kapps_language") or "auto"
    if pref == "es" or pref == "en" then return pref == "es" end
    local lang = G_reader_settings:readSetting("language") or "en"
    return lang:sub(1, 2) == "es"
end
-- Translate a Spanish source string; unknown strings are returned as they are.
local function _(s)
    if isSpanish() then return s end
    return EN[s] or s
end

M.CATEGORIES = { "Periódicos", "Videojuegos", "Corazón y moda", "Tecnología", "Ciencia", "Motor", "Cocina" }

M.PAPERS = {
    { id = "elpais", name = "El País", category = "Periódicos", feed = "https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/portada" },
    { id = "elmundo", name = "El Mundo", category = "Periódicos", feed = "https://e00-elmundo.uecdn.es/elmundo/rss/portada.xml" },
    { id = "abc", name = "ABC", category = "Periódicos", feed = "https://www.abc.es/rss/2.0/portada/" },
    { id = "lavanguardia", name = "La Vanguardia", category = "Periódicos", feed = "https://www.lavanguardia.com/rss/home.xml" },
    { id = "20minutos", name = "20minutos", category = "Periódicos", feed = "https://www.20minutos.es/rss/" },
    { id = "hobbyconsolas", name = "HobbyConsolas", category = "Videojuegos", feed = "https://www.hobbyconsolas.com/rss" },
    { id = "3djuegos", name = "3DJuegos", category = "Videojuegos", feed = "https://www.3djuegos.com/feedburner.xml" },
    { id = "hola", name = "¡HOLA!", category = "Corazón y moda", feed = "https://www.hola.com/feeds/rss/es/any/any/50.xml" },
    { id = "diezminutos", name = "Diez Minutos", category = "Corazón y moda", feed = "https://www.diezminutos.es/rss/all.xml" },
    { id = "vogue", name = "Vogue España", category = "Corazón y moda", feed = "https://www.vogue.es/feed/rss" },
    { id = "elle", name = "Elle España", category = "Corazón y moda", feed = "https://www.elle.com/es/rss/all.xml" },
    { id = "xataka", name = "Xataka", category = "Tecnología", feed = "https://www.xataka.com/feedburner.xml" },
    { id = "genbeta", name = "Genbeta", category = "Tecnología", feed = "https://www.genbeta.com/feedburner.xml" },
    { id = "muyinteresante", name = "Muy Interesante", category = "Ciencia", feed = "https://www.muyinteresante.com/feed/" },
    { id = "motorpasion", name = "Motorpasión", category = "Motor", feed = "https://www.motorpasion.com/feedburner.xml" },
    { id = "directoalpaladar", name = "Directo al Paladar", category = "Cocina", feed = "https://www.directoalpaladar.com/feedburner.xml" },
}

function M.paper(id)
    for _k, p in ipairs(M.PAPERS) do
        if p.id == id then return p end
    end
end

local USER_AGENT = "Mozilla/5.0 (Linux; Kindle) KOReader Prensa"
local MAX_IMAGES = 4           -- por noticia
local IMG_MAX_W, IMG_MAX_H = 560, 640
local FULL_TEXT_CHARS = 1200   -- con menos texto en el RSS, se descarga la página
local MIN_PARAGRAPH = 60

local DAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local MONTHS = { "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
    "agosto", "septiembre", "octubre", "noviembre", "diciembre" }
local DAYS_EN = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local MONTHS_EN = { "January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December" }

local SECTION_NAMES = {
    espana = "España", nacional = "Nacional", internacional = "Internacional",
    economia = "Economía", opinion = "Opinión", deportes = "Deportes",
    cultura = "Cultura", sociedad = "Sociedad", tecnologia = "Tecnología",
    ciencia = "Ciencia", salud = "Salud", television = "Televisión",
    gente = "Gente", motor = "Motor", ["local"] = "Local", politica = "Política",
    vida = "Vida", estilo = "Estilo", madrid = "Madrid", catalunya = "Cataluña",
    cronica = "Crónica", ["la-vanguardia"] = "La Vanguardia", mundo = "Mundo",
}

-- ── Red ───────────────────────────────────────────────────────────────────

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

-- ── Texto ─────────────────────────────────────────────────────────────────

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

-- Bytes 0x80-0x9F de Windows-1252 y los cambios de ISO-8859-15 que importan.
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

-- Devuelve los párrafos de un trozo de HTML (o el texto entero si no hay <p>).
-- URL real de una etiqueta <img> (las webs suelen cargarla tarde con data-src).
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

-- Párrafos e imágenes en el orden en que aparecen.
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

-- Extrae el cuerpo de una noticia: el bloque <article> con más texto en
-- párrafos largos; si no hay <article>, toda la página.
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
        -- Sin <article>, las imágenes de toda la página son sobre todo publicidad.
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
            -- Algunos RSS (El País) traen el HTML escapado: &lt;p&gt;…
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
    if not seg then return _("Portada") end
    if SECTION_NAMES[seg] then return _(SECTION_NAMES[seg]) end
    seg = seg:gsub("-", " ")
    return (seg:gsub("^%l", string.upper))
end

-- ── EPUB ──────────────────────────────────────────────────────────────────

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
    if not epub:open(tmp, "epub") then return false, _("no se pudo crear el archivo") end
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

    -- Portada con el índice por secciones.
    local index = { "<h1>" .. escape(paper.name) .. "</h1>",
        '<p class="meta">' .. escape(M.longDate()) .. " · " .. string.format(_("%d noticias"), #articles) .. "</p>" }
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
            body[#body + 1] = '<p class="meta">' .. _("Solo está disponible el resumen de esta noticia.") .. '</p>'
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

    -- Tabla de contenidos: Portada, y cada sección con sus noticias.
    local nav, order = {}, 0
    local function point(label, src, inner)
        order = order + 1
        return string.format('<navPoint id="n%d" playOrder="%d"><navLabel><text>%s</text></navLabel><content src="%s"/>%s</navPoint>',
            order, order, escape(label), src, inner or "")
    end
    nav[#nav + 1] = point(_("Portada"), "index.xhtml")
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

-- ── Edición ───────────────────────────────────────────────────────────────

function M.editionPath(dir, paper, date)
    return string.format("%s/%s %s.epub", dir, paper.name, date or os.date("%Y-%m-%d"))
end

-- Descarga y construye la edición de hoy. `progress(n, total)` es opcional.
-- Devuelve: ok, ruta o mensaje de error, número de noticias.
-- Titulares de la portada, sin repetir, con su sección.
-- Devuelve la lista o nil y un mensaje de error.
function M.headlines(paper, max)
    local xml, err = fetch(paper.feed)
    if not xml then return nil, string.format(_("No se pudo descargar la portada (%s)"), tostring(err)) end
    local out, seen = {}, {}
    for _k, it in ipairs(parseFeed(xml)) do
        if max and #out >= max then break end
        if not seen[it.link] then
            seen[it.link] = true
            it.section = sectionOf(it.link, it.category)
            out[#out + 1] = it
        end
    end
    if #out == 0 then return nil, _("La portada no trae noticias") end
    return out
end

-- Texto de una noticia en párrafos. El RSS basta si trae el texto entero; si
-- no, se intenta la página de la noticia (algunas webs la bloquean).
-- Devuelve: párrafos, y true si solo hay un resumen.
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
    -- Imágenes: la principal arriba y como mucho MAX_IMAGES en total. La misma
    -- foto suele venir de otro servidor o en otro tamaño: se compara el nombre.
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

-- Descarga una imagen, la reduce para la pantalla y la guarda como JPEG.
-- Devuelve ancho y alto, o nil si no sirve (fallo, icono o píxel de seguimiento).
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
    if #articles == 0 then return false, _("No se pudo leer ninguna noticia") end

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
    if not ok then return false, string.format(_("No se pudo guardar la edición (%s)"), tostring(werr)) end
    logger.info("prensa: edición creada", path, #articles)
    return true, path, #articles
end

-- Borra las ediciones antiguas de un periódico y deja las `keep` más recientes.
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
