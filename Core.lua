-- Pull Range (DaylightUI Plugin)
--
-- How close you can get before a mob pulls, in the Daylight UI look:
--   * a marker and the distance on each enemy nameplate Daylight UI draws;
--   * an aggro radius and distance line on mob tooltips (Rich and Simple);
--   * a settings page in Daylight UI's options window.
-- Standalone: the range bracket comes from LibRangeCheck-3.0 (bundled in Libs), the aggro radius
-- from the Classic rules. AggroRange isn't needed; when it's installed too, "Hide AggroRange's
-- own orbs" turns its nameplate orbs off while these markers show, and gives them back after.
--
-- The game only measures range to a mob it has a unit for (target, mouseover, focus, a visible
-- nameplate), and only as a bracket ("~25-28 yds"), so a mob shows here once its nameplate does.

local ADDON = ...

local TAG = "|cffe06c5aPull Range (DaylightUI Plugin):|r "
local function Say(text) print(TAG .. text) end

-- In a fight the game can hand an addon "secret" values (a unit's level, whether it's targeting
-- you...) that can't be tested or used in math: touching one errors and taints. Every game value
-- read here goes through these, so a secret one counts as unknown (false / nil).
local issecretvalue = _G.issecretvalue
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
local function PlainBool(v) if Secret(v) then return false end return v and true or false end
local function PlainNumber(v) if type(v) == "number" and not Secret(v) then return v end return nil end
local function PlainString(v) if type(v) == "string" and not Secret(v) then return v end return nil end
local function Wrap(fn, plain)
    if type(fn) ~= "function" then return function() return nil end end
    return function(...) return plain((fn(...))) end
end
local UnitExists = Wrap(_G.UnitExists, PlainBool)
local UnitIsDeadOrGhost = Wrap(_G.UnitIsDeadOrGhost, PlainBool)
local UnitIsPlayer = Wrap(_G.UnitIsPlayer, PlainBool)
local UnitPlayerControlled = Wrap(_G.UnitPlayerControlled, PlainBool)
local UnitCanAttack = Wrap(_G.UnitCanAttack, PlainBool)
local UnitAffectingCombat = Wrap(_G.UnitAffectingCombat, PlainBool)
local UnitIsUnit = Wrap(_G.UnitIsUnit, PlainBool)
local UnitInParty = Wrap(_G.UnitInParty, PlainBool)
local UnitInRaid = Wrap(_G.UnitInRaid, PlainNumber)
local UnitThreatSituation = Wrap(_G.UnitThreatSituation, PlainNumber)
local UnitReaction = Wrap(_G.UnitReaction, PlainNumber)
local UnitLevel = Wrap(_G.UnitLevel, PlainNumber)
local UnitClassification = Wrap(_G.UnitClassification, PlainString)
local UnitDebuff = Wrap(_G.UnitDebuff, PlainString)
local IsResting = Wrap(_G.IsResting, PlainBool)
local IsMounted = Wrap(_G.IsMounted, PlainBool)
local IsStealthed = Wrap(_G.IsStealthed, PlainBool)

-- In a dungeon or raid (the sound can be kept for those).
local function InDungeonOrRaid()
    if type(_G.IsInInstance) ~= "function" then return false end
    local ok, inside, kind = pcall(_G.IsInInstance)
    return ok and PlainBool(inside) and (kind == "party" or kind == "raid")
end

local DUI = _G.DaylightUI
local API = type(DUI) == "table" and DUI.API
if type(API) ~= "table" then
    Say("Daylight UI's API isn't there (DaylightUI " .. tostring(type(DUI)) .. "), so this plugin stays off.")
    return
end
if API.major ~= 1 then
    Say("needs Daylight UI's API 1.x, found " .. tostring(API.major) .. "." .. tostring(API.minor) .. "; staying off.")
    return
end

-- LibRangeCheck-3.0 is bundled (Libs); LibStub hands over the newest copy any addon loaded.
local LibStub = _G.LibStub
if not (LibStub and LibStub("LibRangeCheck-3.0", true)) then
    Say("LibRangeCheck-3.0 isn't loaded (it should come in this plugin's Libs folder), so this plugin stays off.")
    return
end

local floor, sin, pcall, type, pairs, next = math.floor, math.sin, pcall, type, pairs, next
-- The angle from x, y (math.atan2 in the game's Lua 5.1; newer Luas fold it into math.atan).
local atan2 = math.atan2 or math.atan

local DEFAULTS = {
    plates = true,          -- a marker on enemy nameplates
    plateStyle = "orb",     -- "orb" | "dot" | "bar"
    plateSide = "left",     -- the dot's side: "left" | "right" | "top"
    plateSize = 14,         -- the orb's or dot's size, px
    plateGap = 10,          -- space between the bar and the orb or dot, px
    plateText = true,       -- the range bracket as text beside the marker ("25-28")
    hideSafe = false,       -- only caution and danger show
    hideNeutral = true,     -- yellow mobs never attack first: no marker
    pulse = true,           -- the danger marker breathes
    palette = "daylight",   -- "daylight" (Daylight UI's good / warn / bad) | "aggrorange" (its own, colorblind aware)
    replaceOrbs = true,     -- AggroRange's own nameplate orbs off while ours show (if installed)
    inCombat = true,        -- keep showing while you're in a fight
    inRested = false,       -- show in cities and inns
    mountedBuffer = true,   -- 5 yd more warning while mounted
    cautionBuffer = 4,      -- yellow starts this many yards outside the aggro radius
    tooltip = true,         -- aggro radius and distance on mob tooltips
    radar = true,           -- the Nearby window: the mobs you're closest to pulling
    radarCount = 5,         -- its rows
    radarSort = "near",     -- "near" (nearest first, fighting or not) | "pull" (fewest yards to spare)
    radarHideEmpty = true,  -- hidden while no unpulled mob is in sight
    radarFly = true,        -- faded while you fly (a flying mount or a flight path)
    -- The Nearby window's Opacity & fade: Daylight UI's own fade, as its frames have.
    nearbyFade = { mode = "never", alpha = .25, opacity = 1, mouseover = true, delay = 2 },
    sound = false,          -- a sound when you step inside an unpulled mob's aggro radius
    soundKind = "warning",  -- "warning" | "ping"
    soundWhere = "any",     -- "any" | "instance" (dungeons and raids only)
    growClose = true,       -- out of a fight, the marker grows as you near a mob's aggro radius
    callout = true,         -- out of a fight, a big warning on screen when you're about to pull
    screenEdge = true,      -- ...and the screen's edges glow yellow, then red (pulsing) inside
    edgeStrength = 60,      -- how strong that glow is, %
    edgeWhere = "any",      -- "any" | "instance" (dungeons and raids only)
    procFlare = false,      -- ...and a Daylight UI Proc Alert flare while you're inside
    pointer = true,         -- ...and an arrow around you toward that mob (on Healer Auras' ring when it's on)
    pointerLook = "both",   -- "arrow" | "glow" (a soft arc on the ring) | "both"
    pointerGap = 28,        -- the arrow's distance past Healer Auras' ring (or the circle around you), px
    pointerSize = 26,       -- the arrow's size, px (the glow is wider)
    combatWarn = "red",     -- those warnings in a fight, for adds: "red" (inside only) | "all" | "off"
    combatIcon = true,      -- crossed swords in place of the marker on a mob in a fight
}

-- Account-wide, outside Daylight UI's profiles: whether we turned AggroRange's orbs off, so we
-- only ever give back what we took. The saved file loads after this file runs (and can hold nil),
-- so it's read through DB(), never kept in a local.
local function DB()
    if type(DaylightPullRangeDB) ~= "table" then DaylightPullRangeDB = {} end
    return DaylightPullRangeDB
end

-- Called directly, not through pcall: Daylight UI works out which addon is registering from the
-- call stack, and a pcall in between would hide it.
local plugin = DUI:RegisterPlugin(ADDON, {
    needs = { 1, 26 },   -- 1.22: a settings button on our mover; 1.26: me.SetSetting
    formerly = "DaylightAggroRange",   -- its first folder name: the Nearby window's spot carries over
    color = "e06c5a",
    icon = "Interface\\AddOns\\" .. ADDON .. "\\media\\icon.png",
    short = "Aggro",
    blurb = "How close you can get before a mob pulls, on Daylight UI's nameplates and tooltips.",
})
if not plugin then
    Say("Daylight UI didn't take the plugin.")
    return
end
if plugin.off then Say("Daylight UI switched the plugin off: " .. tostring(plugin.why)) end

local me = API.For(ADDON)

local function Get(key)
    local ok, v = pcall(API.GetSetting, ADDON, key)
    if ok and v ~= nil then return v end
    return DEFAULTS[key]
end

-- ---------------------------------------------------------------------------------------------
-- The reading
-- ---------------------------------------------------------------------------------------------

-- Paused in a fight (unless "In combat" is on) and while resting (unless "In cities" is on).
local function Paused()
    if not Get("inCombat") and UnitAffectingCombat("player") then return true end
    if not Get("inRested") and IsResting() then return true end
    return false
end

local LRC = LibStub("LibRangeCheck-3.0", true)

-- The game can stop answering range questions (in a dungeon fight its answers can come back
-- secret or empty). LibRangeCheck then reads every check as "out of range" and reports its
-- longest one ("30+") however close the mob is. So an open-ended reading is checked against a
-- few of the player's own ranged spells: when none of them gets a plain yes or no, the distance
-- is unknown, not far.
local PROBES = {
    PRIEST = { 589, 585, 8092, 5019 },   -- Shadow Word: Pain, Smite, Mind Blast, Shoot
    MAGE = { 133, 116, 5143, 5019 },     -- Fireball, Frostbolt, Arcane Missiles, Shoot
    WARLOCK = { 686, 172, 5019 },        -- Shadow Bolt, Corruption, Shoot
    HUNTER = { 75, 1978, 3044 },         -- Auto Shot, Serpent Sting, Arcane Shot
    DRUID = { 5176, 8921 },              -- Wrath, Moonfire
    SHAMAN = { 403, 8042 },              -- Lightning Bolt, Earth Shock
    PALADIN = { 879, 20271 },            -- Exorcism, Judgement
    ROGUE = { 2764, 3018 },              -- Throw, Shoot
    WARRIOR = { 2764, 3018, 355 },       -- Throw, Shoot, Taunt
}
local PLAYER_CLASS = select(2, pcall(function() return select(2, _G.UnitClass("player")) end))

local function SpellKnown(id)
    for _, fn in ipairs({ _G.IsPlayerSpell, _G.IsSpellKnown }) do
        if type(fn) == "function" then
            local ok, v = pcall(fn, id)
            if ok and PlainBool(v) then return true end
        end
    end
    return false
end

-- "yes", "no", "secret" or nil (no answer) for one spell on the unit.
local function SpellRangeAnswer(id, unit)
    local ok, v
    local CS = _G.C_Spell
    if type(CS) == "table" and type(CS.IsSpellInRange) == "function" then
        ok, v = pcall(CS.IsSpellInRange, id, unit)
    elseif type(_G.IsSpellInRange) == "function" and type(GetSpellInfo) == "function" then
        local name = GetSpellInfo(id)
        if not name then return nil end
        ok, v = pcall(_G.IsSpellInRange, name, unit)
    end
    if not ok then return nil end
    if Secret(v) then return "secret" end
    if v == true or v == 1 then return "yes" end
    if v == false or v == 0 then return "no" end
    return nil
end

-- True when the player knows a probe spell and the game answers none of them plainly.
local function RangeBlocked(unit)
    local asked = false
    for _, id in ipairs(PROBES[PLAYER_CLASS] or {}) do
        if SpellKnown(id) then
            asked = true
            local a = SpellRangeAnswer(id, unit)
            if a == "yes" or a == "no" then return false end
        end
    end
    return asked
end

-- minDist, maxDist, estDist, text, shortText; nil when the game gives no bracket (or won't
-- answer, see above).
local function Range(unit)
    local ok, mn, mx = pcall(LRC.GetRange, LRC, unit)
    if not ok then return nil end
    mn, mx = PlainNumber(mn), PlainNumber(mx)
    if mn == nil and mx == nil then return nil end
    mn, mx = mn or 0, mx or 100
    if mx >= 100 then
        if RangeBlocked(unit) then return nil end
        return mn, mx, mn, (">%d yds"):format(mn), mn .. "+"
    end
    return mn, mx, (mn + mx) / 2, ("~%d-%d yds"):format(mn, mx), mn .. "-" .. mx
end

local SOOTHE = GetSpellInfo and GetSpellInfo(453)   -- Mind Soothe

local function Soothed(unit)
    if not SOOTHE then return false end
    for i = 1, 40 do
        local name = UnitDebuff(unit, i)
        if not name then return false end
        if name == SOOTHE then return true end
    end
    return false
end

-- The Classic aggro radius: 20 yd at even level, +1.5 per level above you (to 45), -1 per level
-- below (to 5); 30 for a boss; Mind Soothe takes 10 off; stealth cuts it to about 40%.
local function Radius(unit)
    local me_, lv = UnitLevel("player") or 1, UnitLevel(unit)
    local r
    if not lv or lv <= 0 then r = 30
    else
        local d = lv - me_
        r = d > 0 and math.min(45, 20 + d * 1.5) or math.max(5, 20 + d)
    end
    if Soothed(unit) then r = math.max(5, r - 10) end
    if IsStealthed() then r = math.max(3, r * 0.4) end
    return r
end

-- SAFE / CAUTION / DANGER: red once the whole bracket is inside the radius (or nearly), yellow
-- when the bracket crosses it or comes within the caution margin.
-- The radius that counts right now: 5 yd more while mounted, when that's on.
local function EffRadius(r)
    if Get("mountedBuffer") and IsMounted() then return r + 5 end
    return r
end

local function Safety(r, mn, mx, est, aggressive)
    if not aggressive then return "SAFE" end
    r = EffRadius(r)
    if mx <= r or (est <= r - 2 and mx <= r + 3) then return "DANGER" end
    local buf = tonumber(Get("cautionBuffer")) or DEFAULTS.cautionBuffer
    if (mn <= r and mx >= r) or mn <= r + buf or est <= r + buf then return "CAUTION" end
    return "SAFE"
end

-- Whether a mob in a fight is fighting us: we're on its threat list, or it's targeting us, our
-- pet or someone in our group.
local function OnUs(unit)
    if UnitThreatSituation("player", unit) ~= nil then return true end
    local t = unit .. "target"
    if not UnitExists(t) then return false end
    return UnitIsUnit(t, "player") or UnitIsUnit(t, "pet") or UnitInParty(t) or UnitInRaid(t) ~= nil
end

-- state, radius, minDist, maxDist, estDist, distText, aggressive, shortText, fighting; nil when
-- there is nothing to say.
local function ReadNow(unit)
    if not UnitExists(unit) or UnitIsDeadOrGhost(unit) or UnitIsPlayer(unit)
        or UnitPlayerControlled(unit) or not UnitCanAttack("player", unit) then return nil end
    local fighting = UnitAffectingCombat(unit)
    local reaction = UnitReaction(unit, "player")
    local aggressive = reaction == nil or reaction <= 2
    local radius = Radius(unit)
    local minD, maxD, est, text, short = Range(unit)
    if not minD then
        -- No distance: a mob already in the fight still gets its swords (red on us, grey on
        -- someone else), just without yards; one that isn't fighting can't be judged.
        if not fighting then return nil end
        local huge = math.huge
        return OnUs(unit) and "DANGER" or "BUSY", radius, huge, huge, huge, nil, true, nil, true
    end
    -- A mob in a fight: red when it's on you, your pet or your group; grey ("BUSY") when it's
    -- someone else's, since a mob already fighting won't come for you just for walking past.
    local state
    if fighting then
        state = OnUs(unit) and "DANGER" or "BUSY"
    else
        state = Safety(radius, minD, maxD, est, aggressive)
    end
    return state, radius, minD, maxD, est, text, aggressive or fighting, short, fighting
end

-- The plates, the Nearby window and the tooltip all read the same units each tick: one reading
-- per unit per tick, shared.
local READ_FOR = 0.1
local memo = {}
local function Read(unit)
    local now = GetTime()
    local m = memo[unit]
    if m and now - m.at < READ_FOR then
        return m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
    end
    m = m or {}
    memo[unit] = m
    m.at = now
    m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9] = ReadNow(unit)
    return m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
end

-- Bright traffic lights, and a colorblind set (blue / gold / magenta).
local BRIGHT = { SAFE = { 0.10, 0.95, 0.20 }, CAUTION = { 1, 0.55, 0 }, DANGER = { 1, 0.06, 0.06 } }
local COLORBLIND = { SAFE = { 0.12, 0.65, 1 }, CAUTION = { 1, 0.88, 0.10 }, DANGER = { 0.95, 0.10, 0.65 } }

local FALLBACK = { SAFE = { 0.3, 0.85, 0.4 }, CAUTION = { 1, 0.7, 0.2 }, DANGER = { 1, 0.25, 0.2 } }
local GREY = { 0.55, 0.55, 0.6 }   -- BUSY: fighting someone else

local function StateColor(state, radius, minD, maxD, est)
    if state == "BUSY" then
        local off = Get("palette") == "daylight" and API.Colors().OFF or GREY
        return off[1], off[2], off[3]
    end
    local set = (Get("palette") == "bright" and BRIGHT) or (Get("palette") == "colorblind" and COLORBLIND)
    if set then
        local t = set[state] or set.SAFE
        return t[1], t[2], t[3]
    end
    local c = API.Colors()
    local t = (state == "DANGER" and c.BAD) or (state == "CAUTION" and c.WARN) or c.GOOD
    t = t or FALLBACK[state] or FALLBACK.SAFE
    return t[1], t[2], t[3]
end

-- ---------------------------------------------------------------------------------------------
-- Nameplate markers
-- ---------------------------------------------------------------------------------------------

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local TICK = 0.2

local plates = {}    -- Daylight UI's nameplate frame -> its unit ("nameplate3"), live ones only
local previews = {}  -- sample plates in test mode / the options preview -> true
local marks = {}     -- frame -> our texture, made once on its holder

local function PlatesWanted()
    return Get("plates") and API.IsModuleEnabled("Nameplates")
end

-- The orb: a see-through disc in the state color with Daylight UI's soft glow behind it (the glow
-- is what breathes in danger).
local DUI_MEDIA = "Interface\\AddOns\\DaylightUI\\Media\\"
local GLOW_SCALE = 2.4
local ORB_ALPHA = 0.75

local function IsRound(style) return style == "dot" or style == "orb" end
local GROW = { CAUTION = 1.35, DANGER = 1.7 }

-- Whether the close-to-pulling warnings speak for this state now. Out of a fight: yellow and red.
-- In one (an add about to join): what "In a fight" says, red only by default, so moving about
-- mid-pull doesn't keep flashing yellow.
local function CloseAllowed(state)
    if state ~= "CAUTION" and state ~= "DANGER" then return false end
    if not UnitAffectingCombat("player") then return true end
    local mode = Get("combatWarn")
    if mode == "all" then return true end
    if mode == "off" then return false end
    return state == "DANGER"
end

-- How far Daylight UI's own pieces reach out from the bar on one side, so the marker sits past
-- all of them. Two readings, the larger wins:
--   * the room Daylight UI's layout keeps on the plate for its target arrows (arrowL / arrowR /
--     arrowUp), plus the target arrow itself while it shows;
--   * each piece showing now, level with the bar, measured: some only appear after the layout
--     (the threat % in a fight).
-- Neither is a published API (the plate's fields), so all of it is read with care and counts as
-- 0 when it isn't there.
local SIDE_KEY = { left = "arrowL", right = "arrowR", top = "arrowUp" }
local PIECES = { "threatPct", "percent", "level", "marker", "quest", "questArt", "questCount", "dragon",
    "dotSkull", "execIcon", "mobTarget" }

local function Piece(frame, key)
    local ok, part = pcall(API.GetPart, frame, key)
    if ok and type(part) == "table" then return part end
    local raw = rawget(frame, key)
    return type(raw) == "table" and raw or nil
end

local function Measured(frame, bar, side)
    local hl, hr, hb, ht = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
    if not (hl and hr and hb and ht) then return 0 end
    local reach = 0
    for _, key in ipairs(PIECES) do
        local r = Piece(frame, key)
        if r and r.IsVisible and r:IsVisible() then
            local l, rr, b, t = r:GetLeft(), r:GetRight(), r:GetBottom(), r:GetTop()
            if l and rr and b and t and t > hb and b < ht then   -- level with the bar
                if side == "left" and l < hl then reach = math.max(reach, hl - l)
                elseif side == "right" and rr > hr then reach = math.max(reach, rr - hr) end
            end
        end
    end
    return reach
end

local function SideRoom(frame, side, bar)
    local ok, room = pcall(function()
        local used = tonumber(rawget(frame, SIDE_KEY[side] or "arrowL")) or 0
        if bar and side ~= "top" then used = math.max(used, Measured(frame, bar, side)) end
        local arrows = rawget(frame, "arrows")
        local a = type(arrows) == "table" and arrows[side] or nil
        if a and a.IsShown and a:IsShown() then
            local w = side == "top" and a:GetHeight() or a:GetWidth()
            used = used + (tonumber(w) or 0) + 4
        end
        return floor(used + 0.5)
    end)
    return ok and room or 0
end

local function Layout(frame, m)
    -- Placed against the health bar: the plate's own frame can be much smaller than what's drawn.
    local ok, bar = pcall(API.GetPart, frame, "health")
    local holder = ok and bar or m.holder
    local style = Get("plateStyle")
    m:ClearAllPoints()
    if not IsRound(style) then
        if m.masked then m:RemoveMaskTexture(m.mask); m.masked = false end
        m:SetHeight(2)
        m:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -2)
        m:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -2)
    else
        if not m.masked then m:AddMaskTexture(m.mask); m.masked = true end
        local size = tonumber(Get("plateSize")) or DEFAULTS.plateSize
        m:SetSize(size, size)
        m.swords:SetSize(size * 1.3, size * 1.3)
        m.glow:SetSize(size * GLOW_SCALE, size * GLOW_SCALE)
        local side = Get("plateSide")
        -- Clear of the plate's border and the orb's glow, and past Daylight UI's own pieces.
        local room = SideRoom(frame, side, ok and bar or nil)
        m.room = room
        local gap = (tonumber(Get("plateGap")) or DEFAULTS.plateGap) + room
        if side == "right" then
            m:SetPoint("LEFT", holder, "RIGHT", gap, 0)
        elseif side == "top" then
            m:SetPoint("BOTTOM", holder, "TOP", 0, gap)
        else
            m:SetPoint("RIGHT", holder, "LEFT", -gap, 0)
        end
    end
    m.isOrb = style == "orb"
    m.grow = 1
    -- The range text sits past the marker, on its outer side (under the middle for the bar).
    local t = m.text
    t:ClearAllPoints()
    local pad = m.isOrb and 4 or 3
    if not IsRound(style) then
        t:SetPoint("TOP", m, "BOTTOM", 0, -1)
    elseif Get("plateSide") == "right" or Get("plateSide") == "top" then
        t:SetPoint("LEFT", m, "RIGHT", pad, 0); t:SetJustifyH("LEFT")
    else
        t:SetPoint("RIGHT", m, "LEFT", -pad, 0); t:SetJustifyH("RIGHT")
    end
    m.style = nil
end

local function TextFont(t)
    local ok, font = pcall(API.Font)
    t:SetFont(ok and font or STANDARD_TEXT_FONT, 10, "OUTLINE")
end

local function Mark(frame)
    local m = marks[frame]
    if m then return m end
    local holder = API.Attach(frame)
    if not holder then return nil end
    m = holder:CreateTexture(nil, "OVERLAY", nil, 4)
    m.holder = holder
    m.mask = holder:CreateMaskTexture()
    m.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m.mask:SetAllPoints(m)
    m.masked = false
    m.glow = holder:CreateTexture(nil, "OVERLAY", nil, 3)
    m.glow:SetTexture(DUI_MEDIA .. "glow.png")
    m.glow:SetBlendMode("ADD")
    m.glow:SetPoint("CENTER", m, "CENTER")
    -- Daylight UI's own combat mark (its unit frames' crossed swords).
    m.swords = holder:CreateTexture(nil, "OVERLAY", nil, 7)
    m.swords:SetTexture(DUI_MEDIA .. "status-combat.png")
    m.swords:SetPoint("CENTER", m, "CENTER")
    m.swords:Hide()
    m.text = holder:CreateFontString(nil, "OVERLAY")
    TextFont(m.text)
    m.text:Hide()
    m:Hide(); m.glow:Hide()
    marks[frame] = m
    Layout(frame, m)
    return m
end

local function HideMark(frame)
    local m = marks[frame]
    if m then
        m:Hide(); m.text:Hide(); m.glow:Hide(); m.swords:Hide()
        m.state = nil; m.pulsing = false
    end
end

local function Paint(frame, m, state, short, fighting, r, g, b)
    if m.state ~= state or m.r ~= r or m.g ~= g or m.b ~= b then
        m:SetColorTexture(r, g, b, 1)
        m.glow:SetVertexColor(r, g, b)
        m.swords:SetVertexColor(r, g, b)
        m.state, m.r, m.g, m.b = state, r, g, b
    end
    -- In a fight the swords take the marker's place (the line style keeps its line).
    local swords = fighting and Get("combatIcon") and IsRound(Get("plateStyle"))
    m.pulsing = state == "DANGER" and not fighting and Get("pulse")
    -- Out of a fight, the marker grows as you near the edge (outward: it's anchored at the bar).
    local grow = 1
    if Get("growClose") and not fighting and IsRound(Get("plateStyle")) and CloseAllowed(state) then
        grow = GROW[state] or 1
    end
    if m.grow ~= grow then
        m.grow = grow
        local size = (tonumber(Get("plateSize")) or DEFAULTS.plateSize) * grow
        m:SetSize(size, size)
        m.glow:SetSize(size * GLOW_SCALE, size * GLOW_SCALE)
    end
    m:SetAlpha(m.isOrb and ORB_ALPHA or 1)
    if not m.pulsing then m.glow:SetAlpha(fighting and 0.45 or 0.7) end
    m:SetShown(not swords)
    m.swords:SetShown(swords)
    local orb = m.isOrb and not swords
    m.glow:SetShown(m.isOrb and (orb or state == "DANGER"))
    if Get("plateText") and short then
        if m.short ~= short then m.text:SetText(short); m.short = short end
        m.text:SetTextColor(r, g, b)
        m.text:Show()
    else
        m.text:Hide()
    end
end

local function UpdatePlate(frame, unit)
    -- A quest mark or the target arrows came or went: step around them.
    local m0 = marks[frame]
    if m0 and IsRound(Get("plateStyle")) then
        local okBar, bar = pcall(API.GetPart, frame, "health")
        if SideRoom(frame, Get("plateSide"), okBar and bar or nil) ~= m0.room then Layout(frame, m0) end
    end
    local state, radius, minD, maxD, est, _, aggressive, short, fighting = Read(unit)
    if not state
        or (not aggressive and Get("hideNeutral"))
        or ((state == "SAFE" or state == "BUSY") and Get("hideSafe")) then
        HideMark(frame)
        return
    end
    local m = Mark(frame)
    if m then Paint(frame, m, state, short, fighting, StateColor(state, radius, minD, maxD, est)) end
end

local function PaintPreview(frame)
    local m = Mark(frame)
    if not m then return end
    if not PlatesWanted() then m:Hide(); return end
    Paint(frame, m, "CAUTION", "22-25", false, StateColor("CAUTION", 20, 22, 25, 23))
end

local driver = CreateFrame("Frame")
driver:Hide()
local elapsed, clock = 0, 0

local function UpdateAll()
    if not PlatesWanted() or Paused() then
        for frame in pairs(plates) do HideMark(frame) end
        return
    end
    for frame, unit in pairs(plates) do UpdatePlate(frame, unit) end
end

driver:SetScript("OnUpdate", function(_, dt)
    clock = clock + dt
    elapsed = elapsed + dt
    if elapsed >= TICK then
        elapsed = 0
        UpdateAll()
    end
    local a = 0.55 + 0.45 * sin(clock * 6)
    for _, m in pairs(marks) do
        if m.pulsing and m:IsShown() then
            if m.isOrb then m.glow:SetAlpha(a) else m:SetAlpha(a) end
        end
    end
end)

local function Drive()
    driver:SetShown(PlatesWanted() and next(plates) ~= nil)
    if not driver:IsShown() then
        for frame in pairs(plates) do HideMark(frame) end
    end
end

local function Track(kind, frame, unit, isPreview)
    if kind ~= "nameplate" then return end
    if isPreview then
        previews[frame] = true
        PaintPreview(frame)
        return
    end
    if type(unit) == "string" then
        plates[frame] = unit
        UpdatePlate(frame, unit)
    else
        plates[frame] = nil
        HideMark(frame)
    end
    Drive()
end

me.On("FrameMade", Track)
me.On("FrameUnitChanged", Track)
me.On("FrameRemoved", function(kind, frame, _, isPreview)
    if kind ~= "nameplate" then return end
    if isPreview then previews[frame] = nil end
    plates[frame] = nil
    HideMark(frame)
    Drive()
end)
me.On("FrameStyled", function(kind, frame)
    if kind ~= "nameplate" or not marks[frame] then return end
    Layout(frame, marks[frame])
    if previews[frame] then PaintPreview(frame) end
end)
me.On("StyleChanged", function()
    for _, m in pairs(marks) do m.state = nil; TextFont(m.text) end
end)

-- ---------------------------------------------------------------------------------------------
-- AggroRange's own orbs: one marker per plate
-- ---------------------------------------------------------------------------------------------

local function ApplyOrbsChoice()
    local db = AggroRangeDB
    if type(db) ~= "table" then return end
    local ours = PlatesWanted() and Get("replaceOrbs")
    if ours then
        if db.showNameplateOrbs ~= false then
            db.showNameplateOrbs = false   -- AggroRange checks this on every orb update
            DB().hidOrbs = true
        end
    elseif DB().hidOrbs then
        DB().hidOrbs = nil
        db.showNameplateOrbs = true
    end
end

-- ---------------------------------------------------------------------------------------------
-- The Nearby window: the unpulled mobs you're closest to pulling, for creeping through a dungeon.
-- Sorted by yards to spare (the near end of the range bracket minus the aggro radius, so it errs
-- safe), not by distance: an elite pack at 30 yd can be closer to pulling than a grey at 15.
-- Mobs already fighting you are left out (counted in the header): what matters mid-fight is the
-- pack you might add. Any visible enemy nameplate counts, Daylight UI's or not.
-- ---------------------------------------------------------------------------------------------

local ROW_H, RADAR_W, PAD, HEAD_H = 18, 290, 8, 18
local RADAR_SPOT = { "TOPRIGHT", UIParent, "TOPRIGHT", -260, -260 }   -- top pinned: folding keeps the header put
local radar = CreateFrame("Frame", "DaylightPullRangeNearby", UIParent)
radar:SetSize(RADAR_W, PAD * 2 + HEAD_H + ROW_H)
radar:SetPoint(RADAR_SPOT[1], RADAR_SPOT[2], RADAR_SPOT[3], RADAR_SPOT[4], RADAR_SPOT[5])
radar:SetFrameStrata("MEDIUM")
radar:SetClampedToScreen(true)
radar:Hide()
pcall(API.Skin, radar, { window = true })
local skinnedH = radar:GetHeight()

-- The header folds the window: a click anywhere on it. Folded, it still says the one thing that
-- matters (the closest mob's yards to spare) and how many are on you.
local function Folded() return DB().radarFolded == true end

local head = CreateFrame("Button", nil, radar)
head:SetPoint("TOPLEFT", 0, 0)
head:SetPoint("TOPRIGHT", 0, 0)
head:SetHeight(PAD + HEAD_H)
head:RegisterForClicks("LeftButtonUp")
local chevron = head:CreateTexture(nil, "ARTWORK")
chevron:SetTexture(DUI_MEDIA .. "ui-chevron.png")
chevron:SetSize(10, 10)
chevron:SetPoint("TOPRIGHT", -PAD, -PAD - 2)
local title = API.Text(head, "small", "LEFT")
title:SetPoint("TOPLEFT", PAD, -PAD)
title:SetText("Nearby")
local summary = API.Text(head, "small", "LEFT")
summary:SetPoint("LEFT", title, "RIGHT", 6, 0)
local fightText = API.Text(head, "small", "RIGHT")
fightText:SetPoint("RIGHT", chevron, "LEFT", -6, 0)

local function PaintChevron(over)
    local r, g, b
    if over then r, g, b = API.Accent() else local c = API.Colors().LABEL; r, g, b = c[1], c[2], c[3] end
    chevron:SetVertexColor(r, g, b)
    chevron:SetRotation(Folded() and math.pi / 2 or 0)   -- down open, right folded
end
head:SetScript("OnEnter", function() PaintChevron(true) end)
head:SetScript("OnLeave", function() PaintChevron(false) end)
local emptyText = API.Text(radar, "small", "LEFT")
emptyText:SetPoint("TOPLEFT", PAD, -(PAD + HEAD_H))
emptyText:SetText("No mobs close by")

local rows = {}
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, radar)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", radar, "TOPLEFT", PAD, -(PAD + HEAD_H + (i - 1) * ROW_H))
    r:SetPoint("RIGHT", radar, "RIGHT", -PAD, 0)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetSize(10, 10)
    r.dot:SetPoint("LEFT", 2, 0)
    r.mask = r:CreateMaskTexture()
    r.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    r.mask:SetAllPoints(r.dot)
    r.dot:AddMaskTexture(r.mask)
    r.dot:SetAlpha(ORB_ALPHA)
    r.swords = r:CreateTexture(nil, "ARTWORK")
    r.swords:SetTexture(DUI_MEDIA .. "status-combat.png")
    r.swords:SetSize(14, 14)
    r.swords:SetPoint("CENTER", r.dot, "CENTER")
    r.swords:Hide()
    r.gap = API.Text(r, "small", "RIGHT")
    r.gap:SetPoint("RIGHT", 0, 0)
    r.gap:SetWidth(56)
    -- Level and name apart: in a dungeon the game hides unit names from addons. A hidden name can
    -- still be shown (handed straight to SetText) but never joined to other text.
    r.level = API.Text(r, "small", "LEFT")
    r.level:SetPoint("LEFT", r.dot, "RIGHT", 6, 0)
    r.level:SetWidth(30)
    r.name = API.Text(r, "small", "LEFT")
    r.name:SetPoint("LEFT", r.level, "RIGHT", 2, 0)
    r.name:SetPoint("RIGHT", r.gap, "LEFT", -4, 0)
    r.name:SetWordWrap(false)
    rows[i] = r
    return r
end

local function LevelText(unit)
    local lv = UnitLevel(unit)
    local cls = UnitClassification(unit)
    if not lv or lv <= 0 or cls == "worldboss" then return "|cffff4040??|r" end
    local c = GetQuestDifficultyColor and GetQuestDifficultyColor(lv)
    local hex = c and ("%02x%02x%02x"):format(floor(c.r * 255), floor(c.g * 255), floor(c.b * 255)) or "ffffff"
    local elite = (cls == "elite" or cls == "rareelite") and "+" or ""
    return "|cff" .. hex .. lv .. elite .. "|r"
end

local seen, pool = {}, {}
local function Gather()
    local n, fightingUs = 0, 0
    for i = 1, 40 do
        local u = "nameplate" .. i
        if UnitExists(u) then
            local state, radius, minD, maxD, _, _, aggressive, short, fighting = Read(u)
            if state and (fighting or aggressive or not Get("hideNeutral")) then
                if fighting and state == "DANGER" then fightingUs = fightingUs + 1 end
                n = n + 1
                local e = pool[n] or {}
                pool[n] = e
                e.unit, e.state, e.aggressive, e.fighting, e.short = u, state, aggressive, fighting, short
                e.gap = (aggressive and not fighting) and (minD - EffRadius(radius)) or math.huge
                e.radius, e.minD = radius, minD
                e.inside = aggressive and maxD <= EffRadius(radius)
                seen[n] = e
            end
        end
    end
    for i = n + 1, #seen do seen[i] = nil end
    -- Nearest: every mob by distance, fighting or not (the swords say which). Closest to pulling:
    -- the ones you could still pull first, fewest yards to spare on top, then the fight, nearest
    -- first.
    if Get("radarSort") == "pull" then
        table.sort(seen, function(a, b)
            if a.fighting ~= b.fighting then return not a.fighting end
            if a.fighting then return a.minD < b.minD end
            return a.gap < b.gap
        end)
    else
        table.sort(seen, function(a, b) return a.minD < b.minD end)
    end
    return n, fightingUs
end

-- The unpulled, hostile mob with the fewest yards to spare, whatever the list's order.
local function MostAtRisk(n)
    local best
    for i = 1, n do
        local e = seen[i]
        if not e.fighting and e.aggressive and (not best or e.gap < best.gap) then best = e end
    end
    return best
end

local function Resize(shown)
    local h = Folded() and (PAD * 2 + HEAD_H - 4) or (PAD * 2 + HEAD_H + math.max(1, shown) * ROW_H)
    radar:SetHeight(h)
    if h ~= skinnedH then pcall(API.Skin, radar, { window = true }); skinnedH = h end
end

-- The name as the game gives it, hidden or not: SetText may show a secret, nothing else may touch
-- it. Without a name at all, the row still has its level and spare yards.
local RawUnitName = _G.UnitName
local function ShowName(fs, unit)
    if not (RawUnitName and pcall(fs.SetText, fs, (RawUnitName(unit)))) then fs:SetText("") end
end

-- Sample rows while /dui unlock is on, so there's something to drag.
local SAMPLE = {
    { level = "|cffff802033+|r", name = "Defias Overseer", gap = "edge", state = "CAUTION" },
    { level = "|cffffff0031|r", name = "Defias Taskmaster", gap = "+3 yd", state = "CAUTION" },
    { level = "|cffffff0030|r", name = "Kobold Digger", gap = "+14 yd", state = "SAFE" },
}

local function Previewing()
    local ok, on = pcall(me.IsPreviewing, "nearby")
    if ok and on then return true end
    local okT, test = pcall(me.IsPreviewing, "pull")
    return okT and test
end

local function PaintRadar(n, fightingUs, preview)
    local C = API.Colors()
    title:SetTextColor(C.LABEL[1], C.LABEL[2], C.LABEL[3])
    PaintChevron(head:IsMouseOver())
    local folded = Folded()
    if preview then
        fightText:SetText("2 in fight"); fightText:SetTextColor(C.BAD[1], C.BAD[2], C.BAD[3]); fightText:Show()
        local cr, cg, cb = StateColor("CAUTION")
        summary:SetText(folded and "edge" or ""); summary:SetTextColor(cr, cg, cb)
        local shown = folded and 0 or #SAMPLE
        for i = 1, shown do
            local e, r = SAMPLE[i], Row(i)
            local sr, sg, sb = StateColor(e.state)
            r.dot:SetColorTexture(sr, sg, sb, 1)
            r.dot:Show(); r.swords:Hide()
            r.level:SetText(e.level); r.name:SetText(e.name)
            r.name:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
            r.gap:SetText(e.gap); r.gap:SetTextColor(sr, sg, sb)
            r:Show()
        end
        for i = shown + 1, #rows do rows[i]:Hide() end
        emptyText:Hide()
        Resize(#SAMPLE)
        return
    end
    if fightingUs > 0 then
        fightText:SetText(fightingUs .. " in fight")
        fightText:SetTextColor(C.BAD[1], C.BAD[2], C.BAD[3])
        fightText:Show()
    else
        fightText:Hide()
    end
    -- Folded: the spare yards of the mob you're closest to pulling, beside the title, no rows.
    local risk = folded and MostAtRisk(n)
    if risk then
        local cr, cg, cb = StateColor(risk.state, risk.radius, risk.minD)
        summary:SetText(risk.gap <= 0 and (risk.inside and "PULL" or "edge") or ("+%d yd"):format(floor(risk.gap)))
        summary:SetTextColor(cr, cg, cb)
    else
        summary:SetText("")   -- nothing left to pull: the header's count says it
    end
    local max = tonumber(Get("radarCount")) or DEFAULTS.radarCount
    local shown = folded and 0 or math.min(n, max)
    for i = 1, shown do
        local e, r = seen[i], Row(i)
        local cr, cg, cb = StateColor(e.state, e.radius, e.minD)
        r.dot:SetColorTexture(cr, cg, cb, 1)
        r.dot:SetShown(not e.fighting)
        r.swords:SetVertexColor(cr, cg, cb)
        r.swords:SetShown(e.fighting)
        r.level:SetText(LevelText(e.unit))
        ShowName(r.name, e.unit)
        r.name:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
        if e.fighting then
            r.gap:SetText(e.short and (e.short .. " yd") or "")   -- in the fight: just how far
            r.gap:SetTextColor(cr, cg, cb)
        elseif not e.aggressive then
            r.gap:SetText("neutral")
            r.gap:SetTextColor(C.OFF[1], C.OFF[2], C.OFF[3])
        elseif e.gap <= 0 then
            r.gap:SetText(e.inside and "PULL" or "edge")   -- edge: the bracket straddles the radius
            r.gap:SetTextColor(cr, cg, cb)
        else
            r.gap:SetText(("+%d yd"):format(floor(e.gap)))
            r.gap:SetTextColor(cr, cg, cb)
        end
        r:Show()
    end
    for i = shown + 1, #rows do rows[i]:Hide() end
    emptyText:SetShown(shown == 0 and not folded)
    emptyText:SetTextColor(C.OFF[1], C.OFF[2], C.OFF[3])
    Resize(shown)
end

-- The alert: one sound when you step inside the aggro radius of an unpulled mob, then quiet until
-- you've been clear of every red radius for REARM seconds. It doesn't tell mobs apart: in a
-- dungeon the game hides their names and reshuffles nameplate slots as plates come and go, so
-- "a mob that wasn't red before" kept turning up in a packed room (Scholomance), dinging every
-- couple of seconds. Never in a fight: you've already pulled.
local SOUNDS = { warning = 8959, ping = 3175 }   -- the raid warning horn, the map ping
local REARM = 3
local armed, clearSince = true, nil
local function CheckAlert(n)
    local now, inside = GetTime(), false
    for i = 1, n do
        local e = seen[i]
        if e.aggressive and not e.fighting and e.state == "DANGER" then inside = true; break end
    end
    if PlainBool(UnitAffectingCombat("player")) then armed, clearSince = false, nil; return end
    if not inside then
        clearSince = clearSince or now
        if now - clearSince >= REARM then armed = true end
        return
    end
    clearSince = nil
    if armed then
        armed = false
        pcall(PlaySound, SOUNDS[Get("soundKind")] or SOUNDS.warning, "Master")
    end
end

-- The warning: out of a fight, the closest mob you're about to pull in big letters near the top
-- of the screen, so it's seen while you watch the pack, not the plates.
local WARN_SPOT = { "TOP", UIParent, "TOP", 0, -170 }
local warn = CreateFrame("Frame", "DaylightPullRangeWarning", UIParent)
warn:SetSize(260, 52)
warn:SetPoint(WARN_SPOT[1], WARN_SPOT[2], WARN_SPOT[3], WARN_SPOT[4], WARN_SPOT[5])
warn:SetFrameStrata("HIGH")
warn:Hide()
local warnBig = API.Text(warn, "title", "CENTER")
warnBig:SetPoint("TOP", 0, 0)
local warnLevel = API.Text(warn, "body", "RIGHT")
local warnName = API.Text(warn, "body", "LEFT")
warnName:SetPoint("TOP", warnBig, "BOTTOM", 14, -4)
warnLevel:SetPoint("RIGHT", warnName, "LEFT", -6, 0)

local function GapWord(e)
    if e.gap <= 0 then return e.inside and "PULL" or "edge" end
    return ("+%d yd"):format(floor(e.gap))
end

local function PaintWarning(word, levelText, unit, r, g, b, sampleName)
    warnBig:SetText(word)
    warnBig:SetTextColor(r, g, b)
    warnLevel:SetText(levelText)
    if unit then ShowName(warnName, unit) else warnName:SetText(sampleName or "") end
    local C = API.Colors()
    warnName:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
    warn:Show()
end

-- The mob you're closest to pulling, when that's yellow or red (in a fight: as "In a fight" says).
-- Mobs already fighting never count: only a new pull or an add.
local function Closest(n)
    local e = MostAtRisk(n)
    return e and CloseAllowed(e.state) and e or nil
end

local function UpdateWarning(e)
    if not (e and Get("callout")) then warn:Hide(); return end
    local r, g, b = StateColor(e.state, e.radius, e.minD)
    PaintWarning(GapWord(e), LevelText(e.unit), e.unit, r, g, b)
end

-- The screen's edges: a glow along every border (our own art: clear in the middle), yellow near
-- the edge, red and breathing inside. Over the UI, so bars along the edges (Daylight UI's top
-- strip, the minimap) don't cut it off: it adds light, it doesn't cover, and it's never clickable.
-- Below dialogs and tooltips.
-- Sized to the whole screen (WorldFrame), not UIParent: on a Mac with a notch the game keeps
-- UIParent below the notch while the world draws up to the top edge.
local edge = CreateFrame("Frame", nil, UIParent)
local screen = _G.WorldFrame or UIParent
edge:SetPoint("TOPLEFT", screen, "TOPLEFT")
edge:SetPoint("BOTTOMRIGHT", screen, "BOTTOMRIGHT")
edge:SetFrameStrata("FULLSCREEN")
edge:EnableMouse(false)
edge:Hide()
local edgeTex = edge:CreateTexture(nil, "BACKGROUND")
edgeTex:SetAllPoints(edge)
edgeTex:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\edge.png")
edgeTex:SetBlendMode("ADD")
local EDGE_ALPHA = { CAUTION = 0.55, DANGER = 1 }   -- times the strength setting

local function UpdateEdge(e)
    if not (e and Get("screenEdge")) or (Get("edgeWhere") == "instance" and not InDungeonOrRaid()) then
        edge:Hide(); edge.pulsing = false; return
    end
    local r, g, b = StateColor(e.state, e.radius, e.minD)
    edgeTex:SetVertexColor(r, g, b)
    edge.base = (EDGE_ALPHA[e.state] or 0.5) * ((tonumber(Get("edgeStrength")) or DEFAULTS.edgeStrength) / 100)
    edge.pulsing = e.state == "DANGER" and Get("pulse")
    if not edge.pulsing then edge:SetAlpha(edge.base) end
    edge:Show()
end

-- A Daylight UI Proc Alert flare around the character while you're inside a mob's radius.
local flareOk = pcall(me.AddProcAlert, "pull", { name = "About to pull", design = "flames", anim = "pulse", sound = "none" })
local flareUp = false
local function UpdateFlare(e)
    local want = flareOk and Get("procFlare") and e ~= nil and e.state == "DANGER"
    if want and not flareUp then flareUp = pcall(me.ShowProcAlert, "pull", {}) end
    if not want and flareUp then pcall(me.HideProcAlert, "pull"); flareUp = false end
end

-- The way to the mob you're closest to pulling: an arrow around your character, toward its
-- nameplate. Just outside Healer Auras' ring when that's on (its center is where you put your
-- character), else around Daylight UI's proc alerts (also on your character), else the screen's
-- middle. The game gives add-ons no mob positions, only where nameplates are on screen, so it shows
-- only while the mob's nameplate does.
local pointer = CreateFrame("Frame", nil, UIParent)
pointer:SetFrameStrata("MEDIUM")
pointer:SetSize(26, 26)
pointer:EnableMouse(false)
pointer:Hide()
local pointerTex = pointer:CreateTexture(nil, "OVERLAY")
pointerTex:SetAllPoints(pointer)
-- The glow: a soft arc of light on the ring itself, facing the mob, like Healer Auras' glow.
local pointerGlow = CreateFrame("Frame", nil, UIParent)
pointerGlow:SetFrameStrata("MEDIUM")
pointerGlow:EnableMouse(false)
pointerGlow:Hide()
local glowTex = pointerGlow:CreateTexture(nil, "ARTWORK")
glowTex:SetAllPoints(pointerGlow)
glowTex:SetBlendMode("ADD")
glowTex:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\pointer-glow.png")
pointerTex:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\pointer.png")
local pointerUnit, pointerAngle
-- The tether: where the game won't let add-ons read where a nameplate is (in dungeons, asking
-- errors), a line the game draws itself from your character to the mob's plate, clear at your end
-- and solid at the mob's. Nothing reads a position: the line is just pinned at both ends.
local tether = { holder = CreateFrame("Frame", nil, UIParent) }
tether.holder:SetFrameStrata("MEDIUM")
tether.holder:EnableMouse(false)
tether.holder:SetAllPoints(UIParent)
tether.holder:Hide()
tether.line = tether.holder.CreateLine and tether.holder:CreateLine(nil, "OVERLAY") or nil
if tether.line then
    tether.line:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\pointer-tether.png")
end
function tether.Show(anchor, plate, size)
    local line = tether.line
    if not (line and plate) then return false end
    local ok = pcall(function()
        line:ClearAllPoints()
        line:SetStartPoint("CENTER", anchor, 0, 0)
        line:SetEndPoint("CENTER", plate, 0, 0)
        line:SetThickness(math.max(3, size * 0.3))
    end)
    tether.holder:SetShown(ok)
    return ok
end
local function Num(v) if Secret(v) or type(v) ~= "number" then return nil end return v end
local function Center(frame)
    if type(frame) ~= "table" or not frame.GetCenter then return nil end
    local ok, x, y = pcall(frame.GetCenter, frame)
    local okS, scale = pcall(frame.GetEffectiveScale, frame)
    x, y, scale = ok and Num(x), ok and Num(y), okS and Num(scale)
    if not (x and y and scale) then return nil end
    return x * scale, y * scale
end
-- Where a mob's nameplate is on screen. In dungeons the game can keep the plate's own spot hidden
-- (a secret), so try, in turn: Daylight UI's plate, our marker on it, the game's plate, its unit
-- frame. Also says why none worked ("secret" or "none"), for /dui pull debug.
local function PlateCenter(unit)
    local tries, why = {}, "none"
    for frame, u in pairs(plates) do
        if u == unit then tries[#tries + 1] = frame; tries[#tries + 1] = marks[frame] end
    end
    local find = C_NamePlate and C_NamePlate.GetNamePlateForUnit
    if find then
        local ok, plate = pcall(find, unit)
        if ok and type(plate) == "table" then
            tries[#tries + 1] = plate
            tries[#tries + 1] = rawget(plate, "UnitFrame")
        end
    end
    for _, f in ipairs(tries) do
        local x, y = Center(f)
        if x then return x, y end
        if type(f) == "table" and f.GetCenter then
            local ok, rx = pcall(f.GetCenter, f)
            if ok and Secret(rx) then why = "secret" end
        end
    end
    return nil, nil, why, #tries, tries
end
-- Where you are on screen, and the circle around you: Healer Auras' ring when it's on.
local function CharacterSpot()
    local ha = _G.DaylightHealerAuraCenter
    if ha and ha:IsVisible() then
        local ok, r = pcall(DUI.Get, DUI, "DaylightHealerAuras", "layout.radius")
        return ha, (ok and Num(r) or 120)
    end
    local ok, procs = pcall(API.GetFrame, "procs")
    if ok and procs then return procs, 90 end
    return UIParent, 120
end
local function Look()
    local l = Get("pointerLook")
    if l == "arrow" or l == "glow" then return l end
    return "both"
end
local function PlacePointer()
    local anchor, r = CharacterSpot()
    local cx, cy = Center(anchor)
    if not cx then pointer:Hide(); pointerGlow:Hide(); tether.holder:Hide(); return end
    local a = pointerAngle
    if pointerUnit then
        local px, py, _, tried, frames = PlateCenter(pointerUnit)
        if not px then
            pointer:Hide(); pointerGlow:Hide()
            local plate = frames and frames[1]
            if not ((tried or 0) > 0 and tether.Show(anchor, plate, tonumber(Get("pointerSize")) or DEFAULTS.pointerSize)) then
                tether.holder:Hide()
            end
            return
        end
        tether.holder:Hide()
        a = atan2(py - cy, px - cx)
    end
    if not a then pointer:Hide(); pointerGlow:Hide(); tether.holder:Hide(); return end
    local okA, as = pcall(anchor.GetEffectiveScale, anchor)
    as = okA and Num(as) or 1
    local okU, us = pcall(UIParent.GetEffectiveScale, UIParent)
    us = okU and Num(us) or 1
    local look = Look()
    local size = tonumber(Get("pointerSize")) or DEFAULTS.pointerSize
    -- The art points up (the arrow) or bulges up (the glow); the game turns a texture counterclockwise.
    local function at(f, tex, radius, w, h)
        f:SetSize(w, h)
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (cx + math.cos(a) * radius * as) / us, (cy + math.sin(a) * radius * as) / us)
        pcall(tex.SetRotation, tex, a - math.pi / 2)
        f:Show()
    end
    if look ~= "glow" then
        at(pointer, pointerTex, r + (tonumber(Get("pointerGap")) or DEFAULTS.pointerGap), size, size)
    else
        pointer:Hide()
    end
    if look ~= "arrow" then
        at(pointerGlow, glowTex, r, size * 4, size * 2)
    else
        pointerGlow:Hide()
    end
end
local pointerClock = 0
-- One clock for both (the arrow may be off while the glow shows).
local pointerDriver = CreateFrame("Frame")
pointerDriver:Hide()
pointerDriver:SetScript("OnUpdate", function(_, dt)
    PlacePointer()
    if pointer.pulsing then
        pointerClock = pointerClock + dt
        local k = 0.6 + 0.4 * sin(pointerClock * 6)
        pointer:SetAlpha(k)
        pointerGlow:SetAlpha(k)
        tether.holder:SetAlpha(k)
    end
end)
-- e: the mob (nil hides it); sample: an angle for the settings preview.
local function UpdatePointer(e, sample)
    if not Get("pointer") or not (e or sample) then
        pointerUnit, pointerAngle = nil, nil
        pointer:Hide()
        pointerGlow:Hide()
        tether.holder:Hide()
        pointerDriver:Hide()
        return
    end
    local r, g, b = StateColor(e and e.state or "CAUTION", e and e.radius, e and e.minD)
    pointerTex:SetVertexColor(r, g, b)
    glowTex:SetVertexColor(r, g, b)
    if tether.line then tether.line:SetVertexColor(r, g, b) end
    pointerUnit, pointerAngle = e and e.unit or nil, sample
    pointer.pulsing = e and e.state == "DANGER" and Get("pulse") or false
    if not pointer.pulsing then pointer:SetAlpha(1); pointerGlow:SetAlpha(1); tether.holder:SetAlpha(1) end
    pointerDriver:Show()
    PlacePointer()
end

local function UpdateClose(n)
    local e = n and Closest(n) or nil
    UpdateWarning(e)
    UpdateEdge(e)
    UpdateFlare(e)
    UpdatePointer(e)
end

local function CloseWanted() return Get("callout") or Get("screenEdge") or Get("procFlare") or Get("pointer") end

local FadeRadarSelf   -- set below, once the Nearby window's fade is registered
local radarTick = CreateFrame("Frame")
local radarElapsed = 0
local function RadarUpdate()
    local want, sound, warning = Get("radar"), Get("sound"), Get("callout")
    local close = CloseWanted()
    if Previewing() then
        UpdateEdge(nil); UpdateFlare(nil)
        UpdatePointer(nil, math.rad(50))
        if want then PaintRadar(0, 0, true); radar:Show() else radar:Hide() end
        if warning then
            local r, g, b = StateColor("CAUTION")
            PaintWarning("edge", "|cffff802033+|r", nil, r, g, b, "Defias Overseer")
        else
            warn:Hide()
        end
        return
    end
    if Paused() or not (want or sound or close) then radar:Hide(); UpdateClose(nil); return end
    local n, fightingUs = Gather()
    if sound and (Get("soundWhere") ~= "instance" or InDungeonOrRaid()) then CheckAlert(n) end
    UpdateClose(close and n or nil)
    if not want then radar:Hide(); return end
    PaintRadar(n, fightingUs)
    radar:SetShown(n > 0 or not Get("radarHideEmpty"))
    if FadeRadarSelf then FadeRadarSelf() end
end
local edgeClock = 0
radarTick:SetScript("OnUpdate", function(_, dt)
    if edge.pulsing and edge:IsShown() then
        edgeClock = edgeClock + dt
        edge:SetAlpha(edge.base * (0.55 + 0.45 * sin(edgeClock * 5)))
    end
    radarElapsed = radarElapsed + dt
    if radarElapsed < TICK then return end
    radarElapsed = 0
    RadarUpdate()
end)
local function DriveRadar()
    radarTick:SetShown((Get("radar") or Get("sound") or CloseWanted()) and true or false)
    RadarUpdate()
end

head:SetScript("OnClick", function()
    DB().radarFolded = not Folded() or nil
    RadarUpdate()
end)

-- Opacity & fade for the Nearby window: Daylight UI's fade (out of combat, in combat, until
-- mouseover), and faded while you fly, when the ranges below you mean nothing.
local function Flying()
    local fly = type(IsFlying) == "function" and PlainBool(IsFlying())
    local taxi = type(UnitOnTaxi) == "function" and PlainBool(UnitOnTaxi("player"))
    return fly == true or taxi == true
end
local function FlyCap()
    if not (Get("radarFly") and Flying()) then return nil end
    local f = Get("nearbyFade")
    return type(f) == "table" and tonumber(f.alpha) or .25
end
local okFade, faded = pcall(me.RegisterFade, { key = "nearby", frames = function() return { radar } end,
    scope = ADDON, path = "nearbyFade", page = ADDON .. ".main", float = false,
    cap = function() return FlyCap() end })
local daylightFade = okFade and faded == true
-- Without Daylight UI's fade (an older version), at least the flying fade.
FadeRadarSelf = function()
    if daylightFade then return end
    local f = Get("nearbyFade")
    local opacity = type(f) == "table" and tonumber(f.opacity) or 1
    radar:SetAlpha(math.min(opacity, FlyCap() or opacity))
end

local okMover, moved = pcall(me.RegisterMover, radar, "nearby", "Pull Range: Nearby", RADAR_SPOT,
    { page = ADDON .. ".main", setting = "radar" })
if not okMover or moved == false then Say("couldn't give the Nearby window a handle in /dui unlock.") end
local okWarn, warned = pcall(me.RegisterMover, warn, "warning", "Pull Range: Warning", WARN_SPOT,
    { page = ADDON .. ".main", setting = "callout" })
if not okWarn or warned == false then Say("couldn't give the warning a handle in /dui unlock.") end
me.On("UnlockChanged", function() RadarUpdate() end)
-- A part of Daylight UI's test mode (the settings page's Test frame switch, /dui test).
pcall(me.RegisterTestPart, "pull", "Pull Range")
pcall(me.On, "TestModeChanged", function() RadarUpdate() end)

-- ---------------------------------------------------------------------------------------------
-- Tooltips
-- ---------------------------------------------------------------------------------------------

me.AddTooltipLines("unit", function(lines, data)
    if not Get("tooltip") then return end
    local unit = data and data.unit
    if type(unit) ~= "string" then return end
    local state, radius, minD, maxD, est, text, aggressive = Read(unit)
    if not state then return end
    if state == "BUSY" then
        lines.Row("Aggro radius", "Busy fighting someone else", API.Colors().OFF)
    elseif aggressive then
        lines.Row("Aggro radius", ("%d yd"):format(floor(radius + 0.5)))
    else
        lines.Row("Aggro radius", "Neutral: won't attack first", API.Colors().OFF)
    end
    if type(text) == "string" then
        local r, g, b = StateColor(state, radius, minD, maxD, est)
        lines.Row("You're", text, { r, g, b })
    end
end)

-- ---------------------------------------------------------------------------------------------
-- The live preview at the top of the settings page. Chips at its top right switch between the
-- pieces, so each can be designed without moving the settings window off the real one:
--   * Nameplates: three sample plates (safe, close, inside) with the marker as the settings draw it;
--   * Arrow: you, and the arrow (or glow) toward the mob you'd pull;
--   * Nearby: the Nearby window with sample rows;
--   * Warning: the warning in big letters and the screen's edge glow.
-- It redraws as a setting changes. Clicking a piece jumps to its settings.
-- ---------------------------------------------------------------------------------------------
local SAMPLES = {
    { name = "Defias Overseer", state = "SAFE", short = "32-35", radius = 20, minD = 32, maxD = 35 },
    { name = "Riverpaw Gnoll", state = "CAUTION", short = "22-25", radius = 20, minD = 22, maxD = 25 },
    { name = "Murloc Tidehunter", state = "DANGER", short = "12-15", radius = 20, minD = 12, maxD = 15 },
}
local function BuildSample(strip)
    local frame = CreateFrame("Frame", nil, strip)
    local sampleRows = {}
    for i, def in ipairs(SAMPLES) do
        local bar = API.Bar and API.Bar(frame) or CreateFrame("StatusBar", nil, frame)
        bar:SetSize(150, 12)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        if not API.Bar then bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") end
        bar:SetStatusBarColor(.78, .22, .18)
        local back = bar:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(bar)
        back:SetColorTexture(0, 0, 0, .5)
        local name = API.Text(bar, "small", "CENTER")
        name:SetPoint("BOTTOM", bar, "TOP", 0, 2)
        name:SetText(def.name)
        -- A marker built as on a real plate (Mark), held by the sample bar.
        local m = bar:CreateTexture(nil, "OVERLAY", nil, 4)
        m.holder = bar
        m.mask = bar:CreateMaskTexture()
        m.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m.mask:SetAllPoints(m)
        m.masked = false
        m.glow = bar:CreateTexture(nil, "OVERLAY", nil, 3)
        m.glow:SetTexture(DUI_MEDIA .. "glow.png")
        m.glow:SetBlendMode("ADD")
        m.glow:SetPoint("CENTER", m, "CENTER")
        m.swords = bar:CreateTexture(nil, "OVERLAY", nil, 7)
        m.swords:SetTexture(DUI_MEDIA .. "status-combat.png")
        m.swords:SetPoint("CENTER", m, "CENTER")
        m.swords:Hide()
        m.text = bar:CreateFontString(nil, "OVERLAY")
        TextFont(m.text)
        sampleRows[i] = { bar = bar, m = m, def = def }
    end
    -- You, and the arrow toward the mob you're about to pull.
    local you = frame:CreateTexture(nil, "BACKGROUND")
    you:SetTexture(CIRCLE)
    you:SetSize(46, 46)
    you:SetVertexColor(1, 1, 1, .12)
    local youText = API.Text(frame, "small", "CENTER")
    youText:SetPoint("CENTER", you, "CENTER")
    youText:SetText("You")
    youText:SetAlpha(.6)
    local arrow = frame:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\pointer.png")
    local glow = frame:CreateTexture(nil, "ARTWORK")
    glow:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\pointer-glow.png")
    glow:SetBlendMode("ADD")

    -- The Nearby window, drawn: its skin, title and a row per sample.
    local near = CreateFrame("Frame", nil, frame)
    near:SetSize(RADAR_W, PAD * 2 + HEAD_H + 3 * ROW_H)
    pcall(API.Skin, near, { window = true })
    local nearTitle = API.Text(near, "small", "LEFT")
    nearTitle:SetPoint("TOPLEFT", PAD, -PAD)
    nearTitle:SetText("Nearby")
    local NEAR_ROWS = { { "58", 2, "+12 yd" }, { "59|cffffd100+|r", 3, "+2 yd" }, { "60", 1, "PULL" } }   -- level, sample, gap
    local nearRows = {}
    for i, def in ipairs(NEAR_ROWS) do
        local r = CreateFrame("Frame", nil, near)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", near, "TOPLEFT", PAD, -(PAD + HEAD_H + (i - 1) * ROW_H))
        r:SetPoint("RIGHT", near, "RIGHT", -PAD, 0)
        r.dot = r:CreateTexture(nil, "ARTWORK")
        r.dot:SetSize(10, 10)
        r.dot:SetPoint("LEFT", 2, 0)
        r.mask = r:CreateMaskTexture()
        r.mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        r.mask:SetAllPoints(r.dot)
        r.dot:AddMaskTexture(r.mask)
        r.dot:SetAlpha(ORB_ALPHA)
        r.gap = API.Text(r, "small", "RIGHT")
        r.gap:SetPoint("RIGHT", 0, 0)
        r.gap:SetWidth(56)
        r.level = API.Text(r, "small", "LEFT")
        r.level:SetPoint("LEFT", r.dot, "RIGHT", 6, 0)
        r.level:SetWidth(30)
        r.level:SetText(def[1])
        r.name = API.Text(r, "small", "LEFT")
        r.name:SetPoint("LEFT", r.level, "RIGHT", 2, 0)
        r.name:SetText(SAMPLES[def[2]].name)
        r.def = def
        nearRows[i] = r
    end
    -- The warning and the edge glow, on a dark stand-in for the screen.
    local screenBox = CreateFrame("Frame", nil, frame)
    local screenBack = screenBox:CreateTexture(nil, "BACKGROUND")
    screenBack:SetAllPoints()
    screenBack:SetColorTexture(0, 0, 0, .35)
    local screenEdge = screenBox:CreateTexture(nil, "ARTWORK")
    screenEdge:SetAllPoints()
    screenEdge:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\media\\edge.png")
    screenEdge:SetBlendMode("ADD")
    local callout = CreateFrame("Frame", nil, screenBox)
    callout:SetSize(260, 52)
    callout:SetPoint("CENTER")
    local callBig = API.Text(callout, "title", "CENTER")
    callBig:SetPoint("TOP", 0, 0)
    local callName = API.Text(callout, "body", "LEFT")
    callName:SetPoint("TOP", callBig, "BOTTOM", 14, -4)
    local callLevel = API.Text(callout, "body", "RIGHT")
    callLevel:SetPoint("RIGHT", callName, "LEFT", -6, 0)
    local callOff = API.Text(screenBox, "small", "CENTER")
    callOff:SetPoint("CENTER")

    local view = "plates"
    local VIEWS = { { "warning", "Warning" }, { "nearby", "Nearby" }, { "arrow", "Arrow" }, { "plates", "Nameplates" } }
    local sample = { frame = frame, viewsExclusive = true }
    -- The chips run right to left: drawn last first, so they read Nameplates, Arrow, Nearby, Warning.
    function sample.Views()
        local out = {}
        for _, v in ipairs(VIEWS) do out[#out + 1] = { key = v[1], label = v[2], on = view == v[1] } end
        return out
    end
    function sample.SetView(key, on)
        for _, v in ipairs(VIEWS) do if on and v[1] == key then view = key end end
    end
    function sample.View() return view end
    function sample.Parts()
        if view == "nearby" then
            return { { region = near, label = "Nearby window", keys = { "radar", "radarCount", "radarSort", "radarHideEmpty", "radarFly", "nearbyFade.mode" } } }
        elseif view == "warning" then
            return { { region = callout, label = "Warning", keys = { "callout", "screenEdge", "edgeStrength", "edgeWhere", "procFlare", "sound", "soundKind", "combatWarn" } } }
        elseif view == "arrow" then
            return { { region = you, label = "Arrow", keys = { "pointer", "pointerLook", "pointerGap", "pointerSize" } } }
        end
        local parts = {}
        for _, r in ipairs(sampleRows) do
            parts[#parts + 1] = { region = r.bar, label = "Marker", keys = { "plates", "plateStyle", "plateSize", "plateGap", "plateSide", "plateText", "hideSafe", "growClose", "pulse", "palette" } }
        end
        return parts
    end

    local function DrawNearby(w)
        local C = API.Colors()
        local shown = math.min(#nearRows, tonumber(Get("radarCount")) or 3)
        for i, r in ipairs(nearRows) do
            local d = SAMPLES[r.def[2]]
            local cr, cg, cb = StateColor(d.state, d.radius, d.minD, d.maxD)
            r.dot:SetColorTexture(cr, cg, cb, 1)
            r.name:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
            r.gap:SetText(r.def[3])
            r.gap:SetTextColor(cr, cg, cb)
            r:SetShown(i <= shown)
        end
        local nh = PAD * 2 + HEAD_H + shown * ROW_H
        near:SetSize(RADAR_W, nh)
        near:ClearAllPoints()
        near:SetPoint("TOP", frame, "TOP", 0, -10)
        near:SetShown(Get("radar") ~= false)
        frame:SetSize(w, nh + 20)
        return nh + 20
    end
    local function DrawWarning(w)
        local h = 150
        screenBox:SetSize(math.min(w - 20, 460), h - 10)
        screenBox:ClearAllPoints()
        screenBox:SetPoint("TOP", frame, "TOP", 0, -5)
        local r, g, b = StateColor("DANGER")
        screenEdge:SetVertexColor(r, g, b)
        screenEdge:SetAlpha((tonumber(Get("edgeStrength")) or 60) / 100)
        screenEdge:SetShown(Get("screenEdge") and true or false)
        callout:SetShown(Get("callout") and true or false)
        callBig:SetText("PULL")
        callBig:SetTextColor(r, g, b)
        callLevel:SetText("|cffffd10059+|r")
        callName:SetText(SAMPLES[3].name)
        local C = API.Colors()
        callName:SetTextColor(C.TEXT[1], C.TEXT[2], C.TEXT[3])
        callOff:SetShown(not Get("callout") and not Get("screenEdge"))
        callOff:SetText("The warning and the edge glow are both off.")
        frame:SetSize(w, h)
        return h
    end

    function sample.Refresh(width)
        local w = (type(width) == "number" and width > 0) and width or 520
        local onPlates, arrowView = view == "plates", view == "arrow"
        near:SetShown(view == "nearby")
        screenBox:SetShown(view == "warning")
        if view == "nearby" then
            for _, r in ipairs(sampleRows) do r.bar:Hide() end
            you:Hide(); youText:Hide(); arrow:Hide(); glow:Hide()
            return DrawNearby(w)
        elseif view == "warning" then
            for _, r in ipairs(sampleRows) do r.bar:Hide() end
            you:Hide(); youText:Hide(); arrow:Hide(); glow:Hide()
            return DrawWarning(w)
        end
        local h = 150
        frame:SetSize(w, h)
        -- Nameplates: the three in the middle. Arrow: you, and the plate it points at.
        local left = onPlates and (w / 2 - 75) or math.max(90, w / 2 - 230)
        you:SetShown(arrowView); youText:SetShown(arrowView)
        for i, r in ipairs(sampleRows) do
            local d = r.def
            r.bar:SetShown(onPlates or i == 3)
            r.bar:ClearAllPoints()
            r.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -18 - (i - 1) * 44)
            local m = r.m
            m.state, m.grow, m.short = nil, nil, nil
            Layout(r.bar, m)
            local hidden = not Get("plates") or (Get("hideSafe") and d.state == "SAFE")
            if hidden then
                m:Hide(); m.glow:Hide(); m.text:Hide()
            else
                Paint(r.bar, m, d.state, d.short, false, StateColor(d.state, d.radius, d.minD, d.maxD))
            end
        end
        you:ClearAllPoints()
        you:SetPoint("CENTER", frame, "TOPLEFT", left + 360, -h / 2)
        arrow:Hide(); glow:Hide()
        if arrowView and Get("pointer") then
            local ax, ay = left + 360, -h / 2
            local tx, ty = left + 75, -18 - 2 * 44 - 6
            local a = atan2(ty - ay, tx - ax)
            local look, size = Look(), (tonumber(Get("pointerSize")) or DEFAULTS.pointerSize) * .8
            local ring = 34   -- a small stand-in for the ring around you
            local function at(tex, radius, tw, hh)
                tex:SetSize(tw, hh)
                tex:ClearAllPoints()
                tex:SetPoint("CENTER", frame, "TOPLEFT", ax + math.cos(a) * radius, ay + math.sin(a) * radius)
                pcall(tex.SetRotation, tex, a - math.pi / 2)
                tex:SetVertexColor(StateColor("DANGER"))
                tex:Show()
            end
            if look ~= "glow" then at(arrow, ring + (tonumber(Get("pointerGap")) or DEFAULTS.pointerGap) * .5, size, size) end
            if look ~= "arrow" then at(glow, ring, size * 4, size * 2) end
        end
        return h
    end
    return sample
end

-- ---------------------------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------------------------

local function platesOff(get) return not get("plates") end
local function radarOff(get) return not get("radar") end
local function isBar(get) return get("plateStyle") == "bar" end
local function fadeNever(get) return get("nearbyFade.mode") == "never" end

local function Refresh()
    for frame, m in pairs(marks) do Layout(frame, m) end
    for frame in pairs(previews) do PaintPreview(frame) end
    ApplyOrbsChoice()
    Drive()
    UpdateAll()
    DriveRadar()
end

DUI:RegisterModule(ADDON, {
    plugin = ADDON,
    label = "Pull Range",
    defaults = DEFAULTS,
    OnEnable = function()
        ApplyOrbsChoice()
        Drive()
        DriveRadar()
    end,
    OnSettingChanged = function() Refresh() end,
    options = { pages = {
        { id = "main", label = "Pull Range", sample = BuildSample,
          -- The page header's Test frame switch: the Nearby window, the warning and the arrow on
          -- screen with samples.
          preview = { "plugin." .. ADDON .. ".pull" },
          desc = "How close you can get to a mob before it attacks.",
          groups = {
            { label = "Nameplates", switch = "plates", items = {
                { type = "text", label = "Daylight UI's Nameplates module is off, so there are no plates to mark. Turn it on under Nameplates; the Nearby window and tooltips work either way.",
                  hidden = function() return API.IsModuleEnabled("Nameplates") end },
                { type = "toggle", key = "plates", label = "Danger marker on nameplates",
                  desc = "Green when you're safely out of a mob's aggro range, yellow when you're close, red inside it." },
                { type = "dropdown", key = "plateStyle", label = "Marker",
                  values = { orb = "Orb", dot = "Flat dot", bar = "Line under the plate" }, order = { "orb", "dot", "bar" },
                  disabled = platesOff },
                { type = "dropdown", key = "plateSide", label = "Position",
                  values = { left = "Left", right = "Right", top = "Above" }, order = { "left", "right", "top" },
                  hidden = isBar, disabled = platesOff },
                { type = "slider", key = "plateSize", label = "Size", min = 6, max = 28, step = 1, unit = "px",
                  hidden = isBar, disabled = platesOff },
                { type = "slider", key = "plateGap", label = "Gap from the bar", min = 0, max = 40, step = 1, unit = "px",
                  hidden = isBar, disabled = platesOff },
                { type = "dropdown", key = "palette", label = "Colors",
                  values = { daylight = "Daylight UI's", bright = "Bright", colorblind = "Colorblind (blue / gold / magenta)" },
                  order = { "daylight", "bright", "colorblind" }, disabled = platesOff },
                { type = "toggle", key = "plateText", label = "Show the distance",
                  desc = "The range in yards beside the marker (\"25-28\").", disabled = platesOff },
                { type = "toggle", key = "combatIcon", label = "Swords on mobs in a fight",
                  desc = "Red when it's fighting you or your group, grey when it's someone else's.",
                  hidden = isBar, disabled = platesOff },
                { type = "toggle", key = "hideSafe", label = "Only when close",
                  desc = "No marker while you're safely out of range.", disabled = platesOff },
                { type = "toggle", key = "hideNeutral", label = "Skip neutral mobs",
                  desc = "Yellow-named mobs never attack first.", disabled = platesOff },
                { type = "toggle", key = "pulse", label = "Pulse inside aggro range", disabled = platesOff },
                { type = "toggle", key = "replaceOrbs", label = "Hide AggroRange's own orbs",
                  desc = "So each plate gets one marker. Switching this off gives them back.",
                  hidden = function() return type(AggroRangeDB) ~= "table" end, disabled = platesOff },
            } },
            { label = "Nearby window", switch = "radar", items = {
                { type = "toggle", key = "radar", label = "Show the Nearby window",
                  desc = "The mobs around you with the yards you have to spare: for creeping past packs. /dui pull shows or hides it, /dui pull fold folds it; move it with /dui unlock." },
                { type = "slider", key = "radarCount", label = "Mobs listed", min = 3, max = 10, step = 1, disabled = radarOff },
                { type = "dropdown", key = "radarSort", label = "Order",
                  values = { near = "Nearest", pull = "Closest to pulling" }, order = { "near", "pull" },
                  desc = "Nearest: every mob by distance. Closest to pulling: the fewest yards to spare first (a high-level mob can pull from further away), then the ones in the fight.",
                  disabled = radarOff },
                { type = "toggle", key = "radarHideEmpty", label = "Hide when nothing's close", disabled = radarOff },
                { type = "toggle", key = "radarFly", label = "Fade while flying",
                  desc = "On a flying mount or a flight path the window fades to its faded opacity: the ranges below you mean nothing up there.",
                  disabled = radarOff },
                { type = "dropdown", key = "nearbyFade.mode", label = "Visible",
                  values = { never = "Always", ooc = "Fade out of combat", combat = "Fade in combat", always = "Fade until mouseover" },
                  order = { "never", "ooc", "combat", "always" },
                  desc = "Daylight UI's fade, as on its own frames.", disabled = radarOff },
                { type = "slider", key = "nearbyFade.alpha", label = "Faded opacity", min = 0, max = .9, step = .05, unit = "%",
                  hidden = function(get) return get("nearbyFade.mode") == "never" and not get("radarFly") end, disabled = radarOff },
                { type = "slider", key = "nearbyFade.delay", label = "Delay", min = 0, max = 30, step = .5,
                  desc = "Seconds before it fades.", hidden = fadeNever, disabled = radarOff },
                { type = "toggle", key = "nearbyFade.mouseover", label = "Show on mouseover", hidden = fadeNever, disabled = radarOff },
            } },
            { label = "Warnings", items = {
                { type = "text", label = "When you're about to pull a mob that isn't fighting yet: a new pack, or an add in a fight." },
                { type = "toggle", key = "callout", label = "Warning on screen",
                  desc = "PULL, edge or the yards you have left, with the mob's name, near the top of the screen. Move it with /dui unlock." },
                { type = "toggle", key = "screenEdge", label = "Glow at the screen's edges",
                  desc = "Yellow as you near a mob's aggro radius, red and breathing once you're inside." },
                { type = "slider", key = "edgeStrength", label = "Glow strength", min = 20, max = 100, step = 5, unit = "%",
                  hidden = function(get) return not get("screenEdge") end },
                { type = "toggle", key = "sound", label = "Sound",
                  desc = "Once, when you step inside a mob's aggro radius." },
                { type = "dropdown", key = "soundKind", label = "Which sound",
                  values = { warning = "Raid warning", ping = "Map ping" }, order = { "warning", "ping" },
                  hidden = function(get) return not get("sound") end },
                { type = "dropdown", key = "edgeWhere", label = "Glow and sound where",
                  values = { any = "Anywhere", instance = "Dungeons and raids only" }, order = { "any", "instance" },
                  get = function() return Get("edgeWhere") end,
                  set = function(v) pcall(me.SetSetting, ADDON, "soundWhere", v); pcall(me.SetSetting, ADDON, "edgeWhere", v) end,
                  default = function() return "any" end,
                  hidden = function(get) return not get("screenEdge") and not get("sound") end },
                { type = "toggle", key = "growClose", label = "Bigger marker when close",
                  desc = "The nameplate marker grows in yellow, more in red.",
                  hidden = function(get) return not get("plates") or get("plateStyle") == "bar" end },
                { type = "toggle", key = "pointer", label = "Point toward the mob",
                  desc = "Around your character, toward the mob you're about to pull: on Healer Auras' ring when it's on, else around Daylight UI's proc alerts. It shows while the mob's nameplate is on screen." },
                { type = "dropdown", key = "pointerLook", label = "Look",
                  values = { both = "Arrow and glow", arrow = "Arrow", glow = "Glow on the ring" }, order = { "both", "arrow", "glow" },
                  hidden = function(get) return not get("pointer") end },
                { type = "slider", key = "pointerGap", label = "Arrow distance", min = -60, max = 120, step = 2, unit = "px",
                  desc = "How far past Healer Auras' ring (or the circle around you) the arrow sits. The glow stays on the ring.",
                  hidden = function(get) return not get("pointer") or get("pointerLook") == "glow" end },
                { type = "slider", key = "pointerSize", label = "Size", min = 16, max = 48, step = 1, unit = "px",
                  hidden = function(get) return not get("pointer") end },
                { type = "toggle", key = "procFlare", label = "Proc Alert flare when inside",
                  desc = "Daylight UI's Proc Alert flare around your character. Needs Proc Alerts on." },
                { type = "dropdown", key = "combatWarn", label = "In a fight",
                  values = { red = "Red only: inside an add's radius", all = "Yellow and red", off = "Off" }, order = { "red", "all", "off" },
                  desc = "Red only keeps them quiet while you move about mid-pull, and loud when you step into another pack." },
            } },
            { label = "General", items = {
                { type = "slider", key = "cautionBuffer", label = "Yellow margin", min = 2, max = 10, step = 1, unit = "yd",
                  desc = "Yellow starts this far outside a mob's aggro radius." },
                { type = "toggle", key = "mountedBuffer", label = "Earlier warning when mounted",
                  desc = "5 yards more while you ride, since you close the gap faster." },
                { type = "toggle", key = "inCombat", label = "In combat",
                  desc = "Keep showing while you fight: a mob on you or your group red, someone else's grey." },
                { type = "toggle", key = "inRested", label = "In cities and inns" },
                { type = "toggle", key = "tooltip", label = "Aggro line on mob tooltips",
                  desc = "Its aggro radius and how far away you are." },
            } },
          } },
    } },
})

-- /dui pull [on|off|fold|options]: the Nearby window from chat or a macro.
local function SetOption(key, value)
    pcall(me.SetSetting, ADDON, key, value)
    Refresh()
end
-- /dui pull debug: what the game answers about the target's range, for bug reports.
local function Describe(v)
    if Secret(v) then return "secret" end
    return tostring(v)
end
local function DebugRange(unit)
    if not UnitExists(unit) then Say("debug: target a mob first.") return end
    local ok, mn, mx = pcall(LRC.GetRange, LRC, unit)
    local fight = PlainBool(_G.InCombatLockdown and _G.InCombatLockdown())
    Say(("debug: LibRangeCheck %s, %s | in combat %s | dungeon or raid %s | class %s"):format(
        ok and Describe(mn) or "error", ok and Describe(mx) or Describe(mn),
        tostring(fight), tostring(InDungeonOrRaid()), tostring(PLAYER_CLASS)))
    local parts = {}
    for _, id in ipairs(PROBES[PLAYER_CLASS] or {}) do
        local name = (type(GetSpellInfo) == "function" and GetSpellInfo(id)) or tostring(id)
        parts[#parts + 1] = ("%s %s"):format(tostring(name),
            SpellKnown(id) and (SpellRangeAnswer(id, unit) or "no answer") or "not known")
    end
    Say("debug: spells: " .. (#parts > 0 and table.concat(parts, ", ") or "none for this class"))
    local minD, _, _, text = Range(unit)
    Say("debug: shown as " .. (minD and tostring(text) or "unknown (no distance)"))
    -- The arrow: what it needs, step by step (the mob's state, the gates, its plate, your spot).
    local state, _, _, _, _, _, aggressive, _, fighting = Read(unit)
    Say(("debug: target %s | aggressive %s | fighting %s | allowed now %s | paused %s"):format(
        tostring(state), tostring(aggressive), tostring(fighting), tostring(CloseAllowed(state)), tostring(Paused())))
    local px, py, why, tried = PlateCenter(unit)
    local anchor, r = CharacterSpot()
    local ax, ay = Center(anchor)
    local okN, name = pcall(function() return anchor:GetName() end)
    local e = Closest(Gather())
    Say(("debug: arrow %s (%s) | plate at %s (%s frames tried) | around %s r %s at %s | closest %s %s"):format(
        tostring(Get("pointer")), Look(), px and ("%d,%d"):format(px, py) or tostring(why), tostring(tried or 0), okN and tostring(name) or "?", tostring(r),
        ax and ("%d,%d"):format(ax, ay) or "none", e and tostring(e.unit) or "none", e and tostring(e.state) or ""))
end
local okCmd, cmd = pcall(me.RegisterCommand, "pull", function(rest)
    local word = (type(rest) == "string" and rest or ""):lower():match("^%s*(%S*)")
    if word == "" or word == "toggle" then
        SetOption("radar", not Get("radar"))
    elseif word == "on" or word == "off" then
        SetOption("radar", word == "on")
    elseif word == "fold" then
        DB().radarFolded = not Folded() or nil
        RadarUpdate()
    elseif word == "options" or word == "config" then
        pcall(API.OpenOptions, ADDON .. ".main")
    elseif word == "debug" then
        DebugRange("target")
    else
        Say("/dui pull: show or hide the Nearby window. Also: on, off, fold, options, debug (the target's range readings).")
    end
end, "Pull Range: show or hide the Nearby window (on, off, fold, options)")
if not okCmd or cmd == false then Say("/dui pull is taken by another plugin; use the settings instead.") end
