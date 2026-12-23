-- archlinux: desktop tower (Ryzen 5 9600X). The NVIDIA RTX 5070 drives the one monitor (3440x1440,
-- HDMI). The AMD iGPU has nothing plugged in.
-- This machine hosts Khimaira's daemon and rosters, so it must never sleep on its own: hyprland.lua
-- starts no idle timer on a machine without a battery until one is chosen in Super+I.
return function(ctx)
    --- /dev/dri/cardN paths, NVIDIA (vendor 0x10de) first. Detected at config time because card
    --- numbering can change between boots and kernels.
    local nvidia, others = {}, {}
    for n = 0, 9 do
        local f = io.open("/sys/class/drm/card" .. n .. "/device/vendor", "r")
        if f then
            local vendor = f:read("*l") or ""
            f:close()
            table.insert(vendor == "0x10de" and nvidia or others, "/dev/dri/card" .. n)
        end
    end
    -- Hyprland renders on the first device listed.
    if #nvidia > 0 then
        for _, path in ipairs(others) do table.insert(nvidia, path) end
        hl.env("AQ_DRM_DEVICES", table.concat(nvidia, ":"))
        hl.env("LIBVA_DRIVER_NAME", "nvidia")
        hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
        hl.env("NVD_BACKEND", "direct")
    end

    -- Scale 1, like GNOME here.
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
end
