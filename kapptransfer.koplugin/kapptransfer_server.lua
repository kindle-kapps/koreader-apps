-- Single-client, nonblocking upload receiver. No file listing or downloads.
local socket = require("socket")
local lfs = require("libs/libkoreader-lfs")
local Server = {}
Server.__index = Server
local formats = {epub=true,pdf=true,cbz=true,txt=true,mobi=true,azw3=true,fb2=true,djvu=true}
local limit = 128*1024*1024

function Server.start(dir, html, address)
    if not address then
        for _i, iface in ipairs(require("ffi/netinfo"):new():retrieve()) do
            if iface.ipv4 and (iface.wireless or iface.name=="wlan0") then
                address = iface.ipv4
                break
            end
        end
    end
    assert(address)
    local f = assert(io.open("/dev/urandom","rb"))
    local bytes = f:read(16)
    f:close()
    assert(bytes and #bytes == 16)
    local path = "/"..bytes:gsub(".",function(c) return string.format("%02x",c:byte()) end)
    local listener = assert(socket.bind(address,0,2))
    listener:settimeout(0)
    local host, port = listener:getsockname()
    return setmetatable({listener=listener,dir=dir,path=path,html=html,
        url="http://"..host..":"..port..path, expires=socket.gettime()+600},Server)
end

function Server:disconnect()
    if self.file then self.file:close(); self.file=nil end
    if self.tmp then os.remove(self.tmp); self.tmp=nil end
    if self.client then self.client:close(); self.client=nil end
end
function Server:close()
    self:disconnect()
    self.listener:close()
end

function Server:reply(code,body)
    body = body or ""
    self.client:settimeout(0.1)
    self.client:send("HTTP/1.1 "..code.."\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\nContent-Length: "..#body.."\r\n\r\n"..body)
    self:disconnect()
end

function Server:headers()
    local method, path = self.buffer:match("^(%u+) ([^ ]+) HTTP/1%.[01]\r\n")
    if path ~= self.path then return self:reply("404 Not Found") end
    if method=="GET" then return self:reply("200 OK",self.html) end
    local fields = {}
    for key,v in self.buffer:gmatch("\r\n([%w%-]+): *([^\r\n]+)") do fields[key:lower()]=v end
    local n = tonumber((fields["content-length"] or ""):match("^%d+$") or "")
    local name = require("socket.url").unescape(fields["x-filename"] or "")
    local ext = name:lower():match("%.([a-z0-9]+)$")
    if method~="POST" or not n or n<1 or n>limit or fields["transfer-encoding"]
        or not formats[ext] or #name>180 or name:find('[/\\%c:*?"<>|]') or name:match("^[%. ]") then
        return self:reply("400 Bad Request")
    end
    self.dest = self.dir.."/"..name
    if lfs.symlinkattributes(self.dest) then return self:reply("409 Conflict") end
    local available = require("util").diskUsage(self.dir).available
    if not available or available<n+16*1024*1024 then return self:reply("507 Insufficient Storage") end
    self.name, self.left = name,n
    self.tmp = self.dir.."/.kapptransfer-"..self.path:sub(2)..".part"
    self.file = io.open(self.tmp,"wb")
    if not self.file then return self:reply("507 Insufficient Storage") end
end

function Server:poll()
    local now = socket.gettime()
    if now>=self.expires then return false end
    if not self.client then
        self.client = self.listener:accept()
        if not self.client then return true end
        self.client:settimeout(0)
        self.last,self.buffer = now,""
    end
    if now-self.last>20 then self:disconnect(); return true end
    for i=1,16 do
        -- Bound reads even when a client never sends a line terminator.
        local data, err, partial = self.client:receive(self.file and math.min(self.left,32768) or 8192)
        local chunk = data or partial or ""
        if #chunk>0 then self.last=now end
        if not self.file then
            self.buffer = self.buffer..chunk
            local boundary = self.buffer:find("\r\n\r\n",1,true)
            if not boundary then
                if #self.buffer>=8192 or (err and err~="timeout") then self:disconnect() end
                break
            end
            if boundary>8189 then self:disconnect(); break end
            chunk = self.buffer:sub(boundary+4)
            self.buffer = self.buffer:sub(1,boundary+3)
            self:headers()
            if not self.file then break end
            if #chunk>self.left then self:reply("400 Bad Request"); break end
        end
        if #chunk>0 then
            if not self.file:write(chunk) then self:reply("507 Insufficient Storage"); break end
            self.left = self.left-#chunk
            if self.left==0 then
                local ok = self.file:close()
                self.file=nil
                if ok and not lfs.symlinkattributes(self.dest) and os.rename(self.tmp,self.dest) then
                    self.tmp=nil
                    self:reply("201 Created")
                    return true,self.name
                end
                self:reply("409 Conflict")
                break
            end
        end
        if err then
            if err~="timeout" then self:disconnect() end
            break
        end
    end
    return true
end
return Server
