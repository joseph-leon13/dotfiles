-- Laptop and external displays: F7, scripts/screens, or the popup of Aether's desktop shell.
--   both      side by side (the default)
--   mirror    the same picture on both
--   external  only the external display
--   laptop    only the laptop's own
-- The choice is kept per machine, so a config reload or the next login does not undo it. "external"
-- only ever counts while an external display is there: unplug it and the laptop's own comes back.
return function(home)
    local own = os.getenv("HYPR_OWN_DISPLAY") or "eDP-1"
    local file = (os.getenv("XDG_STATE_HOME") or home .. "/.local/state") .. "/hypr/displays"
    local modes = { both = true, mirror = true, external = true, laptop = true }

    local function saved()
        local handle = io.open(file, "r")
        local mode = handle and handle:read("*l")
        if handle then handle:close() end
        return modes[mode] and mode or "both"
    end

    local function externalIsThere()
        for _, monitor in ipairs(hl.get_monitors({ all = true })) do
            if monitor.name ~= own and monitor.name ~= "FALLBACK" then return true end
        end
        return false
    end

    local function apply()
        local mode = saved()
        hl.monitor({ output = own, mode = "preferred", position = "auto", scale = "auto",
            disabled = mode == "external" and externalIsThere() })
        hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto",
            disabled = mode == "laptop", mirror = mode == "mirror" and own or "" })
    end

    -- For `hyprctl eval 'displays("mirror")'`.
    function displays(mode)
        if not modes[mode] then error("unknown display mode: " .. tostring(mode)) end
        local handle = assert(io.open(file, "w"))
        handle:write(mode, "\n")
        handle:close()
        apply()
    end

    -- Without a choice the host file's own rules stay as they are.
    if saved() ~= "both" then apply() end
    local function changed()
        if saved() == "external" then hl.timer(apply, { timeout = 200, type = "oneshot" }) end
    end
    hl.on("monitor.added", changed)
    hl.on("monitor.removed", changed)
end
