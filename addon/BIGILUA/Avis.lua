local _, B = ...
-- Messages courts du jeu : une ligne pour les refus, une pour les progrès. Un message répété prolonge la ligne au lieu de s'empiler.
B.modules[#B.modules + 1] = { "avis", function()
  local mode = B.db.erreurs
  local u = UIErrorsFrame
  if u and u.SetFont then u:SetFont(B.POLICE, 16 * B.CORPS, "") end
  if mode == "jeu" or not u then return end
  local r = B.Racine("BIGILUAAvis", nil, "avis")
  B.Poignee("avis", "Messages du jeu", r, "TOP", 0, -128, 520, 52)
  local lignes = {}
  for i, c in ipairs({ { 1, .5, .44 }, B.OR }) do
    local f = CreateFrame("Frame", nil, r)
    f:SetSize(620, 24) f:SetPoint("TOP", 0, -128 - (i - 1) * 26) f:SetFrameStrata("DIALOG") f:SetAlpha(0)
    local n = f:CreateTexture(nil, "BACKGROUND") n:SetTexture(B.IMG .. "lueur") n:SetVertexColor(0, 0, 0, .6) n:SetPoint("CENTER") n:SetSize(420, 46)
    f.t = B.Texte(f, 17, "CENTER") f.t:SetPoint("CENTER") f.t:SetSize(600, 22) f.t:SetWordWrap(false) f.t:SetTextColor(c[1], c[2], c[3])
    f.fin, f.o = -9, 0
    lignes[i] = f
  end
  -- Un guide affiché en haut de l'écran, à la même place : les lignes passent juste dessous. Une place choisie à la main reste.
  local bas = 0
  -- Descente nécessaire, en points de r, pour passer sous le guide affiché.
  function B.SousGuide(r)
    local bas, k = 0, r:GetEffectiveScale()
    local haut, milieu = UIParent:GetTop() * UIParent:GetEffectiveScale() - 128 * k, UIParent:GetCenter() * UIParent:GetEffectiveScale()
    for _, g in ipairs({ B.cadreGuide or false, BigiToolsGuideFrame or false }) do
      local x, y, l, h = nil, nil, nil, nil
      if g and g:IsVisible() then x, y, l, h = g:GetRect() end
      if B.Connu(x) and x then
        local e = g:GetEffectiveScale()
        if y * e < haut and (y + h) * e > haut - 52 * k and x * e < milieu + 160 * k and (x + l) * e > milieu - 160 * k then bas = math.max(bas, math.min(300, (haut - y * e) / k + 8)) end
      end
    end
    return bas
  end
  local function place() bas = B.db.places.avis and 0 or B.SousGuide(r) end
  local function dit(f, s)
    if not lignes[1]:IsShown() and not lignes[2]:IsShown() then place() end
    if s ~= f.s or f.o < .05 then f.s = s f.t:SetText(s) f.nait = GetTime() end
    f.fin = GetTime() + 1.7
    f:Show()
  end
  B.Avis = function(s) dit(lignes[2], s) end
  local function son(genre)
    if not GetGameMessageInfo then return end
    -- Le jeu rend le nom de l'erreur, puis le son, puis la voix.
    local _, bruit, voix = GetGameMessageInfo(genre)
    if voix and C_Sound and C_Sound.PlayVocalErrorSound then C_Sound.PlayVocalErrorSound(voix) elseif voix and PlayVocalErrorSoundID then PlayVocalErrorSoundID(voix) elseif bruit then PlaySound(bruit) end
  end
  u:UnregisterEvent("UI_ERROR_MESSAGE") u:UnregisterEvent("UI_INFO_MESSAGE")
  local e = CreateFrame("Frame")
  e:RegisterEvent("UI_ERROR_MESSAGE") e:RegisterEvent("UI_INFO_MESSAGE")
  e:SetScript("OnEvent", B.Garde("avis", function(_, n, genre, s)
    if not B.Connu(s) or type(s) ~= "string" then return end
    if n == "UI_INFO_MESSAGE" then dit(lignes[2], s) return end
    -- Le jeu tait lui-même quelques erreurs, comme un sort pressé pendant une incantation.
    if BLACK_LISTED_MESSAGE_TYPES and BLACK_LISTED_MESSAGE_TYPES[genre] then return end
    if mode == "aucun" then return end
    -- La voix du personnage ne répète pas la même plainte tant que la ligne est affichée.
    local neuf = s ~= lignes[1].s or GetTime() > lignes[1].fin
    dit(lignes[1], s)
    if neuf then son(genre) end
  end))
  e:SetScript("OnUpdate", function(_, dt)
    for i, f in ipairs(lignes) do if f:IsShown() then
      local v = GetTime() < f.fin and 1 or 0
      f.o = B.Vers(f.o, v, dt, v == 1 and 16 or 5)
      f:SetAlpha(f.o)
      f:SetPoint("TOP", 0, -128 - bas - (i - 1) * 26 - 6 * (1 - B.Sortie((GetTime() - (f.nait or 0)) / .25)))
      if v == 0 and f.o < .01 then f.o = 0 f:Hide() end
    end end
  end)
  B.Note("avis", "une ligne")
end }
