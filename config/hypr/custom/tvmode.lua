-- TV mode: SUPER+ALT+P cycles extended -> mirror -> TV only. A config reload resets to extended.
local TV, LAPTOP = "HDMI-A-1", "eDP-1"
local SOUND = HOME .. "/.config/hypr/custom/scripts/tv-sound.sh "
local modes = { "Extended", "Mirror", "TV only" }
local mode = 1

local function tv_connected()
    for card = 0, 3 do
        local f = io.open("/sys/class/drm/card" .. card .. "-" .. TV .. "/status")
        if f then
            local status = f:read("*l")
            f:close()
            if status == "connected" then return true end
        end
    end
    return false
end

local function apply(new)
    mode = new
    -- Laptop comes on before the TV changes, so there is always a working screen
    if mode ~= 3 then
        hl.monitor({ output = LAPTOP, mode = "preferred", position = "auto", scale = 1, disabled = false })
    end
    -- LG TV is 4K: scale 2 so text is readable from a distance
    hl.monitor({ output = TV, mode = "3840x2160@60", position = "auto", scale = 2, mirror = mode == 2 and LAPTOP or "" })
    if mode == 3 then
        hl.monitor({ output = LAPTOP, disabled = true })
    end
end

function tv_mode_next()
    if not tv_connected() then
        hl.exec_cmd("notify-send -a 'TV mode' 'TV is not connected'")
        return
    end
    apply(mode % 3 + 1)
    hl.exec_cmd(SOUND .. (mode == 1 and "off" or "on"))
    hl.exec_cmd("notify-send -a 'TV mode' '" .. modes[mode] .. "'")
end

-- TV unplugged: bring the laptop screen back
hl.on("monitor.removed", function()
    if mode ~= 1 and not tv_connected() then
        apply(1)
        hl.exec_cmd(SOUND .. "off")
    end
end)

apply(1)
hl.workspace_rule({ workspace = "9", monitor = TV, default = true })
hl.workspace_rule({ workspace = "10", monitor = TV })
hl.bind("SUPER + ALT + P", tv_mode_next, { description = "Screen: Cycle TV mode (extended, mirror, TV only)" })
