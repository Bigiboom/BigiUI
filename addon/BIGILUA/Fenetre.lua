local _, B = ...
-- Fenêtre des réglages. Les pages viennent du catalogue (Options.lua) ; ici, seulement le dessin et les pages particulières.
local AB = C_ActionBar
local L, H, GAUCHE, LARGE = 1180, 920, 250, 850
local f, voile, pages, onglets, cellules, rafraichir, courante = nil, nil, {}, {}, {}, {}, nil
local NOMS = { "Barre principale", "Barre 2", "Barre 3", "Barre 4", "Barre 5", "Barre 6", "Barre 7", "Barre 8" }
local bouton = B.Bouton
local menu, palette

local function texte(p, taille, x, y, s, gris)
  local t = B.Texte(p, taille, "LEFT")
  t:SetPoint("TOPLEFT", x, y)
  t:SetText(s)
  if gris then t:SetTextColor(.74, .81, .85) end
  return t
end
local function nomTouche(k) return k and k ~= "" and GetBindingText(k) or "Aucune" end
local function court(k) return k and (k:gsub("SHIFT%-", "M-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-"):gsub("MOUSEWHEELUP", "Mol+"):gsub("MOUSEWHEELDOWN", "Mol-"):gsub("BUTTON", "S"):gsub("SPACE", "Esp")) or "" end
local function egal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for i = 1, 3 do if a[i] ~= b[i] then return false end end
  return true
end

-- Capture d'une touche : tout l'écran écoute, clavier, boutons de souris et molette.
local function capture(titre, commande, valider)
  if InCombatLockdown() then voile.combat() return end
  voile:EnableKeyboard(true) -- interdit en combat : fait ici, pas à la création de la fenêtre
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
  if voile.commande ~= "EMPRUNT:soinsTouche" and k == B.db.soinsTouche then voile.info:SetText(nomTouche(k) .. " sert déjà aux soins d'urgence. Choisissez une autre touche.") return end
  -- La pêche n'emprunte sa touche que canne en main ; les soins la gardent : jamais la même pour les deux.
  local autre = voile.commande == "EMPRUNT:soinsTouche" and "pecheTouche" or voile.commande == "EMPRUNT:pecheTouche" and "soinsTouche"
  if autre and B.db[autre] == k then voile.info:SetText(nomTouche(k) .. " sert déjà " .. (autre == "pecheTouche" and "à la pêche" or "aux soins d'urgence") .. ". Choisissez une autre touche.") return end
  local prise = GetBindingAction(k)
  if prise and prise ~= "" and prise ~= voile.commande and voile.commande ~= "EMPRUNT:pecheTouche" and voile.attend ~= k then
    voile.attend = k
    voile.info:SetText(nomTouche(k) .. " sert déjà à : " .. (_G["BINDING_NAME_" .. prise] or prise) .. ".\nAppuyez encore dessus pour la remplacer. Échap : annuler.")
    return
  end
  voile:Hide()
  voile.valider(k)
  B.FenetreMaj()
end

local function lier(commande, k)
  if InCombatLockdown() then return end
  -- Retirer libère toutes les touches de la commande ; remplacer ne change que la première.
  local anciennes = { GetBindingKey(commande) }
  for i, a in ipairs(anciennes) do if i == 1 or not k then SetBinding(a) end end
  if k then SetBinding(k, commande) end
  SaveBindings(GetCurrentBindingSet())
end


-- Rechargement en attente -----------------------------------------------------
local function auChargement(o)
  local c = B.charge
  local v
  if o.table then v = c[o.table] and c[o.table][o.cle] else v = c[o.cle] end
  if v == nil then v = B.DepartOption(o) end
  return v
end
local function enAttente()
  local n, vu = 0, {}
  if B.ProfilChoisi() ~= B.nomProfil then n = 1 end
  for _, p in ipairs(B.Catalogue()) do for _, o in ipairs(p) do
    if o.cle and not o.direct and o.t ~= "titre" and o.t ~= "touche" then
      local id = (o.table or "") .. "/" .. o.cle
      if not vu[id] then vu[id] = true if not egal(B.LitOption(o), auChargement(o)) then n = n + 1 end end
    end
  end end
  if B.db.theme ~= (B.charge.theme or B.DEFAUTS.theme) then n = n + 1 end
  return n
end
local function recharge()
  if InCombatLockdown() then UIErrorsFrame:AddMessage("BigiUI : le rechargement se fait hors combat.", 1, .5, .4) return end
  BIGILUA_DB.rouvre = courante
  C_UI.Reload()
end
local function change() B.FenetreMaj() end

-- Contrôles ---------------------------------------------------------------------
local controles = {}
function controles.case(r, o)
  local b = CreateFrame("Button", nil, r)
  b:SetSize(46, 26)
  local rail = CreateFrame("Frame", nil, b) rail:SetAllPoints() rail:SetSize(46, 26)
  local fond = B.Lamelle(rail, 1, 1, 1, 1)
  local pion = CreateFrame("Frame", nil, b) pion:SetSize(17, 17) local pi = B.Image(pion, "rond", 17, "OVERLAY") pi:SetPoint("CENTER")
  -- L'état est écrit : la couleur ne suffit pas toujours à le lire.
  local etat = B.Texte(b, 14, "RIGHT") etat:SetPoint("RIGHT", b, "LEFT", -10, 0) etat:SetSize(80, 18)
  local function glisse(_, v)
    pion:SetPoint("CENTER", b, "LEFT", 14 + 18 * v, 0)
    local G = B.GLACE
    fond:SetVertexColor(.45 + (G[1] - .45) * v, .52 + (G[2] - .52) * v, .56 + (G[3] - .56) * v, .28 + .62 * v)
    pi:SetVertexColor(1 - .95 * v, 1 - .92 * v, 1 - .9 * v)
  end
  glisse(nil, 0)
  local function vrai() local v = B.LitOption(o) if o.inverse then return not v end return v and true or false end
  local function bascule()
    if o.inverse then B.EcritOption(o, vrai() or nil) else B.EcritOption(o, not vrai()) end
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
    change()
  end
  b:SetScript("OnClick", bascule)
  r.clic = bascule
  return b, function()
    local v = vrai()
    etat:SetText(v and "Activé" or "Désactivé") if v then etat:SetTextColor(.86, .92, .95) else etat:SetTextColor(.6, .67, .72) end
    B.Anime(b, "m_v", v and 1 or 0, 18, glisse)
  end
end
function controles.curseur(r, o)
  local c = CreateFrame("Frame", nil, r) c:SetSize(300, 30)
  local v = B.Texte(c, 16, "RIGHT", "SemiBold") v:SetPoint("RIGHT") v:SetSize(66, 20)
  local s = CreateFrame("Slider", nil, c)
  s:SetOrientation("HORIZONTAL") s:SetSize(220, 26) s:SetPoint("LEFT")
  local rail = CreateFrame("Frame", nil, s) rail:SetPoint("LEFT") rail:SetSize(220, 4) B.Lamelle(rail, .6, .7, .76, .35)
  s:SetThumbTexture(B.IMG .. "rond")
  s:GetThumbTexture():SetSize(17, 17)
  local plein = CreateFrame("Frame", nil, s) plein:SetPoint("LEFT") plein:SetSize(1, 4) B.Lamelle(plein, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1)
  s:GetThumbTexture():SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  s:SetMinMaxValues(o.mini, o.maxi) s:SetValueStep(o.pas) s:SetObeyStepOnDrag(true)
  local function arrondi(n) return math.floor(math.floor(n / o.pas + .5) * o.pas * 1e4 + .5) / 1e4 end
  local function montre(n)
    plein:SetWidth(math.max(1, 220 * (n - o.mini) / (o.maxi - o.mini)))
    v:SetText(o.unite == "%" and math.floor(n * 100 + .5) .. " %" or o.unite == "x2" and math.floor(n * 200 + .5) .. " %" or (o.pas < 1 and (("%.1f"):format(n):gsub("%.", ",")) or math.floor(n + .5)) .. ((o.unite or "") ~= "" and (o.unite:sub(1, 1) == " " and o.unite or " " .. o.unite) or ""))
  end
  local lecture -- affichage d'une valeur enregistrée : rien n'est réécrit, même hors du pas
  s:SetScript("OnValueChanged", function(_, n)
    if lecture then return end
    n = arrondi(n)
    montre(n)
    if math.abs((B.LitOption(o) or 0) - n) > .0001 then B.EcritOption(o, n) change() end
  end)
  -- Molette : un pas à la fois, pour les réglages fins. La page ne défile pas pendant ce temps.
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, d) s:SetValue(math.max(o.mini, math.min(o.maxi, arrondi(B.LitOption(o)) + d * o.pas))) end)
  return c, function() local n = B.LitOption(o) or o.mini lecture = true s:SetValue(n) lecture = false montre(n) end
end
-- Liste déroulante commune à toute la fenêtre.
local function ouvreMenu(ancre, o)
  if not menu then
    menu = CreateFrame("Frame", nil, f) menu:SetFrameStrata("FULLSCREEN") menu:EnableMouse(true) menu.b = {}
    B.Ombre(menu, .6) B.Carte(menu, 8, B.FOND[1] * 1.6, B.FOND[2] * 1.6, B.FOND[3] * 1.6, .99) B.Bord(menu, 8, 1, 1, 1, .14)
    menu:SetScript("OnUpdate", function(_, dt) if menu:IsMouseOver(14, -14, -14, 14) or menu.ancre:IsMouseOver() then menu.t = 0 else menu.t = menu.t + dt if menu.t > .35 then menu:Hide() end end end)
  end
  if menu:IsShown() and menu.ancre == ancre then menu:Hide() return end
  menu.ancre, menu.t = ancre, 0
  menu:SetSize(230, 12 + 32 * #o.valeurs) menu:ClearAllPoints() menu:SetPoint("TOPRIGHT", ancre, "BOTTOMRIGHT", 0, -4)
  for i = 1, math.max(#menu.b, #o.valeurs) do
    local b, x = menu.b[i], o.valeurs[i]
    if not b then b = CreateFrame("Button", nil, menu) b:SetSize(218, 30) b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 32) b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("LEFT", 12, 0) B.Survol(b, 6, .16) menu.b[i] = b end
    b:SetShown(x ~= nil)
    if x then
      b.t:SetText(x[2])
      if B.LitOption(o) == x[1] then b.t:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else b.t:SetTextColor(1, 1, 1) end
      b:SetScript("OnClick", function() B.EcritOption(o, x[1]) menu:Hide() change() end)
    end
  end
  menu:Show()
end
function controles.choix(r, o)
  local lettres = 0
  for _, x in ipairs(o.valeurs) do lettres = lettres + #x[2] end
  if #o.valeurs > 4 or lettres > 46 then
    local b = bouton(r, 230, 32, "", function(s) ouvreMenu(s, o) end)
    b.fl = B.Texte(b, 15, "RIGHT") b.fl:SetPoint("RIGHT", -12, 1) b.fl:SetText("v")
    return b, function() local v = B.LitOption(o) for _, x in ipairs(o.valeurs) do if x[1] == v then b.t:SetText(x[2]) end end end
  end
  local c, bs, x = CreateFrame("Frame", nil, r), {}, 0
  for i, d in ipairs(o.valeurs) do
    local b = CreateFrame("Button", nil, c)
    b.t = B.Texte(b, 15, "CENTER") b.t:SetPoint("CENTER") b.t:SetText(d[2])
    local l = (b.t:GetStringWidth() or 60) + 28
    b:SetSize(l, 30) b:SetPoint("LEFT", x, 0) x = x + l + 4
    b.fond = B.Lamelle(b, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1)
    b.creux = B.Lamelle(b, .6, .72, .8, .14) B.Survol(b, 6, .1)
    b:SetScript("OnClick", function() B.EcritOption(o, d[1]) PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) change() end)
    bs[i] = b
  end
  c:SetSize(math.max(1, x - 4), 30)
  return c, function() local v = B.LitOption(o) for i, b in ipairs(bs) do local la = o.valeurs[i][1] == v b.fond:SetAlpha(la and .94 or 0) if la then b.t:SetTextColor(.02, .06, .08) b.t:SetShadowColor(0, 0, 0, 0) else b.t:SetTextColor(.86, .91, .94) b.t:SetShadowColor(0, 0, 0, .7) end end end
end
-- Couleurs : teinte, saturation, clarté.
local function versRVB(h, s, v)
  local i = math.floor(h * 6) local x = h * 6 - i
  local p, q, t = v * (1 - s), v * (1 - x * s), v * (1 - (1 - x) * s)
  i = i % 6
  if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
  return v, p, q
end
local function versTSV(r, g, b)
  local a, z = math.max(r, g, b), math.min(r, g, b)
  local d, h = a - z, 0
  if d > 0 then if a == r then h = ((g - b) / d) % 6 elseif a == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end end
  return h / 6, a > 0 and d / a or 0, a
end
B.VersRVB, B.VersTSV = versRVB, versTSV
local TEINTES = { { .557, .863, .91 }, { .41, .8, .94 }, { .35, .55, .95 }, { .62, .5, .95 }, { .86, .5, .9 }, { .96, .45, .6 }, { .9, .3, .27 }, { .96, .59, .32 }, { .96, .78, .4 }, { .72, .85, .4 }, { .4, .78, .46 }, { .4, .82, .7 }, { .94, .92, .86 }, { .7, .76, .8 }, { .45, .5, .55 }, { .2, .24, .28 } }
local function ouvrePalette(ancre, o)
  if not palette then
    local p = CreateFrame("Frame", nil, f) palette = p
    p:SetFrameStrata("FULLSCREEN") p:EnableMouse(true) p:SetSize(330, 262)
    B.Ombre(p, .6) B.Carte(p, 14, B.FOND[1] * 1.6, B.FOND[2] * 1.6, B.FOND[3] * 1.6, .99) B.Bord(p, 14, 1, 1, 1, .14)
    p.c = {}
    for i, n in ipairs({ "Teinte", "Force", "Clarté" }) do
      local y = -16 - (i - 1) * 42
      texte(p, 14, 18, y, n, true)
      local s = CreateFrame("Slider", nil, p) s:SetOrientation("HORIZONTAL") s:SetSize(294, 18) s:SetPoint("TOPLEFT", 18, y - 17)
      s:SetMinMaxValues(0, 1) s:SetValueStep(.005) s:SetThumbTexture(B.IMG .. "rond") s:GetThumbTexture():SetSize(18, 18)
      s.bandes = {}
      for k = 1, i == 1 and 6 or 1 do local t = s:CreateTexture(nil, "BACKGROUND") local w = i == 1 and 49 or 294 t:SetSize(w, 8) t:SetPoint("LEFT", (k - 1) * w, 0) t:SetColorTexture(1, 1, 1) s.bandes[k] = t end
      if i == 1 then for k, t in ipairs(s.bandes) do local r1, g1, b1 = versRVB((k - 1) / 6, .75, 1) local r2, g2, b2 = versRVB((k % 6) / 6, .75, 1) t:SetGradient("HORIZONTAL", CreateColor(r1, g1, b1, 1), CreateColor(r2, g2, b2, 1)) end end
      s:SetScript("OnValueChanged", function() if not p.pose then p.Ecrit() end end)
      p.c[i] = s
    end
    for i, c in ipairs(TEINTES) do
      local b = CreateFrame("Button", nil, p) b:SetSize(31, 26) b:SetPoint("TOPLEFT", 18 + (i - 1) % 8 * 37.5, -146 - math.floor((i - 1) / 8) * 32)
      B.Carte(b, 6, c[1], c[2], c[3], 1) B.Bord(b, 6, 1, 1, 1, .2)
      b:SetScript("OnClick", function() p.Pose(c) p.Ecrit() end)
    end
    p.retour = bouton(p, 294, 30, "Couleur d'origine", function() B.EcritOption(p.o, nil) p:Hide() change() end) p.retour:SetPoint("BOTTOM", 0, 14)
    function p.Degrade() local h, s, v = p.c[1]:GetValue(), p.c[2]:GetValue(), p.c[3]:GetValue() local a, b, c = versRVB(h, 0, math.max(.15, v)) local d, e, g = versRVB(h, 1, math.max(.15, v)) p.c[2].bandes[1]:SetGradient("HORIZONTAL", CreateColor(a, b, c, 1), CreateColor(d, e, g, 1)) d, e, g = versRVB(h, s, 1) p.c[3].bandes[1]:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 1), CreateColor(d, e, g, 1)) end
    function p.Pose(c) p.pose = true local h, s, v = versTSV(c[1], c[2], c[3]) p.c[1]:SetValue(h) p.c[2]:SetValue(s) p.c[3]:SetValue(v) p.pose = false p.Degrade() end
    function p.Ecrit() local r, g, b = versRVB(math.min(.9999, p.c[1]:GetValue()), p.c[2]:GetValue(), p.c[3]:GetValue()) local function n(x) return math.floor(x * 1000 + .5) / 1000 end B.EcritOption(p.o, { n(r), n(g), n(b) }) p.Degrade() change() end
    p:SetScript("OnUpdate", function(_, dt) if p:IsMouseOver(30, -30, -30, 30) or p.ancre:IsMouseOver() or IsMouseButtonDown and IsMouseButtonDown() then p.t = 0 else p.t = p.t + dt if p.t > .6 then p:Hide() end end end)
  end
  if palette:IsShown() and palette.o == o then palette:Hide() return end
  palette.o, palette.ancre, palette.t = o, ancre, 0
  palette.Pose(B.LitOption(o) or o.origine)
  palette:ClearAllPoints() palette:SetPoint("TOPRIGHT", ancre, "BOTTOMRIGHT", 0, -6) palette:SetClampedToScreen(true)
  palette:Show()
end
function controles.couleur(r, o)
  local b = CreateFrame("Button", nil, r) b:SetSize(64, 28)
  local t = B.Carte(b, 6, 1, 1, 1, 1) B.Bord(b, 6, 1, 1, 1, .25)
  b:SetScript("OnClick", function() ouvrePalette(b, o) end)
  r.clic = function() ouvrePalette(b, o) end
  return b, function() local c = B.LitOption(o) or o.origine t:SetVertexColor(c[1], c[2], c[3]) end
end
function controles.touche(r, o)
  local b = bouton(r, 150, 32, "", function()
    if o.cle ~= "roue" then capture(o.nom, "EMPRUNT:" .. o.cle, function(k) B.db[o.cle] = k if o.suite then o.suite(k) end end) return end
    capture("Touche de la roue", "ROUE", function(k) B.db.roue = k if B.RoueTouche and not B.Eteint("roue") then B.RoueTouche() end end)
  end)
  -- Clic droit : la touche du départ, ou aucune.
  if o.cle ~= "roue" then b:HookScript("OnMouseUp", function(_, bouton_) if bouton_ == "RightButton" and not InCombatLockdown() then B.db[o.cle] = B.DEFAUTS[o.cle] if o.suite then o.suite(B.db[o.cle]) end B.FenetreMaj() end end) end
  return b, function() b.t:SetText(nomTouche(B.db[o.cle])) end
end
function controles.action(r, o) return bouton(r, 170, 32, o.texte, function() o.action() change() end), function() end end

-- Une ligne par réglage : nom et aide à gauche, contrôle à droite. Clic droit : valeur d'origine. La ligne sert à sa page et aux résultats de recherche.
local function ligne(o)
  if o.ligne then return o.ligne end
  local r = CreateFrame("Button", nil, f)
  o.ligne = r
  if o.t == "titre" then
    r:SetSize(LARGE, 46) r.haut = 46
    local t = B.Texte(r, 21, "LEFT", "Light") t:SetPoint("BOTTOMLEFT", 0, 9) t:SetText(o.nom)
    local l = B.Aplat(r, B.GLACE[1], B.GLACE[2], B.GLACE[3], .28) l:ClearAllPoints() l:SetPoint("BOTTOMLEFT", 0, 3) l:SetSize(LARGE, 1)
    r.Maj = function() end
    return r
  end
  local haut = o.aide and 52 or 42
  r:SetSize(LARGE, haut) r.haut = haut
  local voileL = B.Lamelle(r, .7, .82, .9, .07) voileL:SetAlpha(0)
  r.t = B.Texte(r, 17, "LEFT") r.t:SetPoint("LEFT", 14, o.aide and 10 or 0) r.t:SetText(o.nom)
  if o.aide then r.a = B.Texte(r, 14, "LEFT") r.a:SetPoint("LEFT", 14, -11) r.a:SetSize(LARGE - 430, 18) r.a:SetWordWrap(false) r.a:SetText(o.aide) r.a:SetTextColor(.68, .76, .81) end
  -- Pastille : réglage différent de la valeur d'origine.
  r.p = B.Image(r, "rond", 7, "OVERLAY") r.p:SetPoint("LEFT", 2, o.aide and 10 or 0) r.p:SetVertexColor(B.OR[1], B.OR[2], B.OR[3])
  local c, maj = controles[o.t](r, o)
  c:SetPoint("RIGHT", -14, 0)
  if r.a then r.a:SetWidth(LARGE - (c:GetWidth() or 300) - 60) end
  r.c = c
  function r.Maj()
    maj()
    local d = o.t ~= "action" and o.t ~= "touche" and not egal(B.LitOption(o), B.DepartOption(o))
    r.p:SetShown(d or false)
    r.change = d
  end
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(_, b)
    if b == "RightButton" then if r.change then B.EcritOption(o, o.table and o.depart or not o.table and B.DepartOption(o) or nil) change() end
    elseif r.clic then r.clic() end
  end)
  r:SetScript("OnEnter", function()
    voileL:SetAlpha(.1)
    local coupe = r.a and r.a.IsTruncated and r.a:IsTruncated()
    if coupe then GameTooltip:SetOwner(r, "ANCHOR_TOPLEFT") GameTooltip:SetText(o.aide, 1, 1, 1, 1, true) GameTooltip:Show() end
  end)
  r:SetScript("OnLeave", function() voileL:SetAlpha(0) GameTooltip:Hide() end)
  return r
end
local function empile(parent, l, y)
  for _, o in ipairs(l) do
    local r = ligne(o)
    r:SetParent(parent) r:ClearAllPoints() r:SetPoint("TOPLEFT", 0, -y) r:Show() r.Maj()
    y = y + r.haut + (o.t == "titre" and 4 or 2)
  end
  return y
end

-- Pages particulières -----------------------------------------------------------
local speciales = {}
function speciales.decouvrir(p)
  local y = 0
  for _, l in ipairs({
    { "Écran vide au repos", "Hors combat, l'interface s'efface. La souris, un combat ou une cible font revenir l'élément utile." },
    { "Sorts", "Les lames sortent en bas de l'écran. Elles suivent les touches déjà choisies dans le jeu." },
    { "Maj, Ctrl, Alt", "Une de ces touches maintenue : les lames montrent ce qu'elle lance." },
    { "La roue", "Maintenir sa touche, cliquer sur une ou plusieurs icônes, relâcher pour fermer. Sur un sort du grimoire ou un objet des sacs, la même touche l'ajoute." },
    { "Quêtes", "Une barre en haut de l'écran. Espace accepte, 1 à 9 choisissent. Un feu follet montre la route de la prochaine étape." },
    { "Encyclopédie", "Dans le bouton de la minicarte : d'où vient un objet, où se trouve une créature, quelles quêtes prendre ici." },
    { "Guides", "Page « Guides », à côté des quêtes : montée en niveau et métiers. L'étape s'affiche en haut de l'écran." },
    { "Menu et fenêtres", "En bas à droite. Personnage, grimoire, talents et quêtes forment un seul écran, avec les onglets en haut." },
    { "Compteur", "Au-dessus du menu, pendant et après le combat. La souris à cet endroit le fait revenir." },
    { "Joueur et cible", "De chaque côté du personnage. Clic droit : le menu, ou retirer une amélioration." },
  }) do
    texte(p, 19, 0, -y - 4, l[1])
    local t = texte(p, 16, 230, -y - 5, l[2], true) t:SetWidth(LARGE - 240) t:SetSpacing(4)
    y = y + 58
  end
  y = y + 10
  bouton(p, 210, 38, "Choisir un thème", function() B.Fenetre("themes") end, true):SetPoint("TOPLEFT", 0, -y)
  bouton(p, 230, 38, "Choisir une disposition", function() B.Fenetre("disposition") end):SetPoint("TOPLEFT", 222, -y)
  bouton(p, 210, 38, "Choisir les touches", function() B.Fenetre("touches") end):SetPoint("TOPLEFT", 464, -y)
  return y + 50
end
-- Aperçu d'un thème : sa police, sa forme et ses couleurs, sur une petite scène de combat.
local function carteTheme(p, t, x, y)
  local l, h = 410, 178
  local b = CreateFrame("Button", nil, p) b:SetSize(l, h) b:SetPoint("TOPLEFT", x, -y)
  local function image(q, m, n, r, g, bl, a) local i = q:CreateTexture(nil, "BACKGROUND", nil, n) i:SetTexture(m) i:SetVertexColor(r, g, bl, a or 1) return i end
  local coin = t.forme == "gelule" and "rcoin14" or t.forme == "droit" and "dcoin14" or "coin14"
  local fond = b:CreateTexture(nil, "BACKGROUND") fond:SetTexture(B.IMG .. coin) fond:SetTextureSliceMargins(14, 14, 14, 14) fond:SetAllPoints() fond:SetVertexColor(t.fond[1] * 1.5, t.fond[2] * 1.5, t.fond[3] * 1.5)
  local a, n = t.accent, t.neutre or { 1, 1, 1 }
  local police = [[Interface\AddOns\BIGILUA\Fonts\]] .. t.police .. "-"
  local function ecrit(q, taille, style, s, r, g, bl) local e = q:CreateFontString(nil, "OVERLAY") e:SetFont(police .. style .. ".ttf", taille * (t.corps or 1), "") e:SetText(s) e:SetTextColor(r, g, bl) return e end
  ecrit(b, 28, "Light", t.nom, n[1], n[2], n[3]):SetPoint("TOPLEFT", 18, -14)
  local d = ecrit(b, 14, "Medium", t.texte, n[1] * .74, n[2] * .74, n[3] * .74) d:SetPoint("TOPLEFT", 18, -50) d:SetWidth(l - 36) d:SetJustifyH("LEFT")
  -- Lames et barre de vie dans la forme du thème.
  local function forme(q, w, k) local m = t.forme == "droit" and B.BLANC or B.IMG .. (t.forme == "gelule" and "gelule" or t.forme) .. B.Proportion(w, k) local c = CreateFrame("Frame", nil, q) c:SetSize(w, k) c.m = m return c end
  local v = forme(b, 214, 18) v:SetPoint("BOTTOMLEFT", 18, 46) image(v, v.m, 1, .1, .1, .1, .7):SetAllPoints()
  local v2 = forme(v, 148, 18) v2:SetPoint("LEFT") image(v2, v2.m, 2, a[1], a[2], a[3], 1):SetAllPoints()
  ecrit(v2, 13, "Medium", "3400 / 5000", .03, .04, .05):SetPoint("LEFT", 10, 0)
  ecrit(b, 30, "Light", "68", n[1], n[2], n[3]):SetPoint("BOTTOMRIGHT", v, "TOPRIGHT", 0, -2)
  ecrit(b, 15, "Medium", "Elyan", n[1], n[2], n[3]):SetPoint("BOTTOMLEFT", v, "TOPLEFT", 2, 4)
  for i = 1, 6 do
    local c = forme(b, 22, 38) c:SetPoint("BOTTOMRIGHT", -18 - (6 - i) * 25, 42)
    local k = ({ .3, .5, 1, .62, .4, .8 })[i]
    image(c, c.m, 1, a[1] * k, a[2] * k, a[3] * k, 1):SetAllPoints()
  end
  local m = forme(b, 214, 4) m:SetPoint("BOTTOMLEFT", 18, 38) image(m, m.m, 1, t.second[1], t.second[2], t.second[3]):SetAllPoints()
  local etat = ecrit(b, 14, "Medium", "", a[1], a[2], a[3]) etat:SetPoint("BOTTOMLEFT", 18, 13)
  local bord = b:CreateTexture(nil, "OVERLAY") bord:SetTexture(B.IMG .. coin:gsub("coin", "bord")) bord:SetTextureSliceMargins(14, 14, 14, 14) bord:SetAllPoints()
  local survol = 0
  local function maj()
    local choisi = B.db.theme == t.cle
    if choisi then bord:SetVertexColor(a[1], a[2], a[3], 1) else bord:SetVertexColor(1, 1, 1, .12 + .3 * survol) end
    etat:SetText(choisi and (B.theme.cle == t.cle and "Thème actuel" or "S'appliquera au rechargement") or "")
  end
  b:SetScript("OnEnter", function() survol = 1 maj() end) b:SetScript("OnLeave", function() survol = 0 maj() end)
  b:SetScript("OnClick", function() if B.db.theme ~= t.cle then B.RetientReglages("thème", { "theme" }) end B.db.theme = t.cle PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) change() end)
  b.theme = t.cle
  rafraichir[#rafraichir + 1] = maj
  maj()
end
function speciales.themes(p)
  for i, t in ipairs(B.THEMES) do carteTheme(p, t, (i - 1) % 2 * 426, math.floor((i - 1) / 2) * 194) end
  local x = 426
  local t = texte(p, 17, x + 18, -404, "Mélanger", false)
  local d = texte(p, 15, x + 18, -432, "Couleur, forme, police et fond se choisissent aussi séparément, sous les thèmes. Un choix séparé reste actif quand le thème change.", true) d:SetWidth(370) d:SetSpacing(4)
  bouton(p, 220, 34, "Revenir au thème seul", function() local cles = { "accent", "accentCouleur", "forme", "police", "tailleTextes", "lueurs", "decors", "decorForce" } B.RetientReglages("thème seul", cles) for _, k in ipairs(cles) do B.db[k] = B.DEFAUTS[k] end change() end):SetPoint("TOPLEFT", x + 18, -512)
  return 582
end
-- Schéma d'une disposition : l'écran en miniature. Il sert aussi à l'accueil.
function B.Schema(b, d)
  local e = 266 / 1920
  local s = CreateFrame("Frame", nil, b) s:SetSize(266, 150) B.Carte(s, 6, .01, .015, .02, .8)
  local function bloc(cle, x, y, l, h, accent)
    local o, k = d.places[cle] or { 0, 0 }, d.echelles[cle] or 1
    k = k * B.Facteur(cle == "lames" and "tailleLames" or "tailleCadres")
    local c = CreateFrame("Frame", nil, s) c:SetSize(l * k * e, math.max(2, h * k * e)) -- Comme dans le jeu, rien ne sort de l'écran.
    local gx = math.max(-950, math.min(950 - l * k, x * k + o[1])) local gy = math.max(10, math.min(1070 - h * k, y * k + o[2]))
    c:SetPoint("BOTTOMLEFT", s, "BOTTOM", gx * e, gy * e)
    if accent then B.Lamelle(c, B.GLACE[1], B.GLACE[2], B.GLACE[3], .9) else B.Lamelle(c, .7, .8, .86, .6) end
  end
  bloc("lames", -260, 40, 520, 80, true) bloc("joueur", -577, 228, 425, 100) bloc("cible", 152, 228, 425, 100) bloc("incantation", -140, 250, 280, 22, true)
  local g, k = d.places.groupe or { 0, 0 }, d.echelles.groupe or 1
  for n = 0, 3 do local c = CreateFrame("Frame", nil, s) c:SetSize(240 * k * e, 40 * k * e) c:SetPoint("TOPLEFT", (40 + g[1]) * e, (-300 * k + g[2] - n * 58 * k + (k - 1) * 1080 * 0) * e) B.Lamelle(c, .45, .75, .55, .7) end
  local c = CreateFrame("Frame", nil, s) c:SetSize(300 * e, 120 * e) c:SetPoint("BOTTOMRIGHT", -28 * e, 110 * e) B.Lamelle(c, .7, .8, .86, .3)
  local m = CreateFrame("Frame", nil, s) m:SetSize(26, 26) m:SetPoint("TOPRIGHT", -4, -4) local rond = B.Image(m, "rond", 26) rond:SetPoint("CENTER") rond:SetVertexColor(.7, .8, .86, .45)
  return s
end
function speciales.dispositions(p)
  for i, d in ipairs(B.DISPOSITIONS) do
    local b = CreateFrame("Button", nil, p) b:SetSize(274, 218) b:SetPoint("TOPLEFT", (i - 1) % 3 * 288, -math.floor((i - 1) / 3) * 232)
    local fond = B.Carte(b, 8, .7, .82, .9, .07)
    B.Schema(b, d):SetPoint("TOP", 0, -4)
    local n = texte(b, 17, 12, -160, d.nom) local t = texte(b, 14, 12, -181, d.texte, true) t:SetWidth(252)
    B.Survol(b, 8, .1)
    b:SetScript("OnClick", function() if InCombatLockdown() then UIErrorsFrame:AddMessage("BigiUI : les éléments se déplacent hors combat.", 1, .5, .4) return end B.PoseDisposition(d) change() end)
    b.disposition = d.cle
    rafraichir[#rafraichir + 1] = function() local la = (B.db.disposition or "centre") == d.cle fond:SetVertexColor(la and B.GLACE[1] or .7, la and B.GLACE[2] or .82, la and B.GLACE[3] or .9, la and .26 or .07) if la then n:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else n:SetTextColor(1, 1, 1) end end
  end
  local t = texte(p, 15, 12, -474, "Une disposition remplace les places choisies à la main. Elle s'applique aussitôt.", true) t:SetWidth(560) t:SetSpacing(4)
  local retour = bouton(p, 236, 34, "Reprendre la précédente", function() B.RetourDisposition() change() end) retour:SetPoint("TOPLEFT", 610, -466)
  local main = bouton(p, 236, 34, "Reprendre les places enregistrées", function() B.PlacesMain() change() end) main:SetPoint("TOPLEFT", 610, -506)
  bouton(p, 262, 34, "Enregistrer ces places", function() UIErrorsFrame:AddMessage(B.GardePlaces() and "BigiUI : places enregistrées." or "BigiUI : rien n'a été déplacé, rien à enregistrer.", .6, .9, 1) change() end):SetPoint("TOPLEFT", 330, -506)
  rafraichir[#rafraichir + 1] = function() retour:SetShown(B.dispoAvant ~= nil) main:SetShown(B.AMain()) end
  return 550
end
-- La roue, modifiable : son contenu par famille, et une zone où déposer une action. Elle ne garde aucune liste à part :
-- elle montre ce qui est posé sur une barre sans touche. Ajouter, retirer ou ranger revient donc à changer ces cases.
local depuis -- case d'où vient l'action tenue par la souris
local curseurVide = CreateFrame("Frame") curseurVide:RegisterEvent("CURSOR_CHANGED") curseurVide:SetScript("OnEvent", function() if not GetCursorInfo() then depuis = nil end end) -- action reposée ou abandonnée ailleurs
local eclaire
local editeurs = {}
local function estSansTouche(b, i) return not GetBindingKey(b[1] .. i) end
local function prend(slot) if InCombatLockdown() then voile.combat() return end PickupAction(slot) depuis = slot B.FenetreMaj() end
-- Dépose dans une case. L'action qui s'y trouvait prend la place laissée vide : les deux sont échangées.
local function poseEn(slot)
  if InCombatLockdown() then voile.combat() return end
  if not GetCursorInfo() then return end
  PlaceAction(slot)
  if GetCursorInfo() and depuis and depuis ~= slot and not AB.HasAction(depuis) then PlaceAction(depuis) end
  depuis = nil
  B.FenetreMaj()
end
local function versRoue()
  if InCombatLockdown() then voile.combat() return end
  local ok, raison = B.RoueDepose()
  if ok then depuis = nil elseif raison then UIErrorsFrame:AddMessage("BigiUI : " .. raison, 1, .8, .4) end
  B.FenetreMaj()
end
local function nomAction(slot)
  local n = B.NomAction(slot)
  return n and n ~= "" and n or "Action"
end
local function commandeDe(slot) for _, b in ipairs(B.BARRES) do if slot >= b[2] and slot < b[2] + 12 then return b[1] .. slot - b[2] + 1 end end end
local function editeurRoue(p, suite)
  local z, icones_, noms_ = CreateFrame("Frame", nil, p), {}, {}
  z:SetPoint("TOPLEFT") z:SetSize(LARGE, 200)
  B.Carte(z, 8, B.GLACE[1], B.GLACE[2], B.GLACE[3], .06)
  local rond = B.Image(z, "circle-dot-dashed", 26) rond:SetPoint("TOPLEFT", 18, -16) rond:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  local titre_ = texte(z, 21, 54, -16, "")
  local aide = texte(z, 15, 18, -50, "", true) aide:SetWidth(LARGE - 36) aide:SetSpacing(4)
  local change_ = bouton(z, 190, 32, "Changer la touche", function() capture("Touche de la roue", "ROUE", function(k) B.db.roue = k B.RoueTouche() end) end) change_:SetPoint("TOPRIGHT", -14, -12)
  local depot = CreateFrame("Button", nil, z) depot:SetSize(LARGE - 408, 44)
  B.Carte(depot, 8, 1, 1, 1, .06)
  local clair_ = depot:CreateTexture(nil, "ARTWORK") clair_:SetAllPoints() B.Arrondi(clair_, 8):SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .3) clair_:Hide()
  local plus = B.Texte(depot, 15, "CENTER") plus:SetPoint("CENTER")
  depot:SetScript("OnReceiveDrag", versRoue) depot:SetScript("OnClick", versRoue)
  depot:SetScript("OnUpdate", function() local la = GetCursorInfo() and true or false if la ~= clair_.la_ then clair_.la_ = la clair_:SetShown(la) plus:SetText(la and "Déposer ici : l'action entre dans la roue" or "Ou glisser ici un sort, un objet ou une macro") end end)
  B.roueDepot = depot
  local livre = bouton(depot, 178, 44, "Ouvrir le grimoire", function() f:Hide() B.Bascule("grimoire") end) livre:SetPoint("LEFT", depot, "RIGHT", 8, 0)
  local sac = bouton(depot, 178, 44, "Ouvrir les sacs", function() f:Hide() OpenAllBags() end) sac:SetPoint("LEFT", livre, "RIGHT", 8, 0)
  local function icone(n)
    local c = icones_[n]
    if c then return c end
    c = CreateFrame("Button", nil, z) c:SetSize(42, 42)
    c.i = c:CreateTexture(nil, "ARTWORK") c.i:SetAllPoints() c.i:SetTexCoord(.07, .93, .07, .93) B.Rond(c.i)
    c.a = B.Image(c, "anneau", nil, "OVERLAY") c.a:SetPoint("TOPLEFT", -3, 3) c.a:SetPoint("BOTTOMRIGHT", 3, -3) c.a:SetAlpha(.35)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp") c:RegisterForDrag("LeftButton")
    c:SetScript("OnClick", function(_, s)
      if InCombatLockdown() then voile.combat() return end
      if GetCursorInfo() then poseEn(c.case_)
      elseif s == "RightButton" then PickupAction(c.case_) ClearCursor() B.FenetreMaj()
      else local q = commandeDe(c.case_) capture("Une touche pour « " .. nomAction(c.case_) .. " »", q, function(k) lier(q, k) end) end
    end)
    c:SetScript("OnDragStart", function() prend(c.case_) end)
    c:SetScript("OnReceiveDrag", function() poseEn(c.case_) end)
    c:SetScript("OnEnter", function()
      c.a:SetAlpha(1) eclaire = c.case_ B.RoueChange(true)
      GameTooltip:SetOwner(c, "ANCHOR_RIGHT") GameTooltip:SetAction(c.case_)
      GameTooltip:AddLine("Clic : lui donner une touche, il quitte la roue.", B.GLACE[1], B.GLACE[2], B.GLACE[3])
      GameTooltip:AddLine("Glisser : changer sa place. Clic droit : le retirer.", B.GLACE[1], B.GLACE[2], B.GLACE[3]) GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() c.a:SetAlpha(.35) eclaire = nil B.RoueChange(true) GameTooltip:Hide() end)
    icones_[n] = c
    return c
  end
  local function maj()
    local touche, contenu = nomTouche(B.db.roue), B.roueContenu
    titre_:SetText("Dans la roue, touche " .. touche)
    aide:SetText(not contenu and "La roue est désactivée. Elle s'active dans la page « Roue »."
      or B.manette and "À la manette, la roue reçoit les écrans et ce que la croix ne montre pas."
      or "Maintenir " .. touche .. " ouvre la roue sous la souris. Pour la remplir : survoler un sort du grimoire ou un objet des sacs, puis appuyer sur " .. touche .. ". Le même geste le retire.")
    local y, n = 100, 0
    for k, g in ipairs(contenu or {}) do
      local t = noms_[k] or B.Texte(z, 15, "LEFT") noms_[k] = t
      t:ClearAllPoints() t:SetPoint("TOPLEFT", 18, -y - 12) t:SetWidth(108) t:SetWordWrap(false) t:SetText(g.nom) t:Show()
      for i, s in ipairs(g.l) do
        n = n + 1
        local c = icone(n)
        c.case_ = s c.i:SetTexture(B.IconeAction(s))
        c:ClearAllPoints() c:SetPoint("TOPLEFT", 132 + ((i - 1) % 14) * 50, -y - math.floor((i - 1) / 14) * 50) c:Show()
      end
      y = y + math.ceil(#g.l / 14) * 50 + 8
    end
    for i = #(contenu or {}) + 1, #noms_ do noms_[i]:Hide() end
    for i = n + 1, #icones_ do icones_[i]:Hide() end
    depot:SetShown(contenu ~= nil) depot:ClearAllPoints() depot:SetPoint("TOPLEFT", 18, -y - 4)
    local h = contenu and y + 64 or y
    z:SetHeight(h) suite(h)
  end
  editeurs[#editeurs + 1] = maj
  rafraichir[#rafraichir + 1] = maj
  maj()
end
function B.RoueChange(leger)
  if not f or not f:IsShown() then return end
  if not leger then for _, m in ipairs(editeurs) do m() end end
  for _, c in ipairs(cellules) do c.Etat() end
end
-- Aperçu du feu follet : les réglages s'y lisent sans quitter la page, le vrai s'éteint sous une fenêtre.
function speciales.follet(p)
  local HA = 132
  local c = CreateFrame("Frame", nil, p) c:SetSize(LARGE - 10, HA) c:SetPoint("TOPLEFT") c:SetClipsChildren(true)
  B.Carte(c, 8, .035, .05, .06, 1) B.Bord(c, 8, 1, 1, 1, .1)
  local sol = B.Aplat(c, 1, 1, 1, .05) sol:ClearAllPoints() sol:SetPoint("BOTTOMLEFT", 1, 1) sol:SetPoint("BOTTOMRIGHT", -1, 1) sol:SetHeight(34)
  local feux, t = {}, 0
  local M, L_ = 21, LARGE - 10 -- pixels par mètre, largeur
  c:SetScript("OnUpdate", B.Garde("aperçu du feu follet", function(_, dt)
    t = t + dt
    local d = B.db
    local vite = 11 * d.folletVitesse
    local trajet = (L_ - 120) / M / vite
    local tour = trajet + .75 + d.folletPause
    for i = 1, 4 do
      local q = feux[i] or B.FolletCree(c) feux[i] = q
      local h = (t + (i - 1) / d.folletNombre * tour) % tour
      if not d.trainee or i > d.folletNombre or h > trajet + .45 then B.FolletCache(q)
      else
        local x0 = 60 + math.min(h, trajet) * vite * M
        local fin = math.max(0, h - trajet) / .45
        B.FolletPeint(q, function(e, z) local x = x0 - (e or 0) * M if x < 50 then return end return x, 22 + z * M, M, 1 end,
          math.min(1, h / .4) * (1 - fin) * d.traineeForce, d.folletEclat and 1 + fin * 1.6 or 1, vite * .016, t + i * 1.7, .3, .75)
      end
    end
  end))
  return HA + 10
end
function speciales.roue(p)
  local h_
  editeurRoue(p, function(h) h_ = h + 14 if p.Haut then p.Haut(h_) end end)
  return h_
end
function speciales.touches(haut_)
  local p, h_ = CreateFrame("Frame", nil, haut_), nil
  p:SetSize(LARGE, 580)
  editeurRoue(haut_, function(h) h_ = h + 24 p:SetPoint("TOPLEFT", 0, -h_ - 40) if haut_.Haut then haut_.Haut(h_ + 580) end end)
  texte(p, 21, 0, 38, "Les barres")
  texte(p, 15, 150, 34, "Clic : choisir une touche. Clic droit : l'enlever, l'action passe alors dans la roue.", true)
  for b, d in ipairs(B.BARRES) do
    local y = -4 - (b - 1) * 66
    texte(p, 16, 0, y - 12, NOMS[b], true)
    for i = 1, 12 do
      local slot, commande = d[2] + i - 1, d[1] .. i
      local c = CreateFrame("Button", nil, p)
      c:SetSize(42, 42)
      c:SetPoint("TOPLEFT", 150 + (i - 1) * 52, y)
      B.Carte(c, 6, 1, 1, 1, .07)
      c.i = c:CreateTexture(nil, "ARTWORK")
      c.i:SetAllPoints()
      c.i:SetTexCoord(.07, .93, .07, .93)
      B.Masque(c, true, c.i)
      c.k = B.Texte(c, 12, "CENTER")
      c.k:SetPoint("TOP", c, "BOTTOM", 0, -1)
      local h = c:CreateTexture(nil, "HIGHLIGHT")
      h:SetAllPoints()
      B.Arrondi(h, 6):SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .3)
      c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      c:RegisterForDrag("LeftButton")
      c:SetScript("OnClick", function(_, souris)
        if InCombatLockdown() then voile.combat() return end
        if GetCursorInfo() then poseEn(slot)
        elseif souris == "RightButton" then lier(commande) B.FenetreMaj()
        else capture(NOMS[b] .. ", case " .. i, commande, function(k) lier(commande, k) end) end
      end)
      c:SetScript("OnDragStart", function() prend(slot) end)
      c:SetScript("OnReceiveDrag", function() poseEn(slot) end)
      c:SetScript("OnEnter", function(s) if AB.HasAction(slot) then GameTooltip:SetOwner(s, "ANCHOR_RIGHT") GameTooltip:SetAction(slot)
        if c.roue_ then GameTooltip:AddLine("Dans la roue. Clic : lui donner une touche.", B.GLACE[1], B.GLACE[2], B.GLACE[3]) GameTooltip:Show()
        elseif c.double_ then GameTooltip:AddLine("Déjà présent ailleurs : la roue ne le montre qu'une fois.", .74, .81, .85) GameTooltip:Show() end end end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      c.slot, c.commande = slot, commande
      c.cadre_ = B.Image(c, "circle-dot-dashed", 16, "OVERLAY") c.cadre_:SetPoint("TOPRIGHT", 5, 5) c.cadre_:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
      function c.Etat()
        local k = GetBindingKey(commande)
        c.roue_, c.double_ = false, not k and B.roueDoubles and B.roueDoubles[slot] or false
        for _, g in ipairs(B.roueContenu or {}) do for _, s in ipairs(g.l) do if s == slot then c.roue_ = true end end end
        c.k:SetText(k and court(k) or c.roue_ and "Roue" or c.double_ and "double" or "")
        if k then c.k:SetTextColor(1, 1, 1) elseif c.roue_ then c.k:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else c.k:SetTextColor(.55, .62, .67) end
        c.cadre_:SetShown(c.roue_) c:SetAlpha(eclaire and eclaire ~= slot and .35 or 1)
      end
      cellules[#cellules + 1] = c
    end
  end
  rafraichir[#rafraichir + 1] = function()
    for _, c in ipairs(cellules) do
      c.i:SetTexture(AB.HasAction(c.slot) and B.IconeAction(c.slot) or nil)
      c.Etat()
    end
  end
  return h_ + 580
end
function speciales.manette(p)
  if B.PageManette then return B.PageManette(p, LARGE) end
  texte(p, 16, 0, -4, "Le mode manette n'est pas disponible dans cette version.", true)
  return 40
end
function speciales.bigitools(p)
  local la = C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("BigiTools")
  local v = la and C_AddOns.GetAddOnMetadata("BigiTools", "Version")
  texte(p, 22, 0, -2, la and "BigiTools " .. (v or "") .. " est actif." or "BigiTools n'est pas chargé.")
  local t = texte(p, 16, 0, -40, la and "La flèche et l'itinéraire viennent de l'application BigiTools ouverte à côté du jeu. BigiUI les dessine sur la carte et dans son style. Leurs réglages se trouvent dans l'application."
    or "BigiTools est une application pour Windows : guide de quêtes, flèche, itinéraire et hôtel des ventes. BigiUI fonctionne aussi sans elle.", true) t:SetWidth(LARGE - 20) t:SetSpacing(4)
  return 104
end
-- Profils : la liste, puis créer, copier, partager.
function speciales.profils(p)
  local rangs = {}
  local zone = CreateFrame("Frame", nil, p) zone:SetSize(LARGE, 200) zone:SetPoint("TOPLEFT")
  local bas = CreateFrame("Frame", nil, p) bas:SetSize(LARGE, 330)
  local function maj()
    local noms, choisi = {}, B.ProfilChoisi()
    for n in pairs(BIGILUA_DB.profils) do noms[#noms + 1] = n end
    table.sort(noms)
    for i = 1, math.max(#noms, #rangs) do
      local r, n = rangs[i], noms[i]
      if not r then
        r = CreateFrame("Button", nil, zone) r:SetSize(LARGE, 46) r:SetPoint("TOPLEFT", 0, -(i - 1) * 50)
        r.fond = B.Lamelle(r, .7, .82, .9, .08) B.Survol(r, 8, .1)
        r.t = B.Texte(r, 18, "LEFT") r.t:SetPoint("LEFT", 18, 0) r.t:SetWidth(232) r.t:SetWordWrap(false) r.s = B.Texte(r, 14, "LEFT") r.s:SetPoint("LEFT", 260, 0) r.s:SetTextColor(.7, .78, .83)
        r.x = bouton(r, 110, 30, "Supprimer", function() if not r.sur then
            local ici = {} r.sur = ici B.Arme()
            C_Timer.After(4, function() if r.sur == ici then r.sur = nil change() end end)
          elseif B.Double() then return else B.SupprimeProfil(r.profil) r.sur = nil end change() end) r.x:SetPoint("RIGHT", -10, 0)
        r:SetScript("OnClick", function() B.ChoisitProfil(r.profil) change() end)
        rangs[i] = r
      end
      r:SetShown(n ~= nil)
      if n then
        if r.profil ~= n then r.sur = nil end
        r.profil = n
        r.t:SetText(n)
        local nb = 0 for _, v in pairs(BIGILUA_DB.attribue) do if v == n then nb = nb + 1 end end
        r.s:SetText(n == choisi and (n == B.nomProfil and "Utilisé par ce personnage" or "Au prochain rechargement") or nb > 0 and "Utilisé par " .. nb .. (nb > 1 and " personnages" or " personnage") or "")
        if n == choisi then r.t:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else r.t:SetTextColor(1, 1, 1) end
        r.x:SetShown(n ~= "Général" and n ~= choisi) r.x.t:SetText(r.sur and "Confirmer" or "Supprimer")
      end
    end
    local y = #noms * 50 + 14
    zone:SetHeight(y) bas:ClearAllPoints() bas:SetPoint("TOPLEFT", 0, -y)
    p.haut = y + 330
    if p.Haut then p.Haut(p.haut) end
  end
  texte(bas, 21, 0, 0, "Nouveau profil")
  local e = B.Recherche(bas, 260, function() end, "Nom du profil") e:SetPoint("TOPLEFT", 0, -34)
  local function nom()
    local n = strtrim(e:GetText() or ""):gsub("[;=|]", "")
    -- La coupe à quarante octets ne laisse jamais une moitié de lettre accentuée.
    local fin = 40
    while fin < #n and n:byte(fin + 1) >= 128 and n:byte(fin + 1) < 192 do fin = fin - 1 end
    return n ~= "" and n:sub(1, fin) or B.NomComplet()
  end
  bouton(bas, 200, 32, "Copier le profil actuel", function() B.AjouteProfil(nom(), B.CopieProfil(B.profil)) e:SetText("") change() end, true):SetPoint("TOPLEFT", 280, -34)
  bouton(bas, 200, 32, "Partir de zéro", function() B.AjouteProfil(nom(), {}) e:SetText("") change() end):SetPoint("TOPLEFT", 490, -34)
  texte(bas, 21, 0, -96, "Partager")
  local z = CreateFrame("Frame", nil, bas) z:SetSize(LARGE, 96) z:SetPoint("TOPLEFT", 0, -128) B.Carte(z, 8, .01, .015, .02, .6) B.Bord(z, 8, 1, 1, 1, .12)
  local s = CreateFrame("ScrollFrame", nil, z) s:SetPoint("TOPLEFT", 12, -10) s:SetSize(LARGE - 24, 76)
  local x = CreateFrame("EditBox", nil, s) x:SetSize(LARGE - 24, 76) x:SetMultiLine(true) x:SetAutoFocus(false) x:SetFont(B.POLICE, 14 * B.CORPS, "") B.SuitTexte(x) s:SetScrollChild(x)
  x:SetScript("OnEscapePressed", function() x:ClearFocus() end)
  z:EnableMouse(true) z:SetScript("OnMouseDown", function() x:SetFocus() end)
  local avis = texte(bas, 15, 440, -240, "", true)
  bouton(bas, 200, 32, "Exporter ce profil", function() x:SetText(B.ExporteProfil()) x:SetFocus() x:HighlightText() avis:SetText("Ctrl + C copie le texte.") end):SetPoint("TOPLEFT", 0, -236)
  bouton(bas, 200, 32, "Importer", function()
    local q, n = B.ImporteProfil(x:GetText())
    if not q then avis:SetText(n) return end
    local c = B.AjouteProfil("Importé", q)
    avis:SetText(n .. " réglages importés dans « " .. c .. " ».") change()
  end):SetPoint("TOPLEFT", 212, -236)
  B.champPartage = x
  rafraichir[#rafraichir + 1] = maj
  maj()
  return p.haut
end
function speciales.rapport(p)
  local t = texte(p, 14, 0, -4, "") t:SetWidth(LARGE - 10) t:SetSpacing(4)
  rafraichir[#rafraichir + 1] = function()
    local l = {}
    for i = math.max(1, #B.db.journal - 27), #B.db.journal do
      local x = B.db.journal[i]
      l[#l + 1] = (x:find("ERREUR") or x:find("BLOQUÉ")) and "|cffff7366" .. x .. "|r" or x
    end
    t:SetText(table.concat(l, "\n"))
  end
  return 560
end

-- Construction ----------------------------------------------------------------------
local pose
local function bati(k)
  if pages[k] then return pages[k] end
  local def
  for _, x in ipairs(B.Catalogue()) do if x.cle == k then def = x end end
  local p = CreateFrame("Frame", nil, f)
  p:SetPoint("TOPLEFT", GAUCHE + 40, -112) p:SetSize(LARGE + 20, H - 112 - 66)
  p.def = def
  local z = B.Zone(p, LARGE, H - 112 - 66) z:SetPoint("TOPLEFT")
  p.z = z
  local y = 0
  if def.speciale then
    local s = CreateFrame("Frame", nil, z.c) s:SetPoint("TOPLEFT") s:SetSize(LARGE, 10)
    -- Une page particulière suivie de réglages : ceux-ci descendent avec elle.
    s.Haut = function(h) s:SetHeight(math.max(1, h)) if #def > 0 then p.debut = h + 8 if p:IsShown() then pose(p) end else z.Hauteur(h + 20) end end
    local h
    B.Garde("page " .. def.nom, function() h = speciales[def.speciale](s) end)()
    y = (h or 0) + (#def > 0 and 8 or 0)
    s:SetHeight(math.max(1, y))
  end
  p.debut = y
  pages[k] = p
  return p
end
function pose(p) local y = empile(p.z.c, p.def, p.debut) p.z.Hauteur(y + 20) end

local function construit()
  local G = B.GLACE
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
  B.Carte(f, 14, B.FOND[1], B.FOND[2], B.FOND[3], .985)
  local jour = B.Lumiere(f, "lueur", 1100, 760, G, .11, "BORDER") jour:SetPoint("CENTER", f, "TOPLEFT", 200, -60)
  B.Bord(f, 14, 1, 1, 1, .1)
  local rail = B.Aplat(f, 1, 1, 1, .07, "BORDER") rail:ClearAllPoints() rail:SetPoint("TOPLEFT", GAUCHE + 14, -24) rail:SetPoint("BOTTOMLEFT", GAUCHE + 14, 24) rail:SetWidth(1)
  f:SetScript("OnShow", function() f.o = 0 B.Anime(f, "o", 1, 16, function(_, v) f:SetAlpha(v) end) end)
  f:SetScript("OnHide", function() if menu then menu:Hide() end if palette then palette:Hide() end f.trouve:Hide() f.cherche:SetText("") end)
  B.fenetre = f
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAFenetre" -- Échap ferme la fenêtre
  local nom = B.Texte(f, 30, "LEFT", "Light") nom:SetPoint("TOPLEFT", 26, -18) nom:SetText("BigiUI")
  local cherche = B.Recherche(f, GAUCHE - 40, function(m) f.Cherche(m) end, "Rechercher un réglage") cherche:SetPoint("TOPLEFT", 26, -60) f.cherche = cherche
  f.cherche = cherche
  local x = CreateFrame("Button", nil, f)
  x:SetSize(30, 30)
  x:SetPoint("TOPRIGHT", -14, -14)
  B.Image(x, "x", 22):SetPoint("CENTER")
  x:SetScript("OnClick", function() f:Hide() end)
  -- Catégories.
  local cat = B.Zone(f, GAUCHE - 22, H - 130) cat:SetPoint("TOPLEFT", 14, -104)
  local y, groupe = 0, nil
  for _, d in ipairs(B.Catalogue()) do
    if d.groupe ~= groupe then
      groupe = d.groupe
      y = y + (y > 0 and 8 or 0)
      local t = B.Texte(cat.c, 13, "LEFT", "SemiBold") t:SetPoint("TOPLEFT", 12, -y) t:SetText(groupe) t:SetTextColor(.56, .65, .7)
      y = y + 21
    end
    local b = CreateFrame("Button", nil, cat.c)
    b:SetSize(GAUCHE - 26, 27) b:SetPoint("TOPLEFT", 0, -y) y = y + 27
    b.fond = B.Lamelle(b, G[1], G[2], G[3], 1) B.Survol(b, 8, .1)
    b.i = B.Image(b, d.icone, 16) b.i:SetPoint("LEFT", 14, 0)
    b.t = B.Texte(b, 16, "LEFT") b.t:SetPoint("LEFT", 40, 0) b.t:SetText(d.nom)
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) B.Fenetre(d.cle) end)
    onglets[d.cle] = b
  end
  cat.Hauteur(y)
  -- En-tête de page.
  f.titre = B.Texte(f, 32, "LEFT", "Light") f.titre:SetPoint("TOPLEFT", GAUCHE + 40, -22)
  f.resume = B.Texte(f, 16, "LEFT") f.resume:SetPoint("TOPLEFT", GAUCHE + 41, -64) f.resume:SetSize(650, 22) f.resume:SetWordWrap(false) f.resume:SetTextColor(.72, .8, .85)
  -- Maintenu : la fenêtre s'efface et chaque élément se montre, pour juger un réglage sur le vrai écran.
  f.voir = bouton(f, 110, 30, "Aperçu", function() end)
  f.voir:SetScript("OnMouseDown", function() B.apercu = true f:SetAlpha(.04) end)
  local function fin() if B.apercu then B.apercu = nil f:SetAlpha(1) end end
  f.voir:SetScript("OnMouseUp", fin) f.voir:HookScript("OnHide", fin)
  f.voir:HookScript("OnEnter", function(s) GameTooltip:SetOwner(s, "ANCHOR_BOTTOM") GameTooltip:SetText("Maintenir pour voir l'interface", 1, 1, 1) GameTooltip:Show() end) f.voir:HookScript("OnLeave", function() GameTooltip:Hide() end)
  f.origine = bouton(f, 170, 30, "Valeurs d'origine", function()
    -- La confirmation ne vaut que pour la page où elle a été demandée.
    if f.origine.sur ~= courante then local jeton = {} f.origine.sur, f.origine.jeton = courante, jeton B.Arme() f.origine.t:SetText("Confirmer") C_Timer.After(4, function() if f.origine.jeton == jeton then f.origine.sur = nil f.origine.t:SetText("Valeurs d'origine") end end) return end
    if B.Double() then return end
    f.origine.sur, f.origine.jeton = nil, nil f.origine.t:SetText("Valeurs d'origine")
    for _, o in ipairs(pages[courante].def) do if o.cle and o.t ~= "titre" and o.t ~= "action" and o.t ~= "touche" then B.EcritOption(o, B.DepartOption(o)) end end
    if courante == "themes" then B.db.theme = B.DEFAUTS.theme end
    change()
  end) f.origine:SetPoint("TOPRIGHT", -54, -58) f.voir:SetPoint("RIGHT", f.origine, "LEFT", -8, 0)
  -- Résultats de recherche.
  f.trouve = CreateFrame("Frame", nil, f) f.trouve:SetPoint("TOPLEFT", GAUCHE + 40, -112) f.trouve:SetSize(LARGE + 20, H - 178) f.trouve:Hide()
  local zt = B.Zone(f.trouve, LARGE, H - 178) zt:SetPoint("TOPLEFT")
  local entetes = {}
  local plat = B.Pli
  function f.Cherche(m)
    m = plat(strtrim(m or ""))
    f.mot = m
    if #m < 2 then if f.trouve:IsShown() then f.trouve:Hide() B.Fenetre(courante) end return end
    for _, p in pairs(pages) do p:Hide() end
    for _, d in ipairs(B.Catalogue()) do for _, o in ipairs(d) do if o.ligne then o.ligne:Hide() end end end
    for _, e in ipairs(entetes) do e:Hide() end
    local h, n, nb, vus = 0, 0, 0, {}
    for _, d in ipairs(B.Catalogue()) do
      local l, tout = {}, plat(d.nom):find(m, 1, true)
      for _, o in ipairs(d) do
        local id = (o.table or "") .. "/" .. (o.cle or o.nom)
        if o.t ~= "titre" and not vus[id] and (tout or plat(o.nom .. " " .. (o.aide or "")):find(m, 1, true)) then vus[id] = true l[#l + 1] = o end
      end
      if #l > 0 or tout then
        n = n + 1
        local e = entetes[n]
        if not e then e = CreateFrame("Button", nil, zt.c) e:SetSize(LARGE, 36) e.t = B.Texte(e, 19, "LEFT", "Light") e.t:SetPoint("BOTTOMLEFT", 0, 6) e.t:SetTextColor(G[1], G[2], G[3]) entetes[n] = e end
        e:SetPoint("TOPLEFT", 0, -h) e.t:SetText(d.nom) e:SetScript("OnClick", function() cherche:SetText("") cherche:ClearFocus() B.Fenetre(d.cle) end) e:Show()
        h = empile(zt.c, l, h + 38) + 8
        nb = nb + #l
      end
    end
    for _, b in pairs(onglets) do b.fond:SetAlpha(0) b.t:SetTextColor(.72, .79, .84) b.i:SetVertexColor(.6, .68, .73) end
    f.titre:SetText("Recherche") f.resume:SetText(nb == 0 and n == 0 and "Aucun réglage ne correspond." or nb .. (nb > 1 and " réglages" or " réglage")) f.origine:Hide()
    zt.Hauteur(h + 20) zt.Haut() f.trouve:Show()
  end
  -- Bas de fenêtre : ce qui attend un rechargement.
  f.pied = CreateFrame("Frame", nil, f) f.pied:SetPoint("BOTTOMLEFT", GAUCHE + 40, 16) f.pied:SetSize(LARGE, 40)
  f.pied.t = B.Texte(f.pied, 16, "LEFT") f.pied.t:SetPoint("LEFT", 14, 0)
  f.pied.a = bouton(f.pied, 130, 34, "Annuler", function() B.AnnuleOption() B.FenetreMaj() end) f.pied.a:SetPoint("RIGHT", -230, 0)
  f.pied.b = bouton(f.pied, 210, 34, "Recharger maintenant", recharge, true) f.pied.b:SetPoint("RIGHT", -10, 0)

  voile = CreateFrame("Frame", nil, r)
  voile:SetAllPoints(UIParent)
  voile:SetFrameStrata("FULLSCREEN_DIALOG")
  B.Aplat(voile, .01, .02, .04, .88)
  voile.titre = B.Texte(voile, 30, "CENTER") voile.titre:SetPoint("CENTER", 0, 40)
  voile.info = B.Texte(voile, 18, "CENTER") voile.info:SetPoint("CENTER", 0, -20) voile.info:SetSpacing(6)
  voile:Hide()
  voile:EnableMouse(true)
  voile:EnableMouseWheel(true)
  voile:SetScript("OnKeyDown", function(_, k) recu(k) end)
  voile:SetScript("OnMouseWheel", function(_, d) recu(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  voile:SetScript("OnMouseDown", function(_, s)
    if s == "LeftButton" or s == "RightButton" then voile:Hide() else recu(s == "MiddleButton" and "BUTTON3" or s:upper()) end
  end)
  voile.combat = function() UIErrorsFrame:AddMessage("BigiUI : les touches se changent hors combat.", 1, .5, .4) end
  voile:RegisterEvent("PLAYER_REGEN_DISABLED")
  voile:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
  voile:SetScript("OnEvent", function(_, e) if e == "PLAYER_REGEN_DISABLED" then voile:Hide() elseif f:IsShown() then B.FenetreMaj() end end)
  f:Hide()
end
function B.FenetreMaj()
  if not f then return end
  for _, m in ipairs(rafraichir) do m() end
  for _, d in ipairs(B.Catalogue()) do for _, o in ipairs(d) do if o.ligne and o.ligne:IsShown() then o.ligne.Maj() end end end
  local n = enAttente()
  f.pied.t:SetText(n == 0 and "Clic droit sur un réglage : valeur d'origine." or n == 1 and "Un changement attend un rechargement de l'interface." or n .. " changements attendent un rechargement de l'interface.")
  if n == 0 then f.pied.t:SetTextColor(.6, .68, .73) else f.pied.t:SetTextColor(1, 1, 1) end
  f.pied.b:SetShown(n > 0)
  local dernier = B.PeutAnnuler()
  f.pied.a:SetShown(dernier and true or false) f.pied.a:SetPoint("RIGHT", n > 0 and -230 or -10, 0)
end

-- Sans nom : ouvre ou ferme. Avec : ouvre cette page.
function B.Fenetre(k)
  if not f then construit() end
  if not k and f:IsShown() then f:Hide() return end
  -- Une seule grande page à la fois : les réglages remplacent l'écran ouvert.
  for _, g in pairs(B.fenetres) do if g.o.scene then g.temoin:Hide() end end
  k = k or courante or "decouvrir"
  if not onglets[k] then k = "decouvrir" end
  local neuve = k ~= courante
  courante, B.pageFenetre = k, k
  if menu then menu:Hide() end if palette then palette:Hide() end
  f.trouve:Hide()
  local p = bati(k)
  for c, q in pairs(pages) do q:SetShown(c == k) end
  for c, b in pairs(onglets) do
    b.fond:SetAlpha(c == k and .2 or 0)
    if c == k then b.t:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) b.i:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else b.t:SetTextColor(.84, .89, .92) b.i:SetVertexColor(.66, .74, .79) end
  end
  f.titre:SetText(p.def.nom) f.resume:SetText(p.def.resume)
  local reglable = k == "themes"
  for _, o in ipairs(p.def) do if o.cle and o.t ~= "touche" then reglable = true end end
  if f.origine.sur and f.origine.sur ~= courante then f.origine.sur, f.origine.jeton = nil, nil f.origine.t:SetText("Valeurs d'origine") end
  f.origine:SetShown(reglable)
  f:Show()
  pose(p)
  if neuve then p.z.Haut() end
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
  -- Après un rechargement demandé depuis les réglages, la même page revient.
  local page = BIGILUA_DB.rouvre
  BIGILUA_DB.rouvre = nil
  if page then C_Timer.After(1, B.Garde("retour aux réglages", function() if not InCombatLockdown() then B.Fenetre(page) end end)) end
  if B.db.vu then return end
  C_CVar.SetCVar("combinedBags", "1")
  local ouvre
  ouvre = B.Garde("première ouverture", function() if InCombatLockdown() then C_Timer.After(1, ouvre) else B.db.vu = true B.Fenetre("decouvrir") end end)
  C_Timer.After(2, ouvre)
end }
