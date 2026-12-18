hl.bind("CTRL+SUPER+ALT+Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), {description = "Edit user keybinds"} )
-- Copilot key sends Super+Shift+F23, which the layout renames to XF86Assistant, so bind its keycode
hl.bind("SUPER + SHIFT + code:201", hl.dsp.exec_cmd(terminal), { description = "App: Terminal (Copilot key)" })

-- Media keys and headset buttons go to what is playing right now, not to the first open player
for keys, action in pairs({
    ["XF86AudioPlay"] = "playPause", ["XF86AudioPause"] = "playPause", ["SUPER + SHIFT + P"] = "playPause",
    ["XF86AudioNext"] = "next", ["SUPER + SHIFT + N"] = "next",
    ["XF86AudioPrev"] = "previous", ["SUPER + SHIFT + B"] = "previous",
}) do
    local fallback = ({ playPause = "play-pause", next = "next", previous = "previous" })[action]
    hl.unbind(keys)
    hl.bind(keys, hl.dsp.exec_cmd("qs -c ii ipc call mpris " .. action .. " || playerctl " .. fallback), { locked = true, description = "Media: " .. fallback })
end

-- Notch buddy: talk to it
hl.bind("SUPER + Space", hl.dsp.exec_cmd("qs -c ii ipc call buddy voice"), { description = "Shell: Talk to the notch buddy (press again to send)" })
