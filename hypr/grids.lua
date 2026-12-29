-- Window grids: ways to arrange a workspace, and windows that keep their size and place.
-- hyprland.lua starts it. The keys there and the bar's popup in khimaira-aether (panels/GridPanel.qml)
-- use the functions below; from outside it is `hyprctl eval 'grids.choose("big")'`.
-- The first window of a workspace is its large one. Locked windows keep their place, the others share
-- what is left. "normal" is Hyprland's own tiling, where nothing can be locked. "teams" has the team
-- leads on top and one member below, "whole-team" all members of that team (teams.lua); both set all places
-- themselves, so nothing is locked there either.
-- Test: tests/hypr_grids.lua.

local folder = debug.getinfo(1, "S").source:match("^@(.*/)") or ""
local teams = dofile(folder .. "teams.lua")

local GRIDS = { "normal", "even", "big", "side", "columns", "teams", "whole-team" }
local TEAM_VIEWS = { teams = true, ["whole-team"] = true }
local CELL_ASPECT = 2 -- a cell is about twice as wide as it is high
local COLUMN = 500 -- columns narrower than this wrap
local SMALLEST = { w = 200, h = 120 } -- nothing gets smaller by hand, and less free space stays empty

local function indexOf(list, value)
    for i, item in ipairs(list) do
        if item == value then return i end
    end
end

---- PLACES (plain arithmetic, no Hyprland) ----

-- `count` windows in even columns, without gaps. The first can take two cells.
local function cells(box, count, cols, isFirstDouble)
    local all = isFirstDouble and count + 1 or count
    cols = math.max(1, math.min(cols, count))
    local places, width = {}, box.w / cols
    for col = 1, cols do
        local high = math.floor(all / cols) + (col <= all % cols and 1 or 0)
        local height, row = box.h / high, 0
        while row < high and #places < count do
            local span = (#places == 0 and isFirstDouble) and math.min(2, high) or 1
            places[#places + 1] = {
                x = box.x + (col - 1) * width,
                y = box.y + row * height,
                w = width,
                h = span * height,
            }
            row = row + span
        end
    end
    return places
end

local function evenColumns(box, count)
    return math.floor(math.sqrt(count * box.w / box.h / CELL_ASPECT) + 0.5)
end

--- Places for `count` windows in one box. `isWhole`: the box is the whole workspace.
local function arrange(grid, box, count, isWhole)
    if count == 0 then return {} end
    if grid == "columns" then return cells(box, count, math.floor(box.w / COLUMN)) end
    if isWhole and grid == "big" and count > 2 then
        return cells(box, count, evenColumns(box, count + 1), true)
    end
    if isWhole and grid == "side" and count > 1 then
        local width = math.max(box.w / 3, math.min(640, box.w / 2))
        local beside = { x = box.x + width, y = box.y, w = box.w - width, h = box.h }
        local places = cells(beside, count - 1, evenColumns(beside, count - 1))
        table.insert(places, 1, { x = box.x, y = box.y, w = width, h = box.h })
        return places
    end
    return cells(box, count, evenColumns(box, count))
end

--- What the taken places leave of the area, as boxes from left to right.
local function freeBoxes(area, taken)
    local edges = { area.x, area.x + area.w }
    for _, box in ipairs(taken) do
        edges[#edges + 1] = box.x
        edges[#edges + 1] = box.x + box.w
    end
    table.sort(edges)
    local free, before = {}, {}
    for i = 1, #edges - 1 do
        local left, right = edges[i], edges[i + 1]
        if right - left > 1 then
            local inside = {}
            for _, box in ipairs(taken) do
                if box.x < right - 1 and box.x + box.w > left + 1 then inside[#inside + 1] = box end
            end
            table.sort(inside, function(a, b) return a.y < b.y end)
            local strip, top = {}, area.y
            local function add(bottom)
                if bottom - top <= 1 then return end
                -- The same height as the box to its left: one wider box.
                for _, box in ipairs(before) do
                    if math.abs(box.y - top) < 1 and math.abs(box.y + box.h - bottom) < 1 then
                        box.w = right - box.x
                        strip[#strip + 1] = box
                        return
                    end
                end
                local box = { x = left, y = top, w = right - left, h = bottom - top }
                strip[#strip + 1] = box
                free[#free + 1] = box
            end
            for _, box in ipairs(inside) do
                add(box.y)
                top = math.max(top, box.y + box.h)
            end
            add(area.y + area.h)
            before = strip
        end
    end
    local usable = {}
    for _, box in ipairs(free) do
        if box.w >= SMALLEST.w and box.h >= SMALLEST.h then usable[#usable + 1] = box end
    end
    return usable
end

local function overlaps(a, b)
    return a.x < b.x + b.w - 1 and b.x < a.x + a.w - 1 and a.y < b.y + b.h - 1 and b.y < a.y + a.h - 1
end

-- Locked places are parts of the area, so they follow a change of screen.
local function toPart(area, box)
    return { x = (box.x - area.x) / area.w, y = (box.y - area.y) / area.h, w = box.w / area.w, h = box.h / area.h }
end
local function toBox(area, part)
    return { x = area.x + part.x * area.w, y = area.y + part.y * area.h, w = part.w * area.w, h = part.h * area.h }
end

--- The large place, if this grid has one and no locked window is in it.
local function largeBox(grid, area, count, taken)
    if grid ~= "big" and grid ~= "side" then return end
    local large = arrange(grid, area, count, true)[1]
    for _, box in ipairs(taken) do
        if overlaps(large, box) then return end
    end
    return large
end

--- The place of every id in `order`.
local function solve(grid, area, order, locked)
    local taken, rest, places = {}, {}, {}
    for _, id in ipairs(order) do
        if locked[id] then
            places[id] = toBox(area, locked[id])
            taken[#taken + 1] = places[id]
        else
            rest[#rest + 1] = id
        end
    end
    -- The large one stays large while others are locked.
    local large = #taken > 0 and #rest > 1 and not locked[order[1]] and largeBox(grid, area, #order, taken)
    if large then
        taken[#taken + 1] = large
        if #freeBoxes(area, taken) > 0 then
            places[order[1]] = large
            table.remove(rest, 1)
        else
            table.remove(taken)
        end
    end
    local boxes = freeBoxes(area, taken)
    if #taken == 0 or (#boxes == 0 and #rest > 0) then
        -- Nothing locked, or no room beside the locked ones: everyone shares.
        for i, box in ipairs(arrange(grid, area, #order, true)) do places[order[i]] = box end
        return places
    end
    local count = {}
    for i in ipairs(boxes) do count[i] = 0 end
    -- Every box gets a window before one gets a second, so that none stays empty without need.
    for _ = 1, #rest do
        local best, most = 1, 0
        for i, box in ipairs(boxes) do
            local share = box.w * box.h / (count[i] + 1) * (count[i] == 0 and 1000 or 1)
            if share > most then best, most = i, share end
        end
        count[best] = count[best] + 1
    end
    local at = 1
    for i, box in ipairs(boxes) do
        for _, place in ipairs(arrange(grid, box, count[i], false)) do
            places[rest[at]] = place
            at = at + 1
        end
    end
    return places
end

--- The window whose place touches this one on that side, by the longest shared edge. One that is not
--- locked goes first.
local function neighbour(places, id, direction, locked)
    local from, best, longest = places[id], nil, 0
    for other, box in pairs(places) do
        local distance, shared
        if direction == "left" or direction == "right" then
            distance = direction == "left" and from.x - (box.x + box.w) or box.x - (from.x + from.w)
            shared = math.min(from.y + from.h, box.y + box.h) - math.max(from.y, box.y)
        else
            distance = direction == "up" and from.y - (box.y + box.h) or box.y - (from.y + from.h)
            shared = math.min(from.x + from.w, box.x + box.w) - math.max(from.x, box.x)
        end
        if other ~= id and locked[other] then shared = shared / 1000 end
        -- Of two equally long edges the upper or left one, so that it is always the same.
        local isFirst = best and math.abs(shared - longest) < 1 and box.y + box.x < places[best].y + places[best].x
        if other ~= id and math.abs(distance) < SMALLEST.h and (shared > longest + (best and 1 or 0) or isFirst) then
            best, longest = other, shared
        end
    end
    return best
end

---- FILES ----

local function readLines(path)
    local file, lines = io.open(path, "r"), {}
    if not file then return lines end
    for line in file:lines() do lines[#lines + 1] = line end
    file:close()
    return lines
end

-- Replaced in one step, so the bar never reads half a file.
local function writeLines(path, lines)
    local file = io.open(path .. ".new", "w")
    if not file then
        os.execute("mkdir -p '" .. path:match("^(.*)/") .. "'")
        file = io.open(path .. ".new", "w")
    end
    if not file then return end
    file:write(table.concat(lines, "\n"), "\n")
    file:close()
    os.rename(path .. ".new", path)
end

--- options: choicePath (kept: the grid and the large window's title), loginPath (until logout: order
--- and locks, so that a reload keeps them), teamsPath (teams of windows whose title names none, written
--- like such a title, one a line), colours (active and locked).
local function start(options)
    local kept = readLines(options.choicePath)
    local choice = indexOf(GRIDS, kept[1]) and kept[1] or "normal"
    local large = kept[2] or ""

    -- What a window is called in the teams view. A team in the title itself always wins.
    local listed = {}
    local function readTeams()
        listed = {}
        for _, line in ipairs(options.teamsPath and readLines(options.teamsPath) or {}) do
            local name, team = teams.parse(line)
            if team then listed[name] = line end
        end
    end
    readTeams()
    local function captionOf(window)
        local title = window and window.title or ""
        return listed[title] or title
    end

    -- By workspace id: `order` as shown, `seen` as Hyprland last listed them, `locked` parts of the
    -- area, `places` as last given. All by window address. In the teams view also its `teams`, the
    -- `hidden` windows, and what is looked at in `view` (see teams.lua).
    local spaces = {}
    local function spaceOf(key)
        spaces[key] = spaces[key] or { order = {}, seen = {}, locked = {}, places = {}, hidden = {}, view = { shown = {} } }
        return spaces[key]
    end
    for _, line in ipairs(readLines(options.loginPath)) do
        local key, id, x, y, w, h = line:match("^(%S+) (%S+) ?(%S*) ?(%S*) ?(%S*) ?(%S*)$")
        if key then
            local space = spaceOf(key)
            space.order[#space.order + 1] = id
            if h ~= "" then
                space.locked[id] = { x = tonumber(x), y = tonumber(y), w = tonumber(w), h = tonumber(h) }
            end
        end
    end
    local function saveLogin()
        local lines = {}
        for key, space in pairs(spaces) do
            for _, id in ipairs(space.order) do
                local part = space.locked[id]
                local place = part and string.format(" %.6f %.6f %.6f %.6f", part.x, part.y, part.w, part.h) or ""
                lines[#lines + 1] = key .. " " .. id .. place
            end
        end
        writeLines(options.loginPath, lines)
    end

    local function notice(text)
        hl.exec_cmd("notify-send -e -a Windows 'Window grid' '" .. text .. "'")
    end

    -- Tags give windows their borders: the locked ones, which the bar also finds by it, and in the teams
    -- view the lead whose member is below.
    local function mark()
        local wanted = { locked = {}, leading = {} }
        for _, space in pairs(spaces) do
            for id in pairs(space.locked) do wanted.locked[id] = true end
            local team = TEAM_VIEWS[choice] and space.teams and teams.named(space.teams, space.view.team)
            if team and #team.members > 0 then wanted.leading[team.lead] = true end
        end
        for _, window in ipairs(hl.get_windows()) do
            local tags = type(window.tags) == "table" and window.tags or { window.tags }
            for tag, ids in pairs(wanted) do
                local isMarked = indexOf(tags, tag) ~= nil
                if isMarked ~= (ids[window.address] or false) then
                    hl.dispatch(hl.dsp.window.tag({
                        tag = (isMarked and "-" or "+") .. tag,
                        window = "address:" .. window.address,
                    }))
                end
            end
        end
    end

    local function forget(id)
        for _, space in pairs(spaces) do
            space.locked[id] = nil
            local at = indexOf(space.order, id)
            if at then table.remove(space.order, at) end
        end
    end

    -- Not while Hyprland is placing windows, but right after.
    local isWaiting = false
    local function settleLater()
        if isWaiting then return end
        isWaiting = true
        hl.timer(function()
            isWaiting = false
            for _, space in pairs(spaces) do
                for _, id in ipairs({ table.unpack(space.order) }) do
                    if not hl.get_window("address:" .. id) then forget(id) end
                end
            end
            mark()
            saveLogin()
        end, { timeout = 30, type = "oneshot" })
    end

    -- The last window of a workspace closes without a new layout, and a new window can get the address
    -- of a closed one.
    hl.on("window.close", settleLater)
    hl.on("window.open_early", function(window)
        if window then forget(window.address) end
    end)

    ---- LAYOUT ----

    -- Hyprland's own changes: two windows swapped by dragging, or a tab group that shows another tab.
    local function follow(space, now)
        if #now ~= #space.seen then return end
        local changed = {}
        for i, id in ipairs(now) do
            if space.seen[i] ~= id then changed[#changed + 1] = i end
        end
        local old, new = space.seen[changed[1]], now[changed[1]]
        if #changed == 1 and not indexOf(space.order, new) and indexOf(space.order, old) then
            space.order[indexOf(space.order, old)] = new
            space.locked[new], space.locked[old] = space.locked[old], nil
            return settleLater()
        end
        local moved = {}
        for i, id in ipairs(now) do
            if not indexOf(space.seen, id) then return end
            if space.seen[i] ~= id then moved[#moved + 1] = id end
        end
        if #moved ~= 2 or space.locked[moved[1]] or space.locked[moved[2]] then return end
        local a, b = indexOf(space.order, moved[1]), indexOf(space.order, moved[2])
        if a and b then space.order[a], space.order[b] = space.order[b], space.order[a] end
    end

    local function isComing(id, workspace)
        local window = hl.get_window("address:" .. id)
        return window
            and window.mapped
            and not window.floating
            and not window.group
            and window.workspace
            and workspace
            and window.workspace.id == workspace.id
    end

    local function place(grid, ctx)
        if #ctx.targets == 0 then return end
        local workspace = ctx.targets[1].window and ctx.targets[1].window.workspace
        local space = spaceOf(workspace and tostring(workspace.id) or "?")
        local now, byId = {}, {}
        for i, target in ipairs(ctx.targets) do
            local id = target.window and target.window.address or ("none" .. i)
            now[i], byId[id] = id, target
        end
        follow(space, now)
        -- After a reload or a change of grid the windows arrive one by one, so one that is missing here
        -- is only forgotten when it is gone from the workspace.
        local all, order, isChanged = {}, {}, false
        for _, id in ipairs(space.order) do
            if byId[id] or isComing(id, workspace) then
                all[#all + 1] = id
            else
                space.locked[id] = nil
                isChanged = true
            end
        end
        for _, id in ipairs(now) do
            if not indexOf(all, id) then
                all[#all + 1] = id
                isChanged = true
            end
        end
        for _, id in ipairs(all) do
            if byId[id] then order[#order + 1] = id end
        end
        space.order, space.seen = all, now
        space.area = { x = ctx.area.x, y = ctx.area.y, w = ctx.area.w, h = ctx.area.h }
        space.view.isWhole = grid == "whole-team"
        space.teams = TEAM_VIEWS[grid] and teams.group(order, function(id)
            return captionOf(byId[id].window)
        end) or nil
        if space.teams then
            space.places, space.hidden = teams.places(space.area, space.teams, space.view)
        else
            space.places, space.hidden = solve(grid, space.area, order, space.locked), {}
        end
        for id, box in pairs(space.places) do byId[id]:place(box) end
        if isChanged then settleLater() end
    end

    for _, grid in ipairs(GRIDS) do
        if grid ~= "normal" then
            hl.layout.register("grid-" .. grid, {
                recalculate = function(ctx) place(grid, ctx) end,
                -- "refresh" from here. Messages for other layouts, like Super+J, change nothing.
                layout_msg = function(ctx)
                    place(grid, ctx)
                    return true
                end,
            })
        end
    end

    ---- WHAT CAN BE DONE ----

    local grids = {}

    function grids.layout() return choice == "normal" and "dwindle" or "lua:grid-" .. choice end

    local function refresh()
        hl.dispatch(hl.dsp.layout("refresh"))
        mark()
        saveLogin()
    end
    local function saveChoice() writeLines(options.choicePath, { choice, large }) end

    --- The tiled window with this address, or the active one, and its workspace here.
    local function find(address)
        local window
        if address then
            window = hl.get_window("address:" .. address)
        else
            window = hl.get_active_window()
        end
        if not window or window.floating or not window.workspace then return end
        local space = spaces[tostring(window.workspace.id)]
        if space and space.places[window.address] then return window.address, space, window end
    end

    local followLater -- see the teams views

    local function hasLocks() return choice ~= "normal" and not TEAM_VIEWS[choice] end

    function grids.choose(grid)
        if not indexOf(GRIDS, grid) then return end
        choice = grid
        readTeams()
        if not hasLocks() then
            for _, space in pairs(spaces) do space.locked = {} end
        end
        saveChoice()
        hl.config({ general = { layout = grids.layout() } })
        mark()
        saveLogin()
        followLater()
    end

    --- Locks a window where it is, or lets it go.
    function grids.lock(address)
        if TEAM_VIEWS[choice] then return notice("The teams view keeps every lead in place by itself.") end
        if choice == "normal" then return notice("Choose a grid first. Normal tiles cannot be locked.") end
        local id, space = find(address)
        if not id then return notice("Only a tiled window can be locked.") end
        space.locked[id] = not space.locked[id] and toPart(space.area, space.places[id]) or nil
        refresh()
    end

    function grids.unlockAll()
        for _, space in pairs(spaces) do space.locked = {} end
        refresh()
    end

    --- By name, the large window first. In "CODEX · MASTER · build3" the name is build3. In the teams view
    --- by team, then by name.
    function grids.tidy()
        local workspace = hl.get_active_workspace()
        local space = workspace and spaces[tostring(workspace.id)]
        if choice == "normal" or not space then return notice("Choose a grid first.") end
        local key = {}
        for i, id in ipairs(space.order) do
            local window = hl.get_window("address:" .. id)
            local title = window and window.title or ""
            local name = title:match("^.*·%s*(.+)$") or title
            local _, team = teams.parse(captionOf(window))
            local first = title == large and "0" or "1"
            if TEAM_VIEWS[choice] then first = (team or ""):lower() end
            key[id] = string.format("%s\0%s\0%s\0%04d", first, name:lower(), title, i)
        end
        table.sort(space.order, function(a, b) return key[a] < key[b] end)
        refresh()
    end

    --- Puts a window in the large place, also a locked one.
    function grids.enlarge(address)
        if not hasLocks() then return notice("Choose a grid with a large place first.") end
        local id, space, window = find(address)
        if not id then return end
        table.remove(space.order, indexOf(space.order, id))
        table.insert(space.order, 1, id)
        large = window.title:gsub("%s+", " ")
        saveChoice()
        space.locked[id] = nil
        local taken = {}
        for other in pairs(space.locked) do taken[#taken + 1] = space.places[other] end
        if #taken > 0 and not largeBox(choice, space.area, #space.order, taken) then
            notice("A locked window is in the large place.")
        end
        refresh()
    end

    --- Resizes the active window and locks it at that size.
    function grids.resize(x, y)
        local id, space = find()
        if id and space.teams then return notice("The teams view sets the sizes itself.") end
        if choice == "normal" or not id then
            hl.dispatch(hl.dsp.window.resize({ x = x, y = y, relative = true }))
            return
        end
        local area, old = space.area, space.places[id]
        local box = {
            w = math.max(SMALLEST.w, math.min(area.w, old.w + x)),
            h = math.max(SMALLEST.h, math.min(area.h, old.h + y)),
        }
        -- At the right or lower edge of the screen the other side moves.
        local function from(start, size, now, areaStart, areaSize)
            local stop = areaStart + areaSize
            local isAtEnd = start > areaStart + 1 and start + size > stop - 1
            return isAtEnd and stop - now or math.min(start, stop - now)
        end
        box.x = from(old.x, old.w, box.w, area.x, area.w)
        box.y = from(old.y, old.h, box.h, area.y, area.h)
        local taken = { box }
        for other in pairs(space.locked) do
            if other ~= id then
                taken[#taken + 1] = space.places[other]
                if overlaps(box, space.places[other]) then return end
            end
        end
        if #space.order > #taken and #freeBoxes(area, taken) == 0 then return end
        space.locked[id] = toPart(area, box)
        refresh()
    end

    --- Swaps the active window with the one beside it. Locked ones stay where they are.
    function grids.move(direction)
        local id, space = find()
        if id and space.teams then
            local order = teams.moved(space.teams, id, direction)
            if not order then return end
            for _, other in ipairs(space.order) do
                if not indexOf(order, other) then order[#order + 1] = other end
            end
            space.order = order
            return refresh()
        end
        local other = choice ~= "normal" and id and neighbour(space.places, id, direction, space.locked)
        if not other then
            -- Normal tiles, a floating window, or the edge of the screen: there may be another screen.
            if choice == "normal" or not id or #hl.get_monitors() > 1 then
                hl.dispatch(hl.dsp.window.move({ direction = direction }))
            end
            return
        end
        if space.locked[id] or space.locked[other] then return notice("A locked window stays in its place.") end
        local a, b = indexOf(space.order, id), indexOf(space.order, other)
        space.order[a], space.order[b] = space.order[b], space.order[a]
        refresh()
    end

    ---- THE TEAMS VIEWS ----

    local function focus(id) hl.dispatch(hl.dsp.focus({ window = "address:" .. id })) end

    --- This workspace while it shows teams.
    local function teamSpace()
        local workspace = hl.get_active_workspace()
        local space = workspace and spaces[tostring(workspace.id)]
        if TEAM_VIEWS[choice] and space and space.teams then return space end
    end

    -- What is typed must never go to a window that just left the screen: the one now in its row gets it.
    local function show(space)
        local active = hl.get_active_window()
        local team, number = teams.find(space.teams, active and active.address)
        refresh()
        if not team or not space.hidden[active.address] then return end
        local selected = teams.named(space.teams, space.view.team)
        focus(number > 0 and teams.seat(selected, space.view) or selected.lead)
    end

    -- The member below gets the typing, and with the pointer moved onto it also the plain wheel: Hyprland
    -- otherwise keeps sending that to the window that was there before.
    local function focusSeat(space)
        local id = teams.seat(teams.named(space.teams, space.view.team), space.view)
        if id then focus(id) end
        return id
    end

    --- Selects the team left or right of the selected one. The leads scroll when it is off the screen.
    --- `isBelow`: its member gets the typing, else it stays in the row it was in.
    local function selectTeam(space, step, isBelow)
        local _, at = teams.named(space.teams, space.view.team)
        local team = at and space.teams[at + step]
        if not team then return end
        local active = hl.get_active_window()
        local from, number = teams.find(space.teams, active and active.address)
        space.view.team = team.name
        show(space)
        if isBelow and focusSeat(space) then return true end
        if from then focus(number > 0 and teams.seat(team, space.view) or team.lead) end
        return true
    end

    --- Selects the window beside the active one: left and right another team, up the lead, down the member.
    --- Where all members are seen, first the member on that side.
    function grids.select(direction)
        local id, space = find()
        if not id or not space.teams then return hl.dispatch(hl.dsp.focus({ direction = direction })) end
        local team, number = teams.find(space.teams, id)
        local beside = space.view.isWhole and number > 0 and neighbour(space.places, id, direction, {})
        if beside and indexOf(team.members, beside) then return focus(beside) end
        if direction == "left" or direction == "right" then
            if not selectTeam(space, direction == "left" and -1 or 1) and #hl.get_monitors() > 1 then
                hl.dispatch(hl.dsp.focus({ direction = direction }))
            end
            return
        end
        local other = direction == "up" and team.lead or teams.seat(team, space.view)
        if other and other ~= id then focus(other) end
    end

    --- Shows the next or previous member of the selected team, and types there. Outside the teams view it does `otherwise`.
    function grids.turn(step, otherwise)
        local space = teamSpace()
        if not space then return hl.dispatch(otherwise) end
        local team = teams.named(space.teams, space.view.team)
        if not team then return end
        if teams.turn(team, space.view, step) then refresh() end
        focusSeat(space)
    end

    local hasSheet = false

    --- Super was pressed or let go. Hyprland gives keys no scrolling of a touchpad, so in the teams view a
    --- clear sheet of Aether's shell takes it while Super is held (TeamScroll.qml), and calls `scroll`.
    function grids.hold(isHeld)
        local isWanted = isHeld and teamSpace() ~= nil
        if isWanted == hasSheet then return end
        hasSheet = isWanted
        hl.dispatch(hl.dsp.global(isWanted and "aether:team-scroll" or "aether:team-scroll-end"))
    end

    --- Scrolling up or down turns the members; over the lead of another team it first selects that team.
    --- `isSideways`: it goes to the next team. Outside the teams view it does `otherwise`, if there is one.
    function grids.scroll(step, isSideways, otherwise)
        local space, pointer = teamSpace(), hl.get_cursor_pos()
        local over, isInside
        if space and pointer then
            local spot = { x = pointer.x, y = pointer.y, w = 2, h = 2 }
            isInside = overlaps(space.area, spot)
            for id, box in pairs(space.places) do
                if overlaps(box, spot) then over = id end
            end
        end
        if not over and not isInside then return otherwise and hl.dispatch(otherwise) end
        -- Below a lead without members is no window: there it is as over a member of that team.
        local team, number = teams.named(space.teams, space.view.team), 1
        if over then team, number = teams.find(space.teams, over) end
        if isSideways then return selectTeam(space, step, number > 0) end
        if number > 0 or team.name == space.view.team then return grids.turn(step) end
        space.view.team = team.name
        refresh()
        focusSeat(space)
    end

    -- A window selected some other way, by a click or with Alt+Tab, brings its team into view. A window
    -- whose title names another team moves there.
    local isFollowing = false
    function followLater()
        if not TEAM_VIEWS[choice] or isFollowing then return end
        isFollowing = true
        hl.timer(function()
            isFollowing = false
            local id, space = find()
            if not id or not space.teams then return end
            local team, number = teams.find(space.teams, id)
            if number > 0 then space.view.shown[team.name] = id end
            if team.name == space.view.team and not space.hidden[id] then return end
            space.view.team = team.name
            refresh()
        end, { timeout = 30, type = "oneshot" })
    end
    hl.on("window.active", followLater)
    hl.on("window.title", function(window)
        if not TEAM_VIEWS[choice] or not window then return end
        for _, space in pairs(spaces) do
            if space.places[window.address] then
                local team, number = nil, nil
                if space.teams then team, number = teams.find(space.teams, window.address) end
                local _, name, isLead = teams.parse(captionOf(window))
                local isSame = (team and team.name or "") == (name or "")
                    and (not isLead or team.isLed)
                    and (isLead or not team or number > 0 or not team.isLed)
                if not isSame then hl.timer(refresh, { timeout = 30, type = "oneshot" }) end
            end
        end
    end)

    --- The border of locked windows: gold, and from the active colour to gold for the one in use. The lead
    --- of the member below looks like the window in use.
    function grids.paint(colours)
        local gold, active = colours.locked or "rgba(e5c07bff)", colours.active or "rgba(22e3eeff)"
        hl.window_rule({
            name = "locked-windows",
            match = { tag = "locked" },
            border_color = active .. " " .. gold .. " 45deg " .. gold .. " " .. gold .. " 0deg",
        })
        hl.window_rule({
            name = "grid-leading",
            match = { tag = "leading" },
            border_color = active .. " " .. active,
            no_dim = true,
        })
    end

    grids.paint(options.colours or {})
    return grids
end

return { start = start, solve = solve, neighbour = neighbour, names = GRIDS }
