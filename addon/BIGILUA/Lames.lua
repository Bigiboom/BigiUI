local _, B = ...
local AB = C_ActionBar
local LARGE, PLEIN, ECART, HAUT, BAS = 28, 62, 4, 52, 68
local BARRES = { { "ACTIONBUTTON", 1 }, { "MULTIACTIONBAR1BUTTON", 61 }, { "MULTIACTIONBAR2BUTTON", 49 }, { "MULTIACTIONBAR3BUTTON", 25 },
  { "MULTIACTIONBAR4BUTTON", 37 }, { "MULTIACTIONBAR5BUTTON", 145 }, { "MULTIACTIONBAR6BUTTON", 157 }, { "MULTIACTIONBAR7BUTTON", 169 } }
B.BARRES = BARRES
local MODS = { "SHIFT", "CTRL", "ALT" }
local COURT = { BUTTON3 = "S3", BUTTON4 = "S4", BUTTON5 = "S5", SPACE = "Esp", MOUSEWHEELUP = "M+", MOUSEWHEELDOWN = "M-" }

local vue, sec, tete, lames, slots, pages, nb = nil, nil, nil, {}, {}, {}, 0
local ouvert, page, bonus = 0, "", 1
local TENUE = .28 -- durée d'éclairage après un appui, supérieure à l'intervalle entre deux appuis rapides
local ligne = {}
local grille = false -- un sort ou un objet est au curseur : les emplacements vides se montrent aussi
local reserve, socle, extra = {}, 0, 0 -- touches vides de la barre 1 : un véhicule peut les remplir en plein combat
local coeur = 0 -- nombre de lames de la page sans modificateur : c'est elle qui est centrée

-- Postures (druide, voleur, guerrier) : la barre 1 change de page.
local function reel(slot) return slot <= 12 and (bonus - 1) * 12 + slot or slot end

-- Un bouton sécurisé par emplacement : c'est lui que les touches actionnent, en combat aussi.
local function bouton(slot)
  local b = slots[slot]
  if b then return b end
  b = CreateFrame("Button", "BIGILUAEmplacement" .. slot, tete, "SecureActionButtonTemplate")
  b:SetSize(1, 1)
  b:SetPoint("BOTTOMLEFT", tete, "BOTTOMLEFT")
  b:EnableMouse(false)
  b:RegisterForClicks("AnyDown", "AnyUp")
  b:SetAttribute("type", "action")
  b:SetAttribute("action", reel(slot)) -- posture déjà prise : la barre 1 n'est pas forcément sur sa première page
  b:SetAttribute("base", slot)
  if slot <= 12 then b:SetAttribute("_childupdate-page", [[ self:SetAttribute("action", (tonumber(message) - 1) * 12 + self:GetAttribute("base")) ]]) end
  b:SetScript("PostClick", function(_, _, down)
    if down then for _, l in ipairs(lames) do if l.slot == slot then l.eclat = GetTime() end end end
  end)
  if B.VoletPose then B.VoletPose(b, true) end
  slots[slot] = b
  return b
end

-- isOnGCD n'est fiable que pendant SPELL_UPDATE_COOLDOWN : l'état est relevé à cet instant et réutilisé ailleurs.
-- Sans cela, la recharge globale serait prise pour la recharge du sort.
local recharge, releveA, depuis = {}, 0, {}
local function releve()
  releveA = GetTime()
  for _, p in pairs(pages) do for _, e in pairs(p) do
    local s = reel(e.slot)
    if AB.HasAction(s) then local i = AB.GetActionCooldown(s) recharge[s] = i and i.isActive and not i.isOnGCD or false else recharge[s] = nil end
  end end
end
local function enRecharge(s)
  local i = AB.GetActionCooldown(s)
  if not (i and i.isActive) then recharge[s], depuis[s] = false, nil return false end
  depuis[s] = depuis[s] or GetTime()
  if recharge[s] == nil then recharge[s] = not i.isOnGCD
  -- Toujours active alors que la recharge globale est terminée : vraie recharge (objets, dont l'événement peut manquer).
    -- La durée compte depuis le début de cette recharge : sinon la recharge globale ferait clignoter le décompte à chaque sort.
  elseif not recharge[s] and GetTime() - releveA > 1.7 and GetTime() - depuis[s] > 1.7 then recharge[s] = true end
  return recharge[s]
end

-- Sorts signalés comme disponibles (Procs.lua) : la touche reste éclairée.
local signales = {}
local function signale(l)
  l.proc = false
  if not l.slot or l.vide or not next(signales) then return end
  local genre, id, sous = GetActionInfo(reel(l.slot))
  if B.Connu(id) and id and (genre == "spell" or genre == "macro" and sous == "spell") then l.proc = signales[C_Spell.GetSpellName(id) or ""] or false end
end
function B.Signale(nom, v) if nom then signales[nom] = v or nil for i = 1, nb do signale(lames[i]) end end end

local function charge(l)
  local s = l.slot and reel(l.slot)
  local a = s and AB.HasAction(s)
  l.vide = not a
  signale(l)
  l.nombre:SetText(a and AB.GetActionDisplayCount(s) or "")
  if not a then l.reste:Hide() l.icone:SetTexture(nil) l.barre:SetMinMaxValues(0, 1) l.barre:SetValue(1) return end
  local image = B.IconeAction(s)
  l.icone:SetTexture(image)
  l.attendImage = image == nil
  local avant = l.froid
  l.froid = enRecharge(s)
  if l.froid and not avant then l.debut = GetTime() end
  l.reste:SetShown(l.froid and B.db.lameDecompte or false)
  if l.froid then
    l.lien:SetDuration(AB.GetActionCooldownDuration(s, true))
    l.barre:SetTimerDuration(AB.GetActionCooldownDuration(s, true), Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
    B.Note("recharge", "affichée" .. (InCombatLockdown() and " en combat" or " hors combat"))
  else
    l.barre:SetMinMaxValues(0, 1)
    l.barre:SetValue(1)
  end
end
local function teinte(l)
  if l.vide then return end
  local u, mana = AB.IsUsableAction(reel(l.slot))
  l.icone:SetDesaturated(l.froid or not (u or mana))
  if l.froid or not (u or mana) then l.icone:SetVertexColor(.6, .6, .6) elseif mana then l.icone:SetVertexColor(.4, .55, 1) else l.icone:SetVertexColor(1, 1, 1) end
end
local function tout() for i = 1, nb do charge(lames[i]) teinte(lames[i]) end end

local function changePage(p) if vue then vue.replie = nil end
  if not pages[p] or not next(pages[p]) then p = "" end
  page = p
  for i = 1, nb do
    local l, e = lames[i], pages[p][i] or p == "" and reserve[i] or nil
    l.slot = e and e.slot
    l.loin = nil
    l.touche:SetText(e and e.nom or "")
    if p == "" then l.touche:SetTextColor(1, 1, 1) else l.touche:SetTextColor(1, .88, .54) end
  end
  tout()
end
-- Un sort ou un objet tenu à la souris : les lames s'ouvrent pour le recevoir. Lu à chaque image, jamais mémorisé.
local TENU = { spell = true, item = true, macro = true, petaction = true, mount = true, companion = true, battlepet = true, equipmentset = true, flyout = true }
-- Deux modificateurs tenus : les boutons du jeu lancent alors la page de base, le dessin aussi.
local function modificateur() if (IsShiftKeyDown() and 1 or 0) + (IsControlKeyDown() and 1 or 0) + (IsAltKeyDown() and 1 or 0) > 1 then return "" end return IsShiftKeyDown() and "SHIFT" or IsControlKeyDown() and "CTRL" or IsAltKeyDown() and "ALT" or "" end

local function lame(i)
  local l = CreateFrame("Frame", nil, vue)
  l.barre = B.Barre(l, { 1, 1, 1 })
  l.barre:SetAllPoints(l)
  l.barre:SetOrientation("VERTICAL")
  local t = l.barre:GetStatusBarTexture()
  t:SetAlpha(0)
  -- L'icône est coupée à la hauteur de la barre invisible : elle repousse avec la recharge sans que l'addon lise la durée.
  local coupe = CreateFrame("Frame", nil, l)
  coupe:SetClipsChildren(true)
  coupe:SetPoint("TOPLEFT", t, "TOPLEFT")
  coupe:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT")
  l.icone = coupe:CreateTexture(nil, "ARTWORK")
  local cote = math.max(PLEIN + 4, HAUT + 14)
  l.icone:SetSize(cote, cote)
  l.icone:SetPoint("CENTER", l, "CENTER")
  -- L'image suit la taille de la lame : presque entière au repos, sans bord rogné.
  l:HookScript("OnSizeChanged", function(_, w, h) local c = math.max(w or 0, h or 0) + 4 l.icone:SetSize(c, c) end)
  l.icone:SetTexCoord(.07, .93, .07, .93)
  l.lueur = coupe:CreateTexture(nil, "OVERLAY")
  l.lueur:SetAllPoints(l)
  l.lueur:SetColorTexture(1, 1, 1)
  l.lueur:SetBlendMode("ADD")
  l.lueur:SetAlpha(0)
  -- Coins arrondis, et l'emplacement en creux qui reste visible pendant la recharge.
  l.creux = B.Lamelle(l, .02, .03, .04, .72)
  B.Masque(l, false, l.icone, l.lueur)
  B.Filet(l)
  -- Effet lumineux à l'appui.
  l.jet = B.Lumiere(l, "cone", 90, 150, B.GLACE, 1, "BACKGROUND", -1) l.jet:SetPoint("BOTTOM", l, "BOTTOM", 10, 0) l.jet:SetAlpha(0)
  l.touche = B.Texte(vue, 14, "CENTER")
  -- Temps restant au milieu de la lame, écrit par le jeu.
  local t2 = CreateFrame("Frame", nil, l)
  t2:SetAllPoints()
  l.reste = B.Texte(t2, 17, "CENTER")
  l.reste:SetPoint("CENTER")
  l.lien = C_DurationUtil.CreateDurationTextBinding()
  l.lien:SetFormatter(B.FormatDuree()) -- une seule unité : « 1m », sans déborder sur la voisine
  l.lien:SetFontString(l.reste)
  l.lien:SetEnabled(true)
  -- Hors du cadre découpé : dans le même cadre, le jeu efface l'icône dès qu'un nombre est écrit.
  l.nombre = B.Texte(t2, 12, "RIGHT")
  l.nombre:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT", -1, 2)
  l.eclat, l.l, l.z = -9, LARGE, 0
  -- Zone de clic fixe : WoW interdit de bouger un vrai bouton en combat, seul le dessin bouge.
  local c = CreateFrame("Button", "BIGILUALame" .. i, tete, "SecureActionButtonTemplate")
  c:RegisterForClicks("AnyDown", "AnyUp")
  c:SetAttribute("type", "action")
  c:SetAttribute("useOnKeyDown", false) -- au relâchement, comme les barres du jeu : sinon un sort qu'on retire en glissant part d'abord
  c:SetAttribute("_childupdate-page", [[
    local n, b = (tonumber(message) - 1) * 12, self:GetAttribute("base")
    if b and b <= 12 then self:SetAttribute("action", n + b) end
    b = self:GetAttribute("base-shift") if b and b <= 12 then self:SetAttribute("shift-action*", n + b) end
    b = self:GetAttribute("base-ctrl") if b and b <= 12 then self:SetAttribute("ctrl-action*", n + b) end
    b = self:GetAttribute("base-alt") if b and b <= 12 then self:SetAttribute("alt-action*", n + b) end
    if self:GetAttribute("reserve") then
      local p = tonumber(message)
      if p > 1 and p < 7 or p > 10 then self:Show() else self:Hide() end
    end
  ]])
  c:SetScript("PostClick", function(_, _, down) if down then l.eclat = GetTime() end end)
  c:SetScript("OnEnter", function(s)
    if l.vide or not l.slot then return end
    GameTooltip:SetOwner(s, "ANCHOR_NONE")
    GameTooltip:SetPoint("BOTTOM", vue, "BOTTOM", 0, BAS + 110)
    GameTooltip:SetAction(reel(l.slot))
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Sort, objet ou macro déposé sur la lame ; retrait en glissant, avec la touche de déplacement du jeu si les barres sont verrouillées.
  c:RegisterForDrag("LeftButton")
  c:SetScript("OnReceiveDrag", function() if l.slot and not InCombatLockdown() then PlaceAction(reel(l.slot)) end end)
  c:SetScript("OnDragStart", function()
    if InCombatLockdown() or C_CVar.GetCVarBool("lockActionBars") and not IsModifiedClick("PICKUPACTION") then return end
    -- La touche de déplacement peut aussi changer de page : sans sort sur cette page, celui de la page de base est pris. Autre touche : rien, la lame est invisible.
    local s = l.slot and not l.vide and l.slot or IsModifiedClick("PICKUPACTION") and c:GetAttribute("base")
    if s and AB.HasAction(reel(s)) then PickupAction(reel(s)) end
  end)
  if B.VoletPose then B.VoletPose(c) end
  l.clic = c
  return l
end

local function rempli(slot)
  if AB.HasAction(slot) then return true end
  if slot <= 12 and AB.HasAction(reel(slot)) then return true end -- véhicule ou créature contrôlée : leurs sorts ont leur propre page
  if slot <= 12 then for p = 7, 10 do if AB.HasAction((p - 1) * 12 + slot) then return true end end end
end
-- Les lames viennent des raccourcis du joueur : une par touche seule, puis une page par Maj, Ctrl, Alt.
local function construit() vue.replie = nil
  if InCombatLockdown() then B.aRefaire = true return end
  ClearOverrideBindings(tete)
  pages = { [""] = {}, SHIFT = {}, CTRL = {}, ALT = {} }
  local base, reste = {}, {}
  for _, b in ipairs(BARRES) do
    for i = 1, 12 do
      local slot = b[2] + i - 1
      for _, k in ipairs({ GetBindingKey(b[1] .. i) }) do
        local mod, nue = k:match("^(%u+)%-(.+)$")
        if not pages[mod or ""] or (nue and nue:find("%u+%-.")) then mod = "autre" elseif not mod then nue = k end
        local e = { slot = slot, nue = nue, nom = COURT[nue] or nue }
        if not mod then
          if not base[nue] then local p = pages[""] p[#p + 1] = e base[nue] = #p end
        elseif mod ~= "autre" then reste[#reste + 1] = { mod, e } end
        bouton(slot)
        SetOverrideBindingClick(tete, false, k, "BIGILUAEmplacement" .. slot, "LeftButton")
      end
    end
  end
  nb = #pages[""]
  local fin = { SHIFT = nb, CTRL = nb, ALT = nb }
  for _, r in ipairs(reste) do
    local i = base[r[2].nue]
    if not i then fin[r[1]] = fin[r[1]] + 1 i = fin[r[1]] end
    pages[r[1]][i] = r[2]
  end
  nb = math.max(nb, fin.SHIFT, fin.CTRL, fin.ALT)
  -- Une place vide sur toutes les pages disparaît : pas de trou dans la rangée.
  -- Pendant un déplacement, les places vides s'ajoutent, sans jamais prendre celle d'un sort.
  local n, pleins, libres, vides = 0, {}, 24, {}
  for i = 1, nb do
    for _, p in pairs(pages) do if p[i] and rempli(p[i].slot) then pleins[i] = true end end
    if pleins[i] then libres = libres - 1 end
  end
  for i = 1, nb do
    local plein = pleins[i]
    if not plein and grille and libres > 0 then plein, libres = true, libres - 1 end
    if plein and n < 24 then
      n = n + 1
      if n ~= i then for _, p in pairs(pages) do p[n], p[i] = p[i], nil end end
    else
      local e = pages[""][i]
      if e and e.slot <= 12 then vides[#vides + 1] = e end
      for _, p in pairs(pages) do p[i] = nil end
    end
  end
  for i = n + 1, #lames do
    lames[i]:SetAlpha(0) lames[i].touche:SetAlpha(0) lames[i].slot, lames[i].p_a, lames[i].p_ta = nil, nil, nil
    lames[i].clic:Hide()
  end
  nb, socle, reserve = n, n, {}
  extra = math.min(#vides, 24 - n)
  for i = 1, extra do reserve[n + i] = vides[i] end
  coeur = 0
  for i = 1, nb do if pages[""][i] then coeur = i end end
  if coeur == 0 then coeur = nb end
  local large = coeur * (LARGE + ECART)
  B.demiLames = large / 2
  if B.CalePostures then B.CalePostures() end
  if B.CaleCompteur then B.CaleCompteur() end
  for i = 1, nb + extra do
    lames[i] = lames[i] or lame(i)
    local c = lames[i].clic
    c:SetAttribute("reserve", i > nb or nil)
    c:SetShown(i <= nb)
    c:ClearAllPoints()
    c:SetSize(LARGE + ECART, HAUT + 41) -- jusqu'au sommet de l'icône agrandie
    c:SetPoint("BOTTOM", tete, "BOTTOM", (i - .5) * (LARGE + ECART) - large / 2, BAS - 22)
    local e = pages[""][i] or reserve[i]
    c:SetAttribute("base", e and e.slot or nil)
    c:SetAttribute("type", e and "action" or nil)
    c:SetAttribute("action", e and reel(e.slot) or nil)
    if e then B.VoletLame(e.slot, c) end
    for _, m in ipairs(MODS) do
      local p, x = pages[m][i], m:lower()
      -- L'étoile vaut pour tous les boutons de la souris : le clic droit lance le sort affiché, comme le gauche.
      c:SetAttribute(x .. "-type*", p and "action" or next(pages[m]) and "" or nil)
      c:SetAttribute("base-" .. x, p and p.slot or nil)
      c:SetAttribute(x .. "-action*", p and reel(p.slot) or nil)
      if p then B.VoletLame(p.slot, c) end
    end
  end
  B.pages = pages
  B.Note("lames", nb .. " lames, " .. #reste .. " raccourcis avec modificateur")
  changePage(modificateur())
  if B.RoueRemplit then B.RoueRemplit() end
end

local function vieDe(u, barre)
  barre:SetMinMaxValues(0, UnitHealthMax(u))
  barre:SetValue(UnitHealth(u), Enum.StatusBarInterpolation.ExponentialEaseOut)
end
local function vie()
  vieDe("player", ligne.vie)
  ligne.mana:SetMinMaxValues(0, UnitPowerMax("player"))
  ligne.mana:SetValue(UnitPower("player"), Enum.StatusBarInterpolation.ExponentialEaseOut)
end
local function dessine(_, dt)
  -- Au complet derrière la croix de la manette : rien à dessiner.
  if B.manette and vue:GetAlpha() < .01 then return end
  local mx, my = B.Souris(vue)
  mx = mx - vue:GetWidth() / 2
  local combat = InCombatLockdown()
  -- Après un Alt+Tab, le jeu oublie de dire que la touche est relâchée : on regarde nous-mêmes.
  local m = modificateur()
  if m ~= page and (m == "" or pages[m] and next(pages[m])) then changePage(m) end
  local genre = GetCursorInfo() or ""
  local tenu = TENU[genre] or false
  -- Sort pris dans le grimoire : les lames passent devant la fenêtre. Un objet, lui, vise d'abord les sacs.
  local plan = tenu and genre ~= "item" and "TOOLTIP" or "MEDIUM"
  if combat then plan = "MEDIUM" end -- dessin et zones de clic restent au même plan
  if vue.plan ~= plan then vue.plan = plan vue:SetFrameStrata(plan) end
  if sec.plan ~= plan and not combat then sec.plan = plan sec:SetFrameStrata(plan) end
  local demi = coeur * (LARGE + ECART) / 2
  local pres = mx > -demi - 50 and mx < (page == "" and coeur or nb) * (LARGE + ECART) - demi + 50 and my < BAS + 90
  -- Cible attaquable, combat tout juste fini ou touche pressée : les lames restent là, elles servent encore.
  if combat then ligne.fin = GetTime() end
  local utile = combat or B.voletVu or B.db.lameCible and UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
  if not utile and B.db.lameAttente > 0 then
    local d = ligne.fin or -99
    for i = 1, nb do d = math.max(d, lames[i].eclat) end
    utile = GetTime() - d < B.db.lameAttente
  end
  local veut = B.Vise("lames", (utile or pres or tenu or page ~= "") and 1 or 0, pres or tenu or page ~= "")
  local op = B.Opacite("lames")
  ouvert = B.Vers(ouvert, veut, dt, veut > ouvert and 11 or 4)
  if ouvert < .004 then ouvert = 0 end
  -- Trace : si les lames restent ouvertes au repos, le journal dit pourquoi.
  if veut == 1 and not utile then
    ligne.depuis = (ligne.depuis or 0) + dt
    if ligne.depuis > 10 then B.Note("lames ouvertes au repos", "souris " .. tostring(pres) .. ", objet tenu " .. tostring(tenu) .. ", page « " .. page .. " », présence " .. (B.db.modes.lames or "auto")) end
  else ligne.depuis = 0 end
  -- Lames repliées, rien ne bouge : le dernier dessin reste juste, inutile de le refaire à chaque image.
  if ouvert == 0 and veut == 0 and vue.replie == nb then return end
  vue.replie = ouvert == 0 and nb or nil
  local t, total = GetTime(), -ECART
  for i = 1, nb do
    local l = lames[i]
    local z = pres and math.max(0, 1 - math.abs(mx - ((i - .5) * (LARGE + ECART) - demi)) / 64) or 0
    l.z = B.Vers(l.z, z, dt, 18)
    -- Appui : éclairage seul, sans changement de largeur. Des appuis rapprochés prolongent l'éclairage au lieu de le relancer.
    l.e = B.Vers(l.e or 0, t - l.eclat < TENUE and 1 or 0, dt, t - l.eclat < TENUE and 30 or 8)
    if l.e < .004 then l.e = 0 end
    l.l = LARGE + (PLEIN - LARGE) * l.z
    if i <= coeur then total = total + l.l + ECART end
  end
  -- Les boutons cliquables ne bougent pas : le point visé reste donc au-dessus du même sort, et l'agrandissement s'étend de part et d'autre.
  local pas = LARGE + ECART
  local h = math.max(1, math.min(nb, math.floor((mx + demi) / pas) + 1))
  local part = math.max(0, math.min(1, (mx + demi) / pas - h + 1))
  local x = (h - 1 + part) * pas - demi + ECART / 2
  if lames[h] then x = x - part * (lames[h].l + ECART) end
  for i = 1, h - 1 do x = x - lames[i].l - ECART end
  local dec = (x + total / 2) * ouvert
  for i = 1, nb do
    local l = lames[i]
    -- L'ouverture part du centre et gagne les bords.
    local o = math.max(0, math.min(1, ouvert * 1.9 - math.abs(i - (nb + 1) / 2) / math.max(1, nb / 2) * .9))
    -- Seules les valeurs qui changent partent vers le jeu : douze mille appels par seconde en combat sinon.
    local h_ = math.max(.1, (HAUT + math.max(14 * l.z, 5 * l.e)) * o)
    if l.p_l ~= l.l or l.p_h ~= h_ then l.p_l, l.p_h = l.l, h_ l:SetSize(l.l, h_) end
    if l.p_x ~= x then l.p_x = x l:ClearAllPoints() l:SetPoint("BOTTOMLEFT", vue, "BOTTOM", x, BAS + 5) end
    local rien = not l.slot or l.vide and not grille
    local v = rien and 0 or o * op if v ~= l.p_a then l.p_a = v l:SetAlpha(v) end
    v = 5 + math.floor(10 * math.max(l.z, l.e)) if v ~= l.p_n then l.p_n = v l:SetFrameLevel(v) end
    v = math.max(B.db.lameEclat and l.e * .38 or 0, l.proc and .24 + .14 * math.sin(t * 5) or 0) if v ~= l.p_lu then l.p_lu = v l.lueur:SetAlpha(v) end
    v = math.max(B.db.lameEclat and l.e or 0, l.proc and .8 or 0) * .7 if v ~= l.p_j then l.p_j = v l.jet:SetAlpha(v) l.jet:SetSize(80, 150) end
    v = x + l.l / 2 if v ~= l.p_t then l.p_t = v l.touche:ClearAllPoints() l.touche:SetPoint("TOP", vue, "BOTTOM", v, BAS - 11) end
    v = (rien or not B.db.lameTouches) and 0 or o * .9 * op if v ~= l.p_ta then l.p_ta = v l.touche:SetAlpha(v) end
    x = x + l.l + ECART
  end
  local w = 190 + (math.max(total, 300) - 190) * ouvert
  for _, b in ipairs({ ligne.vie, ligne.mana }) do b:SetWidth(w) end
  ligne.vie:ClearAllPoints() ligne.vie:SetPoint("BOTTOMLEFT", vue, "BOTTOM", dec - w / 2, BAS)
  ligne.mana:ClearAllPoints() ligne.mana:SetPoint("BOTTOMLEFT", vue, "BOTTOM", dec - w / 2, BAS - 6)
  B.ouvert = ouvert
  -- Barres masquées au repos.
  local barres = B.db.lameVie and ouvert * op or 0
  ligne.vie:SetAlpha(barres)
  ligne.mana:SetAlpha(barres)
  ligne.dock:SetSize(math.max(total, 200) + 24, 34 + HAUT * ouvert + 14)
  ligne.dock:SetPoint("BOTTOM", vue, "BOTTOM", dec, BAS - 34)
  ligne.dock:SetAlpha(ouvert * B.db.lameFond * 2 * op)
end

B.modules[#B.modules + 1] = { "lames", function()
  LARGE, PLEIN, ECART, HAUT = B.db.lameLarge, math.max(B.db.lamePleine, B.db.lameLarge), B.db.lameEcart, B.db.lameHaut
  vue = B.Racine("BIGILUAVue", "tailleLames", "lames", true)
  sec = B.Racine("BIGILUASecurise", "tailleLames", "lames")
  B.Poignee("lames", "Les lames", vue, "BOTTOM", 0, BAS - 24, 600, 90)
  tete = CreateFrame("Frame", "BIGILUATete", sec, "SecureHandlerStateTemplate")
  tete:SetAllPoints(sec)
  tete:SetAttribute("_onstate-page", [[ control:ChildUpdate("page", newstate) self:CallMethod("Posture", newstate) ]])
  tete.Posture = B.Garde("posture", function(_, p)
    local avant = bonus
    bonus = tonumber(p) or 1
    -- Entrée ou sortie d'un véhicule : ses sorts peuvent occuper des touches vides d'habitude. En combat, à la fin du combat.
    local function autre(n) return n > 1 and n < 7 or n > 10 end
    if avant ~= bonus and (autre(avant) or autre(bonus)) then
      construit()
      -- Combat : les vrais boutons sont déjà prêts, il ne manque que leur dessin.
      if InCombatLockdown() then
        for i = socle + 1, nb do lames[i]:SetAlpha(0) lames[i].touche:SetAlpha(0) lames[i].slot, lames[i].p_a, lames[i].p_ta = nil, nil, nil end
        nb = socle + (autre(bonus) and extra or 0)
        changePage(page)
      end
    end
    tout()
  end)

  for _, n in ipairs({ "MainActionBar", "MainMenuBar", "StatusTrackingBarManager" }) do B.Cacher(_G[n], true) end
  for _, n in ipairs({ "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7" }) do B.Cacher(_G[n]) end

  B.Effacer(OverrideActionBar) -- véhicule : ses sorts sont sur les lames. Transparente et non cachée, le jeu attend la fin de son animation.
  if OverrideActionBar then for _, z in ipairs({ OverrideActionBar.leaveFrame, OverrideActionBar.pitchFrame }) do for _, e in ipairs({ z:GetChildren() }) do if e.EnableMouse then e:EnableMouse(false) end end end end

  -- Fond des barres.
  ligne.dock = CreateFrame("Frame", nil, vue)
  ligne.dock:SetPoint("BOTTOM", vue, "BOTTOM", 0, BAS - 34)
  ligne.dock:SetFrameLevel(1)
  B.Ombre(ligne.dock, .4)
  B.Lamelle(ligne.dock, B.FOND[1], B.FOND[2], B.FOND[3], .5)
  ligne.vie = B.BarreRonde(vue, B.Teinte("vie", B.VIE), 3, 30) ligne.vie:SetHeight(4)
  ligne.mana = B.BarreRonde(vue, B.Teinte("mana", B.GLACE), 3) ligne.mana:SetHeight(4)

  construit()
  -- Aux commandes d'un véhicule ou d'une créature contrôlée, les lames montrent ses sorts.
  local function etat(cond, f) local n = f and f() return B.Connu(n) and n > 0 and cond .. n .. ";" or "" end
  local autres = C_ActionBar and etat("[vehicleui][possessbar]", C_ActionBar.GetVehicleBarIndex) .. etat("[overridebar]", C_ActionBar.GetOverrideBarIndex) .. etat("[shapeshift]", C_ActionBar.GetTempShapeshiftBarIndex) or ""
  RegisterStateDriver(tete, "page", autres .. "[bonusbar:5]11;[bonusbar:1]7;[bonusbar:2]8;[bonusbar:3]9;[bonusbar:4]10;1")

  local e = CreateFrame("Frame")
  for _, n in ipairs({ "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "MODIFIER_STATE_CHANGED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN",
    "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "PLAYER_ENTERING_WORLD", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }) do e:RegisterEvent(n) end
  for _, n in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER" }) do e:RegisterUnitEvent(n, "player") end
  -- Nos propres redirections déclenchent aussi UPDATE_BINDINGS : une seule reconstruction à la fois.
  local encore = false
  local refais
  local function touches() local s = { bonus } for _, b in ipairs(B.BARRES) do for i = 1, 12 do s[#s + 1] = table.concat({ GetBindingKey(b[1] .. i) }, ",") end end return table.concat(s, ";") end
  -- Touche changée pendant la reconstruction : une seconde suit. Nos redirections ne changent pas cette liste.
  local posees -- touches à la dernière reconstruction
  local function libere() local lues = touches() posees = lues C_Timer.After(.2, function() B.enCours = false if encore or lues ~= touches() then encore = false refais() end end) end
  function refais()
    if B.enCours then return end
    B.enCours, B.aRefaire = true, false
    C_Timer.After(.3, B.Garde("raccourcis", function() if InCombatLockdown() then B.aRefaire, B.enCours = true, false return end construit() libere() end))
  end
  e:SetScript("OnEvent", B.Garde("lames", function(_, n)
    if n == "ACTIONBAR_SHOWGRID" or n == "ACTIONBAR_HIDEGRID" then
      grille = n == "ACTIONBAR_SHOWGRID"
      if InCombatLockdown() then B.aRefaire = true else B.enCours = true construit() libere() end
      return
    end
    if n == "PLAYER_REGEN_ENABLED" and not GetCursorInfo() then grille = false end
    -- Une redirection posée ou levée (roue, survol d'un objet) envoie le même évènement sans changer aucune touche.
    if n == "UPDATE_BINDINGS" and not B.enCours and not B.aRefaire and posees == touches() then return end
    if n == "UPDATE_BINDINGS" or (n == "PLAYER_REGEN_ENABLED" and B.aRefaire) then
      refais()
      if n == "PLAYER_REGEN_ENABLED" then tout() vie() end
    elseif n == "MODIFIER_STATE_CHANGED" then
      local m = modificateur()
      if m ~= page then changePage(m) if InCombatLockdown() then B.Note("page en combat", m) end end
    elseif n:find("^UNIT_") then vie()
    else
      if n == "SPELL_UPDATE_COOLDOWN" then releve() end
      tout()
      vie()
      if n == "ACTIONBAR_SLOT_CHANGED" then if InCombatLockdown() then B.aRefaire = true elseif B.enCours then encore = true else refais() end end
      if n == "PLAYER_REGEN_DISABLED" and not InCombatLockdown() then sec.plan = "MEDIUM" sec:SetFrameStrata("MEDIUM") end -- dernier instant permis : les zones de clic ne restent pas devant les fenêtres
      if n == "PLAYER_REGEN_DISABLED" then B.Note("verrou au début du combat", InCombatLockdown() and "déjà posé" or "pas encore posé") B.Note("vie en combat", issecretvalue(UnitHealth("player")) and "secrète, affichée quand même" or "lisible") end
    end
  end))
  -- La fin d'une recharge n'envoie pas toujours d'événement.
  -- Une touche au repos se vérifie une fois par seconde ; une touche déjà en recharge, cinq fois.
  local tour = 0
  C_Timer.NewTicker(.2, B.Garde("recharges", function()
    tour = (tour + 1) % 5
    for i = 1, nb do
      local l = lames[i]
      if l.attendImage and l.slot and not l.vide then charge(l) teinte(l) end
      -- Trop loin de la cible : la touche passe au rouge.
      local p = nil
      if l.slot and not l.vide then p = AB.IsActionInRange(reel(l.slot), "target") end
      local loin = B.db.lamePortee and B.Connu(p) and p == false
      if loin ~= l.loin then
        l.loin = loin
        if loin then l.touche:SetTextColor(1, .42, .36) elseif page == "" then l.touche:SetTextColor(1, 1, 1) else l.touche:SetTextColor(1, .88, .54) end
      end
      if not l.froid and l.slot and not l.vide and (tour == 0 or depuis[reel(l.slot)]) and enRecharge(reel(l.slot)) then charge(l) teinte(l)
      elseif l.froid and not l.vide then
        if not enRecharge(reel(l.slot)) then charge(l) teinte(l) if GetTime() - (l.debut or 0) > 2 then l.eclat = GetTime() - .1 end end
      end
    end
  end))
  vie()
  vue:SetScript("OnUpdate", B.Garde("dessin des lames", dessine))
end }
