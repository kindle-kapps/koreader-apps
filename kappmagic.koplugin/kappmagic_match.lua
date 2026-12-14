-- Match state lives alongside the existing decks and favorites.
local Match = {}

function Match.prepare(d)
    d.names = d.names or {}
    d.flips = d.flips or {}
    d.poison = d.poison or {}
    d.history = d.history or {}
    d.start = d.start or (d.players > 2 and 40 or 20)
    for i=1,6 do
        d.life[i] = d.life[i] or d.start
        d.poison[i] = d.poison[i] or 0
    end
end

function Match.reset(d, players, start)
    d.players, d.start = players, start
    d.history, d.damage, d.poison, d.life, d.flips = {}, {}, {}, {}, {}
    Match.prepare(d)
end

function Match.layout(d,w,h,bar)
    local tiles = {}
    local mid = math.floor((h-bar)/2)
    local bottom = math.ceil(d.players/2)
    for i=1,d.players do
        local top = i>bottom
        local cols = top and d.players-bottom or bottom
        local col = top and (d.players-i) or (i-1)
        local left = math.floor(w*col/cols)
        tiles[i] = {
            x=left, y=top and 0 or mid+bar, w=math.floor(w*(col+1)/cols)-left,
            h=top and mid or h-mid-bar, flipped=top ~= (d.flips[i] == true),
        }
    end
    return tiles,mid
end

-- The same transformation is used for painting and hit testing.
function Match.hit(tiles,x,y)
    for i,t in ipairs(tiles) do
        local u,v=x-t.x,y-t.y
        if u>=0 and v>=0 and u<t.w and v<t.h then
            if t.flipped then u,v=t.w-1-u,t.h-1-v end
            return i,u/t.w,v/t.h
        end
    end
end

-- A numeric source represents commander damage from that seat.
function Match.value(d,i,kind)
    if type(kind)=="number" then return d.damage[kind.."-"..i] or 0 end
    return d[kind][i]
end

local function apply(d,i,kind,n)
    if type(kind)=="number" then
        d.damage[kind.."-"..i]=Match.value(d,i,kind)+n
        d.life[i]=d.life[i]-n
    else
        d[kind][i]=d[kind][i]+n
    end
end

function Match.change(d,i,kind,n)
    if kind~="life" then n=math.max(n,-Match.value(d,i,kind)) end
    if n==0 then return end
    apply(d,i,kind,n)
    local e={seat=i,kind=kind,delta=n,value=Match.value(d,i,kind),life=d.life[i],time=os.time()}
    table.insert(d.history,e)
    if #d.history>100 then table.remove(d.history,1) end
    return e
end

-- Display consecutive taps as one change, while undo still removes a single tap.
function Match.recent(d,i)
    local last,delta,at=nil,0,nil
    for n=#d.history,1,-1 do
        local e=d.history[n]
        if e.seat==i then
            if last and (e.kind~=last.kind or at-e.time>3 or at<e.time) then break end
            last=last or e
            at=e.time
            delta=delta+e.delta
        elseif last then break end
    end
    return last,delta
end

function Match.undo(d)
    local e=table.remove(d.history)
    if e then apply(d,e.seat,e.kind,-e.delta); return e.seat end
end

function Match.highest(d,i)
    local max=0
    for j=1,d.players do
        if i~=j then max=math.max(max,Match.value(d,i,j)) end
    end
    return max
end

return Match
