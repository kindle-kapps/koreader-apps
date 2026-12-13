--[[
Motor de la calculadora, sin dependencias de KOReader.

La expresión se guarda con caracteres canónicos: dígitos, ".", "+", "-",
"*", "/", "%" y la "e" de los resultados muy grandes o pequeños. Se evalúa
con un parser propio (nunca con load/loadstring):

  expr  := term (("+" | "-") term)*
  term  := unary (("*" | "/") unary)*
  unary := "-" unary | num "%"*
]]

local M = {}

local MAX_LEN = 60
local OPS = { ["+"] = true, ["-"] = true, ["*"] = true, ["/"] = true }

local function tokenize(s)
    local toks, i = {}, 1
    while i <= #s do
        local num = s:match("^%d*%.?%d*[eE][+-]?%d+", i) or s:match("^%d*%.?%d*", i)
        if num ~= "" and num ~= "." then
            local v = tonumber(num)
            if not v then return nil end
            toks[#toks + 1] = v
            i = i + #num
        else
            local c = s:sub(i, i)
            if not (OPS[c] or c == "%") then return nil end
            toks[#toks + 1] = c
            i = i + 1
        end
    end
    return toks
end

-- Devuelve el número, o nil y "div0" / "invalid".
function M.eval(s)
    local toks = s and tokenize(s)
    if not toks or #toks == 0 then return nil, "invalid" end
    local pos, err = 1, nil

    local function unary()
        local t = toks[pos]
        if t == "-" then pos = pos + 1; local v = unary(); return v and -v end
        if type(t) ~= "number" then return nil end
        pos = pos + 1
        while toks[pos] == "%" do t = t / 100; pos = pos + 1 end
        return t
    end

    local function term()
        local v = unary()
        while v and (toks[pos] == "*" or toks[pos] == "/") do
            local op = toks[pos]
            pos = pos + 1
            local r = unary()
            if not r then return nil end
            if op == "*" then v = v * r
            elseif r == 0 then err = "div0"; return nil
            else v = v / r end
        end
        return v
    end

    local v = term()
    while v and (toks[pos] == "+" or toks[pos] == "-") do
        local op = toks[pos]
        pos = pos + 1
        local r = term()
        if not r then v = nil; break end
        local sum = op == "+" and v + r or v - r
        -- Restos de coma flotante al restar números casi iguales (1/3 - 0,333…) cuentan como 0.
        if math.abs(sum) < math.max(math.abs(v), math.abs(r)) * 1e-12 then sum = 0 end
        v = sum
    end
    if err then return nil, err end
    if not v or pos <= #toks then return nil, "invalid" end
    if v ~= v or v == math.huge or v == -math.huge then return nil, "invalid" end
    return v
end

-- Texto canónico de un número, sin ruido de coma flotante: 12 cifras significativas
-- para mostrar; el resultado tras "=" se guarda con 15 para seguir calculando con él.
function M.canon(n, digits)
    if n == 0 then return "0" end -- también -0
    local s = string.format("%." .. (digits or 12) .. "g", n)
    return (s:gsub("e%+?(%-?)0*(%d)", "e%1%2"))
end

-- Para mostrar: separador decimal, signos tipográficos.
function M.display(s, sep)
    return (s:gsub("%.", sep or "."):gsub("%*", "×"):gsub("/", "÷"):gsub("%-", "−"))
end

local function trailingNumber(e)
    return e:match("[%d%.]+e%-?%d+$") or e:match("[%d%.]+$")
end

-- Aplica una tecla al estado { expr, prev, done, err } y lo devuelve.
-- Teclas: "0".."9", ".", "+", "-", "*", "/", "%", "neg", "C", "back", "=".
function M.press(st, key)
    local e = st.expr or ""
    st.err = nil
    if key == "C" then
        return { expr = "" }
    elseif key == "=" then
        if e == "" then return st end
        local v, why = M.eval(e)
        if not v then st.err = why; return st end
        return { expr = M.canon(v, 15), prev = e, done = true }
    end

    local done = st.done
    st.done, st.prev = nil, nil
    if key == "back" then
        st.expr = done and "" or e:sub(1, -2)
        return st
    end
    if #e >= MAX_LEN then return st end

    local last = e:sub(-1)
    if key:match("^%d$") then
        if done then e = "" end
        if e:match("e%-?%d+$") then return st end -- no se alargan los exponentes
        if e == "0" or e:match("[^%d%.]0$") then e = e:sub(1, -2) end -- sin ceros a la izquierda
        if last == "%" then e = e .. "*" end
        st.expr = e .. key
    elseif key == "." then
        if done then e = "" end
        local num = trailingNumber(e)
        if num and (num:find("%.") or num:find("e")) then return st end
        if last == "%" then e = e .. "*" end
        st.expr = e .. (num and "." or "0.")
    elseif OPS[key] then
        if e == "" then
            if key == "-" then st.expr = "-" end
            return st
        end
        if OPS[last] then
            -- Cambia el operador; "×−" y "÷−" se permiten para negativos.
            if key == "-" and (last == "*" or last == "/") then st.expr = e .. key; return st end
            e = e:gsub("[%+%-%*/]+$", "")
            if e == "" then return st end
        end
        st.expr = e .. key
    elseif key == "%" then
        if trailingNumber(e) or last == "%" then st.expr = e .. "%" end
    elseif key == "neg" then
        local num = trailingNumber(e)
        if not num then
            if e == "" or OPS[last] then st.expr = e .. "-" end
            return st
        end
        local head = e:sub(1, #e - #num)
        local before = head:sub(-1)
        local beforeOp = head:sub(-2, -2)
        if before == "-" and (head == "-" or OPS[beforeOp]) then
            st.expr = head:sub(1, -2) .. num -- quita el signo
        elseif before == "-" then
            st.expr = head:sub(1, -2) .. "+" .. num -- a-b pasa a a+b
        elseif before == "+" then
            st.expr = head:sub(1, -2) .. "-" .. num
        else
            st.expr = head .. "-" .. num
        end
    end
    return st
end

return M
