local _, B = ...
-- Feu follet : il part du personnage et suit la route de la prochaine étape, aussi loin que possible. Une ligne au sol peut la tracer aussi (Réglages).
-- Le jeu ne donne pas la caméra aux addons, mais il dit où un repère de carte apparaît à l'écran. L'addon pose donc son propre repère
-- devant la caméra et en déduit l'orientation et l'inclinaison de la vue. Quand le repère sort de l'écran, la dernière vue connue sert de relais.
local connu = B.Connu
local cos, sin, tan, atan2, asin, sqrt, pi, abs, min, max, floor = math.cos, math.sin, math.tan, math.atan2, math.asin, math.sqrt, math.pi, math.abs, math.min, math.max, math.floor
local function lu(f, ...) if not f then return nil end local ok, v = pcall(f, ...) if ok and connu(v) then return v end end
local function cvar(n) return tonumber(lu(GetCVar, n)) end
local hauteur = B.sol
-- Sous le personnage : l'étage retenu par le dernier tracé (pont, plancher).
local pieds = {}
local function auSol(c, x, y)
  local N = BigiToolsNav
  local e = N and N.etage and N.etage(c, x, y)
  if e then return B.solFin(c, x, y, N.sol and N.sol(c, x, y, e) or e) end
  if pieds.z and pieds.c == c and (pieds.x - x) ^ 2 + (pieds.y - y) ^ 2 < 25 then
    local t = B.terrain(c, x, y)
    return t and not pieds.bati and t or pieds.z
  end
  return hauteur(c, x, y)
end

-- incl : inclinaison en radians, positive vers le bas. ecart : angle entre la vue et le personnage. sur : la vue est connue.
local vue = { ecart = 0, sur = false }
-- Certaines versions du jeu ne donnent plus la place du repère à l'écran (1.60.2). La vue est alors supposée derrière le personnage :
-- aucun repère n'est posé, la ligne reste éteinte et le feu follet ne s'éloigne pas, une petite erreur d'angle ne s'y voit guère.
local PORTEE = 28
local secret = false
local function aveugle() return secret or not (C_Navigation and C_Navigation.GetFrame and C_Navigation.WasClampedToScreen) end
B.vueMonde = vue
-- Repère -------------------------------------------------------------------------
-- pin : le repère posé par la traînée { carte, a, b, c, x, y }. Un repère posé par le joueur n'est jamais remplacé.
-- visee : la quête choisie par le joueur, rendue au jeu quand le repère est retiré.
local pin, visee, nous
local function monde(carte, a, b)
  local ok, c, m = pcall(C_Map.GetWorldPosFromMapPos, carte, CreateVector2D(a, b))
  if ok and connu(m) and m then local x, y = m:GetXY() if connu(x) and connu(y) then return x, y, c end end
end
local function repereActuel()
  local w = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
  if not w or not w.position then return nil end
  return w.uiMapID, w.position.x, w.position.y
end
local function estNotre(carte, a, b)
  local p = pin or BIGILUA_DB and BIGILUA_DB.repereAuto
  return p and carte == p.carte and abs(a - p.a) < 2e-4 and abs(b - p.b) < 2e-4 or false
end
-- Vrai si le repère de la carte est celui de la traînée : la carte ne l'affiche pas.
function B.RepereAuto() local m, a, b = repereActuel() return m ~= nil and estNotre(m, a, b) end
function B.QueteVisee()
  local id = C_SuperTrack and lu(C_SuperTrack.GetSuperTrackedQuestID)
  if id and id > 0 then return id end
  return pin and visee or nil
end
-- Choix du joueur : une quête, ou rien.
function B.ViseQuete(id)
  visee = id and id > 0 and id or nil
  if not pin or pin.joueur then C_SuperTrack.SetSuperTrackedQuestID(id or 0) end
  if B.SuiviMaj then B.SuiviMaj() end
  if visee and B.db.trainee and B.Avis then
    local m, a, b = repereActuel()
    if m and not estNotre(m, a, b) then B.Avis("Un repère est posé sur la carte : la traînée attend qu'il soit retiré") end
  end
end
local function retire()
  if not pin then return end
  -- Le repère du joueur n'a servi que de mesure : rien à défaire.
  if pin.joueur then pin = nil return end
  local m, a, b = repereActuel()
  nous = true
  if m and estNotre(m, a, b) then C_Map.ClearUserWaypoint() end
  pin = nil BIGILUA_DB.repereAuto = nil
  if visee then C_SuperTrack.SetSuperTrackedQuestID(visee) end
  nous = false
end
local function pose(c, x, y)
  if pin and pin.c == c and (pin.x - x) ^ 2 + (pin.y - y) ^ 2 < 4 then return end
  local carte, a, b = lu(C_Map.GetBestMapForUnit, "player")
  -- Le point peut sortir d'une petite carte (ville, sous-zone) : celle qui la contient prend le relais.
  for _ = 1, 3 do
    if not carte then return end
    if not C_Map.CanSetUserWaypointOnMap or lu(C_Map.CanSetUserWaypointOnMap, carte) then
      local ok, _, v = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(x, y), carte)
      if ok and connu(v) and v then a, b = v:GetXY() if a > 0 and a < 1 and b > 0 and b < 1 then break end end
    end
    a = nil
    local i = C_Map.GetMapInfo and lu(C_Map.GetMapInfo, carte)
    carte = i and i.parentMapID and i.parentMapID > 0 and i.parentMapID or nil
  end
  if not a then return end
  if not pin then local q = lu(C_SuperTrack.GetSuperTrackedQuestID) if q and q > 0 then visee = q end end
  nous = true
  -- Noté avant : le jeu prévient les autres pages pendant l'appel.
  local ancien = BIGILUA_DB.repereAuto
  BIGILUA_DB.repereAuto = { carte = carte, a = a, b = b }
  local pris = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(carte, a, b))
  if pris then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    -- L'ancienne place ne sert que si elle était à l'écran : sinon, un repère qui y apparaît est forcément le nouveau.
    local avant = pin and pin.c == c and pin.x and (vue.muet or 9) < .05 and { x = pin.x, y = pin.y } or nil
    pin = { carte = carte, a = a, b = b, c = c, depuis = GetTime(), avant = avant }
    vue.hors = 0
    pin.x, pin.y = monde(carte, a, b)
    if not pin.x then pin.x, pin.y = x, y end
  else BIGILUA_DB.repereAuto = ancien end
  nous = false
end

-- Caméra -----------------------------------------------------------------------
local PIVOT = { Tauren = 2.35, Orc = 1.85, Troll = 2, Scourge = 1.65, NightElf = 2, Dwarf = 1.55, Gnome = 1.25, Skyborne = 1.72 }
-- Mesuré en jeu : l'angle vertical vaut six dixièmes de cameraFov.
local function focale(h) return h / 2 / tan((cvar("cameraFov") or 90) * .3 * pi / 180) end
-- Vue qui place le point (gx, gy, gz), compté depuis les pieds, à l'écart (a, b) du centre de l'écran, en focales. Rend lacet, inclinaison.
-- Un point plus proche que la caméra a deux solutions : signe = -1 donne la seconde. dos : le point est derrière le personnage, visible quand la caméra regarde vers le sol.
local function resout(gx, gy, gz, a, b, d, pivot, signe, dos)
  local z = gz - pivot
  local q2, m = gx * gx + gy * gy + z * z, 1 + a * a + b * b
  local r = d * d - m * (d * d - q2)
  if r < 0 then return nil end
  local p = (d + sqrt(r) * (signe or 1)) / m
  if p <= 0 then return nil end
  local devant, droite, haut = p - d, a * p, b * p
  local n = sqrt(devant * devant + haut * haut)
  if n < 1 or abs(z / n) > 1 then return nil end
  local incl = dos and (atan2(haut, devant) + asin(z / n)) % (2 * pi) - pi or atan2(haut, devant) - asin(z / n)
  return atan2(gy, gx) + atan2(droite, cos(incl) * devant + sin(incl) * haut), incl
end
local function tour(a) return (a + pi) % (2 * pi) - pi end
-- Lit la vue sur le repère : lacet et inclinaison ; ou faux, et vrai si le repère est hors de l'écran. x, y : le personnage.
local function lecture(f, x, y, c, zoom, pivot, pin, regard)
  if not C_Navigation or lu(C_SuperTrack.IsSuperTrackingUserWaypoint) ~= true then return false end
  local n = lu(C_Navigation.GetFrame)
  if not n then return false end
  if lu(C_Navigation.WasClampedToScreen) ~= false then return false, true end
  local ok, sx, sy = pcall(n.GetCenter, n)
  if not ok or issecretvalue(sx) or issecretvalue(sy) then secret = not vue.mesuree return false end
  if not sx then return false end
  local e = n:GetEffectiveScale() / f:GetEffectiveScale()
  local k = focale(f:GetHeight())
  local a, b = (sx * e - f:GetWidth() / 2) / k, (sy * e - f:GetHeight() / 2) / k
  local gx, gy = pin.x - x, pin.y - y
  local plat = sqrt(gx * gx + gy * gy)
  if plat < 4 then return false end
  -- Mesuré en jeu : le repère est affiché à la hauteur du personnage, quel que soit le relief à sa place.
  -- Toutes les vues possibles ; la bonne prolonge la dernière connue.
  local lacet, incl, ecart
  for cas = 1, plat < zoom + 2 and 4 or 1 do
    local l, i = resout(gx, gy, 0, a, b, zoom, pivot, cas % 2 == 1 and 1 or -1, cas > 2)
    if i and i < 1.56 and i > -.8 then
      local e = vue.mesuree and abs(i - vue.incl) + (vue.droit and 3 or .5) * abs(tour(l - regard)) or abs(tour(l - regard)) + abs(i - .5) * .2
      if not ecart or e < ecart then lacet, incl, ecart = l, i, e end
    end
  end
  if not incl or incl > 1.56 or incl < -.8 then return false end
  return lacet, incl
end
local function visee_souris() return IsMouselooking and IsMouselooking() or false end
local function bouge()
  return IsMouseButtonDown and IsMouseButtonDown("LeftButton") and vue.prise or IsUsingGamepad and lu(IsUsingGamepad)
    or abs(vue.ecart) > .02 and (cvar("cameraSmoothStyle") or 0) ~= 0 and (lu(GetUnitSpeed, "player") or 0) > 0
end
-- Tient la vue à jour. perdue : secondes de caméra en mouvement sans mesure.
-- Clic droit tenu, la caméra regarde toujours devant le personnage : l'orientation est connue même sans repère.
local function estime(f, dt, x, y, c, facing, zoom, pivot)
  if aveugle() then
    local droit = visee_souris()
    if droit or not vue.suppose then vue.ecart, vue.perdue = 0, 0
    elseif IsMouseButtonDown and IsMouseButtonDown("LeftButton") and vue.prise then vue.perdue = 9 end
    vue.suppose, vue.droit, vue.incl, vue.sur = true, droit, .36, (vue.perdue or 0) < 1.3
    return
  end
  local age = GetTime() - pin.depuis
  local lacet, incl = lecture(f, x, y, c, zoom, pivot, pin, facing + vue.ecart)
  vue.muet = lacet and 0 or (vue.muet or 9) + dt
  -- Le jeu déplace le repère un peu après la pose : entre l'ancienne et la nouvelle place, la bonne est celle qui prolonge la vue connue.
  if pin.avant and age < .8 and lacet and vue.sur then
    local l2, i2 = lecture(f, x, y, c, zoom, pivot, pin.avant, facing + vue.ecart)
    local function loin(a, b) return abs(tour(a - facing - vue.ecart)) + abs(b - vue.incl) end
    if l2 and loin(l2, i2) < loin(lacet, incl) then lacet, incl = l2, i2 pin.ancien = true
    elseif pin.ancien then vue.delai = min(.4, age) pin.avant = nil end
  elseif lacet and age < max(.05, vue.delai or 0) then lacet, incl = nil, nil
  end
  -- Le bord de l'écran ne renseigne qu'une fois le repère vraiment déplacé.
  if not lacet and age < (vue.delai and vue.delai * 1.2 + .03 or .15) then incl = nil end
  local droit = visee_souris()
  -- Au clic droit, le jeu aligne le personnage et la caméra.
  if droit and not vue.droit then vue.ecart = 0 end
  vue.droit = droit
  vue.hors = lacet and 0 or (vue.hors or 0) + (incl and dt or 0)
  if lacet then
    local e = tour(lacet - facing)
    if droit and abs(e) < .15 then e = 0 end
    local saut = abs(tour(e - vue.ecart)) + abs(incl - (vue.incl or incl))
    -- Une mesure isolée loin de la précédente vient d'un repère que le jeu n'a pas fini de déplacer.
    if vue.sur and saut > .35 and (vue.rejet or 0) < .12 then vue.rejet = (vue.rejet or 0) + dt return end
    local k = (vue.sur and saut < .35) and 1 - math.exp(-dt * 28) or 1
    vue.ecart, vue.incl = tour(vue.ecart + tour(e - vue.ecart) * k), (vue.incl or incl) + (incl - (vue.incl or incl)) * k
    vue.rejet, vue.perdue, vue.sur, vue.essais, vue.mesuree = 0, 0, true, 0, true
    return
  end
  -- Repère hors de l'écran : le jeu le colle au bord, du côté où il est sorti. La vue a donc tourné au moins jusque-là.
  if incl and not lacet and vue.hors > .03 and vue.incl then
    local n = lu(C_Navigation.GetFrame)
    local sx, sy = n:GetCenter()
    if connu(sx) and connu(sy) and sx then
      local e, l, h = n:GetEffectiveScale() / f:GetEffectiveScale(), f:GetWidth() / 2, f:GetHeight() / 2
      local a, b, k = (sx * e - l) / l, (sy * e - h) / h, focale(h * 2)
      local gx, gy = pin.x - x, pin.y - y
      if abs(a) > .6 and not droit then
        local cote, bord = a > 0 and 1 or -1, atan2(l, k)
        local q = tour(facing + vue.ecart - atan2(gy, gx)) * cote
        if q < bord then vue.ecart = tour(atan2(gy, gx) + cote * (bord + .12) - facing) end
      elseif abs(b) > .6 and abs(a) < .6 then
        local bas = atan2(pivot + zoom * sin(vue.incl), sqrt(gx * gx + gy * gy) + zoom * cos(vue.incl))
        local bord = atan2(h, k) + .04
        vue.incl = b > 0 and min(1.4, max(vue.incl, min(bas + bord, vue.incl + dt * 3))) or max(0, min(vue.incl, max(bas - bord, vue.incl - dt * 3)))
      end
    end
  end
  if droit then
    vue.ecart = 0
    vue.incl = vue.incl or .42
    vue.perdue = pin and pin.joueur and 0 or (vue.muet or 9) > 1.5 and 9 or min(vue.perdue or 9, 1) + dt * .12
  -- Repère invisible depuis une seconde alors qu'il est reposé là où il devrait se voir : la vue retenue est fausse, elle est cherchée de nouveau.
  elseif not vue.mesuree or (vue.muet or 9) > 1 then vue.perdue = 9
  elseif bouge() then vue.perdue = (vue.perdue or 9) + dt end
  -- Tant que rien n'a été mesuré, l'inclinaison est inconnue : rien n'est dessiné.
  vue.sur = vue.mesuree and vue.incl ~= nil and (vue.perdue or 9) < 1.3
end
-- Prépare la projection : le personnage est l'origine, x vers le nord, y vers l'ouest, z vers le haut.
local cam = {}
local function prepare(lacet, incl, zoom, l, h, pivot)
  local cy, sy, cp, sp = cos(lacet), sin(lacet), cos(incl), sin(incl)
  cam.fx, cam.fy, cam.fz = cp * cy, cp * sy, -sp
  cam.rx, cam.ry = sy, -cy
  cam.ux, cam.uy, cam.uz = sp * cy, sp * sy, cp
  cam.x, cam.y, cam.z = -zoom * cam.fx, -zoom * cam.fy, pivot - zoom * cam.fz
  cam.k = focale(h)
  cam.l, cam.h = l / 2, h / 2
end
local function projette(x, y, z)
  x, y, z = x - cam.x, y - cam.y, z - cam.z
  local p = x * cam.fx + y * cam.fy + z * cam.fz
  if p < 1 then return nil end
  return cam.l + (x * cam.rx + y * cam.ry) / p * cam.k, cam.h + (x * cam.ux + y * cam.uy + z * cam.uz) / p * cam.k, p
end
-- Distance réelle de la caméra ---------------------------------------------------
-- Le jeu donne la distance choisie par le joueur. Un plafond, un mur ou un arbre rapproche la caméra sans le dire : 7 m au lieu de 25 dans une
-- auberge, et tout ce qui est dessiné au sol se décale. Le repère est donc posé un instant tout près, sur le côté, puis remis au loin :
-- l'écart entre ses deux places à l'écran donne la distance. Mesuré en jeu : le repère suit à l'image suivante, une pose coûte 0,07 ms.
local sonde = { attente = 0, cote = 1, saute = 0 }
B.sondeCamera = sonde
-- Distance qui explique les deux places : loin et pres = { a, b (écart au centre en focales), gx, gy (depuis le personnage), face }.
local function distanceVraie(loin, pres, zoom, l, h, pivot)
  local k = focale(h)
  local plat, tourne = sqrt(loin.gx ^ 2 + loin.gy ^ 2), tour(pres.face - loin.face)
  local function ecart(d)
    local mieux, ml, mi = math.huge, nil, nil
    for cas = 1, plat < d + 2 and 4 or 1 do
      local lacet, incl = resout(loin.gx, loin.gy, 0, loin.a, loin.b, d, pivot, cas % 2 == 1 and 1 or -1, cas > 2)
      if incl and incl < 1.56 and incl > -.8 then
        prepare(lacet + tourne, incl, d, l, h, pivot)
        local px, py = projette(pres.gx, pres.gy, 0)
        local q = px and (px - l / 2 - pres.a * k) ^ 2 + (py - h / 2 - pres.b * k) ^ 2
        if q and q < mieux then mieux, ml, mi = q, lacet, incl end
      end
    end
    return mieux, ml, mi
  end
  local d, e, n = zoom, ecart(zoom), 18
  for i = 1, n do local v = zoom ^ (1 - i / n) local q = ecart(v) if q < e then d, e = v, q end end
  local pas = zoom ^ (1 / n)
  local bas, haut = d / pas, min(zoom, d * pas)
  for _ = 1, 9 do
    local m1, m2 = bas + (haut - bas) * .382, bas + (haut - bas) * .618
    if ecart(m1) < ecart(m2) then haut = m2 else bas = m1 end
  end
  d = (bas + haut) / 2
  local q, lacet, incl = ecart(d)
  return d, sqrt(q), lacet, incl
end
B.Projection = { distance = distanceVraie, prepare = prepare, projette = projette, resout = resout, focale = focale }

-- Destination ---------------------------------------------------------------------
-- Dans l'ordre : le guide suivi dans BigiUI, l'itinéraire de BigiTools, la quête visée, puis la quête suivie la plus proche.
-- Le jeu perd parfois la place d'une quête le temps d'un changement de carte : la dernière connue sert trente secondes.
local places = {}
local function placeQuete(id)
  local carte = lu(C_Map.GetBestMapForUnit, "player")
  -- En ville, la carte ne connaît que ses propres quêtes : celle qui la contient est lue ensuite.
  for _ = 1, 3 do
    if not carte then break end
    local vu
    for _, q in ipairs(lu(C_QuestLog.GetQuestsOnMap, carte) or {}) do if q.questID == id and connu(q.x) and q.x > 0 then
      local x, y, c = monde(carte, q.x, q.y)
      if x then places[id], vu = { x, y, c, GetTime() }, true end
    end end
    if vu then break end
    local i = C_Map.GetMapInfo and lu(C_Map.GetMapInfo, carte)
    carte = i and i.mapType and i.mapType > 2 and i.parentMapID and i.parentMapID > 0 and i.parentMapID or nil
  end
  local p = places[id]
  if p and GetTime() - p[4] < 30 then return p[1], p[2], p[3] end
end
local function donjon(id)
  local g = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
  return g and connu(g.tagID) and (g.tagID == 81 or g.tagID == 62) or false
end
-- La quête la plus proche ne cède la place qu'à une autre deux fois plus proche.
local gardee
local function quete()
  local id = B.QueteVisee()
  if id and C_QuestLog.GetLogIndexForQuestID(id) then return id end
  visee = nil
  local pres, loin, dg = nil, math.huge, nil
  for i = 1, C_QuestLog.GetNumQuestWatches() do
    local q = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
    if q and not donjon(q) then
      local ok, d, ici = pcall(C_QuestLog.GetDistanceSqToQuest, q)
      if ok and connu(d) and connu(ici) and ici then if d < loin then pres, loin = q, d end if q == gardee then dg = d end end
    end
  end
  if dg and pres ~= gardee and loin * 4 > dg then pres = gardee end
  gardee = pres
  return pres
end
-- Chemin à pied par les cartes de BigiTools, quand elles sont là : les routes y sont préférées. Le calcul avance par petits morceaux.
-- L'ancien chemin sert jusqu'à l'arrivée du nouveau. Rend aussi vrai tant que le premier se calcule.
-- Sans chemin à pied (île, porte fermée), « attend » reste vrai : une ligne droite traverserait les murs, le feu follet se cache.
-- Trois destinations au plus (guide, repère, quête) : chacune garde son calcul.
local travaux = {}
local function chemin(x, y, c, bx, by)
  local N, ici, t = BigiToolsNav, GetTime(), nil
  for _, u in ipairs(travaux) do if u.c == c and (u.bx - bx) ^ 2 + (u.by - by) ^ 2 <= 144 then t = u break end end
  if not t then
    t = { c = c, bx = bx, by = by, essai = 0 }
    local k = #travaux + 1
    if k > 3 then k = 1 for i = 2, 3 do if travaux[i].vu < travaux[k].vu then k = i end end end
    travaux[k] = t
  end
  t.vu = ici
  -- Parti d'un autre étage que celui du joueur (toit au-dessus de lui) : recalculé dès que l'étage est reconnu.
  if t.depart and ici > (t.refait or 0) and N and N.faux and N.faux(c, t.depart) then t.loin, t.depart, t.essai, t.refait = true, nil, 0, ici + 3 end
  if t.job or t.pts and not t.loin then return t.pts, not t.pts end
  -- Les cartes se chargent pendant l'écran de chargement ; ici seulement si elles n'ont pas pu l'être (connexion en combat, feu follet allumé depuis).
  local d = (x - bx) ^ 2 + (y - by) ^ 2
  if not N or not N.job or d < 9 then return t.pts end
  -- De près, tout droit suffit, sauf quand un mur, une rambarde ou un étage sépare du but. Revu à chaque pas, une fois par seconde au plus sur place.
  if d < 400 then
    local v = t.droit
    if not v or ici > v.t or (x - v.x) ^ 2 + (y - v.y) ^ 2 > 2 then
      local ok, vu = true, true
      if N.vue then ok, vu = pcall(N.vue, c, x, y, bx, by, nil, true) end
      v = { x = x, y = y, t = ici + 1, libre = not ok or vu ~= false } t.droit = v
    end
    if v.libre then return t.pts end
  end
  if not (BigiToolsNavData and BigiToolsNavData[c]) and not (N.ensure and N.ensure(c)) then return t.pts, not t.pts end
  if InCombatLockdown() or ici < t.essai or t.echec and (x - t.echec[1]) ^ 2 + (y - t.echec[2]) ^ 2 < min(22500, d * .09) then return t.pts, not t.pts end
  t.essai = ici + (t.pts and 3 or 10)
  t.ou = { x, y }
  local ok, j = pcall(N.job, c, x, y, bx, by, { horde = UnitFactionGroup("player") == "Horde", mapFrom = lu(C_Map.GetBestMapForUnit, "player") })
  t.job, t.loin, t.echec = ok and j or nil, nil, nil -- pas de calcul possible (place hors des cartes) : nouvel essai dans dix secondes
  return t.pts, not t.pts
end
-- Continent quitté : ses calculs et ses cartes lues sont rendus, soit des dizaines de mégaoctets.
local continent
local function change(c)
  if continent and continent ~= c then
    for i = #travaux, 1, -1 do if travaux[i].c ~= c then table.remove(travaux, i) end end
    if BigiToolsNav and BigiToolsNav.forget then pcall(BigiToolsNav.forget, continent) end
  end
  continent = c
end
B.Chemin = chemin
-- Cibles sans chemin à pied, et d'où : le guide y cherche un vol ou un portail.
local impasses = {}
function B.CheminImpasse(x, y, c, bx, by)
  local i = impasses[c .. ":" .. floor(bx) .. ":" .. floor(by)]
  return i and (x - i[1]) ^ 2 + (y - i[2]) ^ 2 < 40000 or false
end
local function avanceCalcul()
  local t
  for _, u in ipairs(travaux) do if u.job and GetTime() - u.vu < 3 then t = u break end end
  if not t or InCombatLockdown() then return end
  local debut = debugprofilestop and debugprofilestop() or 0
  repeat
    local ok, w, p = pcall(t.job.step, t.job, 100)
    if not ok or w or p ~= "busy" then t.job = nil if not (ok and w) then t.echec = t.ou if ok and p == BigiToolsNav.SANS then impasses[t.c .. ":" .. floor(t.bx) .. ":" .. floor(t.by)] = t.ou end else impasses[t.c .. ":" .. floor(t.bx) .. ":" .. floor(t.by)] = nil t.pts, t.essai, t.loin, t.depart = w.pts, GetTime() + 2, nil, w.depart end return end
  until not debugprofilestop or debugprofilestop() - debut > 2
end

B.CheminAvance = avanceCalcul
function B.CheminLoin(p) for _, t in ipairs(travaux) do if t.pts == p then t.loin = true end end end
-- Un mur entre le joueur et son chemin (entré dans un bâtiment) : un autre se calcule d'ici, une fois par place. ecart : au carré.
function B.CheminMur(p, c, x, y, qx, qy, ecart)
  local N, ici = BigiToolsNav, GetTime()
  if ecart <= 64 or ecart > 3600 or not (N and N.vue) then return end
  for _, t in ipairs(travaux) do
    if t.pts == p and ici - (t.murVu or 0) > .5 and not (t.murX and (x - t.murX) ^ 2 + (y - t.murY) ^ 2 < 64) then
      t.murVu = ici
      local ok, vu = pcall(N.vue, c, x, y, qx, qy)
      if ok and not vu then t.loin, t.murX, t.murY = true, x, y end
    end
  end
end

-- Dessin -----------------------------------------------------------------------------
local N = 84
-- Feu follet ------------------------------------------------------------------
-- Dessin commun à la route et à l'aperçu des réglages.
local SILLAGE = 18 -- grains au plus
-- Une lumière s'ajoute au décor : trop pâle, elle vire au blanc. La teinte du thème est donc avivée, sans changer de famille.
local function vive(c)
  local h, b = max(c[1], c[2], c[3], .01), min(c[1], c[2], c[3]) * .45
  local e = max(.01, h - b)
  return (c[1] - b) / e, (c[2] - b) / e, (c[3] - b) / e
end
function B.FolletTeinte(but)
  local m = B.db.folletCouleur
  if m == "perso" and B.db.folletTeinte then local c = B.db.folletTeinte return c[1], c[2], c[3] end
  if m == "second" then return vive(B.OR) end
  if m == "classe" then local _, k = UnitClass("player") local c = RAID_CLASS_COLORS[k] if c then return vive({ c.r, c.g, c.b }) end end
  if m == "but" and but then return vive(but) end
  return vive(B.GLACE)
end
function B.FolletCree(f)
  local function lumiere(img, couche) local x = f:CreateTexture(nil, couche) x:SetTexture(B.IMG .. img) x:SetBlendMode("ADD") x:Hide() return x end
  local q = { cadre = f, flaque = lumiere("lueur", "BORDER"), halo = lumiere("lueur", "ARTWORK"), coeur = lumiere("point", "OVERLAY"), sillage = {} }
  for i = 1, SILLAGE do q.sillage[i] = lumiere("lueur", "ARTWORK") end
  return q
end
function B.FolletCache(q) q.flaque:Hide() q.halo:Hide() q.coeur:Hide() for i = 1, SILLAGE do q.sillage[i]:Hide() end end
-- ou(recul, hauteur) : place à l'écran, pixels par mètre et part visible. « pas » : mètres entre deux grains du sillage.
function B.FolletPeint(q, ou, a, eclat, pas, t, couche, serre)
  local d = B.db
  local r, v, b = B.FolletTeinte(q.but)
  local function pose(o, e, z, taille, mini, a_, cr, cv, cb, plat)
    if a_ < .02 then o:Hide() return end
    local x, y, m, clair = ou(e, z)
    if not x then o:Hide() return end
    -- Route derrière le personnage : le feu passe près de la caméra. Il n'y devient pas une tache qui couvre l'interface.
    local g = max(mini * serre, min(m, 50 * serre) * taille) * d.folletTaille
    o:SetSize(g, g * (plat or 1)) o:ClearAllPoints() o:SetPoint("CENTER", q.cadre, "BOTTOMLEFT", x, y) o:SetVertexColor(cr, cv, cb) o:SetAlpha(min(1, a_ * clair)) o:Show()
  end
  local h = d.folletHaut + (d.anims and .14 * d.folletFlotte * sin(t * 3.1) or 0)
  pose(q.flaque, nil, .05, 4.2 * eclat, 30, a * .55 * d.folletSol, r, v, b, couche)
  pose(q.halo, nil, h, 3.4 * eclat, 54, a, r * .82 + .18, v * .82 + .18, b * .82 + .18)
  local blanc = d.folletCoeur and .85 or .25
  pose(q.coeur, nil, h, .62, 12, a, r + (1 - r) * blanc, v + (1 - v) * blanc, b + (1 - b) * blanc)
  -- Le sillage reste sur la route, derrière lui, plus long quand il va vite.
  local combien = floor(9 * d.folletSillage + .5)
  for i = 1, SILLAGE do
    if i > combien then q.sillage[i]:Hide()
    else local k = 1 - i / (combien + 1) pose(q.sillage[i], i * pas, h * (.55 + .45 * k), .3 + 1.6 * k, 5 + 25 * k, a * .7 * k, r, v, b) end
  end
end

B.modules[#B.modules + 1] = { "traînée", function()
  -- Reste d'une partie interrompue : le repère posé par l'addon s'enlève avant tout.
  local m, a, b = repereActuel()
  if m and BIGILUA_DB.repereAuto and estNotre(m, a, b) then C_Map.ClearUserWaypoint() end
  BIGILUA_DB.repereAuto = nil
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "SUPER_TRACKING_CHANGED", "PLAYER_LOGOUT", "USER_WAYPOINT_UPDATED", "PLAYER_ENTERING_WORLD", "NAVIGATION_DESTINATION_REACHED" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("repère de la traînée", function(_, n)
    if n == "PLAYER_LOGOUT" then B.traineeBilan() retire() return end
    if n == "NAVIGATION_DESTINATION_REACHED" then
      local x, y = UnitPosition("player")
      if pin and not pin.joueur and not sonde.loin and connu(x) then BIGILUA_DB.repereMini = min(24, max(BIGILUA_DB.repereMini or 7, sqrt((pin.x - x) ^ 2 + (pin.y - y) ^ 2) + 2)) end
      return
    end
    if n == "PLAYER_ENTERING_WORLD" then
      local _, _, _, c = UnitPosition("player")
      if BigiToolsNav and BigiToolsNav.ensure and (B.db.trainee or BIGILUA_DB.guides and BIGILUA_DB.guides[B.CleProfil()] and BIGILUA_DB.guides[B.CleProfil()].guideCurrent) and connu(c) and c and not InCombatLockdown() then pcall(BigiToolsNav.ensure, c) end
      return
    end
    if nous then return end
    -- Le joueur ou le jeu vise une quête, ou pose son repère : la traînée cède la place.
    local q = lu(C_SuperTrack.GetSuperTrackedQuestID)
    if q and q > 0 then visee = q end
    if pin then local m, a, b = repereActuel() if not m or not estNotre(m, a, b) then pin = nil BIGILUA_DB.repereAuto = nil end end
  end))
  local f = CreateFrame("Frame", nil, UIParent) f:SetAllPoints() f:SetFrameStrata("BACKGROUND") f:SetFrameLevel(0)
  B.trainee = f
  -- Chaque tronçon : un bord sombre, lisible sur la neige et en plein jour, et un cœur clair.
  local fils = {}
  for i = 1, N do
    local s = { bord = f:CreateLine(nil, "BACKGROUND"), fil = f:CreateLine(nil, "BORDER") }
    s.bord:SetTexture(B.IMG .. "fil") s.fil:SetTexture(B.IMG .. "fil") s.bord:SetVertexColor(0, 0, 0) s.bord:Hide() s.fil:Hide()
    fils[i] = s
  end
  local teinte_ = {}
  local but_ = f:CreateTexture(nil, "BORDER") but_:SetTexture(B.IMG .. "orbite") but_:Hide()
  -- Feux follets : chacun part du personnage, suit la route jusqu'au but, s'y éteint et repart du personnage.
  local follets, voulus = {}, 0
  local function cacheFollets(q)
    q.reste, q.total, q.vu = nil, nil, false
    B.FolletCache(q.image)
  end
  local function eteint() voulus = 0 for _, q in ipairs(follets) do cacheFollets(q) end end
  local n = 0
  local function vide()
    eteint()
    if n == 0 then return end
    for i = 1, N do fils[i].bord:Hide() fils[i].fil:Hide() end
    but_:Hide() n = 0
  end
  -- Un glisser commencé sur le décor tourne la vue ; commencé sur une fenêtre, non.
  WorldFrame:HookScript("OnMouseDown", function(_, b) if b == "LeftButton" then vue.prise = true end end)
  WorldFrame:HookScript("OnMouseUp", function(_, b) if b == "LeftButton" then vue.prise = false end end)
  -- Une vue enregistrée ou les touches de caméra changent l'inclinaison sans la dire.
  for _, k in ipairs({ "SetView", "ResetView", "NextView", "PrevView", "MoveViewUpStart", "MoveViewDownStart", "MoveViewLeftStart", "MoveViewRightStart" }) do
    if _G[k] then hooksecurefunc(k, function() vue.sur, vue.perdue, vue.mesuree = false, 9, nil end) end
  end

  local pivot, o, tic, but, t = 1.8, 0, 9, nil, 0
  local race = select(2, UnitRace("player"))
  -- Quelques fois par seconde : où aller, et par où.
  local function vise(x, y, c)
    but = nil
    if c ~= continent then change(c) end
    pivot = (PIVOT[race] or 1.8) + (IsMounted and IsMounted() and 1.2 or 0)
    -- Un repère demandé dans l'encyclopédie passe avant tout, jusqu'à l'arrivée.
    local v = B.repereVoulu
    if v then
      if v.c == c and v.x then
        local p, attend = chemin(x, y, c, v.x, v.y)
        v.pts = p
        but = { pts = p, x = v.x, y = v.y, c = { .4, .9, 1 }, attend = attend }
        return
      end
    end
    local g = B.Guides and B.Guides.But()
    if g and g.c == c then
      local p, attend = chemin(x, y, c, g.x, g.y)
      but = { pts = p or g.pts, x = g.x, y = g.y, c = B.OR, attend = attend }
      return
    end
    local r = B.TraceBigiTools and B.TraceBigiTools()
    if r and r.c == c and #r.pts > 1 then
      local z = r.pts[#r.pts]
      -- Deux points seulement : dernier tronçon, ou BigiTools n'a pas encore de chemin. Le calcul d'ici tranche.
      local p, attend
      if #r.pts == 2 and (x - z[1]) ^ 2 + (y - z[2]) ^ 2 > 3600 then p, attend = chemin(x, y, c, z[1], z[2]) end
      but = { pts = p or r.pts, x = z[1], y = z[2], c = r.couleur or B.OR, attend = attend }
      return
    end
    -- Un repère posé par le joueur passe avant les quêtes. S'il ne le suit plus, la vue n'est pas mesurable et il n'est jamais remplacé : pas de traînée.
    local m, a, b = repereActuel()
    if m and not estNotre(m, a, b) then
      if lu(C_SuperTrack.IsSuperTrackingUserWaypoint) ~= true then return end
      local bx, by, bc = monde(m, a, b)
      if bx and bc == c then local p, attend = chemin(x, y, c, bx, by) but = { pts = p, x = bx, y = by, c = { .4, .9, 1 }, attend = attend } end
    -- Un guide est suivi mais son étape n'a pas de point à rejoindre à pied (pierre de foyer, téléportation, autre continent) : rien à montrer.
    elseif B.Guides and B.Guides.Actif() and not (B.Guides.Etat() or {}).finished or BigiToolsGuideFrame and BigiToolsGuideFrame:IsShown() and not (BigiToolsGuideFini and BigiToolsGuideFini()) then return
    elseif B.db.traineeQuete then
      local id = quete()
      if not id then return end
      local bx, by, bc = placeQuete(id)
      if not bx or bc ~= c then return end
      local p, attend = chemin(x, y, c, bx, by)
      but = { pts = p, x = bx, y = by, c = C_QuestLog.IsComplete(id) and B.OR or B.GLACE, attend = attend }
    end
  end
  -- Le chemin restant : du personnage au point le plus proche de l'itinéraire, puis la suite. Compté depuis l'arrivée, pour que la lumière glisse sans à-coup.
  local route = {}
  -- Longueur entre chaque point et l'arrivée, comptée une fois par itinéraire.
  local restes = setmetatable({}, { __mode = "k" })
  local function longueurs(p)
    local r = restes[p]
    if not r then
      r = { [#p] = 0 }
      for i = #p - 1, 1, -1 do r[i] = r[i + 1] + sqrt((p[i][1] - p[i + 1][1]) ^ 2 + (p[i][2] - p[i + 1][2]) ^ 2) end
      restes[p] = r
    end
    return r
  end
  local function reste(x, y)
    local p = but.pts
    route = {}
    local apres = 0
    if p then
      local k, m, px, py, pz = nil, math.huge, nil, nil, nil
      local r = longueurs(p)
      local z = BigiToolsNav and BigiToolsNav.etage and BigiToolsNav.etage(continent, x, y, p)
      local reel = 0
      for i = 2, #p do
        -- Le chemin est retrouvé : inutile de chercher deux cents mètres plus loin.
        if m < 25 and r[k] - r[i] > 200 then break end
        local ax, ay, dx, dy = p[i - 1][1], p[i - 1][2], p[i][1] - p[i - 1][1], p[i][2] - p[i - 1][2]
        local l = dx * dx + dy * dy
        local s = l > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / l)) or 0
        local d = (ax + dx * s - x) ^ 2 + (ay + dy * s - y) ^ 2
        local brut, za, zb = d, p[i - 1][3], p[i][3]
        -- Une rampe repasse au-dessus d'elle-même : le tronçon d'un autre étage compte comme plus loin.
        if z and za and zb then d = (sqrt(d) + 3 * max(0, abs(za + (zb - za) * s - z) - 3)) ^ 2 end
        if d < m then reel = brut k, m, px, py, pz = i, d, ax + dx * s, ay + dy * s, za and zb and za + (zb - za) * s end
      end
      m = reel
      if k then B.CheminMur(p, continent, x, y, px, py, m) end
      if m > 900 then B.CheminLoin(p) end -- un autre se calcule d'ici ; en attendant, celui-ci ramène à la route
      if k then
        route[1] = { x, y, z }
        -- Rejoint l'itinéraire un peu plus loin que son point le plus proche, sans angle droit.
        local avance, pres = min(40, sqrt(m)), { px, py, pz }
        for i = k, #p do
          local l = sqrt((p[i][1] - px) ^ 2 + (p[i][2] - py) ^ 2)
          if avance <= l then
            local s = l > 0 and avance / l or 0
            route[2] = { px + (p[i][1] - px) * s, py + (p[i][2] - py) * s, pz and p[i][3] and pz + (p[i][3] - pz) * s }
            -- Seule la partie proche est recopiée ; la suite ne compte que pour sa longueur.
            for j = i, #p do
              route[#route + 1] = p[j] apres = r[j]
              if r[i] - r[j] > B.db.traineeLong + 30 then break end
            end
            break
          end
          avance, px, py, pz = avance - l, p[i][1], p[i][2], p[i][3]
        end
        if #route < 2 then route[2] = { but.x, but.y } end
        -- Un mur sur ce raccourci : le chemin se rejoint au plus près.
        if m > 1 and BigiToolsNav and BigiToolsNav.vue then
          local ok, vu = pcall(BigiToolsNav.vue, continent, x, y, route[2][1], route[2][2], route[2][3], true)
          if ok and not vu then table.insert(route, 2, pres) end
        end
      end
    end
    if #route < 2 then route[1], route[2] = { x, y }, { but.x, but.y } end
    -- Virages arrondis sur la partie visible : chaque angle est coupé deux fois, d'un mètre à peine. Plus large, la lumière traverserait l'angle des murs.
    for _ = 1, 2 do
      local r, vus = { route[1] }, 0
      for i = 2, #route - 1 do
        local a, m, z = route[i - 1], route[i], route[i + 1]
        local l1, l2 = sqrt((m[1] - a[1]) ^ 2 + (m[2] - a[2]) ^ 2), sqrt((z[1] - m[1]) ^ 2 + (z[2] - m[2]) ^ 2)
        vus = vus + l1
        if vus > 140 or l1 < .5 or l2 < .5 then r[#r + 1] = m
        else
          local k1, k2 = min(.32, 1.2 / l1), min(.32, 1.2 / l2)
          r[#r + 1] = { m[1] + (a[1] - m[1]) * k1, m[2] + (a[2] - m[2]) * k1, m[3] and a[3] and m[3] + (a[3] - m[3]) * k1 }
          r[#r + 1] = { m[1] + (z[1] - m[1]) * k2, m[2] + (z[2] - m[2]) * k2, m[3] and z[3] and m[3] + (z[3] - m[3]) * k2 }
        end
      end
      r[#r + 1] = route[#route]
      route = r
    end
    route.suite = apres
    for i = 3, #route do route.suite = route.suite + sqrt((route[i][1] - route[i - 1][1]) ^ 2 + (route[i][2] - route[i - 1][2]) ^ 2) end
  end

  -- Le repère se tient devant la caméra, là où il reste à l'écran le plus longtemps. Le repère du joueur sert tel quel.
  -- Sa place ne sert qu'à mesurer : elle ne dépend ni du chemin ni de la destination.
  local RECHERCHE = { { 32, 0 }, { 13, 0 }, { 48, 0 }, { 13, pi }, { 30, .8 }, { 30, -.8 } }
  -- Le jeu annonce l'arrivée à un repère trop proche : la distance où cela arrive est retenue, et n'est plus approchée.
  local function mini() return BIGILUA_DB.repereMini or 7 end
  local function place(x, y, c, facing, zoom)
    if aveugle() then if pin then retire() end return end
    local m, a, b = repereActuel()
    if m and not estNotre(m, a, b) then
      local jx, jy, jc = monde(m, a, b)
      if jx and jc == c then if not pin or pin.x ~= jx then pin = { x = jx, y = jy, c = c, depuis = GetTime(), joueur = true } end else pin = nil end
      return
    end
    if not facing then return end
    local age = pin and GetTime() - pin.depuis or 9
    local pause = 1.2 * (vue.delai or 0)
    if pin and pin.c == c then
      -- Le jeu cesse de suivre un repère atteint, ou quand il vise lui-même une quête.
      local suivi = lu(C_SuperTrack.GetSuperTrackedQuestID)
      local autre = C_SuperTrack.IsSuperTrackingAnything and lu(C_SuperTrack.IsSuperTrackingAnything) and not (suivi and suivi > 0) -- un point de carte choisi ailleurs reste suivi
      if lu(C_SuperTrack.IsSuperTrackingUserWaypoint) == false and not autre then nous = true pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) nous = false if age > .5 then pin.depuis = GetTime() end end
      if (vue.hors or 0) < .12 and age < max(pause, .45) then return end
    end
    local incl, perdu = vue.incl or .42, (vue.hors or 0) > .1
    if vue.incl and vue.perdue and vue.perdue < 5 and (vue.essais or 0) < 14 then
      if perdu then vue.essais = (vue.essais or 0) + 1 end
      -- Vue connue : le repère est remplacé avant de quitter l'écran.
      if pin and pin.c == c then
        local gx, gy = pin.x - x, pin.y - y
        local d = sqrt(gx * gx + gy * gy)
        if d > (incl < .8 and max(mini(), 13) or mini()) and d < 90 and not perdu then
          prepare(facing + vue.ecart, incl, zoom, f:GetWidth(), f:GetHeight(), pivot)
          local px, py = projette(gx, gy, 0)
          if px and abs(px / f:GetWidth() - .5) < .36 and py > f:GetHeight() * .12 and py < f:GetHeight() * .9 then return end
        end
      end
      -- La distance dont le sol apparaît au quart haut de l'écran.
      local function vers(marge) local a = incl - marge return a > .05 and (pivot + zoom * sin(incl)) / tan(a) - zoom * cos(incl) or 48 end
      local d = vers(.2)
      -- Caméra presque à la verticale : le haut de l'écran n'est qu'à quelques mètres.
      if d < 18 then d = min(18, vers(.36)) end
      local v = facing + vue.ecart
      -- Toujours hors de l'écran : l'inclinaison supposée est fausse, d'autres distances sont essayées.
      if perdu and vue.essais > 1 then d = ({ 13, 30, d, 20 })[vue.essais % 4 + 1] end
      d = max(mini() + 2.5, min(48, d))
      pose(c, x + cos(v) * d, y + sin(v) * d)
    elseif not pin or pin.c ~= c or age > max(pause, .45) then
      -- Vue perdue : devant le personnage d'abord, puis sur les côtés.
      vue.essais = (vue.essais or 0) + 1
      local e = RECHERCHE[(vue.essais - 1) % #RECHERCHE + 1]
      if vue.essais > 24 then vue.essais = 0 elseif vue.essais > 20 and age < 2.5 then return end
      pose(c, x + cos(facing + e[2]) * e[1], y + sin(facing + e[2]) * e[1])
    end
  end

  local corps, refait, suivi, doute, bilan = {}, 0, 0, 1, { vus = 0, but = 0, coupes = 0 }
  -- Points de la ligne dans le monde, relevés huit fois par seconde : place, hauteur, distance, part cachée par le relief.
  local pts, np, releve, solVu, solC = {}, 0, 9, nil, nil
  -- longueur : trajet restant quand les points ont été relevés. Le personnage a avancé depuis, la différence dit de combien.
  local reserve, longueur, travail, tranche, debut = {}, 0, nil, 1, 0
  local function pause() if debugprofilestop and debugprofilestop() - debut > tranche then coroutine.yield() end end
  local function ecrit(p, n, total) reserve, pts, np, longueur = pts, p, n, total end
  local function trace(c, x, y, total, zoom, facing)
    local pts, np, route, regard, incl = reserve, 0, route, facing + vue.ecart, vue.incl
    if solC ~= c then solVu, solC = nil, c end -- autre continent : l'ancienne hauteur ne vaut plus rien
    local sol = auSol(c, x, y) or solVu
    solVu = sol
    local solEtage = sol
    -- Sans relief connu, le lointain serait faux.
    local loin = min(sol and B.db.traineeLong or 45, total)
    local d, s, fait = 0, 2, 0
    local l = sqrt((route[2][1] - route[1][1]) ^ 2 + (route[2][2] - route[1][2]) ^ 2)
    while np <= N do
      while d > fait + l and s < #route do fait, s = fait + l, s + 1 l = sqrt((route[s][1] - route[s - 1][1]) ^ 2 + (route[s][2] - route[s - 1][2]) ^ 2) end
      local a = l > 0 and max(0, min(1, (d - fait) / l)) or 0
      local za, zb = route[s - 1][3] or solEtage, route[s][3]
      local wx, wy = route[s - 1][1] + (route[s][1] - route[s - 1][1]) * a, route[s - 1][2] + (route[s][2] - route[s - 1][2]) * a
      np = np + 1
      local p = pts[np] or {} pts[np] = p
      local pas = max(.9, d * .052)
      p[1], p[2], p[3], p[4], p[5], p[6] = wx, wy, sol or 0, d, 1, za and zb and za + (zb - za) * a
      if d >= loin then break end
      d = min(loin, d + pas)
    end
    local e = total < 25 and BigiToolsNav and BigiToolsNav.etage and BigiToolsNav.etage(c, x, y) -- tout près : le même sol, de proche en proche
    if sol and (pts[np][6] or e) then B.poseChemin(c, pts, np, sol, pause)
    elseif sol and B.poseTrace(c, pts, np) then
      local z = pts[1][3]
      local terrain = B.terrain(c, x, y)
      pieds.c, pieds.x, pieds.y, pieds.z, pieds.bati = c, x, y, z, terrain and z - terrain > 3 or false
      sol, solVu = z, z
    end
    -- Une colline entre la caméra et le point le cache.
    if sol then
      local cx, cy, cz = x - cos(regard) * zoom * cos(incl), y - sin(regard) * zoom * cos(incl), sol + pivot + zoom * sin(incl)
      for i = 1, np do
        local p = pts[i]
        if p[4] > 14 then
          for k = 1, 4 do
            local a = .3 + k * .15
            local h = B.terrain(c, cx + (p[1] - cx) * a, cy + (p[2] - cy) * a)
            if h and h > cz + (p[3] + .5 - cz) * a + .8 then p[5] = .08 break end
          end
          pause()
        end
      end
    end
    ecrit(pts, np, total)
  end
  -- Le relevé se calcule à côté, par tranches d'un vingtième d'image, puis remplace le précédent d'un coup : aucun à-coup.
  -- Rien n'a bougé : il reste valable deux secondes.
  local fait = {}
  local function releveTrace(dt, c, x, y, total, zoom, facing)
    if travail and fait.c ~= c then travail = nil end
    if not travail then
      local v = facing + vue.ecart
      if np > 0 and solVu and fait.c == c and fait.pts == but.pts and fait.x == x and fait.y == y and abs(fait.total - total) < .5 and abs(tour(fait.v - v)) < .02 and abs(fait.incl - vue.incl) < .02 and abs(fait.zoom - zoom) < .3 and t - fait.t < 2 then return end
      fait.c, fait.pts, fait.x, fait.y, fait.total, fait.v, fait.incl, fait.zoom, fait.t = c, but.pts, x, y, total, v, vue.incl, zoom, t
      travail = coroutine.create(trace)
    end
    tranche, debut = max(.5, dt * 50), debugprofilestop and debugprofilestop() or 0
    local ok, err = coroutine.resume(travail, c, x, y, total, zoom, facing)
    if not ok or coroutine.status(travail) == "dead" then travail = nil end
    if not ok then error(err, 0) end
  end
  -- Hauteur sous le personnage : relue seulement quand il bouge, ou trois fois par seconde.
  local ici = { t = -9 }
  local function solIci(c, x, y)
    if ici.x ~= x or ici.y ~= y or ici.c ~= c or t - ici.t > .3 then ici.x, ici.y, ici.c, ici.t, ici.z = x, y, c, t, auSol(c, x, y) end
    return ici.z
  end
  -- Passe derrière le personnage : la lumière s'efface là où elle le cacherait.
  local function cache(px, py, p)
    if not corps[1] or p < corps[5] then return 1 end
    local r = ((px - corps[1]) / corps[3]) ^ 2 + ((py - corps[2]) / corps[4]) ^ 2
    return r < 1.7 and max(.1, min(1, r - .7)) or 1
  end
  -- Point de la ligne à d mètres du personnage : place, hauteur, part visible.
  local avance = 0 -- mètres parcourus depuis le relevé
  local function surLigne(d)
    d = d + avance
    local i = 2
    while i < np and pts[i][4] < d do i = i + 1 end
    local a, b = pts[i - 1], pts[i]
    local q = b[4] > a[4] and max(0, min(1, (d - a[4]) / (b[4] - a[4]))) or 0
    return a[1] + (b[1] - a[1]) * q, a[2] + (b[2] - a[2]) * q, a[3] + (b[3] - a[3]) * q, a[5] + (b[5] - a[5]) * q
  end
  -- Un bâtiment entre la caméra et ce point, alors que le personnage, lui, le voit. Le relief est déjà compté à part.
  local oeil = {}
  local function masque(c, wx, wy, wz)
    local N = BigiToolsNav
    if not (N and N.batiment) or not oeil.x or not wz or oeil.haut > 9 then return false end
    local ok, ax, ay, bx, by = pcall(N.batiment, c, oeil.x, oeil.y, oeil.z, wx, wy, wz)
    if not ok or not ax then return false end
    local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    local h0, h1 = B.terrain(c, ax, ay), B.terrain(c, ax + (bx - ax) * 3 / l, ay + (by - ay) * 3 / l)
    return not (h0 and h1 and abs(h1 - h0) > 2.5) -- pente raide : une colline, pas un mur
  end
  local function vol(q, dt, x, y, sol, total, bout, alpha)
    local d_ = B.db
    if not q.reste then
      q.attente = q.attente - dt
      if q.attente > 0 then B.FolletCache(q.image) q.vu = false return end
      q.reste, q.phase, q.t, q.tenu, q.elan = total - 1, 1, 0, false, 1
    end
    -- Autre destination, ou route recalculée : il continue d'où il est, sans revenir ni sauter au bout.
    if q.total and abs(total - q.total) > 30 then q.reste = total - (q.d or 1) end
    q.total = total
    q.t = q.t + dt
    -- Lent près du personnage, où la vue du dessus ne montre que quelques mètres, puis de plus en plus vite. La place est comptée depuis le but.
    local vite = min(60, 6 + max(0, total - q.reste) * .9) * d_.folletVitesse
    -- Un mur le cacherait plus loin : il attend à l'angle, allumé, et repart dès que la suite se voit. Vérifié sept fois par seconde.
    -- Le personnage s'est décalé et le mur est passé entre eux : il revient jusqu'au dernier endroit visible, en général la porte.
    q.mur = (q.mur or 0) + dt
    if q.phase == 2 and q.mur > .14 then
      q.mur = 0
      local d = total - q.reste
      local avant = q.voile
      q.tenu, q.cache, q.voile = false, false, false
      if d > 4 and q.continent and BigiToolsNav and BigiToolsNav.vue then
        local wx, wy, wz = surLigne(min(bout, d + max(1.5, vite * .2)))
        local ok, vu = pcall(BigiToolsNav.vue, q.continent, x, y, wx, wy, pts[2] and pts[2][6] and wz or nil)
        q.tenu = ok and not vu or masque(q.continent, wx, wy, wz)
        if q.tenu then
          wx, wy, wz = surLigne(d)
          ok, vu = pcall(BigiToolsNav.vue, q.continent, x, y, wx, wy, pts[2] and pts[2][6] and wz or nil)
          q.voile = ok and not vu or masque(q.continent, wx, wy, wz)
        elseif d > 5 and pts[2] and pts[2][6] then
          -- Rampe autour d'une tour, escalier tournant : au-delà d'un quart de tour, la caméra le verrait à travers le mur.
          local cx, cy, cz = surLigne(d)
          local terrain = B.terrain(q.continent, cx, cy)
          if terrain and cz - terrain > 3 then
            local ax, ay = surLigne(0)
            local bx, by = surLigne(2)
            local ex, ey = surLigne(d + 1.5)
            local v = abs(tour(atan2(ey - cy, ex - cx) - atan2(by - ay, bx - ax)))
            q.tenu, q.voile = v > .9, v > 1.3
          end
        end
        if q.tenu then -- deux fois de suite : un poteau frôlé ne le fait pas reculer
          q.cache = q.voile and avant
        end
      end
    end
    q.elan = B.Vers(q.elan, q.tenu and 0 or 1, dt, q.tenu and 14 or 5)
    if q.phase < 3 then q.reste = q.reste - (vite + (lu(GetUnitSpeed, "player") or 0)) * q.elan * dt end
    q.recul = B.Vers(q.recul or 0, q.cache and q.phase == 2 and 1 or 0, dt, 10)
    -- De loin il revient plus vite : à 9 m/s, il resterait plusieurs secondes visible à travers le mur.
    if q.recul > .01 and q.phase == 2 then q.reste = min(total - 3, q.reste + max(9, (total - q.reste) * .4) * q.recul * dt) end
    if q.phase == 1 and q.t > .4 then q.phase = 2 end
    local d = max(1, total - q.reste)
    if q.phase < 3 and d >= bout - .5 then q.phase, q.t = 3, 0 end
    if q.phase == 3 then d = bout if q.t > .75 then cacheFollets(q) q.attente = d_.folletPause return end end
    d = min(d, bout)
    local vie = q.phase == 1 and min(1, q.t / .4) or q.phase == 3 and max(0, 1 - q.t / .45) or 1
    local eclat = q.phase == 3 and d_.folletEclat and 1 + (1 - vie) * 1.6 or 1
    local fx, fy, fz, clair = surLigne(d)
    q.d, q.vu = d, true
    -- Sorti de l'écran (la route part sur le côté, ou la vue tourne) : il repart du personnage au lieu de finir son trajet hors de vue.
    local ex, ey = projette(fx - x, fy - y, fz + d_.folletHaut - sol)
    q.dehors = (not ex or ex < 0 or ey < 0 or ex > cam.l * 2 or ey > cam.h * 2) and (q.dehors or 0) + dt or 0
    if q.dehors > .15 and q.phase == 2 then cacheFollets(q) q.attente, q.dehors = d_.folletPause, 0 return end
    B.FolletPeint(q.image, function(e, z)
      if e and e > d - 1 then return end
      local wx, wy, wz = surLigne(d - (e or 0))
      local px, py, p = projette(wx - x, wy - y, wz + z - sol)
      if px then return px, py, cam.k / p, cache(px, py, p) end
    end, alpha * vie * max(.3, clair), eclat, vite * max(.7, q.elan) * .016, t + q.rang * 1.7, max(.2, sin(max(0, vue.incl))), 1)
  end
  local function volFollets(dt, x, y, sol, total, bout, alpha)
    if bout < 6 or np < 2 then eteint() return end
    local k = B.db.folletNombre
    -- Plusieurs feux follets : départs répartis sur la durée d'un trajet.
    if voulus ~= k then
      local v = B.db.folletVitesse
      local duree = ((bout < 60 and math.log(1 + bout * .15) / .9 or 2.56 + (bout - 60) / 60)) / v + .75 + B.db.folletPause
      for i = 1, max(k, #follets) do
        local q = follets[i] or { image = B.FolletCree(f), rang = i }
        follets[i] = q cacheFollets(q) q.attente = (i - 1) / k * duree
      end
      voulus = k
    end
    for i = 1, k do follets[i].image.but, follets[i].continent = but.c, continent vol(follets[i], dt, x, y, sol, total, bout, alpha) end
  end
  -- Relevé d'étalonnage, éteint dans la version publiée : ce que le jeu rend pour des repères de place connue.
  -- Personnage et caméra immobiles une seconde : dix repères à des distances différentes. Le reste du temps, quatre lignes par seconde.
  -- Écrit dans BIGILUA_DB.releve, rien d'autre que des positions et des angles.
  local RELEVE = false
  if not RELEVE then BIGILUA_DB.releve = nil end
  local PLACES = { { 50, 0 }, { 8, 0 }, { 12, 0 }, { 18, 0 }, { 27, 0 }, { 40, 0 }, { 70, 0 }, { 110, 0 }, { 25, .45 }, { 25, -.45 } }
  local releveur = { fixe = 0, serie = 0, pas = 0, depuis = 0, lignes = 0, tic = 0 }
  local function noteReleve(genre, x, y, c, facing, zoom)
    if releveur.lignes > 3000 or not pin then return end
    local n = lu(C_Navigation.GetFrame)
    local sx, sy = nil, nil
    if n then sx, sy = n:GetCenter() end
    if not connu(sx) or not connu(sy) then sx, sy = nil, nil end
    local e = n and n:GetEffectiveScale() / f:GetEffectiveScale() or 1
    local h1, h2 = B.terrain(c, x, y), B.terrain(c, pin.x, pin.y)
    local function v(q) return type(q) == "number" and ("%.3f"):format(q) or tostring(q) end
    releveur.lignes = releveur.lignes + 1
    local d = BIGILUA_DB.releve
    d[#d + 1] = table.concat({ genre, releveur.serie, releveur.pas, v(GetTime()), v(x), v(y), v(facing), v(zoom), v(pin.x), v(pin.y), v(GetTime() - pin.depuis), v(sx and sx * e), v(sy and sy * e),
      tostring(lu(C_Navigation.WasClampedToScreen)), v(lu(C_Navigation.GetDistance)), tostring(lu(C_SuperTrack.IsSuperTrackingUserWaypoint)), visee_souris() and "droit" or IsMouseButtonDown("LeftButton") and "gauche" or "libre",
      v(vue.ecart), v(vue.incl), tostring(vue.sur), v(h1), v(h2), v(pieds.z), tostring(IsMounted()) }, ";")
  end
  -- Rend vrai pendant une série : la pose et la lecture habituelles attendent.
  local function etalonne(dt, x, y, c, facing, zoom)
    if not RELEVE or not facing or InCombatLockdown() or pin and pin.joueur then return false end
    if not releveur.pret then
      releveur.pret = true
      BIGILUA_DB.releve = { ("ecran;%.2f;%.2f;%s;%s;%s;%s"):format(f:GetWidth(), f:GetHeight(), tostring(cvar("cameraFov")), tostring(race), tostring(pivot), tostring(focale(f:GetHeight()))) }
    end
    local q = releveur
    local bouge = visee_souris() or IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") or not q.x or abs(x - q.x) + abs(y - q.y) > .02 or abs(tour(facing - q.f)) > .002 or abs(zoom - q.z) > .01
    q.x, q.y, q.f, q.z = x, y, facing, zoom
    if bouge then q.fixe = 0 q.faite = false if q.pas > 0 then q.pas = 0 end else q.fixe = q.fixe + dt end
    q.tic = q.tic + dt
    if q.pas == 0 then
      if q.tic > .25 then q.tic = 0 noteReleve("course", x, y, c, facing, zoom) end
      if q.fixe < 1 or q.faite or q.serie >= 30 then return false end
      q.serie, q.pas, q.depuis = q.serie + 1, 1, 0
      local e = PLACES[1] pose(c, x + cos(facing + e[2]) * e[1], y + sin(facing + e[2]) * e[1])
      return true
    end
    q.depuis = q.depuis + dt
    if q.tic > .1 then q.tic = 0 noteReleve("serie", x, y, c, facing, zoom) end
    if q.depuis > .6 then
      q.pas, q.depuis = q.pas + 1, 0
      local e = PLACES[q.pas]
      if not e then q.pas, q.faite = 0, true return false end
      pose(c, x + cos(facing + e[2]) * e[1], y + sin(facing + e[2]) * e[1])
    end
    return true
  end
  local function centre()
    if lu(C_Navigation.WasClampedToScreen) ~= false then return nil end
    local n = lu(C_Navigation.GetFrame)
    if not n then return nil end
    local ok, sx, sy = pcall(n.GetCenter, n)
    if not ok or not connu(sx) or not connu(sy) or not sx then return nil end
    local e, k = n:GetEffectiveScale() / f:GetEffectiveScale(), focale(f:GetHeight())
    return (sx * e - f:GetWidth() / 2) / k, (sy * e - f:GetHeight() / 2) / k
  end
  -- Vrai tant que le repère est occupé à mesurer la distance : la vue garde sa dernière valeur, trois images environ.
  local function mesureDistance(dt, x, y, c, facing, zoom)
    local q = sonde
    if q.loin then
      q.images = q.images + 1
      local a, b = centre()
      -- Le personnage et la caméra bougent aussi : seul un vrai saut d'une image à l'autre annonce la nouvelle place.
      local vu = a and pin and abs(a - q.a) + abs(b - q.b) > .08
      if a then q.a, q.b = a, b end
      if not vu and q.images < 12 then return true end
      if vu then
        local d, e, lacet, incl = distanceVraie(q.loin, { a = a, b = b, gx = pin.x - x, gy = pin.y - y, face = facing }, zoom, f:GetWidth(), f:GetHeight(), pivot)
        if e < 14 then
          q.d, q.rates = d < zoom * .93 and d or nil, 0
          -- Deux places lèvent aussi l'ambiguïté d'une vue mal devinée.
          local v = tour(lacet - q.loin.face)
          if not visee_souris() and abs(tour(v - vue.ecart)) > .15 then vue.ecart = v end
          if abs(incl - vue.incl) > .15 then vue.incl = incl end
        else q.rates = (q.rates or 0) + 1 end
      else q.rates = (q.rates or 0) + 1 end
      -- Pas vu : l'autre côté, puis derrière, au cas où la vue supposée serait retournée.
      if q.rates > 0 then q.cote = q.cote % 4 + 1 end
      if q.rates > 5 then q.d = nil end
      local l = q.loin
      q.loin = nil
      vue.muet = 9 -- la place d'à côté ne sert pas à lire la vue
      if pin and pin.c == c then pose(c, l.x, l.y) pin.depuis, q.saute = l.depuis, 1 end
      vue.muet = .06 -- une lecture ratée juste après ne fait pas perdre la vue
      return true
    end
    if q.saute > 0 then q.saute = q.saute - 1 return true end
    q.attente = q.attente - dt
    if q.attente > 0 or not pin or pin.joueur or pin.c ~= c or not vue.sur or (vue.muet or 9) > 0 or zoom < 3 or not facing or releveur.pas > 0 then return false end
    local a, b = centre()
    if not a then return false end
    -- Vue tournée à la souris : la mesure attend un moment calme.
    if IsMouseButtonDown and IsMouseButtonDown("LeftButton") and vue.prise then
      local calme = q.pa and abs(a - q.pa) + abs(b - q.pb) < .012
      q.pa, q.pb = a, b
      if not calme then return false end
    end
    local loin = { a = a, b = b, gx = pin.x - x, gy = pin.y - y, face = facing, x = pin.x, y = pin.y, depuis = pin.depuis }
    -- Vue plongeante : seul un point presque à côté du personnage reste à l'écran.
    local s = vue.incl > .9 and 1 or .6
    local r, v = max(mini() + 2.5, 9.5), facing + vue.ecart + (q.cote == 1 and s or q.cote == 2 and -s or q.cote == 3 and pi - s or pi + s)
    local avant = pin
    pose(c, x + cos(v) * r, y + sin(v) * r)
    -- Souvent en mouvement, une fois par seconde à l'arrêt.
    local bouge = not q.x or (x - q.x) ^ 2 + (y - q.y) ^ 2 > .04 or abs(tour(facing + vue.ecart - q.v)) + abs(vue.incl - q.i) > .02 or zoom ~= q.zoom
    q.x, q.y, q.v, q.i, q.zoom, q.attente = x, y, facing + vue.ecart, vue.incl, zoom, bouge and .3 or 1
    if pin ~= avant then q.loin, q.images, q.a, q.b = loin, 0, a, b return true end
    return false
  end
  local function image(_, dt)
    t = t + dt
    -- Repère disparu en pleine mesure (mort, vol, repère du joueur) : la mesure est abandonnée, sinon plus rien ne se pose.
    if sonde.loin and not pin then sonde.loin, sonde.saute = nil, 0 end
    if not B.db.trainee then if pin then retire() end vide() return end
    local dehors = not IsInInstance() and not UnitOnTaxi("player") and not UnitIsDeadOrGhost("player")
    if not dehors then if pin then retire() end vide() o = 0 return end
    local facing = lu(GetPlayerFacing)
    local x, y, _, c = UnitPosition("player")
    if not connu(x) or not connu(y) then vide() return end
    tic = tic + dt
    if tic > .4 then
      tic = 0 vise(x, y, c)
      if not but then if pin then retire() end end
    end
    avanceCalcul()
    local choisie = lu(GetCameraZoom) or 0
    -- La caméra ne peut pas être plus loin que ce que le joueur a choisi ; plus près, c'est la dernière mesure.
    local vraie = sonde.d and min(choisie, sonde.d) or choisie
    if aveugle() then sonde.d, vraie = nil, choisie end
    -- Guidé par le repère du joueur, rien ne se mesure : dehors, l'ancienne distance ne vaut plus.
    if pin and pin.joueur and sonde.d and not IsIndoors() then sonde.d, vraie = nil, choisie end
    sonde.part = B.Vers(sonde.part or 1, choisie > 0 and vraie / choisie or 1, dt, 14)
    local zoom = choisie * sonde.part
    -- L'itinéraire est refait dix fois par seconde ; entre deux, seul son départ suit le personnage.
    refait = refait + dt
    local total = 0
    if but and InCombatLockdown() and o < .02 then vide() return end
    if but then
      if refait > .1 or tic == 0 or #route < 2 then refait = 0 reste(x, y) else route[1][1], route[1][2] = x, y end
      total = route.suite + sqrt((route[2][1] - x) ^ 2 + (route[2][2] - y) ^ 2)
      suivi = suivi + dt
      if etalonne(dt, x, y, c, facing, zoom) then suivi = 0 elseif suivi > .1 and not sonde.loin then suivi = 0 place(x, y, c, facing, zoom) end
    end
    if facing and (pin or aveugle()) and releveur.pas == 0 and not (pin and not aveugle() and mesureDistance(dt, x, y, c, facing, choisie)) then estime(f, dt, x, y, c, facing, zoom, pivot) end
    local libre = but and not but.attend and facing and total > 3 and zoom > 2.5 and not InCombatLockdown() and (not IsIndoors() or but.pts and but.pts[1] and but.pts[1][3]) and not IsSwimming()
      and not (IsFlying and IsFlying()) and not B.Occupe() and (B.dialogueVu or 0) < .5
    local bon = libre and vue.sur
    if libre then
      bilan.but = bilan.but + dt
      if bon then bilan.vus = bilan.vus + dt elseif bilan.bon then bilan.coupes = bilan.coupes + 1 end
    end
    bilan.bon = libre and bon
    o = B.Vers(o, bon and 1 or 0, dt, bon and 4 or libre and 2.5 or 8)
    if o < .02 or not but or not facing or not vue.incl then vide() return end
    local l, h = f:GetWidth(), f:GetHeight()
    prepare(facing + vue.ecart, vue.incl, zoom, l, h, pivot)
    do
      local ax, ay, p = projette(0, 0, 0)
      local bx, by = projette(0, 0, pivot * 1.2)
      corps[1] = nil
      if ax and bx then corps[1], corps[2], corps[3], corps[4], corps[5] = (ax + bx) / 2, (ay + by) / 2, .62 * cam.k / p, max(8, (by - ay) * .6), p + .3 end
    end
    releve = releve + dt
    if travail or releve > (B.db.traineeLigne and .12 or .2) or np == 0 then releve = 0 releveTrace(dt, c, x, y, total, zoom, facing) end
    avance = longueur - total
    if abs(avance) > 30 then avance = 0 end -- autre route : son relevé arrive
    local sol = solIci(c, x, y) or solVu or 0
    -- Vue incertaine, caméra lancée au clic gauche : la ligne s'efface plutôt que de viser à côté.
    doute = B.Vers(doute, vue.droit and 1 or max(0, min(1, 1.7 - (vue.perdue or 0) * 3)), dt, 9)
    teinte_[1], teinte_[2], teinte_[3] = B.FolletTeinte(but.c)
    local r, force, large = teinte_, o * B.db.traineeForce * doute, B.db.traineeLarge
    local bout = pts[np] and pts[np][4] or 0
    local fini = bout >= total - 1
    local plat = max(.18, sin(vue.incl))
    local k = 0
    local ax, ay, ap = nil, nil, nil
    for i = 1, B.db.traineeLigne and not aveugle() and np or 0 do
      local m = pts[i]
      local bx, by, bp = projette(m[1] - x, m[2] - y, m[3] - sol + .06)
      if ax and bx and k < N and not (ax < -40 and bx < -40 or ax > l + 40 and bx > l + 40 or ay < -40 and by < -40 or ay > h + 40 and by > h + 40) then
        local d = m[4]
        -- Le début s'efface sous le personnage, même entre deux relevés.
        local pres = sqrt((m[1] - x) ^ 2 + (m[2] - y) ^ 2)
        local a = force * min(1, max(0, (pres - .8) / 1.6)) * m[5] * cache((ax + bx) / 2, (ay + by) / 2, bp)
        if not fini then a = a * min(1, max(0, (bout - d) / (bout * .22))) end
        local dx, dy = bx - ax, by - ay
        local e = sqrt(dx * dx + dy * dy)
        if a > .02 and e > .2 then
          k = k + 1
          local s, g = fils[k], cam.k * 2 / (ap + bp)
          -- Couchée au sol, la ligne paraît plus mince quand elle traverse l'écran que quand elle s'éloigne.
          -- Un demi-pixel de recouvrement : aucun jour entre deux tronçons.
          local jx, jy = dx / e * .5, dy / e * .5
          local w = g * sqrt(dy * dy + dx * dx * plat * plat) / e * large
          local epais = max(2.2, min(30, w * .42))
          -- Des vagues de lumière partent vers le but ; au loin elles se confondent, la ligne reste pleine.
          local vague = B.db.anims and (.5 + .5 * cos((d - t * 9) * 2 * pi / 20)) ^ 3 * max(0, 1 - d / 90) or 0
          s.fil:SetStartPoint("BOTTOMLEFT", f, ax - jx, ay - jy) s.fil:SetEndPoint("BOTTOMLEFT", f, bx + jx, by + jy) s.fil:SetThickness(epais)
          s.fil:SetVertexColor(r[1] + (1 - r[1]) * vague * .55, r[2] + (1 - r[2]) * vague * .55, r[3] + (1 - r[3]) * vague * .55)
          s.fil:SetAlpha(min(1, a * (.8 + .2 * vague))) s.fil:Show()
          s.bord:SetStartPoint("BOTTOMLEFT", f, ax - jx, ay - jy) s.bord:SetEndPoint("BOTTOMLEFT", f, bx + jx, by + jy) s.bord:SetThickness(epais * 2.1)
          s.bord:SetAlpha(min(.5, a * .38)) s.bord:Show()
        end
      end
      ax, ay, ap = bx, by, bp
    end
    for i = k + 1, n do if fils[i] then fils[i].fil:Hide() fils[i].bord:Hide() end end
    -- Le but, entouré quand la ligne l'atteint.
    if fini and ax and pts[np][5] == 1 then
      local g = max(14, min(120, cam.k / ap * 2.4)) * (1 + .06 * sin(t * 2.4) * (B.db.anims and 1 or 0))
      but_:SetSize(g, g * plat) but_:SetPoint("CENTER", f, "BOTTOMLEFT", ax, ay) but_:SetVertexColor(r[1], r[2], r[3]) but_:SetAlpha(min(1, force * .8)) but_:Show()
    else but_:Hide() end
    n = max(k, 1)
    local v, recul = facing + vue.ecart, zoom * cos(vue.incl)
    oeil.x, oeil.y, oeil.z, oeil.haut = x - cos(v) * recul, y - sin(v) * recul, sol, pivot + zoom * sin(vue.incl)
    if aveugle() then oeil.x = nil end
    volFollets(dt, x, y, sol, total, aveugle() and min(bout - avance, PORTEE) or bout - avance, o * doute * B.db.traineeForce)
  end
  f:SetScript("OnUpdate", B.Garde("traînée", image))
  B.traineeEtat = function() return but, vue, n, pts, np, follets[1], follets end
  B.traineeBilan = function()
    if bilan.but < 20 then return end
    B.Note("traînée", ("visible %d %% de %d s, %d coupures"):format(bilan.vus / bilan.but * 100, bilan.but, bilan.coupes))
  end
end }
