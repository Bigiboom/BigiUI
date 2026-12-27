local _, B = ...
-- Chaque icône relaie le clic au bouton d'origine du jeu, par un clic sécurisé : valable en combat aussi.
local ENTREES = {
  { "user", "Personnage, réputation, honneur", "CharacterMicroButton", "perso" }, { "book-open", "Grimoire", "SpellbookMicroButton", "grimoire" }, { "sparkles", "Talents", "TalentMicroButton", "talents" },
  { "hammer", "Métiers", "ProfessionMicroButton", "metiers" }, { "trophy", "Héritage", "LegacyMicroButton" }, { "scroll-text", "Quêtes", "QuestLogMicroButton", "journal" }, { "mappe", "Carte", nil, "carte" },
  { "castle", "Donjons et groupes", "LFDMicroButton", "groupes" }, { "shield", "Guilde", "GuildMicroButton", "social", 2 }, { "users", "Amis", "QuickJoinToastButton", "social", 1 },
  { "paw-print", "Collections", "CollectionsMicroButton", "collections" }, { "store", "Boutique", "StoreMicroButton" }, { "life-buoy", "Aide", "HelpMicroButton" },
  { "menu", "Menu du jeu", "MainMenuMicroButton", "pause" }, { "backpack", "Sacs", "MainMenuBarBackpackButton", "sacs" }, { "settings", "Réglages BigiUI" },
}
local PAS = 34

B.modules[#B.modules + 1] = { "menu et sacs", function()
  local r = B.Racine("BIGILUAMenu", "tailleMenu", "menu")
  local barre = CreateFrame("Frame", nil, r)
  local nom = B.Texte(r, 17, "RIGHT")
  nom:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -26, 60)
  local fond = CreateFrame("Frame", nil, barre)
  fond:SetPoint("TOPLEFT", -10, 4)
  fond:SetPoint("BOTTOMRIGHT", 10, -4)
  fond:SetFrameLevel(1)
  B.Ombre(fond, .5)
  B.Lamelle(fond, B.FOND[1], B.FOND[2], B.FOND[3], .82)

  local sacs = { CharacterBag3Slot, CharacterBag2Slot, CharacterBag1Slot, CharacterBag0Slot, CharacterReagentBag0Slot, KeyRingButton }
  B.Effacer(MicroMenuContainer)
  for _, e in ipairs(ENTREES) do if e[3] and _G[e[3]] and e[3]:find("Micro") and _G[e[3]].EnableMouse then _G[e[3]]:EnableMouse(false) end end
  B.Effacer(BagsBar)

  local boutons, vise = {}, nil
  for _, e in ipairs(ENTREES) do
    local cible = e[3] and _G[e[3]]
    local mienne = e[4] and B.fenetres[e[4]]
    if cible or not e[3] then
      local b = CreateFrame("Button", "BIGILUAMenu_" .. e[1]:gsub("%-", ""), barre, e[3] and not mienne and "SecureActionButtonTemplate" or nil)
      b:SetSize(PAS, 40)
      b.i = B.Image(b, e[1], 24)
      b.i:SetPoint("CENTER")
      b.cle, b.titre, b.z = e[1], e[2], 0
      b:RegisterForClicks("AnyUp")
      if e[4] == "carte" then b:SetScript("OnClick", function() if B.CarteBascule then B.CarteBascule() elseif not InCombatLockdown() then ToggleWorldMap() end end) -- carte de BigiUI désactivée : celle du jeu
      elseif mienne then b:SetScript("OnClick", function() B.Bascule(e[4], e[5]) end)
      elseif cible then
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type", "click")
        b:SetAttribute("clickbutton", cible)
      else b:SetScript("OnClick", function() B.Fenetre() end) end
      b:SetScript("OnEnter", function() vise = b end)
      b:SetScript("OnLeave", function() if vise == b then vise = nil end end)
      boutons[#boutons + 1] = b
    else B.Note("menu sans " .. e[2], e[3] .. " n'existe pas dans ce client") end
  end
  barre:SetSize(#boutons * PAS, 40)
  barre:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -18, 12)
  B.Poignee("menu", "Menu et sacs", r, "BOTTOMRIGHT", -18, 12, #boutons * PAS, 40)
  for i, b in ipairs(boutons) do b.v = 0 b.x = (i - .5) * PAS b:SetPoint("LEFT", barre, "LEFT", (i - 1) * PAS, 0) end
  local saut, avant = -9, nil
  local sac = BIGILUAMenu_backpack
  -- Un objet arrive : une onde part du sac.
  local onde = sac and B.Lumiere(sac, "orbite", 40, 40, B.GLACE, 1, "OVERLAY")
  if onde then onde:SetPoint("CENTER") onde:SetAlpha(0) end
  function B.SacRecoit()
    saut = GetTime()
    if onde then B.Tween(onde, "m_o", 0, 1, .55, function(_, v) onde:SetSize(34 + 74 * v, 34 + 74 * v) onde:SetAlpha(1 - v) end) end
  end
  -- Un chiffre sur une icône : messages non lus.
  function B.MenuCompte(cle, n)
    for _, b in ipairs(boutons) do if b.cle == cle then
      if not b.compte then b.compte = CreateFrame("Frame", nil, b) b.compte:SetSize(16, 16) b.compte:SetPoint("CENTER", 10, 10) local p = B.Image(b.compte, "rond", 16) p:SetPoint("CENTER") p:SetVertexColor(1, .42, .36) b.compte.t = B.Texte(b.compte, 11, "CENTER", "SemiBold") b.compte.t:SetPoint("CENTER") b.compte:SetScript("OnUpdate", function(s) s:SetAlpha(b.i:GetAlpha()) end) end
      b.compte:SetShown(n > 0) b.compte.t:SetText(n > 9 and "9+" or n)
    end end
  end
  if B.Messages then B.Messages.Signale() end
  local libre = B.Texte(barre, 12, "CENTER")
  if sac then libre:SetPoint("TOP", sac, "TOP", 0, 7) end

  -- Les emplacements de sacs, pour changer un sac : au-dessus du menu, quand la souris est sur l'icône Sacs.
  local plateau, n = CreateFrame("Frame", nil, r), 0
  for i = 1, 6 do
    local s = sacs[i]
    if s then
      local m = getmetatable(s).__index
      -- La barre de Blizzard replace ses sacs à chaque réglage d'interface : on neutralise ce retour.
      s.SetPoint, s.ClearAllPoints = function() end, function() end
      if s.SetBarExpanded then s.SetBarExpanded = function() end end
      s:SetParent(plateau)
      s:EnableMouse(true)
      s:Show()
      m.ClearAllPoints(s)
      m.SetPoint(s, "LEFT", plateau, "LEFT", n * 40, 0)
      n = n + 1
    end
  end
  plateau:SetSize(math.max(1, n * 40), 40)
  if sac then plateau:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -26, 84) end
  plateau:Hide()

  local function places()
    local l, t = 0, 0
    for i = 0, 4 do local n, famille = C_Container.GetContainerNumFreeSlots(i) if (famille or 0) == 0 then l = l + n t = t + C_Container.GetContainerNumSlots(i) end end
    libre:SetText(l)
    if l < 4 then libre:SetTextColor(1, .45, .4) else libre:SetTextColor(1, 1, 1) end
    B.places = l .. " places libres sur " .. t
    -- Un objet arrive : l'icône des sacs rebondit.
    if avant and l < avant then saut = GetTime() end
    avant = l
  end

  -- Expérience : un trait tout en bas de l'écran, le détail au survol.
  r = B.Racine("BIGILUAExperience")
  local xp = B.Barre(r, B.GLACE)
  xp:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT")
  xp:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT")
  xp:SetHeight(3)
  -- Expérience de repos : la part qui comptera double, en clair devant le trait.
  local repos_ = B.Barre(r, { B.GLACE[1] * .5, B.GLACE[2] * .5, B.GLACE[3] * .62 }) repos_:SetAllPoints(xp) repos_:SetFrameLevel(math.max(0, xp:GetFrameLevel() - 1)) repos_:Hide()
  local txp = B.Texte(r, 15, "CENTER")
  txp:SetPoint("BOTTOM", r, "BOTTOM", 0, 10)
  -- Réputation suivie : même trait, au-dessus de l'expérience ou à sa place au niveau maximum.
  local rep = B.Barre(r, { .45, .85, .55 })
  rep:SetHeight(3) rep:Hide()
  local detail = ""
  local function reputation(y)
    local d = B.db.experience and C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
    local a, b, v = d and d.currentReactionThreshold, d and d.nextReactionThreshold, d and d.currentStanding
    if not d or not d.name or d.name == "" or not a or not v then rep:Hide() return nil end
    if not b or b <= a then a, b, v = 0, 1, 1 end
    rep:ClearAllPoints() rep:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, y) rep:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, y)
    rep:SetMinMaxValues(0, b - a) rep:SetValue(v - a, Enum.StatusBarInterpolation.ExponentialEaseOut) rep:Show()
    if xp.rep and v ~= xp.rep then xp.gain = GetTime() end
    xp.rep = v
    local rang = GetText and GetText("FACTION_STANDING_LABEL" .. (d.reaction or 4), UnitSex("player")) or ""
    return b - a > 1 and ("%s   %s   %s / %s"):format(d.name, rang, BreakUpLargeNumbers(v - a), BreakUpLargeNumbers(b - a)) or d.name .. "   " .. rang
  end
  local function experience()
    local max = UnitXPMax("player")
    local montre = B.db.experience and max > 0 and UnitLevel("player") < GetMaxLevelForPlayerExpansion()
    xp:SetShown(montre)
    detail = reputation(montre and 4 or 0)
    txp:SetShown(montre or detail ~= nil)
    local bonus = montre and GetXPExhaustion and GetXPExhaustion() or 0
    if not B.Connu(bonus) then bonus = 0 end
    repos_:SetShown(bonus > 0)
    if not montre then txp:SetText(detail or "") return end
    if bonus > 0 then repos_:SetMinMaxValues(0, max) repos_:SetValue(math.min(max, UnitXP("player") + bonus)) end
    xp:SetMinMaxValues(0, max)
    xp:SetValue(UnitXP("player"), Enum.StatusBarInterpolation.ExponentialEaseOut)
    if xp.avant and UnitXP("player") ~= xp.avant then xp.gain = GetTime() end
    xp.avant = UnitXP("player")
    txp:SetFormattedText("Niveau %d   %.0f %%   reste %s", UnitLevel("player"), UnitXP("player") / max * 100, BreakUpLargeNumbers(max - UnitXP("player")) .. (bonus > 0 and "   repos " .. BreakUpLargeNumbers(bonus) or "") .. ((B.SeanceTexte and B.SeanceTexte() and "        " .. B.SeanceTexte() or "") .. (detail and "        " .. detail or "")))
  end
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "UPDATE_EXHAUSTION" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("sacs et expérience", function() places() experience() end))
  B.Garde("places", places)()
  B.Garde("touches des fenêtres", B.Raccourcis)()
  B.Garde("expérience", experience)()
  B.relit[#B.relit + 1] = experience

  local o, reste, ox = 0, 0, 0
  local pause_, etat_ = 0, nil
  r:SetScript("OnUpdate", B.Garde("dessin du menu", function(_, dt)
    local pres = barre:IsMouseOver(30, -20, -30, 20)
    o = B.Vers(o, pres and .8 or 0, dt, 9)
    fond:SetAlpha(o)
    -- Souris loin, tout est posé : rien à redessiner. L'expérience garde sa surbrillance, l'icône des sacs son rebond.
    local bas = select(2, GetCursorPosition()) / r:GetEffectiveScale() < 12
    local calme = not pres and not bas and not vise and o < .004 and ox < .004 and reste <= 0 and GetTime() - saut > .8 and GetTime() - (xp.gain or -99) > 2.6 and not plateau:IsShown()
    local etat = calme and (InCombatLockdown() and "c" or "r") .. tostring(B.db.modes.menu) .. tostring(B.apercu) or nil
    pause_ = etat and etat == etat_ and pause_ + dt or 0
    etat_ = etat
    if pause_ > 1.5 then B.menuVise = false return end
    local mx = B.Souris(barre)
    -- Au repos : seulement l'icône des sacs et ses places libres. Le menu se déplie à l'approche.
    local repos = InCombatLockdown() and .25 or .8
    local toujours = B.db.modes.menu == "toujours"
    for _, b in ipairs(boutons) do
      b.v = B.Vers(b.v, pres and 1 or (toujours or b.cle == "backpack" and B.Vise("menu", 1, pres) > 0) and repos or 0, dt, 9)
      b.i:SetAlpha(b.v)
      if b == sac then libre:SetAlpha(b.v) end
      -- Agrandissement selon la distance à la souris.
      b.z = B.Vers(b.z, pres and math.max(0, 1 - math.abs(mx - b.x) / 62) or 0, dt, 18)
      b.i:SetSize(23 + 13 * b.z, 23 + 13 * b.z)
      local y = 5 * b.z
      if b == sac then local s = GetTime() - saut if s < .7 then y = y + math.abs(math.sin(s * 9)) * 12 * (1 - s / .7) ^ 2 end end
      b.i:SetPoint("CENTER", 0, y)
      if vise == b then b.i:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else b.i:SetVertexColor(1, 1, 1) end
    end
    -- Le plateau reste ouvert le temps d'y monter la souris.
    if vise and vise.cle == "backpack" or plateau:IsShown() and plateau:IsMouseOver(10, -40, -10, 10) and (not vise or vise.cle == "backpack") then reste = .25 else reste = reste - dt end
    if not InCombatLockdown() or not plateau:IsProtected() then plateau:SetShown(reste > 0) end
    -- L'alerte de durabilité laisse la place au nom et aux sacs.
    B.menuVise = vise ~= nil or plateau:IsShown()
    nom:SetText(vise and (vise.cle == "backpack" and "Sacs   " .. (B.places or "") or vise.titre) or "")
    local _, y = B.Souris(r)
    ox = B.Vers(ox, y < 12 and 1 or 0, dt, 9)
    -- Surbrillance à chaque gain d'expérience.
    xp:SetAlpha(math.max(.35 + .65 * ox, 1 - (GetTime() - (xp.gain or -99)) / 2.5 * .65))
    rep:SetAlpha(xp:GetAlpha())
    txp:SetAlpha(ox)
  end))
end }
