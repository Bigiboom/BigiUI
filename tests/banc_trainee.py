# Banc de la traînée : une course de deux minutes sur les vraies cartes de marche, caméra tenue comme par un joueur.
# Usage : python tests/banc_trainee.py <pylua> <doc API> <dossier AddOns qui contient BigiTools et BigiTools_Nav_Kalimdor> [graine] [lieu] [plafond]
# plafond : la caméra est rapprochée par un obstacle, de 4 m à la distance choisie, sans que le jeu le dise.
# Lieux : tarides, hyjal, reflet, pointes (relief croissant). Le sol du jeu simulé est le vrai terrain, au quart de mètre.
# Graine à partir de 10 : grands écarts hors de la route et jeu lent à déplacer le repère. À partir de 20 : caméra presque à la verticale.
# Mesure la part du temps où la traînée est visible, les coupures, l'erreur de visée et la part dessinée hors du chemin.
import pathlib, sys, zlib
ADDONS, GRAINE = pathlib.Path(sys.argv[3]), int(sys.argv[4]) if len(sys.argv) > 4 else 1
LIEU = sys.argv[5] if len(sys.argv) > 5 else "tarides"
PLAFOND = "true" if len(sys.argv) > 6 else "false"
sys.argv = sys.argv[:3]
src = (pathlib.Path(__file__).resolve().parent / "test_confort.py").read_text(encoding="utf-8").split("# --- La roue")[0]

exec(src)
# Octets quelconques : passés en hexadécimal, le banc Lua travaille en texte.
rt.globals().ZINFLATE = lambda s: zlib.decompress(bytes.fromhex(s if isinstance(s, str) else s.decode()))
rt.execute("NAVNS = {}")
def charge(f): rt.execute('local f = assert(io.open("%s", "rb")) local s = f:read("*a") f:close() assert((loadstring or load)(s, "@%s"))("BigiTools", NAVNS)' % (f.as_posix(), f.name))
# Relief : chargé par le Lua lui-même, sans conversion de texte.
def charge_brut(f): rt.execute('local f = assert(io.open("%s", "rb")) local s = f:read("*a") f:close() assert((loadstring or load)(s))()' % f.as_posix())
rt.execute("local d = C_EncodingUtil C_EncodingUtil = setmetatable({ DecompressString = function(s) return ZINFLATE((s:gsub('[%z\\1-\\255]', function(c) return ('%02x'):format(c:byte()) end))) end }, { __index = d }) Enum.CompressionMethod = { Deflate = 0, Zlib = 1 }")
for l in (ADDONS / "BigiTools" / "BigiTools.toc").read_text(encoding="utf-8").splitlines():
    if l.startswith("Nav3D") or l.strip() == "Nav.lua": charge(ADDONS / "BigiTools" / l.strip().replace("\\", "/"))
d = ADDONS / "BigiTools_Nav_Kalimdor"
for l in (d / "BigiTools_Nav_Kalimdor.toc").read_text(encoding="utf-8").splitlines():
    if l.strip().endswith(".lua"): charge(d / l.strip())
d = pathlib.Path(__file__).resolve().parents[1] / "addon" / "BIGILUA_Relief_Kalimdor"
for l in (d / "BIGILUA_Relief_Kalimdor.toc").read_text(encoding="utf-8").splitlines():
    if l.strip().endswith(".lua"): charge_brut(d / l.strip())
# Octets quelconques : passés en hexadécimal, le banc Lua travaille en texte.
rt.globals().ZHEX = lambda s: zlib.decompress(bytes.fromhex(s if isinstance(s, str) else s.decode())).hex()
rt.execute("NS.deplie = function(s) return (ZHEX((s:gsub('.', function(c) return string.format('%%02x', c:byte()) end))):gsub('%%x%%x', function(h) return string.char(tonumber(h, 16)) end)) end GRAINE, LIEU, PLAFOND = %d, '%s', %s" % (GRAINE, LIEU, PLAFOND))
print(rt.execute(r"""
local N, S = BigiToolsNav, 17000
local L = ({ tarides = { -450, -2650, -960, -3680 }, hyjal = { 5000, -2200, 5400, -2700 }, reflet = { 7950, -2500, 7700, -2300 }, pointes = { -5400, -2400, -5100, -2100 } })[LIEU]
local DEP, ARR = { L[1], L[2] }, { L[3], L[4] }
local AUTRE = { L[1] - 650, L[2] + 150 }                       -- une deuxième quête suivie, dans une autre direction
local trajet, refus = N.walk(1, DEP[1], DEP[2], ARR[1], ARR[2], { horde = true })
local vrai = assert(trajet, refus).pts
local h = GRAINE * 7919 % 2147483647
local function alea() h = h * 16807 % 2147483647 return h / 2147483647 end
for i = 1, #vrai do for dx = -60, 60, 60 do for dy = -60, 60, 60 do NS.terrain(1, vrai[i][1] + dx, vrai[i][2] + dy) end end AVANCE(.2) end
local function sol(x, y) return NS.terrain(1, x, y) or 0 end
MOI_[1], MOI_[2] = DEP[1], DEP[2]
C_Map.GetWorldPosFromMapPos = function(_, v) return 1, CreateVector2D(9500 - v.y * S, 3000 - v.x * S) end
C_Map.GetMapPosFromWorldPos = function(_, v, m) return m, CreateVector2D((3000 - v.y) / S, (9500 - v.x) / S) end
C_QuestLog.GetNumQuestWatches = function() return 2 end C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return 76 + i end
C_QuestLog.GetLogIndexForQuestID = function() return 1 end C_QuestLog.GetQuestTagInfo = function() end C_QuestLog.IsComplete = function() return false end
local function pos(q) return q == 77 and ARR or AUTRE end
C_QuestLog.GetDistanceSqToQuest = function(q) local p = pos(q) return (p[1] - MOI_[1]) ^ 2 + (p[2] - MOI_[2]) ^ 2, true end
C_QuestLog.GetQuestsOnMap = function() local r = {} for q = 77, 78 do local p = pos(q) r[#r + 1] = { questID = q, x = (3000 - p[2]) / S, y = (9500 - p[1]) / S } end return r end
NS.db.trainee = false AVANCE(.1) REPERE, SUIVI, BIGILUA_DB.repereAuto = nil, nil, nil NS.db.trainee, NS.db.traineeLigne = true, true
NS.ViseQuete(77)
function UnitFactionGroup() return "Horde" end
function GetUnitSpeed() return 7 end
-- Repère du jeu : nouvelle place prise en compte un dixième de seconde après la pose, borné au bord de l'écran.
local place, prise, nouvelle, poses = nil, 0, nil, 0
local pose = C_Map.SetUserWaypoint
C_Map.SetUserWaypoint = function(p) nouvelle, prise = { 9500 - p.position.y * S, 3000 - p.position.x * S }, T + (GRAINE > 9 and .06 or .01) poses = poses + 1 return pose(p) end
local ex, ey, borne = 0, 0, true
local function repere()
  if place and REPERE and (place[1] - MOI_[1]) ^ 2 + (place[2] - MOI_[2]) ^ 2 < 25 and not nouvelle then arrivees_ = (arrivees_ or 0) + 1 EV('NAVIGATION_DESTINATION_REACHED', false) end
  if nouvelle and T >= prise then place, nouvelle = nouvelle, nil end
  if not place or not REPERE then borne = true return end
  local l, g = UIParent:GetWidth(), UIParent:GetHeight()
  -- Règles relevées dans le jeu (releve_camera.txt), écrites ici sans passer par l'addon : repère à la hauteur du personnage,
  -- angle vertical de 54 degrés. Le pivot diffère un peu de celui que l'addon suppose.
  local cl, sl, ci, si = math.cos(VUE_.lacet), math.sin(VUE_.lacet), math.cos(VUE_.incl), math.sin(VUE_.incl)
  local dv = VUE_.vrai or VUE_.zoom
  local px, py, pz = place[1] - MOI_[1] + dv * ci * cl, place[2] - MOI_[2] + dv * ci * sl, -(2 + dv * si)
  local prof, foc, a, b = px * ci * cl + py * ci * sl - pz * si, g / 2 / math.tan(math.rad(27)), nil, nil
  if prof > 1 then a, b = l / 2 + (px * sl - py * cl) / prof * foc, g / 2 + (px * si * cl + py * si * sl + pz * ci) / prof * foc end
  borne = not a or a < 20 or a > l - 20 or b < 20 or b > g - 20
  -- Hors de l'écran, le jeu colle le repère au bord, dans la direction où il est.
  local g_, lx = math.atan2(place[2] - MOI_[2], place[1] - MOI_[1]), 0
  local de = (VUE_.lacet - g_ + math.pi) % (2 * math.pi) - math.pi
  if not a then a, b = de > 0 and l * 9 or -l * 9, g / 2 end
  if borne then
    local ux, uy = a - l / 2, b - g / 2
    local s = math.min((l / 2 - 20) / math.max(1, math.abs(ux)), (g / 2 - 20) / math.max(1, math.abs(uy)))
    a, b = l / 2 + ux * s, g / 2 + uy * s
  end
  ex, ey = a, b
end
C_Navigation.WasClampedToScreen = function() return borne end
C_Navigation.GetDistance = function() return place and math.sqrt((place[1] - MOI_[1]) ^ 2 + (place[2] - MOI_[2]) ^ 2) or 0 end
NAVIG.GetCenter = function() return ex, ey end
local droit, gauche = false, false
function IsMouselooking() return droit end function IsMouseButtonDown(b) return b == "LeftButton" and gauche end
local function dansChemin(x, y)
  local m = 1e9
  for i = 2, #vrai do local a, b = vrai[i - 1], vrai[i] local dx, dy = b[1] - a[1], b[2] - a[2] local q = dx * dx + dy * dy
    local s = q > 0 and math.max(0, math.min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / q)) or 0
    m = math.min(m, (a[1] + dx * s - x) ^ 2 + (a[2] + dy * s - y) ^ 2) end
  return math.sqrt(m)
end
local k, cap, ecart, but_ecart, incl_v, detour, fin_detour, phase, fin_phase = 2, 1, 0, 0, .45, 0, 0, "droit", 0
VUE_.incl, VUE_.zoom = GRAINE > 19 and 1.2 or .45, GRAINE > 19 and 25 or 16 local arrivees = 0
local images, vus, coupes, avant, somme, pire, droite, loin, cumul, sauts, dernier = 0, 0, 0, false, 0, 0, 0, 0, 0, 0, nil
local grave, temps, pointe = 0, 0, 0
for i = 1, 60 * 124 do
  local t = i / 60
  -- Le joueur court vers un point du chemin huit mètres plus loin, flâne, fait des écarts francs.
  while k < #vrai and (vrai[k][1] - MOI_[1]) ^ 2 + (vrai[k][2] - MOI_[2]) ^ 2 < 64 do k = k + 1 end
  if t > fin_detour then if detour == 0 then detour, fin_detour = (alea() - .5) * 2.6, t + (GRAINE > 9 and 7 or 1) + alea() * 3 else detour, fin_detour = 0, t + 4 + alea() * 6 end end
  local veut = math.atan2(vrai[k][2] - MOI_[2], vrai[k][1] - MOI_[1]) + detour + math.sin(t * .9) * .15
  local e = (veut - cap + math.pi) % (2 * math.pi) - math.pi
  if i == 1 then cap = veut else cap = cap + e * .07 end
  MOI_.face = cap % (2 * math.pi)
  if t > 1 then MOI_[1], MOI_[2] = MOI_[1] + math.cos(cap) * 7 / 60, MOI_[2] + math.sin(cap) * 7 / 60 end
  if t > fin_phase then
    local r = alea() phase = r < .55 and "droit" or r < .8 and "gauche" or "libre" fin_phase = t + 1.5 + alea() * 4
    but_ecart = phase == "gauche" and (alea() - .5) * 3.4 or 0 incl_v = GRAINE > 19 and .95 + alea() * .45 or .12 + alea() * .75
  end
  droit, gauche = phase == "droit", phase == "gauche"
  WorldFrame.scripts = WorldFrame.scripts or {}
  if NS.vueMonde then NS.vueMonde.prise = gauche end
  if droit then ecart = 0 elseif gauche then ecart = ecart + (but_ecart - ecart) * .06 end
  if phase ~= "libre" then VUE_.incl = VUE_.incl + (incl_v - VUE_.incl) * .04 end
  VUE_.lacet = cap + ecart
  if PLAFOND then if t > (fin_plafond or 0) then but_vrai, fin_plafond = alea() < .4 and VUE_.zoom or 4 + alea() * (VUE_.zoom - 4), t + 2 + alea() * 5 end VUE_.vrai = (VUE_.vrai or VUE_.zoom) + (but_vrai - (VUE_.vrai or VUE_.zoom)) * .15 end
  repere()
  local c0 = os.clock() AVANCE(1 / 60) local c1 = (os.clock() - c0) * 1000 temps, pointe = temps + c1, math.max(pointe, c1)
  if t > 4 then
    images = images + 1
    local b, v, n, ps, np = NS.traineeEtat() local ou = nil
    local oui = n > 0
    if oui then
      vus = vus + 1
      -- Écart à l'écran d'un point du sol à huit mètres devant, entre la vue supposée et la vraie.
      if NS.Projection then
        local cx, cy, l, g = math.cos(VUE_.lacet) * 8, math.sin(VUE_.lacet) * 8, UIParent:GetWidth(), UIParent:GetHeight()
        local s_ = NS.sondeCamera
        NS.Projection.prepare(VUE_.lacet, VUE_.incl, VUE_.vrai or VUE_.zoom, l, g, 2) local x1, y1 = NS.Projection.projette(cx, cy, 0)
        NS.Projection.prepare(MOI_.face + v.ecart, v.incl or 0, VUE_.zoom * (s_ and s_.part or 1), l, g, 2) local x2, y2 = NS.Projection.projette(cx, cy, 0)
        if x1 and x2 then local q = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) ec_, en_, eg_ = (ec_ or 0) + q, (en_ or 0) + 1, (eg_ or 0) + (q > 60 and 1 or 0) end
      end
      local d = math.abs((MOI_.face + v.ecart - VUE_.lacet + math.pi) % (2 * math.pi) - math.pi) + math.abs((v.incl or 0) - VUE_.incl)
      somme, pire = somme + d, math.max(pire, d) if d > .2 then grave = grave + 1 local q = phase .. (math.abs((MOI_.face + v.ecart - VUE_.lacet + math.pi) % (2 * math.pi) - math.pi) > .1 and ' lacet' or ' incl') ou_ = ou_ or {} ou_[q] = (ou_[q] or 0) + 1 end
      if b and not b.pts then droite = droite + 1 end
      if np and np > 0 and i % 30 == 0 then longs_, nl_ = (longs_ or 0) + ps[np][4], (nl_ or 0) + 1 for j = 1, np do local e = math.abs(ps[j][3] - sol(ps[j][1], ps[j][2])) hs_, hn_, hp_ = (hs_ or 0) + e, (hn_ or 0) + 1, math.max(hp_ or 0, e) end for j = 1, np, 6 do if ps[j][4] > 25 then local q = dansChemin(ps[j][1], ps[j][2]) loin, cumul, nq_ = math.max(loin, q), cumul + q, (nq_ or 0) + 1 end end end if ou then loin = math.max(loin, dansChemin(ou[1], ou[2])) cumul = cumul + dansChemin(ou[1], ou[2]) end
    elseif avant then coupes = coupes + 1 quand = (quand or '') .. string.format(' [%.0f s, %s, à %.0f m du but]', t, phase, math.sqrt((ARR[1] - MOI_[1]) ^ 2 + (ARR[2] - MOI_[2]) ^ 2)) end
    if b and dernier and (math.abs(b.x - dernier[1]) + math.abs(b.y - dernier[2])) > 5 then sauts = sauts + 1 end
    if b then dernier = { b.x, b.y } end
    avant = oui
  end
end
local det = "" for q, x in pairs(ou_ or {}) do det = det .. " " .. q .. " " .. x end
local r = math.deg(somme / math.max(1, vus))
return string.format("visible %d %% | coupures %d | erreur de visée moyenne %.1f°, pire %.0f°, au-delà de 11° %d %% | en ligne droite %d %% | destination changée %d fois | %d poses | ligne à %.1f m de la route en moyenne, %.0f au pire, longue de %.0f m | hauteur fausse de %.2f m en moyenne, %.1f au pire | arrivées annoncées %d | %.2f ms par image, pointe %.0f | sol à 8 m décalé de %.0f pixels en moyenne, de plus de 60 %d %% du temps |%s",
  vus / images * 100, coupes, r, math.deg(pire), grave / math.max(1, vus) * 100, droite / math.max(1, vus) * 100, sauts, poses, cumul / math.max(1, nq_ or 0), loin, (longs_ or 0) / math.max(1, nl_ or 0), (hs_ or 0) / math.max(1, hn_ or 0), hp_ or 0, arrivees_ or 0, temps / (60 * 124), pointe, (ec_ or 0) / math.max(1, en_ or 0), (eg_ or 0) / math.max(1, en_ or 0) * 100, det .. (quand or ''))
"""))
