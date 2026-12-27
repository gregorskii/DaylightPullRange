-- luacheck: the add-on and its tests. WoW addons run Lua 5.1.
std = "lua51"
max_line_length = false
unused_args = false
self = false

exclude_files = { "Libs/", "dist/" }
files["tests/"] = { std = "+lua51c", globals = { "*" }, ignore = { "1", "2", "4" } }

-- What the add-on defines.
globals = { "DaylightPullRangeDB", "AggroRangeDB" }

-- What it reads: the WoW client and Daylight UI.
read_globals = { "C_NamePlate", "IsFlying", "UnitOnTaxi",
	"DaylightUI", "LibStub",
	"CreateFrame", "IsInInstance", "GetTime", "PlaySound", "issecretvalue", "GetQuestDifficultyColor", "GetSpellInfo", "IsMounted", "IsResting", "IsStealthed", "STANDARD_TEXT_FONT", "UIParent", "UnitAffectingCombat", "UnitCanAttack", "UnitClassification", "UnitDebuff", "UnitExists", "UnitInParty", "UnitInRaid", "UnitIsDeadOrGhost", "UnitIsPlayer", "UnitIsUnit", "UnitLevel", "UnitName", "UnitPlayerControlled", "UnitReaction", "UnitThreatSituation",
}
