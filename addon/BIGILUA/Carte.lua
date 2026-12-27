local _, B = ...
-- Carte du monde : une seule surface, du monde entier jusqu'aux grottes. Les images sont celles du client, assemblées ici.
-- Deux formats : une petite fenêtre qui laisse jouer, et un grand écran. La carte du jeu reste accessible.
-- Repère : celui de la carte d'Azeroth (947), 1002 sur 668. « e » : pixels par unité.
local W, H, MONDE, SOL = 1002, 668, 947, 533.33333
local EMAX = 190
local VILLES = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
local CONTINENT = { [0] = 1415, [1] = 1414 }
local OR, GRIS = { 1, .82, .36 }, { .7, .76, .8 }
local floor, max, min, abs, exp, log = math.floor, math.max, math.min, math.abs, math.exp, math.log
local function lisse(x) if x <= 0 then return 0 elseif x >= 1 then return 1 end return x * x * (3 - 2 * x) end
local function sur(f, ...) local ok, a, b, c, d = pcall(f, ...) if ok then return a, b, c, d end end
local function pli(s) return (s or ""):lower():gsub("é", "e"):gsub("è", "e"):gsub("ê", "e"):gsub("à", "a"):gsub("â", "a"):gsub("î", "i"):gsub("ô", "o"):gsub("û", "u"):gsub("ç", "c"):gsub("’", "'"):gsub("É", "e"):gsub("Î", "i"):gsub("Ê", "e") end

B.ModuleFenetre("carte", function()
  local G = B.GLACE
  local R, zones, metres = {}, {}, {}
  local V = { cx = W / 2, cy = H / 2, e = 2, be = 2, suit = true, pions = {}, lots = {} }
  B.VueCarte = V
  local quetes, poseTout, rebatit, choisie = {}, nil, nil, nil
  local petite, grande, panneau

  -- Géographie -----------------------------------------------------------------
  local function geographie()
    if #zones > 0 then return true end
    for _, m in ipairs(C_Map.GetMapChildrenInfo(MONDE, nil, true) or {}) do
      if m.mapType == Enum.UIMapType.Zone or m.mapType == Enum.UIMapType.Continent then
        local a, b, c, d = C_Map.GetMapRectOnMap(m.mapID, MONDE)
        if a and b > a and d > c then
          R[m.mapID] = { a * W, c * H, b * W, d * H }
          if m.mapType == Enum.UIMapType.Zone then zones[#zones + 1] = { id = m.mapID, nom = m.name, ville = VILLES[m.mapID], r = R[m.mapID] } end
        end
      end
    end
    -- Les grandes zones d'abord : les petites se posent dessus.
    table.sort(zones, function(a, b) if (a.ville or false) ~= (b.ville or false) then return not a.ville end return (a.r[3] - a.r[1]) > (b.r[3] - b.r[1]) end)
    for c, m in pairs(CONTINENT) do
      local _, p = C_Map.GetWorldPosFromMapPos(m, CreateVector2D(0, 0))
      local _, q = C_Map.GetWorldPosFromMapPos(m, CreateVector2D(1, 1))
      if p and q and R[m] then
        local n0, o0 = p:GetXY() local n1, o1 = q:GetXY()
        metres[c] = { n0, o0, n1, o1, R[m] }
        V.unite = (R[m][3] - R[m][1]) / abs(o1 - o0) -- unités par mètre
      end
    end
    B.Note("carte", #zones .. " zones placées" .. (metres[0] and metres[1] and "" or ", mètres du monde absents"))
    return #zones > 0
  end
  -- Mètres du monde (nord, ouest) vers le repère de la carte.
  local function placeMetres(c, nord, ouest)
    local m = metres[c]
    if not m then return end
    local r = m[5]
    return r[1] + (m[2] - ouest) / (m[2] - m[4]) * (r[3] - r[1]), r[2] + (m[1] - nord) / (m[1] - m[3]) * (r[4] - r[2])
  end
  V.Metres = placeMetres
  local function placeCarte(id, x, y) local r = id == MONDE and { 0, 0, W, H } or R[id] if r then return r[1] + x * (r[3] - r[1]), r[2] + y * (r[4] - r[2]) end end
  local function dansCarte(id, x, y) local r = R[id] if r then return (x - r[1]) / (r[3] - r[1]), (y - r[2]) / (r[4] - r[2]) end end
  local function zoneSous(x, y)
    local info = sur(C_Map.GetMapInfoAtPosition, MONDE, x / W, y / H)
    for _, m in pairs(CONTINENT) do
      if info and info.mapType == Enum.UIMapType.Zone then break end
      local a, b = dansCarte(m, x, y)
      if a and a > 0 and a < 1 and b > 0 and b < 1 then info = sur(C_Map.GetMapInfoAtPosition, m, a, b) end
    end
    if info and R[info.mapID] and info.mapType == Enum.UIMapType.Zone then return info.mapID, info.name end
  end
  -- Position d'un joueur, dans le repère de la carte. Le jeu la refuse en donjon.
  local function ou(unite)
    local m = sur(C_Map.GetBestMapForUnit, unite)
    if not B.Connu(m) then m = nil end
    local l = { m }
    local i = m and C_Map.GetMapInfo(m)
    if i then l[#l + 1] = i.parentMapID end
    l[#l + 1] = 1414 l[#l + 1] = 1415
    for _, k in ipairs(l) do
      local p = (R[k] or k == m) and sur(C_Map.GetPlayerMapPosition, k, unite)
      if p then
        local x, y = p:GetXY()
        if B.Connu(x) and B.Connu(y) and (x ~= 0 or y ~= 0) then
          if R[k] then local a, b = placeCarte(k, x, y) return a, b, m elseif V.plan and V.plan.id == k then return x * W, y * H, m end
        end
      end
    end
    return nil, nil, m
  end

  -- La vue ---------------------------------------------------------------------
  local vue = CreateFrame("Frame", nil, UIParent)
  V.cadre = vue
  vue:Hide() vue:SetClipsChildren(true) vue:EnableMouse(true) vue:EnableMouseWheel(true)
  local function plan(n) local c = CreateFrame("Frame", nil, vue) c:SetAllPoints() c:EnableMouse(false) c.rang = n return c end
  -- Chaque couche de dessins occupe deux niveaux : le sien et celui de ses feuilles. À niveau égal, le jeu choisit l'ordre lui-même.
  local C = { fond = plan(0), monde = plan(1), nuit = plan(3), base = plan(4), pieces = plan(6), sol = plan(8), villes = plan(9), grottes = plan(11), plan = plan(13), trace = plan(15), voile = plan(17), noms = plan(18), pions = plan(20), moi = plan(26) }
  local function niveaux() local n = vue:GetFrameLevel() for _, c in pairs(C) do c:SetFrameLevel(n + 1 + c.rang) end if V.feuilles then for _, f in ipairs(V.feuilles) do f:SetFrameLevel(f:GetParent():GetFrameLevel() + 1) end end end
  B.Aplat(C.fond, .055, .085, .105, 1)
  local nuit = B.Aplat(C.nuit, .03, .055, .075, 1) nuit:SetAlpha(0)
  -- Une feuille : une carte entière dans ses propres pixels. Déplacer la vue ne touche que son échelle et son coin.
  local feuilles = {}
  V.feuilles, V.couches = feuilles, C
  local function feuille(couche, r, lw, lh)
    local f = CreateFrame("Frame", nil, couche)
    f:SetSize(lw, lh) f:EnableMouse(false) f:SetFrameLevel(couche:GetFrameLevel() + 1) f:Hide()
    f.r, f.lw, f.lh, f.op = r, lw, lh, 0
    feuilles[#feuilles + 1] = f
    return f
  end
  local function net(t) if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) t:SetTexelSnappingBias(0) end end
  local function puissance(n) local p = 16 while p < n do p = p * 2 end return p end
  -- Pose les images d'un dessin, rangées par lignes. « serre » : la dernière image d'une ligne n'a que la place utile.
  local function images(f, ids, x, y, lw, lh, sous, masque, serre)
    local out, nx = {}, math.ceil(lw / 256)
    for i, id in ipairs(ids) do
      local c, l = (i - 1) % nx, floor((i - 1) / nx)
      local w, h = min(256, lw - c * 256), min(256, lh - l * 256)
      if w > 0 and h > 0 then
        local t = f:CreateTexture(nil, "ARTWORK", nil, sous or 0)
        t:SetTexture(id, "CLAMP", "CLAMP", "TRILINEAR") net(t)
        t:SetTexCoord(0, w / (serre and puissance(w) or 256), 0, h / (serre and puissance(h) or 256))
        t:SetSize(w, h) t:SetPoint("TOPLEFT", x + c * 256, -(y + l * 256))
        if masque then B.Decoupe(t, masque) end
        out[#out + 1] = t
      end
    end
    return out
  end
  local function teinte(ts, r, g, b, gris) for _, t in ipairs(ts) do t:SetVertexColor(r, g, b) t:SetDesaturation(gris or 0) end end
  local function contour(f, nom)
    local m = f:CreateMaskTexture() B.ImageMasque(m, [[Interface\AddOns\BIGILUA\Zones\]] .. nom, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") m:SetAllPoints(f)
    return m
  end
  local function couche(m) local l = sur(C_Map.GetMapArtLayers, m) l = l and l[1] return l and l.layerWidth or W, l and l.layerHeight or H end
  local ciel
  local function dessineMonde()
    if ciel then return end
    ciel = feuille(C.monde, { 0, 0, W, H }, couche(MONDE))
    teinte(images(ciel, C_Map.GetMapArtLayerTextures(MONDE, 1) or {}, 0, 0, ciel.lw, ciel.lh, 0, contour(ciel, "zbord")), .9, .95, 1, .12)
  end
  -- Morceaux de zone : clairs s'ils sont explorés, sombres sinon.
  local function morceaux(z)
    local vus = {}
    for _, p in ipairs(sur(C_MapExplorationInfo.GetExploredMapTextures, z.id) or {}) do vus[p.textureWidth .. ":" .. p.textureHeight .. ":" .. p.offsetX .. ":" .. p.offsetY] = p end
    local l = {}
    for _, p in ipairs(B.CartePieces[sur(C_Map.GetMapArtID, z.id) or 0] or {}) do local k = p[1] .. ":" .. p[2] .. ":" .. p[3] .. ":" .. p[4] l[#l + 1] = { k, p[1], p[2], p[3], p[4], p[5], vus[k] ~= nil } vus[k] = nil end
    for k, p in pairs(vus) do l[#l + 1] = { k, p.textureWidth, p.textureHeight, p.offsetX, p.offsetY, p.fileDataIDs, true } end
    return l
  end
  local function exploration(z)
    if not z.haut then return end
    for _, p in ipairs(morceaux(z)) do
      local d = z.pieces[p[1]]
      if not d then d = images(z.haut, p[6], p[4], p[5], p[2], p[3], 0, z.masque, true) z.pieces[p[1]] = d end
      if p[7] then teinte(d, .94, .97, 1, .06) else teinte(d, .5, .55, .6, .45) end
      -- L'exploré passe au-dessus : ses bords fondus couvrent le bord droit des morceaux inconnus.
      for _, t in ipairs(d) do t:SetDrawLayer("ARTWORK", p[7] and 1 or 0) t:SetShown(p[7] or B.db.carteInconnu ~= false) end
    end
  end
  local function dessineZone(z)
    if z.bas then return end
    local lw, lh = couche(z.id)
    z.bas = feuille(z.ville and C.villes or C.base, z.r, lw, lh)
    local nom = B.CarteContours[z.id] and "z" .. z.id or "zbord"
    teinte(images(z.bas, C_Map.GetMapArtLayerTextures(z.id, 1) or {}, 0, 0, lw, lh, 0, contour(z.bas, nom)), .84, .9, .96, .22)
    if z.ville then return end
    z.haut, z.pieces = feuille(C.pieces, z.r, lw, lh), {}
    z.masque = contour(z.haut, nom)
    exploration(z)
  end
  -- Vue du ciel : les tuiles de la minicarte du jeu, posées à leur place.
  local tuiles, libres = {}, {}
  -- Large sans tuile : fond de la couleur de l'océan, sinon l'ancien dessin de la zone y apparaît en carré gris.
  local large = C.sol:CreateTexture(nil, "BACKGROUND") large:SetTexture(B.BLANC) large:SetVertexColor(.022, .027, .03) large:SetAllPoints(vue)
  local function sol(op)
    local garde = {}
    if op > 0 then
      local vw, vh = vue:GetWidth() / 2 / V.e, vue:GetHeight() / 2 / V.e
      for c, m in pairs(metres) do
        -- Coin nord-ouest de la tuile 0,0 du continent, puis taille d'une tuile en largeur et en hauteur.
        -- Kalimdor et les Royaumes de l'est n'ont pas la même échelle : avec celle de l'autre, l'erreur s'ajoute de tuile en tuile et atteint cent mètres.
        local x0, y0 = placeMetres(c, 32 * SOL, 32 * SOL)
        local x1, y1 = placeMetres(c, -32 * SOL, -32 * SOL)
        local pas, haut = (x1 - x0) / 64, (y1 - y0) / 64
        for x = max(0, floor((V.cx - vw - x0) / pas)), min(63, floor((V.cx + vw - x0) / pas)) do
          for y = max(0, floor((V.cy - vh - y0) / haut)), min(63, floor((V.cy + vh - y0) / haut)) do
            local id = B.CarteSol[c][x * 64 + y]
            if id then
              local k = c * 4096 + x * 64 + y
              local t = tuiles[k] or table.remove(libres)
              if not t then t = C.sol:CreateTexture(nil, "ARTWORK") net(t) t:SetVertexColor(1, 1, 1) end
              if not tuiles[k] then t:SetTexture(id, "CLAMP", "CLAMP", "TRILINEAR") tuiles[k] = t t:Show() end
              garde[k] = true
              t:SetSize(pas * V.e, haut * V.e)
              t:ClearAllPoints() t:SetPoint("TOPLEFT", vue, "CENTER", (x0 + x * pas - V.cx) * V.e, -(y0 + y * haut - V.cy) * V.e)
            end
          end
        end
      end
    end
    for k, t in pairs(tuiles) do if not garde[k] then t:Hide() tuiles[k] = nil libres[#libres + 1] = t end end
    C.sol:SetAlpha(op) C.sol:SetShown(op > 0)
    -- Contrôle noté au journal, une fois par session : tuiles demandées, images réellement chargées, niveaux.
    if op >= 1 and not V.controle then
      V.controle = true
      C_Timer.After(2, B.Garde("contrôle du relief", function()
        local n, pretes = 0, 0
        for _, t in pairs(tuiles) do n = n + 1 if t.IsObjectLoaded and t:IsObjectLoaded() then pretes = pretes + 1 end end
        B.Note("relief", ("%d tuiles, %d chargées, zoom %.1f, niveaux %d sur %d"):format(n, pretes, V.e, C.sol:GetFrameLevel(), C.pieces:GetFrameLevel() + 1))
      end))
    end
  end
  -- Grottes : d'abord celles qui ont leur propre dessin, puis celles dessinées comme sur la minicarte.
  local grottes = {}
  local function chercheGrottes()
    if #grottes > 0 then return end
    for i, g in ipairs(B.CarteMini) do
      local a, b = placeMetres(g[1], g[4], g[5]) local c, d = placeMetres(g[1], g[2], g[3])
      if a and c > a then grottes[#grottes + 1] = { r = { a, b, c, d }, p = g[6], c = g[1] } end
    end
    for i, g in ipairs(B.CarteGrottes) do
      local a, b = placeMetres(g[1], g[2], g[3]) local c, d = placeMetres(g[1], g[4], g[5])
      if a and c > a then grottes[#grottes + 1] = { r = { a, b, c, d }, nom = g[6], t = g[8] } end
    end
  end
  local function dessineGrotte(g)
    if g.f then return end
    if g.t then
      g.f = feuille(C.grottes, g.r, W, H)
      teinte(images(g.f, g.t, 0, 0, W, H, 0, contour(g.f, "zbord")), .95, .97, 1, .08)
      return
    end
    local m = metres[g.c]
    local k = (m[5][3] - m[5][1]) / abs(m[4] - m[2])
    local w, h = (g.r[3] - g.r[1]) / k, (g.r[4] - g.r[2]) / k
    g.f = feuille(C.grottes, g.r, w, h)
    local n = #g.p / 7
    for i = 1, n do
      local j = (i - 1) * 7
      local x, y = placeMetres(g.c, g.p[j + 2], g.p[j + 3])
      local c = g.p[j + 4]
      local t = g.f:CreateTexture(nil, "ARTWORK", nil, min(7, floor((i - 1) * 16 / n) - 8))
      t:SetTexture(g.p[j + 1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "TRILINEAR") net(t)
      t:SetTexCoord(0, g.p[j + 6], g.p[j + 7], 1) t:SetRotation(g.p[j + 5])
      t:SetSize(c, c) t:SetPoint("CENTER", g.f, "TOPLEFT", (x - g.r[1]) / k, -(y - g.r[2]) / k)
    end
  end
  -- Contours fondus de la vue, et dégradés sous les textes.
  local bords = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", "VERTICAL" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "VERTICAL" } }) do
    local t = C.voile:CreateTexture(nil, "OVERLAY") t:SetTexture(B.BLANC) t:SetPoint(p[1]) t:SetPoint(p[2]) t:SetHeight(70)
    local plein, vide = CreateColor(.02, .03, .042, .88), CreateColor(.02, .03, .042, 0)
    t:SetGradient(p[3], i == 1 and vide or plein, i == 1 and plein or vide)
    bords[i] = t
  end

  -- Pions ----------------------------------------------------------------------
  local reserve = {}
  local survole
  local function bulle(b)
    local p = b.p
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine(p.nom or "", 1, 1, 1)
    for _, l in ipairs(type(p.lignes) == "function" and p.lignes() or p.lignes or {}) do GameTooltip:AddLine(l, .82, .88, .91) end
    if p.aide then GameTooltip:AddLine(p.aide, .56, .72, .78) end
    GameTooltip:Show()
  end
  local function pion(i)
    local b = reserve[i]
    if b then return b end
    b = CreateFrame("Button", nil, C.pions)
    b:SetSize(26, 26) b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.c = CreateFrame("Frame", nil, b) b.c:SetSize(26, 26) b.c:SetPoint("CENTER")
    b.halo = B.Lumiere(b.c, "lueur", 70, 70, G, .5, "BACKGROUND") b.halo:SetPoint("CENTER") b.halo:SetAlpha(0)
    b.fond = B.Image(b.c, "rond", 24, "BORDER") b.fond:SetPoint("CENTER")
    b.cercle = B.Image(b.c, "orbite", 27, "ARTWORK") b.cercle:SetPoint("CENTER")
    b.i = B.Image(b.c, "epingle", 14, "OVERLAY") b.i:SetPoint("CENTER")
    b.t = B.Texte(b.c, 14, "CENTER", "SemiBold") b.t:SetPoint("CENTER") b.t:SetShadowColor(0, 0, 0, 0)
    local function loupe(_, v) b.c:SetScale(max(.5, 1 + .3 * v)) end
    b:SetScript("OnEnter", function() survole = b B.Ressort(b, "m_z", 1, loupe, 420, 20) bulle(b) end)
    b:SetScript("OnLeave", function() if survole == b then survole = nil end B.Ressort(b, "m_z", 0, loupe, 300, 24) GameTooltip:Hide() end)
    b:SetScript("OnClick", function(_, k) if k == "RightButton" then if b.p.droit then b.p.droit() end elseif b.p.clic then b.p.clic() end end)
    b:EnableMouseWheel(true) b:SetScript("OnMouseWheel", function(_, s) V.Roule(s) end)
    reserve[i] = b
    return b
  end
  -- p : x, y, nom, lignes, icone ou lettre, c (couleur), plein, mini / maxi (pixels par unité), clic, droit
  local function pose(p) V.pions[#V.pions + 1] = p end
  local function habille()
    for i, p in ipairs(V.pions) do
      local b = pion(i)
      b.p, p.b = p, b
      local c = p.c or G
      b.fond:SetVertexColor(p.plein and c[1] or .03, p.plein and c[2] or .045, p.plein and c[3] or .062, .94)
      b.cercle:SetVertexColor(c[1], c[2], c[3])
      b.i:SetShown(p.icone ~= nil) if p.icone then b.i:SetTexture(B.IMG .. p.icone) b.i:SetVertexColor(p.plein and .04 or c[1], p.plein and .05 or c[2], p.plein and .06 or c[3]) end
      b.t:SetText(p.lettre or "") if p.plein then b.t:SetTextColor(.05, .05, .06) else b.t:SetTextColor(c[1], c[2], c[3]) end
      b.halo:SetVertexColor(c[1], c[2], c[3]) b.halo:SetAlpha(p.vif and .6 or 0)
      b:SetFrameLevel(C.pions:GetFrameLevel() + (p.rang or 1))
    end
    for i = #V.pions + 1, #reserve do reserve[i]:Hide() reserve[i].p = nil end
  end
  local function filtre(cle) return B.db["carte" .. cle] ~= false end
  local function niveauLieu(n) local moi = UnitLevel("player") if moi < n[1] - 2 then return { 1, .45, .4 } elseif moi < n[1] then return { 1, .7, .36 } elseif moi > n[2] then return GRIS end return { .62, .9, .52 } end
  -- Quêtes du journal, avec leur place quand le jeu la donne.
  local function lisQuetes()
    local places, l = {}, {}
    for _, z in ipairs(zones) do
      for _, q in ipairs(not z.ville and sur(C_QuestLog.GetQuestsOnMap, z.id) or {}) do
        if B.Connu(q.x) and q.x > 0 and not places[q.questID] then local x, y = placeCarte(z.id, q.x, q.y) places[q.questID] = { x, y, z.id } end
      end
    end
    local titre
    for i = 1, (C_QuestLog.GetNumQuestLogEntries()) do
      local q = C_QuestLog.GetInfo(i)
      if q and q.isHeader then titre = q.title
      elseif q and not q.isHidden and not q.isTask then
        local p = places[q.questID]
        if not p and C_QuestLog.GetNextWaypoint then local m, x, y = sur(C_QuestLog.GetNextWaypoint, q.questID) if m and R[m] and B.Connu(x) and x then local a, b = placeCarte(m, x, y) p = { a, b, m } end end
        l[#l + 1] = { id = q.questID, nom = q.title, niv = q.level or C_QuestLog.GetQuestDifficultyLevel(q.questID), groupe = titre, prete = C_QuestLog.IsComplete(q.questID), p = p, index = i }
      end
    end
    -- Celles qui ont une place d'abord : leur numéro se lit sur la carte.
    local n = 0
    for _, q in ipairs(l) do if q.p then n = n + 1 q.n = n end end
    return l
  end
  local function objectifs(q) local l = {} for _, o in ipairs(C_QuestLog.GetQuestObjectives(q.id) or {}) do l[#l + 1] = (o.finished and "|cff8edc9a" or "") .. (o.text or "") .. (o.finished and "|r" or "") end if q.prete and #l == 0 then l[1] = "À rendre" end return l end
  local function choisit(q, va)
    choisie = q.id
    B.ViseQuete(q.id)
    if va and q.p and V.plan then V.Plan() end
    if va and q.p then V.Va(q.p[1], q.p[2], max(V.e, 14)) end
    rebatit()
  end
  local function repere(x, y)
    local m = zoneSous(x, y)
    if not m or not C_Map.CanSetUserWaypointOnMap(m) then return end
    local a, b = dansCarte(m, x, y)
    B.VaVers(m, a, b)
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
  end
  local function lesPions()
    V.pions = {}
    if V.plan then return habille() end
    if filtre("Donjons") then
      for _, d in ipairs(B.CarteLieux) do
        local x, y
        if d.carte then x, y = placeCarte(d.carte, d.x, d.y) else x, y = placeMetres(d.c, d.x, d.y) end
        if x then
          local premier, raid = d.l[1], true
          for _, i in ipairs(d.l) do if not i[4] then raid = false end end
          local n = { 99, 0 } for _, i in ipairs(d.l) do n[1], n[2] = min(n[1], i[5] > 0 and i[5] or 99), max(n[2], i[6]) end
          pose({ x = x, y = y, nom = #d.l == 1 and premier[2] or "Entrées de donjons", icone = "porte", c = raid and { .86, .62, 1 } or { .52, .8, 1 }, mini = 3, rang = 2,
            lignes = function() local l = {} for _, i in ipairs(d.l) do l[#l + 1] = (#d.l > 1 and i[2] .. "   " or "") .. (i[4] and "Raid" or "Donjon") .. (i[5] > 0 and "   niveau " .. i[5] .. (i[6] > i[5] and " à " .. i[6] or "") or "") end return l end,
            aide = B.CarteDonjons[premier[1]] and "Clic : voir le plan" or nil, clic = function() V.Plan(d.l) end })
        end
      end
    end
    if filtre("Vols") then
      local vus = {}
      for _, z in ipairs(zones) do
        for _, n in ipairs(not z.ville and sur(C_TaxiMap.GetTaxiNodesForMap, z.id) or {}) do
          local f = n.faction
          local moi = UnitFactionGroup("player") == "Horde" and Enum.FlightPathFaction.Horde or Enum.FlightPathFaction.Alliance
          local a, b = n.position:GetXY()
          if not vus[n.nodeID] and a > 0 and a < 1 and b > 0 and b < 1 and (type(f) ~= "number" or type(moi) ~= "number" or f == 0 or f == moi) then
            vus[n.nodeID] = true
            local x, y = placeCarte(z.id, a, b)
            pose({ x = x, y = y, nom = n.name, icone = "oiseau", c = n.isUndiscovered and GRIS or { .66, .92, .6 }, mini = 5, lignes = { n.isUndiscovered and "Maître de vol, pas encore visité" or "Maître de vol" } })
          end
        end
      end
      for _, t in ipairs(B.CarteTransports) do
        local x, y = placeMetres(t[2], t[3], t[4])
        local a, b = placeMetres(t[5], t[6], t[7])
        if x and a and (t[8] == "" or t[8] == UnitFactionGroup("player")) then
          local _, dest = zoneSous(a, b)
          pose({ x = x, y = y, nom = t[1] == "zeppelin" and "Zeppelin" or "Bateau", icone = "bateau", c = { .6, .84, .95 }, mini = 7, lignes = dest and { "Vers " .. dest } or nil, aide = "Clic : voir l'arrivée", clic = function() V.Va(a, b, V.be) end })
        end
      end
    end
    for _, z in ipairs(zones) do
      for _, id in ipairs(not z.ville and sur(C_AreaPoiInfo.GetAreaPOIForMap, z.id) or {}) do
        local i = sur(C_AreaPoiInfo.GetAreaPOIInfo, z.id, id)
        if i and i.position and i.name and i.name ~= "" then local a, b = i.position:GetXY() local x, y = placeCarte(z.id, a, b) pose({ x = x, y = y, nom = i.name, icone = "point", c = GRIS, mini = 9, lignes = i.description and i.description ~= "" and { i.description } or nil }) end
      end
    end
    quetes = lisQuetes()
    if filtre("Quetes") then
      for _, z in ipairs(zones) do
        for _, q in ipairs(not z.ville and C_QuestLine and sur(C_QuestLine.GetAvailableQuestLines, z.id) or {}) do
          if not q.isHidden and B.Connu(q.x) and q.x and q.x > 0 then local x, y = placeCarte(z.id, q.x, q.y) pose({ x = x, y = y, nom = q.questName, lettre = "!", c = OR, mini = 4, rang = 3, lignes = { "Quête disponible" } }) end
        end
      end
      for _, q in ipairs(quetes) do
        if q.p then
          local la = q.id == choisie
          pose({ x = q.p[1], y = q.p[2], nom = q.nom, lettre = q.prete and "?" or tostring(q.n), c = q.prete and { .64, .94, .5 } or OR, plein = la, vif = la, mini = 3, rang = la and 4 or 3, lignes = function() return objectifs(q) end, clic = function() choisit(q) end })
        end
      end
    end
    if filtre("Grottes") then for _, g in ipairs(grottes) do if g.nom then pose({ x = (g.r[1] + g.r[3]) / 2, y = (g.r[2] + g.r[4]) / 2, nom = g.nom, icone = "grotte", c = { .84, .76, .62 }, mini = 9, maxi = 90 / (g.r[3] - g.r[1]), lignes = { "Grotte" }, clic = function() V.Va((g.r[1] + g.r[3]) / 2, (g.r[2] + g.r[4]) / 2, min(EMAX, 700 / (g.r[3] - g.r[1]))) end }) end end end
    local w = C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and not B.RepereAuto() and C_Map.GetUserWaypoint()
    if w then
      local a, b = w.position.x, w.position.y local x, y = placeCarte(w.uiMapID, a, b)
      if x then pose({ x = x, y = y, nom = "Repère", icone = "epingle", c = { .4, .9, 1 }, plein = true, vif = true, rang = 4, aide = "Clic : l'enlever", clic = function() C_Map.ClearUserWaypoint() end, droit = function() C_Map.ClearUserWaypoint() end }) end
    end
    for _, d in ipairs(V.Destinations and V.Destinations() or {}) do pose(d) end
    for _, z in ipairs(UnitIsDeadOrGhost("player") and zones or {}) do
      local p = not z.ville and sur(C_DeathInfo.GetCorpseMapPosition, z.id)
      if p then local a, b = p:GetXY() if a > 0 and a < 1 and b > 0 and b < 1 then local x, y = placeCarte(z.id, a, b) pose({ x = x, y = y, nom = "Votre corps", icone = "crane", c = { 1, .5, .45 }, vif = true, rang = 4 }) break end end
    end
    habille()
  end

  -- Le personnage et son groupe : suivis en continu.
  local moi = CreateFrame("Frame", nil, C.moi) moi:SetSize(34, 34) moi:Hide()
  moi.onde = B.Lumiere(moi, "orbite", 40, 40, G, 0, "BACKGROUND") moi.onde:SetPoint("CENTER")
  moi.halo = B.Lumiere(moi, "lueur", 100, 100, G, .6, "BACKGROUND") moi.halo:SetPoint("CENTER")
  moi.n = B.Image(moi, "cap", 30, "ARTWORK") moi.n:SetPoint("CENTER") moi.n:SetVertexColor(.01, .02, .03)
  moi.f = B.Image(moi, "cap", 24, "OVERLAY") moi.f:SetPoint("CENTER") moi.f:SetVertexColor(1, 1, 1)
  local amis = {}
  local function ami(i)
    local a = amis[i]
    if a then return a end
    a = CreateFrame("Button", nil, C.moi) a:SetSize(20, 20) a:EnableMouse(true)
    a.n = B.Image(a, "rond", 20, "BORDER") a.n:SetPoint("CENTER") a.n:SetVertexColor(.02, .03, .04)
    a.r = B.Image(a, "rond", 14, "ARTWORK") a.r:SetPoint("CENTER")
    a.t = B.Texte(a, 14, "LEFT") a.t:SetPoint("LEFT", a, "RIGHT", 3, 0)
    amis[i] = a
    return a
  end
  local function place(o, x, y) o:SetPoint("CENTER", vue, "CENTER", (x - V.cx) * V.e, -(y - V.cy) * V.e) end
  local function gens()
    -- Sur un plan, seuls ceux qui s'y trouvent : une position dans le monde n'y veut rien dire.
    local function ici(m) return not V.plan or V.plan.id ~= nil and V.plan.id == m end
    if V.mx and ici(V.carte) then moi:Show() place(moi, V.mx, V.my) else moi:Hide() end
    for i, a in ipairs(amis) do if a.x and ici(a.m) then a:Show() place(a, a.x, a.y) else a:Hide() end end
  end
  local function releve()
    local x, y, m = ou("player")
    V.bouge = V.mx and x and abs(x - V.mx) + abs(y - V.my) > .0005
    V.mx, V.my, V.carte = x, y, m
    local n, raid = 0, IsInRaid()
    for i = 1, raid and 40 or 4 do
      local u = (raid and "raid" or "party") .. i
      local meme = UnitIsUnit(u, "player")
      if UnitExists(u) and not (B.Connu(meme) and meme) then
        local a, b, c = ou(u)
        if a then n = n + 1 local o = ami(n) o.x, o.y, o.m = a, b, c local _, code = UnitClass(u) o.r:SetVertexColor(B.Classe(code)) o.t:SetText(raid and "" or UnitName(u)) end
      end
    end
    for i = n + 1, #amis do amis[i].x = nil end
    gens()
  end

  -- Noms de zones, avec leurs niveaux.
  local noms = {}
  local function etiquette(i)
    local t = noms[i]
    if t then return t end
    t = CreateFrame("Frame", nil, C.noms) t:SetSize(10, 10) t:EnableMouse(false)
    t.n = B.Texte(t, 19, "CENTER", "SemiBold") t.n:SetPoint("BOTTOM", t, "CENTER", 0, -2)
    t.v = B.Texte(t, 14, "CENTER") t.v:SetPoint("TOP", t, "CENTER", 0, -3)
    noms[i] = t
    return t
  end

  -- Pose de toute la vue --------------------------------------------------------
  function V.Bornes() local vw, vh = vue:GetWidth(), vue:GetHeight() return max(vw / (W * 1.02), vh / (H * 1.02)), EMAX end
  poseTout = function()
    local vw, vh = vue:GetWidth(), vue:GetHeight()
    if vw < 10 or #zones == 0 then return end
    local e = V.e
    local x0, y0, x1, y1 = V.cx - vw / 2 / e, V.cy - vh / 2 / e, V.cx + vw / 2 / e, V.cy + vh / 2 / e
    local function vu(r) return r[3] > x0 and r[1] < x1 and r[4] > y0 and r[2] < y1 end
    for _, f in ipairs(feuilles) do f.op = 0 end
    local parTuile = V.unite and SOL * V.unite * e or 0
    -- Un seul dessin à la fois : dessin du jeu ou vue du ciel. Le passage se fait en fondu, il ne reste jamais entre les deux.
    V.relief = not V.plan and filtre("Relief") and (parTuile > 84 or parTuile > 76 and V.relief == 1) and 1 or 0
    if not V.fondu or not B.db.anims or V.plan then V.fondu = V.relief end
    local relief = lisse(V.fondu)
    if V.plan then
      if V.plan.f then V.plan.f.op = 1 end
      nuit:SetAlpha(1)
    else
      dessineMonde()
      ciel.op = 1
      -- Les zones apparaissent toutes ensemble, sur la largeur de la zone médiane : jamais une zone nette à côté d'une éteinte.
      if not V.mediane then
        local l = {} for _, z in ipairs(zones) do if not z.ville then l[#l + 1] = z.r[3] - z.r[1] end end
        table.sort(l) V.mediane = l[math.ceil(#l / 2)] or 0
      end
      local plus = lisse((V.mediane * e - 170) / 90)
      for _, z in ipairs(zones) do
        local l = (z.r[3] - z.r[1]) * e
        local op = vu(z.r) and (z.ville and lisse((l - 420) / 260) or plus) or 0
        if op > 0 then
          dessineZone(z)
          if z.ville then z.bas.op = op else z.bas.op, z.haut.op = op, op end
        end
      end
      -- Ce qui n'est pas une zone recule dans la nuit quand les zones apparaissent.
      nuit:SetAlpha(.8 * plus)
      if filtre("Grottes") and V.unite then
        chercheGrottes()
        for _, g in ipairs(grottes) do
          local l = max(g.r[3] - g.r[1], g.r[4] - g.r[2]) * e
          if l > 90 and vu(g.r) then dessineGrotte(g) g.f.op = lisse((l - 90) / 130) end
        end
      end
    end
    sol(relief)
    for _, f in ipairs(feuilles) do
      if f.op > .004 then
        local s = (f.r[3] - f.r[1]) * e / f.lw
        f:SetScale(s) f:SetSize(f.lw, (f.r[4] - f.r[2]) * e / s)
        f:ClearAllPoints() f:SetPoint("TOPLEFT", vue, "CENTER", (f.r[1] - V.cx) * e / s, -(f.r[2] - V.cy) * e / s)
        f:SetAlpha(f.op) f:Show()
      elseif f:IsShown() then f:Hide() end
    end
    -- « volet » : largeur prise à gauche par la liste du grand format. Rien ne s'affiche dessous.
    local gauche = V.volet and x0 + V.volet / e or x0
    for _, p in ipairs(V.pions) do
      local v = p.x > gauche and p.x < x1 and p.y > y0 and p.y < y1 and e >= (p.mini or 0) and e <= (p.maxi or 1e9)
      if p.b then p.b:SetShown(v) if v then place(p.b, p.x, p.y) end end
    end
    local n, pris = 0, {}
    if not V.plan and filtre("Noms") then
      for _, z in ipairs(zones) do
        local l = (z.r[3] - z.r[1]) * e
        local op = not z.ville and lisse((l - 120) / 60) * (1 - lisse((l - 620) / 260)) or 0
        -- Les plus grandes zones passent d'abord ; un nom qui en toucherait un autre attend un zoom plus proche.
        local px, py = ((z.r[1] + z.r[3]) / 2 - V.cx) * e, ((z.r[2] + z.r[4]) / 2 - V.cy) * e
        local demi = #z.nom * 4.6 + 8
        if op > .01 and px - demi < (gauche - V.cx) * e then op = 0 end
        -- Grand format : pas de nom sous les filtres du bas.
        if V.volet and py > (vue:GetHeight() or 0) / 2 - 104 then op = 0 end
        if op > .01 then for _, q in ipairs(pris) do if abs(px - q[1]) < demi + q[3] and abs(py - q[2]) < 40 then op = 0 break end end end
        if op > .01 and vu(z.r) then
          pris[#pris + 1] = { px, py, demi }
          n = n + 1
          local t = etiquette(n)
          t:Show() t:SetAlpha(op) place(t, (z.r[1] + z.r[3]) / 2, (z.r[2] + z.r[4]) / 2)
          if t.z ~= z then t.z = z t.n:SetText(z.nom) local k = B.CarteNiveaux[z.id] t.v:SetText(k and k[1] .. " à " .. k[2] or "") if k then local c = niveauLieu(k) t.v:SetTextColor(c[1], c[2], c[3]) end end
        end
      end
    end
    for i = n + 1, #noms do noms[i]:Hide() end
    gens()
    if V.Traces then V.Traces() end
    V.centre, V.nomCentre = nil, nil
    if V.plan then V.nomCentre = V.plan.nom else V.centre, V.nomCentre = zoneSous(V.cx, V.cy) end
    if V.maj then V.maj() end
  end

  -- Déplacements ---------------------------------------------------------------
  local function borne()
    local mi, ma = V.Bornes()
    V.e = max(mi, min(ma, V.e))
    local mx, my = vue:GetWidth() / 2 / V.e, vue:GetHeight() / 2 / V.e
    V.cx = W < mx * 2 and W / 2 or max(mx * .6, min(W - mx * .6, V.cx)) V.cy = H < my * 2 and H / 2 or max(my * .6, min(H - my * .6, V.cy))
  end
  function V.Sous() -- point de la carte sous la souris
    local x, y = B.Souris(vue)
    local dx, dy = x - vue:GetWidth() / 2, vue:GetHeight() / 2 - y
    return V.cx + dx / V.e, V.cy + dy / V.e, dx, dy
  end
  function V.Roule(s)
    local mi, ma = V.Bornes()
    V.vol = nil
    V.be = max(mi, min(ma, V.be * 1.32 ^ s))
    if V.suit and V.mx then V.ancre = nil else V.ancre = { V.Sous() } end
  end
  -- À la manette : le stick droit déplace la vue, les gâchettes zooment sur son centre.
  function B.CarteGlisse(x, y, dt) V.suit, V.vol, V.ancre, V.elan = false, nil, nil, nil V.cx, V.cy = V.cx + x * dt * 900 / V.e, V.cy - y * dt * 900 / V.e borne() end
  function B.CarteZoom(s) V.Roule(s) V.ancre = nil end
  -- Vol vers un point : la vue prend de la hauteur si la distance est grande.
  function V.Va(x, y, e)
    local mi, ma = V.Bornes()
    e = max(mi, min(ma, e or V.e))
    V.suit, V.ancre, V.elan = false, nil, nil
    local d = ((x - V.cx) ^ 2 + (y - V.cy) ^ 2) ^ .5 * min(e, V.e) / vue:GetWidth()
    if not B.db.anims then V.cx, V.cy, V.e, V.be = x, y, e, e borne() poseTout() return end
    V.vol = { V.cx, V.cy, log(V.e), x, y, log(e), 0, min(1.1, .4 + .22 * log(1 + d)), max(0, min(2.2, log(max(1, d)))) }
    V.be = e
  end
  function V.Suis() if V.plan then V.Plan() end V.suit, V.ancre, V.elan = true, nil, nil end
  vue:SetScript("OnMouseWheel", function(_, s) V.Roule(s) end)
  vue:SetScript("OnMouseDown", function(_, k)
    if k ~= "LeftButton" then return end
    local x, y = GetCursorPosition()
    V.prise = { x, y, V.cx, V.cy, 0 } V.vol, V.elan, V.ancre = nil, nil, nil V.be = V.e
  end)
  vue:SetScript("OnMouseUp", function(_, k)
    if k == "RightButton" and not V.plan then
      if C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and IsShiftKeyDown() then C_Map.ClearUserWaypoint() else local x, y = V.Sous() repere(x, y) end
    end
    if V.prise and V.prise[5] > 4 and V.vx then V.elan = { V.vx, V.vy } end
    V.prise = nil
  end)
  local depuis, avant = 0, nil
  vue:SetScript("OnUpdate", B.Garde("carte", function(_, dt)
    dt = min(dt, .1)
    depuis = depuis + dt
    if depuis > (V.bouge and .05 or .15) then depuis = 0 releve() end
    if V.prise then
      if not IsMouseButtonDown("LeftButton") then V.prise = nil
      else
        local x, y = GetCursorPosition()
        local p, k = V.prise, vue:GetEffectiveScale() * V.e
        local dx, dy = (x - p[1]) / k, (y - p[2]) / k
        p[5] = max(p[5], (abs(x - p[1]) + abs(y - p[2])))
        if p[5] > 3 then
          V.suit = false
          local a, b = V.cx, V.cy
          V.cx, V.cy = p[3] - dx, p[4] + dy
          V.vx, V.vy = B.Vers(V.vx or 0, (V.cx - a) / dt, dt, 20), B.Vers(V.vy or 0, (V.cy - b) / dt, dt, 20)
        end
      end
    elseif V.elan and B.db.anims then
      V.cx, V.cy = V.cx + V.elan[1] * dt, V.cy + V.elan[2] * dt
      local f = exp(-dt * 6) V.elan[1], V.elan[2] = V.elan[1] * f, V.elan[2] * f
      if (abs(V.elan[1]) + abs(V.elan[2])) * V.e < 6 then V.elan = nil end
    end
    if V.vol then
      local v = V.vol
      v[7] = min(1, v[7] + dt / v[8])
      local s = B.Douce(v[7])
      V.cx, V.cy = v[1] + (v[4] - v[1]) * s, v[2] + (v[5] - v[2]) * s
      V.e = exp(v[3] + (v[6] - v[3]) * s - v[9] * math.sin(math.pi * v[7]))
      if v[7] >= 1 then V.vol = nil end
    elseif abs(log(V.be / V.e)) > .001 then
      V.e = B.db.anims and exp(B.Vers(log(V.e), log(V.be), dt, 13)) or V.be
      if V.ancre then V.cx, V.cy = V.ancre[1] - V.ancre[3] / V.e, V.ancre[2] - V.ancre[4] / V.e end
    end
    if V.suit and V.mx and not V.prise and not V.vol then V.cx, V.cy = B.Vers(V.cx, V.mx, dt, 9), B.Vers(V.cy, V.my, dt, 9) end
    borne()
    if V.fondu and V.fondu ~= V.relief then
      V.fondu = V.relief > V.fondu and min(1, V.fondu + dt / .25) or max(0, V.fondu - dt / .25) V.sale = (V.sale or 0) + 1
    end
    -- Un déplacement plus petit qu'un demi-point ne se voit pas : la carte n'est redessinée qu'au-delà.
    local x, y, e, l, h, s = floor(V.cx * V.e * 2 + .5), floor(V.cy * V.e * 2 + .5), floor(log(V.e) * 1500 + .5), vue:GetWidth(), vue:GetHeight(), V.sale or 0
    if not avant or x ~= avant[1] or y ~= avant[2] or e ~= avant[3] or l ~= avant[4] or h ~= avant[5] or s ~= avant[6] then
      avant = avant or {} avant[1], avant[2], avant[3], avant[4], avant[5], avant[6] = x, y, e, l, h, s poseTout()
    end
    local facing = sur(GetPlayerFacing)
    if B.Connu(facing) and facing then moi.f:SetRotation(facing) moi.n:SetRotation(facing) end
    local t = (GetTime() % 2.4) / 2.4
    moi.onde:SetSize(30 + 60 * t, 30 + 60 * t) moi.onde:SetAlpha(B.db.anims and .7 * (1 - t) ^ 2 or 0)
    if V.survol then V.survol() end
  end))
  local attend
  rebatit = function()
    if attend or not vue:IsShown() then return end
    attend = true
    C_Timer.After(.1, B.Garde("points de la carte", function() attend = false if not vue:IsShown() or not geographie() then return end lesPions() V.sale = (V.sale or 0) + 1 poseTout() if panneau then panneau() end end))
  end
  V.Rebatit = rebatit

  -- Plans d'un seul tenant : étages de donjon, ou carte hors du monde. ------------
  local plans = {}
  -- Un plan a son propre cadrage : celui de la carte du monde est gardé de côté, et rendu à la sortie.
  local function retientVue() if not V.plan then V.libre = { V.be, V.cx, V.cy, V.suit } end end
  function V.Zoom() return V.libre and V.libre[1] or V.be end
  function V.Plan(liste, etage, id)
    if not liste then V.plan = nil avant = nil if V.libre then V.be, V.cx, V.cy, V.suit = V.libre[1], V.libre[2], V.libre[3], V.libre[4] V.libre, V.vol, V.e = nil, nil, V.be end rebatit() if V.surPlan then V.surPlan() end return end
    local choix = {}
    for _, i in ipairs(liste) do for k, e in ipairs(B.CarteDonjons[i[1]] or {}) do choix[#choix + 1] = { i[2], e.n and e.n ~= "" and e.n or #(B.CarteDonjons[i[1]]) > 1 and "Étage " .. k or nil, e.t, i } end end
    if #choix == 0 then return end
    etage = max(1, min(#choix, etage or 1))
    local c = choix[etage]
    local f = plans[c[3]]
    if not f then f = feuille(C.plan, { 0, 0, W, H }, W, H) teinte(images(f, c[3], 0, 0, W, H, 0, contour(f, "zbord")), .95, .97, 1, .05) plans[c[3]] = f end
    retientVue()
    V.plan = { nom = c[1], etage = c[2], i = etage, n = #choix, liste = liste, f = f, niv = c[4], id = id }
    V.suit, V.vol, V.ancre = false, nil, nil
    V.cx, V.cy = W / 2, H / 2 V.be = max(vue:GetWidth() / W, vue:GetHeight() / H) V.be = min(vue:GetWidth() / W, vue:GetHeight() / H) V.e = V.be * 1.12
    if V.surPlan then V.surPlan() end
    avant = nil rebatit()
  end
  -- Carte d'une île hors du monde assemblé.
  function V.Ile(id)
    if R[id] or not id then return end
    local i = C_Map.GetMapInfo(id)
    local ids = sur(C_Map.GetMapArtLayerTextures, id, 1)
    if not i or not ids or #ids == 0 then return end
    local f = plans[id]
    if not f then
      local lw, lh = couche(id)
      f = feuille(C.plan, { 0, 0, W, H }, lw, lh)
      local m = contour(f, "zbord")
      teinte(images(f, ids, 0, 0, lw, lh, 0, m), .84, .9, .96, .22)
      for _, p in ipairs(morceaux({ id = id })) do local d = images(f, p[6], p[4], p[5], p[2], p[3], 1, m, true) if p[7] then teinte(d, .94, .97, 1, .06) else teinte(d, .5, .55, .6, .45) end end
      plans[id] = f
    end
    retientVue()
    V.plan = { nom = i.name, i = 1, n = 1, f = f, id = id }
    V.cx, V.cy, V.suit, V.vol = W / 2, H / 2, false, nil V.be = min(vue:GetWidth() / W, vue:GetHeight() / H) V.e = V.be
    if V.surPlan then V.surPlan() end
    avant = nil rebatit()
    return true
  end

  -- Dans un donjon connu : son plan.
  local function planIci(force)
    local nom, _, _, _, _, _, _, instance = GetInstanceInfo()
    if not (IsInInstance() and B.CarteDonjons[instance]) then return false end
    if force or not V.auto or V.auto ~= V.plan or V.lieu ~= instance then V.Plan({ { instance, nom, "", false, 0, 0 } }) V.auto, V.lieu = V.plan, instance end
    return true
  end
  -- Sur une île absente de la carte du monde : son plan, remplacé en arrivant sur une autre ou de retour sur un continent.
  local function ileIci(force)
    if not V.carte or R[V.carte] then return false end
    -- Plan déjà affiché : la position se lit dessus.
    if not force and V.plan and V.auto == V.plan and V.plan.id == V.carte then return true end
    if V.mx and not (V.plan and V.plan.id == V.carte) then return false end
    if not V.Ile(V.carte) then return false end
    V.auto, V.lieu = V.plan, nil
    return true
  end
  -- Ouverture : la vue passe d'un format à l'autre sans rien perdre.
  local function montre(hote, niveau, e)
    vue:SetParent(hote) vue:ClearAllPoints() vue:SetAllPoints(hote.place or hote) vue:SetFrameLevel(niveau) niveaux() vue:Show()
    V.volet = hote ~= petite and 470 or nil
    if not geographie() then return end
    releve()
    if planIci(true) then
    elseif ileIci(true) then
    else
      if V.plan then V.Plan() end
      if V.suit and V.mx then V.cx, V.cy = V.mx, V.my elseif not V.mx and not V.deja then V.cx, V.cy, V.suit = W / 2, H / 2, false end
      V.be = e or V.be V.e = V.be * (B.db.anims and .82 or 1)
    end
    V.deja, avant = true, nil
    rebatit()
    borne() poseTout()
  end
  local ev = CreateFrame("Frame")
  for _, n in ipairs({ "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUESTLINE_UPDATE", "MAP_EXPLORATION_UPDATED", "USER_WAYPOINT_UPDATED", "SUPER_TRACKING_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "AREA_POIS_UPDATED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do sur(ev.RegisterEvent, ev, n) end
  ev:SetScript("OnEvent", B.Garde("événements de la carte", function(_, n)
    -- Le repère de la traînée change souvent de place et n'est pas affiché : seuls le repère du joueur et la quête visée comptent.
    if n == "USER_WAYPOINT_UPDATED" or n == "SUPER_TRACKING_CHANGED" then
      local w = not B.RepereAuto() and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
      local s = (w and w.position and ("%s %.4f %.4f"):format(tostring(w.uiMapID), w.position.x, w.position.y) or "") .. " " .. tostring(B.QueteVisee())
      if s == ev.repere then return end
      ev.repere = s
    end
    if n == "MAP_EXPLORATION_UPDATED" then for _, z in ipairs(zones) do exploration(z) end end
    if (n == "ZONE_CHANGED_NEW_AREA" or n == "PLAYER_ENTERING_WORLD") and vue:IsShown() and geographie() then
      local auto = V.plan and V.auto == V.plan
      releve()
      if not ((auto or not V.plan) and (planIci() or ileIci())) and auto then V.auto = nil V.Plan() V.suit = true end
    end
    rebatit()
  end))
  for _, z in ipairs(C_QuestLine and C_QuestLine.RequestQuestLinesForMap and { 1414, 1415 } or {}) do sur(C_QuestLine.RequestQuestLinesForMap, z) end
  local function coordonnees()
    local s = ""
    if V.mx and not V.plan then local m = V.carte and R[V.carte] and V.carte or zoneSous(V.mx, V.my) local a, b = dansCarte(m or 0, V.mx, V.my) if a then s = ("%.1f, %.1f"):format(a * 100, b * 100) end end
    return s
  end
  local function sousSouris()
    if not vue:IsMouseOver() or V.plan then return "" end
    local x, y = V.Sous()
    local m, n = zoneSous(x, y)
    if not m then return "" end
    local a, b = dansCarte(m, x, y)
    return ("%s   %.1f, %.1f"):format(n, a * 100, b * 100)
  end
  local function icone(p, nom, taille, titre, action)
    local b = CreateFrame("Button", nil, p) b:SetSize(taille + 12, taille + 12)
    b.i = B.Image(b, nom, taille) b.i:SetPoint("CENTER") b.i:SetAlpha(.72)
    b:SetScript("OnEnter", function() b.i:SetAlpha(1) if titre then GameTooltip:SetOwner(b, "ANCHOR_BOTTOM") GameTooltip:AddLine(type(titre) == "function" and titre() or titre, 1, 1, 1) GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() b.i:SetAlpha(b.actif and 1 or .72) GameTooltip:Hide() end)
    b:SetScript("OnClick", function() action(b) end)
    return b
  end

  -- Petit format : on continue de jouer autour. Échap ne la ferme pas. ---------------
  local rp = B.Racine("BIGILUACarteRacine", nil, "carte")
  petite = CreateFrame("Frame", "BIGILUACarte", rp)
  B.CartePetite = petite petite:SetClampedToScreen(true)
  local t0 = B.db.carteTaille or { 470, 340 }
  petite:SetSize(t0[1], t0[2]) petite:SetPoint("TOPRIGHT", rp, "TOPRIGHT", -28, -350) petite:SetFrameStrata("MEDIUM") petite:SetFrameLevel(20) petite:Hide()
  B.Poignee("carte", "Carte", rp, "TOPRIGHT", -28, -350, t0[1], t0[2])
  B.poignees[#B.poignees].sur = petite
  local ombre = petite:CreateTexture(nil, "BACKGROUND", nil, -8) ombre:SetTexture(B.IMG .. "nuit") ombre:SetPoint("TOPLEFT", -40, 32) ombre:SetPoint("BOTTOMRIGHT", 40, -46) ombre:SetVertexColor(0, 0, 0, .7)
  B.Carte(petite, 8, .03, .045, .062, .96)
  petite.place = CreateFrame("Frame", nil, petite) petite.place:SetPoint("TOPLEFT", 4, -4) petite.place:SetPoint("BOTTOMRIGHT", -4, 4)
  local dessus = CreateFrame("Frame", nil, petite) dessus:SetAllPoints() dessus:SetFrameLevel(50) dessus:EnableMouse(false)
  B.Bord(dessus, 8, .75, .9, 1, .22)
  local nomP = B.Texte(dessus, 21, "LEFT") nomP:SetPoint("TOPLEFT", 16, -11)
  local ptP = B.Texte(dessus, 16, "LEFT", "SemiBold") ptP:SetPoint("BOTTOMLEFT", 16, 12)
  local sourisP = B.Texte(dessus, 14, "RIGHT") sourisP:SetPoint("BOTTOMRIGHT", -34, 12) sourisP:SetTextColor(.78, .85, .89)
  local titreP = CreateFrame("Button", nil, dessus) titreP:SetPoint("TOPLEFT") titreP:SetPoint("TOPRIGHT", -150, 0) titreP:SetHeight(38) titreP:RegisterForDrag("LeftButton") titreP:RegisterForClicks("RightButtonUp")
  -- Sans place choisie, elle se range à gauche de la liste des objectifs au lieu de la recouvrir.
  local ecart = 0
  local function coinP(v) ecart = v petite:ClearAllPoints() petite:SetPoint("TOPRIGHT", rp, "TOPRIGHT", -28 - v, -350) end
  local function rangeP()
    local v = 0
    if not B.db.places.carte and B.SuiviBord and rp:GetRight() then
      local g, d = B.SuiviBord()
      local e = rp:GetEffectiveScale()
      local bord = rp:GetRight() - 28
      if g and d / e > bord - petite:GetWidth() and g / e < bord then v = max(0, bord - g / e + 14) end
    end
    if abs(v - ecart) > 1 then coinP(v) end
  end
  local function choisitP() if not B.db.places.carte then B.db.places.carte = { -ecart * B.Facteur(nil, "carte"), 0 } coinP(0) end end
  local function placeP() local k = B.Facteur(nil, "carte") local x, y = B.Decalage("carte", k) rp:ClearAllPoints() rp:SetPoint("BOTTOM", UIParent, "BOTTOM", x / k, y / k) end
  function B.CarteOrigine() petite:SetSize(470, 340) placeP() coinP(0) rangeP() end
  titreP:SetScript("OnDragStart", function()
    choisitP() placeP()
    local x0, y0 = GetCursorPosition() local d, e = B.db.places.carte, rp:GetEffectiveScale() / B.Facteur(nil, "carte")
    titreP:SetScript("OnUpdate", function() local x, y = GetCursorPosition() B.db.places.carte = { d[1] + (x - x0) / e, d[2] + (y - y0) / e } placeP() end)
  end)
  titreP:SetScript("OnDragStop", function() titreP:SetScript("OnUpdate", nil) end)
  titreP:SetScript("OnClick", function() B.db.places.carte = nil placeP() rangeP() end)
  local outils = CreateFrame("Frame", nil, dessus) outils:SetSize(140, 34) outils:SetPoint("TOPRIGHT", -8, -4)
  local fermeP = icone(outils, "x", 16, "Fermer", function() B.CarteFerme() end) fermeP:SetPoint("RIGHT")
  local grandit = icone(outils, "ouvre", 17, "Grand format", function() B.CarteOuvre("grande") end) grandit:SetPoint("RIGHT", fermeP, "LEFT", -2, 0)
  local suisP = icone(outils, "viseur", 18, "Suivre le personnage", function() V.Suis() end) suisP:SetPoint("RIGHT", grandit, "LEFT", -2, 0)
  local coin = CreateFrame("Button", nil, dessus) coin:SetSize(26, 26) coin:SetPoint("BOTTOMRIGHT") coin:RegisterForDrag("LeftButton")
  for i = 1, 2 do local l = coin:CreateLine(nil, "OVERLAY") l:SetThickness(1.5) l:SetColorTexture(1, 1, 1, .5) l:SetStartPoint("BOTTOMRIGHT", coin, -5 - i * 6, 6) l:SetEndPoint("BOTTOMRIGHT", coin, -6, 5 + i * 6) end
  coin:SetScript("OnDragStart", function()
    choisitP() placeP()
    local x0, y0 = GetCursorPosition() local l, h, e = petite:GetWidth(), petite:GetHeight(), rp:GetEffectiveScale()
    local g, u = petite:GetLeft() - rp:GetLeft(), petite:GetTop() - rp:GetBottom() - rp:GetHeight()
    petite:ClearAllPoints() petite:SetPoint("TOPLEFT", rp, "TOPLEFT", g, u)
    coin:SetScript("OnUpdate", function() local x, y = GetCursorPosition() petite:SetSize(max(280, min(1200, l + (x - x0) / e)), max(200, min(900, h - (y - y0) / e))) end)
  end)
  coin:SetScript("OnDragStop", function()
    coin:SetScript("OnUpdate", nil)
    -- La fenêtre garde sa place : l'écart par rapport au coin d'accroche passe dans le décalage enregistré.
    local dx, dy = petite:GetRight() - rp:GetRight() + 28, petite:GetTop() - rp:GetTop() + 350
    local d, k = B.db.places.carte or { 0, 0 }, B.Facteur(nil, "carte")
    B.db.places.carte, B.db.carteTaille = { d[1] + dx * k, d[2] + dy * k }, { petite:GetWidth(), petite:GetHeight() }
    placeP() petite:ClearAllPoints() petite:SetPoint("TOPRIGHT", rp, "TOPRIGHT", -28, -350)
  end)
  local op, opo, tr = 0, 0, 1
  petite:SetScript("OnUpdate", B.Garde("petite carte", function(_, dt)
    local dedans = petite:IsMouseOver(6, -6, -6, 6)
    -- Au combat et pendant la marche, elle se fait plus légère.
    op = B.Vers(op, petite.couverte and 0 or dedans and 1 or InCombatLockdown() and .5 or V.bouge and .8 or .94, dt, 8)
    opo = B.Vers(opo, dedans and 1 or 0, dt, 10)
    tr = tr + dt if tr > .2 then tr = 0 rangeP() petite.couverte = B.Couvert(petite) end
    petite:SetAlpha(op) outils:SetAlpha(opo) coin:SetAlpha(opo) sourisP:SetAlpha(opo)
    suisP.i:SetVertexColor(V.suit and G[1] or 1, V.suit and G[2] or 1, V.suit and G[3] or 1)
  end))

  -- Grand format ---------------------------------------------------------------
  local liste, chercher, mot = nil, nil, ""
  grande = B.Fen({ cle = "carte", titre = "Carte", scene = "plein",
    ouvre = function(f)
      petite:Hide() C_Timer.After(.5, B.CarteDecale)
      f.hote:SetScale(1) f.hote:Show()
      V.maj, V.survol, V.surPlan = f.Textes, f.Survol, f.PlanChange
      montre(f.hote, 22, B.db.carteZoomGrand or max(V.Zoom(), 9))
      f.PlanChange() -- plan quitté depuis le petit format
      B.db.carteFormat = "grande"
    end,
    ferme = function(f) B.db.carteZoomGrand = V.Zoom() if vue:GetParent() == f.hote and not petite:IsShown() then V.quitte = true end end,
  })
  local f = grande
  f:GetParent():SetFrameLevel(64)
  -- La carte occupe tout l'écran, sous les textes et la navigation, et au-dessus de l'anneau de BigiTools (niveau 20), vide sans la minicarte.
  f.hote = CreateFrame("Frame", nil, B.Racine("BIGILUACarteGrande")) f.hote:SetAllPoints() f.hote:SetFrameStrata("HIGH") f.hote:SetFrameLevel(21) f.hote:Hide()
  f:HookScript("OnUpdate", function() f.hote:SetAlpha(f:GetAlpha()) end)
  f:HookScript("OnHide", function() f.hote:Hide() if vue:GetParent() == f.hote then vue:Hide() end end)
  local flanc = CreateFrame("Frame", nil, f.hote) flanc:SetAllPoints() flanc:SetFrameLevel(58) flanc:EnableMouse(false)
  local cote = flanc:CreateTexture(nil, "BACKGROUND") cote:SetTexture(B.BLANC) cote:SetPoint("TOPLEFT") cote:SetPoint("BOTTOMLEFT") cote:SetWidth(330)
  cote:SetGradient("HORIZONTAL", CreateColor(.02, .03, .042, .96), CreateColor(.02, .03, .042, .86))
  local fuite = flanc:CreateTexture(nil, "BACKGROUND") fuite:SetTexture(B.BLANC) fuite:SetPoint("TOPLEFT", 330, 0) fuite:SetPoint("BOTTOMLEFT", 330, 0) fuite:SetWidth(390)
  fuite:SetGradient("HORIZONTAL", CreateColor(.02, .03, .042, .86), CreateColor(.02, .03, .042, 0))
  local haut = flanc:CreateTexture(nil, "BACKGROUND") haut:SetTexture(B.BLANC) haut:SetPoint("TOPLEFT") haut:SetPoint("TOPRIGHT") haut:SetHeight(170)
  haut:SetGradient("VERTICAL", CreateColor(.02, .03, .042, 0), CreateColor(.02, .03, .042, .92))
  local pied_ = flanc:CreateTexture(nil, "BACKGROUND") pied_:SetTexture(B.BLANC) pied_:SetPoint("BOTTOMLEFT") pied_:SetPoint("BOTTOMRIGHT") pied_:SetHeight(170)
  pied_:SetGradient("VERTICAL", CreateColor(.02, .03, .042, .95), CreateColor(.02, .03, .042, 0))
  local bl = f.Bloc(440, 720, "TOPLEFT", 120, -206, { dx = -60 })
  bl:EnableMouse(true) bl:EnableMouseWheel(true)
  chercher = B.Recherche(bl, 400, function(t) mot = t if panneau then panneau(true) end end, "Chercher un lieu ou une quête")
  chercher:SetPoint("TOPLEFT")
  liste = B.Liste(bl, 430, 648, 58, function(r)
    r.g = B.Lumiere(r, "fuite", 400, 54, G, .22, "BACKGROUND") r.g:SetPoint("LEFT") r.g:SetAlpha(0)
    r.r = B.Image(r, "rond", 30, "BORDER") r.r:SetPoint("LEFT", 2, 0) r.r:SetVertexColor(.03, .045, .062)
    r.o = B.Image(r, "orbite", 33, "ARTWORK") r.o:SetPoint("CENTER", r.r)
    r.i = B.Image(r, "porte", 16, "OVERLAY") r.i:SetPoint("CENTER", r.r)
    r.l = B.Texte(r, 15, "CENTER", "SemiBold") r.l:SetPoint("CENTER", r.r) r.l:SetShadowColor(0, 0, 0, 0)
    r.t = B.Texte(r, 19, "LEFT") r.t:SetPoint("TOPLEFT", 46, -7) r.t:SetSize(360, 24) r.t:SetWordWrap(false)
    r.s = B.Texte(r, 15, "LEFT") r.s:SetPoint("TOPLEFT", 46, -32) r.s:SetSize(360, 20) r.s:SetWordWrap(false) r.s:SetTextColor(.78, .85, .89)
    r.titre = B.Texte(r, 16, "LEFT", "SemiBold") r.titre:SetPoint("BOTTOMLEFT", 2, 8) r.titre:SetTextColor(G[1], G[2], G[3])
    r:SetScript("OnEnter", function() if r.donnee and not r.donnee.titre then B.Anime(r, "m_l", 1, 16, function(_, v) r.g:SetAlpha(max(r.la and .3 or 0, .2 * v)) end) end end)
    r:SetScript("OnLeave", function() B.Anime(r, "m_l", 0, 9, function(_, v) r.g:SetAlpha(max(r.la and .3 or 0, .2 * v)) end) end)
    r:SetScript("OnClick", function() if r.donnee and r.donnee.clic then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) r.donnee.clic() end end)
  end, function(r, d)
    local t = d.titre ~= nil
    r.la = d.la
    for _, x in ipairs({ r.r, r.o, r.t, r.s }) do x:SetShown(not t) end r.i:SetShown(not t and d.icone ~= nil) r.l:SetShown(not t and d.icone == nil) r.titre:SetShown(t)
    r.g:SetAlpha(d.la and .3 or 0)
    if t then r.titre:SetText(d.titre) return end
    local c = d.c or G
    r.o:SetVertexColor(c[1], c[2], c[3]) r.r:SetVertexColor(d.la and c[1] or .03, d.la and c[2] or .045, d.la and c[3] or .062)
    if d.icone then r.i:SetTexture(B.IMG .. d.icone) r.i:SetVertexColor(c[1], c[2], c[3]) else r.l:SetText(d.lettre or "") if d.la then r.l:SetTextColor(.05, .05, .06) else r.l:SetTextColor(c[1], c[2], c[3]) end end
    r.t:SetText(d.nom) r.t:SetTextColor(d.eteint and .72 or 1, d.eteint and .78 or 1, d.eteint and .82 or 1) r.s:SetText(d.sous or "")
  end)
  liste:SetPoint("TOPLEFT", 0, -48)
  local vide = B.Texte(bl, 17, "LEFT") vide:SetPoint("TOPLEFT", 2, -62) vide:SetTextColor(.78, .85, .89)
  -- Tout ce que la recherche connaît : zones, villes, donjons, grottes, maîtres de vol, quêtes.
  local function trouve(s)
    local l, m = {}, pli(s)
    local function essaie(nom, autre, d) if #l < 40 and (pli(nom):find(m, 1, true) or autre and pli(autre):find(m, 1, true)) then d.nom = nom l[#l + 1] = d end end
    for _, q in ipairs(quetes) do essaie(q.nom, nil, { lettre = q.n and tostring(q.n) or "–", c = OR, sous = q.p and q.groupe or "Sans position connue", la = q.id == choisie, clic = function() choisit(q, true) end }) end
    for _, z in ipairs(zones) do local k = B.CarteNiveaux[z.id] essaie(z.nom, nil, { icone = z.ville and "castle" or "mappe", sous = z.ville and "Ville" or k and "Niveaux " .. k[1] .. " à " .. k[2] or "Zone", clic = function() V.Zone(z.id) end }) end
    for _, d in ipairs(B.CarteLieux) do for _, i in ipairs(d.l) do essaie(i[2], i[3], { icone = "porte", c = i[4] and { .86, .62, 1 } or { .52, .8, 1 }, sous = (i[4] and "Raid" or "Donjon") .. (i[5] > 0 and "   niveau " .. i[5] .. (i[6] > i[5] and " à " .. i[6] or "") or ""), clic = function() local x, y if d.carte then x, y = placeCarte(d.carte, d.x, d.y) else x, y = placeMetres(d.c, d.x, d.y) end if x then if V.plan then V.Plan() end V.Va(x, y, 26) end end }) end end
    for _, g in ipairs(grottes) do if g.nom then essaie(g.nom, nil, { icone = "grotte", c = { .84, .76, .62 }, sous = "Grotte", clic = function() if V.plan then V.Plan() end V.Va((g.r[1] + g.r[3]) / 2, (g.r[2] + g.r[4]) / 2, min(EMAX, 700 / (g.r[3] - g.r[1]))) end }) end end
    for _, p in ipairs(V.pions) do if p.icone == "oiseau" then essaie(p.nom, nil, { icone = "oiseau", c = p.c, sous = p.lignes[1], clic = function() V.Va(p.x, p.y, 26) end }) end end
    return l
  end
  panneau = function(neuf)
    if not f.temoin:IsShown() then return end
    local l = {}
    if mot ~= "" then l = trouve(mot)
    else
      local g
      -- Les quêtes de la zone affichée passent en tête.
      local ici = V.nomCentre
      local function range(q) return q.groupe == ici and 0 or q.p and 1 or 2 end
      local o = {} for i, q in ipairs(quetes) do o[i] = q q.ordre = i end
      table.sort(o, function(a, b) local x, y = range(a), range(b) if x ~= y then return x < y end return a.ordre < b.ordre end)
      for _, q in ipairs(o) do
        if q.groupe ~= g then g = q.groupe l[#l + 1] = { titre = g or "Quêtes" } end
        local s = {} for _, b in ipairs(C_QuestLog.GetQuestObjectives(q.id) or {}) do if not b.finished then s[#s + 1] = b.text end end
        l[#l + 1] = { nom = q.nom, lettre = q.prete and "?" or q.n and tostring(q.n) or "–", c = q.prete and { .64, .94, .5 } or OR, sous = q.prete and "À rendre" or s[1] or "", la = q.id == choisie, eteint = not q.p, clic = function() choisit(q, true) end }
      end
    end
    vide:SetShown(#l == 0) vide:SetText(mot ~= "" and "Aucun résultat." or "Aucune quête en cours.")
    liste.Donne(l, neuf)
  end
  function V.Zone(id) local r = R[id] if not r then return V.Ile(id) end if V.plan then V.Plan() end V.Va((r[1] + r[3]) / 2, (r[2] + r[4]) / 2, min(vue:GetWidth() / (r[3] - r[1]), vue:GetHeight() / (r[4] - r[2])) * (f.temoin:IsShown() and .92 or 1)) end
  -- Ce que la carte montre.
  local bas = f.Bloc(1000, 40, "BOTTOMRIGHT", -40, 30, { dy = -20 })
  local bf = CreateFrame("Frame", nil, bas) bf:SetSize(1000, 40) bf:SetPoint("BOTTOMRIGHT")
  local x = 0
  for _, o in ipairs({ { "Inconnu", "Zones inexplorées" }, { "Noms", "Noms" }, { "Relief", "Vue du ciel" }, { "Grottes", "Grottes" }, { "Vols", "Transports" }, { "Donjons", "Donjons" }, { "Quetes", "Quêtes" }, { "Chemin", "Itinéraire" } }) do
    local b = CreateFrame("Button", nil, bf) b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("RIGHT") b.t:SetText(o[2])
    b.p = B.Image(b, "rond", 9) b.p:SetPoint("RIGHT", b.t, "LEFT", -7, 0)
    local l = (b.t:GetStringWidth() or 60) + 18
    b:SetSize(l, 30) b:SetPoint("RIGHT", -x, 0) x = x + l + 30
    local function peint() local v = filtre(o[1]) b.t:SetTextColor(v and 1 or .62, v and 1 or .69, v and 1 or .74) b.p:SetVertexColor(v and G[1] or .4, v and G[2] or .46, v and G[3] or .5) end
    b:SetScript("OnClick", function() B.db["carte" .. o[1]] = not filtre(o[1]) PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) peint() if o[1] == "Inconnu" then for _, z in ipairs(zones) do exploration(z) end end rebatit() end)
    peint()
  end
  local cote = f.Bloc(120, 240, "TOPRIGHT", -40, -120, { dx = 30 })
  local bg = CreateFrame("Frame", nil, cote) bg:SetSize(120, 240) bg:SetPoint("TOPRIGHT")
  -- Sacs ouverts par-dessus la carte : la légende et les boutons se rangent à leur gauche.
  function B.CarteDecale()
    local s = B.fenetres.sacs
    for _, p in ipairs({ { bf, bas, "BOTTOMRIGHT" }, { bg, cote, "TOPRIGHT" } }) do
      local d = 0
      if s and s.temoin:IsShown() and s:GetLeft() and p[2]:GetRight() then
        local e = p[2]:GetEffectiveScale()
        local g, dr = s:GetLeft() * s:GetEffectiveScale() / e, p[2]:GetRight()
        if g < dr and s:GetRight() * s:GetEffectiveScale() / e > dr - 300 then d = dr - g + 16 end
      end
      p[1]:ClearAllPoints() p[1]:SetPoint(p[3], -d, 0)
    end
  end
  local function bouton(i, nom, titre, action)
    local b = icone(bg, nom, 20, titre, action) b:SetSize(44, 44) b:SetPoint("TOPRIGHT", 0, -(i - 1) * 48)
    local n = B.Image(b, "rond", 36, "BACKGROUND") n:SetPoint("CENTER") n:SetVertexColor(.03, .045, .062, .9)
    local o = B.Image(b, "orbite", 38, "BORDER") o:SetPoint("CENTER") o:SetVertexColor(.6, .75, .82) o:SetAlpha(.4)
    return b
  end
  local suisG = bouton(1, "viseur", "Suivre le personnage", function() V.Suis() V.be = max(V.be, 12.5) end)
  bouton(2, "reduit", "Petit format, pour continuer à jouer", function() B.CarteOuvre("petite") end)
  bouton(3, "mappe", "Monde entier", function() if V.plan then V.Plan() end V.Va(W / 2, H / 2, 0) end)
  bouton(4, "scroll-text", "Ouvrir la carte du jeu", function() if InCombatLockdown() then return end f.temoin:Hide() ToggleWorldMap() end)
  local pied = B.Texte(bf, 16, "RIGHT") pied:SetPoint("BOTTOMRIGHT", 0, 42) pied:SetTextColor(.86, .92, .95)
  -- Étages d'un donjon.
  local etages = f.Bloc(560, 60, "BOTTOM", 60, 80) etages:Hide()
  local avantE = icone(etages, "fleche", 20, "Étage précédent", function() V.Plan(V.plan.liste, (V.plan.i - 2) % V.plan.n + 1) end) avantE:SetPoint("LEFT") avantE.i:SetRotation(-math.pi / 2)
  local apresE = icone(etages, "fleche", 20, "Étage suivant", function() V.Plan(V.plan.liste, V.plan.i % V.plan.n + 1) end) apresE:SetPoint("RIGHT") apresE.i:SetRotation(math.pi / 2)
  local nomE = B.Texte(etages, 22, "CENTER") nomE:SetPoint("CENTER")
  local sortE = B.Bouton(f, 190, 36, "Revenir à la carte", function() V.Plan() end) sortE:SetPoint("BOTTOM", etages, "TOP", 0, 6) sortE:Hide()
  function f.PlanChange()
    local p = V.plan
    etages:SetShown(p ~= nil and p.n > 1) sortE:SetShown(p ~= nil)
    if p then nomE:SetText((p.etage or p.nom) .. "   |cff9fb4bd" .. p.i .. " / " .. p.n .. "|r") end
  end
  local dit
  function f.Textes()
    local n = V.nomCentre or "Azeroth"
    f.titre:SetText(n)
    local k = V.plan and V.plan.niv and V.plan.niv[5] > 0 and { V.plan.niv[5], V.plan.niv[6] } or V.centre and B.CarteNiveaux[V.centre]
    f.detail:SetText(k and "Niveaux " .. k[1] .. " à " .. k[2] or "")
    if dit ~= n then dit = n if mot == "" then panneau() end end
  end
  function f.Survol()
    local s, c = sousSouris(), coordonnees()
    pied:SetText(s ~= "" and s or c ~= "" and "Position du personnage   " .. c or "")
    suisG.i:SetVertexColor(V.suit and G[1] or 1, V.suit and G[2] or 1, V.suit and G[3] or 1)
  end
  local function textesP()
    nomP:SetText(V.plan and V.plan.nom .. (V.plan.etage and "   |cff9fb4bd" .. V.plan.etage .. "|r" or "") or V.nomCentre or "Azeroth")
  end
  local function survolP() ptP:SetText(coordonnees()) sourisP:SetText(sousSouris()) end

  -- Entrées --------------------------------------------------------------------
  function B.CarteFerme()
    B.db.carteOuverte = false
    if petite:IsShown() then B.db.carteZoomPetit = V.Zoom() petite:Hide() vue:Hide() end
    if grande.temoin:IsShown() then grande.temoin:Hide() end
  end
  function B.CarteOuvre(format)
    format = format or B.db.carteFormat or "petite"
    if format == "grande" then if petite:IsShown() then B.db.carteZoomPetit = V.Zoom() end grande.temoin:Show() return end
    B.db.carteFormat, B.db.carteOuverte = "petite", true
    if grande.temoin:IsShown() then grande.temoin:Hide() end
    grande.hote:Hide()
    V.maj, V.survol, V.surPlan = textesP, survolP, nil
    petite:Show()
    V.suit = true if V.libre then V.libre[4] = true end
    montre(petite, 22, B.db.carteZoomPetit or 13)
    B.Tween(petite, "m_o", 0, 1, .22, function(_, v) petite:SetScale(.96 + .04 * v) end)
  end
  -- Touche M : ouvre le dernier format utilisé, ou ferme.
  function B.CarteBascule() if petite:IsShown() or grande.temoin:IsShown() then B.CarteFerme() else B.CarteOuvre() end end
  -- Depuis une autre fenêtre : montrer un point d'une carte du jeu.
  function B.CarteLieu(m, a, b)
    B.CarteOuvre("grande")
    C_Timer.After(.2, B.Garde("lieu sur la carte", function() local x, y = placeCarte(m, a, b) if x then if V.plan and V.Plan then V.Plan() end V.Va(x, y, max(V.e, 14)) end end))
  end
  -- Depuis une autre fenêtre : montrer une quête.
  function B.CarteQuete(id)
    B.CarteOuvre("grande")
    C_Timer.After(.2, B.Garde("quête sur la carte", function() for _, q in ipairs(quetes) do if q.id == id then choisit(q, true) end end end))
  end
  if B.db.carteOuverte and (B.db.carteFormat or "petite") == "petite" then C_Timer.After(1, B.Garde("petite carte", function() B.CarteOuvre("petite") end)) end
end)
