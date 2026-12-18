-- Minimize, like on a Mac: windows wait on a hidden workspace and show up as icons in the bar.
-- Super+H minimizes, Super+Shift+H brings the last one back. Focusing a minimized window any
-- other way (bar icon, notification, app launcher) brings it back too.
-- The bar icons and button are in quickshell/ii/modules/ii/bar/MinimizedWindows.qml
local HIDDEN = "special:minimized"
local order = {} -- addresses, newest last

local function hidden(win) return win.workspace and win.workspace.name == HIDDEN end
local function id(win) return "address:" .. win.address end
local function forget(address)
    for i = #order, 1, -1 do
        if order[i] == address then table.remove(order, i) end
    end
end

local function minimize(win)
    if not win or hidden(win) then return end
    hl.dispatch(hl.dsp.window.move({ workspace = HIDDEN, follow = false, window = id(win) }))
end

local function restore(win) -- Onto the workspace you are looking at
    local m = hl.get_active_monitor()
    if not win or not hidden(win) or not m or not m.active_workspace then return end
    forget(win.address)
    hl.dispatch(hl.dsp.window.move({ workspace = m.active_workspace.id, follow = false, window = id(win) }))
    local shown = hl.get_active_monitor().active_special_workspace
    if shown and shown.name == HIDDEN then hl.dispatch(hl.dsp.workspace.toggle_special("minimized")) end
    hl.dispatch(hl.dsp.focus({ window = id(win) }))
end

hl.bind("SUPER + H", function() minimize(hl.get_active_window()) end, { description = "Window: Minimize to the bar" })
hl.bind("SUPER + SHIFT + H", function()
    for i = #order, 1, -1 do
        local win = hl.get_window("address:" .. order[i])
        if win and hidden(win) then return restore(win) end
        table.remove(order, i)
    end
end, { description = "Window: Bring back the last minimized" })

hl.on("window.minimize", function(win, state) -- The app's own minimize button
    if state == false then restore(win) else minimize(win) end
end)
hl.on("window.active", function(win)
    if win and hidden(win) then restore(win) end
end)
hl.on("window.move_to_workspace", function(win) -- However it got there
    if win and hidden(win) then
        forget(win.address)
        order[#order + 1] = win.address
    end
end)
hl.on("window.close", function(win)
    if win then forget(win.address) end
end)
for _, win in ipairs(hl.get_windows()) do
    if hidden(win) then order[#order + 1] = win.address end
end
