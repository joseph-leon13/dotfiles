-- Test of hypr/grids.lua with made-up windows and a stand-in for Hyprland: `lua tests/hypr_grids.lua`.
local folder = arg[0]:match("^(.*)/[^/]*$") or "."
local file = arg[1] or folder .. "/../hypr/grids.lua"
local module = dofile(file)

local SCREEN = { x = 0, y = 40, w = 3440, h = 1400 }
local statePath, loginPath, teamsPath = os.tmpname(), os.tmpname(), os.tmpname()

---- HYPRLAND'S PART ----

local windows, providers, events, layout, active, sent = {}, {}, {}, "dwindle", nil, {}
local pointer = { x = 0, y = 0 }

local function open(title, space)
    local window = { title = title, mapped = true, floating = false, tags = {}, workspace = { id = space or 1 } }
    window.address = "0x" .. (#windows + 1) .. "a" .. title:gsub("%W", "")
    windows[#windows + 1] = window
    return window
end
local function by(address)
    for i, window in ipairs(windows) do
        if "address:" .. window.address == address then return window, i end
    end
end
local function context(count)
    local targets = {}
    for _, window in ipairs(windows) do
        if window.workspace.id == 1 and not window.floating and #targets < (count or 99) then
            targets[#targets + 1] = {
                window = window,
                place = function(_, box) window.box = box end,
            }
        end
    end
    return { area = SCREEN, targets = targets }
end
local function draw(count)
    local provider = providers[layout:match("^lua:(.*)")]
    if provider then provider.recalculate(context(count)) end
end

local function dispatcher(name)
    return function(options) return { name = name, options = options } end
end
hl = {
    dsp = {
        layout = dispatcher("layout"),
        global = dispatcher("global"),
        focus = dispatcher("focus"),
        window = { tag = dispatcher("tag"), move = dispatcher("move"), resize = dispatcher("resize") },
    },
    layout = { register = function(name, provider) providers[name] = provider end },
    config = function(options)
        layout = options.general.layout
        -- As Hyprland does, the windows arrive one by one.
        for count = 1, #windows do draw(count) end
    end,
    dispatch = function(action)
        sent[#sent + 1] = action.name
        if action.name == "layout" and layout ~= "dwindle" then
            providers[layout:match("^lua:(.*)")].layout_msg(context(), action.options)
        elseif action.name == "tag" then
            local sign, tag = action.options.tag:match("^([+-])(.+)$")
            local kept = {}
            for _, other in ipairs(by(action.options.window).tags) do
                if other ~= tag then kept[#kept + 1] = other end
            end
            if sign == "+" then kept[#kept + 1] = tag end
            by(action.options.window).tags = kept
        elseif action.name == "focus" and action.options.window then
            active = by(action.options.window)
        end
    end,
    exec_cmd = function() sent[#sent + 1] = "notice" end,
    timer = function(callback) callback() end,
    window_rule = function() end,
    on = function(event, callback) events[event] = callback end,
    get_window = by,
    get_windows = function() return windows end,
    get_active_window = function() return active end,
    get_cursor_pos = function() return pointer end,
    get_active_workspace = function() return { id = 1 } end,
    get_monitors = function() return { 1 } end,
}

---- CHECKS ----

local function check(isFull, what)
    local sum, shown = 0, {}
    for _, window in ipairs(windows) do
        if window.workspace.id == 1 and not window.floating then shown[#shown + 1] = window end
    end
    for i, window in ipairs(shown) do
        local a = assert(window.box, what .. ": no place for " .. window.title)
        assert(a.x > -0.1 and a.y > 39.9 and a.x + a.w < 3440.1 and a.y + a.h < 1440.1, what .. ": outside")
        assert(a.w > 100 and a.h > 90, what .. ": too small")
        sum = sum + a.w * a.h
        for j = i + 1, #shown do
            local b = shown[j].box
            assert(
                a.x + a.w <= b.x + 0.1 or b.x + b.w <= a.x + 0.1 or a.y + a.h <= b.y + 0.1 or b.y + b.h <= a.y + 0.1,
                what .. ": " .. window.title .. " lies over " .. shown[j].title
            )
        end
    end
    if isFull then assert(math.abs(sum - SCREEN.w * SCREEN.h) < 5, what .. ": a hole") end
end
local function place(window)
    return string.format("%.0f %.0f %.0f %.0f", window.box.x, window.box.y, window.box.w, window.box.h)
end
local function isLocked(window) return window.tags[1] == "locked" end
local function start()
    return module.start({ choicePath = statePath, loginPath = loginPath, teamsPath = teamsPath, colours = {} })
end

local grids = start()
assert(grids.layout() == "dwindle", "normal tiles come first")

-- Every grid with 1 to 30 windows.
for count = 1, 30 do
    open("w" .. count)
    for _, name in ipairs(module.names) do
        if name ~= "normal" then
            grids.choose(name)
            check(true, name .. " with " .. count)
        end
    end
end

-- Nothing can be locked in normal tiles, and choosing them lets the locked ones go.
windows = {}
local names = { "echo", "CODEX · MASTER · alpha", "delta", "bravo", "charlie", "golf", "foxtrot", "hotel" }
for _, title in ipairs(names) do open(title) end
active = windows[3]
grids.choose("normal")
grids.lock()
assert(not isLocked(active) and sent[#sent] == "notice")
grids.choose("even")
grids.lock()
assert(isLocked(active))
grids.choose("normal")
assert(not isLocked(active))

-- The large one first, then by name.
grids.choose("big")
grids.enlarge(windows[6].address)
grids.tidy()
local shown = { table.unpack(windows) }
table.sort(shown, function(a, b) return a.box.x < b.box.x or a.box.x == b.box.x and a.box.y < b.box.y end)
local order = {}
for i, window in ipairs(shown) do order[i] = window.title:match("%a+$") end
assert(table.concat(order, " ") == "golf alpha bravo charlie delta echo foxtrot hotel", table.concat(order, " "))
assert(shown[1].box.h > shown[2].box.h * 1.9)

-- The large one stays large while a small one is locked.
local largePlace = place(shown[1])
grids.lock(shown[8].address)
assert(place(shown[1]) == largePlace, "still large")
check(true, "one small one locked")
grids.lock(shown[8].address)

-- Locked ones stay while others come and go, also through a reload.
local kept = { windows[5], windows[6] }
for _, window in ipairs(kept) do grids.lock(window.address) end
local before = place(kept[1]) .. place(kept[2])
local function held(what) assert(place(kept[1]) .. place(kept[2]) == before, what .. ": a locked one moved") end
for i = 1, 8 do
    open("new" .. i)
    draw()
    check(true, "more windows")
    held("more windows")
end
grids = start()
hl.config({ general = { layout = grids.layout() } })
held("reload")
check(true, "reload")
assert(isLocked(kept[1]) and isLocked(kept[2]) and grids.layout() == "lua:grid-big")
for _ = 1, 10 do
    for i = #windows, 1, -1 do
        if windows[i] ~= kept[1] and windows[i] ~= kept[2] then
            table.remove(windows, i)
            break
        end
    end
    draw()
    check(false, "fewer windows")
    held("fewer windows")
end

-- A window dragged onto another, and a tab group that shows another tab.
open("one")
open("two")
draw()
local a, b = #windows - 1, #windows
local places = { place(windows[a]), place(windows[b]) }
windows[a], windows[b] = windows[b], windows[a]
draw()
assert(place(windows[a]) == places[1] and place(windows[b]) == places[2], "dragged")
local _, at = by("address:" .. kept[1].address)
local tab = open("tab")
table.remove(windows)
windows[at] = tab
draw()
assert(isLocked(tab), "the lock follows the tab")
windows[at] = kept[1]
draw()
held("tabs")

-- Resizing locks at the new size, stays on the screen and never covers a locked one.
active = windows[a]
local old = active.box
grids.resize(-40, 0)
assert(isLocked(active) and math.abs(active.box.w - old.w + 40) < 1, "resize")
for _ = 1, 200 do
    grids.resize(40, 40)
    check(false, "resize")
    held("resize")
end
grids.unlockAll()
assert(not isLocked(active))
check(true, "unlock all")

-- Moving swaps neighbours, but not with a locked one.
grids.choose("even")
grids.tidy()
active = windows[a]
local moved = false
for _, direction in ipairs({ "left", "right", "up", "down" }) do
    local was = place(active)
    grids.move(direction)
    moved = moved or place(active) ~= was
    check(true, "move " .. direction)
end
assert(moved, "move")
for _, window in ipairs(windows) do grids.lock(window.address) end
local was = place(active)
for _, direction in ipairs({ "left", "right", "up", "down" }) do grids.move(direction) end
assert(place(active) == was, "a locked one does not move")

-- No room beside the locked ones: everyone shares.
open("late")
draw()
check(true, "no room")

-- A floating window is let go.
active.floating = true
draw()
check(false, "floating")
assert(not isLocked(active))

-- The last window closes while it is locked. A new one with its address starts free.
windows = {}
events["window.close"]()
local last = open("last")
draw()
grids.lock(last.address)
assert(isLocked(last))
windows = {}
local new = open("last")
assert(new.address == last.address)
events["window.open_early"](new)
draw()
grids.tidy()
assert(not isLocked(new), "a new window is not locked")
grids.lock(new.address)
windows = {}
events["window.close"]()
local lines = 0
for _ in io.lines(loginPath) do lines = lines + 1 end
assert(lines <= 1, "closed windows are forgotten")

---- THE TEAMS VIEW ----

windows = {}
events["window.close"]()
grids.choose("teams")
local seats = {}
for _, title in ipairs({
    "lead-a | A | lead", "a1 | A", "a2 | A", "a3 | A", "lead-b | B team | lead", "b1 | B team", "alone", "c1 | C", "c2 | C",
}) do
    seats[title:match("^%S+")] = open(title)
end
draw()
local function isSeen(window) return window.box.y < 1440 end
local function seen(expected, what)
    local tops, below = {}, {}
    for _, window in ipairs(windows) do
        if isSeen(window) then
            local row = window.box.y < 41 and tops or below
            row[#row + 1] = window
        end
    end
    table.sort(tops, function(m, n) return m.box.x < n.box.x end)
    local names = {}
    for i, window in ipairs(tops) do
        names[i] = window.title:match("^%S+")
        assert(math.abs(window.box.w - SCREEN.w / #tops) < 1 and math.abs(window.box.x - (i - 1) * window.box.w) < 1, what)
    end
    assert(#below <= 1 and (not below[1] or math.abs(below[1].box.w - SCREEN.w) < 1), what .. ": one window below")
    local got = table.concat(names, " ") .. " / " .. (below[1] and below[1].title:match("^%S+") or "")
    assert(got == expected, what .. ": " .. got)
    -- Only the lead of the one below is marked. Titles that name no team are left out.
    local team = below[1] and below[1].title:match("| (%S+)")
    for _, window in ipairs(windows) do
        if team and window.title:find("|", 1, true) then
            local isIts = window.box.y < 41 and window.title:match("| (%S+)") == team
            assert((window.tags[1] == "leading") == isIts, what .. ": the marked lead, " .. window.title)
        end
    end
end
local ALL = "lead-a lead-b c1 alone / "
seen(ALL .. "a1", "leads on top, one member below")

-- Turning shows the members one after the other and goes round; sizes stay.
local size = place(seats["a1"]):match("(%S+ %S+)$")
active = seats["a1"]
grids.turn(1)
seen(ALL .. "a2", "one step")
assert(active == seats["a2"], "typing goes to the visible one")
assert(place(seats["a2"]):match("(%S+ %S+)$") == size and place(seats["a1"]):match("(%S+ %S+)$") == size, "sizes stay")
active = seats["lead-a"]
grids.turn(1)
grids.turn(1)
seen(ALL .. "a1", "around")
grids.turn(-1)
seen(ALL .. "a3", "backwards")
assert(active == seats["a3"], "typing goes from the lead to the one it turned to")

-- Scrolling: over another lead it first shows that team, sideways it goes to the next one.
pointer = { x = seats["lead-a"].box.x + 50, y = 500 }
grids.scroll(1)
seen(ALL .. "a1", "over its lead")
pointer = { x = seats["c1"].box.x + 50, y = 500 }
grids.scroll(1)
seen(ALL .. "c2", "over another lead")
assert(active == seats["c2"], "typing goes to its member")
pointer = { x = 50, y = 1300 }
active = seats["c2"]
grids.scroll(-1, true)
seen(ALL .. "b1", "sideways")
assert(active == seats["b1"], "typing goes along")
active = seats["lead-b"]
grids.scroll(1, true)
assert(active == seats["c2"], "scrolled below, typing goes below")
grids.scroll(-1, true)
grids.scroll(-1, true)
grids.scroll(-1, true)
seen(ALL .. "a1", "the first team is the end")
pointer = { x = -50, y = 5 }
grids.scroll(1, false, { name = "workspace", options = {} })
assert(sent[#sent] == "workspace", "outside the view it does its usual work")
grids.scroll(1, true)

-- The arrow keys.
active = seats["a1"]
grids.select("up")
assert(active == seats["lead-a"])
grids.select("right")
assert(active == seats["lead-b"])
grids.select("down")
assert(active == seats["b1"])
grids.select("right")
grids.select("right")
assert(active == seats["alone"], "without a member its top window")
seen(ALL, "nobody below")

-- Selected some other way, a hidden one comes into view; a new title moves a window to its team.
active = seats["a3"]
events["window.active"](active)
seen(ALL .. "a3", "followed")
seats["alone"].title = "alone | B team"
events["window.title"](seats["alone"])
seen("lead-a lead-b c1 / a3", "a new team")

-- Left and right move the whole team. Nothing is locked or resized here.
grids.move("right")
seen("lead-b lead-a c1 / a3", "moved")
local unchanged = place(active)
grids.move("down")
grids.lock()
grids.resize(40, 40)
grids.enlarge()
assert(not isLocked(active) and place(active) == unchanged)
grids.tidy()
seen("lead-a lead-b c1 / a3", "sorted by team")

-- More leads than fit scroll sideways, and only when needed.
for i = 1, 5 do
    open("lead" .. i .. " | T" .. i .. " | lead")
    open("one" .. i .. " | T" .. i)
end
draw()
seen("lead-a lead-b c1 lead1 lead2 lead3 / a3", "six fit")
pointer = { x = 50, y = 1300 }
for _ = 1, 5 do grids.scroll(1, true) end
seen("lead-a lead-b c1 lead1 lead2 lead3 / one3", "not needed yet")
grids.scroll(1, true)
seen("lead-b c1 lead1 lead2 lead3 lead4 / one4", "scrolled by one")
for _ = 1, 3 do grids.scroll(1, true) end
seen("c1 lead1 lead2 lead3 lead4 lead5 / one5", "the end")
grids.scroll(-1, true)
seen("c1 lead1 lead2 lead3 lead4 lead5 / one4", "back, still on the screen")
active = seats["lead-a"]
events["window.active"](active)
seen("lead-a lead-b c1 lead1 lead2 lead3 / a3", "a lead off the screen that is selected")
-- Teams from the list, for titles that name none. The title itself wins.
windows = {}
events["window.close"]()
local list = io.open(teamsPath, "w")
list:write("m1 | One\nboss | One | lead\nm2 | One\nother | Two | lead\nno team\n\n")
list:close()
for _, title in ipairs({ "m1", "other", "boss", "m2 | Two", "no team" }) do open(title) end
grids.choose("teams")
seen("boss other no / m1", "teams from the list")
active = windows[4]
events["window.active"](active)
seen("boss other no / m2", "the title wins")

-- The view with the whole team below: all members side by side, in two rows when they would get too narrow.
windows = {}
events["window.close"]()
seats = {}
for _, title in ipairs({ "lead-a | A | lead", "a1 | A", "a2 | A", "a3 | A", "lead-b | B | lead", "b1 | B", "lead-c | C | lead" }) do
    seats[title:match("^%S+")] = open(title)
end
active = seats["a1"]
grids.choose("whole-team")
draw()
local function whole(expected, what)
    local below, tops, covered = {}, 0, 0
    for _, window in ipairs(windows) do
        if isSeen(window) and window.box.y < 41 then
            tops = tops + 1
        elseif isSeen(window) then
            below[#below + 1] = window
            covered = covered + window.box.w * window.box.h
        end
    end
    table.sort(below, function(m, n) return m.box.y * 10000 + m.box.x < n.box.y * 10000 + n.box.x end)
    local names = {}
    for i, window in ipairs(below) do names[i] = window.title:match("^%S+") end
    local got = tops .. " / " .. table.concat(names, " ")
    assert(got == expected, what .. ": " .. got)
    assert(#below == 0 or math.abs(covered - SCREEN.w * SCREEN.h / 2) < 10, what .. ": they fill the lower half")
    return below
end
whole("3 / a1 a2 a3", "all members of the team")
assert(seats["lead-a"].tags[1] == "leading" and not seats["lead-b"].tags[1], "their lead is marked")
grids.turn(1)
whole("3 / a1 a2 a3", "turning moves nothing")
assert(active == seats["a2"], "but goes to the next one")
active = seats["a3"]
events["window.active"](active)
grids.turn(1)
assert(active == seats["a1"], "from the one that was clicked, and around")
grids.select("right")
assert(active == seats["a2"], "the arrow goes to the member beside")
grids.select("up")
assert(active == seats["lead-a"], "up to its own lead, whoever is above")
active = seats["a3"]
grids.select("right")
assert(active == seats["b1"], "from the last one to the next team")
whole("3 / b1", "another team")
pointer = { x = 50, y = 1300 }
grids.scroll(1, true)
whole("3 / ", "a lead without members")
assert(active == seats["lead-c"], "typing goes to it")
grids.scroll(1, false, { name = "workspace", options = {} })
whole("3 / ", "below it nothing turns")
assert(sent[#sent] ~= "workspace", "and the workspace stays")
grids.scroll(-1, true)
whole("3 / b1", "back from a lead without members")
assert(active == seats["b1"], "and typing goes to the member")
grids.scroll(-1, true)
for i = 4, 7 do seats["a" .. i] = open("a" .. i .. " | A") end
draw()
local below = whole("3 / a1 a2 a3 a4 a5 a6 a7", "two rows")
assert(below[4].box.y == below[1].box.y and below[5].box.y > below[1].box.y, "four above, three under them")
active = seats["a1"]
events["window.active"](active)
grids.select("down")
assert(active == seats["a5"], "down to the second row")
grids.lock()
assert(not isLocked(active), "nothing is locked here")
grids.choose("teams")
seen("lead-a lead-b lead-c / a5", "back to one member, the one in use")
grids.choose("normal")
active = seats["b1"]
grids.choose("teams")
seen("lead-a lead-b lead-c / b1", "the window in use is never a hidden one")

-- A lead alone, then no team at all: an even grid.
windows = {}
events["window.close"]()
open("only | X | lead")
draw()
check(true, "a lead alone")
windows[1].title = "only"
open("more")
draw()
check(true, "no teams")

os.remove(statePath)
os.remove(loginPath)
os.remove(teamsPath)
print("ok")
