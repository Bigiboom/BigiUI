local _, B = ...
-- Un seul bouton au bord de la minicarte. Au survol, il déploie les outils de BIGILUA en colonne.
-- La minicarte n'est ni déplacée ni modifiée : les boutons sont posés à côté.
B.modules[#B.modules + 1] = { "lanceur", function()
  local ancre = Minimap or MinimapCluster
  if not ancre then return end
  local G = B.GLACE
  local r = B.Racine("BIGILUALanceur", nil, "lanceur")
  local centre = CreateFrame("Frame", nil, r) centre:SetSize(1, 1)
  local TAILLE, PAS, ANGLE = 40, 46, math.rad(230)
  local sens = -1
  local OUTILS = {
    { "mappe", "Carte", function() B.CarteBascule() end, function() return B.CarteBascule end },
    { "barres", "Compteur", function() B.Compteur.Bascule() end, function() return B.Compteur end },
    { "bulle", "Messages", function() B.Messages.HistoriqueBascule() end, function() return B.Messages and B.Messages.HistoriqueBascule end, "messages" },
    { "scroll-text", "Quêtes", function() B.Bascule("journal") end, function() return B.fenetres.journal end },
    { "book-open", "Encyclopédie", function() B.PageEncyclopedie() end, function() return B.PageEncyclopedie end },
    { "layers", "Layer", function() B.PageStrates() end, function() return B.PageStrates and B.StratesPretes() end },
    { "navigation", "Guides", function() B.PageGuides() end, function() return B.fenetres.guides end },
    { "cap", "BigiTools", function(b) B.MontreMenu(B.MenuBigiTools(), b) end, function() return B.MenuBigiTools() end, liste = true },
    { "ouvre", "Déplacer les éléments", function() B.Deplacer() end, function() return B.Deplacer end },
    { "settings", "Réglages", function() B.Fenetre() end, function() return B.Fenetre end },
    { "grille", "Autres addons", function(b) B.AutresAddons(b) end, function() return AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons and #AddonCompartmentFrame.registeredAddons > 0 end, liste = true },
  }
  local function rond(p, image, taille)
    local b = CreateFrame("Button", nil, p) b:SetSize(taille, taille)
    b.c = CreateFrame("Frame", nil, b) b.c:SetSize(taille, taille) b.c:SetPoint("CENTER")
    b.g = B.Lumiere(b.c, "lueur", taille * 2.4, taille * 2.4, G, .5, "BACKGROUND") b.g:SetPoint("CENTER") b.g:SetAlpha(0)
    b.f = B.Image(b.c, "rond", taille - 2, "BORDER") b.f:SetPoint("CENTER") b.f:SetVertexColor(.03, .045, .062, .94)
    b.o = B.Image(b.c, "orbite", taille, "ARTWORK") b.o:SetPoint("CENTER") b.o:SetVertexColor(G[1], G[2], G[3]) b.o:SetAlpha(.5)
    b.i = B.Image(b.c, image, taille * .48, "OVERLAY") b.i:SetPoint("CENTER")
    return b
  end
  local function compteur(b)
    b.n = CreateFrame("Frame", nil, b.c) b.n:SetSize(18, 18) b.n:SetPoint("CENTER", 13, 13) b.n:SetFrameLevel(b.c:GetFrameLevel() + 3)
    local p = B.Image(b.n, "rond", 18) p:SetPoint("CENTER") p:SetVertexColor(1, .42, .36)
    b.n.t = B.Texte(b.n, 12, "CENTER", "SemiBold") b.n.t:SetPoint("CENTER") b.n.t:SetShadowColor(0, 0, 0, 0) b.n:Hide()
  end
  local tete = rond(centre, "grille", 38)
  compteur(tete)
  local boutons = {}
  for _, o in ipairs(OUTILS) do
    local b = rond(centre, o[1], TAILLE)
    b.outil, b.k = o, 0
    b.t = B.Texte(b.c, 18, "RIGHT") b.t:SetPoint("RIGHT", b.c, "LEFT", -10, 0) b.t:SetText(o[2])
    if o[5] then compteur(b) end
    local function loupe(_, v) b.c:SetScale(1 + .14 * v) b.g:SetAlpha(.5 * math.max(0, math.min(1, v))) b.o:SetAlpha(.5 + .5 * math.max(0, math.min(1, v))) end
    b:SetScript("OnEnter", function() B.Ressort(b, "m_z", 1, loupe, 420, 20) end) b:SetScript("OnLeave", function() B.Ressort(b, "m_z", 0, loupe, 300, 24) end)
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) if not o.liste then B.LanceurFerme() end o[3](b) end)
    b:Hide()
    boutons[#boutons + 1] = b
  end
  local ouvert, garde, vus, liste, renvoi = 0, 0, {}, nil, false -- renvoi : une page vient de s'ouvrir, la colonne se replie même sous la souris
  local function range()
    vus = {}
    for _, b in ipairs(boutons) do if b.outil[4]() then vus[#vus + 1] = b else b:Hide() end end
    local n = B.Messages and B.Messages.NonLus() or 0
    for _, b in ipairs({ tete, unpack(boutons) }) do if b.n then b.n:SetShown(n > 0) b.n.t:SetText(n > 9 and "9+" or n) end end
  end
  local function pose()
    for i, b in ipairs(vus) do
      -- Chacun part du bouton ; les derniers partent après.
      local v = B.Sortie(math.max(0, math.min(1, ouvert * 1.7 - (i - 1) * .1)))
      b:SetPoint("CENTER", tete, "CENTER", 0, sens * (i * PAS + 2) * v)
      b:SetAlpha(v) b:SetShown(v > .02)
    end
  end
  local anneau = 0
  local function situe()
    local e, m = r:GetEffectiveScale(), ancre:GetEffectiveScale()
    local x, y = ancre:GetCenter()
    if not x or not e or e == 0 then return end
    centre:ClearAllPoints() centre:SetPoint("CENTER", r, "BOTTOMLEFT", x * m / e, y * m / e)
    -- L'anneau de points de BigiTools entoure la minicarte : le bouton se place à l'extérieur.
    anneau = BigiToolsRing and BigiToolsRing.Radius() or 0
    local rayon = (ancre:GetWidth() or 200) / 2 * m / e + 34
    if anneau > 0 then local _, h = GetPhysicalScreenSize() rayon = math.max(rayon, anneau / (e * h / 768) + 25) end
    tete:SetPoint("CENTER", centre, "CENTER", math.cos(ANGLE) * rayon, math.sin(ANGLE) * rayon)
    -- La colonne descend, ou monte si la minicarte est en bas de l'écran.
    sens = (y * m / e + math.sin(ANGLE) * rayon) > #OUTILS * PAS + 40 and -1 or 1
  end
  -- Échelle changée : la minicarte garde sa taille, le bouton retrouve son bord.
  B.echelles[#B.echelles + 1] = situe
  r:SetFrameStrata("MEDIUM") centre:SetFrameLevel(30)
  B.Poignee("lanceur", "Bouton BigiUI", r, "TOPRIGHT", 0, 0, 0, 0) B.poignees[#B.poignees].sur = tete
  tete:SetScript("OnEnter", function() garde = .5 if ouvert == 0 then range() end end)
  tete:SetScript("OnClick", function() garde = 3 end)
  -- Les boutons que les autres addons déclarent au jeu.
  function B.LanceurOuvre() range() garde, renvoi = 6, false end
  function B.LanceurFerme() garde, renvoi = 0, true if liste then liste:Hide() end end
  function B.LanceurCadre() return centre, ouvert > .5, liste and liste:IsShown() and liste or nil end
  function B.AutresAddons(source) B.MontreMenu(AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons or {}, source) end
  function B.MontreMenu(l, source, garder)
    if not l then return end
    if not liste then
      liste = CreateFrame("Frame", nil, centre) liste:SetSize(250, 10) liste:EnableMouse(true) liste:SetFrameLevel(60) liste:SetClampedToScreen(true)
      B.Carte(liste, 8, .03, .045, .062, .96) B.Bord(liste, 8, 1, 1, 1, .12) liste.b = {}
    elseif liste:IsShown() and liste.source == source and not garder then liste:Hide() return end
    liste.source = source
    for i, x in ipairs(l) do
      local b = liste.b[i]
      if not b then
        b = CreateFrame("Button", nil, liste) b:SetSize(234, 32) b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 32) b:RegisterForClicks("AnyUp")
        b.i = b:CreateTexture(nil, "ARTWORK") b.i:SetSize(20, 20) b.i:SetPoint("LEFT", 6, 0) b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("LEFT", 36, 0) b.t:SetSize(190, 22) b.t:SetWordWrap(false)
        b.p = B.Image(b, "rond", 9) b.p:SetPoint("RIGHT", -10, 0)
        b.l = B.Aplat(b, 1, 1, 1, .08) b.l:SetAlpha(0)
        b:SetScript("OnEnter", function() b.l:SetAlpha(1) end) b:SetScript("OnLeave", function() b.l:SetAlpha(0) end)
        liste.b[i] = b
      end
      b.t:SetText(x.text or "?")
      if x.icon and C_Texture and C_Texture.GetAtlasInfo and type(x.icon) == "string" and C_Texture.GetAtlasInfo(x.icon) then b.i:SetAtlas(x.icon) else b.i:SetTexture(x.icon) end b.i:SetShown(x.icon ~= nil)
      b.t:SetPoint("LEFT", x.icon and 36 or 10, 0)
      b.p:SetShown(x.coche ~= nil)
      if x.coche then local v = x.coche() b.p:SetVertexColor(v and G[1] or .4, v and G[2] or .46, v and G[3] or .5) b.t:SetTextColor(v and 1 or .62, v and 1 or .69, v and 1 or .74) else b.t:SetTextColor(1, 1, 1) end
      b:SetScript("OnClick", B.Garde("ouvrir un autre addon", function(_, bouton)
        if x.coche then x.func() B.MontreMenu(l, source, true) return end
        liste:Hide() x.func(x, { buttonName = bouton }, b)
      end))
      b:Show()
    end
    for i = #l + 1, #liste.b do liste.b[i]:Hide() end
    liste:SetHeight(16 + #l * 32)
    liste:ClearAllPoints() liste:SetPoint("RIGHT", source or vus[#vus], "LEFT", -225, 0)
    liste:Show() garde = 6
  end
  C_Timer.After(1, B.Garde("place du lanceur", function() situe() range() end))
  B.echelles[#B.echelles + 1] = function() C_Timer.After(.1, situe) end
  local tic, couvert, clair = 0, false, 1
  tete:SetScript("OnUpdate", B.Garde("lanceur", function(_, dt)
    local dedans = tete:IsMouseOver(4, -4, -4, 4) or liste and liste:IsShown() and liste:IsMouseOver(12, -12, -12, 12)
    if ouvert > .3 then for _, b in ipairs(vus) do if b:IsMouseOver(12, -12, -14, 12) then dedans = true end end end
    -- À la manette, la colonne reste ouverte tant que l'anneau s'y trouve.
    if B.lanceurTenu then dedans = true end
    if renvoi and not B.lanceurTenu and ouvert > 0 then dedans = false garde = 0 else renvoi = false end
    if dedans then garde = math.max(garde, .45) else garde = garde - dt end
    local but = garde > 0 and 1 or 0
    if but == 0 and liste then liste:Hide() end
    local avant = ouvert
    ouvert = B.db.anims and math.max(0, math.min(1, ouvert + (but > ouvert and dt / .38 or but < ouvert and -dt / .22 or 0))) or but
    if ouvert ~= avant then pose() end
    B.lanceurDeploye = ouvert -- la liste d'objectifs, souvent dessous, s'efface d'autant
    tete.i:SetRotation(ouvert * math.pi / 2) clair = B.Vers(clair, couvert and ouvert < .1 and 0 or 1, dt, 9) tete:SetAlpha((InCombatLockdown() and ouvert < .1 and .35 or .8 + .2 * ouvert) * clair) tete.g:SetAlpha(.45 * ouvert)
    if tic % .2 < dt then couvert = B.Couvert(tete) end
    tic = tic + dt if tic > 1 then tic = 0 range() if BigiToolsRing and BigiToolsRing.Radius() ~= anneau then situe() end end
  end))
end }
