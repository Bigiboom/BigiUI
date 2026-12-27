local _, B = ...
-- Cadres du joueur et de la cible, placés au-dessus des barres d'action pour laisser le centre de l'écran libre.
local L, H, V, BAS, ECART = 330, 84, 26, 228, 152
local PL, PH = 100, 116 -- portrait, du côté extérieur
local cadres, marque = {}, nil
local ELITE = { elite = "élite", rare = "rare", rareelite = "rare élite", worldboss = "boss" }

local connu = B.Connu
local function fond(p, r, g, b, a)
  local t = p:CreateTexture(nil, "BACKGROUND")
  t:SetAllPoints()
  t:SetColorTexture(r, g, b, a)
  return t
end
-- Un cadre interne pour les textes, sinon la barre passerait devant.
local function surTexte(barre, taille, cote, x)
  local t = B.Texte(barre, taille, cote)
  t:SetPoint(cote, barre, cote, x, 0)
  return t
end

-- « 42s » au lieu de « 42 s » : deux durées voisines ne se touchent plus.
local duree
local function formatDuree()
  if duree then return duree end
  duree = C_StringUtil.CreateSecondsFormatter()
  duree:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
  duree:SetRounding(Enum.SecondsFormatterRounding.Truncate)
  duree:SetDesiredUnitCount(1)
  duree:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
  return duree
end
B.FormatDuree = formatDuree
-- Les buffs passent par le conteneur officiel du jeu : le seul qui les affiche en plein combat.
local function habille(taille, annule)
  return function(b)
    b:SetSize(taille, taille)
    B.Carte(b, taille > 20 and 6 or 3, 0, 0, 0, .8)
    local i = b:CreateTexture(nil, "ARTWORK")
    i:SetPoint("TOPLEFT", 1, -1)
    i:SetPoint("BOTTOMRIGHT", -1, 1)
    i:SetTexCoord(.08, .92, .08, .92)
    b:SetIcon(i)
    B.Masque(b, true, i)
    local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    cd:SetAllPoints(i)
    cd:SetDrawEdge(false)
    cd:SetReverse(true)
    cd:SetHideCountdownNumbers(true)
    b:SetDurationCooldown(cd)
    local h = CreateFrame("Frame", nil, b)
    h:SetAllPoints()
    h:SetFrameLevel(cd:GetFrameLevel() + 1)
    B.Bord(h, taille > 20 and 6 or 3, 1, 1, 1, .14)
    -- Bas de l'icône assombri : la durée se lit sur n'importe quelle image.
    if taille >= 20 and B.db.cadreDurees then
      local v = h:CreateTexture(nil, "BACKGROUND")
      v:SetPoint("BOTTOMLEFT", 1, 1) v:SetPoint("BOTTOMRIGHT", -1, 1) v:SetHeight(taille * .52)
      v:SetColorTexture(1, 1, 1) v:SetGradient("VERTICAL", CreateColor(0, 0, 0, .92), CreateColor(0, 0, 0, 0))
    end
    local n = B.Texte(h, taille > 24 and 14 or 11, "RIGHT", "SemiBold")
    n:SetPoint("TOPRIGHT", 0, 1)
    if taille >= 16 then b:SetApplicationCount(n, {}) end
    -- Sous 20, la durée serait illisible : le voile qui tourne suffit.
    if taille >= 20 and B.db.cadreDurees then
      local d = B.Texte(h, taille > 24 and 13 or 11, "CENTER", "SemiBold")
      d:SetPoint("BOTTOM", 1, 0)
      if not pcall(b.SetDurationText, b, d, { textFormatter = formatDuree() }) then b:SetDurationText(d, {}) B.Note("format des durées", "refusé, format du jeu") end
    end
    b:SetTooltipAnchorPoint("ANCHOR_TOPLEFT", 0, 6)
    if annule then b:SetCancelAuraButtons("RightButtonUp") end
  end
end
-- Buffs : une rangée visible, les suivantes se déplient quand la souris passe dessus.
local replis = {}
function B.EffetsPrives(c, unite, nb, taille, de, vers, x, y, sens)
  if not C_UnitAuras or not C_UnitAuras.AddPrivateAuraAnchor then return end
  for i = 1, nb do
    local p = CreateFrame("Frame", nil, c)
    p:SetSize(taille, taille) p:SetPoint(de, c, vers, x + sens * (i - 1) * (taille + 4), y) p:SetFrameLevel(c:GetFrameLevel() + 12)
    C_UnitAuras.AddPrivateAuraAnchor({ unitToken = unite, auraIndex = i, parent = p, showCooldownFrame = true, showCooldownEdge = false, showCountdownNumbers = true, showDispelIcon = false, isContainer = false,
      iconInfo = { iconAnchor = { point = "CENTER", relativeTo = p, relativePoint = "CENTER", offsetX = 0, offsetY = 0 }, iconWidth = taille, iconHeight = taille } })
  end
end
local function repli(c, y)
  local b = CreateFrame("Frame", nil, c)
  b:SetClipsChildren(true)
  b:SetPoint("TOPLEFT", c, "BOTTOMLEFT", -4, y)
  b:SetSize(L + 12, B.db.cadreTailleBuffs + 10)
  b.auras, b.h = c.auras, B.db.cadreTailleBuffs + 10
  replis[#replis + 1] = b
  return b
end
local function auras(c, unite, haut, groupes, enchantements, ancre)
  local a = CreateFrame("AuraContainer", nil, c, "CustomAuraContainerTemplate")
  a:SetFlowLayoutAnchorPoint(haut and "BOTTOMLEFT" or "TOPLEFT")
  a:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
  a:SetFlowLayoutMaximumLineSize(ancre and ancre[5] or L)
  a:SetFlowLayoutGrowthDirection(1, haut and 1 or -1)
  if ancre then a:SetPoint(ancre[1], c, ancre[2], ancre[3], ancre[4])
  else a:SetPoint(haut and "BOTTOMLEFT" or "TOPLEFT", c, haut and "TOPLEFT" or "BOTTOMLEFT", 0, haut and 8 or -28) end
  for i, g in ipairs(groupes) do
    a:AddAuraGroup("BIGILUA" .. i, g.filtre, { maxFrameCount = g.max, sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Normal,
      layout = { elementSpacing = 4, lineSpacing = 8, groupSpacing = 6, elementWidth = g.taille, elementHeight = g.taille }, initializeFrame = habille(g.taille, g.annule) })
  end
  if enchantements then
    for _, m in ipairs({ "MainHand", "OffHand" }) do a:AddItemEnchantment(AuraContainerItemEnchantmentSlot[m], { initializeFrame = habille(B.db.cadreTailleBuffs) }) end
    a:SetItemEnchantmentLayout({ elementSpacing = 3, placement = CustomAuraContainerItemEnchantmentPlacement.BeforeAuraGroups })
  end
  a:SetUnit(unite)
  a:SetEnabled(true)
  c.auras[#c.auras + 1] = a
  return a
end
B.Auras = auras

local HOSTILE, NEUTRE, AMI = { .86, .27, .24 }, { .9, .75, .25 }, { .3, .72, .4 }
B.HOSTILE, B.NEUTRE, B.AMI = HOSTILE, NEUTRE, AMI
local function couleur(u)
  if UnitIsPlayer(u) then
    local _, classe = UnitClass(u)
    local c = connu(classe) and RAID_CLASS_COLORS[classe]
    if c and B.db.cadreClasse then return c.r, c.g, c.b end
  end
  if UnitIsTapDenied(u) then return .5, .5, .5 end
  local r = UnitReaction(u, "player")
  if not connu(r) then return .6, .6, .6 end
  return unpack(r <= 3 and B.Teinte("hostile", HOSTILE) or r == 4 and B.Teinte("neutre", NEUTRE) or B.Teinte("ami", AMI))
end
B.Couleur = couleur
-- Vie secrète hors combat : comptée comme pleine. Le cadre du joueur laisse alors le jeu décider de son opacité (B.CourbeBlesse).
local function blesse(v, m)
  if issecretvalue(v) or issecretvalue(m) then
    if not InCombatLockdown() then B.Note("vie hors combat", "secrète : l'opacité du cadre est calculée par le jeu") end
    return InCombatLockdown()
  end
  return v < m
end
B.Blesse = blesse
local function chiffres(t, v, m)
  local g = B.db.cadreValeurs
  if g == "aucun" then t:SetText("") elseif B.db.cadreNombres == "courts" then t:SetFormattedText(g == "actuel" and "%s" or "%s / %s", AbbreviateNumbers(v), AbbreviateNumbers(m))
  else t:SetFormattedText(g == "actuel" and "%d" or "%d / %d", v, m) end
end
local function vie(c)
  local u = c.unite
  local v, m, refus = B.Sante(u)
  c.blesse = blesse(v, m)
  B.MajBouclier(c, u, UnitIsDeadOrGhost(u))
  B.Vie(c.vie, v, m, u)
  -- Mort : plus rien à sauver, aucune alerte.
  local danger = UnitIsDeadOrGhost(u) and 0 or B.Part(u, B.CRITIQUE, 0)
  c.alerte:SetAlpha(danger)
  if c.urgence_ then c.urgence_:SetAlpha(danger) end
  if c.danger then c.danger:SetAlpha(danger) end
  if UnitIsDeadOrGhost(u) then c.pv:SetText("Mort") c.pct:SetText("") c.signe:Hide() return end
  c.signe:SetShown(not refus)
  if refus then c.pv:SetText("") else chiffres(c.pv, v, m) end
  B.EcritPart(c.pct, "%.0f", u)
end
local function energie(c)
  local u = c.unite
  local v, m = UnitPower(u), UnitPowerMax(u)
  local sans = not B.Rendu(v) or not B.Rendu(m) or connu(m) and m <= 0
  c.energie:SetAlpha(sans and 0 or 1)
  if sans then return end
  local _, type = UnitPowerType(u)
  c.vide = type == "MANA" and blesse(v, m)
  c.energie:SetMinMaxValues(0, m)
  c.energie:SetValue(v, c.saute and Enum.StatusBarInterpolation.Immediate or Enum.StatusBarInterpolation.ExponentialEaseOut)
  -- Maximum caché par le jeu : le texte se vide de lui-même quand il vaut zéro, un monstre sans mana n'affiche plus « 0 / 0 ».
  local S = C_StringUtil
  if connu(m) or B.db.cadreValeurs == "aucun" then chiffres(c.pe, v, m)
  elseif B.db.cadreValeurs == "actuel" then c.pe:SetText(S.TruncateWhenZero(v))
  else c.pe:SetText(S.WrapString(S.TruncateWhenZero(m), S.WrapString(" / ", S.RoundToNearestString(v)))) end
end
local MANA = { .15, .34, .64 }
B.MANA = MANA
-- À côté du niveau : jeu contre joueurs, repos, chef de groupe.
local function statut(c)
  local u, s = c.unite, B.db.cadreNiveau and tostring(c.rang_ or "") or ""
  local moi = u == "player"
  local function vrai(f, ...) if not f then return false end local v = f(...) return connu(v) and v and true or false end
  if vrai(UnitIsPVPFreeForAll, u) or vrai(UnitIsPVP, u) then
    s = s .. "   |cffff8a7aJcJ|r"
    if moi and vrai(IsPVPTimerRunning) then
      local r = GetPVPTimer() / 1000
      if r > 0 and r < 301 then s = s .. (" |cffff8a7a%d:%02d|r"):format(math.floor(r / 60), math.floor(r % 60)) end
    end
  end
  if vrai(UnitIsGroupLeader, u) then s = s .. "   |cffffd98aChef|r" end
  if moi and vrai(IsResting) then s = s .. "   |cff8fd8c0Repos|r" end
  if c.statut_ ~= s then c.statut_ = s c.niveau:SetText(s) end
end
local function identite(c)
  local u = c.unite
  local r, g, b = couleur(u)
  local perso = c.unite == "player" and B.db.couleurs.vie
  if perso then c.vie:SetStatusBarColor(perso[1], perso[2], perso[3]) else c.vie:SetStatusBarColor(r * .72, g * .72, b * .72) end
  c.trait:SetVertexColor(r, g, b, 1)
  -- Pour soi, le nom de famille suit l'option du jeu ; pour les autres, il est toujours donné.
  local seul = u == "player" and not (C_PlayerInfo.ShouldDisplaySurname and C_PlayerInfo.ShouldDisplaySurname())
  local nom = seul and UnitName(u) or B.NomComplet(u)
  c.nom:SetText(nom)
  -- Un nom long passe en plus petit avant d'être coupé.
  -- Nom caché par le jeu : longueur inconnue, taille intermédiaire.
  local n_ = connu(nom) and #nom or 20
  c.nom:SetFont(u == "target" and B.POLICE:gsub("Medium", "SemiBold") or B.POLICE, ((n_ > 24 and 15 or n_ > 16 and 17 or 19) + (u == "target" and n_ <= 16 and 3 or 0)) * B.CORPS, B.CONTOURJEU)
  -- Lisible jusqu'à 13 : en dessous, le nom est coupé.
  if connu(nom) then
    local police, corps, contour = c.nom:GetFont()
    while corps and corps > 13 * B.CORPS and c.nom:GetUnboundedStringWidth() > c.nom:GetWidth() do corps = corps - 1 c.nom:SetFont(police, corps, contour) end
  end
  local n, t = UnitLevel(u), ELITE[UnitClassification(u)]
  c.rang_ = (n < 0 and "??" or n) .. (t and " " .. t or "")
  statut(c)
  local _, type = UnitPowerType(u)
  local p = connu(type) and PowerBarColor[type]
  if type == "MANA" or not p then local x = B.Teinte("mana", MANA) c.energie:SetStatusBarColor(x[1], x[2], x[3]) else c.energie:SetStatusBarColor(p.r * .85, p.g * .85, p.b * .85) end
end
local function incante(c)
  local u = c.unite
  local nom, titre, icone, bloque, _ = nil, nil, nil, nil, nil
  local d, sens = nil, Enum.StatusBarTimerDirection.ElapsedTime
  nom, titre, icone, _, _, _, _, bloque = UnitCastingInfo(u)
  if nom then d = UnitCastingDuration(u)
  else
    nom, titre, icone, _, _, _, bloque = UnitChannelInfo(u)
    if nom then d, sens = UnitChannelDuration(u), Enum.StatusBarTimerDirection.RemainingTime end
  end
  c.sort:SetShown(d ~= nil)
  if not d then return end
  c.sort:SetTimerDuration(d, Enum.StatusBarInterpolation.Immediate, sens)
  c.temps:SetDuration(d)
  c.tsort:SetText(titre)
  c.isort:SetTexture(icone)
  -- Gris : sort non interruptible. Valeur secrète, appliquée par le jeu sans être lue.
  local inconnu = not issecretvalue(bloque) and bloque == nil
  if inconnu then c.gris:SetAlpha(0) else c.gris:SetAlphaFromBoolean(bloque, 1, 0) end
  local allie = not UnitCanAttack("player", u) -- rien à interrompre chez un allié
  for _, t in ipairs(c.filets_ or {}) do if allie then t:SetAlpha(0) elseif inconnu then t:SetAlpha(1) else t:SetAlphaFromBoolean(bloque, 0, 1) end end
end
B.Incante = incante
B.SORT, B.SORTMOI = { .86, .56, .1 }, { .36, .74, .86 }
-- Barre d'incantation d'un ennemi : icône, nom, temps, gris si on ne peut pas l'interrompre.
function B.BarreSort(c, l, h, taille, y)
  c.sort = B.BarreRonde(c, B.Teinte("sortEnnemi", B.SORT), 6, 34)
  c.sort:SetPoint("TOPLEFT", c, "BOTTOMLEFT", h + 3, y)
  c.sort:SetSize(l - h - 3, h)
  c.gris = c.sort:CreateTexture(nil, "ARTWORK", nil, 1)
  c.gris:SetAllPoints(c.sort:GetStatusBarTexture())
  c.gris:SetColorTexture(.42, .45, .5, 1)
  B.Decoupe(c.gris, c.sort.masque) B.Decoupe(c.gris, c.sort.bout)
  c.isort = c.sort:CreateTexture(nil, "ARTWORK")
  c.isort:SetSize(h, h)
  c.isort:SetPoint("RIGHT", c.sort, "LEFT", -3, 0)
  c.isort:SetTexCoord(.08, .92, .08, .92)
  B.Masque(c.sort, true, c.isort):SetAllPoints(c.isort)
  -- Sort interruptible : deux filets clairs autour de la barre. Ils manquent quand il faut laisser passer.
  if c.unite ~= "player" then
    c.filets_ = {}
    for k, v in ipairs({ { "BOTTOM", "TOP", 1 }, { "TOP", "BOTTOM", -1 } }) do
      local t = c.sort:CreateTexture(nil, "OVERLAY") t:SetColorTexture(1, .93, .62, 1) t:SetHeight(2)
      t:SetPoint(v[1] .. "LEFT", c.sort, v[2] .. "LEFT", 0, v[3]) t:SetPoint(v[1] .. "RIGHT", c.sort, v[2] .. "RIGHT", 0, v[3]) c.filets_[k] = t
    end
  end
  c.tsort = surTexte(c.sort, taille, "LEFT", 6)
  c.temps = C_DurationUtil.CreateDurationTextBinding()
  local f = C_StringUtil.CreateSecondsFormatter()
  f:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
  f:SetMillisecondsThreshold(60)
  c.temps:SetFormatter(f)
  c.ttemps = surTexte(c.sort, taille, "RIGHT", -6)
  c.temps:SetFontString(c.ttemps)
  c.temps:SetEnabled(true)
  c.sort:Hide()
end
B.EV_SORT = { "START", "STOP", "FAILED", "INTERRUPTED", "DELAYED", "CHANNEL_START", "CHANNEL_STOP", "CHANNEL_UPDATE", "INTERRUPTIBLE", "NOT_INTERRUPTIBLE" }
local etapes = { B.Garde("cadre : nom", identite), B.Garde("cadre : vie", vie), B.Garde("cadre : ressource", energie), B.Garde("cadre : portrait", function(c) c.portrait.Maj() end),
  B.Garde("cadre : incantation", function(c) if c.sort then incante(c) end end) }
local function tout(c)
  if not UnitExists(c.unite) then return end
  -- Étapes séparées : une valeur inattendue dans l'une n'arrête pas les autres.
  for _, f in ipairs(etapes) do f(c) end
end

local function cadre(vue, sec, unite, cote)
  local c = CreateFrame("Frame", nil, vue)
  c.unite, c.auras, c.o, c.eclat = unite, {}, 0, -9
  c:SetSize(L, H)
  c:SetPoint(cote < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT", vue, "BOTTOM", cote * ECART, BAS)
  c:SetAlpha(0)
  -- Cadre sans fond : deux barres, un nom et une ombre portée.
  B.Fond(c, .56)
  -- Joueur et cible en miroir : valeur de vie vers le centre, nom vers l'extérieur.
  local lui = cote > 0
  local dedans, dehors, sens = lui and "LEFT" or "RIGHT", lui and "RIGHT" or "LEFT", lui and -1 or 1
  -- Pastille de couleur : classe, ou humeur de la cible.
  local p = CreateFrame("Frame", nil, c)
  p.miroir = lui
  p:SetSize(10, 17)
  p:SetPoint(dehors, c, dehors == "LEFT" and "TOPLEFT" or "TOPRIGHT", sens * 8, -32)
  c.trait = B.Lamelle(p, 1, 1, 1, 1, "ARTWORK")
  c.nom = B.Texte(c, lui and 19 or 18, dehors, lui and "SemiBold" or nil)
  c.nom:SetPoint(dehors, p, dedans, sens * 8, 0)
  c.nom:SetSize(math.max(110, L - 104), lui and 27 or 23)
  c.nom:SetWordWrap(false)
  c.niveau = B.Texte(c, 15, dehors)
  c.niveau:SetPoint(dehors, c.nom, dehors, 0, lui and 23 or 21)
  c.niveau:SetTextColor(.7, .77, .82) c.niveau:SetSize(math.max(120, L - 124), 19) c.niveau:SetWordWrap(false)
  c.vie = B.BarreRonde(c, B.VIE, 6, 46)
  c.vie.miroir = lui
  c.vie:SetPoint("TOPLEFT", 0, -44)
  c.vie:SetSize(L, V)
  c.vie:SetFrameLevel(c:GetFrameLevel() + 3)
  B.Trainee(c.vie)
  -- Un reflet parcourt la barre à l'entrée en combat et à chaque nouvelle cible.
  c.passe = B.Reflet(c.vie, L, V, c.vie.masque)
  c.flash = CreateFrame("Frame", nil, c.vie) c.flash:SetAllPoints() c.flash:SetFrameLevel(c.vie:GetFrameLevel() + 2) c.flash.miroir = lui c.flash:SetSize(L, V)
  B.Lamelle(c.flash, 1, 1, 1, 1, "OVERLAY") c.flash:SetAlpha(0)
  -- Vie basse : barre rouge avec pulsation.
  c.pouls = CreateFrame("Frame", nil, c.vie)
  c.pouls:SetAllPoints()
  c.alerte = c.pouls:CreateTexture(nil, "ARTWORK", nil, 1)
  c.alerte:SetAllPoints(c.vie:GetStatusBarTexture())
  c.alerte:SetColorTexture(.95, .16, .14, 1)
  B.Decoupe(c.alerte, c.vie.masque) B.Decoupe(c.alerte, c.vie.bout)
  c.alerte:SetAlpha(0)
  -- Le joueur en danger : deux filets clairs et une lueur, que la barre rouge d'un ennemi n'a jamais.
  if cote < 0 then
    c.alerte:SetColorTexture(1, .3, .1, 1)
    local g = CreateFrame("Frame", nil, c.pouls) g:SetAllPoints() g:SetAlpha(0) c.urgence_ = g
    B.Lumiere(g, "lueur", L * 1.25, V * 4.2, { 1, .3, .1 }, .5, "BACKGROUND", -2):SetPoint("CENTER")
    for _, v in ipairs({ { "BOTTOM", "TOP", 2 }, { "TOP", "BOTTOM", -1 } }) do
      local x = g:CreateTexture(nil, "OVERLAY") x:SetColorTexture(1, .9, .62, 1) x:SetHeight(2)
      x:SetPoint(v[1] .. "LEFT", c.vie, v[2] .. "LEFT", 0, v[3]) x:SetPoint(v[1] .. "RIGHT", c.vie, v[2] .. "RIGHT", 0, v[3])
    end
  end
  if cote < 0 and B.db.cadreDanger then
    -- Vie critique : voile rouge sur les bords de l'écran.
    local d = CreateFrame("Frame", nil, UIParent) d:SetAllPoints(UIParent) d:SetFrameStrata("BACKGROUND") d:SetAlpha(.34)
    c.danger = B.Lumiere(d, "danger", 1, 1, { .85, .2, .16 }, 1, "BACKGROUND") c.danger:ClearAllPoints() c.danger:SetAllPoints(d) c.danger:SetAlpha(0)
  end
  local t = CreateFrame("Frame", nil, c.vie)
  t:SetAllPoints()
  t:SetFrameLevel(c.vie:GetFrameLevel() + 3)
  c.pv = surTexte(t, 17, dehors, sens * 14)
  B.Bouclier(c, c.vie, 4, c.vie.masque)
  -- À l'autre bout de la barre : il ne touche jamais la vie, quelle que soit la longueur des nombres.
  c.abs = B.Texte(t, 17, dedans, "SemiBold") c.abs:SetPoint(dedans, c.vie, dedans, -sens * 12, 0) c.abs:SetShown(B.db.cadreBouclier) c.abs:SetTextColor(.72, .94, 1)
  c.pct = B.Texte(t, 26, dedans)
  c.pct:SetPoint("BOTTOM" .. dedans, c.vie, "TOP" .. dedans, -sens * 22, -3)
  local pc = B.Texte(t, 16, dedans) pc:SetPoint("BOTTOM" .. dedans, c.vie, "TOP" .. dedans, -sens * 2, 5) pc:SetText("%") pc:SetTextColor(.82, .88, .91)
  -- Côté cible, le nombre vient quand même avant son signe : 72 %.
  if lui then
    c.pct:ClearAllPoints() c.pct:SetPoint("BOTTOMLEFT", c.vie, "TOPLEFT", 2, -3)
    pc:ClearAllPoints() pc:SetPoint("BOTTOMLEFT", c.pct, "BOTTOMRIGHT", 4, 7)
  end
  c.signe = pc
  c.pct:SetAlpha(B.db.cadrePct and 1 or 0) pc:SetAlpha(B.db.cadrePct and 1 or 0)
  c.energie = B.BarreRonde(c, B.GLACE, 3, 30)
  c.energie.miroir = lui
  c.energie:SetPoint("TOP" .. dedans, c.vie, "BOTTOM" .. dedans, -sens * 6, -3)
  c.energie:SetSize(L - 104, B.db.cadreManaHaut)
  c.pe = B.Texte(c.energie, 14, dehors) c.pe:SetTextColor(.76, .83, .88) c.pe:SetPoint(dedans, c.energie, dehors, -sens * 6, -3)
  c.portrait = B.Portrait(c, unite, PL, PH, { sens = sens })
  if B.db.cadrePortraits == "aucun" then c.portrait:SetSize(.1, PH) c.portrait.absent = true end
  c.portrait:SetPoint("BOTTOM" .. dedans, c, "BOTTOM" .. dehors, sens * 5, 0)
  -- Sous les textes et les barres, qui débordent légèrement de ce côté.
  c.portrait:SetFrameLevel(c:GetFrameLevel())
  p:SetFrameLevel(c:GetFrameLevel() + 4) c.energie:SetFrameLevel(c:GetFrameLevel() + 4)
  if unite == "target" then
    B.cadreCible = c
    B.BarreSort(c, L, 28, 18, -9)
    if not B.db.cadreSortCible then c.sort = nil end
    -- Cible de la cible : nom, vie, et un fond pour la détacher du décor.
    c.tdt = CreateFrame("Frame", nil, c) c.tdt:SetSize(132, 40) c.tdt:SetPoint("TOPLEFT", c.portrait, "BOTTOMLEFT", 8, -4) c.tdt:SetShown(B.db.cadreVise)
    B.Carte(c.tdt, 6, .02, .03, .04, .72)
    c.vise = B.Texte(c.tdt, 16, "LEFT", "SemiBold") c.vise:SetPoint("TOPLEFT", 8, -4) c.vise:SetSize(118, 19) c.vise:SetWordWrap(false) c.vise:SetTextColor(.94, .97, .98)
    c.viseb = B.BarreRonde(c.tdt, B.VIE, nil, 20) c.viseb:SetSize(74, 6) c.viseb:SetPoint("BOTTOMLEFT", 8, 8)
    c.visep = B.Texte(c.tdt, 13, "RIGHT", "SemiBold") c.visep:SetPoint("BOTTOMRIGHT", -8, 4) c.visep:SetTextColor(.82, .88, .91)
    -- La cible de la cible se prend d'un clic, combat compris.
    if B.db.cadreVise then
      local v = CreateFrame("Button", "BIGILUACadre_targettarget", sec, "SecureUnitButtonTemplate")
      v:SetSize(132, 40) v:SetPoint("TOPLEFT", sec, "BOTTOM", ECART + L + 5, BAS - 3)
      v:RegisterForClicks("AnyUp") v:SetAttribute("unit", "targettarget") v:SetAttribute("type1", "target") v:SetAttribute("type2", "togglemenu")
      v:SetScript("OnEnter", function(s) c.vise:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) GameTooltip_SetDefaultAnchor(GameTooltip, s) GameTooltip:SetUnit("targettarget") end)
      v:SetScript("OnLeave", function() c.vise:SetTextColor(.94, .97, .98) GameTooltip:Hide() end)
      RegisterUnitWatch(v)
    end
  end
  -- Clic gauche : cibler. Clic droit : menu. En dessous, un vrai bouton sécurisé que le jeu montre ou cache lui-même.
  local b = CreateFrame("Button", "BIGILUACadre_" .. unite, sec, "SecureUnitButtonTemplate")
  b:SetSize(L + PL - 5, H)
  b:SetPoint(cote < 0 and "BOTTOMRIGHT" or "BOTTOMLEFT", sec, "BOTTOM", cote * ECART, BAS)
  b:SetHitRectInsets(0, 0, math.min(0, H - PH), 0)
  b:RegisterForClicks("AnyUp")
  b:SetAttribute("unit", unite)
  b:SetAttribute("type1", "target")
  b:SetAttribute("type2", "togglemenu")
  b:SetScript("OnEnter", function(s) c.survol = true GameTooltip_SetDefaultAnchor(GameTooltip, s) GameTooltip:SetUnit(unite) end)
  b:SetScript("OnLeave", function() c.survol = false GameTooltip:Hide() end)
  RegisterUnitWatch(b)
  cadres[unite] = c
  if unite == "player" then B.cadreJoueur = c end
  return c
end

-- Chevron au-dessus de la barre de nom de la cible, dans le monde.
local function chevron()
  marque = CreateFrame("Frame", nil, UIParent)
  marque:SetSize(26, 14)
  marque:SetFrameStrata("LOW")
  for _, x in ipairs({ -1, 1 }) do
    for k = 1, 2 do
      local l = marque:CreateLine(nil, k == 1 and "BACKGROUND" or "ARTWORK")
      l:SetThickness(k == 1 and 6 or 3)
      if k == 1 then l:SetColorTexture(0, 0, 0, .7) else l:SetColorTexture(B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) end
      l:SetStartPoint("BOTTOM", marque, 0, 0)
      l:SetEndPoint("TOP", marque, x * 12, 0)
    end
  end
  marque:Hide()
end
local function suit()
  local p = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target")
  marque:ClearAllPoints()
  if p then marque:SetPoint("BOTTOM", p, "CENTER", 0, B.db.plaqueDebuffs > 0 and not B.Eteint("plaques de nom") and 40 + B.db.plaqueTaille or 38) end
  marque:SetShown(p and B.db.cadreChevron or false)
end

B.modules[#B.modules + 1] = { "cadres", function()
  L, V = B.db.cadreLarge, B.db.cadreVieHaut
  H = 58 + V local t = B.db.cadrePortraitTaille PL, PH = math.floor(100 * t + .5), math.floor((H + 32) * t + .5)
  for _, n in ipairs({ "PlayerFrame", "TargetFrame" }) do B.Cacher(_G[n]) end
  local vue, vue2 = B.Racine("BIGILUACadres", "tailleCadres", "joueur", true), B.Racine("BIGILUACadreCible", "tailleCadres", "cible", true)
  local moi = cadre(vue, B.Racine("BIGILUACadresClic", "tailleCadres", "joueur"), "player", -1)
  local lui = cadre(vue2, B.Racine("BIGILUACadreCibleClic", "tailleCadres", "cible"), "target", 1)
  B.Poignee("joueur", "Cadre du joueur", vue, "BOTTOMRIGHT", -ECART, BAS, L, H)
  B.Poignee("cible", "Cadre de la cible", vue2, "BOTTOMLEFT", ECART, BAS, L, H)
  -- Incantation du joueur, centrée entre les deux cadres.
  local z = B.Racine("BIGILUAIncantation", "tailleCadres", "incantation")
  local lance = CreateFrame("Frame", nil, z)
  lance.unite = "player"
  lance:SetSize(280, 1)
  lance:SetPoint("BOTTOM", z, "BOTTOM", 0, BAS + H)
  if B.db.cadreIncante then B.Cacher(PlayerCastingBarFrame) end
  B.BarreSort(lance, 280, 22, 15, 0)
  local x = B.Teinte("sortMoi", B.SORTMOI) lance.sort:SetStatusBarColor(x[1], x[2], x[3])
  -- Barre fine, nom du sort au-dessus.
  lance.sort:ClearAllPoints() lance.sort:SetPoint("BOTTOM", z, "BOTTOM", 0, BAS + 22) lance.sort:SetSize(276, 11)
  lance.isort:ClearAllPoints() lance.isort:SetPoint("BOTTOMLEFT", lance.sort, "TOPLEFT", 6, 5) lance.isort:SetSize(26, 26)
  lance.tsort:ClearAllPoints() lance.tsort:SetPoint("LEFT", lance.isort, "RIGHT", 8, 0)
  lance.ttemps:ClearAllPoints() lance.ttemps:SetPoint("BOTTOMRIGHT", lance.sort, "TOPRIGHT", 0, 7)
  -- Fond doux derrière le nom du sort : lisible sur un sol clair.
  local sous = CreateFrame("Frame", nil, lance.sort) sous:SetPoint("BOTTOMLEFT", lance.sort) sous:SetPoint("TOPRIGHT", lance.sort, 0, 32) sous:SetFrameLevel(math.max(0, lance.sort:GetFrameLevel() - 1)) B.Fond(sous, .46)
  B.Poignee("incantation", "Incantation", z, "BOTTOM", 0, BAS + 22, 280, 44)
  local m = CreateFrame("Frame")
  if B.db.cadreIncante then for _, n in ipairs(B.EV_SORT) do m:RegisterUnitEvent("UNIT_SPELLCAST_" .. n, "player") end end
  m:SetScript("OnEvent", B.Garde("incantation du joueur", function() B.Incante(lance) end))
  local TB, TD = B.db.cadreTailleBuffs, B.db.cadreTailleDebuffs
  B.Garde("buffs du joueur", function()
    if B.db.cadreDebuffs then auras(moi, "player", true, { { filtre = "HARMFUL", taille = TD, max = 16 } }) B.Cacher(DebuffFrame) end
    if B.db.cadreBuffs then auras(repli(moi, -13), "player", false, { { filtre = "HELPFUL", taille = TB, max = 40, annule = true } }, true, { "TOPLEFT", "TOPLEFT", 4, -5, L }) B.Cacher(BuffFrame) end
    B.Note("buffs du joueur", "en place")
  end)()
  local autres
  B.Garde("buffs de la cible", function()
    -- Effets du joueur en premier et en grand, ceux des autres ensuite.
    if B.db.cadreDebuffs then 
      auras(lui, "target", true, { { filtre = "HARMFUL|PLAYER", taille = TD, max = 8 } }, false, { "BOTTOMLEFT", "TOPLEFT", 0, 8, math.max(L, 8 * TD + 28) })
      -- Ceux des autres joueurs forment une seconde rangée, montrée au survol : seuls les siens servent à décider.
      if B.db.cadreAutres ~= "jamais" then
        autres = CreateFrame("Frame", nil, lui) autres:SetAllPoints(lui) autres.auras = lui.auras autres:SetAlpha(B.db.cadreAutres == "toujours" and 1 or 0)
        auras(autres, "target", true, { { filtre = "HARMFUL|!PLAYER", taille = math.floor(TD * .8), max = 12 } }, false, { "BOTTOMLEFT", "TOPLEFT", 0, 8 + TD + 8, L })
      end
    end
    if B.db.cadreBuffs then auras(repli(lui, -41), "target", false, { { filtre = "HELPFUL", taille = TB, max = 24 } }, false, { "TOPLEFT", "TOPLEFT", 4, -5, L }) end
    B.Note("buffs de la cible", "en place")
  end)()
  B.Garde("chevron", chevron)()
  -- Effets de boss que le jeu dessine lui-même : ils n'existent que si une place leur est réservée.
  B.Garde("effets privés", function() B.EffetsPrives(moi, "player", 3, 38, "BOTTOMRIGHT", "TOPRIGHT", -96, 18 + 2 * (TD + 6), -1) end)()

  local e = CreateFrame("Frame")
  for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do e:RegisterEvent(n) end
  for _, n in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION" }) do e:RegisterUnitEvent(n, "player", "target") end
  local s = CreateFrame("Frame")
  for _, n in ipairs(B.EV_SORT) do s:RegisterUnitEvent("UNIT_SPELLCAST_" .. n, "target") end
  s:SetScript("OnEvent", B.Garde("incantation de la cible", function() if lui.sort then incante(lui) end end))
  e:SetScript("OnEvent", B.Garde("cadres", function(_, n, u)
    if n:find("^NAME_PLATE") then suit() if n == "NAME_PLATE_UNIT_REMOVED" then C_Timer.After(0, suit) end return end -- la plaque peut encore exister pendant l'évènement
    -- Vie et énergie cachées en combat comptaient comme entamées : elles sont relues dès la fin.
    if n == "PLAYER_REGEN_ENABLED" then for _, c in pairs(cadres) do if UnitExists(c.unite) then vie(c) energie(c) end end return end
    if n == "PLAYER_REGEN_DISABLED" then moi.passe(.7) lui.passe(.7) return end
    if n == "PLAYER_TARGET_CHANGED" then
      lui.eclat = GetTime()
      if UnitExists("target") then lui.passe(.55) end
      for _, a in ipairs(lui.auras) do a:UpdateAllAuras() end
      suit()
      lui.vie.neuf, lui.saute = true, true
      tout(lui)
      lui.saute = nil
      if InCombatLockdown() then B.Note("cible en combat", "cadre mis à jour") end
    elseif n == "PLAYER_ENTERING_WORLD" or n == "PLAYER_LEVEL_UP" then tout(moi) tout(lui)
    else
      local c = cadres[u]
      if not c or not UnitExists(u) then return end
      if n == "UNIT_HEALTH" or n == "UNIT_MAXHEALTH" or n == "UNIT_ABSORB_AMOUNT_CHANGED" then vie(c) elseif n:find("POWER_UPDATE") or n == "UNIT_MAXPOWER" then energie(c) else tout(c) end
    end
  end))
  B.relit[#B.relit + 1] = function()
    for _, c in pairs(cadres) do if UnitExists(c.unite) then tout(c) end end
    suit()
    if not B.db.effetsDiscrets then for _, b in ipairs(replis) do b.clair_ = 1 b:SetAlpha(1) end end
  end
  C_Timer.NewTicker(1, B.Garde("statut", function() for _, c in pairs(cadres) do if UnitExists(c.unite) then statut(c) end end end))
  C_Timer.NewTicker(.2, B.Garde("cible de la cible", function()
    if UnitExists("targettarget") then 
      lui.vise:SetText(B.NomComplet("targettarget"))
      B.EcritPart(lui.visep, "%.0f %%", "targettarget")
      local v, m = B.Sante("targettarget") lui.viseb:SetMinMaxValues(0, m) lui.viseb:SetValue(v)
      local r, g, b = couleur("targettarget") lui.viseb:SetStatusBarColor(r, g, b)
    end
    lui.tdt:SetShown(B.db.cadreVise and UnitExists("targettarget") and true or false)
  end))
  vue:SetScript("OnUpdate", B.Garde("dessin des cadres", function(_, dt)
    local cible = UnitExists("target")
    -- Masqué hors combat. Réaffiché au survol, ou si la vie ou le mana ne sont pas pleins.
    local actif = cible or InCombatLockdown() or moi.survol or moi.blesse or moi.vide or moi:IsMouseOver(110, -130, -90, 60)
    B.actif = actif
    local occupe = B.Occupe()
    if B.db.effetsDiscrets then
      local combat = InCombatLockdown()
      for _, b in ipairs(replis) do local v = combat and not b:IsMouseOver() and .55 or 1 b.clair_ = B.Vers(b.clair_ or 1, v, dt, 10) b:SetAlpha(b.clair_) end
    end
    if autres and B.db.cadreAutres == "survol" then autres.o = B.Vers(autres.o or 0, cible and (lui.survol or lui:IsMouseOver(2 * TD + 30, 0, 0, 0)) and 1 or 0, dt, 14) autres:SetAlpha(autres.o) end
    for _, b in ipairs(replis) do
      b.h = B.Vers(b.h, b:IsMouseOver() and (TB + 10) + 4 * (TB + 8) or TB + 10, dt, 14)
      b:SetHeight(b.h)
    end
    for _, c in pairs(cadres) do
      local but
      if occupe then but = 0
      elseif c == lui then but = cible and B.Vise("cible", 1, lui.survol) or 0
      else but = B.Vise("joueur", actif and 1 or 0, moi.survol or moi:IsMouseOver(110, -130, -90, 60)) if but == 1 and not actif then but = .8 end end
      but = but * B.Opacite(c == lui and "cible" or "joueur")
      c.o = B.Vers(c.o, but, dt, but > c.o and 14 or 4)
      -- Repos, vie peut-être entamée mais illisible : le cadre reste tant qu'elle n'est pas pleine.
      local op = B.Opacite("joueur")
      local doute = c == moi and but == 0 and op > 0 and not occupe and issecretvalue(UnitHealth("player")) and not UnitIsDeadOrGhost("player") and (B.db.modes.joueur or B.MODES.joueur or "auto") == "auto"
      c.reste = doute and B.Vers(c.reste or 1, 0, dt, 4) or 1
      if c == moi then c.portrait.Fixe(doute) end
      if doute then c.o = op c:SetAlpha(UnitHealthPercent("player", true, B.CourbeBlesse(op, c.reste))) else c:SetAlpha(c.o) end
      -- Un modèle 3D peut ignorer la transparence de son parent.
      if c.portrait.m then c.portrait.m:SetModelAlpha(c.o) end
      c.portrait:SetShown(c.o > .02 and not c.portrait.absent)
      -- Animation d'entrée : la cible glisse depuis le centre, le joueur monte de quelques pixels.
      if c.o ~= c.vu then c.vu = c.o c:SetPoint(c == moi and "BOTTOMRIGHT" or "BOTTOMLEFT", c == moi and vue or vue2, "BOTTOM", c == moi and -ECART or ECART - 26 * (1 - c.o), BAS - (c == moi and 14 * (1 - c.o) or 0)) end
      c.flash:SetAlpha(math.max(0, 1 - (GetTime() - c.eclat) / .3) ^ 2 * .35)
      c.pouls:SetAlpha(.72 + .28 * math.cos(GetTime() * 5))
    end
  end))
  tout(moi) tout(lui)
end }
