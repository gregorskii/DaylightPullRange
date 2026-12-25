-- Offline stand-ins for the WoW client, Daylight UI's API and LibRangeCheck, enough to load
-- Core.lua and drive it. Tests set the knobs on Env (distances, levels, who's fighting).
Env = {
    dist = 30,          -- base distance to every nameplate unit
    offs = {},          -- unit -> yards added to dist
    levels = {},        -- unit -> level (player 30, mobs 30 by default)
    elite = {},         -- unit -> true
    plates = 3,         -- nameplate1..N exist
    fighting = false,   -- mobs in combat
    onUs = false,       -- ...with us
    preview = false,    -- /dui unlock
    settings = {},      -- the plugin's settings (nil = default)
    handlers = {},      -- Daylight UI events the plugin listens to
    texts = {},         -- every API.Text made
    holders = {},       -- frame -> API.Attach holder
    secret = false,     -- fight-time secret values from the unit calls below
}

-- A secret value: any boolean test or math on it is an error, as in the game.
local SECRET = setmetatable({}, {
    __index = function() error("touched a secret value") end,
    __eq = function() error("compared a secret value") end,
    __lt = function() error("compared a secret value") end,
    __le = function() error("compared a secret value") end,
    __add = function() error("math on a secret value") end,
    __sub = function() error("math on a secret value") end,
})
Env.SECRET = SECRET
issecretvalue = function(v) return v == nil and false or rawequal(v, SECRET) end
local function maybeSecret(v) if Env.secret then return SECRET end return v end

date = os.date
local function region()
    local r = {}
    return setmetatable(r, { __index = function(_, k)
        return function(self, ...)
            if k == "IsShown" then return self._shown end
            if k == "Show" then self._shown = true end
            if k == "Hide" then self._shown = false end
            if k == "SetShown" then self._shown = (...) and true or false end
            if k == "SetPoint" then self._point = { ... } end
            if k == "SetSize" then rawset(self, "_size", (...)) end
            if k == "SetTexture" then rawset(self, "_file", (...)) end
            if k == "SetAlpha" then rawset(self, "_alpha", (...)) end
            if k == "GetWidth" then return rawget(self, "_w") or 0 end
        end
    end })
end

local function fontString()
    local t = region()
    t.SetText = function(self, v) self._text = v end
    t.SetTextColor = function(self, r, g, b) self._rgb = { r, g, b } end
    Env.lastText = t
    return t
end

local function frame()
    local f = region()
    f.CreateTexture = function(self)
        local t = region()
        rawset(self, "_textures", rawget(self, "_textures") or {})
        self._textures[#self._textures + 1] = t
        return t
    end
    f.CreateMaskTexture = function() return region() end
    f.CreateFontString = fontString
    f.SetScript = function(self, k, fn) self[k] = fn end
    f.SetHeight = function(self, h) self._h = h end
    f.GetHeight = function(self) return self._h or 10 end
    return f
end
Env.frame = frame

CreateFrame = function(kind, name, parent)
    local f = frame()
    rawset(f, "_up", parent)
    Env.frames = Env.frames or {}
    Env.frames[#Env.frames + 1] = f
    if kind == "Button" then Env.button = f end
    if name then _G[name] = f end
    return f
end

DaylightUI = {
    API = {
        major = 1, minor = 32,
        GetSetting = function(_, k) return Env.settings[k] end,
        IsModuleEnabled = function() return true end,
        Skin = function() end,
        Accent = function() return 1, 0.8, 0.3 end,
        Font = function() return "font.ttf" end,
        OpenOptions = function(page) Env.opened = page end,
        Text = function(parent) local t = parent:CreateFontString(); t._parent = parent; Env.texts[#Env.texts + 1] = t; return t end,
        Colors = function()
            return { GOOD = { 0, 1, 0 }, WARN = { 1, 1, 0 }, BAD = { 1, 0, 0 }, OFF = { 0.5, 0.5, 0.5 },
                LABEL = { 0.8, 0.7, 0.5 }, TEXT = { 0.9, 0.9, 0.9 } }
        end,
        Attach = function(f) Env.holders[f] = Env.holders[f] or frame(); return Env.holders[f] end,
        GetPart = function(f, key) local parts = rawget(f, "_parts"); return parts and parts[key] or nil end,
        For = function()
            return {
                On = function(ev, fn) Env.handlers[ev] = fn end,
                AddTooltipLines = function(_, fn) Env.tooltip = fn end,
                RegisterMover = function(_, key, _, _, opts)
                    Env.movers = Env.movers or {}
                    Env.movers[key] = { key = key, opts = opts }
                    return true
                end,
                IsPreviewing = function() return Env.preview end,
                AddProcAlert = function(key, spec) Env.procSpec = spec; return true end,
                ShowProcAlert = function(key) Env.procUp = key; return true end,
                HideProcAlert = function(key) Env.procUp = nil; return true end,
                RegisterCommand = function(word, fn) Env.commands = Env.commands or {}; Env.commands[word] = fn; return true end,
                SetSetting = function(_, k, v) Env.settings[k] = v; return true end,
            }
        end,
    },
    RegisterPlugin = function(_, name, spec) Env.plugin = { name = name, spec = spec }; return {} end,
    RegisterModule = function(_, _, spec) Env.module = spec; return spec end,
}

Env.rangeCalls = 0
local lrc = { GetRange = function(_, u)
    Env.rangeCalls = Env.rangeCalls + 1
    if Env.rangeBlocked then return 30, nil end   -- every check "out of range": LRC's longest
    local d = Env.dist + (Env.offs[u] or 0)
    return d - 2, d + 1
end }
-- The player's own spells, asked when a reading is open-ended: a plain answer unless the game
-- has stopped answering (Env.rangeBlocked: nil, or Env.SECRET with Env.rangeSecret).
UnitClass = function() return "Priest", "PRIEST" end
IsPlayerSpell = function() return true end
C_Spell = { IsSpellInRange = function()
    if Env.rangeBlocked then if Env.rangeSecret then return Env.SECRET end return nil end
    return false
end }
LibStub = function() return lrc end

GetSpellInfo = function() return "Mind Soothe" end
UnitDebuff = function() return nil end
UnitLevel = function(u) return maybeSecret(Env.levels[u] or 30) end
UnitExists = function(u)
    local i = u:match("^nameplate(%d+)$")
    if i then return tonumber(i) <= Env.plates end
    return not u:match("target$")
end
UnitClassification = function(u) return Env.elite[u] and "elite" or "normal" end
GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
UnitName = function(u) if Env.secretNames then return Env.SECRET end return "Mob " .. u end
UnitIsDeadOrGhost = function() return false end
UnitIsPlayer = function() return false end
UnitPlayerControlled = function() return false end
UnitCanAttack = function() return true end
Env.fightingUnits = {}
UnitAffectingCombat = function(u)
    if u == "player" then return maybeSecret(Env.playerFighting == true) end
    return maybeSecret(Env.fighting or Env.fightingUnits[u] == true)
end
UnitReaction = function() return maybeSecret(2) end
UnitThreatSituation = function() return maybeSecret(Env.onUs and 3 or nil) end
UnitIsUnit = function() return maybeSecret(false) end
UnitInParty = function() return false end
UnitInRaid = function() return nil end
IsResting = function() return false end
IsInInstance = function() if Env.instance then return true, Env.instance end return false, "none" end
IsMounted = function() return false end
IsStealthed = function() return false end
STANDARD_TEXT_FONT = "font.ttf"
Env.now = 0
GetTime = function() return Env.now end
Env.sounds = {}
PlaySound = function(id) Env.sounds[#Env.sounds + 1] = id end
