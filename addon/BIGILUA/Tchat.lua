local _, B = ...
-- Discussion : les adresses se cliquent, et tout le texte d'un onglet peut être sélectionné. Le jeu interdit de copier à la place du joueur : le texte est choisi, il reste Ctrl + C.
local connu = B.Connu
local function net(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "…"):gsub("||", "|")) end
-- Adresses d'un texte, de gauche à droite. Elles s'arrêtent à un code du jeu ; la ponctuation qui suit n'en fait pas partie.
local MOTIFS = { "https?://", "www%.", "discord%.gg/" }
local function suivante(s, i)
  while true do
    local de
    for _, m in ipairs(MOTIFS) do local a = s:find(m, i) if a and (not de or a < de) then de = a end end
    if not de then return end
    local u = s:match("^[^%s|]+", de):gsub("\194\160.*", "")
    -- Deux adresses collées par une virgule : la seconde a son propre lien.
    local autre = u:find("https?://", 5) if autre and u:sub(autre - 1, autre - 1):find("[,;]") then u = u:sub(1, autre - 1) end
    repeat
      local v = u
      u = u:gsub("[%.,;:!%?%]\"']+$", ""):gsub("\194\187$", "")
      if u:find("%)$") and select(2, u:gsub("%)", "")) > select(2, u:gsub("%(", "")) then u = u:sub(1, -2) end
    until u == v
    -- Au milieu d'un mot, ce n'est pas une adresse ; juste après une couleur, si.
    local seule = de == 1 or not s:sub(de - 1, de - 1):find("[%w/%.@_%-]") or s:sub(math.max(1, de - 2), de - 1) == "|r" or s:sub(math.max(1, de - 10), de - 1):find("^|c%x%x%x%x%x%x%x%x$")
    if seule and u:find("%w%.%w") and #u > 10 - (u:find("^h") and 0 or 3) then return de, u end
    i = de + math.max(1, #u)
  end
end
function B.Adresses(s)
  local l, deja = {}, {}
  if type(s) ~= "string" then return l end
  local de, u = suivante(s, 1)
  while de do
    if not deja[u] then deja[u] = true l[#l + 1] = u end
    de, u = suivante(s, de + #u)
  end
  return l
end
local function lie(s)
  if s:find("|H", 1, true) then return s end
  local t, i = {}, 1
  local de, u = suivante(s, 1)
  while de do
    t[#t + 1] = s:sub(i, de - 1) .. "|cff9fd8ff|Haddon:BIGILUA:" .. u .. "|h" .. u .. "|h|r"
    i = de + #u
    de, u = suivante(s, i)
  end
  return table.concat(t) .. s:sub(i)
end
B.LieAdresses = lie

-- Petit cadre : une ligne sélectionnée, ou un onglet entier.
local f
local function cadre()
  if f then return f end
  f = B.Fen({ cle = "copie", titre = "Copier", l = 640, h = 470, y = 40, maj = function() end })
  local dos = CreateFrame("Frame", nil, f) dos:SetPoint("TOPLEFT", -34, 26) dos:SetPoint("BOTTOMRIGHT", 34, -30) dos:SetFrameLevel(math.max(1, f:GetFrameLevel() - 1)) dos:EnableMouse(true)
  B.Carte(dos, 14, .03, .045, .062, .96) B.Bord(dos, 14, 1, 1, 1, .1)
  f.dit = B.Texte(f, 15, "LEFT") f.dit:SetPoint("TOPLEFT", 1, -48) f.dit:SetTextColor(.7, .78, .83)
  local s = CreateFrame("ScrollFrame", nil, f) s:SetPoint("TOPLEFT", 0, -78) s:SetSize(630, 384)
  local e = CreateFrame("EditBox", nil, s) e:SetSize(620, 384) e:SetMultiLine(true) e:SetAutoFocus(false) e:SetMaxLetters(0)
  e:SetFont(B.POLICE, 14 * B.CORPS, "") e:SetTextColor(.9, .94, .96) B.SuitTexte(e)
  s:SetScrollChild(e)
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, d) s:SetVerticalScroll(math.max(0, math.min(math.max(0, (e:GetHeight() or 0) - s:GetHeight()), s:GetVerticalScroll() - d * 60))) end)
  s:SetScript("OnMouseDown", function() e:SetFocus() end)
  -- Le texte affiché reste celui d'origine : une frappe par erreur ne l'efface pas.
  e:SetScript("OnTextChanged", function(_, joueur) if joueur and f.texte_ then e:SetText(f.texte_) e:HighlightText() end end)
  -- Un combat commence : le clavier revient au personnage.
  e:RegisterEvent("PLAYER_REGEN_DISABLED") e:SetScript("OnEvent", function() e:ClearFocus() end)
  e:SetScript("OnEscapePressed", function() f.temoin:Hide() end)
  f.e, f.s = e, s
  return f
end
function B.Copie(texte, dit)
  if not texte or texte == "" then return end
  if InCombatLockdown() then UIErrorsFrame:AddMessage("BigiUI : la copie se fait hors combat.", 1, .5, .4) return end
  cadre()
  f.texte_ = texte
  -- Une seule adresse : un petit cadre suffit.
  local haut = texte:find("\n", 1, true) and 470 or 110
  f:SetHeight(haut) f.s:SetHeight(haut - 86)
  f.dit:SetText(dit or "Ctrl + C pour copier")
  if not f.temoin:IsShown() then f.temoin:Show() end
  f.e:SetText(texte) f.e:SetFocus() f.e:HighlightText()
  -- Les derniers messages sont en bas.
  C_Timer.After(.05, function() f.s:SetVerticalScroll(math.max(0, (f.e:GetHeight() or 0) - f.s:GetHeight())) end)
end
-- Texte d'un onglet, du plus ancien au plus récent. Un message que le jeu protège est sauté.
function B.TexteOnglet(c)
  local l, n = {}, c.GetNumMessages and c:GetNumMessages() or 0
  if not connu(n) then return "" end
  for i = math.max(1, n - 299), n do
    local ok, s = pcall(c.GetMessageInfo, c, i)
    if ok and connu(s) and type(s) == "string" then l[#l + 1] = net(s) end
  end
  return table.concat(l, "\n")
end

B.modules[#B.modules + 1] = { "liens du chat", function()
  local pose = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
  if not pose then return end
  local function filtre(_, _, texte, ...)
    -- Le jeu protège les messages pendant certains combats : ils passent tels quels.
    if not connu(texte) or type(texte) ~= "string" or not (texte:find("://", 1, true) or texte:find("www.", 1, true) or texte:find("discord.gg", 1, true)) then return false end
    local neuf = lie(texte)
    if neuf == texte then return false end
    return false, neuf, ...
  end
  for _, n in ipairs({ "SAY", "YELL", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "CHANNEL", "COMMUNITIES_CHANNEL", "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "SYSTEM" }) do pose("CHAT_MSG_" .. n, filtre) end
  hooksecurefunc("SetItemRef", B.Garde("liens du chat", function(lien)
    local u = connu(lien) and type(lien) == "string" and lien:match("^addon:BIGILUA:(.+)$")
    if u then B.Copie(u, "Adresse : Ctrl + C pour copier") end
  end))
end }

B.modules[#B.modules + 1] = { "copie du chat", function()
  if not ChatFrame1 then return end
  local r = B.Racine("BIGILUACopieChat")
  local b = CreateFrame("Button", nil, r) b:SetSize(24, 24) b:SetFrameStrata("MEDIUM") b:SetAlpha(0) b:Hide()
  local i = B.Image(b, "scroll-text", 16) i:SetPoint("CENTER") i:SetVertexColor(.8, .87, .91)
  local function vu() return SELECTED_CHAT_FRAME or ChatFrame1 end
  b:SetScript("OnClick", B.Garde("copie du chat", function() B.Copie(B.TexteOnglet(vu()), "Les messages de l'onglet : Ctrl + C pour copier") end))
  b:SetScript("OnEnter", function() i:SetVertexColor(1, 1, 1) GameTooltip:SetOwner(b, "ANCHOR_TOP") GameTooltip:SetText("Copier la discussion", 1, 1, 1) GameTooltip:Show() end)
  b:SetScript("OnLeave", function() i:SetVertexColor(.8, .87, .91) GameTooltip:Hide() end)
  -- Visible seulement quand la souris est sur la discussion, au-dessus des messages.
  local tic, o, but = 0, 0, 0
  CreateFrame("Frame"):SetScript("OnUpdate", B.Garde("copie du chat", function(_, dt)
    tic = tic + dt
    if tic > .15 then
      tic = 0
      local c = vu()
      but = c:IsVisible() and not InCombatLockdown() and not B.Occupe() and (c:IsMouseOver(34, -4, -4, 4) or b:IsShown() and b:IsMouseOver()) and 1 or 0
      if but == 1 and o == 0 then
        local d, h, e, m = c:GetRight(), c:GetTop(), c:GetEffectiveScale(), r:GetEffectiveScale()
        if not (connu(d) and connu(h) and d and h) then but = 0 return end
        b:ClearAllPoints() b:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", d * e / m, h * e / m + 6)
      end
    end
    if o == but then return end
    o = B.Vers(o, but, dt, 10) if math.abs(o - but) < .02 then o = but end
    b:SetAlpha(o) b:SetShown(o > 0)
  end))
end }
