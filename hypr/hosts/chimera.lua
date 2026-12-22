-- chimera: ThinkPad P16v Gen 3. Intel Arrow Lake iGPU drives eDP-1 and the external DP/HDMI
-- outputs; the NVIDIA RTX PRO 1000 (Blackwell) stays free for offload (`prime-run <app>`).
return function(ctx)
    --- /dev/dri/cardN paths for Intel (vendor 0x8086) first, then any other GPU. Detected at
    --- config time because card numbering can change between boots/kernels.
    local function drmDevicesIntelFirst()
        local intel, others = {}, {}
        for n = 0, 9 do
            local f = io.open("/sys/class/drm/card" .. n .. "/device/vendor", "r")
            if f then
                local vendor = f:read("*l") or ""
                f:close()
                local path = "/dev/dri/card" .. n
                if vendor == "0x8086" then table.insert(intel, path) else table.insert(others, path) end
            end
        end
        for _, p in ipairs(others) do table.insert(intel, p) end
        return table.concat(intel, ":")
    end

    -- Aquamarine renders on the first device listed: the iGPU. NVIDIA remains available for offload.
    local devices = drmDevicesIntelFirst()
    if devices ~= "" then hl.env("AQ_DRM_DEVICES", devices) end

    -- Built-in panel at preferred resolution and auto scale; any external display preferred/auto.
    hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = "auto" })
    hl.monitor({ output = "",      mode = "preferred", position = "auto", scale = "auto" })
end
