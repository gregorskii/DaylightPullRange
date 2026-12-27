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
check("Nearby mover", Env.movers and Env.movers.nearby and Env.movers.nearby.opts.page == "DaylightPullRange.main")
check("warning mover", Env.movers and Env.movers.warning and Env.movers.warning.opts.setting == "callout")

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

-- The gap setting moves the orb away from the bar.
Env.settings.plateGap = 20
Env.module.OnSettingChanged()
plateAt(30)
check("gap setting", orbX() == before - 10, orbX())
Env.settings.plateGap = nil
Env.module.OnSettingChanged()
plateAt(30)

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
        -- Only the Nearby window's own text, in rows that are showing.
        local row, inWindow, up = x._parent, false, x._parent
        for _ = 1, 3 do
            if up == W then inWindow = true break end
            up = up and rawget(up, "_up")
        end
        if inWindow and x._text and x._text ~= "" and x._shown ~= false and not (row and row._shown == false) then
            out[#out + 1] = x._text
        end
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
-- Fade while flying (without Daylight UI's fade engine): faded to its faded opacity up there,
-- back down on the ground; off, it stays.
IsFlying = function() return true end
Env.module.OnSettingChanged()
check("flying: the Nearby window fades", W._alpha == .25, W._alpha)
Env.settings.radarFly = false
Env.module.OnSettingChanged()
check("Fade while flying off: it stays", W._alpha == 1, W._alpha)
Env.settings.radarFly = nil
IsFlying = function() return false end
Env.module.OnSettingChanged()
check("landed: back to full", W._alpha == 1, W._alpha)
IsFlying = nil
-- Order. Plate 3 is nearest (20 yd), then 2 (26), then 1 (36). Made level 45, plate 1 has a
-- 42.5 yd radius: the fewest yards to spare, though it's the furthest.
Env.levels = { nameplate1 = 45 }
Env.settings.radarSort = "pull"
later(); Env.module.OnSettingChanged()
check("closest to pulling: the high level first", shown():find("Mob nameplate1.-Mob nameplate3") ~= nil, shown())
Env.settings.radarSort = "near"
later(); Env.module.OnSettingChanged()
check("nearest first", shown():find("Mob nameplate3.-Mob nameplate2.-Mob nameplate1") ~= nil, shown())
-- Listed last in Nearest, the level 45 is still the one closest to pulling: the folded
-- summary shows its PULL, not the nearest mob's spare yards.
Env.button.OnClick()
later(); Env.module.OnSettingChanged()
local folded = shown()
check("folded summary: the one closest to pulling", folded:find("PULL", 1, true) ~= nil, folded)
Env.button.OnClick()
Env.settings.radarSort = nil
Env.levels = { nameplate2 = 33 }
later(); Env.module.OnSettingChanged()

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
check("nearest: fighting or not, by distance", s:find("Mob nameplate3.-Mob nameplate2.-Mob nameplate1") ~= nil, s)
Env.settings.radarSort = "pull"
later(); Env.module.OnSettingChanged()
s = shown()
check("closest to pulling: unpulled first, then the fight nearest first", s:find("Mob nameplate1.-Mob nameplate3.-Mob nameplate2") ~= nil, s)
Env.settings.radarSort = nil
check("distance on the fighting rows", s:find("4-7 yd", 1, true) ~= nil and s:find("10-13 yd", 1, true) ~= nil, s)
Env.fightingUnits, Env.onUs = {}, false

-- Close to pulling, out of a fight: the orb grows and the warning shows the closest mob.
Env.preview = false
Env.plates, Env.offs, Env.levels, Env.elite = 1, {}, {}, {}
local W2 = DaylightPullRangeWarning
local orb = function() return Env.holders[plate]._textures[1] end
plateAt(30)
Env.handlers.UnlockChanged()
local base = orb()._size
check("no warning while clear", W2._shown == false)
plateAt(22)
Env.handlers.UnlockChanged()
check("orb grows in yellow", orb()._size > base, orb()._size)
check("warning shows near the edge", W2._shown == true)
local big
for _, x in ipairs(Env.texts) do if x._parent == W2 then big = x; break end end
check("warning says how close", big._text == "+0 yd" or big._text == "edge" or (big._text or ""):find("yd") ~= nil, big._text)
plateAt(15)
Env.handlers.UnlockChanged()
check("orb grows more in red", orb()._size > base * 1.5, orb()._size)
check("warning says PULL inside", big._text == "PULL", big._text)
-- In a fight (an add): red only by default, yellow and red, or off.
Env.playerFighting = true
plateAt(15); Env.handlers.UnlockChanged()
check("in a fight, red still warns", W2._shown == true and big._text == "PULL", big._text)
check("in a fight, red still grows", orb()._size > base * 1.5, orb()._size)
plateAt(22); Env.handlers.UnlockChanged()
check("in a fight, yellow stays quiet", W2._shown == false and orb()._size == base, orb()._size)
Env.settings.combatWarn = "all"
plateAt(22); Env.handlers.UnlockChanged()
check("in a fight, yellow and red: yellow warns", W2._shown == true and orb()._size > base, orb()._size)
Env.settings.combatWarn = "off"
plateAt(15); Env.handlers.UnlockChanged()
check("in a fight, off: nothing", W2._shown == false and orb()._size == base, orb()._size)
Env.settings.combatWarn = nil
Env.playerFighting = false
plateAt(30)

-- The screen's edges glow (yellow near, red inside), and the Proc Alert flare when asked.
local edgeFrame
for _, f in ipairs(Env.frames) do
    local tx = rawget(f, "_textures")
    if tx and tx[1] and tostring(rawget(tx[1], "_file")):find("edge.png", 1, true) then edgeFrame = f end
end
check("edge glow made", edgeFrame ~= nil)
check("Proc Alert registered", Env.procSpec and Env.procSpec.sound == "none")
Env.handlers.UnlockChanged()
check("no glow while clear", edgeFrame._shown == false)
plateAt(22); Env.handlers.UnlockChanged()
local yellowA = rawget(edgeFrame, "_alpha")
check("glows near the edge", edgeFrame._shown == true and yellowA and yellowA > 0, yellowA)
Env.settings.pulse = false
plateAt(15); Env.handlers.UnlockChanged()
check("glows stronger inside", rawget(edgeFrame, "_alpha") > yellowA, rawget(edgeFrame, "_alpha"))
Env.settings.edgeWhere = "instance"
plateAt(15); Env.handlers.UnlockChanged()
check("glow dungeons only: none outside", edgeFrame._shown == false)
Env.instance = "raid"
plateAt(15); Env.handlers.UnlockChanged()
check("glow dungeons only: shows in a raid", edgeFrame._shown == true)
Env.instance, Env.settings.edgeWhere = nil, nil
check("no flare unless asked", Env.procUp == nil)
Env.settings.procFlare = true
plateAt(15); Env.handlers.UnlockChanged()
check("flare inside", Env.procUp == "pull")
plateAt(30); Env.handlers.UnlockChanged()
check("flare and glow gone when clear", Env.procUp == nil and edgeFrame._shown == false)
Env.settings.procFlare, Env.settings.pulse = nil, nil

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
tick(30); tick(15)
check("not again after stepping out only briefly", #Env.sounds == 1, #Env.sounds)
for _ = 1, 40 do tick(15) end
check("no repeat over ten seconds inside (a dungeon's reshuffled plates)", #Env.sounds == 1, #Env.sounds)
tick(30); Env.now = Env.now + 3; tick(30); tick(15)
check("again after stepping out and back", #Env.sounds == 2, #Env.sounds)

-- Dungeons and raids only: quiet in the open world, plays in a dungeon.
Env.settings.soundWhere = "instance"
tick(30); Env.now = Env.now + 3; tick(30); tick(15)
check("dungeons only: quiet outside", #Env.sounds == 2, #Env.sounds)
Env.instance = "party"
tick(30); Env.now = Env.now + 3; tick(30); tick(15)
check("dungeons only: plays in a dungeon", #Env.sounds == 3, #Env.sounds)
Env.instance, Env.settings.soundWhere = nil, nil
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

-- The game stops answering range in a dungeon fight: LibRangeCheck says "30+" for a mob right
-- in front of you. A mob in the fight keeps its swords without a distance; one that isn't
-- fighting isn't guessed at.
local function plateText(fighting)
    Env.fighting, Env.onUs = fighting, fighting
    local p = plateAt(30)
    return p
end
Env.rangeBlocked = true
t = plateText(true)
check("blocked range: no fake 30+", t._shown ~= true or t._text ~= "30+", t._text)
check("blocked range: still red in the fight", rgb(t._rgb) == "1,0,0", rgb(t._rgb))
Env.rangeSecret = true
later()
ok, err = pcall(plateText, true)
check("secret range answers don't error", ok, err)
later(); rows = {}
ok, err = pcall(Env.tooltip, lines, { unit = "mouseover" })
check("blocked range tooltip doesn't error", ok, err)
check("blocked range: no distance row", rows[2] == nil, rows[2])
Env.rangeSecret = nil
later()
Env.fighting, Env.onUs = false, false
ok, err = pcall(function() Env.module.OnSettingChanged() end)
check("blocked range Nearby doesn't error", ok, err)
Env.rangeBlocked = nil
-- A plain "out of range" from the game: the open-ended reading stands.
later()
local lrcFar = LibStub().GetRange
LibStub().GetRange = function() return 40, nil end
t = plateText(false)
check("really far still says 40+", t._text == "40+", t._text)
LibStub().GetRange = lrcFar
later()

-- The settings page's live preview: three sample plates and the arrow, drawn without an error.
do
    local page = Env.module.options.pages[1]
    local ok, smp = pcall(page.sample, CreateFrame("Frame"))
    check("the settings preview builds", ok and type(smp) == "table", tostring(smp))
    local okR, h = pcall(smp.Refresh, 600)
    check("the settings preview draws", okR and h == 150, tostring(h))
    check("Test frame switch on the page", page.preview and page.preview[1] == "plugin.DaylightPullRange.pull")
    -- Chips switch between the pieces, one always on, Nameplates to start.
    local views = smp.Views()
    check("preview chips: four pieces", #views == 4 and views[4].key == "plates" and views[4].on, #views)
    check("preview chips: one view always on", smp.viewsExclusive == true)
    for _, key in ipairs({ "arrow", "nearby", "warning", "plates" }) do
        smp.SetView(key, true)
        local okV, hv = pcall(smp.Refresh, 600)
        check("the " .. key .. " view draws", okV and type(hv) == "number" and hv > 0, tostring(hv))
        local parts = smp.Parts()
        check("the " .. key .. " view: clickable to its settings", #parts >= 1 and #parts[1].keys > 0, #parts)
    end
    smp.SetView("nearby", true)
    check("the Nearby view's first click goes to its settings", smp.Parts()[1].keys[1] == "radar")
    smp.SetView("plates", true)
end

print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
