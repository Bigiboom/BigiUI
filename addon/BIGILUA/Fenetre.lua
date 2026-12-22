local _, B = ...
local AB = C_ActionBar
local L, H = 860, 700
local f, voile, pages, onglets, cellules, rafraichir = nil, nil, {}, {}, {}, {}
local NOMS = { "Barre principale", "Barre 2", "Barre 3", "Barre 4", "Barre 5", "Barre 6", "Barre 7", "Barre 8" }

local function texte(p, taille, x, y, s, gris)
  local t = B.Texte(p, taille, "LEFT")
  t:SetPoint("TOPLEFT", x, y)
  t:SetText(s)
  if gris then t:SetTextColor(.78, .85, .89) end
  return t
end
local bouton = B.Bouton
local function nomTouche(k) return k and k ~= "" and GetBindingText(k) or "Aucune" end
local function court(k) return k and (k:gsub("SHIFT%-", "M-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-"):gsub("MOUSEWHEELUP", "Mol+"):gsub("MOUSEWHEELDOWN", "Mol-"):gsub("BUTTON", "S"):gsub("SPACE", "Esp")) or "" end

-- Capture d'une touche : tout l'écran écoute, clavier, boutons de souris et molette.
local function capture(titre, commande, valider)
  if InCombatLockdown() then voile.combat() return end
  voile.titre:SetText(titre)
  voile.info:SetText("Appuyez sur la touche voulue, avec Maj, Ctrl ou Alt si besoin.\nÉchap ou clic : annuler.")
  voile.attend, voile.commande, voile.valider = nil, commande, valider
  voile:Show()
end
local function recu(k)
  if k == "ESCAPE" then voile:Hide() return end
  if k == "UNKNOWN" or k:find("^[LR]SHIFT") or k:find("^[LR]CTRL") or k:find("^[LR]ALT") or k:find("^[LR]META") then return end
  k = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. k
  if voile.commande ~= "ROUE" and k == B.db.roue then voile.info:SetText(nomTouche(k) .. " ouvre déjà la roue. Choisissez une autre touche.") return end
  local prise = GetBindingAction(k)
  if prise and prise ~= "" and prise ~= voile.commande and voile.attend ~= k then
    voile.attend = k
    voile.info:SetText(nomTouche(k) .. " sert déjà à : " .. (_G["BINDING_NAME_" .. prise] or prise) .. ".\nAppuie encore dessus pour la remplacer. Échap : annuler.")
    return
  end
  voile:Hide()
  voile.valider(k)
  B.FenetreMaj()
end

local function lier(commande, k)
  if InCombatLockdown() then return end
  local ancienne = GetBindingKey(commande)
  if ancienne then SetBinding(ancienne) end
  if k then SetBinding(k, commande) end
  SaveBindings(GetCurrentBindingSet())
end

local function coche(p, x, y, titre, detail, lire, ecrire)
  local b = CreateFrame("Button", nil, p)
  b:SetSize(330, 40)
  b:SetPoint("TOPLEFT", x, y)
  local rail = CreateFrame("Frame", nil, b)
  rail:SetSize(38, 22)
  rail:SetPoint("LEFT")
  local fond = B.Image(rail, "coin14") B.Arrondi(fond, 14) fond:SetAllPoints()
  local pion = B.Image(rail, "rond", 16, "OVERLAY")
  local function glisse(_, v)
    pion:SetPoint("CENTER", rail, "LEFT", 11 + 16 * v, 0)
    fond:SetVertexColor(1 - .6 * v, 1 - .2 * v, 1, .16 + .74 * v)
  end
  texte(b, 17, 52, -2, titre)
  texte(b, 14, 52, -23, detail, true)
  glisse(nil, 0)
  local function maj()
    local v = lire()
    B.Anime(rail, "m_v", v and 1 or 0, 18, glisse)
  end
  b:SetScript("OnClick", function() ecrire(not lire()) maj() end)
  rafraichir[#rafraichir + 1] = maj
end
local function curseur(p, x, y, titre, cle, mini, maxi)
  texte(p, 17, x, y, titre)
  local v = B.Texte(p, 15, "RIGHT")
  v:SetPoint("TOPRIGHT", p, "TOPLEFT", x + 270, y)
  local s = CreateFrame("Slider", nil, p)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(270, 22)
  s:SetPoint("TOPLEFT", x, y - 22)
  local rail = s:CreateTexture(nil, "BACKGROUND")
  rail:SetColorTexture(1, 1, 1, .2)
  rail:SetPoint("LEFT") rail:SetPoint("RIGHT") rail:SetHeight(3)
  s:SetThumbTexture(B.IMG .. "rond")
  s:GetThumbTexture():SetSize(16, 16)
  s:GetThumbTexture():SetVertexColor(.557, .863, .91)
  s:SetMinMaxValues(mini, maxi)
  s:SetValueStep(.05)
  s:SetObeyStepOnDrag(true)
  s:SetScript("OnValueChanged", function(_, n)
    n = math.floor(n * 20 + .5) / 20
    v:SetText(math.floor(n * 100 + .5) .. " %")
    if B.db[cle] ~= n then B.db[cle] = n B.Echelles() end
  end)
  rafraichir[#rafraichir + 1] = function() s:SetValue(B.db[cle]) v:SetText(math.floor(B.db[cle] * 100 + .5) .. " %") end
end

local function decouvrir(p)
  local y = -4
  for _, l in ipairs({
    { "Écran vide au repos", "Hors combat tout s'efface. La souris, un combat ou une blessure font revenir ce qu'il faut." },
    { "Sorts", "Les lames sortent en bas de l'écran. Elles suivent vos touches actuelles." },
    { "Quêtes", "Une barre en haut. Espace accepte, 1 à 9 choisissent. La souris sur le visage montre le récit complet." },
    { "Maj, Ctrl, Alt", "Maintenez l'une de ces touches : les lames montrent ce qu'elle lance." },
    { "La roue", "Maintenez sa touche, visez une icône et relâchez pour lancer l'action. Relâchez au centre pour annuler." },
    { "Menu et fenêtres", "En bas à droite. Personnage, grimoire, talents et quêtes forment un seul écran, avec les onglets en haut." },
    { "Dégâts", "Au-dessus du menu, pendant et après le combat. Passez la souris à cet endroit pour les revoir." },
    { "Joueur et cible", "De chaque côté du personnage. Clic droit : le menu, ou retirer une de vos améliorations." },
  }) do
    texte(p, 18, 0, y, l[1])
    local t = texte(p, 16, 190, y - 1, l[2], true)
    t:SetWidth(430)
    t:SetSpacing(3)
    y = y - 62
  end
  bouton(p, 210, 36, "Choisir mes touches", function() B.Fenetre(2) end, true):SetPoint("BOTTOMLEFT")
  bouton(p, 230, 36, "Déplacer les éléments", function() B.Deplacer() end):SetPoint("BOTTOMLEFT", 222, 0)
end

local function touches(p)
  texte(p, 14, 0, -2, "Clic : choisir une touche (M Maj, C Ctrl, A Alt). Clic droit : l'enlever. Les sorts se glissent.", true)
  for b, d in ipairs(B.BARRES) do
    local y = -34 - (b - 1) * 63
    texte(p, 14, 0, y - 14, NOMS[b], true)
    for i = 1, 12 do
      local slot, commande = d[2] + i - 1, d[1] .. i
      local c = CreateFrame("Button", nil, p)
      c:SetSize(38, 38)
      c:SetPoint("TOPLEFT", 118 + (i - 1) * 43, y)
      B.Carte(c, 6, 1, 1, 1, .07)
      c.i = c:CreateTexture(nil, "ARTWORK")
      c.i:SetAllPoints()
      c.i:SetTexCoord(.07, .93, .07, .93)
      B.Masque(c, true, c.i)
      c.k = B.Texte(c, 12, "CENTER")
      c.k:SetPoint("TOP", c, "BOTTOM", 0, -1)
      local h = c:CreateTexture(nil, "HIGHLIGHT")
      h:SetAllPoints()
      B.Arrondi(h, 6):SetVertexColor(.557, .863, .91, .3)
      c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      c:RegisterForDrag("LeftButton")
      local function pose() if not InCombatLockdown() then PlaceAction(slot) B.FenetreMaj() end end
      c:SetScript("OnClick", function(_, souris)
        if InCombatLockdown() then voile.combat() return end
        if GetCursorInfo() then pose()
        elseif souris == "RightButton" then lier(commande) B.FenetreMaj()
        else capture(NOMS[b] .. ", case " .. i, commande, function(k) lier(commande, k) end) end
      end)
      c:SetScript("OnDragStart", function() if not InCombatLockdown() then PickupAction(slot) B.FenetreMaj() end end)
      c:SetScript("OnReceiveDrag", pose)
      c:SetScript("OnEnter", function(s) if AB.HasAction(slot) then GameTooltip:SetOwner(s, "ANCHOR_RIGHT") GameTooltip:SetAction(slot) end end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.slot, c.commande = slot, commande
      cellules[#cellules + 1] = c
    end
  end
  rafraichir[#rafraichir + 1] = function()
    for _, c in ipairs(cellules) do
      c.i:SetTexture(AB.HasAction(c.slot) and AB.GetActionTexture(c.slot) or nil)
      c.k:SetText(court((GetBindingKey(c.commande))))
    end
  end
end

local function reglages(p)
  local function option(cle, suite) return function() return B.db[cle] end, function(v) B.db[cle] = v if suite then suite() end end end
  for i, o in ipairs({
    { "Mon cadre toujours visible", "Sinon : combat, cible, blessure ou souris.", option("cadreFixe") },
    { "Groupe toujours visible", "Sinon : combat, blessé ou souris.", option("groupeFixe") },
    { "Portraits animés", "Sinon une image fixe.", option("visages") },
    { "Alertes de proc", "Au prochain rechargement.", option("procs") },
    { "Lames toujours sorties", "Sinon, elles se masquent au repos.", option("lamesFixes") },
    { "Menu toujours déplié", "Sinon seuls les sacs restent affichés.", option("menu") },
    { "Dégâts pendant le combat", "Sinon ils s'affichent seulement à la fin.", option("degatsCombat") },
    { "Fenêtres BIGILUA", "Sacs, marchand… Au rechargement.", option("fenetres") },
    { "Animations", "Lumières, icônes qui volent, profondeur.", option("anims") },
    { "Grands titres", "Lieu, niveau, quête. Au rechargement.", option("moments") },
    { "Barre de quête", "Au prochain rechargement.", option("quetes") },
    { "Barres de nom des ennemis", "Au prochain rechargement.", option("plaques") },
    { "Discussion épurée", "Au prochain rechargement.", option("discussion") },
    { "Messages privés en fenêtre", "Comme WIM. Au rechargement.", option("messagerie") },
    { "Messages ouverts en combat", "Sinon une pastille attend au bord.", option("messagesCombat") },
    { "Caméra éloignée au maximum", "Deux fois plus loin que le curseur du jeu.", option("camera", B.Camera) },
    { "Fenêtres du jeu habillées", "Au prochain rechargement.", option("habillage") },
  }) do coche(p, 0, -2 - (i - 1) * 35, o[1], o[2], o[3], o[4]) end
  local x = 370
  texte(p, 17, x, -8, "Touche de la roue")
  local b = bouton(p, 110, 34, "", function() capture("Touche de la roue", "ROUE", function(k) B.db.roue = k B.RoueTouche() end) end)
  b:SetPoint("TOPLEFT", x + 160, 0)
  rafraichir[#rafraichir + 1] = function() b.t:SetText(nomTouche(B.db.roue)) end
  for i, o in ipairs({ { "Taille des lames", "tailleLames" }, { "Taille des cadres", "tailleCadres" }, { "Taille du groupe", "tailleGroupe" }, { "Taille de la roue", "tailleRoue" }, { "Taille de la barre de quête", "tailleQuetes" }, { "Taille des fenêtres", "tailleFenetres" }, { "Taille des messages", "tailleMessages" } }) do
    curseur(p, x, -52 - (i - 1) * 47, o[1], o[2], .7, 1.5)
  end
  bouton(p, 270, 38, "Déplacer les éléments", function() B.Deplacer() end, true):SetPoint("TOPLEFT", x, -392)
  bouton(p, 270, 34, "Recharger l'interface", function() if not InCombatLockdown() then C_UI.Reload() end end):SetPoint("TOPLEFT", x, -440)
end

local function rapport(p)
  texte(p, 16, 0, -2, "Événements relevés par BIGILUA depuis la connexion. Les erreurs sont en rouge.", true)
  local t = texte(p, 14, 0, -36, "")
  t:SetWidth(620)
  t:SetSpacing(4)
  rafraichir[#rafraichir + 1] = function()
    local l = {}
    for i = math.max(1, #B.db.journal - 19), #B.db.journal do
      local x = B.db.journal[i]
      l[#l + 1] = (x:find("ERREUR") or x:find("BLOQUÉ")) and "|cffff7366" .. x .. "|r" or x
    end
    t:SetText(table.concat(l, "\n"))
  end
  bouton(p, 300, 34, "Enregistrer pour Claude et recharger", function() if not InCombatLockdown() then C_UI.Reload() end end):SetPoint("BOTTOMLEFT")
end

local function construit()
  local r = B.Racine("BIGILUARacineFenetre")
  f = CreateFrame("Frame", "BIGILUAFenetre", r)
  f:SetSize(L, H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  B.Ombre(f)
  B.Carte(f, 14, B.FOND[1], B.FOND[2], B.FOND[3], .98)
  local jour = B.Lumiere(f, "lueur", 900, 600, B.GLACE, .14, "BORDER") jour:SetPoint("CENTER", f, "TOPLEFT", 160, -60)
  B.Bord(f, 14, 1, 1, 1, .09)
  f:SetScript("OnShow", function() f.o = 0 B.Anime(f, "o", 1, 16, function(_, v) f:SetAlpha(v) end) end)
  B.fenetre = f
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAFenetre" -- Échap ferme la fenêtre
  local nom = B.Texte(f, 34, "LEFT", "Light") nom:SetPoint("TOPLEFT", 28, -20) nom:SetText("BIGILUA")
  local x = CreateFrame("Button", nil, f)
  x:SetSize(30, 30)
  x:SetPoint("TOPRIGHT", -14, -14)
  B.Image(x, "x", 22):SetPoint("CENTER")
  x:SetScript("OnClick", function() f:Hide() end)
  for i, o in ipairs({ { "Découvrir", decouvrir }, { "Mes touches", touches }, { "Réglages", reglages }, { "Rapport", rapport } }) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(146, 36)
    b:SetPoint("TOPLEFT", 18, -76 - (i - 1) * 42)
    b.fond = B.Carte(b, 8, .557, .863, .91, 1)
    B.Survol(b, 8, .1)
    b.t = B.Texte(b, 18, "LEFT")
    b.t:SetPoint("LEFT", 14, 0)
    b.t:SetText(o[1])
    b:SetScript("OnClick", function() B.Fenetre(i) end)
    onglets[i] = b
    local p = CreateFrame("Frame", nil, f)
    p:SetPoint("TOPLEFT", 190, -70)
    p:SetPoint("BOTTOMRIGHT", -30, 28)
    pages[i] = p
    B.Garde("page " .. o[1], o[2])(p)
  end

  voile = CreateFrame("Frame", nil, r)
  voile:SetAllPoints(UIParent)
  voile:SetFrameStrata("FULLSCREEN_DIALOG")
  B.Aplat(voile, .01, .02, .04, .88)
  voile.titre = B.Texte(voile, 30, "CENTER") voile.titre:SetPoint("CENTER", 0, 40)
  voile.info = B.Texte(voile, 18, "CENTER") voile.info:SetPoint("CENTER", 0, -20) voile.info:SetSpacing(6)
  voile:Hide()
  voile:EnableKeyboard(true)
  voile:EnableMouse(true)
  voile:EnableMouseWheel(true)
  voile:SetScript("OnKeyDown", function(_, k) recu(k) end)
  voile:SetScript("OnMouseWheel", function(_, d) recu(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  voile:SetScript("OnMouseDown", function(_, s)
    if s == "LeftButton" or s == "RightButton" then voile:Hide() else recu(s == "MiddleButton" and "BUTTON3" or s:upper()) end
  end)
  voile.combat = function() UIErrorsFrame:AddMessage("BIGILUA : les touches se changent hors combat.", 1, .5, .4) end
  voile:RegisterEvent("PLAYER_REGEN_DISABLED")
  voile:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
  voile:SetScript("OnEvent", function(_, e) if e == "PLAYER_REGEN_DISABLED" then voile:Hide() elseif f:IsShown() then B.FenetreMaj() end end)
  f:Hide()
end
function B.FenetreMaj() for _, m in ipairs(rafraichir) do m() end end

-- Sans numéro : ouvre ou ferme. Avec : ouvre cette page.
function B.Fenetre(n)
  if not f then construit() end
  if not n and f:IsShown() then f:Hide() return end
  n = n or B.pageFenetre or 1
  B.pageFenetre = n
  for i, p in ipairs(pages) do
    p:SetShown(i == n)
    onglets[i].fond:SetAlpha(i == n and .16 or 0)
    if i == n then onglets[i].t:SetTextColor(.557, .863, .91) else onglets[i].t:SetTextColor(.6, .66, .7) end
  end
  f:Show()
  B.FenetreMaj()
end

-- Recul maximal de la caméra. Le curseur du jeu s'arrête à 2, le moteur accepte 4 ; le jeu peut baisser la valeur à la déconnexion, elle est donc reposée à chaque connexion.
function B.Camera()
  local cle = "cameraDistanceMaxZoomFactor"
  C_CVar.SetCVar(cle, B.db.camera and "4" or C_CVar.GetCVarDefault(cle) or "1.9")
  B.Note("caméra", "recul maximal " .. tostring(C_CVar.GetCVar(cle)))
end
B.modules[#B.modules + 1] = { "caméra", function() if B.db.camera then B.Camera() end end }
B.modules[#B.modules + 1] = { "fenêtre", function()
  if B.db.vu then return end
  C_CVar.SetCVar("combinedBags", "1")
  C_Timer.After(2, B.Garde("première ouverture", function() if not InCombatLockdown() then B.db.vu = true B.Fenetre(1) end end))
end }
