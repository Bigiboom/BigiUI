local _, B = ...
-- La minicarte n'est pas touchée : BigiTools y lit la position du joueur, au pixel près.

-- Compteur de combat. Les chiffres viennent du compteur intégré au jeu : l'addon les range et les dessine.
-- Pendant un combat ils sont affichés sans pouvoir être lus : pas de pourcentage ni de détail des autres joueurs avant la fin.
local MODES = {
  { cle = "degats", nom = "Dégâts", t = "DamageDone", ps = true, cibles = true }, { cle = "dps", nom = "DPS", t = "Dps", ps = 1, cibles = true },
  { cle = "soins", nom = "Soins", t = "HealingDone", ps = true }, { cle = "hps", nom = "HPS", t = "Hps", ps = 1 },
  { cle = "menace", nom = "Menace", menace = true }, { cle = "absorbe", nom = "Absorptions", t = "Absorbs", ps = true },
  { cle = "subis", nom = "Dégâts subis", t = "DamageTaken", ps = true }, { cle = "evitables", nom = "Dégâts évitables", t = "AvoidableDamageTaken" },
  { cle = "coupes", nom = "Interruptions", t = "Interrupts", compte = true }, { cle = "dissipes", nom = "Dissipations", t = "Dispels", compte = true },
  { cle = "morts", nom = "Morts", t = "Deaths", mort = true }, { cle = "ennemis", nom = "Dégâts par ennemi", t = "EnemyDamageTaken", ennemi = true },
}
local PAR = {} for i, m in ipairs(MODES) do m.i = i PAR[m.cle] = m end
local ROUGE, GRISE = { 1, .42, .36 }, { .62, .7, .76 }
local function abrege(v) if v == nil then return "0" end return AbbreviateNumbers(v) end
local function chrono(s) s = math.max(0, math.floor(s or 0)) return ("%d:%02d"):format(s / 60, s % 60) end
local function couleur(x, m)
  if m and m.ennemi then return .86, .4, .36 end
  local c = x.classFilename and RAID_CLASS_COLORS[x.classFilename]
  if c then return c.r, c.g, c.b end
  return .5, .66, .74
end

B.modules[#B.modules + 1] = { "compteur", function()
  local G = B.GLACE
  local K = { mode = PAR[B.db.compteurMode or "degats"] or MODES[1], session = "cours" }
  B.Compteur = K
  local ok, raison = C_DamageMeter.IsDamageMeterAvailable()
  if ok and C_CVar.GetCVar("damageMeterEnabled") == "0" then pcall(C_CVar.SetCVar, "damageMeterEnabled", "1") end -- le relevé du jeu, coupé dans ses options, alimente ce compteur
  B.Note("compteur de dégâts", ok and "disponible" or "indisponible, " .. tostring(raison))
  if DamageMeter then B.Cacher(DamageMeter, true) end -- la fenêtre de Blizzard ; ses chiffres restent disponibles
  local TS, TM = Enum.DamageMeterSessionType, Enum.DamageMeterType

  -- Lecture ---------------------------------------------------------------------
  local function session(type_, s)
    s = s or K.session
    if type(s) == "number" then return C_DamageMeter.GetCombatSessionFromID(s, TM[type_]) end
    return C_DamageMeter.GetCombatSessionFromType(s == "tout" and TS.Overall or TS.Current, TM[type_])
  end
  local function source(type_, guid, creature)
    if not guid and not creature then return end
    if type(K.session) == "number" then return C_DamageMeter.GetCombatSessionSourceFromID(K.session, TM[type_], guid, creature) end
    return C_DamageMeter.GetCombatSessionSourceFromType(K.session == "tout" and TS.Overall or TS.Current, TM[type_], guid, creature)
  end
  local function menace()
    local mob = UnitExists("target") and UnitCanAttack("player", "target") and "target" or UnitExists("targettarget") and UnitCanAttack("player", "targettarget") and "targettarget" or UnitExists("boss1") and "boss1"
    local l, lu = {}, true
    if not mob then return { combatSources = l, maxAmount = 100 }, nil end
    local us = { "player", "pet" }
    if IsInRaid() then us = {} for i = 1, 40 do us[#us + 1] = "raid" .. i us[#us + 1] = "raidpet" .. i end elseif IsInGroup() then for i = 1, 4 do us[#us + 1] = "party" .. i us[#us + 1] = "partypet" .. i end end
    for _, u in ipairs(us) do
      if UnitExists(u) then
        local tient, _, part, _, brut = UnitDetailedThreatSituation(u, mob)
        local moi = UnitIsUnit(u, "player")
        if part ~= nil then
          if not B.Connu(part) then lu = false end
          l[#l + 1] = { name = B.NomComplet(u), classFilename = select(2, UnitClass(u)), totalAmount = part, brut = brut, tient = B.Connu(tient) and tient or nil, isLocalPlayer = u == "player" or B.Connu(moi) and moi or false, menace = true }
        end
      end
    end
    -- Le jeu protège parfois ces valeurs : l'ordre du groupe est alors gardé.
    if lu then table.sort(l, function(a, b) return a.totalAmount > b.totalAmount end) end
    return { combatSources = l, maxAmount = 100 }, mob
  end
  local function lis(m, s)
    if m.menace then return menace() end
    return session(m.t, s) or { combatSources = {}, maxAmount = 0 }
  end
  local function duree(s)
    local d = s and s.durationSeconds
    return d and B.Connu(d) and d > 0 and chrono(d) or nil
  end
  local function valeur(t, x, m, total)
    if m.menace then t:SetFormattedText("%.0f %%", x.totalAmount)
    elseif m.mort then t:SetText(x.deathTimeSeconds and B.Connu(x.deathTimeSeconds) and chrono(x.deathTimeSeconds) or "")
    elseif m.compte then t:SetFormattedText("%.0f", x.totalAmount)
    elseif m.ps == 1 then t:SetFormattedText("%.0f", x.amountPerSecond)
    elseif m.ps then
      if total and B.Connu(total) and B.Connu(x.totalAmount) and total > 0 then t:SetFormattedText("%s  |cffd3e0e7%.0f  %.0f %%|r", abrege(x.totalAmount), x.amountPerSecond, x.totalAmount / total * 100)
      else t:SetFormattedText("%s  |cffd3e0e7%.0f|r", abrege(x.totalAmount), x.amountPerSecond) end
    else t:SetText(abrege(x.totalAmount)) end
  end
  local function nomSession()
    if K.session == "tout" then return "Total" elseif type(K.session) == "number" then for _, s in ipairs(C_DamageMeter.GetAvailableCombatSessions() or {}) do if s.sessionID == K.session then return s.name end end return "Combat " .. K.session end
    return InCombatLockdown() and "Combat en cours" or "Dernier combat"
  end
  local grande
  local maj

  -- Petit format ------------------------------------------------------------------
  local r = B.Racine("BIGILUADegats", "tailleCompteur", "degats")
  local NB, HL, LP = math.max(3, math.min(12, math.floor(B.db.compteurLignes))), 26, B.db.compteurLarge
  -- Écran étroit (16:10, 4:3) : le compteur passe au-dessus du cadre de la cible, avec moins de lignes.
  local function largeur() return UIParent:GetWidth() * 1080 / math.max(1, UIParent:GetHeight()) end
  local VUES = NB -- lignes montrées : moins quand le compteur est relevé
  local function serre()
    if B.db.places.degats then return false end -- placé à la main : il ne bouge plus
    local e = B.db.tailleCompteur * (B.db.echelles.degats or 1)
    local t = B.db.tailleCadres * (B.db.echelles.cible or 1)
    local p = B.db.places.cible or { 0, 0 }
    local droite, bas = (252 + B.db.cadreLarge) * t + p[1], 154 * t + p[2]
    local sommet = (332 * t + p[2]) / e
    local touche = largeur() / 2 - (28 + LP) * e < droite and bas < (150 + 32 + NB * HL) * e
    return touche and bas < (110 + 32 + NB * HL) * e and p[2] < 100, touche and bas / e or nil, sommet
  end
  local f = CreateFrame("Frame", nil, r)
  K.petit = f
  f:SetSize(LP, 32 + NB * HL)
  -- Beaucoup de lames : le compteur monte d'un cran pour leur laisser la place.
  function B.CaleCompteur()
    local haut_, bas, sommet = serre()
    local y = haut_ and math.max(338, math.floor(sommet) + 6) or not B.db.places.degats and (B.demiLames or 0) > 480 and 150 or 110
    VUES = haut_ and math.min(NB, 5) or bas and math.max(3, math.min(NB, math.floor((bas - y - 32) / HL))) or NB
    f:SetHeight(32 + VUES * HL)
    f:ClearAllPoints() f:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -28, y)
    -- Sommet du compteur : la liste de quêtes s'arrête avant.
    B.compteurY = y
    B.compteurHaut = not B.db.places.degats and B.db.modes.degats ~= "jamais" and (y + 32 + VUES * HL) * B.db.tailleCompteur * (B.db.echelles.degats or 1) or nil
  end
  B.echelles[#B.echelles + 1] = function() B.CaleCompteur() end
  B.CaleCompteur()
  f:SetAlpha(0)
  B.Poignee("degats", "Compteur", r, "BOTTOMRIGHT", 0, 0, 0, 0)
  B.poignees[#B.poignees].sur = f
  -- Le premier déplacement part de la place affichée, relevée ou non.
  B.poignees[#B.poignees].depart = function() return { 0, (B.compteurY - 110) * B.db.tailleCompteur * (B.db.echelles.degats or 1) } end
  local titre = CreateFrame("Button", nil, f) titre:SetSize(190, 24) titre:SetPoint("TOPLEFT") titre:RegisterForClicks("LeftButtonUp", "RightButtonUp") titre:EnableMouseWheel(true)
  B.Fond(titre, .62)
  titre.t = B.Texte(titre, 17, "LEFT", "SemiBold") titre.t:SetPoint("LEFT")
  titre.s = B.Texte(titre, 14, "LEFT") titre.s:SetPoint("LEFT", titre.t, "RIGHT", 9, -1) titre.s:SetTextColor(.7, .78, .83)
  local function change(sens) K.Mode(MODES[(K.mode.i - 1 + sens) % #MODES + 1]) end
  titre:SetScript("OnClick", function(_, b) change(b == "RightButton" and -1 or 1) end)
  titre:SetScript("OnMouseWheel", function(_, s) change(-s) end)
  titre:SetScript("OnEnter", function() titre.t:SetTextColor(G[1], G[2], G[3]) GameTooltip:SetOwner(titre, "ANCHOR_TOPLEFT") GameTooltip:AddLine("Changer de mesure", 1, 1, 1) GameTooltip:AddLine("Clic ou molette", .82, .88, .91) GameTooltip:Show() end)
  titre:SetScript("OnLeave", function() titre.t:SetTextColor(1, 1, 1) GameTooltip:Hide() end)
  local outils = CreateFrame("Frame", nil, f) outils:SetSize(120, 24) outils:SetPoint("TOPRIGHT")
  local function icone(p, nom, taille, texte, action)
    local b = CreateFrame("Button", nil, p) b:SetSize(taille + 10, taille + 10) b.i = B.Image(b, nom, taille) b.i:SetPoint("CENTER") b.i:SetAlpha(.7)
    b:SetScript("OnEnter", function() b.i:SetAlpha(1) GameTooltip:SetOwner(b, "ANCHOR_TOP") GameTooltip:AddLine(type(texte) == "function" and texte() or texte, 1, 1, 1) GameTooltip:Show() end)
    b:SetScript("OnLeave", function() b.i:SetAlpha(.7) GameTooltip:Hide() end)
    b:SetScript("OnClick", function(...) action(...) if b:IsMouseOver() and b:IsVisible() then b:GetScript("OnEnter")(b) end end)
    return b
  end
  -- Tous les combats sont effacés : un second clic confirme.
  local arme
  local function efface()
    if not arme then arme = true B.Arme() if grande and grande.zero then grande.zero.t:SetText("Confirmer") end C_Timer.After(4, function() arme = nil if grande and grande.zero then grande.zero.t:SetText("Remettre à zéro") end end) return end
    if B.Double() then return end
    arme = nil if grande and grande.zero then grande.zero.t:SetText("Remettre à zéro") end
    C_DamageMeter.ResetAllCombatSessions() K.session = "cours" maj()
  end
  local bo = icone(outils, "ouvre", 15, "Ouvrir le détail", function() K.Ouvre() end) bo:SetPoint("RIGHT")
  local function fixe() return B.db.modes.degats == "toujours" end
  local bs = icone(outils, "epingle", 15, function() return fixe() and "Toujours affiché" or "S'efface hors combat" end, function() B.db.modes.degats = not fixe() and "toujours" or nil end) bs:SetPoint("RIGHT", bo, "LEFT")
  local bt = icone(outils, "scroll-text", 15, function() return "Affiché : " .. nomSession() end, function() K.session = K.session == "cours" and "tout" or "cours" maj() end) bt:SetPoint("RIGHT", bs, "LEFT")
  local bg = icone(outils, "gomme", 15, function() return arme and "Cliquer encore pour tout effacer" or "Remettre à zéro" end, efface) bg:SetPoint("RIGHT", bt, "LEFT")
  local L = {}
  for i = 1, NB do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(LP, HL - 3) b:SetPoint("TOPLEFT", 0, -30 - (i - 1) * HL)
    b.j = B.BarreRonde(b, G, nil, 30) b.j:SetSize(LP, HL - 3) b.j:SetPoint("TOPLEFT") b.j.fond:SetVertexColor(.02, .03, .04, .74)
    b.x = CreateFrame("Frame", nil, b) b.x:SetAllPoints() b.x:SetFrameLevel(b.j:GetFrameLevel() + 2)
    b.n = B.Texte(b.x, 15, "LEFT") b.n:SetPoint("LEFT", 9, 0) b.n:SetPoint("RIGHT", -112, 0) b.n:SetWordWrap(false)
    b.v = B.Texte(b.x, 15, "RIGHT", "SemiBold") b.v:SetPoint("RIGHT", -10, 0)
    b.l = B.Aplat(b.x, 1, 1, 1, .1, "BACKGROUND") b.l:SetAlpha(0)
    b:SetScript("OnEnter", function() b.l:SetAlpha(1) end) b:SetScript("OnLeave", function() b.l:SetAlpha(0) end)
    b:SetScript("OnClick", function() if b.donnee then K.Ouvre(b.donnee) end end)
    b:Hide()
    L[i] = b
  end
  local rien = B.Texte(f, 15, "LEFT") rien:SetPoint("TOPLEFT", 1, -36) rien:SetTextColor(.7, .78, .83)
  local function remplit(b, x, m, s, rang, total)
    b.donnee = x
    b:SetShown(x ~= nil)
    if not x then return end
    b.j:SetMinMaxValues(0, m.mort and 1 or s.maxAmount or 1)
    b.j:SetValue(m.mort and 1 or x.totalAmount, Enum.StatusBarInterpolation.ExponentialEaseOut)
    local r_, g, bl = couleur(x, m)
    if x.tient then r_, g, bl = ROUGE[1], ROUGE[2], ROUGE[3] end
    b.j:SetStatusBarColor(r_ * .62, g * .62, bl * .62)
    b.n:SetFormattedText("|cffe2ebf0%d|r  %s", rang, x.name or "?")
    valeur(b.v, x, m, total)
    b.v:SetTextColor(1, 1, 1) b.n:SetTextColor(1, 1, 1)
  end
  local function petit()
    local m = K.mode
    local s, mob = lis(m)
    local l = s.combatSources or {}
    titre.t:SetText(m.nom)
    titre.s:SetText(m.menace and (mob and "sur la cible" or "") or (K.session == "tout" and "total" or type(K.session) == "number" and "historique" or "") .. (duree(s) and (K.session ~= "cours" and "  " or "") .. duree(s) or ""))
    -- Le joueur reste visible : s'il est plus bas, il prend la dernière ligne.
    local moi
    for i, x in ipairs(l) do if x.isLocalPlayer then moi = i break end end
    for i, b in ipairs(L) do
      local k = i == VUES and moi and moi > VUES and moi or i
      remplit(b, i <= VUES and l[k] or nil, m, s, k)
    end
    rien:SetText(#l == 0 and (m.menace and not mob and "Aucun ennemi ciblé." or "Aucune donnée.") or "")
    if InCombatLockdown() and #l > 0 then B.Note("compteur en combat", m.nom .. " affiché en direct") end
  end

  -- Grand format : mesures et combats à gauche, joueurs au milieu, détail à droite. --------------
  local vueD, choix = "sorts", nil
  local function memeJoueur(x)
    if not choix or choix.cache then return false end
    if choix.menace or x.menace then return choix.menace and x.menace and B.Connu(x.name) and B.Connu(choix.nom) and x.name == choix.nom or false end
    if x.isLocalPlayer ~= nil and choix.moi then return x.isLocalPlayer end
    if B.Connu(x.sourceGUID) and choix.guid then return x.sourceGUID == choix.guid and x.sourceCreatureID == choix.creature end
    -- Un ennemi peut ne porter que le numéro de son espèce.
    if not choix.guid and choix.creature then return B.Connu(x.sourceCreatureID) and x.sourceCreatureID == choix.creature end
    return false
  end
  -- Un joueur mort deux fois a deux lignes : chacune a son récit.
  local function memeLigne(x) return memeJoueur(x) and (not K.mode.mort or not choix.mort or not B.Connu(x.deathRecapID) or not B.Connu(choix.mort) or x.deathRecapID == choix.mort) end
  local perdu
  local function choisit(x)
    perdu = nil
    if not x or x.menace then choix = x and { nom = x.name, code = x.classFilename, menace = true } or nil return end
    choix = { nom = x.name, code = x.classFilename, moi = x.isLocalPlayer or nil, creature = B.Connu(x.sourceCreatureID) and x.sourceCreatureID or nil, mort = x.deathRecapID }
    if x.isLocalPlayer then choix.guid = UnitGUID("player") elseif B.Connu(x.sourceGUID) then choix.guid = x.sourceGUID end
    if K.mode.ennemi then choix.moi = nil end
    -- Le jeu cache parfois qui est ce joueur : aucun chiffre plutôt que ceux d'un autre.
    choix.cache = not (choix.moi or choix.guid or choix.creature) or nil
  end
  local function fiche(p, x, y)
    local c = CreateFrame("Frame", nil, p) c:SetSize(100, 44) c:SetPoint("TOPLEFT", x, y)
    c.v = B.Texte(c, 22, "LEFT", "Light") c.v:SetPoint("TOPLEFT") c.n = B.Texte(c, 14, "LEFT") c.n:SetPoint("TOPLEFT", 0, -25) c.n:SetTextColor(.7, .78, .83)
    return c
  end
  local function sorts()
    local l, m = {}, K.mode
    if not choix then return l end
    if m.menace then return l end
    if m.mort then
      local id = choix.mort
      if not B.Connu(id) or not id or id == 0 or not C_DeathRecap.HasRecapEvents(id) then return l end
      local e = C_DeathRecap.GetRecapEvents(id) or {}
      local pv, fin = C_DeathRecap.GetRecapMaxHealth(id), 0
      for _, x in ipairs(e) do fin = math.max(fin, x.timestamp or 0) end
      for _, x in ipairs(e) do
        l[#l + 1] = { sort = x.spellId, nom = x.spellName or "Attaque", sous = x.sourceName or "", quand = fin - (x.timestamp or fin), v = x.amount or 0, texte = abrege(x.amount or 0), part = pv and pv > 0 and (x.currentHP or 0) / pv or 0, mort = true }
      end
      return l
    end
    if not choix.guid and not choix.creature then return l end
    if vueD == "cibles" and m.cibles then
      if InCombatLockdown() then return l end
      for _, en in ipairs((session("EnemyDamageTaken") or {}).combatSources or {}) do
        if B.Connu(en.sourceGUID) or B.Connu(en.sourceCreatureID) then
          local s = source("EnemyDamageTaken", en.sourceGUID, en.sourceCreatureID)
          for _, c in ipairs(s and s.combatSpells or {}) do local d = c.combatSpellDetails if d and B.Connu(d.unitName) and d.unitName == choix.nom then l[#l + 1] = { nom = en.name, v = d.amount and d.amount > 0 and d.amount or c.totalAmount, cible = true } end end
        end
      end
      table.sort(l, function(a, b) return a.v > b.v end)
      local haut, tout = l[1] and l[1].v or 1, 0 for _, x in ipairs(l) do tout = tout + x.v end
      for _, x in ipairs(l) do x.haut, x.tout, x.texte = haut, tout, abrege(x.v) end
      return l
    end
    local s = source(m.t, choix.guid, choix.creature)
    for _, c in ipairs(s and s.combatSpells or {}) do
      local d = c.combatSpellDetails
      local x = { sort = c.spellID, v = c.totalAmount, haut = s.maxAmount, tout = s.totalAmount, ps = c.amountPerSecond, compte = m.compte }
      if m.ennemi and d then x.nom, x.code, x.sort = d.unitName, d.unitClassFilename, nil
      else
        x.nom = C_Spell.GetSpellName(c.spellID)
        local e = {}
        if B.Connu(c.creatureName) and c.creatureName ~= "" then e[#e + 1] = c.creatureName end
        if m.cle == "subis" and d and B.Connu(d.unitName) and d.unitName ~= "" then e[#e + 1] = d.unitName end
        if B.Connu(c.isAvoidable) and c.isAvoidable then e[#e + 1] = "|cffff8a70évitable|r" end
        if B.Connu(c.isDeadly) and c.isDeadly then e[#e + 1] = "|cffff5a4amortel|r" end
        x.sous = table.concat(e, "   ")
      end
      l[#l + 1] = x
    end
    return l
  end
  local function construit()
    local g
    g = B.Fen({ cle = "compteur", titre = "Compteur", l = 1080, h = 620, y = 20, maj = B.Garde("détail du compteur", function(_, neuf) K.Grand(neuf) end) })
    grande = g
    local dos = CreateFrame("Frame", nil, g) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, g:GetFrameLevel() - 1)) dos:EnableMouse(true)
    local om = dos:CreateTexture(nil, "BACKGROUND", nil, -8) om:SetTexture(B.IMG .. "nuit") om:SetPoint("TOPLEFT", -60, 46) om:SetPoint("BOTTOMRIGHT", 60, -70) om:SetVertexColor(0, 0, 0, .8)
    B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
    g.lum = B.Lumiere(dos, "lueur", 700, 420, G, .16, "BACKGROUND", 3) g.lum:SetPoint("CENTER", dos, "TOPLEFT", 200, -20)
    g.note = B.Texte(g, 17, "LEFT") g.note:SetPoint("BOTTOMLEFT", g.titre, "BOTTOMRIGHT", 18, 6) g.note:SetTextColor(.78, .85, .89)
    -- Mesures
    g.modes = B.Liste(g, 210, #MODES * 30, 30, function(b)
      b.lame = CreateFrame("Frame", nil, b) b.lame:SetPoint("LEFT") b.lame:SetSize(4, 18) B.Aplat(b.lame, G[1], G[2], G[3], 1) b.lame:SetAlpha(0)
      b.t = B.Texte(b, 18, "LEFT") b.t:SetPoint("LEFT", 14, 0)
      b:SetScript("OnEnter", function() b.t:SetTextColor(1, 1, 1) end) b:SetScript("OnLeave", function() b.Peint() end)
      function b.Peint() local la = b.donnee == K.mode b.lame:SetAlpha(la and 1 or 0) local k = la and 1 or .7 b.t:SetTextColor(k, la and 1 or .78, la and 1 or .83) end
      b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) K.Mode(b.donnee) end)
    end, function(b, m) b.t:SetText(m.nom) b.Peint() end)
    g.modes:SetPoint("TOPLEFT", 0, -66)
    local ts = B.Texte(g, 15, "LEFT", "SemiBold") ts:SetPoint("TOPLEFT", 0, -440) ts:SetText("Combats") ts:SetTextColor(G[1], G[2], G[3])
    g.sessions = B.Liste(g, 210, 150, 26, function(b)
      b.t = B.Texte(b, 15, "LEFT") b.t:SetPoint("LEFT", 14, 0) b.t:SetSize(140, 20) b.t:SetWordWrap(false) b.d = B.Texte(b, 14, "RIGHT") b.d:SetPoint("RIGHT", -8, 0) b.d:SetTextColor(.62, .7, .76)
      b.p = B.Image(b, "rond", 7) b.p:SetPoint("LEFT", 1, 0) b.p:SetVertexColor(G[1], G[2], G[3])
      b:SetScript("OnEnter", function() b.t:SetTextColor(1, 1, 1) end) b:SetScript("OnLeave", function() b.Peint() end)
      function b.Peint() local la = b.donnee and b.donnee.s == K.session b.p:SetShown(la) local k = la and 1 or .74 b.t:SetTextColor(k, k + (la and 0 or .06), k + (la and 0 or .1)) end
      b:SetScript("OnClick", function() K.session = b.donnee.s choix, perdu = nil, nil maj(true) end)
    end, function(b, d) b.t:SetText(d.nom) b.d:SetText(d.d or "") b.Peint() end)
    g.sessions:SetPoint("TOPLEFT", 0, -464)
    -- Joueurs
    g.joueurs = B.Liste(g, 400, 520, 40, function(b)
      b.j = B.BarreRonde(b, G, nil, 40) b.j:SetPoint("TOPLEFT", 0, -2) b.j:SetSize(392, 36) b.j.fond:SetVertexColor(1, 1, 1, .05)
      b.x = CreateFrame("Frame", nil, b) b.x:SetAllPoints() b.x:SetFrameLevel(b.j:GetFrameLevel() + 2)
      b.n = B.Texte(b.x, 18, "LEFT") b.n:SetPoint("LEFT", 14, 0) b.n:SetPoint("RIGHT", -170, 0) b.n:SetWordWrap(false)
      b.v = B.Texte(b.x, 16, "RIGHT", "SemiBold") b.v:SetPoint("RIGHT", -18, 0)
      b.o = B.Bord(b.x, 6, 1, 1, 1, .8) b.o:SetAlpha(0)
      b.l = B.Aplat(b.x, 1, 1, 1, .07, "BACKGROUND") b.l:SetAlpha(0)
      b:SetScript("OnEnter", function() b.l:SetAlpha(1) end) b:SetScript("OnLeave", function() b.l:SetAlpha(0) end)
      b:SetScript("OnClick", function() choisit(b.donnee) PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) K.Grand(false, true) end)
    end, function(b, x, k) remplit(b, x, K.mode, g.s or {}, k, g.s and g.s.totalAmount) b.o:SetAlpha(memeLigne(x) and .55 or 0) end)
    g.joueurs:SetPoint("TOPLEFT", 240, -66)
    -- Détail
    g.choisir = B.Texte(g, 18, "LEFT") g.choisir:SetPoint("TOPLEFT", 676, -64) g.choisir:SetSize(400, 50) g.choisir:SetTextColor(.78, .85, .89) g.choisir:SetText("Choisir un joueur dans la liste pour voir son détail.") g.choisir:Hide()
    local d = CreateFrame("Frame", nil, g) d:SetSize(400, 560) d:SetPoint("TOPLEFT", 676, -60) g.d = d
    d.nom = B.Texte(d, 30, "LEFT", "Light") d.nom:SetPoint("TOPLEFT") d.nom:SetSize(400, 36) d.nom:SetWordWrap(false)
    d.f = {} for i = 1, 8 do d.f[i] = fiche(d, ((i - 1) % 4) * 101, -46 - math.floor((i - 1) / 4) * 50) end
    d.onglets = B.Segments(d, { "Sorts", "Cibles" }, function(i) vueD = i == 1 and "sorts" or "cibles" K.Grand(false, true) end, 16, 22) d.onglets:SetPoint("TOPLEFT", 0, -150) d.onglets.Va(1, true)
    d.liste = B.Liste(d, 410, 360, 42, function(b)
      b.i = b:CreateTexture(nil, "ARTWORK") b.i:SetSize(30, 30) b.i:SetPoint("LEFT", 0, 0) b.i:SetTexCoord(.08, .92, .08, .92) B.Rond(b.i)
      b.n = B.Texte(b, 16, "LEFT") b.n:SetPoint("TOPLEFT", 40, -4) b.n:SetSize(230, 20) b.n:SetWordWrap(false)
      b.v = B.Texte(b, 16, "RIGHT", "SemiBold") b.v:SetPoint("TOPRIGHT", -6, -4)
      b.s = B.Texte(b, 13, "LEFT") b.s:SetPoint("LEFT", b.n, "RIGHT", 4, 0) b.s:SetTextColor(.66, .74, .8)
      b.j = B.BarreRonde(b, G) b.j:SetPoint("BOTTOMRIGHT", -6, 7) b.j:SetSize(356, 5)
      b:SetScript("OnEnter", function() local x = b.donnee if x and x.sort and B.Connu(x.sort) and x.sort > 0 then GameTooltip:SetOwner(b, "ANCHOR_RIGHT") GameTooltip:SetSpellByID(x.sort) GameTooltip:Show() end end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end, function(b, x)
      b.i:SetShown(x.sort ~= nil) if x.sort ~= nil then b.i:SetTexture(C_Spell.GetSpellTexture(x.sort)) end
      b.n:ClearAllPoints() b.n:SetPoint("TOPLEFT", x.sort ~= nil and 40 or 2, -4) b.j:SetWidth(x.sort ~= nil and 356 or 394)
      b.n:SetSize((x.mort and 262 or 270) - (x.sort ~= nil and 38 or 0), 20)
      b.n:SetText(x.nom or "?")
      b.s:SetText("")
      if x.sous and x.sous ~= "" then b.n:SetText((x.nom or "?") .. "   |cff9fb4bd" .. x.sous .. "|r") end
      local r_, g_, b_ = couleur({ classFilename = x.code or choix and choix.code }, nil)
      if x.mort then
        b.j:SetMinMaxValues(0, 1) b.j:SetValue(x.part) b.j:SetStatusBarColor(ROUGE[1], ROUGE[2], ROUGE[3]) b.v:SetText("|cff9fb4bd" .. (x.quand > .05 and ("%.1f s avant"):format(x.quand):gsub("%.", ",") or "coup fatal") .. "|r   -" .. x.texte)
      else
        b.j:SetMinMaxValues(0, x.haut or 1) b.j:SetValue(x.v) b.j:SetStatusBarColor(r_, g_, b_)
        if B.Connu(x.v) and B.Connu(x.tout) and x.tout and x.tout > 0 then b.v:SetFormattedText(x.compte and "%.0f  |cff9fb4bd%.0f %%|r" or "%s  |cff9fb4bd%.0f %%|r", x.compte and x.v or abrege(x.v), x.v / x.tout * 100) else b.v:SetFormattedText("%s", abrege(x.v)) end
      end
    end)
    d.liste:SetPoint("TOPLEFT", 0, -194)
    d.vide = B.Texte(d, 17, "LEFT") d.vide:SetPoint("TOPLEFT", 0, -200) d.vide:SetWidth(380) d.vide:SetTextColor(.78, .85, .89)
    g.rien = B.Texte(g, 18, "LEFT") g.rien:SetPoint("TOPLEFT", 244, -78) g.rien:SetTextColor(.78, .85, .89)
    -- Actions
    g.zero = B.Bouton(g, 150, 32, "Remettre à zéro", efface) g.zero:SetPoint("TOPRIGHT", -50, -4)
    g.dit = B.Bouton(g, 170, 32, "Envoyer au groupe", function() K.Annonce() end) g.dit:SetPoint("RIGHT", g.zero, "LEFT", -12, 0)
  end
  local function chiffre(type_, ps)
    local s = session(type_)
    for _, x in ipairs(s and s.combatSources or {}) do if memeJoueur(x) then return ps and x.amountPerSecond or x.totalAmount end end
    return 0
  end
  -- « neuf » : la liste revient en haut. « detail » : seul le panneau de droite a changé.
  function K.Grand(neuf, detail)
    local g = grande
    if not g or not g.temoin:IsShown() then return end
    local m = K.mode
    local s, mob = lis(m)
    g.s = s
    local l = s.combatSources or {}
    g.titre:SetText(m.nom)
    g.note:SetText(m.menace and (mob and UnitName(mob) or "") or nomSession() .. (duree(s) and "   " .. duree(s) or ""))
    if not detail then
      g.modes.Donne(MODES)
      local c = { { nom = InCombatLockdown() and "En cours" or "Dernier combat", s = "cours" }, { nom = "Total", s = "tout" } }
      local h = C_DamageMeter.GetAvailableCombatSessions() or {}
      for i = #h, 1, -1 do c[#c + 1] = { nom = h[i].name and h[i].name ~= "" and h[i].name or "Combat " .. i, s = h[i].sessionID, d = chrono(h[i].durationSeconds) } end
      g.sessions.Donne(c)
    end
    local trouve, masque = false, false
    for _, x in ipairs(l) do if issecretvalue(x.sourceGUID) then masque = true end end
    for _, x in ipairs(l) do if memeLigne(x) then trouve = true if m.mort then choix.mort = x.deathRecapID end choix.nom = x.name end end
    if not trouve then for _, x in ipairs(l) do if memeJoueur(x) then trouve = true if m.mort then choix.mort = x.deathRecapID end choix.nom = x.name end end end
    -- Identité cachée pendant le combat : après, le joueur est à choisir de nouveau, aucun autre ne prend sa place.
    if choix and choix.cache and not InCombatLockdown() then choix, perdu = nil, true end
    g.choisir:SetShown(perdu and not choix and #l > 0)
    -- Joueur choisi avant le combat et masqué depuis : il reste choisi, sa ligne revient à la fin.
    local attend = not trouve and masque and choix and choix.guid and true
    if perdu and not choix or attend then
    elseif not trouve and not choix or not trouve and not choix.cache then
      local q for _, x in ipairs(l) do if x.isLocalPlayer and not m.ennemi then q = x end end
      choisit(q or l[1])
    end
    g.joueurs.Donne(l, neuf)
    g.rien:SetText(#l == 0 and (m.menace and (mob and "Personne n'a encore de menace." or "Ciblez un ennemi pour voir la menace.") or "Aucune donnée pour ce combat.") or "")
    g.dit:SetShown(IsInGroup() and #l > 0 and not InCombatLockdown() and not m.menace)
    local d = g.d
    d:SetShown(choix ~= nil)
    if not choix then return end
    d.nom:SetText(choix.nom) if m.ennemi then d.nom:SetTextColor(1, .62, .56) else d.nom:SetTextColor(B.Classe(choix.code)) end
    local cs = {}
    if m.menace then
      for _, x in ipairs(l) do if B.Connu(x.name) and B.Connu(choix.nom) and x.name == choix.nom then cs = { { "Menace", ("%s"), x.brut and abrege(x.brut) or "" } } end end
    elseif not m.ennemi and not choix.cache and not attend then -- masqué : pas de faux zéros
      cs = { { "Dégâts", "%s", abrege(chiffre("DamageDone")) }, { "DPS", "%.0f", chiffre("Dps", true) }, { "Soins", "%s", abrege(chiffre("HealingDone")) }, { "HPS", "%.0f", chiffre("Hps", true) },
        { "Subis", "%s", abrege(chiffre("DamageTaken")) }, { "Évitables", "%s", abrege(chiffre("AvoidableDamageTaken")) }, { "Interruptions", "%.0f", chiffre("Interrupts") }, { "Dissipations", "%.0f", chiffre("Dispels") } }
    end
    for i, c in ipairs(d.f) do c:SetShown(cs[i] ~= nil) if cs[i] then c.n:SetText(cs[i][1]) c.v:SetFormattedText(cs[i][2], cs[i][3]) end end
    d.onglets:SetShown(m.cibles or false)
    if not m.cibles and vueD ~= "sorts" then vueD = "sorts" d.onglets.Va(1, true) end
    local e = attend and {} or sorts()
    d.liste:SetPoint("TOPLEFT", 0, m.cibles and -194 or m.ennemi and -56 or -160)
    d.liste.Donne(e, detail)
    d.vide:SetText(#e > 0 and "" or m.menace and "100 % : la cible attaque ce joueur. Un autre joueur la récupère en atteignant 100 %. La distance est déjà prise en compte." or InCombatLockdown() and "Le jeu protège ce détail pendant le combat. Il s'affiche dès la fin." or "Pas de détail pour cette ligne.")
  end
  function K.Mode(m)
    K.mode = m B.db.compteurMode = m.cle
    if m.ennemi or m.menace or choix and (choix.menace or not choix.guid) then choix = nil end
    perdu = nil
    maj(true)
  end
  function K.Ouvre(x)
    if x then choisit(x) end
    if not grande then construit() end
    if grande.temoin:IsShown() then K.Grand() else grande.temoin:Show() end
  end
  function K.Bascule() if grande and grande.temoin:IsShown() then grande.temoin:Hide() else K.Ouvre() end end
  function K.Annonce()
    local canal = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or IsInRaid() and "RAID" or IsInGroup() and "PARTY"
    if not canal or InCombatLockdown() then return end
    if C_ChatInfo.InChatMessagingLockdown() then UIErrorsFrame:AddMessage("Le jeu bloque les messages ici pour le moment.", 1, .4, .35) return end
    local m, s = K.mode, lis(K.mode)
    C_ChatInfo.SendChatMessage(m.nom .. ", " .. nomSession():lower() .. (duree(s) and " (" .. duree(s) .. ")" or ""), canal)
    for i = 1, math.min(5, #s.combatSources) do
      local x = s.combatSources[i]
      if B.Connu(x.name) then C_ChatInfo.SendChatMessage(("%d. %s : %s"):format(i, x.name, m.mort and chrono(x.deathTimeSeconds) or m.compte and tostring(x.totalAmount) or m.ps == 1 and ("%.0f"):format(x.amountPerSecond) or abrege(x.totalAmount) .. (m.ps and (" (%.0f par seconde)"):format(x.amountPerSecond) or "")), canal) end
    end
  end
  maj = B.Garde("compteur", function(neuf) petit() K.Grand(neuf) end)
  K.Maj = maj

  local fin = -99
  local e = CreateFrame("Frame")
  e:RegisterEvent("PLAYER_REGEN_ENABLED") e:RegisterEvent("PLAYER_REGEN_DISABLED") e:RegisterEvent("PLAYER_TARGET_CHANGED") e:RegisterEvent("DAMAGE_METER_RESET")
  -- Mort ou sorti du combat avant les autres : le jeu continue de compter, la mesure suit.
  e:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED") e:RegisterEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED")
  local prevu
  e:SetScript("OnEvent", function(_, n)
    if n == "PLAYER_REGEN_ENABLED" then fin = GetTime() C_Timer.After(.5, maj)
    elseif n == "PLAYER_REGEN_DISABLED" then if type(K.session) == "number" then K.session = "cours" end
    elseif n:find("SESSION_UPDATED") then if not prevu and not InCombatLockdown() then prevu = true C_Timer.After(.5, function() prevu = nil if not InCombatLockdown() then maj() end end) end
    elseif n == "PLAYER_TARGET_CHANGED" then if K.mode.menace then maj() end
    else C_Timer.After(.1, maj) end
  end)
  C_Timer.NewTicker(.5, function() if InCombatLockdown() then maj() end end)
  local o, oo = 0, 0
  e:SetScript("OnUpdate", B.Garde("affichage du compteur", function(_, dt)
    local dessus = f:IsMouseOver(10, -10, -10, 10)
    local but = (dessus or GetTime() - fin < B.db.compteurApres) and 1 or InCombatLockdown() and B.db.degatsCombat and .8 or 0
    but = B.Vise("degats", but, dessus)
    if but == 1 and not dessus and not (GetTime() - fin < B.db.compteurApres) then but = .8 end
    but = but * B.Opacite("degats")
    if grande and grande.temoin:IsShown() then but = 0 end
    o = B.Vers(o, but, dt, 6) oo = B.Vers(oo, dessus and 1 or 0, dt, 10)
    f:SetAlpha(o) outils:SetAlpha(oo)
    bs.i:SetVertexColor(fixe() and G[1] or 1, fixe() and G[2] or 1, fixe() and G[3] or 1)
  end))
  maj()
end }
