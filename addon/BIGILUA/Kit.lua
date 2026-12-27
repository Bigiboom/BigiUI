local _, B = ...
-- Bibliothèque graphique commune : formes, animations, listes, champs et fenêtres. Forme de base : la lamelle, coupée à 12 degrés.
B.FOND = { .05, .072, .095 }
B.OR = { .914, .741, .467 }
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- Mouvement -----------------------------------------------------------------
-- Une seule boucle pour tout l'addon, vide au repos. Trois façons de bouger :
-- B.Anime glisse vers un but, B.Ressort y arrive avec de l'élan, B.Tween suit une courbe d'une durée fixe.
local actives, nouvelles = {}, {}
local moteur = CreateFrame("Frame")
moteur:Hide()
function B.Sortie(x) if x >= 1 then return 1 elseif x <= 0 then return 0 end return (1 - 2 ^ (-10 * x)) / .9990234375 end
function B.Douce(x) if x >= 1 then return 1 elseif x <= 0 then return 0 end return x * x * (3 - 2 * x) end
local function avance(a, o, cle, dt)
  if a.t then
    a.t = a.t + dt
    if a.t < 0 then return a.de, false end
    local x = math.min(1, a.t / a.duree)
    return a.de + (a.but - a.de) * a.courbe(x), x >= 1
  end
  local v = o[cle] or 0
  if a.k then
    -- Pas de temps court : un ressort raide reste stable même à 20 images par seconde.
    local vit, n = o[cle .. "_v"] or 0, math.max(1, math.ceil(dt / .008))
    for _ = 1, n do local h = dt / n vit = vit + ((a.but - v) * a.k - vit * a.c) * h v = v + vit * h end
    o[cle .. "_v"] = vit
    if math.abs(v - a.but) < .003 and math.abs(vit) < .02 then o[cle .. "_v"] = 0 return a.but, true end
    return v, false
  end
  v = B.Vers(v, a.but, dt, a.vitesse)
  if math.abs(v - a.but) < .004 then return a.but, true end
  return v, false
end
moteur:SetScript("OnUpdate", B.Garde("mouvements", function(s, dt)
  for i = 1, #nouvelles do local n = nouvelles[i] nouvelles[i] = nil actives[n.o] = actives[n.o] or {} actives[n.o][n.cle] = n end
  for o, k in pairs(actives) do
    for cle, a in pairs(k) do
      local v, fini = avance(a, o, cle, dt)
      o[cle] = v
      if fini then k[cle] = nil end
      -- Une animation qui plante est retirée : elle ne fige jamais les autres.
      local ok, err = pcall(a.f, o, v)
      if ok and fini and a.apres then ok, err = pcall(a.apres, o) end
      if not ok then if k[cle] == a then k[cle] = nil end B.Note("ERREUR animation " .. cle, tostring(err)) end
    end
    if not next(k) then actives[o] = nil end
  end
  if not next(actives) and #nouvelles == 0 then s:Hide() end
end))
local function lance(a) nouvelles[#nouvelles + 1] = a moteur:Show() end
function B.Anime(o, cle, but, vitesse, f) lance({ o = o, cle = cle, but = but, vitesse = vitesse, f = f }) end
function B.Ressort(o, cle, but, f, k, c) lance({ o = o, cle = cle, but = but, f = f, k = k or 320, c = c or 22 }) end
function B.Tween(o, cle, de, but, duree, f, delai, courbe, apres) o[cle] = de lance({ o = o, cle = cle, de = de, but = but, duree = duree, t = -(delai or 0), f = f, courbe = courbe or B.Sortie, apres = apres }) end
local function opaque(o, v) o:SetAlpha(v) end

-- Formes --------------------------------------------------------------------
-- Les lamelles sont étirées par le jeu : une image par proportion garde la coupe à 12 degrés à toute taille.
local LN, L0, NB = math.log(1.22), math.log(.5), 26
function B.Proportion(l, h) if l <= 0 or h <= 0 then return 5 end return math.max(1, math.min(NB, math.floor((math.log(l / h) - L0) / LN + 1.5))) end
local suivis = setmetatable({}, { __mode = "k" })
function B.Suit(p, f)
  local l = suivis[p]
  if not l then
    l = {}
    suivis[p] = l
    p:HookScript("OnSizeChanged", function(_, w, h) local n = B.Proportion(w or p:GetWidth(), h or p:GetHeight()) if n ~= l.n then l.n = n for _, g in ipairs(l) do g(n) end end end)
  end
  l[#l + 1] = f
  l.n = B.Proportion(p:GetWidth(), p:GetHeight())
  f(l.n)
end
function B.Lamelle(p, r, g, b, a, couche, sous)
  local t = p:CreateTexture(nil, couche or "BACKGROUND", nil, sous)
  t:SetAllPoints()
  B.Suit(p, function(n) t:SetTexture(B.ImageLame(p.miroir, n)) end)
  B.SuitImage(t):SetVertexColor(r, g, b, a)
  return t
end
-- Panneau à deux coins coupés. Tailles disponibles : 3, 6, 8, 14.
function B.Arrondi(t, r, image)
  t:SetTexture(B.ImagePiece((image or "coin") .. r))
  t:SetTextureSliceMargins(r, r, r, r)
  t:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  return t
end
function B.Carte(p, rayon, r, g, b, a, couche, sous)
  local t = B.Arrondi(p:CreateTexture(nil, couche or "BACKGROUND", nil, sous), rayon)
  t:SetAllPoints()
  B.SuitImage(t):SetVertexColor(r, g, b, a)
  return t
end
function B.Bord(p, rayon, r, g, b, a)
  local t = B.Arrondi(p:CreateTexture(nil, "OVERLAY", nil, 1), rayon, "bord")
  t:SetAllPoints()
  t:SetVertexColor(B.CouleurBord(r, g, b, a))
  return t
end
-- Encre sur papier : brun presque noir, sans ombre portée.
function B.Encre(t, a, c) c = c or { .17, .105, .09 } local k = 1 - (a or 1) t:SetTextColor(c[1] + k * .5, c[2] + k * .44, c[3] + k * .36) t:SetShadowColor(0, 0, 0, 0) return t end
-- L'infobulle se pose où elle ne cache rien : à gauche du cadre « bord », à la hauteur de « r ».
function B.BulleAGauche(r, bord) local b, h = bord:GetTop(), r:GetTop() GameTooltip:SetOwner(r, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("TOPRIGHT", bord, "TOPLEFT", -10, B.Connu(b) and B.Connu(h) and b and h and math.min(0, h - b) or 0) end
function B.Ombre(p, a)
  local t = p:CreateTexture(nil, "BACKGROUND", nil, -8)
  t:SetTexture(B.IMG .. "nuit")
  t:SetPoint("TOPLEFT", -36, 26)
  t:SetPoint("BOTTOMRIGHT", 36, -30)
  t:SetVertexColor(0, 0, 0, a or .7)
  return t
end
-- Fond compact sous un bloc de texte du jeu : uni au milieu, bord doux de largeur constante.
function B.Fond(p, a)
  -- Même image pour tous les thèmes : ce fond n'a pas de coins à accorder.
  local t = p:CreateTexture(nil, "BACKGROUND", nil, -8)
  t:SetTexture(B.IMG .. "pan24")
  t:SetTextureSliceMargins(24, 24, 24, 24) t:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  t:SetPoint("TOPLEFT", -20, 14)
  t:SetPoint("BOTTOMRIGHT", 20, -16)
  t:SetVertexColor(.012, .018, .026, a)
  return t
end
-- Lumière : une image blanche ajoutée au décor.
function B.Lumiere(p, nom, l, h, c, a, couche, sous)
  local t = p:CreateTexture(nil, couche or "ARTWORK", nil, sous)
  t:SetTexture(B.IMG .. nom)
  t:SetBlendMode("ADD")
  t:SetSize(l, h)
  B.SuitImage(t, true):SetVertexColor(c[1], c[2], c[3], a or 1)
  return t
end
-- Bouclier : un fil de lumière sur le haut de la barre de vie, à la même échelle qu'elle. Vide, il disparaît.
function B.Bouclier(c, barre, h, masque)
  local b = B.Barre(barre, { .78, .95, 1 })
  b:SetPoint("TOPLEFT", barre) b:SetPoint("TOPRIGHT", barre) b:SetHeight(h)
  b:SetFrameLevel(barre:GetFrameLevel() + 2)
  b:SetValue(0)
  local t = b:GetStatusBarTexture()
  if masque then B.Decoupe(t, masque) end
  local l = B.Lumiere(b, "eclat", 1, 1, { .5, .85, 1 }, .55, "ARTWORK", 1)
  l:ClearAllPoints() l:SetPoint("TOPLEFT", t) l:SetPoint("TOPRIGHT", t) l:SetHeight(h * 4)
  if masque then B.Decoupe(l, masque) end
  c.bouclier = b
end
-- Joueur adverse en champ de bataille : le jeu peut ne rien rendre à un addon. Barre pleine et textes vides plutôt que les valeurs de la cible d'avant.
local function rendu(v) return issecretvalue(v) or v ~= nil end
B.Rendu = rendu
function B.Sante(u) local v, m = UnitHealth(u), UnitHealthMax(u) if rendu(v) and rendu(m) then return v, m end return 1, 1, true end
function B.Part(u, courbe, defaut) local p = UnitHealthPercent(u, true, courbe) if rendu(p) then return p end return defaut end
function B.EcritPart(t, forme, u) local p = UnitHealthPercent(u, true, CurveConstants.ScaleTo100) if rendu(p) then t:SetFormattedText(forme, p) else t:SetText("") end end
function B.MajBouclier(c, u, mort)
  local v, _, m = UnitGetTotalAbsorbs(u), B.Sante(u)
  if not rendu(v) then v = 0 end
  c.bouclier:SetMinMaxValues(0, m)
  c.bouclier:SetValue(v, c.saute and Enum.StatusBarInterpolation.Immediate or Enum.StatusBarInterpolation.ExponentialEaseOut) -- saute : autre personne dans ce cadre
  c.bouclier:SetAlpha(mort and 0 or 1)
  -- Zéro donne un texte vide : le nombre n'apparaît qu'avec un bouclier, sans que l'addon lise la valeur.
  if c.abs then c.abs:SetText(mort and "" or C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(v), "+ ")) end
end
-- Ombre douce sous un texte posé sur un lieu : pas de panneau, seulement de quoi lire.
function B.Nuit(p, l, h, x, y, a)
  local t = p:CreateTexture(nil, "BACKGROUND", nil, -7)
  t:SetTexture(B.IMG .. "nuit") t:SetSize(l, h) t:SetPoint("TOPLEFT", x or 0, y or 0) t:SetVertexColor(.014, .02, .03, a or .8)
  return t
end
-- Découpe des images de « p ». « carre » : icône à deux coins coupés ; sinon lamelle.
function B.Masque(p, carre, ...)
  local m = p:CreateMaskTexture()
  if carre then B.ImageMasque(m, B.ImagePiece("masque"), CLAMP, CLAMP) else B.Suit(p, function(n) B.ImageMasque(m, B.ImageLame(p.miroir, n), CLAMP, CLAMP) end) end
  m:SetAllPoints(p)
  for _, t in ipairs({ ... }) do B.Decoupe(t, m) end
  return m
end
-- Barre en lamelle. Une seconde découpe suit le bout du remplissage : il reste oblique, sans jamais lire la valeur.
local function bout(b, t, ...)
  local m = b:CreateMaskTexture()
  m:SetPoint("TOPRIGHT", t, "TOPRIGHT")
  m:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
  -- À chaque changement de largeur, même sans changer d'image : sinon une barre qui s'élargit reste cachée en partie.
  local image
  local function regle(_, l, h)
    l, h = l or b:GetWidth(), h or b:GetHeight()
    m:SetWidth(l + 2 * h + 1)
    local n = B.ImageLame(b.miroir, B.Proportion(l + 2 * h + 1, h))
    if n ~= image then image = n B.ImageMasque(m, n, CLAMP, CLAMP) end
  end
  b:HookScript("OnSizeChanged", regle) regle()
  B.Decoupe(t, m)
  for _, x in ipairs({ ... }) do B.Decoupe(x, m) end
  return m
end
-- Filet de contour, pour les thèmes qui en portent un.
function B.Filet(p)
  if not B.theme.bord then return end
  local f = CreateFrame("Frame", nil, p) f:SetPoint("TOPLEFT", -1, 1) f:SetPoint("BOTTOMRIGHT", 1, -1) f:SetFrameLevel(p:GetFrameLevel() + 3)
  B.Bord(f, 3, 1, 1, 1, .26)
end
function B.BarreRonde(p, c, _, reflet)
  local b = B.Barre(p, c)
  b.fond = B.Lamelle(b, .02, .03, .04, .62)
  local t = b:GetStatusBarTexture()
  b.masque = B.Masque(b, false, t)
  b.bout = bout(b, t)
  if reflet then
    b.reflet = b:CreateTexture(nil, "ARTWORK", nil, 3)
    b.reflet:SetTexture(B.IMG .. "eclat")
    b.reflet:SetBlendMode("ADD")
    b.reflet:SetPoint("TOPRIGHT", t, "TOPRIGHT")
    b.reflet:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
    b.reflet:SetWidth(reflet)
    b.reflet:SetVertexColor(1, 1, 1, .42 * math.min(1, B.LUEUR))
    if reflet >= 34 then B.Filet(b) end
    B.Decoupe(b.reflet, b.masque)
    B.Decoupe(b.reflet, b.bout)
  end
  return b
end
-- Traînée : la part de vie perdue reste claire un instant, puis fond. Le jeu anime, l'addon ne lit rien.
function B.Trainee(b)
  local t = B.Barre(b:GetParent(), { 1, .86, .78 })
  t:SetAllPoints(b)
  t:SetFrameLevel(math.max(1, b:GetFrameLevel() - 1))
  B.Decoupe(t:GetStatusBarTexture(), b.masque)
  t:SetAlpha(.8)
  b.fond:Hide()
  local f = b:GetParent():CreateTexture(nil, "BACKGROUND", nil, 2)
  f:SetAllPoints(b)
  B.Suit(b, function(n) f:SetTexture(B.ImageLame(b.miroir, n)) end)
  f:SetVertexColor(.02, .03, .04, .7)
  b.trainee = t
end
function B.Vie(b, v, m, u)
  local t = b.trainee
  -- Une autre personne dans ce cadre n'a rien perdu : pas de traînée, et celle en attente est oubliée.
  local qui if u then qui = UnitGUID(u) end -- peut être secret : jamais testé
  -- « neuf » : le cadre vient de changer de personne, même quand le jeu cache son identifiant.
  if b.neuf or B.Connu(qui) and qui ~= b.qui then
    b.neuf = nil
    b.qui, b.tour = B.Connu(qui) and qui or nil, (b.tour or 0) + 1
    b:SetMinMaxValues(0, m) b:SetValue(v)
    if t then t:SetMinMaxValues(0, m) t:SetValue(v) end
    return
  end
  b:SetMinMaxValues(0, m)
  b:SetValue(v, Enum.StatusBarInterpolation.ExponentialEaseOut)
  if not t then return end
  t:SetMinMaxValues(0, m)
  local tour = b.tour
  C_Timer.After(.3, function() if tour ~= b.tour then return end t:SetValue(v, Enum.StatusBarInterpolation.ExponentialEaseOut) end)
end

-- Éclat de lumière qui traverse une forme, une fois.
function B.Reflet(p, l, h, masque)
  local t = B.Lumiere(p, "rayon", h * 5, h * 1.6, { 1, 1, 1 }, .55, "OVERLAY", 5)
  t:SetAlpha(0)
  if masque then B.Decoupe(t, masque) end
  return function(duree) B.Tween(t, "m_x", 0, 1, duree or .55, function(_, v) t:SetPoint("CENTER", p, "LEFT", -h * 2 + (p:GetWidth() + h * 4) * v, 0) t:SetAlpha(math.sin(v * math.pi) * .55) end, 0, B.Douce) end
end
-- Survol : la lumière entre par la gauche.
local function voile(b, v) b.voile:SetAlpha(v * (b.force or .3)) b.voile:SetWidth(math.max(1, b:GetWidth() * (.35 + .65 * v))) if b.tranche then b.tranche:SetAlpha(v) end end
function B.Survol(b, _, force)
  b.force = (force or .16) * 1.3
  b.voile = b:CreateTexture(nil, "BACKGROUND", nil, 3)
  b.voile:SetTexture(B.IMG .. "fuite")
  b.voile:SetVertexColor(.86, .92, .95)
  b.voile:SetPoint("TOPLEFT") b.voile:SetPoint("BOTTOMLEFT")
  b.voile:SetAlpha(0)
  B.Masque(b, false, b.voile)
  b:HookScript("OnEnter", function()
    B.Anime(b, "m_v", 1, 16, voile)
    -- Un nom coupé se lit en entier au survol.
    local c = b.t and b.t.IsTruncated and b.t:IsTruncated()
    if B.Connu(c) and c then b.long = true GameTooltip:SetOwner(b, "ANCHOR_TOPLEFT") GameTooltip:SetText(b.t:GetText(), 1, 1, 1) GameTooltip:Show() end
  end)
  b:HookScript("OnLeave", function() B.Anime(b, "m_v", 0, 8, voile) if b.long then b.long = nil GameTooltip:Hide() end end)
end
function B.Allume(b, v) B.Anime(b, "m_v", v, v > 0 and 16 or 8, voile) end

function B.Bouton(p, l, h, s, action, principal)
  local G = B.GLACE
  local b = CreateFrame("Button", nil, p)
  b:SetSize(l, h)
  local corps = CreateFrame("Frame", nil, b)
  corps:SetSize(l, h)
  corps:SetPoint("CENTER")
  b:HookScript("OnSizeChanged", function(_, w, x) corps:SetSize(w, x) end)
  local fond = B.Lamelle(corps, 1, 1, 1, .08)
  local v = B.Lamelle(corps, 1, 1, 1, 1, "BACKGROUND", 2)
  v:SetAlpha(0)
  local passe = B.Reflet(corps, l, h, B.Masque(corps))
  b.t = B.Texte(corps, 16, "CENTER")
  b.t:SetPoint("CENTER")
  b.t:SetText(s)
  function b.Peint()
    if principal and not b.eteint then
      fond:SetVertexColor(G[1], G[2], G[3], .96)
      b.t:SetTextColor(.02, .06, .08, 1) b.t:SetShadowColor(0, 0, 0, 0)
    else
      fond:SetVertexColor(.15, .2, .24, b.eteint and .5 or .74) -- fond sombre : le bouton reste lisible sur un décor clair
      b.t:SetTextColor(1, 1, 1, b.eteint and .55 or 1) b.t:SetShadowColor(0, 0, 0, .6)
    end
  end
  local function lueur(_, x) v:SetAlpha(x) end
  local function presse(_, x) corps:SetScale(1 - .05 * x) end
  b:SetScript("OnEnter", function() if not b.eteint then B.Anime(b, "m_l", principal and .3 or .14, 16, lueur) passe() end end)
  b:SetScript("OnLeave", function() B.Anime(b, "m_l", 0, 9, lueur) B.Ressort(b, "m_p", 0, presse) end)
  b:SetScript("OnMouseDown", function() if not b.eteint then B.Anime(b, "m_p", 1, 34, presse) end end)
  b:SetScript("OnMouseUp", function() B.Ressort(b, "m_p", 0, presse, 420, 16) end)
  b:SetScript("OnClick", function(...) if not b.eteint then action(...) end end)
  b.Peint()
  return b
end

-- Onglets : du texte, et une lame de lumière qui glisse dessous en s'étirant.
function B.Segments(p, noms, action, taille, ecart)
  local s = CreateFrame("Frame", nil, p)
  taille = taille or 16
  local h = taille + 16
  local lame = CreateFrame("Frame", nil, s)
  lame:SetSize(40, 3)
  local trait = B.Lamelle(lame, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1)
  local halo = B.Lumiere(s, "lueur", 40, 40, B.GLACE, .34, "BACKGROUND")
  halo:SetPoint("CENTER", lame, "CENTER")
  local bs, x = {}, 0
  s.boutons = bs
  for i, n in ipairs(noms) do
    local b = CreateFrame("Button", nil, s)
    b.t = B.Texte(b, taille, "CENTER")
    b.t:SetPoint("CENTER")
    b.t:SetText(n)
    b.large = math.max(24, (b.t:GetStringWidth() or 60) + 4)
    b.x = x
    b:SetSize(b.large, h)
    b:SetPoint("LEFT", x, 0)
    x = x + b.large + (ecart or 26)
    b.c = 0
    local function teinte(_, v) local k = .72 + .28 * v b.t:SetTextColor(k, k + .03 * (1 - v), k + .05 * (1 - v)) end
    b.Teinte = teinte
    b:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) s.Va(i) end)
    b:SetScript("OnEnter", function() B.Anime(b, "m_t", 1, 16, teinte) end)
    b:SetScript("OnLeave", function() B.Anime(b, "m_t", s.choisi == i and 1 or 0, 9, teinte) end)
    bs[i] = b
  end
  s:SetSize(math.max(1, x - (ecart or 26)), h)
  -- Le bord d'attaque part avant le bord de fuite : la lame s'étire puis se ramasse.
  local function pose() local g, d = math.min(s.m_g, s.m_d), math.max(s.m_g, s.m_d) lame:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", g, 0) lame:SetSize(math.max(2, d - g), 3) halo:SetSize(math.max(2, d - g) * 1.5, 34) end
  function s.Va(i, muet)
    local avant = s.choisi
    s.choisi = i
    for k, b in ipairs(bs) do B.Anime(b, "m_t", k == i and 1 or 0, 14, b.Teinte) end
    local g, d = bs[i].x, bs[i].x + bs[i].large
    if not s.m_g then s.m_g, s.m_d = g, d pose() end
    local droite = not avant or i >= avant
    B.Anime(s, "m_g", g, droite and 11 or 24, pose) B.Anime(s, "m_d", d, droite and 24 or 11, pose)
    if not muet then action(i) end
  end
  s.boutons = bs
  function s.Teinte(c) trait:SetVertexColor(c[1], c[2], c[3]) halo:SetVertexColor(c[1], c[2], c[3], .34) end
  return s
end

-- Liste à défilement fluide. « cree(ligne) » fabrique une ligne, « pose(ligne, donnee, rang) » la remplit.
-- « penche » : les lignes descendent en suivant la coupe des lamelles. « droit » : même mouvement, départs alignés pour lire vite.
function B.Liste(p, l, h, haut, cree, pose, colonnes, ecart, penche)
  local s = CreateFrame("Frame", nil, p)
  colonnes, ecart = colonnes or 1, ecart or 0
  local pente = penche == true and B.PENTE or 0
  s:SetSize(l, h)
  s:SetClipsChildren(true)
  s:EnableMouseWheel(true)
  s.y, s.but, s.donnees, s.depuis = 0, 0, {}, 0
  local pas, large = haut + ecart, (l - 10 - h * pente - (colonnes - 1) * ecart) / colonnes
  local rangs, premier = {}, nil
  for i = 1, (math.ceil(h / pas) + 1) * colonnes do
    local r = CreateFrame("Button", nil, s)
    r:SetSize(large, haut)
    r.large = large
    cree(r)
    rangs[i] = r
  end
  local rail = CreateFrame("Frame", nil, s)
  rail:SetSize(2, 24)
  local curseur = B.Aplat(rail, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1, "OVERLAY")
  curseur:SetAlpha(0)
  local function max() return math.max(0, math.ceil(#s.donnees / colonnes) * pas - ecart - h) end
  local function dessine(force)
    -- Une liste courte garde son bord gauche en bas : elle ne flotte pas loin du titre.
    local bas = math.min(h, math.ceil(#s.donnees / colonnes) * pas - ecart)
    local p0, t = math.floor(s.y / pas), GetTime() - s.depuis
    for i, r in ipairs(rangs) do
      local k = p0 * colonnes + i
      local d = s.donnees[k]
      if force or premier ~= p0 then
        -- La ligne sous la souris change de contenu en défilant : cachée puis montrée, elle fait relire l'infobulle au jeu.
        if not force and r:IsShown() and r:IsMouseOver() then r:Hide() end
        r.donnee = d r:SetShown(d ~= nil) if d ~= nil then pose(r, d, k) end
      end
      if d ~= nil then
        local c, li = (i - 1) % colonnes, math.floor((k - 1) / colonnes)
        -- À l'ouverture, les lignes entrent en cascade depuis la droite.
        local e = B.Sortie((t - math.min(.09, (li - p0) * .008 + c * .012)) / .2)
        local y = li * pas - s.y
        local bord = math.max(0, math.min(1, (y + haut) / haut, (h - y) / haut))
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", s, "TOPLEFT", c * (large + ecart) + (bas - y - haut) * pente + 36 * (1 - e), -y)
        r:SetAlpha(e * bord * (r.opacite or 1))
      end
    end
    premier = p0
    local m = max()
    if m > 0 then
      local hc = math.max(24, h * h / (h + m))
      rail:SetSize(2, hc)
      rail:ClearAllPoints()
      rail:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, -(h - hc) * (s.y / m))
    end
  end
  local vu = 0
  s:SetScript("OnUpdate", B.Garde("liste", function(_, dt)
    s.but = math.max(0, math.min(max(), s.but))
    local bouge = math.abs(s.y - s.but) > .2
    s.y = bouge and B.Vers(s.y, s.but, dt, 14) or s.but
    vu = B.Vers(vu, not penche and max() > 0 and (bouge or s:IsMouseOver()) and .28 or 0, dt, 8)
    curseur:SetAlpha(vu)
    if bouge or GetTime() - s.depuis < 1.6 or s.sale then dessine(s.sale) s.sale = false end
  end))
  s.Roule = function(_, sens) if B.LachePrise then B.LachePrise() end s.but = s.but - sens * pas * 2 end
  s:SetScript("OnMouseWheel", s.Roule)
  -- « neuf » : nouvelle liste, on remonte en haut et les lignes se redéposent.
  function s.Donne(d, neuf)
    s.donnees = d
    if neuf then s.y, s.but, s.depuis = 0, 0, GetTime() + (type(neuf) == "number" and neuf or 0) end
    s.sale = true
    dessine(true)
  end
  s.rangs = rangs
  return s
end

-- Champ de recherche : une ligne, qui s'allume quand on écrit.
-- Sans majuscule ni accent : « epee » trouve « Épée ».
local PLI = { ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["à"] = "a", ["â"] = "a", ["À"] = "a", ["Â"] = "a", ["î"] = "i", ["ï"] = "i", ["Î"] = "i", ["ô"] = "o", ["Ô"] = "o", ["û"] = "u", ["ù"] = "u", ["ü"] = "u", ["Û"] = "u", ["ç"] = "c", ["Ç"] = "c", ["œ"] = "oe", ["Œ"] = "oe", ["’"] = "'" }
function B.Pli(s) return ((s or ""):gsub("[\194-\244][\128-\191]*", PLI):gsub("[A-Z]", string.lower)) end
function B.Recherche(p, l, action, invite)
  local e = CreateFrame("EditBox", nil, p)
  e:SetSize(l, 30)
  e:SetAutoFocus(false)
  e:SetFont(B.POLICE, 16 * B.CORPS, "") B.SuitTexte(e)
  e:SetTextInsets(2, 12, 0, 0)
  local trait = B.Aplat(e, .6, .72, .8, .3) trait:ClearAllPoints() trait:SetPoint("BOTTOMLEFT") trait:SetPoint("BOTTOMRIGHT") trait:SetHeight(1)
  local vif = CreateFrame("Frame", nil, e) vif:SetPoint("BOTTOMLEFT") vif:SetSize(1, 3) B.Lamelle(vif, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) vif:SetAlpha(0)
  local a = B.Texte(e, 16, "LEFT")
  a:SetPoint("LEFT", 2, 0) e.guide = a
  a:SetText(invite or "Rechercher")
  a:SetTextColor(.78, .85, .89)
  local function allume(_, v) vif:SetWidth(math.max(2, e:GetWidth() * v)) vif:SetAlpha(math.min(1, v * 3)) end
  e:SetScript("OnEditFocusGained", function() B.Anime(e, "m_f", 1, 12, allume) end)
  e:SetScript("OnEditFocusLost", function() B.Anime(e, "m_f", 0, 12, allume) end)
  e:SetScript("OnTextChanged", function(s) local t = s:GetText() or "" a:SetShown(t == "") action(t:lower()) end)
  e:SetScript("OnEscapePressed", function(s) s:SetText("") s:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(s) s:ClearFocus() end)
  return e
end

-- Couleurs de qualité du jeu, éclaircies : le bleu et le violet d'origine sont illisibles sur fond sombre.
function B.Qualite(q)
  local c = ITEM_QUALITY_COLORS[q or 1] or ITEM_QUALITY_COLORS[1]
  return .4 + c.r * .6, .4 + c.g * .6, .4 + c.b * .6
end
-- Case d'objet. Avec une largeur et une hauteur : tuile oblique ; avec un seul côté : carré à deux coins coupés.
-- La rareté est une lueur au pied de l'objet, pas un cadre de couleur.
function B.Case(p, l, h)
  local c = CreateFrame("Frame", nil, p)
  local oblique = h ~= nil
  h = h or l
  c:SetSize(l, h)
  c.fond = oblique and B.Lamelle(c, .6, .75, .85, .1) or B.Carte(c, 8, .6, .75, .85, .1)
  c.i = c:CreateTexture(nil, "ARTWORK")
  c.i:SetAllPoints()
  local y = .08 + (1 - h / l) * .42
  c.i:SetTexCoord(.08, .92, y, 1 - y)
  c.m = B.Masque(c, not oblique, c.i)
  c.g = B.Lumiere(c, "eclat", l, h, { 1, 1, 1 }, 1, "ARTWORK", 2)
  c.g:SetTexture(B.BLANC)
  c.g:ClearAllPoints() c.g:SetPoint("BOTTOMLEFT") c.g:SetPoint("BOTTOMRIGHT") c.g:SetHeight(h * .55)
  B.Decoupe(c.g, c.m)
  c.g:Hide()
  c.b = c:CreateTexture(nil, "OVERLAY", nil, 1)
  c.b:SetTexture(B.BLANC)
  c.b:SetPoint("BOTTOMLEFT") c.b:SetPoint("BOTTOMRIGHT") c.b:SetHeight(math.max(2, h * .06))
  B.Decoupe(c.b, c.m)
  -- Le nombre se lit sur une plaque sombre, même posé sur une icône claire.
  c.pq = c:CreateTexture(nil, "OVERLAY", nil, 0) c.pq:SetTexture(B.IMG .. "fuite") c.pq:SetTexCoord(1, 0, 0, 1) c.pq:SetPoint("BOTTOMRIGHT") c.pq:SetSize(l * .7, 20) c.pq:SetVertexColor(.01, .015, .02, .9) B.Decoupe(c.pq, c.m) c.pq:Hide()
  c.nb = B.Texte(c, 15, "RIGHT", "SemiBold")
  c.nb:SetPoint("BOTTOMRIGHT", oblique and -h * B.PENTE - 1 or -3, 3)
  -- « Calme » : icônes atténuées dans les grandes grilles, pleine couleur au survol.
  function c.Eveil(v) if c.calme then v = math.max(0, math.min(1, v)) c.i:SetDesaturation((c.eteint or c.gris_) and 1 or c.calme * (1 - v)) local k = (.86 + .14 * v) * (c.sombre_ or 1) local r = c.etat_ == "jamais" and .5 or 1 c.i:SetVertexColor(k, k * r, k * r) end end
  function c.Met(image, qualite, nb)
    if c.etat_ then B.MarqueObjet(c) end
    c.i:SetTexture(image)
    c.i:SetAlpha(image and 1 or 0)
    c.nb:SetText(nb and nb > 1 and nb or "") c.pq:SetShown(nb and nb > 1 or false)
    local r, g, b = B.Qualite(qualite)
    local rare = image and qualite and qualite > 1
    c.b:SetVertexColor(r, g, b, 1) c.b:SetAlpha(rare and 1 or 0)
    c.g:SetGradient("VERTICAL", CreateColor(r, g, b, .5), CreateColor(r, g, b, 0)) c.g:SetShown(rare and true or false)
  end
  return c
end

-- Marque posée sur un objet, à lire sans ouvrir l'infobulle :
--   jamais  : croix rouge, la classe ou la race ne pourra pas s'en servir ;
--   niveau  : le niveau requis, en ambre ;
--   bloque  : cadenas ambre, il manque une compétence, un métier ou une réputation ;
--   connu   : coche, recette déjà apprise ;
--   quete   : point d'exclamation doré, l'objet donne une quête.
-- « c » est une case d'objet, ou tout cadre dont l'icône s'appelle « i ».
B.AMBRE = { 1, .74, .36 }
function B.MarqueObjet(c, etat, valeur)
  if etat and not B.db.marquesObjets then etat = nil end
  if not etat and not c.etat_ then return end
  local m = c.marque_
  if not m then
    m = CreateFrame("Frame", nil, c) m:SetAllPoints(c.i) c.marque_ = m
    local l = math.max(20, math.min(c:GetHeight() or 50, c.i:GetHeight() > 0 and c.i:GetHeight() or 50))
    m.voile = B.Image(m, "x", l * .94, "ARTWORK") m.voile:SetPoint("CENTER", 0, -1) m.voile:SetVertexColor(.05, .01, .01, .9)
    m.x = B.Image(m, "x", l * .86, "OVERLAY") m.x:SetPoint("CENTER") m.x:SetVertexColor(B.ROUGE[1], B.ROUGE[2], B.ROUGE[3])
    m.pq = B.Carte(m, 6, .02, .028, .04, .9, "ARTWORK", 2) m.pq:ClearAllPoints() m.pq:SetPoint("TOPLEFT", 1, -1)
    m.coin = B.Image(m, "check", l * .26, "OVERLAY") m.coin:SetPoint("CENTER", m.pq, "CENTER")
    m.n = B.Texte(m, l > 40 and 14 or 12, "CENTER", "SemiBold") m.n:SetPoint("CENTER", m.pq, "CENTER", 0, 0)
    m.l_ = l
  end
  c.etat_ = etat
  -- Objet inutile à ce personnage : gris et sombre. Objet pour plus tard : à peine assombri.
  c.gris_ = etat == "jamais" or etat == "connu" or nil
  c.sombre_ = etat == "jamais" and .75 or etat == "connu" and .55 or (etat == "niveau" or etat == "bloque") and .72 or nil
  if c.calme then c.Eveil(0) else local k, r = c.sombre_ or 1, etat == "jamais" and .5 or 1 c.i:SetDesaturation(c.gris_ and 1 or 0) c.i:SetVertexColor(k, k * r, k * r) end
  m:SetShown(etat ~= nil)
  if not etat then return end
  local jamais, texte = etat == "jamais", etat == "niveau" and tostring(valeur) or etat == "quete" and "!" or nil
  m.voile:SetShown(jamais) m.x:SetShown(jamais)
  m.pq:SetShown(not jamais) m.coin:SetShown(not jamais and not texte) m.n:SetShown(texte ~= nil)
  if jamais then return end
  local t = etat == "connu" and { .62, .9, .7 } or etat == "quete" and { 1, .86, .3 } or B.AMBRE
  m.pq:SetSize(texte and #texte > 1 and m.l_ * .46 or m.l_ * .36, m.l_ * .36)
  if texte then m.n:SetText(texte) m.n:SetTextColor(t[1], t[2], t[3]) else m.coin:SetTexture(B.IMG .. (etat == "connu" and "check" or "cadenas")) m.coin:SetVertexColor(t[1], t[2], t[3]) end
end

-- Zone de texte à défilement.
function B.Zone(p, l, h)
  local z = CreateFrame("ScrollFrame", nil, p)
  z:SetSize(l, h)
  z.c = CreateFrame("Frame", nil, z)
  z.c:SetSize(l, h)
  z:SetScrollChild(z.c)
  z:EnableMouseWheel(true)
  z.y, z.but, z.max = 0, 0, 0
  -- Quand il reste à lire plus bas, un trait à droite le dit.
  local rail = CreateFrame("Frame", nil, p) rail:SetSize(2, 24)
  local curseur = B.Aplat(rail, B.GLACE[1], B.GLACE[2], B.GLACE[3], .5, "OVERLAY")
  local function place() local t = h * h / (h + z.max) rail:SetHeight(t) rail:ClearAllPoints() rail:SetPoint("TOPRIGHT", z, "TOPRIGHT", 12, -(h - t) * (z.max > 0 and z.y / z.max or 0)) end
  function z.Hauteur(v)
    z.c:SetHeight(math.max(1, v)) z.max = math.max(0, v - h) rail:SetShown(z.max > 1)
    -- Un défilement encore en route irait à son ancien but, hors du nouveau contenu : il repart vers la nouvelle fin.
    if z.max < math.max(z.y, z.but) then z.but = z.max z.y = math.min(z.y, z.max) z:SetVerticalScroll(z.y) B.Anime(z, "y", z.but, 14, function(_, v) z:SetVerticalScroll(v) place() end) end
    place()
  end
  function z.Fenetre(l, v) h = v z:SetSize(l, v) z.c:SetWidth(l) end
  function z.Haut() z.y, z.but = 0, 0 z:SetVerticalScroll(0) B.Anime(z, "y", 0, 14, function(_, v) z:SetVerticalScroll(v) place() end) place() end
  rail:Hide()
  z:SetScript("OnMouseWheel", function(_, s) z.but = math.max(0, math.min(z.max, z.but - s * 60)) B.Anime(z, "y", z.but, 14, function(_, v) z:SetVerticalScroll(v) place() end) end)
  return z
end
-- Lien discret vers la fenêtre d'origine : rien de ce que le jeu propose n'est perdu.
function B.Origine(f, bouton)
  if not bouton then return end
  local b = CreateFrame("Button", nil, f)
  b:SetSize(130, 24)
  b:SetPoint("BOTTOMLEFT", 212, 40)
  local t = B.Texte(b, 15, "LEFT")
  t:SetPoint("LEFT")
  t:SetText("Fenêtre d'origine")
  t:SetTextColor(.78, .85, .89)
  b:SetScript("OnEnter", function() t:SetTextColor(1, 1, 1) B.Prise(b, { type1 = "click", clickbutton = bouton, sort = function() t:SetTextColor(.78, .85, .89) end, clic = function() f.temoin:Hide() end }) end)
  b:SetScript("OnLeave", function() if InCombatLockdown() then t:SetTextColor(.78, .85, .89) end end)
end
function B.Argent(n) return C_CurrencyInfo.GetCoinTextureString(n or 0) end
-- Un nombre qui monte jusqu'à sa valeur. Le texte du jeu reprend la main à la fin.
function B.Compte(t, texte, duree)
  t.fin = texte
  local n = B.Connu(texte) and tonumber((tostring(texte):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%D", "")))
  if not n or n < 10 or tostring(texte):find("[%%.,]%d*%s*%%?$") then t:SetText(texte) return end
  B.Tween(t, "m_n", 0, 1, duree or .9, function(_, v) t:SetText(v >= 1 and t.fin or BreakUpLargeNumbers(math.floor(n * v))) end, .1)
end

-- Un seul bouton sécurisé, posé sous la souris hors combat : lancer un sort du grimoire, utiliser un bijou équipé.
-- Placé en coordonnées d'écran, jamais accroché à une fenêtre : elle resterait sinon bloquée en combat.
local prise
-- Une page qui change de contenu sous la souris : le bouton posé sur l'ancien contenu est retiré.
function B.VerifiePrise() if prise and prise.o and prise.o.juste and not prise.o.juste() then B.LachePrise() end end
function B.LachePrise()
  if not prise or not prise.o or InCombatLockdown() then return end
  local o = prise.o
  prise.o = nil
  prise:Hide()
  prise:ClearAllPoints()
  if o.sort then o.sort() end
end
function B.Prise(cadre, o)
  if InCombatLockdown() then return end
  -- Page en train de disparaître, souris encore dessus : le bouton y resterait posé, invisible, et lancerait son sort au clic suivant.
  local p = cadre
  while p do local t = rawget(p, "temoin") if t and not t:IsShown() then return end p = p:GetParent() end
  if not prise then
    prise = CreateFrame("Button", "BIGILUAPrise", UIParent, "SecureActionButtonTemplate")
    prise:SetFrameStrata("TOOLTIP")
    prise:RegisterForClicks("AnyUp")
    prise:RegisterForDrag("LeftButton")
    prise:SetAttribute("useOnKeyDown", false)
    prise:EnableMouseWheel(true)
    prise:SetScript("OnEnter", function() if prise.o and prise.o.entre then prise.o.entre() end end)
    prise:SetScript("OnLeave", function() B.LachePrise() end)
    prise:SetScript("OnDragStart", function() if prise.o and prise.o.glisse then prise.o.glisse() end end)
    prise:SetScript("OnReceiveDrag", function() if prise.o and prise.o.recoit then prise.o.recoit() end end)
    prise:SetScript("PreClick", function(_, b)
      if InCombatLockdown() then return end
      -- Un enchantement, une huile ou une pierre attend sa cible : seul le bouton sûr a le droit de la lui donner.
      if prise.o and prise.o.cible then prise.vise = b == "LeftButton" and SpellIsTargeting() prise:SetAttribute("type1", prise.vise and "item" or prise.o.type1) else prise.vise = nil end
      if not (prise.o and prise.o.juste) or prise.o.juste() then return end
      prise:SetAttribute("type1", nil) prise:SetAttribute("type2", nil) B.LachePrise()
    end)
    prise:SetScript("PostClick", function(_, b) if prise.o and prise.o.clic and not prise.vise then prise.o.clic(b) end end)
    prise:SetScript("OnMouseWheel", function(_, s) local r = prise.o and prise.o.roule if r then r(nil, s) end end)
    prise:RegisterEvent("PLAYER_REGEN_DISABLED")
    prise:SetScript("OnEvent", function() B.LachePrise() end)
  end
  B.LachePrise()
  local e = cadre:GetEffectiveScale() / UIParent:GetEffectiveScale()
  prise.o = o
  for _, k in ipairs({ "type1", "type2", "spell", "item", "clickbutton", "macrotext", "toy" }) do prise:SetAttribute(k, o[k]) end
  prise:SetSize(cadre:GetWidth() * e, cadre:GetHeight() * e)
  prise:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (cadre:GetLeft() or 0) * e, (cadre:GetBottom() or 0) * e)
  prise:Show()
  return true
end

-- Scènes --------------------------------------------------------------------
B.fenetres = {}
local decor
local ORDRE = { "perso", "grimoire", "talents", "journal", "guides", "carte", "metiers", "groupes", "social", "collections" }
local NOMS = { "Personnage", "Grimoire", "Talents", "Quêtes", "Guides", "Carte", "Métiers", "Groupes", "Social", "Collections" }
-- Décor commun aux écrans plein format : assombrissement, particules et barre de navigation.
local function construitDecor()
  local r = B.Racine("BIGILUADecor")
  decor = CreateFrame("Frame", nil, r)
  decor:SetAllPoints(r)
  decor:SetFrameStrata("HIGH")
  decor:SetFrameLevel(1)
  decor:Hide()
  -- Une page arrête la souris : sans cela, un clic à côté d'un bouton touche les lames masquées dessous, et la souris survole le monde.
  -- La minicarte reste utilisable. En combat, rien n'est retenu : les lames servent.
  local murs = {}
  for i = 1, 4 do
    local m = CreateFrame("Frame", nil, decor)
    m:SetFrameLevel(1) m:EnableMouse(true) m:Hide()
    -- Un sort ou un objet tenu, lâché dans le vide, retourne à sa place.
    local function lache() if GetCursorInfo() then ClearCursor() end end
    m:SetScript("OnMouseUp", lache) m:SetScript("OnReceiveDrag", lache)
    murs[i] = m
  end
  decor.murs = murs
  function decor.Murs()
    local scene
    for _, f in pairs(B.fenetres) do if f.o.scene and f.temoin:IsShown() then scene = f.o.scene end end
    for _, m in ipairs(murs) do m:Hide() end
    if not scene or InCombatLockdown() then return end
    local l, h = decor:GetWidth(), decor:GetHeight()
    local function mur(i, g, b, d, t) if d - g > 1 and t - b > 1 then murs[i]:ClearAllPoints() murs[i]:SetPoint("BOTTOMLEFT", g, b) murs[i]:SetSize(d - g, t - b) murs[i]:Show() end end
    -- Page à côté du monde (marchand, courrier…) : seule la place des lames est couverte.
    if scene == "cote" then mur(1, l / 2 - 560, 0, l / 2 + 560, 170) return end
    local k = Minimap and Minimap:IsVisible() and B.Connu(Minimap:GetLeft()) and Minimap:GetEffectiveScale() / decor:GetEffectiveScale()
    if not k then mur(1, 0, 0, l, h) return end
    local g, d = math.max(0, Minimap:GetLeft() * k - 60), math.min(l, Minimap:GetRight() * k + 60)
    local b, t = math.max(0, Minimap:GetBottom() * k - 60), math.min(h, Minimap:GetTop() * k + 60)
    mur(1, 0, 0, g, h) mur(2, d, 0, l, h) mur(3, g, 0, d, b) mur(4, g, t, d, h)
  end
  local veille = CreateFrame("Frame") veille:RegisterEvent("PLAYER_REGEN_DISABLED") veille:RegisterEvent("PLAYER_REGEN_ENABLED")
  veille:SetScript("OnEvent", B.Garde("murs", function(_, n) if n == "PLAYER_REGEN_DISABLED" then for _, m in ipairs(murs) do m:Hide() end else decor.Murs() end end))
  local ombres, feux = CreateFrame("Frame", nil, decor), CreateFrame("Frame", nil, decor)
  ombres:SetAllPoints() ombres:SetFrameLevel(5) feux:SetAllPoints() feux:SetFrameLevel(6)
  local voiles = {}
  for _, n in ipairs({ "voile", "cote", "coinbas" }) do
    local t = ombres:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(B.IMG .. n)
    t:SetVertexColor(.018, .024, .034)
    if n == "cote" then t:SetPoint("TOPLEFT") t:SetPoint("BOTTOMLEFT") t:SetWidth(1500) elseif n == "coinbas" then t:SetPoint("BOTTOMRIGHT") t:SetSize(1250, 1080) else t:SetAllPoints() end
    t:SetAlpha(0)
    t.v = 0
    voiles[n] = t
  end
  local aube = B.Lumiere(feux, "lueur", 1900, 1300, B.GLACE, .13, "BACKGROUND", 2)
  aube:SetPoint("CENTER", decor, "BOTTOMLEFT", 420, 260)
  decor.aube = aube
  local rayons = {}
  for i = 1, 2 do rayons[i] = B.Lumiere(feux, "rayon", i == 1 and 1500 or 700, 1200, B.GLACE, i == 1 and .2 or .12, "ARTWORK") rayons[i]:SetAlpha(0) end
  function decor.Eclair(sens)
    if not B.db.anims then return end
    for i, t in ipairs(rayons) do
      B.Tween(t, "m_x", 0, 1, i == 1 and .75 or 1, function(_, v) t:SetPoint("CENTER", decor, "CENTER", sens * (-1300 + 2600 * v), 0) t:SetAlpha(math.sin(v * math.pi) ^ 1.3 * (i == 1 and .22 or .14)) end, (i - 1) * .09, B.Douce)
    end
  end
  local paysage = B.Paysage(decor)
  -- Le paysage s'ouvre autour de la minicarte. Ce fond, sous elle, évite d'y voir le monde et les noms des joueurs. En combat il s'efface.
  local fond = CreateFrame("Frame", nil, decor) fond:SetFrameStrata("BACKGROUND") fond:SetFrameLevel(0) fond:SetAllPoints(decor)
  B.Aplat(fond, .02, .026, .036, 1) fond:SetAlpha(0)
  -- Navigation entre les huit écrans principaux.
  local nav = CreateFrame("Frame", nil, decor)
  nav:SetFrameLevel(60) -- au-dessus du voile de la carte
  nav:SetSize(1200, 40)
  nav:SetPoint("TOP", 0, -26)
  local cles, noms = {}, {}
  for i, k in ipairs(ORDRE) do if B.fenetres[k] then cles[#cles + 1] = k noms[#noms + 1] = NOMS[i] end end
  if #cles > 0 then
    decor.nav = B.Segments(nav, noms, function(i) B.fenetres[cles[i]].temoin:Show() end, 19, 34)
    decor.nav:SetPoint("CENTER")
  end
  decor.cles = cles
  local t, la = 0, 0
  function decor.Teinte(c) aube:SetVertexColor(c[1], c[2], c[3]) for _, r in ipairs(rayons) do r:SetVertexColor(c[1], c[2], c[3]) end if decor.nav then decor.nav.Teinte(c) end end
  decor:SetScript("OnUpdate", B.Garde("décor", function(_, dt)
    t = t + dt
    local combat, plein, cote, coin = InCombatLockdown(), 0, 0, 0
    for _, f in pairs(B.fenetres) do
      if f.temoin:IsShown() then
        if f.o.scene == "plein" then plein = combat and .5 or .95 elseif f.o.scene == "cote" then cote = combat and .5 or .96 end
        if f.o.cle == "sacs" then coin = combat and .7 or .96 end
      end
    end
    local reste = 0
    -- Voiles sombres sous les zones de texte : à gauche et sous les sacs.
    for n, v in pairs({ voile = math.max(plein, cote) * .04, cote = math.max(plein, cote) * .46, coinbas = coin * (plein + cote > 0 and .66 or 1) }) do
      local x = voiles[n]
      x.v = B.Vers(x.v, v, dt, v > x.v and 13 or 9)
      if x.v < .004 then x.v = 0 end
      x:SetAlpha(x.v)
      reste = math.max(reste, x.v)
    end
    la = B.Vers(la, math.max(plein, cote), dt, 9)
    if la < .004 then la = 0 end
    local s = la
    aube:SetAlpha(s * (.07 + .02 * math.sin(t * .7)))
    paysage(dt, math.min(1, s * 1.06)) fond:SetAlpha(math.max(0, math.min(1, (s - .5) * 2.2)))
    local n = decor.seule and 0 or s
    nav:SetAlpha(n) nav:SetShown(n > .02)
    if reste == 0 and s == 0 then decor:Hide() end
  end))
end
-- o : cle, titre, l, h, point, x, y, scene (« plein », « cote » ou rien), ouvre(f), ferme(f), maj(f)
function B.Fen(o)
  local r = B.Racine("BIGILUARacine_" .. o.cle, "tailleFenetres", "fen_" .. o.cle)
  if o.scene then o.l, o.h = 1920, 1080 end
  -- Témoin sans image : Échap le ferme tout de suite, le dessin s'efface ensuite.
  local j = CreateFrame("Frame", "BIGILUAFen_" .. o.cle, UIParent)
  j:Hide()
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAFen_" .. o.cle
  local a = CreateFrame("Frame", nil, r)
  a:SetSize(o.l, o.h)
  a:SetPoint(o.point or "CENTER", r, o.point or "CENTER", o.x or 0, o.y or 0)
  a:SetFrameStrata(o.scene and "HIGH" or "DIALOG")
  if o.scene then a:SetFrameLevel(10) else a:SetClampedToScreen(true) end
  -- Écran étroit : la scène est réduite pour tenir. Recalculé quand la résolution ou l'échelle change, fenêtre ouverte comprise.
  -- Une fenêtre agrandie s'arrête aux bords de l'écran.
  local function ajuste()
    local s
    if o.scene then s = math.min(1, r:GetWidth() / 1860)
    else s = math.min(1, (a.plafond or 5000) / a:GetHeight(), r:GetHeight() * .98 / a:GetHeight(), r:GetWidth() * .98 / a:GetWidth()) end
    a:SetScale(s > 0 and s or 1)
  end
  a.Ajuste = ajuste
  B.echelles[#B.echelles + 1] = ajuste
  local f = CreateFrame("Frame", nil, a)
  f:SetSize(o.l, o.h)
  f:SetPoint("CENTER")
  f:EnableMouse(not o.scene)
  f:SetAlpha(0)
  f:Hide()
  f.t, f.p, f.blocs, f.fin = 0, 0, {}, .4
  -- Bloc animé : décalage d'entrée propre, puis immobile. Un cadre déplacé à chaque image perd la souris un instant, et le clic avec :
  -- la profondeur au passage de la souris est laissée au paysage.
  function f.Bloc(l, h, point, x, y, e)
    local b = CreateFrame("Frame", nil, f)
    b:SetSize(l, h)
    e = e or {}
    -- Contenu affiché en 0,25 s ; le décor s'anime plus longtemps.
    b.point, b.x, b.y, b.dx, b.dy, b.delai, b.duree, b.vu = point, x, y, (e.dx or 0) * .5, (e.dy or 0) * .6, (e.delai or 0) * .25, math.min(.26, (e.duree or .55) * .5), 1
    b.x0, b.y0, b.coin, b.descend = x, y, e.coin, e.descend
    b:SetPoint(point, f, point, x, y)
    f.fin = math.max(f.fin, b.delai + b.duree)
    f.blocs[#f.blocs + 1] = b
    return b
  end
  -- Commandes du haut à droite : elles s'écartent de la minicarte, dont la taille et la place se règlent dans le jeu.
  -- « coin » : place à garder libre à droite du bloc. « descend » : contenu qui passe sous la minicarte, de ce nombre de pixels au plus.
  function f.Ecarte()
    local e, g, h = f:GetEffectiveScale(), f:GetLeft(), f:GetTop()
    local m = Minimap and Minimap:IsVisible() and Minimap:GetLeft() and Minimap:GetEffectiveScale() / e
    for _, b in ipairs(f.blocs) do if b.coin then
      b.x = b.x0
      if m and g and h then
        local gauche, haut, bas = Minimap:GetLeft() * m - g, h - Minimap:GetTop() * m, h - Minimap:GetBottom() * m
        local dessus, droite = -b.y, b.x0 + b:GetWidth()
        if gauche > 960 and dessus < bas + 20 and dessus + b:GetHeight() > haut - 20 then b.x = b.x0 - math.max(0, droite + b.coin + 40 - gauche) end
      end
    elseif b.descend then
      b.y = b.y0
      if m and g and h and b.x0 + b:GetWidth() > Minimap:GetLeft() * m - g and Minimap:GetTop() * m > h + b.y0 then
        b.y = b.y0 - math.min(b.descend, math.max(0, h - Minimap:GetBottom() * m + 14 + b.y0))
      end
    end end
  end
  -- Un bloc s'efface ou revient sans fermer la scène.
  function f.Montre(b, v) if b.but ~= v then b.but = v B.Anime(b, "vu", v and 1 or 0, 14, function() f.sale = true end) end end
  if o.scene then
    local bt = f.Bloc(1100, 90, "TOPLEFT", 118, -92, { dx = -70, duree = .6 })
    f.titre = B.Texte(bt, 60, "LEFT", "Light")
    f.titre:SetPoint("TOPLEFT")
    f.detail = B.Texte(bt, 18, "LEFT") f.detail:SetPoint("BOTTOMLEFT", f.titre, "BOTTOMRIGHT", 22, 11) f.detail:SetTextColor(.82, .88, .91)
    local x = CreateFrame("Button", nil, f)
    x:SetSize(80, 24)
    x:SetPoint("BOTTOMLEFT", 122, 40)
    x.t = B.Texte(x, 15, "LEFT") x.t:SetPoint("LEFT") x.t:SetText("Fermer") x.t:SetTextColor(.78, .85, .89)
    x:SetScript("OnEnter", function() x.t:SetTextColor(1, 1, 1) end)
    x:SetScript("OnLeave", function() x.t:SetTextColor(.78, .85, .89) end)
    x:SetScript("OnClick", function() j:Hide() end)
  else
    f.titre = B.Texte(f, 38, "LEFT", "Light")
    f.titre:SetPoint("TOPLEFT", 0, 0)
    local x = CreateFrame("Button", nil, f)
    x:SetSize(34, 34)
    x:SetPoint("TOPRIGHT", 0, -4)
    x.i = B.Image(x, "x", 18) x.i:SetPoint("CENTER") x.i:SetAlpha(.6)
    x:SetScript("OnEnter", function() B.Ressort(x, "m_r", 1, function(_, v) x.i:SetRotation(v * 1.5708) x.i:SetAlpha(.6 + .4 * math.min(1, math.max(0, v))) end) end)
    x:SetScript("OnLeave", function() B.Ressort(x, "m_r", 0, function(_, v) x.i:SetRotation(v * 1.5708) x.i:SetAlpha(.6 + .4 * math.min(1, math.max(0, v))) end) end)
    x:SetScript("OnClick", function() j:Hide() end)
    -- Le titre déplace la fenêtre ; clic droit : elle retourne à sa place.
    local t = CreateFrame("Button", nil, f)
    t:SetPoint("TOPLEFT")
    t:SetSize(o.l - 60, 44)
    t:RegisterForDrag("LeftButton")
    t:RegisterForClicks("RightButtonUp")
    local place = "fen_" .. o.cle
    local function pose() r:ClearAllPoints() local k = B.Facteur("tailleFenetres", place) local x, y = B.Decalage(place, k) r:SetPoint("BOTTOM", UIParent, "BOTTOM", x / k, y / k) end
    t:SetScript("OnDragStart", function()
      local x0, y0 = GetCursorPosition()
      local d, e = B.db.places[place] or { 0, 0 }, r:GetEffectiveScale() / B.Facteur("tailleFenetres", place)
      t:SetScript("OnUpdate", function() local x1, y1 = GetCursorPosition() B.db.places[place] = { d[1] + (x1 - x0) / e, d[2] + (y1 - y0) / e } pose() end)
    end)
    t:SetScript("OnDragStop", function() t:SetScript("OnUpdate", nil) end)
    function f.lache() t:SetScript("OnUpdate", nil) end
    t:SetScript("OnClick", function() B.db.places[place] = nil pose() end)
  end
  f.titre:SetText(o.titre)
  f:SetScript("OnUpdate", B.Garde("scène " .. o.titre, function(_, dt)
    local ouvert, vif = j:IsShown(), B.db.anims
    if ouvert then f.t = f.t + (vif and dt or 9) f.p = math.min(1, f.p + dt / .12) else f.p = math.max(0, f.p - dt / .09) end
    if not ouvert and f.p == 0 then f.t = 0 f:Hide() return end
    local bouge = f.t < f.fin + .05 or not ouvert or f.sale or f.p < 1
    if not bouge then return end
    f.sale = false
    local q = ouvert and 0 or 1 - f.p
    local glisse = ouvert and (f.sens or 0) * 80 * (1 - B.Sortie(f.t / .3)) or -(f.sens or 0) * 50 * q
    f:SetAlpha(ouvert and f.p or f.p * f.p)
    -- Évite la superposition de deux titres pendant la transition.
    if o.scene then local v = ouvert and math.max(0, math.min(1, (f.t - .06) / .1)) or math.max(0, 1 - q * 3) f.titre:SetAlpha(v) f.detail:SetAlpha(v) end
    for _, b in ipairs(f.blocs) do
      local e = B.Sortie((f.t - b.delai) / b.duree)
      local k = 1 - e + q * .35
      b:SetAlpha(e * b.vu)
      local x, y = b.x + b.dx * k + glisse, b.y + b.dy * k
      if x ~= b.xa or y ~= b.ya then b.xa, b.ya = x, y b:SetPoint(b.point, f, b.point, x, y) end
    end
  end))
  f.temoin, f.o = j, o
  j:SetScript("OnShow", B.Garde("ouvrir " .. o.titre, function()
    if not decor then construitDecor() B.decor = decor end
    GameTooltip:Hide()
    f.sens = 0
    if o.scene then
      if BIGILUAFenetre then BIGILUAFenetre:Hide() end
      -- Ces fenêtres du jeu s'affichent au-dessus de nos pages : elles se ferment, comme avec Échap.
      if not InCombatLockdown() then for _, n in ipairs({ "AddonList", "SettingsPanel", "HelpFrame" }) do local w = _G[n] if w and w:IsShown() then HideUIPanel(w) end end end
      local moi, lui
      for i, k in ipairs(ORDRE) do if k == o.cle then moi = i end end
      -- D'un écran à l'autre : l'ancien part d'un côté, le nouveau arrive de l'autre.
      for k, g in pairs(B.fenetres) do if g ~= f and g.o.scene and g.temoin:IsShown() then for i, c in ipairs(ORDRE) do if c == k then lui = i end end if moi and lui then f.sens = moi > lui and 1 or -1 end g.sens = f.sens g.temoin:Hide() end end
      local lieu, c = B.Lieu(o.cle)
      B.FondLieu(lieu, f.sens, c)
      decor.Eclair(f.sens < 0 and -1 or 1)
      decor.seule = true
      for i, k in ipairs(decor.cles) do if k == o.cle then decor.seule = false decor.nav.Va(i, true) end end
    end
    decor:Show()
    if o.scene then decor.Murs() end
    f.t = 0
    ajuste() f.Ecarte()
    f:Show() f:Raise()
    PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
    if o.ouvre then o.ouvre(f) end
    if o.maj then o.maj(f, true) end
    B.Note("fenêtre " .. o.titre, "ouverte" .. (InCombatLockdown() and " en combat" or ""))
  end))
  j:SetScript("OnHide", B.Garde("fermer " .. o.titre, function() B.LachePrise() if f.lache then f.lache() end GameTooltip:Hide() if o.scene and decor then decor.Murs() end PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) if o.ferme then o.ferme(f) end end))
  -- Plusieurs événements dans la même image : une seule mise à jour.
  function f.Rafraichit()
    if not j:IsShown() or f.attend then return end
    f.attend = true
    C_Timer.After(.05, B.Garde("mise à jour " .. o.titre, function() f.attend = false if j:IsShown() and o.maj then o.maj(f) end end))
  end
  if o.evs then
    local e = CreateFrame("Frame")
    for _, n in ipairs(o.evs) do e:RegisterEvent(n) end
    e:SetScript("OnEvent", function() f.Rafraichit() end)
  end
  B.fenetres[o.cle] = f
  return f
end
-- Modèle vivant du jeu, sans cadre : on le tourne en glissant.
-- « bas » : le jeu cadre les pieds au-dessus du bord ; l'image descend d'autant, la zone de souris reste en place.
function B.Modele(p, l, h, unite, bas)
  local z = CreateFrame("Frame", nil, p)
  z:SetSize(l, h)
  z.m = CreateFrame("PlayerModel", nil, z)
  z.m:SetSize(l, h) z.m:SetPoint("CENTER", 0, -(bas or 0))
  z:EnableMouse(true)
  local angle, depart, elan = 0, nil, 0
  z:SetScript("OnMouseDown", function() depart = GetCursorPosition() elan = 0 end)
  z:SetScript("OnMouseUp", function() depart = nil end)
  z:SetScript("OnHide", function() depart, elan = nil, 0 end)
  -- Inertie au relâchement.
  z:SetScript("OnUpdate", function(_, dt)
    if depart then local x = GetCursorPosition() elan = (x - depart) / 90 / math.max(.001, dt) angle = angle + (x - depart) / 90 depart = x z.m:SetFacing(angle)
    elseif math.abs(elan) > .02 then elan = elan * math.exp(-dt * 4) angle = angle + elan * dt z.m:SetFacing(angle) end
  end)
  -- Le jeu refuse parfois de montrer un personnage : la fenêtre s'ouvre quand même, sans lui.
  function z.Montre() local ok, e = pcall(z.m.SetUnit, z.m, unite) if not ok then B.Note("modèle " .. unite, tostring(e)) end z.m:SetFacing(angle) end
  -- Une créature par son apparence : monture, mascotte.
  function z.Image(n) local ok, e = pcall(z.m.SetDisplayInfo, z.m, n) if not ok then B.Note("modèle par apparence", tostring(e)) end z.m:SetFacing(angle) end
  -- « repos » : angle où le modèle s'arrête. Une monture se lit mieux de trois quarts.
  function z.Tourne() local fin = z.repos or 0 if not B.db.anims then if fin ~= 0 then angle = fin z.m:SetFacing(fin) end return end B.Tween(z, "m_a", fin - 1.1, fin, 1.1, function(_, v) if not depart then angle = v z.m:SetFacing(v) end end) end
  return z
end
-- Créature cadrée d'après sa taille : la caméra recule selon la boîte du modèle, et les pieds tombent toujours à « pied » du bord bas.
function B.Bete(p, l, h, pied)
  local ok, sc = pcall(CreateFrame, "ModelScene", nil, p)
  local ok2, a = pcall(function() return ok and sc:CreateActor() end)
  if not ok2 or not a then return B.Modele(p, l, h, "player", 80) end
  sc:SetSize(l, h) sc:EnableMouse(true)
  local FOV = .6
  sc:SetCameraFieldOfView(FOV) sc:SetCameraNearClip(.05) sc:SetCameraFarClip(400) sc:SetCameraOrientationByYawPitchRoll(math.pi, 0, 0)
  sc:SetLightVisible(true) sc:SetLightDirection(-1, .5, -.8) sc:SetLightAmbientColor(.72, .74, .78) sc:SetLightDiffuseColor(.75, .74, .7)
  local angle, depart, elan = 0, nil, 0
  local function cadre()
    -- Le jeu rend six nombres, sa documentation annonce deux vecteurs : les deux formes sont acceptées.
    local b, t, z1, x2, y2, z2 = a:GetActiveBoundingBox()
    if type(b) == "number" then b, t = { x = b, y = t, z = z1 }, { x = x2, y = y2, z = z2 } end
    if not b or not t then return end
    local haut, long = t.z - b.z, math.max(t.x - b.x, t.y - b.y)
    if haut <= 0 or long <= 0 then return end
    -- Place utile : au-dessus des pieds pour la hauteur, la largeur entière moins une marge pour la longueur.
    local tan = math.tan(FOV / 2) * h / math.sqrt(l * l + h * h) -- l'angle du jeu se mesure en diagonale
    local vu = math.max(haut / ((h - pied) / h * .92), long * h / (l * .92))
    local d = vu / (2 * tan) + long * .35
    vu = 2 * tan * d
    sc:SetCameraPosition(d, 0, b.z + vu * (.5 - pied / h))
    return true
  end
  local suivi = 0 -- le modèle se charge en différé, et l'acteur ne le signale pas : le cadrage est revu pendant une seconde
  sc:SetScript("OnMouseDown", function() depart = GetCursorPosition() elan = 0 end)
  sc:SetScript("OnMouseUp", function() depart = nil end)
  sc:SetScript("OnHide", function() depart, elan = nil, 0 end)
  sc:SetScript("OnUpdate", B.Garde("cadrage d'une créature", function(_, dt)
    if suivi > 0 then if cadre() then suivi = suivi - dt end end
    if depart then local x = GetCursorPosition() elan = (x - depart) / 90 / math.max(.001, dt) angle = angle + (x - depart) / 90 depart = x a:SetYaw(angle)
    elseif math.abs(elan) > .02 then elan = elan * math.exp(-dt * 4) angle = angle + elan * dt a:SetYaw(angle) end
  end))
  function sc.Image(n) local bon, e = pcall(a.SetModelByCreatureDisplayID, a, n) if not bon then B.Note("créature par apparence", tostring(e)) end a:SetYaw(angle) suivi = 1 end
  function sc.Tourne() local fin = sc.repos or 0 if not B.db.anims then angle = fin a:SetYaw(fin) return end B.Tween(sc, "m_a", fin - 1.1, fin, 1.1, function(_, v) if not depart then angle = v a:SetYaw(v) end end) end
  return sc
end
-- Socle de lumière sous un personnage.
function B.Socle(p, l, c)
  local s = CreateFrame("Frame", nil, p)
  s:SetSize(l, l * .24)
  s.a = B.Lumiere(s, "socle", l, l * .24, c, .3, "BACKGROUND") s.a:SetPoint("CENTER")
  s.b = B.Lumiere(s, "lueur", l * 1.5, l * .5, c, .17, "BACKGROUND") s.b:SetPoint("CENTER")
  s.c = B.Lumiere(s, "cone", l * .95, l * 1.1, c, .16, "BACKGROUND") s.c:SetPoint("BOTTOM", 0, l * .1)
  -- Ombre au sol, sous les pieds.
  local o = s:CreateTexture(nil, "ARTWORK") o:SetTexture(B.IMG .. "lueur") o:SetSize(l * .56, l * .13) o:SetPoint("CENTER", 0, l * .01) o:SetVertexColor(0, 0, 0, .8)
  function s.Teinte(r, g, b) s.a:SetVertexColor(r, g, b, .3) s.b:SetVertexColor(r, g, b, .17) s.c:SetVertexColor(r, g, b, .15) end
  function s.Nait() B.Tween(s, "m_s", 0, 1, .9, function(_, v) s.a:SetSize(math.max(1, l * (.4 + .6 * v)), math.max(1, l * .24 * (.4 + .6 * v))) s:SetAlpha(v * (s.force or 1)) end, .1) end
  local t = 0
  s:SetScript("OnUpdate", function(_, dt) t = t + dt s.c:SetAlpha(.13 + .03 * math.sin(t * 1.3)) end)
  return s
end
-- Une icône quitte sa place et rejoint le sac, en arc.
local vols = {}
-- Le même objet dans l'autre coffre s'éclaire : on sait où compléter une pile.
local jumeaux = {}
function B.Jumeau(fait) jumeaux[#jumeaux + 1] = fait end
function B.Jumeaux(id) for _, f in ipairs(jumeaux) do f(id) end end
function B.Vol(image, depuis, delai, taille)
  local but = BIGILUAMenu_backpack
  if not image or not but or not B.db.anims then return end
  local v
  for _, x in ipairs(vols) do if x.libre then v = x break end end
  if not v then
    if #vols >= 12 then return end
    v = CreateFrame("Frame", nil, UIParent)
    v:SetFrameStrata("TOOLTIP")
    v:SetSize(52, 46)
    v.g = B.Lumiere(v, "lueur", 120, 120, B.GLACE, .6, "BACKGROUND") v.g:SetPoint("CENTER")
    v.c = B.Case(v, 52, 46) v.c:SetPoint("CENTER")
    vols[#vols + 1] = v
  end
  local e = UIParent:GetEffectiveScale()
  local x0, y0
  if depuis and depuis.GetCenter then x0, y0 = depuis:GetCenter() if x0 then local k = depuis:GetEffectiveScale() / e x0, y0 = x0 * k, y0 * k end end
  if not x0 then x0, y0 = UIParent:GetWidth() / 2, UIParent:GetHeight() * .42 end
  local x1, y1 = but:GetCenter()
  if not x1 then return end
  local k = but:GetEffectiveScale() / e
  x1, y1 = x1 * k, y1 * k
  v.libre = false
  v.c.Met(image)
  v:SetAlpha(0) v:Show()
  local haut = 90 + math.random() * 60
  B.Tween(v, "m_t", 0, 1, .36, function(_, t)
    v:ClearAllPoints()
    v:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + math.sin(t * math.pi) * haut)
    v:SetScale(1)
    v.c:SetScale((taille or 1.15) * (1 - .6 * t))
    v:SetAlpha(math.min(1, t * 8, (1 - t) * 9))
  end, delai or 0, B.Douce, function() v.libre = true v:Hide() if B.SacRecoit then B.SacRecoit() end end)
end
-- Une grande scène est ouverte : les cadres de combat lui laissent la place, sauf en combat.
function B.Occupe()
  if InCombatLockdown() or B.apercu then return false end
  if B.fenetre and B.fenetre:IsShown() then return true end
  for _, f in pairs(B.fenetres) do if f.o.scene and f.temoin:IsShown() then return true end end
  return false
end
-- Une fenêtre est ouverte par-dessus ce cadre (sacs, marchand…) : il s'efface au lieu de se lire au travers.
function B.Couvert(c)
  if B.apercu then return false end
  if B.Occupe() then return true end
  local k = c:GetEffectiveScale()
  local g, h = (c:GetLeft() or 0) * k, (c:GetTop() or 0) * k
  local d, b = g + c:GetWidth() * k, h - c:GetHeight() * k
  for _, f in pairs(B.fenetres) do
    if f.temoin:IsShown() and not f.o.scene and f:GetLeft() then
      local e = f:GetEffectiveScale()
      if f:GetLeft() * e < d and f:GetRight() * e > g and f:GetTop() * e > b and f:GetBottom() * e < h then return true end
    end
  end
  -- Les demandes du jeu (résurrection, confirmation) s'affichent en haut de l'écran, à la place du guide.
  for i = 1, 4 do
    local f = _G["StaticPopup" .. i]
    if f and f:IsShown() and f:GetLeft() then
      local e = f:GetEffectiveScale()
      if f:GetLeft() * e < d and f:GetRight() * e > g and f:GetTop() * e > b and f:GetBottom() * e < h then return true end
    end
  end
  return false
end
-- Marque de raid. L'indice peut être secret : une valeur secrète existe forcément, et le jeu sait la dessiner.
function B.Marque(t, u)
  local i = GetRaidTargetIndex(u)
  local vu = not B.Connu(i) or i ~= nil
  if vu then vu = pcall(t.SetSpriteSheetCell, t, i, 4, 4) end
  t:SetShown(vu)
end
function B.Bascule(cle, vue)
  local f = B.fenetres[cle]
  if not f then return end
  if vue and f.segments and (not f.temoin:IsShown() or f.segments.choisi ~= vue) then f.temoin:Show() f.segments.Va(vue) else f.temoin:SetShown(not f.temoin:IsShown()) end
end
-- La fenêtre de Blizzard reste ouverte pour le jeu (vendre, valider), mais ne se voit plus et ne prend plus de clic.
local fantome = CreateFrame("Frame", nil, UIParent)
fantome:SetAlpha(0)
fantome:SetScale(.01) -- sur le parent : Blizzard remet parfois l'échelle de ses propres fenêtres
function B.Fantome(f) if f then f:SetParent(fantome) end end

-- Les touches du jeu (personnage, grimoire, sacs…) ouvrent les fenêtres BIGILUA. Indépendant des lames : chaque module peut être éteint.
local TOUCHES = { TOGGLEWORLDMAP = { "carte" }, TOGGLECHARACTER0 = { "perso", 1 }, TOGGLECHARACTER2 = { "perso", 3 }, TOGGLECHARACTER4 = { "perso", 4 }, TOGGLECURRENCY = { "perso", 5 }, TOGGLESPELLBOOK = { "grimoire" }, TOGGLETALENTS = { "talents" }, TOGGLEQUESTLOG = { "journal" }, OPENALLBAGS = { "sacs" }, TOGGLEBACKPACK = { "sacs" },
  TOGGLEPROFESSIONBOOK = { "metiers" }, TOGGLESOCIAL = { "social", 1 }, TOGGLEFRIENDSTAB = { "social", 1 }, TOGGLEGUILDTAB = { "social", 2 }, TOGGLEWHOTAB = { "social", 3 }, TOGGLERAIDTAB = { "social", 4 }, TOGGLEGROUPFINDER = { "groupes" },
  TOGGLECOLLECTIONS = { "collections" }, TOGGLECOLLECTIONSMOUNTJOURNAL = { "collections", 1 }, TOGGLECOLLECTIONSPETJOURNAL = { "collections", 2 }, TOGGLECOLLECTIONSTOYBOX = { "collections", 3 } }
local proprio, posees = CreateFrame("Frame"), nil
function B.Raccourcis()
  if InCombatLockdown() then return end
  local s = {}
  for commande, c in pairs(TOUCHES) do if B.fenetres[c[1]] then for _, k in ipairs({ GetBindingKey(commande) }) do s[#s + 1] = commande .. "=" .. k end end end
  table.sort(s) s = table.concat(s, " ")
  -- Poser une redirection déclenche aussi UPDATE_BINDINGS : rien à refaire si les touches sont les mêmes.
  if s == posees then return end
  posees = s
  ClearOverrideBindings(proprio)
  for commande, c in pairs(TOUCHES) do
    if B.fenetres[c[1]] then
      local nom = "BIGILUAOuvre_" .. commande
      if not _G[nom] then CreateFrame("Button", nom, UIParent):SetScript("OnClick", function() if c[1] == "carte" then B.CarteBascule() else B.Bascule(c[1], c[2]) end end) end
      for _, k in ipairs({ GetBindingKey(commande) }) do SetOverrideBindingClick(proprio, false, k, nom) end
    end
  end
end
for _, n in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED" }) do proprio:RegisterEvent(n) end
proprio:SetScript("OnEvent", B.Garde("touches des fenêtres", function() B.Raccourcis() end))
-- Fenêtre du jeu relayée par la nôtre : elle reste ouverte sans se voir, car la fermer couperait la session (courrier, banque, métier).
-- o : cadre() -> fenêtre du jeu, tsm = nom chez TradeSkillMaster, ferme() = fin de session. Si TSM affiche la sienne, la nôtre s'efface sans rien couper.
function B.Relais(f, o)
  local function tsm()
    if not (o.tsm and TSM_API and TSM_API.IsUIVisible) then return false end
    local ok, v = pcall(TSM_API.IsUIVisible, o.tsm)
    return ok and v or false
  end
  local function prend() local c = o.cadre() if c and not f.rendu and not InCombatLockdown() then B.Fantome(c) end end
  local paix = CreateFrame("Frame") paix:RegisterEvent("PLAYER_REGEN_ENABLED") paix:SetScript("OnEvent", B.Garde("relais", prend)) -- session finie en combat
  function f.Ouvre()
    f.session, f.cede, f.rendu = true, false, false
    prend()
    C_Timer.After(0, B.Garde("relais", function() if not f.session then return end prend() if tsm() then f.cede = true else f.temoin:Show() end end))
  end
  function f.Finit() f.session, f.cede, f.rendu = false, false, false f.temoin:Hide() prend() end
  -- Appelé quand NOTRE fenêtre se ferme : la session ne se termine que si le joueur l'a voulu.
  function f.Quitte() if f.session and not f.rendu and not f.cede then f.session = false o.ferme() end end
  C_Timer.NewTicker(.4, B.Garde("relais TSM", function()
    if not f.session or f.rendu then return end
    local v = tsm()
    if v and f.temoin:IsShown() then f.cede = true f.temoin:Hide() elseif not v and f.cede then f.cede = false f.temoin:Show() end
  end))
  local b = CreateFrame("Button", nil, f)
  b:SetSize(130, 24) b:SetPoint("BOTTOMLEFT", 212, 40)
  local t = B.Texte(b, 15, "LEFT") t:SetPoint("LEFT") t:SetText("Fenêtre d'origine") t:SetTextColor(.78, .85, .89)
  b:SetScript("OnEnter", function() t:SetTextColor(1, 1, 1) end) b:SetScript("OnLeave", function() t:SetTextColor(.78, .85, .89) end)
  b:SetScript("OnClick", function() local c = o.cadre() if c and f.session and not InCombatLockdown() then f.rendu = true c:SetParent(UIParent) f.temoin:Hide() end end)
  f.versJeu = b
  prend()
end
-- Champ d'écriture. « lignes » : plusieurs lignes sur cette hauteur.
function B.Champ(p, l, invite, max, lignes)
  local e = B.Recherche(p, l, function() end, invite)
  if max then e:SetMaxLetters(max) end
  if lignes then
    e:SetMultiLine(true) e:SetHeight(lignes) e:SetTextInsets(2, 12, 4, 4)
    e.guide:ClearAllPoints() e.guide:SetPoint("TOPLEFT", 2, -6)
    e:SetScript("OnEnterPressed", function(s) s:Insert("\n") end)
  end
  e:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
  return e
end
-- Sommaire : de grandes lettres, une lame devant le choix en cours. Donnée : { nom, n }.
function B.Sommaire(p, l, h, haut, taille, action)
  local s
  s = B.Liste(p, l, h, haut, function(r)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT") r.lame:SetSize(8, haut * .6) B.Lamelle(r.lame, B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) r.lame:SetAlpha(0)
    r.g = B.Lumiere(r, "fuite", l * .8, haut * .72, B.GLACE, .2, "BACKGROUND") r.g:SetPoint("LEFT", 6, 0) r.g:SetAlpha(0)
    r.t = B.Texte(r, taille, "LEFT", "Light") r.t:SetSize(l - 40, taille + 8) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "LEFT") r.n:SetTextColor(.78, .85, .89)
    r.m_s = 0
    function r.Choix(_, v) r.t:SetPoint("LEFT", 4 + 26 * v, 0) local o = math.max(0, math.min(1, v)) r.lame:SetAlpha(o) r.g:SetAlpha(o * .24) local k = .55 + .45 * v r.t:SetTextColor(k, k + .05 * (1 - v), k + .09 * (1 - v)) end
    r:SetScript("OnEnter", function() if r.rang ~= s.choisi then B.Ressort(r, "m_s", .4, r.Choix) end end)
    r:SetScript("OnLeave", function() if r.rang ~= s.choisi then B.Ressort(r, "m_s", 0, r.Choix) end end)
    r:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) s.Va(r.rang) action(r.rang, r.donnee) end)
  end, function(r, d, k)
    r.rang = k r.t:SetText(d.nom)
    -- Page pas encore affichée : le jeu rend une largeur nulle, mesurée de nouveau à l'image suivante.
    local function nombre() local w = r.t:GetStringWidth() or 100 r.n:SetPoint("LEFT", r.t, "LEFT", w + 14, -taille * .2) return w > 1 end
    r.n:SetText(d.n or "") if not nombre() then C_Timer.After(.03, nombre) end
    B.Ressort(r, "m_s", k == s.choisi and 1 or 0, r.Choix)
  end, 1, 6)
  function s.Va(k) s.choisi = k for _, r in ipairs(s.rangs) do if r.donnee then B.Ressort(r, "m_s", r.rang == k and 1 or 0, r.Choix) end end end
  return s
end
function B.Classe(fichier) local c = fichier and RAID_CLASS_COLORS[fichier] if c then return .32 + c.r * .68, .32 + c.g * .68, .32 + c.b * .68 end return .75, .82, .86 end
-- Module de fenêtre : absent si le joueur préfère celles du jeu.
-- Chaque écran est construit avec la couleur de son lieu : le temps de le monter, l'accent commun est remplacé.
function B.ModuleFenetre(nom, f)
  B.modules[#B.modules + 1] = { nom, function()
    if not B.db.fenetres then return end
    local commun = B.GLACE
    B.GLACE = B.Accent(nom) or commun
    local ok, err = pcall(f)
    B.GLACE = commun
    if not ok then error(err, 0) end
  end }
end

-- Second clic de confirmation : B.Arme() au premier, B.Double() au suivant. Vrai : c'est la fin d'un double clic, pas une réponse.
local arme_a = 0
function B.Arme() arme_a = GetTime() end
function B.Double() return GetTime() - arme_a < .4 end

-- Demande d'ami, comme la fenêtre du jeu : BattleTag, puis nom de personnage selon le système actif sur le serveur.
function B.AjouteAmi(n)
  if n:find("[#@]") and BNConnected() then BNSendFriendInvite(n, "")
  elseif C_BattleNet.AreTitleFriendsEnabled() then C_BattleNet.SendTitleFriendInviteByName(n)
  elseif C_FriendList.IsLegacyFriendSystemEnabled and not C_FriendList.IsLegacyFriendSystemEnabled() then UIErrorsFrame:AddMessage("Ajout par nom indisponible sur ce serveur : utiliser un BattleTag.", 1, .3, .25)
  else C_FriendList.AddFriend(n) end
end
