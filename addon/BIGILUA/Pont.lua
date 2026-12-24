local _, B = ...
-- Raccord avec BigiTools et les autres addons. Contrat complet : docs/CONTRAT-BIGITOOLS.md (dépôt du projet).
-- Table globale BigiUI, présente dès le chargement, avant PLAYER_LOGIN :
--   BigiUI.api                    numéro du contrat : 1
--   BigiUI.CarteVisible()         "petite", "grande", ou nil si la carte BIGILUA est fermée
--   BigiUI.Trace(cle, trace)      dessine un itinéraire sur la carte BIGILUA ; sans « trace », l'enlève
--   BigiUI.MenuBigiTools(liste)   remplace la liste ouverte par le bouton « BigiTools » de la minicarte
-- Rien n'est écrit dans les réglages de BigiTools : ses propres fonctions sont appelées.
local traces, lieux, menu = {}, "", nil
local function nombre(v) return B.Connu(v) and type(v) == "number" end

BigiUI = { api = 1, version = C_AddOns.GetAddOnMetadata("BIGILUA", "Version") }
function BigiUI.CarteVisible()
  local V = B.VueCarte
  if not V or not V.cadre:IsVisible() then return nil end
  return B.CartePetite:IsShown() and "petite" or "grande"
end
-- trace = { c = continent, pts = { { nord, ouest }, … }, points = { nord, ouest, nord, ouest, … }, but = { nord, ouest, nom }, couleur = { r, v, b } }
-- Coordonnées du monde en yards, comme UnitPosition. « points », « but » et « couleur » sont facultatifs. cache = true : au sol seulement, pas sur la carte.
-- Renvoie true si l'itinéraire est accepté. Peut être appelée carte fermée : le tracé attend l'ouverture.
function BigiUI.Trace(cle, t)
  if cle == nil then return false end
  if t ~= nil and (type(t) ~= "table" or not nombre(t.c) or type(t.pts) ~= "table") then return false end
  -- Un guide suivi dans BigiUI : celui de BigiTools ne se dessine pas par-dessus.
  if cle == "bigitools" and t and B.Guides and B.Guides.Actif() then return true end
  traces[cle] = t and { c = t.c, pts = t.pts, points = t.points, but = t.but, couleur = t.couleur, cache = t.cache } or nil
  local V = B.VueCarte
  if V and V.Traces and V.cadre:IsVisible() then V.Traces() end
  return true
end
-- La traînée au sol suit le même itinéraire : elle le demande aussi carte fermée.
function BigiUI.VeutTrace() return B.db ~= nil and B.db.trainee == true end
-- La quête visée par le joueur, même quand la traînée occupe le repère du jeu.
function BigiUI.QueteVisee() return B.QueteVisee and B.QueteVisee() or nil end
function B.TraceBigiTools() return traces.bigitools end
function BigiUI.MenuBigiTools(liste) menu = type(liste) == "table" and liste or nil return true end

-- Le menu BigiTools. Chaque ligne : text, func, et coche() si elle s'allume et s'éteint.
function B.MenuBigiTools()
  if menu then return menu end
  if not BigiToolsDB then return nil end
  local l, C, D = {}, SlashCmdList, BigiToolsDB
  local function ligne(present, texte, action, coche) if present then l[#l + 1] = { text = texte, func = action, coche = coche } end end
  local function commande(s) return function() C.BIGITOOLS(s) end end
  local G = BigiToolsGuide
  ligne(BigiTools_Screen, "Question avec capture", function() BigiTools_Screen() end)
  ligne(BigiTools_ScreenDirect, "Capture sans question", function() BigiTools_ScreenDirect() end)
  ligne(C.BIGITOOLSGO and ChatFrameUtil and ChatFrameUtil.OpenChat, "Question sans capture", function() ChatFrameUtil.OpenChat("/bt ") end)
  ligne(G, "Flèche et consignes", function() G.Toggle() end, function() return not D.noGuide end)
  ligne(G, "Flèche seule", function() G.ArrowOnly(not D.guideArrowOnly) end, function() return D.guideArrowOnly end)
  ligne(G, "Recentrer la flèche", function() G.ResetPosition() end)
  ligne(C.BIGITOOLSGO, "Effacer le repère", function() C.BIGITOOLSGO("stop") end)
  ligne(C.BIGITOOLS, "Chemin sur la carte", commande("carte"), function() return not D.guideNoMapPath end)
  ligne(C.BIGITOOLS, "Chemin sur la minicarte", commande("minicarte"), function() return not D.guideNoMinimapPath end)
  ligne(C.BIGITOOLS, "Destination des vols", commande("vol"), function() return not D.noTaxiPath end)
  ligne(C.BIGITOOLS and BigiToolsRadar, "Radar de groupes", function() C.BIGITOOLS(D.noRadar and "radar on" or "radar off") end, function() return not D.noRadar end)
  ligne(BigiToolsTips, "Prix et conseils d'objet", function() BigiToolsTips.Toggle() end, function() return not D.noTips end)
  ligne(BigiToolsScreenButton, "Bouton longue-vue", commande("bouton"), function() return not D.screenBtnHidden end)
  ligne(C.BIGITOOLS, "État de la collecte", commande("etat"))
  ligne(BigiToolsOptions, "Réglages de BigiTools", function() BigiToolsOptions.Toggle() end)
  return #l > 0 and l or nil
end

-- Itinéraires sur la carte ----------------------------------------------------
B.modules[#B.modules + 1] = { "itinéraires", function()
  local V = B.VueCarte
  if not V then return end
  local couche = V.couches.trace
  local min, max = math.min, math.max
  local lignes, points, chemin = {}, {}, {}
  local PAS, MAXI, MAXPOINTS = 4, 500, 300 -- pixels entre deux sommets gardés ; lignes et points dessinés au plus
  local function ligne(i)
    local l = lignes[i]
    if not l then
      l = { couche:CreateLine(nil, "ARTWORK", nil, 1), couche:CreateLine(nil, "ARTWORK", nil, 2) }
      l[1]:SetThickness(7) l[1]:SetColorTexture(.02, .03, .04, .6)
      l[2]:SetThickness(3.5)
      lignes[i] = l
    end
    return l
  end
  -- Morceau visible du segment, dans un rectangle centré de demi-côtés w et h.
  local function coupe(ax, ay, bx, by, w, h)
    local dx, dy, t0, t1 = bx - ax, by - ay, 0, 1
    for i = 1, 4 do
      local p = i == 1 and -dx or i == 2 and dx or i == 3 and -dy or dy
      local q = i == 1 and ax + w or i == 2 and w - ax or i == 3 and ay + h or h - ay
      if p == 0 then if q < 0 then return end
      else
        local r = q / p
        if p < 0 then t0 = max(t0, r) else t1 = min(t1, r) end
        if t0 > t1 then return end
      end
    end
    return ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1
  end
  local function etale(t) -- du monde vers la carte, une fois par itinéraire
    t.v, t.vp = {}, {}
    for _, p in ipairs(t.pts) do
      if type(p) == "table" and nombre(p[1]) and nombre(p[2]) then local x, y = V.Metres(t.c, p[1], p[2]) if x then t.v[#t.v + 1] = { x, y } end end
    end
    for i = 1, #(t.points or {}) - 1, 2 do
      if nombre(t.points[i]) and nombre(t.points[i + 1]) then local x, y = V.Metres(t.c, t.points[i], t.points[i + 1]) if x then t.vp[#t.vp + 1] = { x, y } end end
    end
  end
  V.Traces = B.Garde("itinéraires", function()
    local n, k, total = 0, 0, 0
    if not V.plan and V.unite and B.db.carteChemin ~= false then
      local w, h, e = V.cadre:GetWidth() / 2 + 10, V.cadre:GetHeight() / 2 + 10, V.e
      for _, t in pairs(traces) do if not t.cache then
        if not t.v then etale(t) end
        local c, ax, ay = t.couleur or B.OR, nil, nil
        for i, p in ipairs(t.v) do
          local x, y = (p[1] - V.cx) * e, -(p[2] - V.cy) * e
          if not ax then ax, ay = x, y
          elseif i == #t.v or (x - ax) ^ 2 + (y - ay) ^ 2 >= PAS * PAS then
            local x1, y1, x2, y2 = coupe(ax, ay, x, y, w, h)
            if x1 and n < MAXI then
              n = n + 1
              local l = ligne(n)
              l[2]:SetColorTexture(c[1], c[2], c[3], .95)
              for j = 1, 2 do l[j]:SetStartPoint("CENTER", couche, x1, y1) l[j]:SetEndPoint("CENTER", couche, x2, y2) l[j]:Show() end
              local d = ((x2 - x1) ^ 2 + (y2 - y1) ^ 2) ^ .5
              chemin[n] = { x1, y1, x2, y2, d } total = total + d
            end
            ax, ay = x, y
          end
        end
        for _, p in ipairs(e > 3 and t.vp or {}) do
          local x, y = (p[1] - V.cx) * e, -(p[2] - V.cy) * e
          if math.abs(x) < w and math.abs(y) < h and k < MAXPOINTS then
            k = k + 1
            local d = points[k]
            if not d then d = B.Image(couche, "rond", 8, "ARTWORK") d:SetVertexColor(1, .45, .38) d:SetAlpha(.9) points[k] = d end
            d:SetPoint("CENTER", couche, "CENTER", x, y) d:Show()
          end
        end
      end end
    end
    for i = n + 1, #lignes do lignes[i][1]:Hide() lignes[i][2]:Hide() end
    for i = k + 1, #points do points[i]:Hide() end
    chemin.n, chemin.total = n, total
    -- La destination est un point de la carte comme les autres : il n'est refait que si elle change.
    local l = {}
    for cle, t in pairs(traces) do if t.but and not t.cache then l[#l + 1] = tostring(cle) .. tostring(t.but[1]) .. tostring(t.but[2]) .. tostring(t.but[3]) end end
    l = table.concat(l, "|")
    if l ~= lieux then lieux = l V.Rebatit() end
  end)
  function V.Destinations()
    local l = {}
    for _, t in pairs(B.db.carteChemin ~= false and traces or {}) do
      local b = not t.cache and t.but
      if type(b) == "table" and nombre(b[1]) and nombre(b[2]) then
        local x, y = V.Metres(t.c, b[1], b[2])
        if x then l[#l + 1] = { x = x, y = y, nom = b[3] or "Destination", icone = "epingle", c = t.couleur or B.OR, plein = true, vif = true, rang = 4, lignes = { "Étape du guide" } } end
      end
    end
    return l
  end
  -- Une lumière parcourt le chemin visible, du départ vers l'arrivée.
  local feu = B.Lumiere(couche, "lueur", 34, 34, { 1, .93, .7 }, 1, "OVERLAY") feu:Hide()
  local t = 0
  couche:SetScript("OnUpdate", B.Garde("lumière de l'itinéraire", function(_, dt)
    local total = chemin.total or 0
    if not B.db.anims or total < 30 then feu:Hide() return end
    t = (t + dt / max(1.4, total / 420)) % 1
    local reste = t * total
    for i = 1, chemin.n do
      local s = chemin[i]
      if reste <= s[5] then
        local k = s[5] > 0 and reste / s[5] or 0
        feu:SetPoint("CENTER", couche, "CENTER", s[1] + (s[3] - s[1]) * k, s[2] + (s[4] - s[2]) * k)
        feu:SetAlpha(math.sin(math.pi * t)) feu:Show()
        return
      end
      reste = reste - s[5]
    end
  end))
end }

-- Fenêtres de BigiTools à l'apparence de BIGILUA --------------------------------
B.modules[#B.modules + 1] = { "apparence de BigiTools", function()
  local faites = {}
  local function habille()
    if not B.HabilleFenetre then return end
    for _, nom in ipairs({ "BigiToolsOptionsFrame", "BigiToolsAskFrame", "BigiToolsRadarAlert", "BigiToolsReminderFrame", "BigiToolsMarkButton" }) do
      local w = _G[nom]
      if w and not faites[nom] and not (InCombatLockdown() and nom == "BigiToolsMarkButton") then
        faites[nom] = true
        if w.SetBackdrop then w:SetBackdrop(nil) end
        B.HabilleFenetre(nom)
      end
    end
  end
  C_Timer.After(0, B.Garde("apparence de BigiTools", habille)) -- une fois tous les modules lancés
  C_Timer.After(9, B.Garde("apparence de BigiTools", habille)) -- le rappel des mises à jour se crée huit secondes après l'entrée en jeu
end }
