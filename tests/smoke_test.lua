-- Loads Core.lua against tests/env.lua and checks what a player would see: plate markers and
-- their distance, tooltips, the fight states, AggroRange's orbs, and the Nearby window.
dofile("tests/env.lua")

local failed, passed = 0, 0
local function check(what, ok, got)
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. what .. (got ~= nil and (": got " .. tostring(got)) or "")) end
end
local function rgb(t) return t and ("%g,%g,%g"):format(t[1], t[2], t[3]) end

AggroRangeDB = { enabled = true, showNameplateOrbs = true }
assert(loadfile("Core.lua"))("DaylightPullRange")

check("registers as a plugin", Env.plugin and Env.plugin.name == "DaylightPullRange")
check("plugin icon", Env.plugin.spec.icon == "Interface\\AddOns\\DaylightPullRange\\media\\icon.png", Env.plugin.spec.icon)
check("settings module", Env.module and Env.module.options)
check("Nearby mover", Env.mover and Env.mover.key == "nearby" and Env.mover.opts.page == "DaylightPullRange.main")

Env.module.OnEnable()
check("AggroRange's orbs off while ours show", AggroRangeDB.showNameplateOrbs == false)

-- Nameplate marker and distance, safe -> caution -> danger (level 30 vs 30: 20 yd radius).
local plate = Env.frame()
-- The game's clock: each step is a new tick (readings are shared within one).
local function later() Env.now = Env.now + 0.25 end
local function plateAt(d)
    later()
    Env.dist = d
    Env.handlers.FrameMade("nameplate", plate, "nameplate1", false)
    return Env.lastText
end
local t = plateAt(30)
check("distance on the plate", t._text == "28-31", t._text)
check("safe is green", rgb(t._rgb) == "0,1,0", rgb(t._rgb))
t = plateAt(22)
check("caution is yellow", rgb(t._rgb) == "1,1,0", rgb(t._rgb))
t = plateAt(15)
check("danger is red", rgb(t._rgb) == "1,0,0", rgb(t._rgb))

-- The orb steps past Daylight UI's own pieces beside the bar (quest mark, raid marker...).
local function orbX()
    local m = Env.holders[plate]._textures[1]
    return m._point and m._point[4]
end
local before = orbX()
plate.arrowL = 22
plateAt(30)
check("orb past Daylight UI's pieces", orbX() == before - 22, tostring(before) .. " -> " .. tostring(orbX()))
plate.arrows = { left = { IsShown = function() return true end, GetWidth = function() return 12 end } }
plateAt(30)
check("and past the target arrow", orbX() == before - 22 - 16, orbX())
plate.arrowL, plate.arrows = nil, nil
plateAt(30)
check("back when they're gone", orbX() == before, orbX())

-- A piece that appears after the layout (the health % or threat % beside the bar in a fight) is
-- measured: the orb steps past how far it really reaches.
local function box(l, r, b, t)
    return { IsVisible = function() return true end, GetLeft = function() return l end,
        GetRight = function() return r end, GetBottom = function() return b end, GetTop = function() return t end }
end
plate._parts = { health = box(100, 300, 50, 62), percent = box(70, 96, 50, 62) }
plateAt(30)
check("orb past a measured piece", orbX() == before - 30, orbX())
plate._parts.percent = box(70, 96, 70, 80)   -- above the bar: not in the way
plateAt(30)
check("pieces above the bar don't count", orbX() == before, orbX())
plate._parts = nil
plateAt(30)

-- Tooltip.
local rows
local lines = { Row = function(l, v) rows[#rows + 1] = l .. ": " .. v end }
later(); Env.dist = 30; rows = {}
Env.tooltip(lines, { unit = "mouseover" })
check("tooltip radius", rows[1] == "Aggro radius: 20 yd", rows[1])
check("tooltip distance", rows[2] == "You're: ~28-31 yds", rows[2])

-- In a fight: red on us, grey on someone else, even far away.
Env.fighting, Env.onUs = true, true
t = plateAt(30)
check("fighting us is red", rgb(t._rgb) == "1,0,0", rgb(t._rgb))
Env.onUs = false
t = plateAt(30)
check("fighting someone else is grey", rgb(t._rgb) == "0.5,0.5,0.5", rgb(t._rgb))
later(); rows = {}
Env.tooltip(lines, { unit = "mouseover" })
check("busy tooltip", rows[1] == "Aggro radius: Busy fighting someone else", rows[1])
Env.fighting = false

-- Plates off gives AggroRange's orbs back.
Env.settings.plates = false
Env.module.OnSettingChanged()
check("orbs given back", AggroRangeDB.showNameplateOrbs == true)
Env.settings.plates = nil

-- The Nearby window: sorted by yards to spare, not distance.
Env.dist = 26
Env.offs = { nameplate1 = 10, nameplate2 = 0, nameplate3 = -6 }
Env.levels = { nameplate2 = 33 }   -- 24.5 yd radius
Env.elite = { nameplate2 = true }
later()
Env.module.OnSettingChanged()
local W = DaylightPullRangeNearby
local function shown()
    local out = {}
    for _, x in ipairs(Env.texts) do
        if x._text and x._text ~= "" and x._shown ~= false then out[#out + 1] = x._text end
    end
    return table.concat(out, " / ")
end
check("Nearby shows", W._shown == true)
local s = shown()
check("closest to pulling first", s:find("Mob nameplate3.-Mob nameplate2.-Mob nameplate1") ~= nil, s)
check("level beside the name", s:find("33+", 1, true) ~= nil and s:find("Mob nameplate2", 1, true) ~= nil, s)
check("yards to spare", s:find("+14 yd", 1, true) ~= nil, s)
check("straddling the edge says edge", s:find("edge", 1, true) ~= nil, s)
check("elite marked", s:find("33+", 1, true) ~= nil, s)

local openH = W._h
Env.button.OnClick()
check("folds", W._h < openH, W._h)
check("fold is saved", DaylightPullRangeDB.radarFolded == true)
Env.button.OnClick()
check("unfolds", W._h == openH, W._h)

Env.plates = 0
Env.module.OnSettingChanged()
check("hidden with nothing close", W._shown == false)
Env.preview = true
Env.handlers.UnlockChanged()
check("shown in /dui unlock", W._shown == true)
check("sample rows in unlock", shown():find("Defias Overseer", 1, true) ~= nil)

-- In a fight: the mobs on you are listed too, after the ones you could still pull.
Env.preview = false
Env.plates, Env.offs, Env.levels, Env.elite = 3, { nameplate1 = 10, nameplate2 = -14, nameplate3 = -20 }, {}, {}
Env.fightingUnits = { nameplate2 = true, nameplate3 = true }
Env.onUs = true
Env.dist = 26
later()
Env.module.OnSettingChanged()
s = shown()
check("fight count in the header", s:find("2 in fight", 1, true) ~= nil, s)
check("unpulled first, then the fight nearest first", s:find("Mob nameplate1.-Mob nameplate3.-Mob nameplate2") ~= nil, s)
check("distance on the fighting rows", s:find("4-7 yd", 1, true) ~= nil and s:find("10-13 yd", 1, true) ~= nil, s)
Env.fightingUnits, Env.onUs = {}, false

-- The alert: once when you step inside, not every tick, and again only after stepping out.
local function tick(d) Env.now = Env.now + 0.25; Env.dist = d; Env.handlers.UnlockChanged() end
Env.preview = false
Env.plates, Env.offs, Env.levels, Env.elite = 1, {}, {}, {}
Env.settings.sound = true
Env.module.OnSettingChanged()
tick(30); tick(30)
check("no sound while clear", #Env.sounds == 0, #Env.sounds)
tick(15)
check("sound on stepping in", #Env.sounds == 1, #Env.sounds)
tick(15); tick(15)
check("no repeat while inside", #Env.sounds == 1, #Env.sounds)
Env.now = Env.now + 3; tick(30); tick(15)
check("again after stepping out and back", #Env.sounds == 2, #Env.sounds)
Env.settings.sound = nil

-- /dui pull
check("/dui pull registered", Env.commands and Env.commands.pull)
Env.commands.pull("")
check("/dui pull hides the window", Env.settings.radar == false)
Env.commands.pull("on")
check("/dui pull on", Env.settings.radar == true)
Env.commands.pull("options")
check("/dui pull options", Env.opened == "DaylightPullRange.main", Env.opened)
Env.settings.radar = nil

-- One reading per unit per tick: the plate, the Nearby window and the tooltip share it.
Env.plates = 1
later()
Env.rangeCalls = 0
Env.handlers.FrameMade("nameplate", plate, "nameplate1", false)
Env.handlers.UnlockChanged()
rows = {}
Env.tooltip(lines, { unit = "nameplate1" })
check("one range check per unit per tick", Env.rangeCalls == 1, Env.rangeCalls)

-- Fight-time secret values: nothing errors, and an unknown counts as unknown.
Env.preview = false
Env.plates = 3
Env.secret = true
local ok, err = pcall(function()
    plateAt(20)
    rows = {}
    Env.tooltip(lines, { unit = "mouseover" })
    Env.module.OnSettingChanged()
end)
check("secret values don't error", ok, err)
-- Dungeon names: hidden from addons, still shown, never joined to other text.
Env.secretNames = true
later()
ok, err = pcall(function() Env.module.OnSettingChanged() end)
check("hidden names don't error", ok, err)
local nameShown = false
for _, x in ipairs(Env.texts) do if rawequal(x._text, Env.SECRET) then nameShown = true end end
check("hidden name still shown", nameShown)
Env.secretNames = false
Env.secret = false

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
