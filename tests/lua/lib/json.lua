-- =============================================================================
--  Petit codec JSON pour les tests Lua (aucune dépendance).
--  Même comportement que FiveM pour ce qui compte ici : une table à indices
--  troués devient un objet à clés texte, une suite 1..n devient une liste.
--  L'ordre des clés n'est pas fixé (comme en jeu). Un nombre non fini est écrit
--  tel quel (inf, nan) : le texte obtenu est illisible.
-- =============================================================================

local J = {}

local ESCAPES = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }

local function isList(value)
    local count = 0
    for key in pairs(value) do
        if math.type(key) ~= 'integer' then return false end
        count = count + 1
    end
    return count == #value
end

local function encode(value, depth)
    if depth > 40 then error('json: table trop profonde') end
    local kind = type(value)
    if value == nil then return 'null' end
    if kind == 'boolean' then return tostring(value) end
    if kind == 'number' then
        if math.type(value) == 'integer' then return ('%d'):format(value) end
        return (('%.14g'):format(value))
    end
    if kind == 'string' then
        return '"' .. value:gsub('[%c"\\]', function(c)
            return ESCAPES[c] or ('\\u%04x'):format(c:byte())
        end) .. '"'
    end
    if kind ~= 'table' then error('json: type ' .. kind) end
    local parts = {}
    if isList(value) then
        for i = 1, #value do parts[i] = encode(value[i], depth + 1) end
        return '[' .. table.concat(parts, ',') .. ']'
    end
    for key, item in pairs(value) do
        parts[#parts + 1] = encode(tostring(key), depth + 1) .. ':' .. encode(item, depth + 1)
    end
    return '{' .. table.concat(parts, ',') .. '}'
end

function J.encode(value) return encode(value, 1) end

local UNESCAPES = { b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }

function J.decode(text)
    local pos = 1
    local function skip() pos = text:find('%S', pos) or #text + 1 end
    local function fail() error(('json: texte illisible à la position %d'):format(pos)) end
    local parse

    local function parseString()
        local out = {}
        pos = pos + 1
        while true do
            local stop = text:find('["\\]', pos) or fail()
            out[#out + 1] = text:sub(pos, stop - 1)
            if text:sub(stop, stop) == '"' then
                pos = stop + 1
                return table.concat(out)
            end
            local c = text:sub(stop + 1, stop + 1)
            if c == 'u' then
                out[#out + 1] = utf8.char(tonumber(text:sub(stop + 2, stop + 5), 16) or fail())
                pos = stop + 6
            else
                out[#out + 1] = UNESCAPES[c] or c
                pos = stop + 2
            end
        end
    end

    local function parseGroup(close, item)
        pos = pos + 1
        skip()
        if text:sub(pos, pos) == close then
            pos = pos + 1
            return
        end
        while true do
            item()
            skip()
            local c = text:sub(pos, pos)
            pos = pos + 1
            if c == close then return end
            if c ~= ',' then fail() end
            skip()
        end
    end

    parse = function()
        skip()
        local c = text:sub(pos, pos)
        if c == '{' then
            local out = {}
            parseGroup('}', function()
                if text:sub(pos, pos) ~= '"' then fail() end
                local key = parseString()
                skip()
                if text:sub(pos, pos) ~= ':' then fail() end
                pos = pos + 1
                out[key] = parse()
            end)
            return out
        elseif c == '[' then
            local out, count = {}, 0
            parseGroup(']', function()
                count = count + 1
                out[count] = parse()
            end)
            return out
        elseif c == '"' then
            return parseString()
        end
        for word, value in pairs({ ['true'] = true, ['false'] = false }) do
            if text:sub(pos, pos + #word - 1) == word then
                pos = pos + #word
                return value
            end
        end
        if text:sub(pos, pos + 3) == 'null' then
            pos = pos + 4
            return nil
        end
        local number = text:match('^-?%d+%.?%d*[eE]?[+-]?%d*', pos)
        if not number then fail() end
        pos = pos + #number
        return math.tointeger(tonumber(number)) or tonumber(number)
    end

    local value = parse()
    skip()
    if pos <= #text then fail() end
    return value
end

return J
