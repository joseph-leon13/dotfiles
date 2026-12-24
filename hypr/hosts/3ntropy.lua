-- 3ntropy: ThinkPad T14s 2-in-1 Gen 1 (Intel, 14" 1920x1200 touchscreen + Wacom pen).
-- Tablet mode: scripts/hypr-tablet (rotation, keyboard/touchpad off when folded) and squeekboard.
return function(ctx)
    -- Internal panel at scale 1 like GNOME; external displays preferred/auto.
    hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })
    hl.monitor({ output = "",      mode = "preferred", position = "auto", scale = "auto" })

    -- Pen and touchscreen map to the built-in panel; hypr-tablet updates `transform` on rotation.
    hl.config({
        input = {
            tablet      = { output = "eDP-1", transform = 0 },
            touchdevice = { output = "eDP-1", transform = 0 },
        },
    })

    hl.on("hyprland.start", function()
        hl.exec_cmd("squeekboard")
        hl.exec_cmd(ctx.scripts .. "/hypr-tablet")
    end)

    hl.bind(ctx.mod .. " + K", hl.dsp.exec_cmd(ctx.scripts .. "/osk-toggle"), { description = "System: On-screen keyboard" })
    -- Notebook Tutor: start the backend if needed, open or focus the app window.
    hl.bind(ctx.mod .. " + SHIFT + T", hl.dsp.exec_cmd(ctx.home .. "/dev/math-tutor/ops/run-tutor.sh"), { description = "Apps: Notebook Tutor" })

    -- Notebook Tutor: the Chromium app window (chromium --app=http://127.0.0.1:5173) goes fullscreen.
    hl.window_rule({
        name  = "math-tutor-fullscreen",
        match = { class = "^chrome-127\\.0\\.0\\.1.*" },
        fullscreen = true,
    })
end
