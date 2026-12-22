-- Compteur du jeu : huit joueurs, leurs sorts, un ennemi, une mort. En combat, les valeurs deviennent secrètes.
local J = { { "Elyan", "MAGE", 412800, 688, true }, { "Brakk Dur", "WARRIOR", 388100, 646 }, { "Sylwen", "HUNTER", 301400, 502 }, { "Orrin Pâle", "WARLOCK", 288900, 481 }, { "Tessia", "ROGUE", 251000, 418 }, { "Marn Haut", "SHAMAN", 120400, 200 }, { "Père Alio", "PRIEST", 41000, 68 }, { "Garde Kol", "PALADIN", 30900, 51 } }
local PART = { DamageDone = 1, Dps = 1, HealingDone = .3, Hps = .3, Absorbs = .08, DamageTaken = .5, AvoidableDamageTaken = .06, EnemyDamageTaken = 1 }
SORTS_TEST = { { 116, .46 }, { 30455, .22 }, { 44614, .14 }, { 190356, .11 }, { 133, .07 } }
RAPPELS = {}
local function s(v) return secret(v) end
local function sources(t)
  local l = {}
  if t == "Deaths" then return { { name = s("Tessia"), sourceGUID = s("Player-Tessia"), classFilename = "ROGUE", isLocalPlayer = false, totalAmount = s(1), amountPerSecond = s(0), deathRecapID = 7, deathTimeSeconds = s(143) } }, 1, 1 end
  if t == "EnemyDamageTaken" then return { { name = s("Ragnaros"), sourceCreatureID = 11502, isLocalPlayer = false, totalAmount = s(1500000), amountPerSecond = s(2500) }, { name = s("Fils des flammes"), sourceCreatureID = 12143, isLocalPlayer = false, totalAmount = s(334500), amountPerSecond = s(550) } }, 1500000, 1834500 end
  local tout, haut = 0, 0
  for i, j in ipairs(J) do
    local v = (t == "Interrupts" or t == "Dispels") and math.max(0, 6 - i) or math.floor(j[3] * (PART[t] or 1))
    tout, haut = tout + v, math.max(haut, v)
    l[i] = { name = s(j[1]), sourceGUID = s(i == 1 and "Player-player" or "Player-" .. j[1]), classFilename = j[2], isLocalPlayer = j[5] or false, totalAmount = s(v), amountPerSecond = s(j[4] * (PART[t] or 1) + 1 / 3), deathRecapID = 0 }
  end
  return l, haut, tout
end
local function ses(t) local l, haut, tout = sources(t) return { combatSources = VIDE_COMPTEUR and {} or l, maxAmount = s(haut), totalAmount = s(tout), durationSeconds = s(600) } end
local function detail(t, guid, creature)
  if issecretvalue(guid) or issecretvalue(creature) then error("argument secret refusé") end
  RAPPELS[#RAPPELS + 1] = t .. " " .. tostring(guid or creature)
  local l = {}
  if t == "EnemyDamageTaken" then for i, j in ipairs(J) do l[i] = { spellID = s(0), totalAmount = s(j[3] * .8), amountPerSecond = s(j[4]), creatureName = s(""), isAvoidable = s(false), isDeadly = s(false), combatSpellDetails = { unitName = s(j[1]), unitClassFilename = j[2], amount = s(j[3] * .8) } } end return { combatSpells = l, maxAmount = s(330240), totalAmount = s(1500000) } end
  for i, x in ipairs(SORTS_TEST) do l[i] = { spellID = s(x[1]), totalAmount = s(412800 * x[2]), amountPerSecond = s(688 * x[2]), creatureName = s(i == 5 and "Élémentaire d'eau" or ""), isAvoidable = s(t == "DamageTaken" and i == 2), isDeadly = s(false), combatSpellDetails = { unitName = s("") } } end
  return { combatSpells = l, maxAmount = s(412800 * .46), totalAmount = s(412800) }
end
C_DamageMeter = {
  IsDamageMeterAvailable = function() return true, "" end,
  GetCombatSessionFromType = function(_, t) return ses(t) end, GetCombatSessionFromID = function(_, t) return ses(t) end,
  GetCombatSessionSourceFromType = function(_, t, g, c) return detail(t, g, c) end, GetCombatSessionSourceFromID = function(_, t, g, c) return detail(t, g, c) end,
  GetAvailableCombatSessions = function() return { { sessionID = 1, name = "Fils des flammes", durationSeconds = 84 }, { sessionID = 2, name = "Ragnaros", durationSeconds = 600 } } end,
  ResetAllCombatSessions = function() REMIS = true end,
}
C_DeathRecap = { HasRecapEvents = function(id) return id == 7 end, GetRecapMaxHealth = function() return 5000 end, GetRecapEvents = function() return { { spellId = 133, spellName = "Marteau de fureur", sourceName = "Ragnaros", amount = 3200, currentHP = 0, timestamp = 100 }, { spellId = 116, spellName = "Lave", sourceName = "Ragnaros", amount = 1400, currentHP = 3200, timestamp = 98.4 }, { spellName = nil, sourceName = "Fils des flammes", amount = 400, currentHP = 4600, timestamp = 96 } } end }
local MENACES = { player = { false, 1, 82, 90, 41000 }, party1 = { true, 3, 100, 100, 50000 }, party2 = { false, 0, 34, 40, 17000 } }
function UnitDetailedThreatSituation(u) local m = MENACES[u] if m then return s(m[1]), s(m[2]), s(m[3]), s(m[4]), s(m[5]) end end
function AbbreviateNumbers(v) local c = issecretvalue(v) if c then v = CLAIR[v] end local r = v >= 1e6 and ("%.1f M"):format(v / 1e6) or v >= 1e4 and ("%.0f k"):format(v / 1e3) or ("%.0f"):format(v) if v < 1e4 then r = tostring(v) end r = r:gsub("%.", ",") return c and secret(r) or r end
for c, v in pairs({ WARRIOR = { .78, .61, .43 }, HUNTER = { .67, .83, .45 }, WARLOCK = { .53, .53, .93 }, ROGUE = { 1, .96, .41 }, SHAMAN = { 0, .44, .87 }, PRIEST = { 1, 1, 1 }, PALADIN = { .96, .55, .73 } }) do RAID_CLASS_COLORS[c] = RAID_CLASS_COLORS[c] or { r = v[1], g = v[2], b = v[3] } end
AddonCompartmentFrame = { registeredAddons = { { text = "BigiTools", icon = 134400, func = function() AUTRE = true end }, { text = "DBM", icon = 134401, func = function() end } } }
if not Minimap then Minimap = CreateFrame("Frame", "Minimap", UIParent) end
Minimap:SetSize(198, 198) Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -54)
function IsMouseButtonDown() return BOUTON_BAS or false end
IsInRaid = IsInRaid or function() return false end
IsInInstance = IsInInstance or function() return false, "none" end
UnitIsUnit = UnitIsUnit or function(a, b) return a == b end
UnitFactionGroup = UnitFactionGroup or function() return "Alliance" end
