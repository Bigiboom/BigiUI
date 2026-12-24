local _, B = ...
-- Menu du jeu : personnage, heure et liste d'actions.
B.ModuleFenetre("pause", function()
  local G = B.GLACE
  local f, laisse = nil, false
  -- Quitter et se déconnecter sont réservés au jeu : une macro sécurisée se pose sous la souris.
  local ENTREES = {
    { "Reprendre", function() end },
    { "Options", function() Settings.OpenToCategory(Settings.INTERFACE_CATEGORY_ID) end, jeu = true },
    { "Raccourcis", function() Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID) end, jeu = true },
    { "Macros", function() ShowMacroFrame() end, jeu = true },
    { "Add-ons", function() ShowUIPanel(AddonList) end, jeu = true },
    { "BigiUI", function() B.Fenetre() end },
    { "Aide", function() ToggleHelpFrame() end, jeu = true },
    { "Menu d'origine", nil, origine = true },
    { "Changer de personnage", nil, macro = function() return SLASH_LOGOUT1 or "/logout" end },
    { "Quitter le jeu", nil, macro = function() return SLASH_QUIT1 or "/quit" end },
  }
  local function maj(_, neuf)
    local nom = B.NomComplet()
    f.titre:SetText("Pause")
    f.nom:SetText(nom) f.nom:SetTextColor(B.Classe(select(2, UnitClass("player"))))
    f.rang_:SetText("Niveau " .. UnitLevel("player") .. "   " .. (GetGuildInfo("player") or ""))
    f.lieu:SetText(GetRealZoneText() or "") f.ou:SetText(GetSubZoneText() or "")
    f.or_:SetText(B.Argent(GetMoney()))
  end
  f = B.Fen({ cle = "pause", titre = "Pause", scene = "plein", maj = B.Garde("pause", maj), evs = { "PLAYER_MONEY" }, ouvre = function() f.avis:SetText("") f.heros.Montre() f.heros.Tourne() f.socle.Nait() end })
  local bm = f.Bloc(560, 700, "TOPLEFT", 118, -236, { dx = -90, duree = .5 })
  for k, x in ipairs(ENTREES) do
    local b = CreateFrame("Button", nil, bm)
    b:SetSize(460, 56)
    b.bx, b.by = 0, -(k - 1) * 60 - (k > 1 and 8 or 0) - (k > 8 and 34 or 0)
    b:SetPoint("TOPLEFT", b.bx, b.by)
    b.lame = CreateFrame("Frame", nil, b) b.lame:SetSize(11, 48) b.lame:SetPoint("LEFT") B.Lamelle(b.lame, G[1], G[2], G[3], 1) b.lame:SetAlpha(0)
    b.g = B.Lumiere(b, "fuite", 460, 48, G, .3, "BACKGROUND") b.g:SetPoint("LEFT", 8, 0) b.g:SetAlpha(0)
    b.t = B.Texte(b, k == 1 and 42 or 28, "LEFT", k == 1 and "Light" or nil) b.t:SetPoint("LEFT", 4, 0) b.t:SetText(x[1])
    local passe = B.Reflet(b, 460, 48, B.Masque(b))
    local function vif(_, v) local c = math.max(0, math.min(1, v)) b.t:SetPoint("LEFT", 4 + 30 * v, 0) b.lame:SetAlpha(c) b.g:SetAlpha(.3 * c) local n = .84 + .16 * c b.t:SetTextColor(n, n + .03 * (1 - c), n + .05 * (1 - c)) end
    vif(nil, 0)
    local function sort() B.Ressort(b, "m_s", 0, vif) end
    b:SetScript("OnEnter", function()
      B.Ressort(b, "m_s", 1, vif, 360, 20) passe(.7)
      if x.macro then B.Prise(b, { type1 = "macro", macrotext = x.macro(), sort = sort, clic = function() f.temoin:Hide() end }) end
    end)
    b:SetScript("OnLeave", function() if not x.macro or InCombatLockdown() then sort() end end)
    b:SetScript("OnClick", function()
      if x.origine then laisse = true f.avis:SetText("Fermez cet écran avec Échap, puis appuyez à nouveau pour ouvrir le menu du jeu.") C_Timer.After(20, function() laisse = false end) return end
      if not x[2] then return end
      -- Le jeu refuse à un addon d'ouvrir ses panneaux en combat.
      if x.jeu and InCombatLockdown() then f.avis:SetText("Disponible après le combat.") return end
      f.temoin:Hide() x[2]()
    end)
  end
  f.avis = B.Texte(f, 18, "LEFT") f.avis:SetPoint("BOTTOMLEFT", 212, 42) f.avis:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  local bh = f.Bloc(700, 900, "TOPLEFT", 700, -120, { duree = .8 })
  local g = B.Lumiere(bh, "lueur", 1200, 1200, G, .2, "BACKGROUND") g:SetPoint("CENTER")
  f.socle = B.Socle(bh, 470, G) f.socle:SetPoint("BOTTOM", 0, 30)
  -- Le feu éclaire le bas du personnage.
  local feu = B.Lumiere(bh, "lueur", 620, 460, { 1, .62, .28 }, .22, "BACKGROUND") feu:SetPoint("BOTTOM", 90, -60)
  f.heros = B.Modele(bh, 620, 800, "player", 86) f.heros:SetPoint("BOTTOM", 0, 50) f.heros:SetFrameLevel(bh:GetFrameLevel() + 3)
  local bd = f.Bloc(420, 700, "TOPLEFT", 1400, -230, { dx = 80, delai = .1, coin = -100 })
  B.Nuit(bd, 620, 640, -120, 70, .5)
  f.heure = B.Texte(bd, 86, "LEFT", "Light") f.heure:SetPoint("TOPLEFT")
  f.jour = B.Texte(bd, 21, "LEFT") f.jour:SetPoint("TOPLEFT", 6, -104) f.jour:SetTextColor(.82, .88, .91)
  local trait = CreateFrame("Frame", nil, bd) trait:SetSize(320, 2) trait:SetPoint("TOPLEFT", 6, -176) B.Aplat(trait, G[1], G[2], G[3], .4)
  f.nom = B.Texte(bd, 38, "LEFT", "Light") f.nom:SetPoint("TOPLEFT", 6, -204)
  f.rang_ = B.Texte(bd, 19, "LEFT") f.rang_:SetPoint("TOPLEFT", 8, -254) f.rang_:SetTextColor(.82, .88, .91)
  f.lieu = B.Texte(bd, 30, "LEFT", "Light") f.lieu:SetPoint("TOPLEFT", 6, -312)
  f.ou = B.Texte(bd, 19, "LEFT") f.ou:SetPoint("TOPLEFT", 8, -352) f.ou:SetTextColor(.82, .88, .91)
  f.or_ = B.Texte(bd, 22, "LEFT", "SemiBold") f.or_:SetPoint("TOPLEFT", 8, -406)
  f.net = B.Texte(bd, 18, "LEFT") f.net:SetPoint("TOPLEFT", 8, -450) f.net:SetTextColor(.78, .85, .89)
  local t = 9
  f:HookScript("OnUpdate", function(_, dt)
    t = t + dt
    if t < .5 then return end
    t = 0
    f.heure:SetText(date("%H:%M"))
    local J, M = { "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi" }, { "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre" }
    f.jour:SetText(J[tonumber(date("%w")) + 1] .. " " .. tonumber(date("%d")) .. " " .. M[tonumber(date("%m"))])
    local _, _, maison, monde = GetNetStats()
    f.net:SetText(("%d images/s   %d ms"):format(GetFramerate(), math.max(maison or 0, monde or 0)))
  end)
  -- Échap suit le chemin du jeu. Quand il montre son menu, on le range et on montre le nôtre.
  -- En combat le jeu interdit de fermer ses fenêtres : son propre menu reste alors en place.
  GameMenuFrame:HookScript("OnShow", B.Garde("pause", function(m)
    if InCombatLockdown() or laisse then laisse = false return end
    m:SetAlpha(0)
    C_Timer.After(0, B.Garde("pause", function()
      if not InCombatLockdown() then HideUIPanel(m) f.temoin:Show() end
      m:SetAlpha(1)
    end))
  end))
end)
