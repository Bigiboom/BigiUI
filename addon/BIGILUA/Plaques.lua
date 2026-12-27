local _, B = ...
-- Barres au-dessus des ennemis : nom, niveau, vie, incantation, effets du joueur au-dessus, améliorations à droite.
local L, H = 168, 14
local plaques, actives = setmetatable({}, { __mode = "k" }), {}
B.plaquesActives = actives

local function vie(c)
  local v, m = B.Sante(c.unite)
  B.Vie(c.vie, v, m, c.unite)
  B.EcritPart(c.pct, "%.0f %%", c.unite)
end
local MENACE = { 1, .58, .15 }
B.MENACE = MENACE
local function identite(c, sansQuete)
  local u = c.unite
  local r, g, b = B.Couleur(u)
  -- En groupe : orange quand l'ennemi vise le joueur.
  local m = B.db.plaqueMenace and IsInGroup() and UnitThreatSituation("player", u)
  if m and B.Connu(m) and m >= 2 then r, g, b = unpack(B.Teinte("menace", MENACE)) end
  c.vie:SetStatusBarColor(r, g, b)
  c.nom:SetText(B.NomComplet(u))
  local n, e = UnitLevel(u), UnitClassification(u)
  local d = n > 0 and GetQuestDifficultyColor(n) or { r = 1, g = .3, b = .25 }
  c.niv:SetText((n < 0 and "??" or n) .. (e ~= "normal" and e ~= "minus" and e ~= "trivial" and "+" or ""))
  c.niv:SetTextColor(d.r, d.g, d.b)
  B.Marque(c.marque, u)
  -- Monstre d'une quête en cours : un losange doré, et ce qu'il reste à faire.
  -- L'infobulle du jeu donne l'avancement : elle n'est relue que si la quête ou l'ennemi change.
  if not sansQuete then c.lie, c.compte = false, nil if B.db.plaqueQuete then c.lie, c.compte = B.QueteUnite(u) end end
  local lie, compte = c.lie, c.compte
  c.quete:SetShown(lie and true or false)
  if lie then
    c.quete.t:SetText(compte or "")
    c.quete:SetPoint("RIGHT", c.corps, "LEFT", c.marque:IsShown() and -34 or -6, 0)
  end
end
local function presence(c, v) c.corps:SetAlpha(v) end
local function anneau(c, v)
  c.vise:SetAlpha(math.max(0, math.min(1, v))) c.corps:SetScale(B.db.plaqueGrossit and 1 + .14 * v or 1)
  c.lames[1]:SetPoint("RIGHT", c.vise, "LEFT", -1 - 26 * (1 - v), 0) c.lames[2]:SetPoint("LEFT", c.vise, "RIGHT", 1 + 26 * (1 - v), 0)
end
local function cible(c)
  local v = UnitIsUnit(c.unite, "target")
  v = B.Connu(v) and v or false
  -- La cible grandit et s'entoure ; les autres s'effacent un peu.
  if v then B.Ressort(c, "m_c", 1, anneau, 380, 22) else B.Anime(c, "m_c", 0, 16, anneau) end
  B.Anime(c, "m_a", (v or not UnitExists("target")) and 1 or B.db.plaqueAutres, 12, presence)
end

local function cree(p)
  local c = CreateFrame("Frame", nil, p)
  c.auras = {}
  c:SetSize(L, H)
  c:SetPoint("CENTER", p, "CENTER")
  -- Seul le dessin grandit : les effets gérés par le jeu restent en place.
  c.corps = CreateFrame("Frame", nil, c)
  c.corps:SetSize(L, H)
  c.corps:SetPoint("CENTER")
  local k = c.corps
  c.m_c, c.m_a = 0, 0
  B.SurDecor(c)
  B.Ombre(k, .38)
  B.Lamelle(k, .02, .03, .04, .92)
  c.vie = B.BarreRonde(k, B.ROUGE, 3, 30)
  c.vie:SetPoint("TOPLEFT", 2, -2)
  c.vie:SetSize(L - 4, H - 4)
  c.vie:SetFrameLevel(k:GetFrameLevel() + 3)
  B.Trainee(c.vie, 3)
  local t = CreateFrame("Frame", nil, k)
  t:SetAllPoints()
  t:SetFrameLevel(c.vie:GetFrameLevel() + 2)
  c.niv = B.Texte(t, 13, "LEFT") c.niv:SetPoint("BOTTOMLEFT", t, "TOPLEFT", 3, 2)
  c.pct = B.Texte(t, 12, "CENTER") c.pct:SetPoint("CENTER", 0, 0)
  c.nom = B.Texte(t, 14, "LEFT") c.nom:SetHeight(16) c.nom:SetWordWrap(false)
  c.nom:SetPoint("BOTTOMLEFT", c.niv, "BOTTOMRIGHT", 5, 0) c.nom:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", -2, 2)
  c.niv:SetShown(B.db.plaqueNiveau) c.nom:SetShown(B.db.plaqueNom) c.pct:SetShown(B.db.plaquePct)
  c.marque = t:CreateTexture(nil, "OVERLAY")
  c.marque:SetTexture([[Interface\TargetingFrame\UI-RaidTargetingIcons]])
  c.marque:SetSize(24, 24)
  c.marque:SetPoint("RIGHT", t, "LEFT", -6, 2)
  c.quete = CreateFrame("Frame", nil, t) c.quete:SetSize(14, 14) c.quete:Hide()
  B.Lumiere(c.quete, "lueur", 44, 44, B.OR, .4, "BACKGROUND"):SetPoint("CENTER")
  c.quete.i = B.Image(c.quete, "epingle", 16, "ARTWORK") c.quete.i:SetPoint("CENTER") c.quete.i:SetVertexColor(B.OR[1], B.OR[2], B.OR[3])
  c.quete.t = B.Texte(c.quete, 13, "RIGHT", "SemiBold") c.quete.t:SetPoint("RIGHT", c.quete, "LEFT", -3, 0) c.quete.t:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  c.vise = CreateFrame("Frame", nil, t)
  c.vise:SetPoint("TOPLEFT", -2, 2)
  c.vise:SetPoint("BOTTOMRIGHT", 2, -2)
  -- Marqueurs de cible de chaque côté.
  c.lames = {}
  for i = 1, 2 do
    local x = CreateFrame("Frame", nil, c.vise)
    x:SetSize(4, H + 12)
    B.Lamelle(x, .557, .863, .91, 1)
    B.Lumiere(x, "lueur", 26, 38, B.GLACE, .24, "BACKGROUND"):SetPoint("CENTER")
    c.lames[i] = x
  end
  anneau(c, 0)
  B.BarreSort(c, L, 18, 13, -5)
  B.Garde("effets sur les plaques", function()
    local D = B.db
    if D.plaqueDebuffs > 0 then B.Auras(c, "target", true, { { filtre = "HARMFUL|PLAYER", taille = D.plaqueTaille, max = D.plaqueDebuffs } }, false, { "BOTTOMLEFT", "TOPLEFT", 0, 24, math.max(L, D.plaqueTaille * 7) }) end
    if D.plaqueBuffs > 0 then B.Auras(c, "target", true, { { filtre = "HELPFUL", taille = math.floor(D.plaqueTaille * .77), max = D.plaqueBuffs } }, false, { "LEFT", "RIGHT", 28, 0, D.plaqueTaille * 4 }) end
  end)()
  return c
end

local function ajoute(u)
  local p = C_NamePlate.GetNamePlateForUnit(u)
  if not p then return end
  local c, d = plaques[p], p.UnitFrame
  local mienne = UnitCanAttack("player", u) and not UnitNameplateShowsWidgetsOnly(u) and not UnitIsGameObject(u)
  if not mienne then
    actives[u] = nil
    if c then c:Hide() end
    if d then d:SetAlpha(1) end
    return
  end
  if not c then c = cree(p) plaques[p] = c end
  local deja = actives[u] == c and c:IsShown()
  c.unite, c.origine = u, d
  actives[u] = c
  for _, a in ipairs(c.auras) do a:SetUnit(u) end
  if d then
    -- L'icône d'interaction et les jauges spéciales du jeu restent visibles.
    for _, k in ipairs({ "WidgetContainer", "SoftTargetFrame" }) do if d[k] then d[k]:SetIgnoreParentAlpha(true) end end
    d:SetAlpha(0)
  end
  if c.repere then c.repere.Met() end -- la barre sert à un nouvel ennemi : rien ne reste des dégâts à venir du précédent
  -- Déjà à l'écran (réaction qui change) : elle reste allumée. Sinon la barre sert à un nouvel ennemi.
  if not deja then
    c.vie.neuf = true c.m_a = 0 presence(c, 0)
    if B.DegatsOublie then B.DegatsOublie(p) end
  end
  c:Show()
  identite(c) vie(c) cible(c) B.Incante(c)
  B.Note("vie des ennemis", "affichée")
end

-- Dégâts : le jeu dessine ses chiffres dans le décor, donc derrière les barres. Ici ils se rangent à droite, le plus récent en haut.
-- L'événement ne dit pas qui a frappé : en groupe, les chiffres du jeu reprennent la main pour ne montrer que ceux du joueur.
local ECOLES = { [2] = { 1, .9, .5 }, [4] = { 1, .55, .22 }, [8] = { .5, .92, .42 }, [16] = { .5, .84, 1 }, [32] = { .74, .56, 1 }, [64] = { .96, .62, 1 } }
local RATES = { MISS = "Raté", DODGE = "Esquive", PARRY = "Parade", BLOCK = "Bloqué", RESIST = "Résisté", ABSORB = "Absorbé", IMMUNE = "Insensible", EVADE = "Évite", DEFLECT = "Dévié", REFLECT = "Renvoyé" }
local libres, coups, derniers = {}, {}, {}
local function lineaire(x) return x end
local function placeCoup(f) f:ClearAllPoints() f:SetPoint("LEFT", f.plaque, "CENTER", (L * .57 + 18) / f.echelle, -(16 + f.y) / f.echelle) end
local function rang(f, v) f.y = v placeCoup(f) end
local function vieCoup(f, v)
  f:SetAlpha(v > .62 and (1 - v) / .38 or 1)
  local k = 1 + (f.crit and .55 or .25) * math.max(0, 1 - v / .13)
  if k == f.echelle and f.posee then return end
  f.echelle, f.posee = k, true
  f:SetScale(k)
  placeCoup(f)
end
local function rend(f)
  for i, x in ipairs(coups) do if x == f then table.remove(coups, i) break end end
  f:Hide() libres[#libres + 1] = f
end
local function degats(u, action, drapeau, montant, ecole)
  local d = derniers[u]
  local p = actives[u] and C_NamePlate.GetNamePlateForUnit(u) or d and GetTime() - d.t < .5 and d.p
  if not p or not B.Connu(action) or action == "HEAL" or action == "ENERGIZE" then return end
  local f = table.remove(libres)
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(120, 20) f:SetFrameStrata("LOW") B.SurDecor(f)
    f.chiffre = B.Texte(f, 17, "LEFT", "SemiBold") f.chiffre:SetPoint("LEFT")
  end
  f.posee = nil
  f.plaque, f.crit, f.y, f.echelle = p, B.Connu(drapeau) and drapeau == "CRITICAL", 0, 1
  f.chiffre:SetFont(B.POLICE:gsub("Medium", "SemiBold"), (f.crit and 23 or 17) * B.CORPS, B.CONTOURJEU)
  local mot = RATES[action] or B.Connu(drapeau) and RATES[drapeau]
  if action == "WOUND" and (not mot or drapeau == "BLOCK" or drapeau == "RESIST" or drapeau == "ABSORB") then
    -- Montant caché par le jeu : affiché tel quel, jamais lu. Un coup à zéro laisse seulement le mot.
    local n = C_StringUtil.TruncateWhenZero(montant)
    if mot then f.chiffre:SetFormattedText("%s %s", n, mot) else f.chiffre:SetText(n) end
  else f.chiffre:SetText(mot or "") end
  local c = B.Connu(ecole) and ECOLES[ecole] or { 1, 1, 1 }
  if mot and action ~= "WOUND" then c = { .72, .78, .82 } end
  f.chiffre:SetTextColor(c[1], c[2], c[3])
  -- Les coups précédents du même ennemi descendent d'un cran, quatre au plus.
  local n = 0
  for i = #coups, 1, -1 do
    local x = coups[i]
    if x.plaque == p then n = n + 1 if n > 3 then B.Tween(x, "v", .8, 1, .12, vieCoup, 0, lineaire, rend) else B.Anime(x, "y", n * 21, 20, rang) end end
  end
  coups[#coups + 1] = f
  f:Show()
  B.Tween(f, "v", 0, 1, f.crit and 1.6 or 1.25, vieCoup, 0, lineaire, rend)
end
B.Degats = degats
-- La barre passe à un autre ennemi : les derniers chiffres du précédent s'effacent.
function B.DegatsOublie(p) for _, f in ipairs(coups) do if f.plaque == p then f:Hide() end end end

-- Sans ce réglage du jeu, aucune barre n'existe au-dessus des monstres : sur un client neuf il est coupé.
local VOULU = { nameplateShowEnemies = "1", nameplateShowAll = "1", nameplateMaxDistance = "41", nameplateMinAlpha = "1", nameplateMinScale = "1", nameplateMaxScale = "1", nameplateSelectedScale = "1" }
local function regle(portee)
  if InCombatLockdown() then return false end
  local n = 0
  for k, v in pairs(portee and { nameplateMaxDistance = VOULU.nameplateMaxDistance } or VOULU) do
    local ok, a = pcall(C_CVar.GetCVar, k)
    if ok and a ~= nil and tonumber(a) ~= tonumber(v) and pcall(C_CVar.SetCVar, k, v) then n = n + 1 end
  end
  B.Note("réglages des plaques", n .. " corrigés")
  return true
end

B.modules[#B.modules + 1] = { "plaques de nom", function()
  L, H = B.db.plaqueLarge, B.db.plaqueHaut
  VOULU.nameplateMaxDistance = tostring(B.db.plaqueDistance)
  -- Posés une seule fois par personnage, puis à chaque changement de portée : le choix du joueur dans les options du jeu est ensuite gardé.
  if type(BIGILUA_DB.plaquesPosees) ~= "table" then BIGILUA_DB.plaquesPosees = {} end
  local deja, cle = BIGILUA_DB.plaquesPosees, B.CleProfil()
  local pose = regle
  regle = function() if deja[cle] == B.db.plaqueDistance then return true end local ok = pose(deja[cle] ~= nil) if ok then deja[cle] = B.db.plaqueDistance end return ok end
  local regles = regle()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_FACTION", "UNIT_LEVEL", "UNIT_THREAT_LIST_UPDATE", "PLAYER_REGEN_ENABLED", "QUEST_LOG_UPDATE", "GROUP_ROSTER_UPDATE" }) do e:RegisterEvent(n) end
  for _, n in ipairs(B.EV_SORT) do e:RegisterEvent("UNIT_SPELLCAST_" .. n) end
  local prevu
  e:SetScript("OnEvent", B.Garde("plaques de nom", function(_, n, u)
    -- Le journal change plusieurs fois de suite pour un seul progrès : une seule relecture suffit.
    if n == "QUEST_LOG_UPDATE" then
      if not prevu then prevu = true C_Timer.After(.4, B.Garde("quêtes des plaques", function() prevu = false for _, c in pairs(actives) do identite(c) end end)) end
      return
    end
    if n == "NAME_PLATE_UNIT_ADDED" then ajoute(u) return end
    if n == "PLAYER_REGEN_ENABLED" then if not regles then regles = regle() end return end
    if n == "PLAYER_TARGET_CHANGED" then for _, c in pairs(actives) do cible(c) end return end
    if n == "RAID_TARGET_UPDATE" or n == "GROUP_ROSTER_UPDATE" then for _, c in pairs(actives) do identite(c, true) end return end
    -- Une unité amicale devenue hostile (duel, garde) n'a pas encore de barre.
    if n == "UNIT_FACTION" then if B.Connu(u) and type(u) == "string" and u:find("^nameplate") then ajoute(u) end return end
    local c = actives[u]
    if not c then return end
    if n == "NAME_PLATE_UNIT_REMOVED" then
      actives[u] = nil
      c:Hide()
      if c.origine then c.origine:SetAlpha(1) end
    elseif n:find("SPELLCAST") then B.Incante(c)
    elseif n:find("HEALTH") then vie(c)
    else identite(c, n ~= "UNIT_NAME_UPDATE") end
  end))
  B.relit[#B.relit + 1] = function() for _, c in pairs(actives) do identite(c, true) cible(c) end end
  -- Blizzard remet parfois la sienne : on la réefface.
  local function reglage()
    for _, k in ipairs({ "floatingCombatTextCombatDamage_v2", "floatingCombatTextCombatDamage" }) do
      local ok, v = pcall(C_CVar.GetCVar, k)
      if ok and v ~= nil then return k, v end
    end
  end
  -- Coupés par l'addon, puis jeu fermé sans déconnexion : le réglage est resté à zéro, la marque le dit.
  local eteint
  if BIGILUA_DB.degatsCoupes then
    local cle, v = reglage()
    if cle and v == "0" then if B.db.plaqueDegats then eteint = true else pcall(C_CVar.SetCVar, cle, "1") end end
    if not eteint then BIGILUA_DB.degatsCoupes = nil end
  end
  if B.db.plaqueDegats then
    -- Les chiffres du jeu ne s'éteignent qu'une fois ceux-ci vus sur ce client, et reviennent à la déconnexion.
    local function natif(sortie)
      local couper = not sortie and BIGILUA_DB.degatsVus and not IsInGroup() and true or false
      if couper == (eteint or false) then return end
      local cle, v = reglage()
      if not cle or couper and v == "0" then return end
      if pcall(C_CVar.SetCVar, cle, couper and "0" or "1") then eteint = couper BIGILUA_DB.degatsCoupes = couper or nil end
    end
    local g = CreateFrame("Frame")
    for _, n in ipairs({ "UNIT_COMBAT", "GROUP_ROSTER_UPDATE", "PLAYER_LOGOUT", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD" }) do g:RegisterEvent(n) end
    g:SetScript("OnEvent", B.Garde("dégâts", function(_, n, u, ...)
      if n == "NAME_PLATE_UNIT_REMOVED" then local p = C_NamePlate.GetNamePlateForUnit(u) derniers[u] = p and { p = p, t = GetTime() } or nil return end
      if n ~= "UNIT_COMBAT" then natif(n == "PLAYER_LOGOUT") return end
      if type(u) ~= "string" or not u:find("^nameplate") or IsInGroup() then return end
      if not BIGILUA_DB.degatsVus and actives[u] then BIGILUA_DB.degatsVus = true natif() B.Note("dégâts", "affichés à côté des barres") end
      degats(u, ...)
    end))
    natif()
  end
  C_Timer.NewTicker(.3, B.Garde("plaques d'origine", function() for _, c in pairs(actives) do if c.origine then c.origine:SetAlpha(0) end end end))
end }
