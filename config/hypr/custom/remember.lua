-- Apps reopen the way you left them: floating or tiled, same size, same spot.
-- Follows the first window of each app; dialogs and extra windows are left alone. Delete FILE to forget everything.
local FILE = HOME .. "/.local/state/hypr-remembered-windows"
local apps = {} -- class -> { float, x, y, w, h }; x and y count from the monitor's corner
local main = {} -- window address -> class
local saved = ""

local function xy(v) return v.x or v[1], v.y or v[2] end

local function save()
    local lines = {}
    for class, a in pairs(apps) do
        lines[#lines + 1] = table.concat({ a.float and 1 or 0, a.x, a.y, a.w, a.h, class }, " ")
    end
    table.sort(lines)
    local text = table.concat(lines, "\n") .. "\n"
    if text == saved then return end
    local f = io.open(FILE .. ".new", "w")
    if not f then return end
    local ok = f:write(text)
    if f:close() and ok and os.rename(FILE .. ".new", FILE) then saved = text end
end

local function load()
    local f = io.open(FILE)
    if not f then return end
    for line in f:lines() do
        local float, x, y, w, h, class = line:match("^([01]) (%-?%d+) (%-?%d+) (%d+) (%d+) (.+)$")
        if class then apps[class] = { float = float == "1", x = tonumber(x), y = tonumber(y), w = tonumber(w), h = tonumber(h) } end
    end
    f:close()
end

local function note(win)
    local class = main[win.address]
    if not class or not win.monitor or (win.fullscreen or 0) ~= 0 then return end
    local a = apps[class] or { x = 0, y = 0, w = 0, h = 0 }
    a.float = win.floating
    if win.floating then -- Tiling keeps the last floating spot
        local x, y = xy(win.at)
        local w, h = xy(win.size)
        a.x, a.y = math.floor(x - win.monitor.x), math.floor(y - win.monitor.y)
        a.w, a.h = math.floor(w), math.floor(h)
    end
    apps[class] = a
end

-- Puts a floating window at x, y on its monitor, always fully on screen and below the bar
local function place(win, x, y, w, h)
    local m = win.monitor
    local top = 40
    local mw, mh = m.width / m.scale, m.height / m.scale
    w, h = math.min(w, mw), math.min(h, mh - top)
    x = math.max(0, math.min(x, mw - w))
    y = math.max(top, math.min(y, mh - h))
    local id = "address:" .. win.address
    hl.dispatch(hl.dsp.window.resize({ x = math.floor(w), y = math.floor(h), window = id }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(m.x + x), y = math.floor(m.y + y), window = id }))
end

local function rescue(win) -- Brings back a floating window whose middle is off screen
    if not win.floating or not win.monitor then return end
    local m = win.monitor
    local x, y = xy(win.at)
    local w, h = xy(win.size)
    x, y = x - m.x, y - m.y
    local cx, cy = x + w / 2, y + h / 2
    if cx < 0 or cy < 0 or cx > m.width / m.scale or cy > m.height / m.scale then place(win, x, y, w, h) end
end

local function follow(win)
    local class = win.initial_class or ""
    if class == "" or class:find("[%c]") or class:find("portal") or win.pinned then return false end
    for _, c in pairs(main) do
        if c == class then return false end
    end
    main[win.address] = class
    return true
end

hl.on("window.open", function(win)
    if not win then return end
    local a = follow(win) and apps[win.initial_class]
    if not a then return rescue(win) end
    if a.float ~= win.floating then
        hl.dispatch(hl.dsp.window.float({ action = a.float and "enable" or "disable", window = "address:" .. win.address }))
    end
    if a.float and a.w > 0 then place(win, a.x, a.y, a.w, a.h) end
end)
hl.on("window.close", function(win)
    if not win then return end
    note(win)
    main[win.address] = nil
    save()
end)
hl.on("monitor.removed", function()
    hl.timer(function()
        for _, win in ipairs(hl.get_windows()) do rescue(win) end
    end, { timeout = 1000, type = "oneshot" })
end)
-- Logging out or a crash closes nothing politely, so keep the file fresh
hl.timer(function()
    for _, win in ipairs(hl.get_windows()) do note(win) end
    save()
end, { timeout = 30000, type = "repeat" })

load()
for _, win in ipairs(hl.get_windows()) do
    rescue(win)
    follow(win)
end
