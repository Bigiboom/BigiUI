local _, B = ...
-- Quêtes et dialogues : une barre en haut, le visage du personnage à gauche, l'essentiel au milieu, les choix à droite.
-- Le récit complet reste lisible en passant la souris sur le visage, et dans le journal.
local L, H, V = 900, 96, 116
local LP = 640 -- colonne de lecture
local r, f, mode, recit, main, attente = nil, nil, nil, "", nil, nil
local cases, rangs, choix, paye = {}, {}, 0, false

local function net(s) return (s or ""):gsub("[\r\n]+", " ") end
local function ferme() f.but = 0 end
local function argent(n) return C_CurrencyInfo.GetCoinTextureString(n) end

local function case(i)
  local c = cases[i]
  if c then return c end
  c = CreateFrame("Button", nil, f.bas)
  c:SetSize(200, 38)
  c.fond = B.Carte(c, 8, 1, 1, 1, .06)
  B.Survol(c, 8, .12)
  c.i = c:CreateTexture(nil, "ARTWORK")
  c.i:SetSize(34, 34)
  c.i:SetPoint("LEFT", 2, 0)
  c.i:SetTexCoord(.07, .93, .07, .93)
  B.Masque(c, true, c.i):SetAllPoints(c.i)
  c.q = B.Arrondi(c:CreateTexture(nil, "OVERLAY"), 6, "bord")
  c.q:SetAllPoints(c.i)
  c.n = B.Texte(c, 13, "LEFT")
  c.n:SetPoint("LEFT", 45, 0)
  c.n:SetSize(150, 32)
  c.nb = B.Texte(c, 13, "RIGHT")
  c.nb:SetPoint("BOTTOMRIGHT", c.i, "BOTTOMRIGHT", 1, 0)
  -- Pièce : la récompense au choix qui se revend le plus cher.
  c.piece = c:CreateTexture(nil, "OVERLAY") c.piece:SetTexture([[Interface\MoneyFrame\UI-GoldIcon]]) c.piece:SetSize(14, 14) c.piece:SetPoint("TOPRIGHT", -4, -4) c.piece:Hide()
  c:HookScript("OnEnter", function(s)
    GameTooltip:SetOwner(s, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetQuestItem(c.sorte, c.rang)
    if c.piece:IsShown() then GameTooltip:AddLine("La plus chère à la revente parmi ces choix.", B.OR[1], B.OR[2], B.OR[3]) GameTooltip:Show() end
    if IsModifiedClick("COMPAREITEMS") then GameTooltip_ShowCompareItem() end
  end)
  c:HookScript("OnLeave", function() GameTooltip:Hide() end)
  c:SetScript("OnClick", function()
    if IsModifiedClick() and HandleModifiedItemClick(GetQuestItemLink(c.sorte, c.rang)) then return end
    if mode == "rendre" and c.sorte == "choice" then choix = c.rang f.maj() end
  end)
  cases[i] = c
  return c
end
local function rang(i)
  local b = rangs[i]
  if b then return b end
  b = B.Bouton(f.bas, L / 2 - 3, 34, "", function(s) s.fait() end)
  b.t:ClearAllPoints()
  b.t:SetPoint("LEFT", 44, 0)
  b.t:SetSize(L / 2 - 90, 20)
  b.t:SetJustifyH("LEFT")
  b.t:SetWordWrap(false)
  b.i = b:CreateTexture(nil, "ARTWORK")
  b.i:SetSize(20, 20)
  b.i:SetPoint("LEFT", 14, 0)
  b.m = B.Texte(b, 24, "CENTER")
  b.m:SetPoint("CENTER", b, "LEFT", 24, 0)
  b.k = B.Texte(b, 13, "RIGHT")
  b.k:SetPoint("RIGHT", -12, 0)
  b.k:SetTextColor(.6, .68, .74)
  rangs[i] = b
  return b
end

-- Remet la barre à zéro puis pose le titre, le niveau et l'objectif.
local function pose(titre, niveau, texte, r2, g2, b2)
  for _, c in ipairs(cases) do c:Hide() end
  for _, b in ipairs(rangs) do b:Hide() end
  for _, t in ipairs(f.groupes_) do t:Hide() end
  f.nom:SetText(UnitName("questnpc") or UnitName("npc") or "")
  f.titre:SetText(titre)
  f.niveau:SetText(niveau or "")
  -- Un titre long s'arrête avant « Lire le texte » et le bouton.
  f.titre:SetWidth(0)
  local place = L - 272 - (V + 18) - 24 - (f.niveau:GetStringWidth() or 0)
  if (f.titre:GetStringWidth() or 0) > place then f.titre:SetWidth(place) end
  f.objectif:SetText(net(texte))
  f.objectif:SetTextColor(r2 or .86, g2 or .9, b2 or .93)
  f.gain:SetText("")
  f.bas:SetHeight(1)
  f.bas.fond:SetAlpha(0)
end
-- Texte complet sous les choix, à défilement. Ouvert ou fermé, l'état est gardé.
local function lecture()
  local t = strtrim(recit or "")
  -- Un texte court tient déjà dans la barre.
  if mode ~= "offre" and #t < 140 then t = "" end
  f.lire:SetShown(t ~= "") f.lire.t:SetText(B.db.queteTexte and "Fermer le texte" or "Lire le texte")
  local v = t ~= "" and B.db.queteTexte or false
  f.page_:SetShown(v)
  -- Texte ouvert : résumé, récit, puis récompenses, dans l'ordre où cela se lit.
  f.bas:ClearAllPoints() f.bas:SetPoint("TOPLEFT", v and f.page_ or f, "BOTTOMLEFT", 0, -6)
  if not v then return end
  f.page_.t:SetText(t)
  local h = f.page_.t:GetStringHeight() + 6
  -- Barre agrandie : le récit cède sa hauteur, les récompenses restent à l'écran.
  local place = 1080 / B.Facteur("tailleQuetes", "quetes") - H - 98 - f.bas:GetHeight()
  local vue = math.min(h, 400, math.max(120, place))
  f.page_.suite:SetShown(h > vue) f.page_:SetHeight(vue + (h > vue and 52 or 30)) f.page_.z.Fenetre(LP - 60, vue) f.page_.z.Haut() f.page_.z.Hauteur(h)
end
local function visage()
  local u = UnitExists("questnpc") and "questnpc" or UnitExists("npc") and "npc"
  f.modele:SetShown(u and true or false)
  f.sans:SetShown(not u)
  if u then
    f.modele:ClearModel()
    local ok, e = pcall(f.modele.SetUnit, f.modele, u)
    if ok then f.modele:SetPortraitZoom(1) else f.modele:Hide() f.sans:Show() B.Note("visage", tostring(e)) end
  end
end
local function boutons(oui, action, non, delicat)
  -- JcJ ou paiement : la barre d'espace, aussi touche de saut, ne confirme pas.
  main, f.delicat_ = action, delicat
  f.oui.t:SetText(oui or "")
  f.oui:SetShown(oui ~= nil)
  f.oui.eteint = action == nil
  f.oui.Peint()
  f.non:SetShown(non ~= nil)
  f.non.t:SetText(non or "")
  local aide = oui ~= nil and action ~= nil and not delicat and f.clavier and true or false
  f.aide:SetShown(aide)
  f.oui.t:SetPoint("CENTER", 0, aide and 7 or 0)
end
local function niveauQuete()
  local n, id = nil, GetQuestID()
  n = id and id > 0 and C_QuestLog.GetQuestDifficultyLevel(id) or 0
  local g = GetSuggestedGroupSize and GetSuggestedGroupSize() or 0
  local s = ""
  if n > 0 then
    local c = GetQuestDifficultyColor(n)
    s = ("|cff%02x%02x%02xNiveau %d|r"):format(c.r * 255, c.g * 255, c.b * 255, n)
  end
  if g > 1 then s = s .. "   Groupe de " .. g end
  return s
end

local function objets(liste)
  local x, y = 0, 0
  -- Récompense au choix et récompenses garanties : deux groupes nommés.
  local deux = #liste > 2 and liste[2][1] == "choice" and liste[#liste][1] == "reward"
  for _, t in ipairs(f.groupes_) do t:Hide() end
  local function nomme(k, texte) local t = f.groupes_[k] t:SetText(texte) t:SetPoint("TOPLEFT", 12, -34 - y) t:Show() y = y + 22 end
  if deux then nomme(1, "À choisir") end
  local cher, prix, choix_ = nil, 0, 0
  for i, o in ipairs(liste) do if o[1] == "choice" then
    choix_ = choix_ + 1
    local lien = GetQuestItemLink(o[1], o[2])
    local v = lien and select(11, C_Item.GetItemInfo(lien)) or 0
    v = v * math.max(1, select(3, GetQuestItemInfo(o[1], o[2])) or 1)
    if v > prix then cher, prix = i, v end
  end end
  for i, o in ipairs(liste) do
    local c = case(i)
    local nom, image, nb, qualite, utilisable = GetQuestItemInfo(o[1], o[2])
    c.sorte, c.rang = o[1], o[2]
    c.piece:SetShown(choix_ > 1 and i == cher)
    c.i:SetTexture(image)
    c.n:SetText(nom)
    c.nb:SetText(nb and nb > 1 and nb or "")
    local q = ITEM_QUALITY_COLORS[qualite or 1]
    c.q:SetVertexColor(q.r, q.g, q.b, 1)
    c.i:SetVertexColor(1, 1, 1)
    if o[1] == "required" then B.MarqueObjet(c) else B.MarqueObjet(c, B.Usage(GetQuestItemLink(o[1], o[2]))) end
    if o[1] ~= "required" and utilisable == false and not c.etat_ then c.i:SetVertexColor(1, .35, .3) end
    local pris = o[1] == "choice" and choix == o[2]
    if pris then c.fond:SetVertexColor(.557, .863, .91, .4) else c.fond:SetVertexColor(1, 1, 1, .06) end
    -- Récompenses garanties séparées des récompenses au choix.
    if i > 1 and o[1] ~= liste[i - 1][1] then if deux then x, y = 0, y + 46 nomme(2, "Reçu dans tous les cas") else x = x + 22 end end
    if x + 200 > L - 24 then x, y = 0, y + 42 end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", f.bas, "TOPLEFT", 12 + x, -34 - y)
    c:Show()
    x = x + 206
  end
  f.bas:SetHeight(#liste > 0 and y + 80 or f.gain.plein and 32 or 1)
  f.bas.fond:SetAlpha((#liste > 0 or f.gain.plein) and 1 or 0)
end
-- Or, expérience, honneur, sorts : une ligne de texte. Objets : des cases.
local function recompenses()
  local l, t = {}, {}
  local n = GetNumQuestChoices()
  for i = 1, n do l[#l + 1] = { "choice", i } end
  for i = 1, GetNumQuestRewards() do l[#l + 1] = { "reward", i } end
  if (GetRewardXP() or 0) > 0 then t[#t + 1] = BreakUpLargeNumbers(GetRewardXP()) .. " XP" end
  if (GetRewardMoney() or 0) > 0 then t[#t + 1] = argent(GetRewardMoney()) end
  if (GetRewardHonor() or 0) > 0 then t[#t + 1] = GetRewardHonor() .. " honneur" end
  if (GetRewardTitle() or "") ~= "" then t[#t + 1] = "Titre : " .. GetRewardTitle() end
  for _, s in ipairs(C_QuestInfoSystem.GetQuestRewardSpells(GetQuestID()) or {}) do
    local i = C_QuestInfoSystem.GetQuestRewardSpellInfo(GetQuestID(), s)
    if i and i.name then t[#t + 1] = "Sort : " .. i.name end
  end
  if n > 1 then t[#t + 1] = mode == "rendre" and "Cliquez sur l'objet voulu" or "Un objet au choix parmi " .. n end
  f.gain.plein = #t > 0
  f.gain:SetText(table.concat(t, "     "))
  objets(l)
end

local jcj -- quête dont l'activation du JcJ attend le second clic : un redessin en cours de route ne l'oublie pas
local function offre(suite)
  mode = "offre"
  recit = GetQuestText()
  local auto = QuestGetAutoAccept()
  pose(GetTitleText(), niveauQuete(), GetObjectiveText())
  recompenses()
  if auto then boutons("D'accord", function() AcknowledgeAutoAcceptQuest() f:Hide() end)
  elseif QuestFlagsPVP() then
    -- Accepter cette quête active le JcJ : on demande une seconde fois, dans le bouton.
    local function confirme() boutons("Oui, activer le JcJ", function() if not B.Double() then AcceptQuest() end end, "Refuser", true) end
    if suite and jcj and jcj == GetQuestID() then confirme()
    else jcj = nil boutons("Accepter (JcJ)", function() B.Arme() jcj = GetQuestID() confirme() end, "Refuser") end
  else boutons("Accepter", AcceptQuest, "Refuser") end
end
local function encours()
  mode = "encours"
  recit = GetProgressText()
  local cout = GetQuestMoneyToGet() or 0
  -- Tout est réuni et rien à payer : on passe directement aux récompenses.
  if IsQuestCompletable() and cout == 0 then CompleteQuest() return true end
  local l, manque = {}, IsQuestCompletable() and "Prête à rendre." or "Pas encore terminée."
  for i = 1, GetNumQuestItems() do if IsQuestItemHidden(i) == 0 then l[#l + 1] = { "required", i } end end
  pose(GetTitleText(), niveauQuete(), manque .. " " .. net(recit))
  f.gain.plein = cout > 0 or #l > 0
  f.gain:SetText((#l > 0 and "Demandé" or "") .. (cout > 0 and "     À payer : " .. argent(cout) or ""))
  objets(l)
  boutons("Continuer", IsQuestCompletable() and CompleteQuest or nil, "Plus tard")
end
local function rendre()
  mode = "rendre"
  recit = GetRewardText()
  local n, cout = GetNumQuestChoices(), GetQuestMoneyToGet() or 0
  if n == 1 then choix = 1 end
  pose(GetTitleText(), niveauQuete(), "Terminée. " .. net(recit), .65, .95, .7)
  recompenses()
  if n > 1 and choix == 0 then boutons("Choisissez un objet", nil, "Plus tard")
  elseif cout > 0 and not paye then boutons("Terminer", function() paye = true B.Arme() f.maj() end, "Plus tard")
  else boutons(cout > 0 and "Payer " .. argent(cout) or "Terminer", function() if cout > 0 and B.Double() then return end GetQuestReward(choix) end, "Plus tard", cout > 0) end
end

local function liste(titre, texte, l)
  recit = texte
  pose(titre, nil, texte)
  boutons(nil, nil, "Au revoir")
  local deux = #l > 5
  for i, o in ipairs(l) do
    local b = rang(i)
    b.fait = o.fait
    b.t:SetText(o.texte)
    b.m:SetText(o.marque or "")
    if o.gris then b.m:SetTextColor(.6, .62, .65) else b.m:SetTextColor(1, .82, .25) end
    b.i:SetTexture(o.icone)
    b.i:SetShown(o.icone ~= nil)
    b.k:SetText(f.clavier and i < 10 and i or "")
    b:ClearAllPoints()
    b:SetWidth(deux and L / 2 - 3 or L)
    b.t:SetWidth((deux and L / 2 or L) - 90)
    b:SetPoint("TOPLEFT", f.bas, "TOPLEFT", deux and (i - 1) % 2 * (L / 2 + 3) or 0, -2 - (deux and math.floor((i - 1) / 2) or i - 1) * 36)
    b:Show()
  end
  f.bas:SetHeight(math.max(1, (deux and math.ceil(#l / 2) or #l) * 36 + 2))
  f.bas.fond:SetAlpha(#l > 0 and 1 or 0)
end
local function quete(q, prete, fait)
  local n = q.questLevel and q.questLevel > 0 and "   |cff8fa0aaniveau " .. q.questLevel .. "|r" or ""
  -- L'état se lit sans comparer les icônes : à rendre en or, nouvelle en clair, en cours en gris.
  local e = prete == nil and "" or prete and "   |cffffd98aà rendre|r" or "   |cff8fa0aaen cours|r"
  return { texte = (prete == false and "|cffb4c0c8" .. q.title .. "|r" or q.title) .. n .. e, marque = prete == nil and "!" or "?", gris = prete == false or q.isTrivial, fait = fait }
end
local function dialogue()
  mode = "dialogue"
  local G = C_GossipInfo
  local o, l = G.GetOptions(), {}
  table.sort(o, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
  local dispo, actives = G.GetAvailableQuests(), G.GetActiveQuests()
  if #dispo == 0 and #actives == 0 and #o == 1 and o[1].selectOptionWhenOnlyOption and not G.ForceGossip() then G.SelectOptionByIndex(o[1].orderIndex) return true end
  -- Les quêtes à rendre d'abord, puis les nouvelles, puis le reste.
  for passe = 1, 2 do for _, q in ipairs(actives) do if (q.isComplete and 1 or 2) == passe then l[#l + 1] = quete(q, q.isComplete and true or false, function() G.SelectActiveQuest(q.questID) end) end end
    if passe == 1 then for _, q in ipairs(dispo) do l[#l + 1] = quete(q, nil, function() G.SelectAvailableQuest(q.questID) end) end end end
  for _, x in ipairs(o) do l[#l + 1] = { texte = x.name, icone = x.overrideIconID or x.icon, fait = function() G.SelectOptionByIndex(x.orderIndex) end } end
  liste(UnitName("npc") or "", G.GetText(), l)
  f.nom:SetText("")
end
local function accueil()
  mode = "accueil"
  local l = {}
  for i = 1, GetNumActiveQuests() do
    local t, finie = GetActiveTitle(i)
    l[#l + 1] = quete({ title = t, questLevel = GetActiveLevel and GetActiveLevel(i) }, finie and true or false, function() SelectActiveQuest(i) end)
  end
  for i = 1, GetNumAvailableQuests() do l[#l + 1] = quete({ title = GetAvailableTitle(i), questLevel = GetAvailableLevel and GetAvailableLevel(i), isTrivial = GetAvailableQuestInfo(i) }, nil, function() SelectAvailableQuest(i) end) end
  liste(UnitName("questnpc") or "", GetGreetingText(), l)
  f.nom:SetText("")
end

local ACTION = { GOSSIP_SHOW = dialogue, QUEST_GREETING = accueil, QUEST_DETAIL = offre, QUEST_PROGRESS = encours, QUEST_COMPLETE = rendre }
local function ouvre(e)
  attente, choix, paye = nil, 0, false
  -- Le clavier ne se prend et ne se rend que hors combat.
  f.clavier = not InCombatLockdown() and not B.manette -- à la manette, l'anneau et la légende remplacent Espace et 1 à 9
  if f.clavier then f:EnableKeyboard(true) f:SetPropagateKeyboardInput(true) end
  if ACTION[e]() then return end
  lecture()
  visage()
  if f.but ~= 1 then f.passe(.8) end
  f.but, f.depuis = 1, GetTime()
  f:Show()
end

B.modules[#B.modules + 1] = { "quêtes", function()
  r = B.Racine("BIGILUAQuetes", "tailleQuetes", "quetes")
  f = CreateFrame("Frame", "BIGILUAQuete", r)
  f:SetSize(L, H)
  f:SetPoint("TOP", 0, -14)
  f:SetFrameStrata("DIALOG") -- une quête partagée par un membre du groupe s'affiche aussi devant une page
  f:EnableMouse(true)
  f:SetAlpha(0)
  f.but, f.o = 0, 0
  B.Ombre(f)
  B.Carte(f, 14, B.FOND[1], B.FOND[2], B.FOND[3], .95)
  B.Bord(f, 14, 1, 1, 1, .09)
  f.passe = B.Reflet(f, L, H, B.Masque(f, false))
  B.Poignee("quetes", "Quêtes et dialogues", r, "TOP", 0, -14, L, H)
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAQuete"

  local p = CreateFrame("Frame", nil, f)
  p:SetSize(V - 8, H - 16)
  p:SetPoint("LEFT")
  p:SetClipsChildren(true)
  p:SetPoint("LEFT", 8, 0)
  B.Carte(p, 8, 1, 1, 1, .06)
  f.modele = CreateFrame("PlayerModel", nil, p)
  f.modele:SetAllPoints(p)
  f.modele:SetScript("OnModelLoaded", function(s) s:SetPortraitZoom(1) end)
  f.sans = B.Image(p, "scroll-text", 46)
  f.sans:SetPoint("CENTER")
  p:EnableMouse(true)
  p:SetScript("OnEnter", function(s)
    if (recit or "") == "" then return end
    GameTooltip:SetOwner(s, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPLEFT", f.bas, "BOTTOMLEFT", 0, -6)
    GameTooltip:SetText(UnitName("questnpc") or UnitName("npc") or "", 1, 1, 1)
    GameTooltip:AddLine(recit, .86, .9, .93, true)
    GameTooltip:SetMinimumWidth(420)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() GameTooltip:SetMinimumWidth(0) end)

  local x, l = V + 18, L - V - 18 - 196
  f.nom = B.Texte(f, 13, "LEFT") f.nom:SetPoint("TOPLEFT", x, -7) f.nom:SetTextColor(.6, .68, .74)
  f.titre = B.Texte(f, 21, "LEFT") f.titre:SetPoint("TOPLEFT", x, -21) f.titre:SetWordWrap(false)
  f.niveau = B.Texte(f, 14, "LEFT") f.niveau:SetPoint("LEFT", f.titre, "RIGHT", 14, -1)
  f.objectif = B.Texte(f, 16, "LEFT") f.objectif:SetPoint("TOPLEFT", x, -50) f.objectif:SetSize(l, 40) f.objectif:SetJustifyV("TOP")
  f.oui = B.Bouton(f, 170, 44, "", function() if main then main() end end, true) f.oui:SetPoint("TOPRIGHT", -12, -8)
  f.non = B.Bouton(f, 170, 28, "", function() PlaySound(SOUNDKIT.IG_QUEST_CANCEL) f:Hide() end) f.non:SetPoint("BOTTOMRIGHT", -12, 8)
  f.aide = B.Texte(f.oui, 13, "CENTER") f.aide:SetPoint("BOTTOM", 0, 3) f.aide:SetText("Espace") f.aide:SetTextColor(.1, .2, .28) f.aide:SetShadowColor(0, 0, 0, 0)

  f.bas = CreateFrame("Frame", nil, f)
  f.bas:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -6)
  f.bas:SetSize(L, 1)
  f.bas:EnableMouse(true)
  f.bas.fond = B.Carte(f.bas, 14, B.FOND[1], B.FOND[2], B.FOND[3], .92)
  local g = CreateFrame("Frame", nil, f) g:SetSize(L, 1) g:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -6) g:EnableMouse(true) g:Hide() f.page_ = g
  B.Carte(g, 14, B.FOND[1], B.FOND[2], B.FOND[3], .94)
  g.z = B.Zone(g, LP - 60, 100) g.z:SetPoint("TOPLEFT", V + 18, -15)
  g.suite = B.Texte(g, 14, "CENTER") g.suite:SetPoint("BOTTOM", 0, 9) g.suite:SetText("La suite plus bas") g.suite:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  g.t = B.Texte(g.z.c, 17, "LEFT") g.t:SetPoint("TOPLEFT") g.t:SetWidth(LP - 66) g.t:SetSpacing(7) g.t:SetTextColor(.88, .92, .95)
  local li = CreateFrame("Button", nil, f) li:SetSize(130, 22) li:SetPoint("TOPRIGHT", -198, -6) f.lire = li
  li.t = B.Texte(li, 14, "RIGHT") li.t:SetPoint("RIGHT") li.t:SetTextColor(.7, .78, .83)
  li:SetScript("OnEnter", function() li.t:SetTextColor(1, 1, 1) end) li:SetScript("OnLeave", function() li.t:SetTextColor(.7, .78, .83) end)
  li:SetScript("OnClick", function() B.db.queteTexte = not B.db.queteTexte or nil lecture() end)
  f.groupes_ = {} for k = 1, 2 do local t = B.Texte(f.bas, 14, "LEFT", "SemiBold") t:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) t:Hide() f.groupes_[k] = t end
  f.gain = B.Texte(f.bas, 15, "LEFT") f.gain:SetPoint("TOPLEFT", 12, -8)

  f.maj = B.Garde("choix de récompense", function() if mode == "rendre" then rendre() lecture() end end)
  f:SetScript("OnUpdate", function(_, dt)
    f.o = B.Vers(f.o, f.but, dt, 16)
    f:SetAlpha(f.o)
    B.dialogueVu = f.o -- la flèche du guide est à la même place : elle s'efface d'autant
    -- Animation d'entrée depuis le haut.
    f:ClearAllPoints()
    f:SetPoint("TOP", 0, -14 + 26 * (1 - f.o))
    if f.but == 0 and f.o < .03 then attente = nil mode = nil f:Hide() end
  end)
  -- Échap, « Au revoir » ou un autre écran : on prévient le jeu que la conversation est finie.
  f:SetScript("OnHide", function()
    local m = mode
    mode, f.o, f.but = nil, 0, 0
    B.dialogueVu = 0
    GameTooltip:Hide()
    if m == "dialogue" then C_GossipInfo.CloseGossip() elseif m then CloseQuest() end
  end)
  -- Espace : l'action principale. 1 à 9 : les choix. Toute autre touche continue vers le jeu.
  f:SetScript("OnKeyDown", function(_, k)
    if InCombatLockdown() then return end
    local fait
    if GetTime() - f.depuis > .35 and f.but == 1 and not IsModifierKeyDown() then
      local b = tonumber(k) and rangs[tonumber(k)]
      if k == "SPACE" and f.oui:IsShown() and not f.delicat_ then fait = main elseif b and b:IsShown() then fait = b.fait end
    end
    f:SetPropagateKeyboardInput(fait == nil)
    if fait then fait() end
  end)
  f:Hide()

  local function fini(m) if mode and (m == "dialogue") == (mode == "dialogue") then mode = nil ferme() end end
  local e = CreateFrame("Frame")
  for n in pairs(ACTION) do e:RegisterEvent(n) end
  for _, n in ipairs({ "QUEST_FINISHED", "GOSSIP_CLOSED", "QUEST_ITEM_UPDATE", "PLAYER_REGEN_DISABLED" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("quêtes", function(_, n)
    if n == "QUEST_FINISHED" then fini("quete")
    elseif n == "GOSSIP_CLOSED" then fini("dialogue")
    -- En entrant en combat, le clavier est rendu avant que le jeu ne verrouille.
    elseif n == "PLAYER_REGEN_DISABLED" then if f.clavier then f:SetPropagateKeyboardInput(true) f:EnableKeyboard(false) f.clavier = false f.aide:Hide() end
    elseif n == "QUEST_ITEM_UPDATE" then
      -- Les objets arrivent parfois après l'ouverture : on redessine sans perdre le choix.
      if mode == "offre" then offre(true) elseif mode == "rendre" then rendre() elseif mode == "encours" and not (IsQuestCompletable() and (GetQuestMoneyToGet() or 0) == 0) then encours() end
    else ouvre(n) B.Note("barre de quête", "ouverte par " .. n) end
  end))
  QuestFrame:UnregisterAllEvents()
  GossipFrame:UnregisterAllEvents()
  CustomGossipFrameManager:UnregisterAllEvents()
end }
