local _, B = ...
-- Changement de layer. La demande et ses règles viennent de l'addon LayerSwap (Adam5288), installé à part : son réseau de joueurs fait tout le travail.
-- Rien n'est copié ni modifié ici. Sa fenêtre reste ouverte mais transparente, BigiUI affiche ses textes et appuie sur ses boutons.
local ADRESSE = "https://www.curseforge.com/wow/addons/layer"
local function propre(t)
  if not B.Connu(t) or type(t) ~= "string" then return "" end
  t = B.Espaces(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return strtrim(t)
end
local function lit(c) return c and c.GetText and propre(c:GetText()) or "" end
-- Transparente et sans souris : l'addon continue de la tenir à jour.
local function efface(c)
  c:SetAlpha(0)
  local function muet(x)
    if x.EnableMouse then x:EnableMouse(false) end
    for _, e in ipairs({ x:GetChildren() }) do muet(e) end
  end
  muet(c)
end
local function appuie(b)
  local f = b and b:IsShown() and b:IsEnabled() and b:GetScript("OnClick")
  if f then f(b, "LeftButton") end
end
function B.StratesPretes() return type(LayerSwap_SwapKey) == "function" and type(LayerSwap_PanelKey) == "function" end

B.ModuleFenetre("changement de layer", function()
  local f, p, mini, voulu
  local L, H = 470, 372
  local function maj()
    local la = p ~= nil
    for _, c in ipairs(f.sans) do c:SetShown(not la) end
    for _, c in ipairs(f.avec) do c:SetShown(la) end
    if not la then return end
    local e = p.ev
    local vu = e and e:IsShown()
    local tete, corps = vu and lit(e.head) or "", vu and lit(e.body) or ""
    if tete == "" then tete = lit(p.layer) end
    if corps == "" then corps = lit(p.status) end
    f.tete:SetText(tete) f.corps:SetText(corps)
    f.reste:SetText(vu and lit(e.tag) or "")
    f.pied:SetText(vu and lit(e.foot) or "")
    -- Dix points : les changements de l'heure dans cette zone.
    local pris, compte = 0, false
    if vu and e.pips then for _, d in ipairs(e.pips) do if d:IsShown() then compte = true if d:GetAlpha() > .5 then pris = pris + 1 end end end end
    for i, d in ipairs(f.ronds) do
      d:SetShown(compte)
      if i <= pris then d:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], 1) else d:SetVertexColor(1, 1, 1, .2) end
    end
    local function copie(b, source)
      local t = lit(source)
      b:SetShown(source and source:IsShown() or false)
      b.t:SetText((t:gsub("%f[%a]ON%f[%A]", "actif"):gsub("%f[%a]OFF%f[%A]", "inactif")))
      local eteint = not (source and source:IsEnabled())
      if b.eteint ~= eteint then b.eteint = eteint b.Peint() end
    end
    copie(f.change, p.swapButton) copie(f.hote, p.hostButton) copie(f.guilde, p.guildButton)
    f.bilan:SetText(lit(p.hostLine))
  end
  f = B.Fen({ cle = "strates", titre = "Layer", l = L, h = H, y = 40, maj = B.Garde("changement de layer", maj) })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -30, 24) dos:SetPoint("BOTTOMRIGHT", 30, -24) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  local function texte(taille, l, h, x, y, r, g, b)
    local t = B.Texte(f, taille, "LEFT") t:SetPoint("TOPLEFT", x, y) t:SetSize(l, h) t:SetJustifyV("TOP") t:SetTextColor(r, g, b)
    return t
  end
  f.tete = texte(20, L - 90, 26, 0, -62, 1, 1, 1) f.tete:SetWordWrap(false)
  f.reste = B.Texte(f, 17, "RIGHT") f.reste:SetPoint("TOPRIGHT", 0, -64) f.reste:SetTextColor(B.OR[1], B.OR[2], B.OR[3])
  f.corps = texte(15, L, 80, 0, -94, .78, .85, .89)
  f.ronds = {}
  for i = 1, 10 do local d = B.Image(f, "rond", 9) d:SetPoint("TOPLEFT", (i - 1) * 15, -184) f.ronds[i] = d end
  f.pied = B.Texte(f, 14, "RIGHT") f.pied:SetPoint("TOPRIGHT", 0, -180) f.pied:SetTextColor(.68, .76, .81)
  f.change = B.Bouton(f, L, 44, "", function() appuie(p and p.swapButton) f.Rafraichit() end, true) f.change:SetPoint("TOPLEFT", 0, -208)
  f.hote = B.Bouton(f, L / 2 - 5, 36, "", function() appuie(p and p.hostButton) f.Rafraichit() end) f.hote:SetPoint("TOPLEFT", 0, -262)
  f.guilde = B.Bouton(f, L / 2 - 5, 36, "", function() appuie(p and p.guildButton) f.Rafraichit() end) f.guilde:SetPoint("TOPRIGHT", 0, -262)
  f.hote:HookScript("OnEnter", function() GameTooltip:SetOwner(f.hote, "ANCHOR_BOTTOM") GameTooltip:SetText("Hôte", 1, 1, 1) GameTooltip:AddLine("Actif, les joueurs qui demandent un layer sont invités automatiquement dans votre groupe.", .8, .86, .9, true) GameTooltip:Show() end)
  f.hote:HookScript("OnLeave", function() GameTooltip:Hide() end)
  f.bilan = texte(13, L, 34, 0, -308, .62, .7, .75)
  local credit = B.Texte(f, 12, "LEFT") credit:SetPoint("BOTTOMLEFT", 0, 0) credit:SetTextColor(.5, .58, .63) credit:SetText("Par l'addon LayerSwap, d'Adam5288")
  f.avec = { f.tete, f.corps, f.reste, f.pied, f.change, f.hote, f.guilde, f.bilan }
  local manque = texte(17, L, 120, 0, -70, .82, .88, .91)
  manque:SetText("L'addon LayerSwap n'est pas installé ou pas activé.\n\nLe changement de layer passe par ses joueurs : ils s'invitent entre eux. Une fois l'addon installé et le jeu relancé, cette page prend le relais de sa fenêtre.")
  local lien = B.Bouton(f, L, 44, "Copier l'adresse de LayerSwap", function() B.Copie(ADRESSE) end, true) lien:SetPoint("TOPLEFT", 0, -208)
  f.sans = { manque, lien }
  for _, d in ipairs(f.ronds) do d:Hide() end
  function B.PageStrates() f.temoin:SetShown(not f.temoin:IsShown()) end

  -- Pastille : un clic demande, clic droit ouvre la page.
  local r = B.Racine("BIGILUAStrates", nil, "strates")
  B.Poignee("strates", "Layer", r, "TOPRIGHT", -400, -20, 200, 34)
  local b = CreateFrame("Button", nil, r) b:SetSize(200, 34) b:SetPoint("TOPRIGHT", -400, -20) b:RegisterForClicks("LeftButtonUp", "RightButtonUp") b:Hide()
  B.Carte(b, 8, .03, .045, .062, .82) B.Bord(b, 8, 1, 1, 1, .12) B.Survol(b, 8, .08)
  b.i = B.Image(b, "layers", 17) b.i:SetPoint("LEFT", 11, 0)
  b.t = B.Texte(b, 15, "LEFT") b.t:SetPoint("LEFT", 36, 0) b.t:SetSize(156, 20) b.t:SetWordWrap(false)
  B.strates = b
  local depuis = 0
  local function pastille()
    local la = mini ~= nil and B.db.stratesPastille
    b:SetShown(la)
    if not la then return end
    local t = lit(mini.status) if t == "" then t = lit(mini.text) end
    if mini.state ~= "swap" then t = "Layer · " .. t end
    if t ~= b.dit then b.dit = t b.t:SetText(t) end
    -- En cours : la pastille prend la couleur du thème.
    local vif = mini.state == "swap"
    if vif ~= b.vif then b.vif, depuis = vif, GetTime() end
    local c = vif and B.GLACE or { .78, .85, .89 }
    b.i:SetVertexColor(c[1], c[2], c[3]) b.t:SetTextColor(c[1], c[2], c[3])
  end
  B.StratesMaj = pastille
  b:SetScript("OnClick", B.Garde("changement de layer", function(_, bouton)
    if bouton == "RightButton" then B.PageStrates() return end
    -- Le même clic demande ou quitte le groupe : juste après un changement d'état, il attend.
    pastille()
    local logo = LayerSwapMiniSwap
    if GetTime() - math.max(depuis, logo and logo.changedAt or 0) < .7 then return end
    LayerSwap_SwapKey() pastille()
  end))
  b:HookScript("OnEnter", function()
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM") GameTooltip:SetText("Layer", 1, 1, 1)
    GameTooltip:AddLine(b.vif and "Clic : arrêter, ou quitter le groupe de l'hôte" or "Clic : changer de layer", .8, .86, .9) GameTooltip:AddLine("Clic droit : le détail", .8, .86, .9) GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() GameTooltip:Hide() end)

  -- La question de LayerSwap après un retour au layer d'avant : même texte et mêmes choix, à nos couleurs.
  local function boite(q)
    if q.bigi_ then return end
    q.bigi_ = true
    if q.SetBackdrop then q:SetBackdrop(nil) end
    B.Carte(q, 14, .03, .045, .062, .97) B.Bord(q, 14, 1, 1, 1, .12)
    if q.title then q.title:SetTextColor(1, 1, 1) end
    for i, x in ipairs({ q.off, q.later }) do
      local n = B.Bouton(q, 128, 28, lit(x), function() appuie(x) end, i == 1) n:SetPoint("TOPLEFT", x, "TOPLEFT") n:SetPoint("BOTTOMRIGHT", x, "BOTTOMRIGHT")
      x:SetAlpha(0) x:EnableMouse(false)
    end
  end
  local function raccorde()
    if p or not B.StratesPretes() then return end
    -- Sa fenêtre n'existe qu'après une première ouverture : ouverte puis refermée dans la même image, elle ne se voit pas.
    local avant = LayerSwapPanel and LayerSwapPanel:IsShown()
    if not LayerSwapPanel then LayerSwap_PanelKey() end
    local w = LayerSwapPanel
    if not w or not w.swapButton then return end
    if not avant then w:Hide() end
    p = w
    efface(p)
    p:HookScript("OnShow", B.Garde("changement de layer", function() efface(p) if not voulu then f.temoin:Show() end end))
    p:HookScript("OnHide", B.Garde("changement de layer", function() if not voulu then f.temoin:Hide() end end))
    if avant then f.temoin:Show() end
    mini = LayerSwapMini
    if mini then
      efface(mini)
      mini:HookScript("OnShow", function() efface(mini) end)
      -- Masquée par le joueur, elle ne se mettrait plus à jour ; le choix enregistré par l'addon ne change pas.
      if not mini:IsShown() then mini:Show() end
    end
    -- Son bouton au bord de la minicarte est retiré pour cette session : le bouton BigiUI ouvre la même page.
    local ic = LibStub and LibStub("LibDBIcon-1.0", true)
    if ic and ic.Hide then pcall(ic.Hide, ic, "LayerSwap") end
    pastille()
  end
  f.temoin:HookScript("OnShow", B.Garde("changement de layer", function() raccorde() if p and not p:IsShown() then voulu = true p:Show() voulu = false end f.Rafraichit() end))
  f.temoin:HookScript("OnHide", function() if p and p:IsShown() then voulu = true p:Hide() voulu = false end end)
  -- Ouvrir sa fenêtre peut lui faire rejoindre son canal : les canaux du jeu prennent leur numéro d'abord.
  C_Timer.After(10, B.Garde("changement de layer", raccorde))
  C_Timer.NewTicker(.5, B.Garde("changement de layer", function()
    if not p then return end
    if mini and not mini:IsShown() then mini:Show() end
    pastille()
    if f.temoin:IsShown() then maj() end
    if LayerSwapBackBox and LayerSwapBackBox:IsShown() then boite(LayerSwapBackBox) end
  end))
end)
