-- The teams views of grids.lua, as plain arithmetic: the leads stand side by side on top, and below them is
-- one window, a member of the selected team, or in the other view all of its members. Khimaira writes the
-- team into the window title: "codex-3 | Room memory", and "builders-native | Room memory | lead" for
-- the one who leads it.
-- Test: tests/hypr_grids.lua.

local COLUMN = 560 -- windows side by side are at least this wide; more leads than fit scroll sideways
local LEADS = 0.5 -- their part of the height

--- The name, the team (nil without one) and whether it leads the team.
local function parse(title)
    local words = {}
    for word in (title .. " | "):gmatch("(.-) | ") do words[#words + 1] = word:match("^%s*(.-)%s*$") end
    local team = words[2] ~= "" and words[2] or nil
    return words[1] or "", team, team ~= nil and words[3] == "lead"
end

--- The teams in the order of their first window, those without a team last. nil when there is no team.
--- Where nobody leads (isLed is false), the first window stands on top.
local function group(order, titleOf)
    local list, byName, loose = {}, {}, { name = "", members = {} }
    for _, id in ipairs(order) do
        local _, name, isLead = parse(titleOf(id))
        local team = loose
        if name then
            team = byName[name]
            if not team then
                team = { name = name, members = {} }
                byName[name] = team
                list[#list + 1] = team
            end
        end
        if isLead and not team.lead then
            team.lead, team.isLed = id, true
        else
            team.members[#team.members + 1] = id
        end
    end
    if #list == 0 then return end
    if #loose.members > 0 then list[#list + 1] = loose end
    for _, team in ipairs(list) do
        team.lead = team.lead or table.remove(team.members, 1)
    end
    return list
end

--- The team of a window, its number among the members (0 for the lead) and the team's number.
local function find(list, id)
    for at, team in ipairs(list) do
        if team.lead == id then return team, 0, at end
        for i, member in ipairs(team.members) do
            if member == id then return team, i, at end
        end
    end
end

local function named(list, name)
    for at, team in ipairs(list) do
        if team.name == name then return team, at end
    end
end

local function numberOf(team, view)
    for i, id in ipairs(team.members) do
        if id == view.shown[team.name] then return i end
    end
    return 1
end

--- The member of this team that is seen when the team is selected; nil when it has none.
local function seat(team, view) return team.members[numberOf(team, view)] end

--- Where member number `i` of `count` stands when all are seen: side by side, in more rows when they would get
--- too narrow. The upper rows take the odd ones.
local function part(box, count, i)
    local rows = math.ceil(count / math.max(1, math.floor(box.w / COLUMN)))
    local least, more = count // rows, count % rows
    local row = 0
    while i > least + (row < more and 1 or 0) do
        i = i - least - (row < more and 1 or 0)
        row = row + 1
    end
    local w, h = box.w / (least + (row < more and 1 or 0)), box.h / rows
    return { x = box.x + (i - 1) * w, y = box.y + row * h, w = w, h = h }
end

--- The place of every window, and the hidden ones, which wait below the screen in the size they have when
--- seen. `view`: the selected `team`, by team the member `shown`, the `first` lead on the screen, and whether
--- all members are seen (`isWhole`) or the shown one.
local function places(area, list, view)
    local at, hidden = {}, {}
    local columns = math.max(1, math.min(#list, math.floor(area.w / COLUMN)))
    local _, selected = named(list, view.team)
    if not selected then
        selected, view.team = 1, list[1].name
    end
    local first = math.max(selected - columns + 1, math.min(selected, view.first or 1))
    view.first = math.max(1, math.min(first, #list - columns + 1))

    local width, height = area.w / columns, area.h
    for _, team in ipairs(list) do
        if #team.members > 0 then height = area.h * LEADS end
    end
    local function put(id, x, y, w, h, isSeen)
        at[id] = { x = x, y = isSeen and y or area.y + 2 * area.h, w = w, h = h }
        hidden[id] = not isSeen or nil
    end
    for number, team in ipairs(list) do
        local column = number - view.first
        local isSeen = column >= 0 and column < columns
        put(team.lead, area.x + (isSeen and column or 0) * width, area.y, width, height, isSeen)
        local below = { x = area.x, y = area.y + height, w = area.w, h = area.h - height }
        for i, id in ipairs(team.members) do
            local box = view.isWhole and part(below, #team.members, i) or below
            local isShown = number == selected and (view.isWhole or id == seat(team, view))
            put(id, box.x, box.y, box.w, box.h, isShown)
        end
    end
    return at, hidden
end

--- Goes to another member of this team; the last is followed by the first.
local function turn(team, view, step)
    if #team.members < 2 then return end
    view.shown[team.name] = team.members[(numberOf(team, view) - 1 + step) % #team.members + 1]
    return true
end

--- The windows as a new order after this one's team moved left or right among the teams.
local function moved(list, id, direction)
    local team, _, at = find(list, id)
    local step = direction == "left" and -1 or direction == "right" and 1
    local other = team and step and list[at + step]
    if not other or team.name == "" or other.name == "" then return end
    list[at], list[at + step] = other, team
    local order = {}
    for _, one in ipairs(list) do
        order[#order + 1] = one.lead
        for _, member in ipairs(one.members) do order[#order + 1] = member end
    end
    return order
end

return { parse = parse, group = group, find = find, named = named, seat = seat, places = places, turn = turn, moved = moved }
