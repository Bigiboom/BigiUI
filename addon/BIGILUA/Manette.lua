local _, B = ...
-- Mode manette. Le moteur du jeu garde la main : ses boutons sécurisés, ses pages, sa visée et ses touches ne sont pas touchés.
-- Son dessin devient transparent et celui-ci se pose par-dessus : deux grappes de quatre lames, et les trois autres groupes en petit.
local AB = C_ActionBar
local M = {}
B.Manette = M
B.manette = false

-- Boutons et symboles ---------------------------------------------------------
-- Rangs 1 à 8 du jeu : croix gauche, haut, droite, bas, puis boutons gauche, haut, droite, bas.
local TOUCHES = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }
local LETTRES = {
  Letters = { PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" },
  Reverse = { PAD1 = "B", PAD2 = "A", PAD3 = "Y", PAD4 = "X", PADLSHOULDER = "L", PADRSHOULDER = "R", PADLTRIGGER = "ZL", PADRTRIGGER = "ZR" },
  Shapes = { PADLSHOULDER = "L1", PADRSHOULDER = "R1", PADLTRIGGER = "L2", PADRTRIGGER = "R2" },
}
local FORMES = { PAD1 = "m_croix", PAD2 = "m_rond", PAD3 = "m_carre", PAD4 = "m_triangle" }
local TEINTES = {
  Letters = { PAD1 = { .56, .88, .58 }, PAD2 = { 1, .53, .47 }, PAD3 = { .5, .74, 1 }, PAD4 = { 1, .84, .42 } },
  Shapes = { PAD1 = { .55, .75, 1 }, PAD2 = { 1, .52, .5 }, PAD3 = { .96, .62, .84 }, PAD4 = { .48, .9, .74 } },
}
local function sur(f, ...) if not f then return end local ok, a, b, c = pcall(f, ...) if ok then return a, b, c end end
function M.Etat() return sur(C_GamePad and C_GamePad.GetDeviceMappedState) end
function M.Style()
  local v = B.db.manetteSymboles
  if v == "auto" then local e = M.Etat() v = e and e.labelStyle end
  return LETTRES[v] and v or "Letters"
end
local vivants = setmetatable({}, { __mode = "k" })
-- Symbole d'un bouton. « nu » : sans pastille, pour les endroits serrés.
function M.Symbole(p, taille, touche, nu)
  local s = CreateFrame("Frame", nil, p)
  s:SetSize(taille, taille)
  s.fondS = B.Image(s, "rond", nil, "BACKGROUND") s.fondS:SetAllPoints() s.fondS:SetVertexColor(.03, .045, .062) s.fondS:SetAlpha(nu and 0 or .92)
  s.bordS = B.Image(s, "orbite", nil, "BORDER") s.bordS:SetAllPoints() s.bordS:SetAlpha(nu and 0 or .4)
  s.plaque = CreateFrame("Frame", nil, s) s.plaque:SetSize(taille * 1.44, taille * .82) s.plaque:SetPoint("CENTER") s.plaque:SetFrameLevel(s:GetFrameLevel())
  B.Lamelle(s.plaque, 1, 1, 1, .17)
  s.forme = B.Image(s, "m_rond", taille * (nu and .86 or .72)) s.forme:SetPoint("CENTER")
  s.lettre = B.Texte(s, taille * (nu and .86 or .6), "CENTER", "SemiBold") s.lettre:SetPoint("CENTER", 0, 0)
  function s.Met(k)
    s.k = k
    local st = M.Style()
    local court = k:find("SHOULDER") or k:find("TRIGGER") or k == "PADBACK" or k == "PADSOCIAL"
    local image = st == "Shapes" and FORMES[k] or k:find("^PADD") and "m_dpad" or k:find("STICK") and "m_stick" or nil
    local texte = not image and (LETTRES[st][k] or k:match("PADDLE(%d)") and "P" .. k:match("PADDLE(%d)") or k == "PADBACK" and (st == "Reverse" and "−" or "Vue") or k == "PADSOCIAL" and "Part." or k) or ""
    s:SetSize(court and taille * 1.44 or taille, taille)
    s.plaque:SetShown(court and not nu or false) s.fondS:SetShown(not court) s.bordS:SetShown(not court)
    s.forme:SetShown(image ~= nil) if image then s.forme:SetTexture(B.IMG .. image) end
    s.lettre:SetText(texte)
    local c = B.db.manetteCouleurs and (TEINTES[st] or TEINTES.Letters)[k] or { .9, .96, 1 }
    s.forme:SetVertexColor(c[1], c[2], c[3]) s.lettre:SetTextColor(c[1], c[2], c[3]) s.bordS:SetVertexColor(c[1], c[2], c[3])
  end
  vivants[s] = true
  s.Met(touche)
  return s
end
local function symboles() for s in pairs(vivants) do s.Met(s.k) end end

-- Vibration : courte, et jamais plus forte que le réglage.
local finVibre = 0
function M.Vibre(force, duree)
  local v = (B.db.manetteVibre or 0) * force
  if not B.manette or v <= 0 or not C_GamePad or not C_GamePad.SetVibration then return end
  finVibre = GetTime() + duree
  sur(C_GamePad.SetVibration, "Low", math.min(1, v))
  C_Timer.After(duree + .01, function() if GetTime() >= finVibre then sur(C_GamePad.StopVibration) end end)
end
function M.Enfoncee(k) return k and sur(IsKeyDown, k) or false end
-- Stick droit, de -1 à 1. Le jeu nomme les sticks ; à défaut, le deuxième.
function M.RangStick()
  local e = M.Etat()
  for i = 1, e and e.stickCount or 0 do if sur(C_GamePad.StickIndexToConfigName, i - 1) == "Camera" then return i end end
  return 2
end
function M.Stick()
  local e = M.Etat()
  local s = e and e.sticks and e.sticks[M.rangStick or 2]
  if s and B.Connu(s.x) then return s.x, s.y, s.len or (s.x * s.x + s.y * s.y) ^ .5 end
  return 0, 0, 0
end

-- La croix ----------------------------------------------------------------------
local LC, HC, DX, DY = 58, 44, 62, 48
local GROUPES = { "topBar", "leftBar", "rightBar", "bottomBar" }
-- Une place : centre, écart entre ses deux grappes, hauteur, échelle.
local PLACES = { devant = { 0, 108, 126, 1 }, gauche = { -350, 66, 100, .66 }, droite = { 350, 66, 100, .66 }, milieu = { 10, 37, 189, .38 } }
M.PLACES = PLACES
local MAISON = { topBar = "devant", leftBar = "gauche", rightBar = "droite", bottomBar = "milieu" }
local SENS = { { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 } }
local vue, cartes, etiquettes, pions, vie, mana, dock, grappes = nil, {}, {}, {}, nil, nil, nil, {}
local signales, classe = {}, {}
local ouvert, dernier, tenue = 0, -9, .28

local function natif() local n = GamepadMainActionBarFrame return n and n.PageUnit and n.PageUnit.actionBars and n or nil end
-- La barre affichée dans un groupe : celle de la page, ou celle qui la remplace (créature contrôlée, posture, visée, raccourcis).
local function barreDe(u, g)
  local b = u.actionBars[g]
  if g == "topBar" then
    local a, p = u.activeBar, u.actionBars
    if a and a ~= p.topBar and a ~= p.leftBar and a ~= p.rightBar and a ~= p.bottomBar and not (a.GetParent and a:GetParent() ~= u.TopCenteredAnchor) then return a end
  end
  for _, o in ipairs(u.overrideBars or {}) do if o.IsBarActivelyOverridingActionBar and sur(o.IsBarActivelyOverridingActionBar, o, b) then return o end end
  return b
end
local function pageDe(u) return u.PageTracker and u.PageTracker.currentPage or 1 end

local recharge, releveA = {}, 0
local function enRecharge(s)
  local i = AB.GetActionCooldown(s)
  if not (i and i.isActive) then recharge[s] = false return false end
  -- isOnGCD n'est fiable qu'au moment de SPELL_UPDATE_COOLDOWN : même règle que les lames du clavier.
  if recharge[s] == nil then recharge[s] = not i.isOnGCD elseif not recharge[s] and GetTime() - releveA > 1.7 then recharge[s] = true end
  return recharge[s]
end
local function chacune(f) for _, g in ipairs(GROUPES) do for k = 1, 8 do f(cartes[g][k], g, k) end end end
local function releve()
  releveA = GetTime()
  chacune(function(l) local s = l.slot if s and AB.HasAction(s) then local i = AB.GetActionCooldown(s) recharge[s] = i and i.isActive and not i.isOnGCD or false end end)
end

local function creeCarte(g, k)
  local l = CreateFrame("Frame", nil, vue)
  l:SetSize(LC, HC)
  l.barre = B.Barre(l, { 1, 1, 1 })
  l.barre:SetAllPoints(l)
  l.barre:SetOrientation("VERTICAL")
  local t = l.barre:GetStatusBarTexture()
  t:SetAlpha(0)
  -- Même procédé que les lames du clavier : l'icône repousse avec la recharge, sans que l'addon lise la durée.
  local coupe = CreateFrame("Frame", nil, l)
  coupe:SetClipsChildren(true)
  coupe:SetPoint("TOPLEFT", t, "TOPLEFT")
  coupe:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT")
  l.coupeC = coupe
  l.icone = coupe:CreateTexture(nil, "ARTWORK")
  l.icone:SetSize(LC, LC)
  l.icone:SetPoint("CENTER", l, "CENTER")
  l.icone:SetTexCoord(.07, .93, .07, .93)
  l.lueur = coupe:CreateTexture(nil, "OVERLAY")
  l.lueur:SetAllPoints(l)
  l.lueur:SetColorTexture(1, 1, 1)
  l.lueur:SetBlendMode("ADD")
  l.lueur:SetAlpha(0)
  l.creux = B.Lamelle(l, .02, .03, .04, .74)
  l.vif = B.Lamelle(l, 1, 1, 1, .07, "BACKGROUND", 2)
  B.Masque(l, false, l.icone, l.lueur)
  l.jet = B.Lumiere(l, "lueur", LC * 2.3, HC * 2.5, B.GLACE, 1, "BACKGROUND", -1) l.jet:SetPoint("CENTER") l.jet:SetAlpha(0)
  -- Emplacements fixes du jeu : un symbole au trait, à notre style.
  l.fixe = B.Image(l, "m_saut", 26, "OVERLAY") l.fixe:SetPoint("CENTER") l.fixe:Hide()
  local dessus = CreateFrame("Frame", nil, l)
  dessus:SetAllPoints()
  l.reste = B.Texte(dessus, 19, "CENTER", "SemiBold")
  l.reste:SetPoint("CENTER")
  l.lien = C_DurationUtil.CreateDurationTextBinding()
  l.lien:SetFormatter(B.FormatDuree()) -- une seule unité : « 1m », sans déborder sur la voisine
  l.lien:SetFontString(l.reste)
  l.lien:SetEnabled(true)
  l.nombre = B.Texte(dessus, 14, "RIGHT", "SemiBold")
  l.nombre:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", -HC * B.PENTE - 2, 2)
  -- Le bouton à presser, sur l'action elle-même. Seul le groupe actif le montre.
  if g ~= "classe" then
    local s = M.Symbole(dessus, 19, TOUCHES[k]) s:SetPoint("CENTER", l, "TOPLEFT", HC * B.PENTE + 3, -2) s:SetAlpha(0)
    if k < 5 then s.fleche = B.Lumiere(s, "m_bras", 21, 21, B.GLACE, 1) s.fleche:SetPoint("CENTER") s.fleche:SetRotation(({ math.pi / 2, 0, -math.pi / 2, math.pi })[k]) s.forme:SetAlpha(.5) end
    l.bouton_ = s
  end
  l.groupeC, l.rangC, l.eclat, l.e = g, k, -9, 0
  -- À la souris, hors combat : lire, poser ou reprendre un sort. Le clic reste au jeu.
  l:EnableMouse(true)
  l:RegisterForDrag("LeftButton")
  l:SetScript("OnEnter", function()
    if ouvert < .3 then return end
    GameTooltip:SetOwner(l, "ANCHOR_NONE")
    GameTooltip:SetPoint("BOTTOM", vue, "BOTTOM", 0, 232)
    if l.slot and AB.HasAction(l.slot) then GameTooltip:SetAction(l.slot) else GameTooltip:Hide() end
  end)
  l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  l:SetScript("OnDragStart", function() if l.slot and not InCombatLockdown() and (not C_CVar.GetCVarBool("lockActionBars") or IsModifiedClick("PICKUPACTION")) then PickupAction(l.slot) end end)
  l:SetScript("OnReceiveDrag", function() if l.slot and not InCombatLockdown() then PlaceAction(l.slot) end end)
  l:SetScript("OnMouseUp", function() if l.slot and not InCombatLockdown() and GetCursorInfo() then PlaceAction(l.slot) end end)
  return l
end

local function signale(l)
  l.proc = false
  if not l.slot or not next(signales) then return end
  local genre, id, sous = GetActionInfo(l.slot)
  if B.Connu(id) and id and (genre == "spell" or genre == "macro" and sous == "spell") then l.proc = signales[C_Spell.GetSpellName(id) or ""] or false end
end
-- Reprend l'image d'un bouton spécial du jeu : marqueur de raid, portrait, curseur d'interaction.
local function copie(l, src)
  local vu = src and src.IsShown and src:IsShown()
  if not vu then return false end
  local atlas, image = sur(src.GetAtlas, src), sur(src.GetTexture, src)
  if B.Connu(atlas) and atlas then l.icone:SetTexCoord(0, 1, 0, 1) l.icone:SetAtlas(atlas) return true end
  if B.Connu(image) and image then
    l.icone:SetTexture(image)
    local ok, a, b, c, d, e, f, g, h = pcall(src.GetTexCoord, src)
    if ok and B.Connu(h) then l.icone:SetTexCoord(a, b, c, d, e, f, g, h) else l.icone:SetTexCoord(0, 1, 0, 1) end
    return true
  end
  return false
end
local function visee() local g = GamepadMode return g and g.IsTargetingModifierDown and sur(g.IsTargetingModifierDown) or false end
local FIXES = { [5] = "m_agir", [6] = "oeil", [7] = "x", [8] = "m_saut" }
local function charge(l)
  local b, fixe = l.source, nil
  l.fixe:Hide()
  l.icone:SetTexCoord(.07, .93, .07, .93) l.icone:SetSize(LC, LC)
  l.froid, l.special = false, false
  local s = l.slot
  if l.gele then
    l.special, l.vide = true, false
    -- Interagir montre ce que le jeu propose ; observer devient un marqueur pendant la visée.
    local repris = (l.rangC == 5 or l.rangC == 6 and visee()) and copie(l, b and b.SpecialActionIcon)
    if repris then l.icone:SetSize(32, 32) else l.icone:SetTexture(nil) l.fixe:SetTexture(B.IMG .. FIXES[l.rangC]) l.fixe:Show() end
    l.eteintC = l.rangC == 6 and not UnitExists("target") or l.rangC == 7 and not UnitExists("target")
  elseif s and AB.HasAction(s) then
    l.vide = false
    l.icone:SetTexture(B.IconeAction(s))
    l.froid = enRecharge(s)
  elseif l.ordre then
    local nom, image, jeton = GetPetActionInfo(l.ordre)
    l.vide = not nom
    l.icone:SetTexture(nom and (jeton and _G[image] or image) or nil)
  elseif b and copie(l, b.SpecialActionIcon) then l.vide, l.special = false, true l.eteintC = b.IsEnabled and sur(b.IsEnabled, b) == false
  else l.vide = true l.icone:SetTexture(nil) end
  signale(l)
  l.nombre:SetText(s and not l.vide and not l.special and AB.GetActionDisplayCount(s) or "")
  l.reste:SetShown(l.froid and true or false)
  if l.froid then
    l.lien:SetDuration(AB.GetActionCooldownDuration(s, true))
    l.barre:SetTimerDuration(AB.GetActionCooldownDuration(s, true), Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
  else
    l.barre:SetMinMaxValues(0, 1)
    l.barre:SetValue(1)
  end
end
local function teinte(l)
  if l.vide then return end
  if l.special then local k = l.eteintC and .45 or 1 l.icone:SetDesaturated(l.eteintC and true or false) l.icone:SetVertexColor(k, k, k) l.fixe:SetVertexColor(.9, .96, 1) l.fixe:SetAlpha(k) return end
  if not l.slot then l.icone:SetDesaturated(false) l.icone:SetVertexColor(1, 1, 1) return end
  local u, m = AB.IsUsableAction(l.slot)
  l.icone:SetDesaturated(l.froid or not (u or m))
  if l.froid or not (u or m) then l.icone:SetVertexColor(.6, .6, .6) elseif l.loin then l.icone:SetVertexColor(1, .42, .38) elseif m then l.icone:SetVertexColor(.4, .55, 1) else l.icone:SetVertexColor(1, 1, 1) end
end
local actif, pageVue = "topBar", 1
-- Relit tout le montage natif : quelle barre occupe chaque groupe, et quelle action porte chaque bouton.
local function lis()
  local n = natif()
  if not n then return end
  local u = n.PageUnit
  pageVue, actif = pageDe(u), "topBar"
  for _, g in ipairs(GROUPES) do
    local b = barreDe(u, g)
    if b and b == u.activeBar then actif = g end
    for k = 1, 8 do
      local l, src = cartes[g][k], b and b.actionButtons and b.actionButtons[k]
      l.source = src
      l.gele = b == u.actionBars.topBar and k > 4
      l.ordre = b == u.actionBars.possessBar and src and src.GetID and sur(src.GetID, src) or nil
      local s = src and not l.gele and not l.ordre and src.action
      if not (B.Connu(s) and type(s) == "number" and s > 0) then s = nil end
      if s ~= l.slot then l.loin = nil recharge[s or 0] = nil end
      l.slot = s
    end
  end
  for i, cle in ipairs({ "LeftClassAction", "RightClassAction" }) do
    local src, l = u[cle], classe[i]
    if l then l.source = src l.montreC = src and src.IsShown and src:IsShown() or false end
  end
end
local function tout()
  if not B.manette or not natif() then return end
  lis()
  chacune(function(l) charge(l) teinte(l) end)
  for _, l in ipairs(classe) do if l.montreC then charge(l) if l.vide and l.source then copie(l, l.source.icon) l.vide = false end teinte(l) end end
end
M.Tout = tout

local function points()
  if not vie then return end
  vie:SetMinMaxValues(0, UnitHealthMax("player")) vie:SetValue(UnitHealth("player"), Enum.StatusBarInterpolation.ExponentialEaseOut)
  -- Points de combo : cinq traits sous la ressource, pour les classes à énergie.
  local _, jeton = UnitPowerType("player")
  local m = UnitPowerMax("player", Enum.PowerType.ComboPoints)
  M.aCombo = jeton == "ENERGY" and (not B.Connu(m) or m > 0)
  if M.aCombo then for _, b in ipairs(M.combo) do b:SetValue(B.PointsCombo()) end end
  mana:SetMinMaxValues(0, UnitPowerMax("player")) mana:SetValue(UnitPower("player"), Enum.StatusBarInterpolation.ExponentialEaseOut)
end

-- Pose : la navigation demande de ranger un sort sur la croix, elle passe alors devant les fenêtres.
function M.Pose(v) M.pose = v if vue then vue:SetFrameStrata(v and "FULLSCREEN_DIALOG" or "MEDIUM") end end
function M.CarteDevant(k) return cartes[actif] and cartes[actif][k], actif end

local etats = {}
local function voile_(o, v) if o.va_ ~= v then o.va_ = v o:SetAlpha(v) end end
local function dessine(_, dt)
  local n = natif()
  if not n then return end
  local u = n.PageUnit
  -- Le jeu change de barre dès qu'une gâchette bouge : relu à chaque image.
  local signe = tostring(u.activeBar) .. pageDe(u) .. (visee() and "v" or "")
  if signe ~= M.signe then M.signe = signe tout() if ouvert > .5 then M.Vibre(.35, .02) end end
  if B.manette and n:GetAlpha() > 0 then n:SetAlpha(0) end
  local t, combat = GetTime(), InCombatLockdown()
  local appui = false
  for k = 1, 8 do
    local bas = M.Enfoncee(M.touches[k])
    local l = cartes[actif][k]
    -- Un bouton pressé dans une fenêtre ne compte pas pour la croix, même relâché après la fermeture.
    if bas and not M.navigue and not M.pose and l.basC ~= "fenetre" then appui = true if not l.basC then l.eclat = t end end
    if not bas then l.basC = false elseif M.navigue then l.basC = "fenetre" elseif not l.basC then l.basC = true end
    if grappes[k] then grappes[k].e = B.Vers(grappes[k].e, bas and l.basC ~= "fenetre" and 1 or 0, dt, bas and 34 or 10) end
  end
  if appui or actif ~= "topBar" then dernier = t end
  local occupe = not M.pose and (B.Occupe() or M.navigue)
  local repos = B.db.manetteRepos
  local vif = M.pose or combat or t - dernier < 2.5 or UnitExists("target")
  local but = occupe and 0 or vif and 1 or repos == "pleine" and 1 or repos == "discrete" and .5 or 0
  ouvert = B.Vers(ouvert, but, dt, but > ouvert and 14 or 5)
  if ouvert < .004 then ouvert = 0 end
  B.ouvertManette = ouvert
  -- Invisible : une dernière image pour tout éteindre, puis plus aucun dessin.
  if ouvert == 0 and M.nul_ then return end
  M.nul_ = ouvert == 0
  -- Le quatrième groupe ne sort qu'avec une gâchette tenue, ou si l'un de ses sorts s'allume.
  local utile = M.pose or actif ~= "topBar"
  if not utile then for k = 1, 8 do if cartes.bottomBar[k].proc then utile = true end end end
  for _, g in ipairs(GROUPES) do
    -- Le groupe tenu passe devant ; celui de base prend la place qu'il laisse.
    local p = g == actif and "devant" or g == "topBar" and MAISON[actif] or MAISON[g]
    local e, q = etats[g], PLACES[p]
    if not e then e = { q[1], q[2], q[3], q[4], 1 } etats[g] = e end
    local v = B.db.anims and 20 or 900
    for i = 1, 4 do e[i] = B.Vers(e[i], q[i], dt, v) end
    local devant = g == actif
    e[5] = B.Vers(e[5], devant and 1 or (not (B.db.manettePetits or M.pose) or p == "milieu" and not utile) and 0 or vif and .86 or .5, dt, 14)
    for k = 1, 8 do
      local l, d, cote = cartes[g][k], SENS[(k - 1) % 4 + 1], k < 5 and -1 or 1
      l.e = B.Vers(l.e, t - l.eclat < tenue and 1 or 0, dt, t - l.eclat < tenue and 30 or 8)
      if l.e < .004 then l.e = 0 end
      local s = e[4] * (1 + .07 * l.e)
      local x, y = e[1] + cote * e[2] + (d[1] * DX + d[2] * DY * B.PENTE) * e[4], e[3] + d[2] * DY * e[4]
      if l.x_ ~= x or l.y_ ~= y or l.s_ ~= s then
        l.x_, l.y_, l.s_ = x, y, s
        l:SetScale(s)
        l:SetPoint("CENTER", vue, "BOTTOM", x / s, y / s)
      end
      local niv = (devant and 20 or 6) + (l.e > .2 and 6 or 0)
      if l.niv_ ~= niv then l.niv_ = niv l:SetFrameLevel(niv) end
      -- Un emplacement vide reste en creux, plus discret.
      voile_(l, ouvert * e[5] * (l.vide and (devant and .5 or .32) or 1))
      voile_(l.lueur, math.max(l.e * .4, l.proc and .22 + .14 * math.sin(t * 5) or 0))
      voile_(l.jet, math.max(l.e * .6, l.proc and .42 + .12 * math.sin(t * 5) or 0))
      voile_(l.vif, devant and .07 or .04)
      voile_(l.bouton_, devant and 1 or 0)
      local lisible = e[4] > .6
      voile_(l.reste, lisible and 1 or 0) voile_(l.nombre, lisible and 1 or 0)
    end
  end
  local n8 = cartes.topBar[5]
  if n8.gele and n.isMeleeAttacking then voile_(n8.jet, .35 + .2 * math.sin(t * 6)) end
  for k, s in ipairs(grappes) do
    local c = s.cS
    -- Au centre, le bouton ne s'allume qu'une fois pressé : chaque action porte déjà le sien.
    s:SetAlpha(ouvert * (s.bras and 1 or s.e))
    if s.bras then s.bras:SetAlpha(s.e) else s.halo:SetAlpha(s.e * .8) s:SetScale(1 + .16 * s.e) s:SetPoint("CENTER", vue, "BOTTOM", c[1] / (1 + .16 * s.e), c[2] / (1 + .16 * s.e)) end
  end
  M.croix:SetAlpha(ouvert * .3)
  for g, s in pairs(etiquettes) do
    -- La gâchette tenue s'affiche en grand au milieu de la croix ; les autres restent près de leur groupe.
    local tenu = g == actif
    if s.tenu_ ~= tenu then
      s.tenu_, s.v = tenu, 0
      local e = tenu and 1.5 or 1
      s:SetScale(e) s:SetPoint("CENTER", vue, "BOTTOM", (tenu and 0 or s.x_) / e, (tenu and 82 or s.y_) / e)
    end
    s.v = B.Vers(s.v, tenu and 1 or .8, dt, 14)
    s:SetAlpha(ouvert * s.v * ((tenu or B.db.manettePetits and (g ~= "bottomBar" or utile)) and 1 or 0))
  end
  for i, p in ipairs(pions) do
    p.v = B.Vers(p.v or 0, i == pageVue and 1 or 0, dt, 14)
    p:SetSize(12 + 14 * p.v, 4) p:SetAlpha(ouvert * (i > 3 and pageVue ~= 4 and 0 or M.pose and 0 or .3 + .7 * p.v))
    p:SetPoint("BOTTOM", vue, "BOTTOM", (i - 2) * 26, 51)
  end
  for i, l in ipairs(classe) do l:SetShown(l.montreC and ouvert > 0) l:SetAlpha(ouvert * .9) end
  local w = B.db.manetteVie and not M.pose and ouvert or 0
  vie:SetAlpha(w) mana:SetAlpha(w)
  for _, b in ipairs(M.combo) do b:SetAlpha(M.aCombo and ouvert or 0) end
  dock:SetAlpha(ouvert * (vif and 1 or .6))
  dock.nuit_:SetVertexColor(0, 0, 0, M.pose and .95 or .5)
  -- Le sort à ranger attend au-dessus de la croix.
  local porte = M.pose and M.PoseImage and M.PoseImage()
  dock.porte:SetShown(porte and true or false)
  if porte then dock.porte.i:SetTexture(porte) dock.porte:SetPoint("BOTTOM", 10, 238 + 4 * math.sin(t * 3)) end
end

local function construit()
  vue = B.Racine("BIGILUAManette", "manetteTaille", "manette")
  B.Poignee("manette", "La croix (manette)", vue, "BOTTOM", 0, 30, 960, 206)
  dock = CreateFrame("Frame", nil, vue) dock:SetPoint("BOTTOM", 0, 22) dock:SetSize(960, 210) dock:SetFrameLevel(1)
  local o = dock:CreateTexture(nil, "BACKGROUND", nil, -8) o:SetTexture(B.IMG .. "nuit") o:SetPoint("TOPLEFT", -80, 30) o:SetPoint("BOTTOMRIGHT", 80, -40) o:SetVertexColor(0, 0, 0, .5)
  dock.nuit_ = o
  local q = CreateFrame("Frame", nil, dock) q:SetSize(56, 56) q:SetPoint("BOTTOM", 10, 238) q:SetFrameLevel(40) q:Hide()
  B.Lumiere(q, "lueur", 150, 150, B.GLACE, .5, "BACKGROUND"):SetPoint("CENTER")
  q.i = q:CreateTexture(nil, "ARTWORK") q.i:SetAllPoints() q.i:SetTexCoord(.08, .92, .08, .92) B.Masque(q, true, q.i) B.Bord(q, 8, B.GLACE[1], B.GLACE[2], B.GLACE[3], .9)
  dock.porte = q
  for _, g in ipairs(GROUPES) do cartes[g] = {} for k = 1, 8 do cartes[g][k] = creeCarte(g, k) end end
  for i = 1, 2 do
    local l = creeCarte("classe", i) l:SetScale(.62) l:SetPoint("CENTER", vue, "BOTTOM", (i == 1 and -1 or 1) * 520 / .62, 112 / .62) l:Hide()
    classe[i] = l
  end
  -- Au creux de chaque grappe : les boutons à presser, qui s'éclairent avec eux.
  local cx, cy = PLACES.devant[2], PLACES.devant[3]
  local croix = CreateFrame("Frame", nil, vue) croix:SetSize(38, 38) croix:SetPoint("CENTER", vue, "BOTTOM", -cx, cy) croix:SetFrameLevel(30)
  B.Image(croix, "m_dpad", nil):SetAllPoints() M.croix = croix
  for k = 1, 8 do
    local d = SENS[(k - 1) % 4 + 1]
    if k < 5 then
      local s = CreateFrame("Frame", nil, vue) s:SetSize(38, 38) s:SetPoint("CENTER", vue, "BOTTOM", -cx, cy) s:SetFrameLevel(31)
      s.bras = B.Lumiere(s, "m_bras", 38, 38, B.GLACE, 1) s.bras:SetPoint("CENTER") s.bras:SetRotation(({ math.pi / 2, 0, -math.pi / 2, math.pi })[k]) s.bras:SetAlpha(0)
      s.e, grappes[k] = 0, s
    else
      local s = M.Symbole(vue, 17, TOUCHES[k], true) s:SetFrameLevel(31)
      s.cS = { cx + d[1] * 15 + d[2] * 13 * B.PENTE, cy + d[2] * 13 }
      s.halo = B.Lumiere(s, "lueur", 58, 58, { 1, 1, 1 }, 1, "BACKGROUND") s.halo:SetPoint("CENTER") s.halo:SetAlpha(0)
      s:SetPoint("CENTER", vue, "BOTTOM", s.cS[1], s.cS[2])
      s.e, grappes[k] = 0, s
    end
  end
  for g, k in pairs({ leftBar = { "PADLTRIGGER" }, rightBar = { "PADRTRIGGER" }, bottomBar = { "PADLTRIGGER", "PADRTRIGGER" } }) do
    local p = PLACES[MAISON[g]]
    local s = CreateFrame("Frame", nil, vue) s:SetSize(80, 18) s:SetPoint("CENTER", vue, "BOTTOM", g == "bottomBar" and 14 or p[1], g == "bottomBar" and 226 or 58) s:SetFrameLevel(12)
    for i, t in ipairs(k) do M.Symbole(s, 21, t):SetPoint("CENTER", (i - (#k + 1) / 2) * 34, 0) end
    s.x_, s.y_ = g == "bottomBar" and 14 or p[1], g == "bottomBar" and 226 or 58
    etiquettes[g] = s
  end
  for i = 1, 4 do local p = CreateFrame("Frame", nil, vue) p:SetSize(12, 4) p:SetFrameLevel(12) B.Lamelle(p, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) pions[i] = p end
  vie = B.BarreRonde(vue, B.VIE, 3, 30) vie:SetSize(420, 5) vie:SetPoint("BOTTOM", 2, 41)
  mana = B.BarreRonde(vue, B.GLACE, 3) mana:SetSize(420, 4) mana:SetPoint("BOTTOM", 0, 34)
  M.combo = {}
  for i = 1, 5 do
    local b = B.BarreRonde(vue, { 1, .72, .3 }, 3)
    b:SetSize(80, 5) b:SetPoint("BOTTOM", (i - 3) * 85, 23) b:SetMinMaxValues(i - 1, i) b:SetValue(0) b:SetAlpha(0)
    M.combo[i] = b
  end
  vue:Hide()
  vue:SetScript("OnUpdate", B.Garde("dessin de la croix", dessine))
end

-- Bascule entre les deux modes -------------------------------------------------------
local attente = false
-- Ce qui touche à des boutons sécurisés attend la fin du combat.
local function regle()
  if InCombatLockdown() then attente = true return end
  attente = false
  local v = B.manette
  -- Le dessin et le bouton de la roue changent de stick ensemble.
  M.rangStick = M.RangStick()
  for _, n in ipairs({ "BIGILUASecurise", "BIGILUAPostures" }) do if _G[n] then _G[n]:SetShown(not v) end end
  -- Postures et ordres du familier passent par le menu volant du jeu, qui reste visible.
  if BIGILUAFamilierBarre then RegisterStateDriver(BIGILUAFamilierBarre, "visibility", v and "hide" or "[pet]show;hide") end
  local n = natif()
  if n then for _, b in pairs(n.PageUnit.actionBars) do for _, x in ipairs(b.actionButtons or {}) do if x.EnableMouse then x:EnableMouse(not v) end end end end
  if B.RoueRemplit then
    if BIGILUARoue then BIGILUARoue:SetAttribute("manette", v or nil) BIGILUARoue:SetAttribute("stick", M.rangStick) end
    B.RoueRemplit() B.RoueTouche()
  end
end
local function mode() return C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad end
local function disposition() local ok, l = pcall(function() return C_EditMode.GetLayouts() end) return ok and l and l.activeLayout end
-- Le jeu choisit la disposition « Moderne » en quittant son mode manette : celle du joueur est reprise, minicarte comprise.
-- Retenue seulement au clavier, et jamais dans les secondes qui suivent un changement : le jeu vient alors d'écrire la sienne.
local reprise = false -- disposition du joueur à reprendre à la fin du combat
local function retient() if not reprise and not mode() and not B.manette and GetTime() - (M.quitte or -9) > 3 then local t = BIGILUA_DB.manetteDispositions if type(t) ~= "table" then t = {} BIGILUA_DB.manetteDispositions = t end t[B.CleProfil()] = disposition() or t[B.CleProfil()] end end
local function rend()
  local d = type(BIGILUA_DB.manetteDispositions) == "table" and BIGILUA_DB.manetteDispositions[B.CleProfil()]
  reprise = d ~= nil and d ~= false and InCombatLockdown() and disposition() ~= d
  if d and not InCombatLockdown() and disposition() ~= d then C_EditMode.SetActiveLayout(d) B.Note("disposition", "reprise en quittant le mode manette") end
end
local function change()
  local v = mode() and natif() ~= nil
  if v == B.manette then return end
  B.manette = v
  if v then
    for k = 1, 8 do M.touches[k] = GetBindingKey("GAMEPADACTIONBUTTON" .. k) or TOUCHES[k] end
    symboles()
    M.signe = nil
    vue:Show() tout() points()
    dernier = GetTime()
  else
    M.quitte = GetTime()
    local n = natif() if n then n:SetAlpha(1) end
    C_Timer.After(.3, B.Garde("disposition", rend))
  end
  -- Les deux jeux de lames se croisent : l'un s'efface pendant que l'autre arrive.
  if BIGILUAVue then B.Anime(BIGILUAVue, "m_man", v and 0 or 1, 12, function(o, x) o:SetAlpha(x) end) end
  if BIGILUACombo then BIGILUACombo:SetShown(not v) end
  if not v then B.Anime(vue, "m_man", 0, 16, function(o, x) o:SetAlpha(x) if x < .01 and not B.manette then o:Hide() end end) else B.Anime(vue, "m_man", 1, 12, function(o, x) o:SetAlpha(x) end) end
  regle()
  if M.Navigation then M.Navigation() end
  B.Note("mode manette", v and "actif, symboles " .. M.Style() or "quitté")
end
-- Demande au jeu de passer d'une interface à l'autre. S'il refuse, le journal le dit et rien n'insiste.
local function demande(v)
  if InCombatLockdown() or M.refus or mode() == v or C_CVar.GetCVar("InputDeviceInterfaceStyle") == nil then return end
  if v then retient() end
  -- Gardé par personnage : le réglage du jeu survit à un rechargement.
  if type(BIGILUA_DB.manetteParNous) ~= "table" then BIGILUA_DB.manetteParNous = {} end
  BIGILUA_DB.manetteParNous[B.CleProfil()] = v or nil
  local ok, err = pcall(C_CVar.SetCVar, "InputDeviceInterfaceStyle", v and "1" or "0")
  C_Timer.After(1, B.Garde("bascule", function() if mode() ~= v and not InCombatLockdown() and M.veut == v then M.refus = true B.Note("bascule manette", "le jeu garde son mode : " .. tostring(ok and "réglage sans effet" or err)) end end))
end
local depuis, decide
function M.Demande()
  if M.question or InCombatLockdown() then return end
  if BIGILUADemandeManette then M.question = BIGILUADemandeManette BIGILUADemandeManette:Show() return end
  local f = CreateFrame("Frame", "BIGILUADemandeManette", UIParent) M.question = f
  f:SetSize(470, 156) f:SetPoint("TOP", 0, -210) f:SetFrameStrata("DIALOG") f:EnableMouse(true)
  B.Carte(f, 14, .035, .05, .065, .96)
  local t = B.Texte(f, 22, "LEFT", "Light") t:SetPoint("TOPLEFT", 24, -18) t:SetText("Manette détectée")
  local s = B.Texte(f, 15, "LEFT") s:SetPoint("TOPLEFT", 24, -48) s:SetWidth(420) s:SetTextColor(.74, .82, .86) s:SetText("Passer à l'interface manette dès qu'elle sert ? A : activer. B : plus tard. Réglage modifiable à tout moment.")
  local function choisit(v) B.db.manetteMode = v M.question = nil f:Hide() decide() end
  -- Échap ou B : pas de réponse, la question reviendra à la prochaine connexion.
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUADemandeManette"
  f:EnableGamePadButton(true)
  f:SetScript("OnShow", function() f.ne_ = GetTime() end) f.ne_ = GetTime()
  -- Les autres boutons vont au jeu. L'appui qui réveille la manette ne vaut pas réponse.
  f:SetScript("OnGamePadButtonDown", function(_, k)
    if k ~= "PAD1" and k ~= "PAD2" or GetTime() - f.ne_ < .6 then return true end
    if k == "PAD1" then choisit("auto") else f:Hide() end
  end)
  -- Le combat passe avant : la question se retire et reviendra après.
  f:RegisterEvent("PLAYER_REGEN_DISABLED")
  f:SetScript("OnEvent", function() if f:IsShown() then f:Hide() M.question = nil end end)
  B.Bouton(f, 190, 34, "Activer", function() choisit("auto") end, true):SetPoint("BOTTOMRIGHT", -20, 16)
  B.Bouton(f, 190, 34, "Rester au clavier", function() choisit("clavier") end):SetPoint("BOTTOMRIGHT", -220, 16)
end
function decide()
  local r = B.db.manetteMode
  -- Première manette détectée : rien ne change sans l'accord du joueur.
  if r == "demande" then
    -- Un mode manette choisi dans les options du jeu reste en place : seul celui que l'addon a activé est rendu.
    if B.manette then if type(BIGILUA_DB.manetteParNous) == "table" and BIGILUA_DB.manetteParNous[B.CleProfil()] then M.veut = false demande(false) end return end
    if M.sert == true then M.Demande() end
    return
  end
  if r == "manette" then M.veut = true elseif r == "clavier" then M.veut = false
  elseif M.sert == true then M.veut = true
  elseif M.sert == false and GetTime() - (depuis or 0) >= (B.db.manetteRetour or 4) then M.veut = false end
  if M.veut ~= nil then demande(M.veut) end
end

-- Bouton de la roue : le choix du joueur, sinon le premier que le jeu laisse libre.
local LIBRES = { "PADPADDLE1", "PADPADDLE2", "PADRSTICK", "PADLSTICK", "PADPADDLE3", "PADPADDLE4", "PADSOCIAL", "PADBACK" }
function M.ToucheRoue()
  local v = B.db.manetteRoue
  if v == "aucun" then return nil elseif v ~= "auto" then return v end
  for _, k in ipairs(LIBRES) do
    local a = GetBindingAction(k, true)
    -- La redirection de la roue masque une commande que le joueur vient de poser sur ce bouton : la commande d'origine compte aussi.
    local propre = GetBindingAction(k) or ""
    if (a == nil or a == "" or a:find("BIGILUARoue", 1, true)) and (propre == "" or propre:find("BIGILUARoue", 1, true)) then return k end
  end
  B.Note("roue à la manette", "aucun bouton libre : en choisir un dans les réglages")
end
-- Les écrans que la roue ouvre en mode manette. Ils passent par les boutons du menu, valables aussi en combat.
local ECRANS = { { "user", "user", "Personnage" }, { "backpack", "backpack", "Sacs" }, { "mappe", "mappe", "Carte" }, { "scrolltext", "scroll-text", "Quêtes" }, { "bookopen", "book-open", "Grimoire" }, { "sparkles", "sparkles", "Talents" },
  { "hammer", "hammer", "Métiers" }, { "castle", "castle", "Groupes" }, { "users", "users", "Social" }, { "pawprint", "paw-print", "Collections" }, { "menu", "menu", "Pause" } }
function M.Ecrans()
  local l = {}
  for _, e in ipairs(ECRANS) do if _G["BIGILUAMenu_" .. e[1]] then l[#l + 1] = { clic = "/click BIGILUAMenu_" .. e[1], image = e[2], nom = e[3] } end end
  if BIGILUAPadOutils then l[#l + 1] = { clic = "/click BIGILUAPadOutils", image = "grille", nom = "Outils" } end
  return l
end
-- Actions déjà posées sur la croix, toutes pages comprises : la roue ne les répète pas.
function M.Pris(vus)
  for i = 1, 300 do if sur(C_GamepadUI and C_GamepadUI.IsValidGamepadActionStorageSlotIndex, i) then local cle = B.CleAction(i) if cle then vus[cle] = true end end end
end

-- Appelé par la page « Manette » après chaque changement.
function B.ManetteMaj()
  if not vue then return end
  symboles()
  B.Echelles()
  M.refus = nil
  decide()
  if B.manette then tout() if InCombatLockdown() then B.roueARefaire = true else B.RoueRemplit() B.RoueTouche() end end
  if M.Navigation then M.Navigation() end
end

-- Procs.lua annonce un sort disponible aux lames : la croix l'apprend au passage.
local annonce = B.Signale
function B.Signale(nom, v)
  if annonce then annonce(nom, v) end
  if not nom then return end
  local neuf = v and not signales[nom]
  signales[nom] = v or nil
  if not B.manette then return end
  local vu = false
  chacune(function(l) signale(l) if l.proc then vu = true end end)
  if neuf and vu then M.Vibre(.8, .09) end
end

M.touches = { unpack(TOUCHES) }
B.modules[#B.modules + 1] = { "manette", function()
  M.rangStick = 2
  construit()
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "INPUT_DEVICE_INTERFACE_TRANSITION", "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "GAME_PAD_CONFIGS_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS",
    "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "UPDATE_BONUS_ACTIONBAR", "PET_BAR_UPDATE", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "PLAYER_SOFT_INTERACT_CHANGED",
    "PLAYER_SOFT_ENEMY_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UNIT_DISPLAYPOWER" }) do e:RegisterEvent(n) end
  pcall(e.RegisterEvent, e, "COMBO_TARGET_CHANGED")
  for _, n in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER" }) do e:RegisterUnitEvent(n, "player") end
  e:SetScript("OnEvent", B.Garde("manette", function(_, n, a)
    if n == "INPUT_DEVICE_INTERFACE_TRANSITION" then
      if a == Enum.InputDeviceInterfaceType.Mkb then M.quitte = GetTime() end
      -- Après les propres réglages du jeu, prévenu par le même événement.
      C_Timer.After(0, B.Garde("changement de mode", change))
    elseif n == "GAME_PAD_ACTIVE_CHANGED" then M.sert, depuis = a and true or false, GetTime() decide()
    elseif n == "GAME_PAD_DISCONNECTED" then M.sert, depuis = false, -99 decide()
    elseif n == "GAME_PAD_CONNECTED" or n == "GAME_PAD_CONFIGS_CHANGED" then if n == "GAME_PAD_CONNECTED" then M.refus = nil end regle() symboles()
    elseif n == "EDIT_MODE_LAYOUTS_UPDATED" then retient()
    elseif n == "UPDATE_BINDINGS" then
      for k = 1, 8 do M.touches[k] = GetBindingKey("GAMEPADACTIONBUTTON" .. k) or TOUCHES[k] end
      -- Poser la redirection prévient aussi par cet événement : rien à refaire si le bouton reste le même.
      if B.manette and B.RoueTouche and M.ToucheRoue() ~= B.roueBouton then if InCombatLockdown() then B.roueARefaire = true else B.RoueTouche() end end
    elseif n:find("^UNIT_") then if B.manette then points() end
    else
      if n == "PLAYER_ENTERING_WORLD" then M.refus = nil retient() change() elseif n == "PLAYER_REGEN_ENABLED" then if attente then regle() end if reprise then reprise = false if not B.manette then rend() end end decide() end
      if not B.manette then return end
      if n == "SPELL_UPDATE_COOLDOWN" then releve() end
      -- L'image d'interaction arrive une image plus tard dans le jeu.
      if n:find("SOFT") or n == "PLAYER_TARGET_CHANGED" then C_Timer.After(.05, B.Garde("croix", tout)) else tout() end
      points()
    end
  end))
  C_Timer.NewTicker(.2, B.Garde("veille de la manette", function()
    if B.db.manetteMode == "auto" and M.sert == false then decide() end
    if not B.manette then return end
    chacune(function(l)
      if not l.slot or l.vide then return end
      local p = AB.IsActionInRange(l.slot, "target")
      local loin = B.Connu(p) and p == false
      if loin ~= l.loin then l.loin = loin teinte(l) end
      if (l.froid and true or false) ~= (enRecharge(l.slot) and true or false) then local fini = l.froid charge(l) teinte(l) if fini and l.groupeC == actif then l.eclat = GetTime() - .1 end end
    end)
    local i = cartes.topBar[5] if i.gele then charge(i) teinte(i) end
  end))
  retient() change() decide()
end }
