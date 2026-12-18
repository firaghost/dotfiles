require("custom.tvmode")
require("custom.remember")
require("custom.minimize")

-- Quick, soft workspace switch (was a 0.7s full-width slide)
hl.config({ general = { gaps_workspaces = 0 } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "emphasizedDecel", style = "slidefade 15%" })

-- Only a lone Super tap opens search: any other key, click or scroll while Super is held cancels it
local function cancel_search() hl.dispatch(hl.dsp.global("quickshell:searchToggleReleaseInterrupt")) end
hl.on("input.keyboard.key", function(code, _, state)
    local is_super = code == 133 or code == 134
    if state == 1 and not is_super and (hl.is_key_down("Super_L") or hl.is_key_down("Super_R")) then
        cancel_search()
    end
end)
for _, m in ipairs({ "mouse:272", "mouse:273", "mouse:274", "mouse_up", "mouse_down" }) do
    hl.bind("SUPER + " .. m, cancel_search, { non_consuming = true, transparent = true })
end

-- Glass look: shell panels and terminals are see-through with blur behind them
for _, name in ipairs({ "bar", "frame", "sidebarRight", "sidebarLeft", "mediaControls", "overview", "notificationPopup", "dock" }) do
    hl.layer_rule({ match = { namespace = "quickshell:" .. name }, ignore_alpha = name == "dock" and 0.3 or 0.05 }) -- Low, or the blur stops short of the soft edge and looks jagged
end
-- Panels that open over windows blur those windows, not just the wallpaper
for _, name in ipairs({ "sidebarRight", "sidebarLeft", "mediaControls", "overview", "notificationPopup", "dock" }) do
    hl.layer_rule({ match = { namespace = "quickshell:" .. name }, xray = false })
end
hl.config({ decoration = { rounding = 22, blur = { xray = false, noise = 0 } } })
hl.layer_rule({ match = { namespace = "quickshell:sidebarRight" }, animation = "slide right" })
hl.layer_rule({ match = { namespace = "quickshell:sidebarLeft" }, animation = "slide left" })
hl.layer_rule({ match = { namespace = "quickshell:notch" }, no_anim = true }) -- It unfolds by itself
hl.window_rule({ match = { class = "^(foot|kitty)$" }, no_blur = false })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, bezier = "emphasizedDecel", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "emphasizedDecel", style = "popin 95%" })

-- Windows reach the screen edges; the see-through border would leave a 1px line of wallpaper
hl.workspace_rule({ workspace = "r[1-100]", gaps_out = 0, border_size = 0 })
