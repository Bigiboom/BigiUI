# Protection par ancrage : pour le jeu, un cadre auquel un bouton sécurisé est accroché devient lui-même intouchable en combat.
# Toutes les pages sont ouvertes et fermées en combat, puis encore après un menu de sorts ouvert du grimoire.
import sys
from client import monte
AV = r'''
VIOL, VN = {}, 0
local M = METHODES_CADRE
local function secure(f) return f._mod and f._mod:find("Secure") end
local PROT
function CALCULE()
  PROT = setmetatable({}, {__mode="k"})
  local pile = {}
  local function met(f, par) if type(f)=="table" and f ~= UIParent and f.genre and not PROT[f] then PROT[f] = par or "explicite" pile[#pile+1] = f end end
  for _, f in ipairs(CADRES) do if secure(f) then met(f) end end
  while #pile > 0 do local f = table.remove(pile) met(f.parent, "parent de " .. tostring(f.nom)) for _, p in ipairs(f.points or {}) do met(p[2], "ancre de " .. tostring(f.nom)) end end
end
function M:IsProtected() if not PROT then return false end return PROT[self] ~= nil, PROT[self] == "explicite" end
for _, n in ipairs{"Show","Hide","SetPoint","ClearAllPoints","SetAllPoints","SetSize","SetWidth","SetHeight","SetScale","SetParent","SetFrameStrata","SetFrameLevel","SetAttribute","EnableMouse","Raise","SetHitRectInsets"} do
  local o = M[n] or function() end
  M[n] = function(self, ...)
    if COMBAT and PROT and PROT[self] then
      local tr = debug.traceback("", 2)
      local ou = tr:match("([%w]+%.lua:%d+)") or "?"
      local k = ou .. " " .. n
      if not VIOL[k] then VIOL[k] = tostring(self.nom) .. " / " .. PROT[self] VN = VN + 1 end
      return
    end
    return o(self, ...)
  end
end
'''
COMBAT = r"""local cles = {} for k in pairs(NS.fenetres) do cles[#cles+1] = k end table.sort(cles)
local function tour() for _, k in ipairs(cles) do NS.fenetres[k].temoin:Show() AVANCE(.5) NS.fenetres[k].temoin:Hide() AVANCE(.3) end end
COMBAT = false EV("PLAYER_REGEN_ENABLED") AVANCE(2) tour() PREPARE() CALCULE() COMBAT = true AVANCE(1) tour() CIBLE = true
for _, e in ipairs{ "PLAYER_TARGET_CHANGED", "UPDATE_BINDINGS", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "UI_SCALE_CHANGED", "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORMS", "PET_BAR_UPDATE", "ZONE_CHANGED_NEW_AREA", "QUEST_LOG_UPDATE", "PLAYER_DEAD", "BAG_UPDATE_DELAYED" } do EV(e) end AVANCE(3)"""
ko = 0
for nom, prepare in (("toutes les pages en combat", ""), ("menu de sorts ouvert du grimoire avant le combat", "local g = NS.fenetres.grimoire g.temoin:Show() AVANCE(1) NS.VoletOuvre(251, g.sorts.rangs[1]) AVANCE(.5) g.temoin:Hide() AVANCE(1)")):
    rt = monte(avant=AV)
    rt.execute("PREPARE = function() " + prepare + " end\n" + COMBAT)
    v = rt.eval("VIOL"); fautes = [k + " (" + v[k] + ")" for k in v]
    ko += bool(fautes)
    print("KO  " if fautes else "ok  ", nom, *fautes, sep="  ")
sys.exit(1 if ko else 0)
