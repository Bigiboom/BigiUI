local _, B = ...
-- Habillage des éléments Blizzard conservés : police, infobulles, bulles, discussion, suivi de quêtes, fenêtres.
-- Règle : on n'écrit rien dans les tables de Blizzard et on ne déplace rien. On efface ses décors et on pose nos aplats.
local FOND = { .03, .045, .065 }
local fait = setmetatable({}, { __mode = "k" })
local function module(nom, f) B.modules[#B.modules + 1] = { nom, function() if B.db.habillage then f() end end } end
local function efface(t) if t and t.SetAlpha then t:SetAlpha(0) end end

module("polices", function()
  local n = 0
  for _, nom in ipairs(GetFonts()) do
    local o = _G[nom]
    if type(o) == "table" and o.GetFont then
      local _, taille, style = o:GetFont()
      if taille and taille > 0 then o:SetFont(B.POLICE, taille, style or "") n = n + 1 end
    end
  end
  B.Note("polices", n .. " remplacées")
end)

module("infobulles", function()
  local mes = {}
  local function habille(t)
    if not t or t:IsForbidden() or not t.NineSlice then return end
    efface(t.NineSlice)
    if mes[t] then return end
    mes[t] = B.Carte(t, 8, FOND[1], FOND[2], FOND[3], .95, "BACKGROUND", -8)
    B.Bord(t, 8, 1, 1, 1, .12)
  end
  hooksecurefunc("SharedTooltip_SetBackdropStyle", B.Garde("infobulle", function(t, _, integre) if not integre and not t.IsEmbedded then habille(t) end end))
  for _, n in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "WorldMapTooltip" }) do habille(_G[n]) end
  local b = GameTooltipStatusBar
  if b then b:SetStatusBarTexture(B.BLANC) b:SetHeight(4) end
end)

-- Bulles de dialogue : fond plat, texte plus grand. Interdit par le jeu dans les donjons.
module("bulles", function()
  C_Timer.NewTicker(.1, B.Garde("bulles", function()
    for _, b in ipairs(C_ChatBubbles.GetAllChatBubbles()) do
      local c = not b:IsForbidden() and b:GetChildren()
      if c and not fait[c] and c.String then
        fait[c] = true
        for _, t in ipairs({ c:GetRegions() }) do if t ~= c.String then efface(t) end end
        c.String:SetFont(B.POLICE, 15, "")
        local f = c:CreateTexture(nil, "BACKGROUND", nil, -8)
        B.Arrondi(f, 8):SetVertexColor(FOND[1], FOND[2], FOND[3], .85)
        f:SetPoint("TOPLEFT", c.String, -10, 8)
        f:SetPoint("BOTTOMRIGHT", c.String, 10, -8)
      end
    end
  end))
end)

module("discussion", function()
  if not B.db.discussion then return end
  local function un(nom)
    local f = _G[nom]
    if not f or fait[f] then return end
    fait[f] = true
    for _, t in ipairs(CHAT_FRAME_TEXTURES) do efface(_G[nom .. t]) end
    local _, taille, style = f:GetFont()
    f:SetFont(B.POLICE, B.db.discussionTaille ~= 14 and B.db.discussionTaille or taille and taille > 0 and taille or 14, style or "")
    f:SetShadowColor(0, 0, 0, 1)
    f:SetShadowOffset(1, -1)
    local o = _G[nom .. "Tab"]
    if o then for _, t in ipairs({ o:GetRegions() }) do if t:GetObjectType() == "Texture" then efface(t) end end end
    local s = _G[nom .. "EditBox"]
    if s then
      for _, t in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do efface(_G[nom .. "EditBox" .. t]) end
      s:SetFont(B.POLICE, 15, "")
      B.Aplat(s, FOND[1], FOND[2], FOND[3], .85)
    end
  end
  local function tous() for _, n in ipairs(CHAT_FRAMES) do un(n) end end
  tous()
  local e, o = CreateFrame("Frame"), 0
  e:RegisterEvent("UPDATE_CHAT_WINDOWS") e:RegisterEvent("PLAYER_ENTERING_WORLD") e:RegisterEvent("CHAT_MSG_WHISPER")
  e:SetScript("OnEvent", B.Garde("discussion", tous))
  -- Les boutons de la discussion n'apparaissent qu'à l'approche. Les messages s'effacent seuls, comme d'origine.
  e:SetScript("OnUpdate", B.Garde("boutons de discussion", function(_, dt)
    o = B.Vers(o, (not B.db.discussionBoutons or ChatFrame1:IsMouseOver(40, -30, -40, 20)) and 1 or 0, dt, 9)
    for _, n in ipairs(CHAT_FRAMES) do local b = _G[n .. "ButtonFrame"] if b then b:SetAlpha(o) end end
    for _, n in ipairs({ "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton" }) do if _G[n] then _G[n]:SetAlpha(o) end end
  end))
end)

module("suivi de quêtes", function()
  local s = ObjectiveTrackerFrame
  if not s then return end
  local function net(f)
    local h = f.Header
    if h and h.Background and not fait[h] then
      fait[h] = true
      efface(h.Background)
      local l = h:CreateTexture(nil, "ARTWORK")
      l:SetColorTexture(B.GLACE[1], B.GLACE[2], B.GLACE[3], .35)
      l:SetHeight(1)
      l:SetPoint("BOTTOMLEFT", 0, 2)
      l:SetPoint("BOTTOMRIGHT", 0, 2)
      if h.Text then h.Text:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) end
    end
    if f.NineSlice then efface(f.NineSlice) end
  end
  local o = 1
  C_Timer.NewTicker(1, B.Garde("suivi de quêtes", function() net(s) for _, m in ipairs({ s:GetChildren() }) do net(m) end end))
  CreateFrame("Frame"):SetScript("OnUpdate", B.Garde("suivi en combat", function(_, dt)
    o = B.Vers(o, InCombatLockdown() and not s:IsMouseOver(20, -20, -20, 20) and B.db.suiviCombat or 1, dt, 5)
    s:SetAlpha(o * B.Opacite("suivi"))
  end))
end)

-- Fenêtres du jeu -----------------------------------------------------------
-- Décors reconnus par leur rôle (nom de la pièce) ou par leur image.
local PIECES = { "Bg", "TopTileStreaks", "PortraitContainer", "portrait", "Portrait", "BackgroundTile", "BorderFrame", "FilligreeOverlay", "TopBackgroundStrip", "TopBackgroundStripBottomEdge", "ArtOverlayFrame",
  "BackgroundOverlay", "ClassBackground", "StoneBg", "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight", "BottomInset", "Shadow", "ShadowOverlay" }
local DECORS = { "^ui%-frame", "^_ui%-frame", "^!ui%-frame", "^ui%-dialogbox", "%-background", "background%-", "_background", "^common%-insideframe", "^common%-framedivider", "parchment", "^collections%-", "^_collections", "^groupfinder%-stat", "^!?_?bank%-frame",
  "stonebg", "%-bg$", "^ui%-character%-info%-general", "^ui%-character%-info%-title", "^ui%-character%-info%-scrollline", "^professions%-background", "^auctionhouse%-background", "^_search%-rowbg", "^bag%-border", "^talents%-divider", "^legacy%-tree%-frame",
  "ui%-panel%-?button", "ui%-dialogbox", "framegeneral", "paperdollinfoframe", "ui%-taxiframe", "merchantframe\\", "mailframe\\ui%-mailframe" }
-- Un courrier ou un livre s'écrit en brun sur du papier : sans son papier, il deviendrait illisible.
local PAPIER = { "stationery", "itemtext", "questbg" }
local TROIS = { "Left", "Middle", "Right", "Mid", "Center", "LeftDisabled", "MiddleDisabled", "RightDisabled", "HighlightLeft", "HighlightMiddle", "HighlightRight" }

local function decor(t)
  local n = t.GetAtlas and t:GetAtlas() or t.GetTextureFilePath and t:GetTextureFilePath()
  if type(n) ~= "string" then return end
  n = n:lower()
  for _, m in ipairs(PAPIER) do if n:find(m) then return end end
  for _, m in ipairs(DECORS) do if n:find(m) then return true end end
end
local function trois(f) for _, k in ipairs(TROIS) do efface(f[k]) end end
local function boutonTexte(b)
  trois(b)
  for _, k in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do if b[k] then efface(b[k](b)) end end
  local onglet = b.LeftActive
  -- Repeindre une image de Blizzard efface son nom d'atlas et casse son code : on la rend invisible et on pose la nôtre.
  for _, k in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do efface(b[k]) end
  B.Lamelle(b, .6, .75, .85, onglet and .08 or .2, "BACKGROUND", -7)
  if onglet then
    -- L'onglet ouvert : une lueur et un trait de lumière.
    local a = B.Lamelle(b, B.GLACE[1], B.GLACE[2], B.GLACE[3], .3, "BACKGROUND", -6)
    local function suit() a:SetShown(onglet:IsShown()) end
    for _, m in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(onglet, m, suit) end
    suit()
  end
  B.Lamelle(b, B.GLACE[1], B.GLACE[2], B.GLACE[3], .42, "HIGHLIGHT")
end
local function croix(b)
  for _, k in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do if b[k] then efface(b[k](b)) end end
  local i = B.Image(b, "x", 16, "OVERLAY")
  i:SetPoint("CENTER")
  local s = b:CreateTexture(nil, "HIGHLIGHT")
  s:SetAllPoints()
  B.Arrondi(s, 6):SetVertexColor(1, .45, .4, .35)
end
local function traite(f, genre)
  local nom = f.GetDebugName and f:GetDebugName() or ""
  if genre == "Button" or genre == "CheckButton" or genre == "ItemButton" or genre == "DropdownButton" then
    if nom:find("CloseButton$") then croix(f) return end
    local icone = f.icon or f.Icon or f.IconTexture
    if icone then
      -- Case d'objet : l'icône seule, sur un fond plat. La couleur de qualité de Blizzard reste.
      if f.GetNormalTexture then efface(f:GetNormalTexture()) end
      if f.IconBorder or f.Count then B.Carte(f, 6, 1, 1, 1, .06, "BACKGROUND", -8) if icone.SetTexCoord and not icone:GetAtlas() then icone:SetTexCoord(.07, .93, .07, .93) end end
    elseif genre == "Button" and (f.Left and (f.Right or f.Middle) or f.LeftActive) then boutonTexte(f)
    end
    return
  end
  if genre == "EditBox" then
    if f.Left or f.Middle or f.Mid then trois(f) local t = B.Carte(f, 6, 1, 1, 1, .08) t:ClearAllPoints() t:SetPoint("TOPLEFT", -4, 0) t:SetPoint("BOTTOMRIGHT", 2, 0) end
    return
  end
  if f.Track and f.Track.Thumb then
    local p = f.Track.Thumb
    for _, k in ipairs({ "Begin", "Middle", "End" }) do efface(f.Track[k]) efface(p[k]) end
    local t = B.Arrondi(p:CreateTexture(nil, "OVERLAY"), 3)
    t:SetPoint("TOP") t:SetPoint("BOTTOM") t:SetWidth(6)
    t:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3], .5)
    return
  end
  if f.NineSlice then efface(f.NineSlice) end
  for _, k in ipairs(PIECES) do efface(f[k]) end
end
local SAUT = { PlayerModel = true, ModelScene = true, DressUpModel = true, Cooldown = true, TabardModel = true, CinematicModel = true, MovieFrame = true }
local function parcourt(f, prof)
  if prof > 12 or f:IsForbidden() then return end
  local genre = f:GetObjectType()
  if SAUT[genre] then return end
  if not fait[f] then fait[f] = true traite(f, genre) end
  for _, t in ipairs({ f:GetRegions() }) do
    if not fait[t] and t:GetObjectType() == "Texture" then
      local n = t:GetAtlas() or t:GetTexture()
      -- Une image pas encore chargée sera revue au passage suivant.
      if n then fait[t] = true if decor(t) then efface(t) end end
    end
  end
  for _, c in ipairs({ f:GetChildren() }) do parcourt(c, prof + 1) end
end

module("fenêtres", function()
  local suivies, vues = {}, {}
  -- La carte a son module, les quêtes ont leur barre.
  local EXCLUES = { WorldMapFrame = true, QuestFrame = true, GossipFrame = true, CinematicFrame = true, EditModeManagerFrame = true }
  -- Une fenêtre que nos écrans remplacent reste ouverte, invisible : inutile de l'habiller.
  local function cachee(w) return (w:GetEffectiveAlpha() or 1) < .01 end
  local passe = B.Garde("fenêtre du jeu", function(w) parcourt(w, 0) end)
  local function prend(nom, w)
    w = w or _G[nom]
    if EXCLUES[nom] or suivies[nom] or type(w) ~= "table" or not w.HookScript or w:IsForbidden() then return end
    suivies[nom] = w
    B.Ombre(w)
    B.Carte(w, 14, FOND[1], FOND[2], FOND[3], .97, "BACKGROUND", -7)
    -- Même traitement que les écrans BIGILUA : lueur de fond, filet supérieur, reflet à l'ouverture.
    local j = CreateFrame("Frame", nil, w) j:SetAllPoints() j:SetFrameLevel(math.min(9000, w:GetFrameLevel() + 60)) j:EnableMouse(false)
    local fond = B.Lumiere(w, "lueur", 10, 10, B.GLACE, .1, "BACKGROUND", -6) fond:ClearAllPoints() fond:SetAllPoints()
    local filet = B.Lumiere(j, "fuite", 10, 2, B.GLACE, .9, "OVERLAY") filet:SetPoint("TOPLEFT", 14, 0)
    local lame = B.Lumiere(j, "rayon", 10, 10, B.GLACE, .5, "OVERLAY", 2) lame:SetAlpha(0)
    local coupe = j:CreateMaskTexture() coupe:SetTexture(B.BLANC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") coupe:SetAllPoints() lame:AddMaskTexture(coupe)
    local function eclaire()
      local l, h = w:GetWidth(), w:GetHeight()
      if not B.Connu(l) or l < 60 then return end
      lame:SetSize(h * .7, h * 1.4)
      B.Tween(j, "m_e", 0, 1, .7, function(_, v)
        filet:SetWidth(math.max(1, (l - 28) * v)) fond:SetAlpha(.1 * v)
        lame:SetPoint("CENTER", j, "LEFT", -h * .3 + (l + h * .6) * v, 0) lame:SetAlpha(math.sin(v * math.pi) * .4)
      end, 0, B.Douce)
    end
    local function montre() if cachee(w) then return end eclaire() passe(w) C_Timer.After(.05, function() passe(w) end) if not vues[nom] then vues[nom] = true B.Note("fenêtre " .. nom, "habillée") end end
    w:HookScript("OnShow", montre)
    if w:IsShown() then montre() end
  end
  B.HabilleFenetre = prend
  local function cherche()
    if B.db.fenetres then for _, n in ipairs({ "MerchantFrame", "LootFrame", "ClassTrainerFrame", "ContainerFrameCombinedBags" }) do EXCLUES[n] = true end end
    for nom in pairs(UIPanelWindows) do prend(nom) end
    for _, nom in ipairs({ "PlayerSpellsFrame", "ProfessionsFrame", "ProfessionsBookFrame", "LegacySystemFrame", "PVEFrame", "LFGParentFrame", "CommunitiesFrame", "CollectionsJournal", "FriendsFrame", "BankFrame", "GameMenuFrame", "SettingsPanel",
      "ContainerFrameCombinedBags", "LootFrame", "GroupLootHistoryFrame", "ReadyCheckFrame", "TimeManagerFrame", "AddonList", "StackSplitFrame", "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4", "LFGListInviteDialog", "PVPReadyDialog", "LFGDungeonReadyDialog", "LFDRoleCheckPopup", "QuestLogPopupDetailFrame", "OpenMailFrame", "KeyBindingFrame" }) do prend(nom) end
    for i = 1, 4 do prend("StaticPopup" .. i) end
    if not B.db.fenetres then for i = 1, 13 do prend("ContainerFrame" .. i) end end
  end
  cherche()
  local e = CreateFrame("Frame")
  e:RegisterEvent("ADDON_LOADED")
  e:SetScript("OnEvent", B.Garde("recherche des fenêtres", cherche))
  -- Les listes se remplissent après l'ouverture : une passe légère, hors combat, tant que la fenêtre est ouverte.
  -- Boîtes de dialogue sans nom connu (changement de monde, avis du serveur) : reconnues à leur bordure et à leurs boutons.
  local COUCHES, vus = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true }, setmetatable({}, { __mode = "k" })
  local function dialogues()
    for _, w in ipairs({ UIParent:GetChildren() }) do
      if not vus[w] and not w:IsForbidden() and COUCHES[w:GetFrameStrata()] and w:IsVisible() then
        vus[w] = true
        local n = w:GetName() or ""
        local bord = w.Border or w.BorderFrame or w.NineSlice or w.DialogBG or w.Bg or w.backdropInfo
        if bord and not n:find("^BIGILUA") and not suivies[n] then prend(n ~= "" and n or tostring(w), w) B.Note("dialogue", (n ~= "" and n or "sans nom") .. " habillé") end
      end
    end
  end
  C_Timer.NewTicker(.4, B.Garde("dialogues", dialogues))
  C_Timer.NewTicker(.4, function() if not InCombatLockdown() then for _, w in pairs(suivies) do if w:IsVisible() and not cachee(w) then passe(w) end end end end)
end)
