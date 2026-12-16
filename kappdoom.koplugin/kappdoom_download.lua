local http = require("socket.http")
local https = require("ssl.https")
local json = require("json")
local lfs = require("libs/libkoreader-lfs")
local ltn12 = require("ltn12")
local sha2 = require("ffi/sha2")
local url = require("socket.url")

local Download = {}
local TAG = "v1.0.1"
local REPO = "kindle-kapps/kindle-doom"
local NAME = "kindle-doom-armel"
local RELEASE = "https://api.github.com/repos/" .. REPO .. "/releases/tags/" .. TAG
local ASSET = "https://github.com/" .. REPO .. "/releases/download/" .. TAG .. "/" .. NAME
local MAX_SIZE = 4 * 1024 * 1024
local ALLOWED_HOSTS = {
    ["api.github.com"] = true,
    ["github.com"] = true,
    ["release-assets.githubusercontent.com"] = true,
    ["objects.githubusercontent.com"] = true,
}

local function dnsMatches(name, host)
    if type(name) ~= "string" then return false end
    name = name:lower()
    return name == host or (name:sub(1, 2) == "*." and name:sub(3) == host:match("^[^.]+%.(.+)$"))
end

local function hasHost(extensions, host)
    if type(extensions) ~= "table" then return false end
    for key, entry in pairs(extensions) do
        if key == "dNSName" and type(entry) == "table" then
            for _i, name in ipairs(entry) do
                if dnsMatches(name, host) then return true end
            end
        elseif hasHost(entry, host) then
            return true
        end
    end
    return false
end

local function clientFor(host)
    local cafile = "/mnt/us/koreader/data/ca-bundle.crt"
    assert(lfs.attributes(cafile, "mode") == "file", "KOReader CA bundle is missing")
    local makeClient = https.tcp{
        cafile = cafile,
        verify = "peer",
    }
    return function()
        local client = makeClient()
        local connect = client.connect
        function client:connect(address, port)
            local ok, err = connect(self, address, port)
            if not ok then return nil, err end
            local cert = self.sock:getpeercertificate()
            if address ~= host or not cert or not hasHost(cert:extensions(), host) then
                self:close()
                return nil, "TLS hostname verification failed"
            end
            return ok
        end
        return client
    end
end

local function fetch(address, limit)
    https.TIMEOUT = 20
    for _i = 1, 4 do
        local parsed = url.parse(address)
        assert(parsed and parsed.scheme == "https" and ALLOWED_HOSTS[parsed.host]
            and not parsed.userinfo and not parsed.port, "Unexpected release server")
        local chunks, total = {}, 0
        local sink = ltn12.sink.table(chunks)
        local ok, status, headers = http.request{
            url = address,
            port = 443,
            redirect = false,
            create = clientFor(parsed.host),
            headers = { ["User-Agent"] = "KOReader-DOOM/1.0" },
            sink = function(chunk, err)
                total = total + (chunk and #chunk or 0)
                if total > limit then return nil, "Download exceeds its allowed size" end
                return sink(chunk, err)
            end,
        }
        assert(ok, tostring(status))
        if status == 200 then return table.concat(chunks) end
        assert((status == 301 or status == 302 or status == 307 or status == 308)
            and headers and headers.location, "HTTP status " .. tostring(status))
        address = headers.location
    end
    error("Too many release redirects")
end

function Download.install(path)
    local release = json.decode(fetch(RELEASE, 256 * 1024))
    local asset
    for _i, candidate in ipairs(release.assets) do
        if candidate.name == NAME then asset = candidate break end
    end
    assert(asset and asset.state == "uploaded" and asset.browser_download_url == ASSET
        and type(asset.size) == "number" and asset.size > 0 and asset.size <= MAX_SIZE
        and asset.size == math.floor(asset.size), "Missing or invalid armel release metadata")
    local digest = type(asset.digest) == "string" and asset.digest:match("^sha256:(%x+)$")
    assert(digest and #digest == 64, "The release has no SHA-256 for armel")

    local binary = fetch(ASSET, asset.size)
    assert(#binary == asset.size and sha2.sha256(binary) == digest:lower(), "Binary verification failed")
    local temporary = path .. ".download"
    local file = assert(io.open(temporary, "wb"))
    local written, write_error = file:write(binary)
    local closed, close_error = file:close()
    assert(written and closed, write_error or close_error)
    -- This path is fixed under the app's data folder.
    assert(os.execute("chmod 755 '" .. temporary .. "'") == 0, "Could not mark the binary executable")
    assert(os.rename(temporary, path))
end

return Download
