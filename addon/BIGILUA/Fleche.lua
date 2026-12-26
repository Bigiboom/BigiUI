local _, B = ...
-- Flèche du guide de BigiTools, à l'apparence de BigiUI. BigiTools garde la direction, les textes et les boutons (BigiToolsGuide.Style) ;
-- ce module dessine la boussole : une aiguille au centre et un cercle de points, comme l'anneau de la minicarte.
-- Les points s'allument du côté à suivre. Bien orienté : couleur du thème. De travers : or. À l'opposé : rouge.
-- La boussole, commune au guide de BigiTools et à ceux de BigiUI. Rend le cadre et la fonction qui le peint : peint(angle, distance, arrivé).
function B.Boussole(f)
  local TAILLE, N, RAYON = 82, 36, 35
  local cos, sin, pi, abs, exp = math.cos, math.sin, math.pi, math.abs, math.exp
  local c = CreateFrame("Frame", nil, f) c:SetSize(TAILLE, TAILLE) c:Hide()
  local disque = B.Image(c, "rond", TAILLE - 6, "BACKGROUND") disque:SetPoint("CENTER") disque:SetVertexColor(.03, .045, .062, .78)
  local halo = B.Lumiere(c, "lueur", TAILLE * 1.5, TAILLE * 1.5, B.GLACE, 1, "BACKGROUND") halo:SetPoint("CENTER")
  local orbite = B.Image(c, "orbite", TAILLE - 30, "BORDER") orbite:SetPoint("CENTER") orbite:SetAlpha(.22)
  local points = {}
  for i = 1, N do
    local a, p = (i - 1) * 2 * pi / N, B.Image(c, "rond", 4, "ARTWORK")
    p:SetPoint("CENTER", c, "CENTER", sin(a) * RAYON, cos(a) * RAYON) p:SetAlpha(.16)
    points[i] = { t = p, a = a, v = .16 }
  end
  local aiguille = B.Image(c, "aiguille", 34, "OVERLAY") aiguille:SetPoint("CENTER")
  local arrivee = B.Image(c, "rond", 12, "OVERLAY") arrivee:SetPoint("CENTER") arrivee:SetAlpha(0)

  local r, v, b, arrive, temps, vu = 1, 1, 1, 0, 0, 0
  local function melange(x, y, k) return x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, x[3] + (y[3] - x[3]) * k end
  -- angle : sens inverse des aiguilles, 0 = droit devant.
  local function peint(angle, _, sur)
    if not angle then c:Hide() return end
    if not c:IsShown() then vu = 0 c:Show() end
    local maintenant = GetTime()
    local dt = math.min(.1, maintenant - temps) temps = maintenant
    vu = B.Vers(vu, 1, dt, 7) c:SetAlpha(vu)
    arrive = B.Vers(arrive, sur and 1 or 0, dt, 8)
    local ecart = abs(angle) / pi
    local r1, v1, b1
    if ecart < .08 or sur then r1, v1, b1 = unpack(B.GLACE)
    elseif ecart < .5 then r1, v1, b1 = melange(B.GLACE, B.OR, (ecart - .08) / .42)
    else r1, v1, b1 = melange(B.OR, B.ROUGE, (ecart - .5) / .5) end
    r, v, b = B.Vers(r, r1, dt, 12), B.Vers(v, v1, dt, 12), B.Vers(b, b1, dt, 12)
    local droit = math.max(0, 1 - ecart / .1) -- bien orienté : le halo se lève
    for _, p in ipairs(points) do
      local d = abs((p.a + angle + pi) % (2 * pi) - pi)
      local vise = .16 + .84 * exp(-(d / .42) ^ 2)
      -- Arrivé : tout le cercle s'allume, une onde en fait le tour.
      if arrive > .01 then vise = vise + (.62 + .38 * sin(p.a * 2 - maintenant * 4) - vise) * arrive end
      if abs(vise - p.v) > .015 or p.r ~= r then p.v, p.r = vise, r p.t:SetVertexColor(r, v, b) p.t:SetAlpha(vise) local d_ = 3.2 + 1.8 * vise p.t:SetSize(d_, d_) end
    end
    aiguille:SetRotation(angle) aiguille:SetVertexColor(r, v, b) aiguille:SetAlpha(1 - arrive)
    arrivee:SetVertexColor(r, v, b) arrivee:SetAlpha(arrive) local d = 12 + 2 * sin(maintenant * 4) arrivee:SetSize(d, d)
    orbite:SetVertexColor(r, v, b)
    halo:SetVertexColor(r, v, b, (.05 + .2 * math.max(droit, arrive)) * (B.LUEUR or 1))
  end
  return c, peint
end
B.modules[#B.modules + 1] = { "flèche", function()
  local G = BigiToolsGuide
  -- Le guide s'efface sous le bandeau de dialogue, sous la roue et sous toute fenêtre qui le recouvre.
  if BigiToolsGuideFrame then
    local cadre, zone = BigiToolsGuideFrame, CreateFrame("Frame", nil, BigiToolsGuideFrame)
    zone:SetPoint("TOP", cadre, "TOP") zone:SetSize(280, 190)
    local vu, couvert, tic, souris = 1, false, 0, true
    CreateFrame("Frame"):SetScript("OnUpdate", B.Garde("flèche du guide", function(_, dt)
      tic = tic + dt if tic > .1 then tic = 0 couvert = cadre:IsShown() and B.Couvert(zone) end
      vu = B.Vers(vu, (couvert or B.roueVue) and 0 or 1, dt, 14)
      local a = vu * (1 - (B.dialogueVu or 0))
      if B.Guides and B.Guides.Actif() then a = 0 end -- un guide est suivi dans BigiUI : une seule flèche à l'écran
      a = a * (1 - (B.repereVu or 0))
      if a ~= cadre:GetAlpha() then cadre:SetAlpha(a) end
      -- Effacée, elle ne prend plus la souris : ni infobulle ni « Fait » cliqué par mégarde sous une fenêtre.
      if (a > .5) ~= souris then
        souris = a > .5
        cadre:EnableMouse(souris)
        for _, b in ipairs({ cadre:GetChildren() }) do if b:IsObjectType("Button") then b:EnableMouse(souris) end end
        if not souris and GameTooltip:GetOwner() == cadre then GameTooltip:Hide() end
      end
    end))
  end
  if not G or not G.Style then return end
  local f = BigiToolsGuideFrame
  local c, peint = B.Boussole(f)
  B.compasBigiTools = c
  local TAILLE = c:GetWidth()
  local retour, fait = B.Bouton(f, 76, 26, "Retour", function() end), B.Bouton(f, 76, 26, "Fait", function() end, true)
  retour:SetPoint("TOPLEFT", 6, -26) fait:SetPoint("TOPRIGHT", -6, -26)
  local e = {}
  local function echelle() return UIParent:GetHeight() / 1080 * B.Generale() end
  local function hexa(t) return ("%02x%02x%02x"):format(t[1] * 255, t[2] * 255, t[3] * 255) end
  e = G.Style({
    scale = echelle(), size = TAILLE, gap = 5, paint = peint, trail = B.OR, back = retour, done = fait,
    col = { titre = hexa(B.OR), fait = hexa(B.GLACE), compte = hexa(B.GLACE), gris = "ccdbe6", alerte = hexa(B.OR) },
  })
  c:SetPoint("CENTER", e.anchor, "CENTER")
  -- Aucun fond derrière les textes : le contour et l'ombre suffisent, sur la neige comme sur un ciel clair.
  local function police(t, taille, graisse, r_, v_, b_)
    t:SetFont(graisse and B.POLICE:gsub("Medium", graisse) or B.POLICE, taille * B.CORPS, B.CONTOURJEU)
    t:SetShadowColor(0, 0, 0, 1) t:SetShadowOffset(1, -1) t:SetTextColor(r_, v_, b_)
  end
  police(e.dist, 21, "SemiBold", 1, 1, 1)
  for i, t in ipairs(e.lines) do police(t, i == 1 and 17 or 15, nil, i == 1 and 1 or .8, i == 1 and 1 or .86, i == 1 and 1 or .9) end
  police(e.next, 14, nil, .8, .86, .9)
  B.echelles[#B.echelles + 1] = function() f:SetScale(echelle()) e.Place() e.Refresh() end
end }
