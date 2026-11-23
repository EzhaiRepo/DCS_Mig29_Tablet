local M = {}
local lfs = require("lfs")
local root = lfs.writedir() .. "Scripts/MiGTablet/Browser/"

local function read(name, limit)
    local file = io.open(root .. name, "rb")
    if not file then return nil end
    local value = file:read(limit + 1)
    file:close()
    if value and #value <= limit then return value end
end

local function write(name, value)
    local file = io.open(root .. name, "wb")
    if not file then return false end
    local written, writeError = file:write(value)
    local closed, closeError = file:close()
    -- Some DCS Lua file operations can complete without returning a value.
    return written ~= false and closed ~= false and not writeError and not closeError
end

local function validAction(action)
    return action == "home" or action == "search" or action == "promo"
end

function M.open(action)
    return validAction(action) and write("open.request", action)
end

function M.takeRequest()
    local action = read("open.request", 8)
    if action and os.remove(root .. "open.request") and validAction(action) then return action end
end

function M.clearRequest()
    os.remove(root .. "open.request")
end

function M.provider()
    return read("search-provider.txt", 10) == "baidu" and "baidu" or "google"
end

function M.setProvider(provider)
    return (provider == "google" or provider == "baidu") and write("search-provider.txt", provider)
end

function M.https(url)
    if type(url) ~= "string" or #url > 2048 or url:find("[%s%c\\]") then return nil end
    local host = url:match("^https://([^/%?#]+)")
    if host and not host:find("@", 1, true) then return url, host end
end

function M.destination(text)
    text = text:match("^%s*(.-)%s*$")
    if text == "" or #text > 512 then return nil end
    if text:match("^%a[%w+.-]*://") then return M.https(text) end
    if not text:find("%s") and text:match("^[%w%-]+%.[%w%-]+") then
        return M.https("https://" .. text)
    end
    local encoded = text:gsub("[^A-Za-z0-9%-%._~]", function(c)
        return string.format("%%%02X", c:byte())
    end)
    local search = M.provider() == "baidu" and "https://www.baidu.com/s?wd=" or "https://www.google.com/search?q="
    return search .. encoded
end

function M.favorite(slot)
    return M.https(read("favorite-" .. slot .. ".txt", 2048))
end

function M.saveFavorite(slot, url)
    if slot ~= 1 and slot ~= 2 and slot ~= 3 then return false end
    if url ~= "" and not M.https(url) then return false end
    return write("favorite-" .. slot .. ".txt", url)
end

return M
