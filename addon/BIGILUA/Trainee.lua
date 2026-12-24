local _, B = ...
-- Traînée de quête : une brume claire au sol, du personnage vers la prochaine étape.
-- Le jeu ne donne pas la caméra aux addons, mais il dit où un repère de carte apparaît à l'écran. La traînée pose donc son propre repère sur
-- le chemin, cinquante mètres devant, et en déduit l'orientation et l'inclinaison de la vue. Sans mesure sûre, rien n'est dessiné.
local connu = B.Connu
local cos, sin, tan, atan2, asin, sqrt, pi, abs, min, max, floor = math.cos, math.sin, math.tan, math.atan2, math.asin, math.sqrt, math.pi, math.abs, math.min, math.max, math.floor
local function lu(f, ...) if not f then return nil end local ok, v = pcall(f, ...) if ok and connu(v) then return v end end
local function cvar(n) return tonumber(lu(GetCVar, n)) end
local function hauteur(c, x, y) return BigiToolsNav and BigiToolsNav.ground and lu(BigiToolsNav.ground, c, x, y) or nil end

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
  local carte = lu(C_Map.GetBestMapForUnit, "player")
  if not carte or C_Map.CanSetUserWaypointOnMap and not lu(C_Map.CanSetUserWaypointOnMap, carte) then return end
  local ok, _, v = pcall(C_Map.GetMapPosFromWorldPos, c, CreateVector2D(x, y), carte)
  if not ok or not connu(v) or not v then return end
  local a, b = v:GetXY()
  if a <= 0 or a >= 1 or b <= 0 or b >= 1 then return end
  if not pin then local q = lu(C_SuperTrack.GetSuperTrackedQuestID) if q and q > 0 then visee = q end end
  nous = true
  local pris = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(carte, a, b))
  if pris then
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    pin = { carte = carte, a = a, b = b, c = c, depuis = GetTime() }
    pin.x, pin.y = monde(carte, a, b)
    if not pin.x then pin.x, pin.y = x, y end
    BIGILUA_DB.repereAuto = { carte = carte, a = a, b = b }
  end
  nous = false
end

-- Caméra -----------------------------------------------------------------------
-- incl : inclinaison en radians, positive vers le bas. ecart : angle entre la vue et le personnage. sur : la vue est connue.
local vue = { ecart = 0, sur = false }
B.vueMonde = vue
local PIVOT = { Tauren = 2.35, Orc = 1.85, Troll = 2, Scourge = 1.65, NightElf = 2, Dwarf = 1.55, Gnome = 1.25, Skyborne = 1.72 }
-- Le champ de vision du jeu est mesuré en diagonale d'un écran 16:9.
local function focale(h) return h / 2 / (tan((cvar("cameraFov") or 90) * pi / 360) * 9 / sqrt(337)) end
-- Vue qui place le point (gx, gy, gz), compté depuis les pieds, à l'écart (a, b) du centre de l'écran, en focales. Rend lacet, inclinaison.
local function resout(gx, gy, gz, a, b, d, pivot)
  local z = gz - pivot
  local q2, m = gx * gx + gy * gy + z * z, 1 + a * a + b * b
  local r = d * d - m * (d * d - q2)
  if r < 0 then return nil end
  local p = (d + sqrt(r)) / m
  local devant, droite, haut = p - d, a * p, b * p
  local n = sqrt(devant * devant + haut * haut)
  if n < 1 or abs(z / n) > 1 then return nil end
  local incl = atan2(haut, devant) - asin(z / n)
  return atan2(gy, gx) + atan2(droite, cos(incl) * devant + sin(incl) * haut), incl
end
local function tour(a) return (a + pi) % (2 * pi) - pi end
-- Lit la vue sur le repère. x, y : le personnage.
local function mesure(f, x, y, c, facing, zoom, pivot)
  if not C_Navigation or not pin or GetTime() - pin.depuis < .15 or lu(C_SuperTrack.IsSuperTrackingUserWaypoint) ~= true then return false end
  local n = lu(C_Navigation.GetFrame)
  if not n or lu(C_Navigation.WasClampedToScreen) ~= false then return false end
  local sx, sy = n:GetCenter()
  if not connu(sx) or not connu(sy) then return false end
  local e = n:GetEffectiveScale() / f:GetEffectiveScale()
  local k = focale(f:GetHeight())
  local a, b = (sx * e - f:GetWidth() / 2) / k, (sy * e - f:GetHeight() / 2) / k
  local gx, gy = pin.x - x, pin.y - y
  local plat = sqrt(gx * gx + gy * gy)
  if plat < 8 then return false end
  local s1, s2 = hauteur(c, x, y), hauteur(c, pin.x, pin.y)
  local lacet, incl
  if s1 and s2 then lacet, incl = resout(gx, gy, s2 - s1, a, b, zoom, pivot)
  else
    -- Sans relief connu : la distance du jeu donne la différence de hauteur, l'inclinaison déjà connue donne son sens.
    local d = lu(C_Navigation.GetDistance) or 0
    local h = d > plat and sqrt(d * d - plat * plat) or 0
    if h > plat * .7 then return false end
    lacet, incl = resout(gx, gy, h, a, b, zoom, pivot)
    if h > 1 then
      local l2, i2 = resout(gx, gy, -h, a, b, zoom, pivot)
      if i2 and (not incl or abs(i2 - (vue.incl or .35)) < abs(incl - (vue.incl or .35))) then lacet, incl = l2, i2 end
    end
  end
  if not incl or incl > 1.56 or incl < -1.56 then return false end
  vue.ecart, vue.incl, vue.sur, vue.d = tour(lacet - facing), incl, true, plat
  return true
end
-- Hors de vue du repère, la dernière mesure tient jusqu'au prochain mouvement de caméra.
local function bouge()
  return IsMouselooking and IsMouselooking() or IsMouseButtonDown and IsMouseButtonDown("LeftButton") and vue.prise or IsUsingGamepad and lu(IsUsingGamepad)
    or vue.ecart ~= 0 and abs(vue.ecart) > .02 and (cvar("cameraSmoothStyle") or 0) ~= 0 and (lu(GetUnitSpeed, "player") or 0) > 0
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
B.Projection = { prepare = prepare, projette = projette, resout = resout, focale = focale }

-- Destination ---------------------------------------------------------------------
-- Dans l'ordre : le guide suivi dans BigiUI, l'itinéraire de BigiTools, la quête visée, puis la quête suivie la plus proche.
local function placeQuete(id)
  local carte = lu(C_Map.GetBestMapForUnit, "player")
  if not carte then return nil end
  local x, y
  for _, q in ipairs(lu(C_QuestLog.GetQuestsOnMap, carte) or {}) do if q.questID == id and connu(q.x) and q.x > 0 then x, y = q.x, q.y end end
  if not x then return nil end
  return monde(carte, x, y)
end
local function donjon(id)
  local g = C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(id)
  return g and connu(g.tagID) and (g.tagID == 81 or g.tagID == 62) or false
end
local function quete()
  local id = B.QueteVisee()
  if id and C_QuestLog.GetLogIndexForQuestID(id) then return id end
  visee = nil
  local pres, loin = nil, math.huge
  for i = 1, C_QuestLog.GetNumQuestWatches() do
    local q = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
    if q and not donjon(q) then
      local ok, d, ici = pcall(C_QuestLog.GetDistanceSqToQuest, q)
      if ok and connu(d) and connu(ici) and ici and d < loin then pres, loin = q, d end
    end
  end
  return pres
end
-- Chemin à pied par les cartes de BigiTools, quand elles sont là. Le calcul avance par petits morceaux.
local travail
local function chemin(x, y, c, bx, by)
  local N = BigiToolsNav
  if not N or not N.job or InCombatLockdown() then return nil end
  local cle = floor(bx / 8) .. ":" .. floor(by / 8) .. ":" .. c
  if not travail or travail.cle ~= cle then travail = { cle = cle, essai = 0 } end
  local t = travail
  if t.loin and not t.job then t.pts, t.loin = nil, nil end
  if t.pts or t.job then return t.pts end
  local ici = GetTime()
  if ici < t.essai or (x - bx) ^ 2 + (y - by) ^ 2 < 400 or (x - bx) ^ 2 + (y - by) ^ 2 > 9e6 then return nil end
  t.essai = ici + 20
  -- Les cartes se chargent pendant l'écran de chargement, jamais en pleine partie : quinze mégaoctets figent l'image.
  if not BigiToolsNavData or not BigiToolsNavData[c] then return nil end
  local ok, j = pcall(N.job, c, x, y, bx, by, { horde = UnitFactionGroup("player") == "Horde", mapFrom = lu(C_Map.GetBestMapForUnit, "player") })
  t.job = ok and j or nil
  return nil
end
B.Chemin = chemin
local function avanceCalcul()
  local t = travail
  if not t or not t.job or InCombatLockdown() then return end
  local debut = debugprofilestop and debugprofilestop() or 0
  repeat
    local ok, w, p = pcall(t.job.step, t.job, 200)
    if not ok or w or p ~= "busy" then t.job = nil if ok and w then t.pts = w.pts end return end
  until not debugprofilestop or debugprofilestop() - debut > 2
end

B.CheminAvance = avanceCalcul
function B.CheminLoin(p) if travail and travail.pts == p then travail.loin = true end end

-- Dessin -----------------------------------------------------------------------------
local N, PAS, DEBUT = 46, .8, 2
B.modules[#B.modules + 1] = { "traînée", function()
  -- Reste d'une partie interrompue : le repère de la traînée s'enlève avant tout.
  local m, a, b = repereActuel()
  if m and BIGILUA_DB.repereAuto and estNotre(m, a, b) then C_Map.ClearUserWaypoint() end
  BIGILUA_DB.repereAuto = nil
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "SUPER_TRACKING_CHANGED", "PLAYER_LOGOUT", "USER_WAYPOINT_UPDATED", "PLAYER_ENTERING_WORLD" }) do pcall(e.RegisterEvent, e, n) end
  e:SetScript("OnEvent", B.Garde("repère de la traînée", function(_, n)
    if n == "PLAYER_LOGOUT" then retire() return end
    if n == "PLAYER_ENTERING_WORLD" then
      local _, _, _, c = UnitPosition("player")
      if BigiToolsNav and BigiToolsNav.ensure and (B.db.trainee and B.db.traineeQuete or BIGILUA_DB.guides and BIGILUA_DB.guides[B.CleProfil()] and BIGILUA_DB.guides[B.CleProfil()].guideCurrent) and connu(c) and c and not InCombatLockdown() then pcall(BigiToolsNav.ensure, c) end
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
  local bouffees = {}
  for i = 1, N do
    local b = { h = (i * 7919 % 97) / 97 }
    b.t = f:CreateTexture(nil, "BACKGROUND") b.t:SetTexture(B.IMG .. "fumee" .. (i % 2 + 1)) b.t:Hide()
    b.c = f:CreateTexture(nil, "BORDER") b.c:SetTexture(B.IMG .. "lueur") b.c:SetBlendMode("ADD") b.c:Hide()
    bouffees[i] = b
  end
  local n = 0
  local function vide() for i = 1, n do bouffees[i].t:Hide() bouffees[i].c:Hide() end n = 0 end
  -- Un glisser commencé sur le décor tourne la vue ; commencé sur une fenêtre, non.
  WorldFrame:HookScript("OnMouseDown", function(_, b) if b == "LeftButton" then vue.prise = true end end)
  WorldFrame:HookScript("OnMouseUp", function(_, b) if b == "LeftButton" then vue.prise = false end end)
  -- Une vue enregistrée ou les touches de caméra changent l'inclinaison sans la dire.
  for _, k in ipairs({ "SetView", "ResetView", "NextView", "PrevView", "MoveViewUpStart", "MoveViewDownStart", "MoveViewLeftStart", "MoveViewRightStart" }) do
    if _G[k] then hooksecurefunc(k, function() vue.sur = false end) end
  end

  local pivot, o, tic, but, t = 1.8, 0, 9, nil, 0
  local race = select(2, UnitRace("player"))
  -- Quelques fois par seconde : où aller, et par où.
  local function vise(x, y, c)
    but = nil
    pivot = (PIVOT[race] or 1.8) + (IsMounted and IsMounted() and .85 or 0)
    local g = B.Guides and B.Guides.But()
    if g and g.c == c then but = { pts = g.pts, x = g.x, y = g.y, loin = g.pts and 36 or 18, c = B.OR } return end
    local r = B.TraceBigiTools and B.TraceBigiTools()
    if r and r.c == c and #r.pts > 1 then
      local z = r.pts[#r.pts]
      but = { pts = r.pts, x = z[1], y = z[2], loin = 36, c = r.couleur or B.OR }
      return
    end
    -- Un repère posé par le joueur passe avant les quêtes. S'il ne le suit plus, la vue n'est pas mesurable et il n'est jamais remplacé : pas de traînée.
    local m, a, b = repereActuel()
    if m and not estNotre(m, a, b) then
      if lu(C_SuperTrack.IsSuperTrackingUserWaypoint) ~= true then return end
      local bx, by, bc = monde(m, a, b)
      if bx and bc == c then local p = chemin(x, y, c, bx, by) but = { pts = p, x = bx, y = by, loin = p and 36 or 18, c = { .4, .9, 1 } } end
    elseif B.db.traineeQuete then
      local id = quete()
      if not id then return end
      local bx, by, bc = placeQuete(id)
      if not bx or bc ~= c then return end
      local p = chemin(x, y, c, bx, by)
      but = { pts = p, x = bx, y = by, loin = p and 36 or 18, c = C_QuestLog.IsComplete(id) and B.OR or B.GLACE }
    end
  end
  -- Le chemin restant : du personnage au point le plus proche de l'itinéraire, puis la suite. Compté depuis l'arrivée, pour que la brume tienne au sol.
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
  local VUS = 90
  local function reste(x, y)
    local p = but.pts
    route = {}
    local apres = 0
    if p then
      local k, m, px, py = nil, math.huge, nil, nil
      local r = longueurs(p)
      for i = 2, #p do
        -- Le chemin est retrouvé : inutile de chercher deux cents mètres plus loin.
        if m < 25 and r[k] - r[i] > 200 then break end
        local ax, ay, dx, dy = p[i - 1][1], p[i - 1][2], p[i][1] - p[i - 1][1], p[i][2] - p[i - 1][2]
        local l = dx * dx + dy * dy
        local s = l > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / l)) or 0
        local d = (ax + dx * s - x) ^ 2 + (ay + dy * s - y) ^ 2
        if d < m then k, m, px, py = i, d, ax + dx * s, ay + dy * s end
      end
      if k and m < 900 then
        route[1] = { x, y }
        -- Rejoint l'itinéraire un peu plus loin que son point le plus proche, sans angle droit.
        local avance = sqrt(m)
        for i = k, #p do
          local l = sqrt((p[i][1] - px) ^ 2 + (p[i][2] - py) ^ 2)
          if avance <= l then
            local s = l > 0 and avance / l or 0
            route[2] = { px + (p[i][1] - px) * s, py + (p[i][2] - py) * s }
            -- Seule la partie proche est recopiée ; la suite ne compte que pour sa longueur.
            for j = i, #p do
              route[#route + 1] = p[j] apres = r[j]
              if r[i] - r[j] > VUS then break end
            end
            break
          end
          avance, px, py = avance - l, p[i][1], p[i][2]
        end
        if #route < 2 then route[2] = { but.x, but.y } end
      else
        B.CheminLoin(p)
      end
    end
    if #route < 2 then route[1], route[2] = { x, y }, { but.x, but.y } end
    -- Virages arrondis sur la partie visible : chaque angle est coupé deux fois.
    for _ = 1, 2 do
      local r, vus = { route[1] }, 0
      for i = 2, #route - 1 do
        local a, m, z = route[i - 1], route[i], route[i + 1]
        local l1, l2 = sqrt((m[1] - a[1]) ^ 2 + (m[2] - a[2]) ^ 2), sqrt((z[1] - m[1]) ^ 2 + (z[2] - m[2]) ^ 2)
        vus = vus + l1
        if vus > 70 or l1 < .5 or l2 < .5 then r[#r + 1] = m
        else
          local k1, k2 = min(.32, 5 / l1), min(.32, 5 / l2)
          r[#r + 1] = { m[1] + (a[1] - m[1]) * k1, m[2] + (a[2] - m[2]) * k1 }
          r[#r + 1] = { m[1] + (z[1] - m[1]) * k2, m[2] + (z[2] - m[2]) * k2 }
        end
      end
      r[#r + 1] = route[#route]
      route = r
    end
    route.suite = apres
    for i = 3, #route do route.suite = route.suite + sqrt((route[i][1] - route[i - 1][1]) ^ 2 + (route[i][2] - route[i - 1][2]) ^ 2) end
  end

  -- Le repère se tient sur le chemin, cinquante mètres devant, et n'avance que par bonds. Le repère du joueur sert tel quel.
  local function place(x, y, c, facing)
    local m, a, b = repereActuel()
    if m and not estNotre(m, a, b) then
      local jx, jy, jc = monde(m, a, b)
      if jx and jc == c then if not pin or pin.x ~= jx then pin = { x = jx, y = jy, c = c, depuis = GetTime(), joueur = true } end else pin = nil end
      return
    end
    if pin and pin.c == c then
      -- Le jeu cesse de suivre un repère atteint, ou quand il vise lui-même une quête.
      local suivi = lu(C_SuperTrack.GetSuperTrackedQuestID)
      local autre = C_SuperTrack.IsSuperTrackingAnything and lu(C_SuperTrack.IsSuperTrackingAnything) and not (suivi and suivi > 0) -- un point de carte choisi ailleurs reste suivi
      if lu(C_SuperTrack.IsSuperTrackingUserWaypoint) == false and not autre then nous = true pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) nous = false pin.depuis = GetTime() end
      -- La caméra l'a perdu de vue : il se repose devant le personnage, puis sur les côtés. Sa place ne sert qu'à mesurer.
      -- Après huit essais il retourne sur le chemin, et la recherche reprend cinq secondes plus tard.
      local essais, age = vue.essais or 0, GetTime() - pin.depuis
      if not vue.sur and essais == 8 then vue.essais, pin.vers = 9, nil
      elseif not vue.sur and essais > 8 and age > 5 then vue.essais = 0
      elseif not vue.sur and facing and age > .3 and essais < 8 then
        local a = facing + ({ 0, .8, -.8, pi })[essais % 4 + 1]
        vue.essais = essais + 1
        pose(c, x + cos(a) * 50, y + sin(a) * 50)
        if pin then pin.vers = but.x + but.y end
        return
      end
      local d = sqrt((pin.x - x) ^ 2 + (pin.y - y) ^ 2)
      if d > 24 and d < 75 and pin.vers == but.x + but.y then return end
    end
    local voulu, px, py = 50, x, y
    for i = 2, #route do
      local dx, dy = route[i][1] - route[i - 1][1], route[i][2] - route[i - 1][2]
      local l = sqrt(dx * dx + dy * dy)
      if voulu <= l then px, py = route[i - 1][1] + dx * voulu / l, route[i - 1][2] + dy * voulu / l break end
      voulu, px, py = voulu - l, route[i][1], route[i][2]
      -- Près du but, le repère se pose au-delà : atteint, il afficherait le message d'arrivée du jeu.
      if i == #route then
        local ux, uy = px - x, py - y
        local u = sqrt(ux * ux + uy * uy)
        if u < 1 then ux, uy, u = cos(facing or 0), sin(facing or 0), 1 end
        px, py = px + ux / u * voulu, py + uy / u * voulu
      end
    end
    pose(c, px, py)
    if pin then pin.vers = but.x + but.y end
  end

  local gabarit, refait = {}, 0
  local function image(_, dt)
    t = t + dt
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
    local zoom = lu(GetCameraZoom) or 0
    -- L'itinéraire est refait dix fois par seconde ; entre deux, seul son départ suit le personnage.
    refait = refait + dt
    local total = 0
    if but and InCombatLockdown() and o < .02 then vide() return end
    if but then
      if refait > .1 or tic == 0 or #route < 2 then refait = 0 reste(x, y) else route[1][1], route[1][2] = x, y end
      total = route.suite + sqrt((route[2][1] - x) ^ 2 + (route[2][2] - y) ^ 2)
    end
    if but and tic == 0 then place(x, y, c, facing) end
    if facing and pin then
      if mesure(f, x, y, c, facing, zoom, pivot) then vue.essais = 0
      -- Juste après une pose, le jeu n'a pas encore placé le repère : cela ne dit rien de la vue.
      elseif GetTime() - pin.depuis > .15 and bouge() then if vue.sur then vue.essais = 0 end vue.sur = false end
    end
    local bon = but and facing and total > 9 and vue.sur and vue.incl > .05 and zoom > 2.5 and not InCombatLockdown() and not IsIndoors() and not IsSwimming()
      and not (IsFlying and IsFlying()) and not B.Occupe() and (B.dialogueVu or 0) < .5
    o = B.Vers(o, bon and 1 or 0, dt, bon and 3 or 8)
    if o < .02 or not but or not facing or not vue.incl then vide() return end
    prepare(facing + vue.ecart, vue.incl, zoom, f:GetWidth(), f:GetHeight(), pivot)
    local sol = hauteur(c, x, y)
    local corps
    do
      local ax, ay, p = projette(0, 0, 0)
      local bx, by = projette(0, 0, pivot * 1.2)
      if ax and bx then corps = gabarit corps[1], corps[2], corps[3], corps[4], corps[5] = (ax + bx) / 2, (ay + by) / 2, .62 * cam.k / p, max(8, (by - ay) * .6), p + .3 end
    end
    local loin = min(but.loin, total - 2)
    local k, s, parcouru = 0, 2, 0
    local ax, ay = route[1][1], route[1][2]
    local bx, by = route[2][1], route[2][2]
    local l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    -- Les bouffées sont à des places fixes comptées depuis l'arrivée, et glissent vers elle.
    local d = (total - t * (B.db.anims and .9 or 0)) % PAS
    while d < loin and k < N do
      while d > parcouru + l and s < #route do
        parcouru, s, ax, ay = parcouru + l, s + 1, bx, by
        bx, by = route[s][1], route[s][2] l = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
      end
      if d > DEBUT and l > 0 then
        local a = max(0, min(1, (d - parcouru) / l))
        local wx, wy = ax + (bx - ax) * a, ay + (by - ay) * a
        local q = total - d
        local h = (floor(q / PAS + .5) * 37 % 101) / 101
        local onde = sin(q * .6 + t * .7) * .2 + (h - .5) * .34
        wx, wy = wx - (by - ay) / l * onde, wy + (bx - ax) / l * onde
        local z = 0
        if sol then z = (hauteur(c, wx, wy) or sol) - sol if abs(z) > d * .8 then z = 0 end end
        local px, py, p = projette(wx - x, wy - y, z + .16 + h * .12)
        if px and px > -80 and px < f:GetWidth() + 80 and py > -80 then
          k = k + 1
          local b = bouffees[k]
          local u = d / loin
          local fond = min(1, (d - DEBUT) / 2.2) * (1 - u * u) * o * B.db.traineeForce
          local g = cam.k / p
          -- La brume passe derrière le personnage : elle s'efface là où il la cacherait.
          if corps then
            local cx, cy = (px - corps[1]) / corps[3], (py - corps[2]) / corps[4]
            local r = cx * cx + cy * cy
            if r < 1.7 and p > corps[5] then fond = fond * max(.06, min(1, (r - .7))) end
          end
          local taille = g * (.9 + .55 * u + h * .25)
          b.t:SetSize(taille * 1.75, taille * (.62 + .5 * vue.incl)) b.t:SetPoint("CENTER", f, "BOTTOMLEFT", px, py)
          b.t:SetRotation(sin(t * .5 + h * 6.28) * .28) b.t:SetAlpha(fond * .46) b.t:Show()
          local r = but.c
          b.t:SetVertexColor(r[1] * .45 + .55, r[2] * .45 + .55, r[3] * .45 + .55)
          -- Une lumière remonte le chemin vers l'arrivée.
          local passe = B.db.anims and max(0, cos((d - t * 5.5) * 2 * pi / 11)) ^ 10 or .3
          b.c:SetSize(taille * .9, taille * .42) b.c:SetPoint("CENTER", f, "BOTTOMLEFT", px, py)
          b.c:SetVertexColor(r[1], r[2], r[3]) b.c:SetAlpha(fond * (.16 + .6 * passe)) b.c:Show()
        end
      end
      d = d + PAS
    end
    for i = k + 1, n do bouffees[i].t:Hide() bouffees[i].c:Hide() end
    n = k
  end
  f:SetScript("OnUpdate", B.Garde("traînée", image))
  B.traineeEtat = function() return but, vue, n end
end }
