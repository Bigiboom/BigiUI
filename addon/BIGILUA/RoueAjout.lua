local _, B = ...
-- Remplir la roue sans ouvrir les réglages : touche de la roue sur un sort ou un objet survolé, ou dépôt sur la cible
-- qui apparaît dès qu'un sort est tenu à la souris. Le même geste retire ce qui s'y trouve déjà.
local AB = C_ActionBar
local ROUGE = { 1, .62, .5 }

-- Où se trouve cette action : « roue » avec sa case, « touche », ou rien.
function B.RoueOu(genre, id)
  for _, g in ipairs(B.roueContenu or {}) do
    for _, s in ipairs(g.l) do
      local t, i = GetActionInfo(s)
      if t == genre and i == id then return "roue", s end
    end
  end
  for _, b in ipairs(B.BARRES) do
    for s = b[2], b[2] + 11 do
      local t, i = GetActionInfo(s)
      if t == genre and i == id then return "touche", s end
    end
  end
end

-- Dépose dans la roue ce que tient la souris. Rend vrai, ou faux et la raison.
function B.RoueDepose()
  if InCombatLockdown() then return false, "La roue se change hors combat." end
  if not GetCursorInfo() then return false end
  local libre
  -- La barre principale change avec les postures : elle ne sert pas de réserve.
  for b = 2, #B.BARRES do
    for i = 1, 12 do
      local s = B.BARRES[b][2] + i - 1
      if not libre and not AB.HasAction(s) and not GetBindingKey(B.BARRES[b][1] .. i) then libre = s end
    end
  end
  if not libre then return false, "Aucune case libre. Retirez une action de la roue ou d'une barre." end
  PlaceAction(libre)
  B.RoueRemplit()
  local double = B.roueDoubles and B.roueDoubles[libre]
  -- La roue garde la première case venue : le double peut aussi être celle d'avant.
  local cle = B.CleAction(libre)
  if cle then for _, b in ipairs(B.BARRES) do for s = b[2], b[2] + 11 do if s ~= libre and AB.HasAction(s) and B.CleAction(s) == cle then double = true end end end end
  if double then
    PickupAction(libre) ClearCursor() B.RoueRemplit()
    return false, "Cette action a déjà une touche ou se trouve déjà dans la roue."
  end
  return true, nil, libre
end

-- Réponse sous la souris : l'icône et trois mots, qui montent et s'effacent.
local mot
local function monte(f, v)
  f:SetAlpha(v < .15 and v / .15 or v > .6 and (1 - v) / .4 or 1)
  f:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", f.x, f.y + 26 + 26 * v)
end
function B.RoueDit(texte, icone, c)
  if not mot then
    mot = CreateFrame("Frame", nil, UIParent) mot:SetSize(20, 34) mot:SetFrameStrata("TOOLTIP")
    local n = mot:CreateTexture(nil, "BACKGROUND") n:SetTexture(B.IMG .. "lueur") n:SetVertexColor(0, 0, 0, .8) n:SetPoint("CENTER") mot.n = n
    mot.i = mot:CreateTexture(nil, "ARTWORK") mot.i:SetSize(28, 28) mot.i:SetPoint("LEFT") mot.i:SetTexCoord(.07, .93, .07, .93) B.Rond(mot.i)
    mot.t = B.Texte(mot, 16, "LEFT", "SemiBold")
  end
  c = c or B.GLACE
  mot.i:SetTexture(icone) mot.i:SetShown(icone ~= nil)
  mot.t:ClearAllPoints() mot.t:SetPoint("LEFT", icone and 36 or 0, 0)
  mot.t:SetText(texte) mot.t:SetTextColor(c[1], c[2], c[3])
  local l = mot.t:GetStringWidth() + (icone and 36 or 0)
  mot:SetWidth(l) mot.n:SetSize(l + 120, 80)
  local e = UIParent:GetEffectiveScale()
  local x, y = GetCursorPosition()
  mot.x, mot.y = x / e, y / e
  mot:ClearAllPoints() mot:Show()
  B.Tween(mot, "v", 0, 1, #texte > 40 and 2.6 or 1.3, monte, 0, function(x_) return x_ end, function(f) f:Hide() end)
end

-- Survol -----------------------------------------------------------------------
-- o : { genre, id, icone, prend } ; « prend » met l'action sur la souris.
local function consigne()
  if B.roueSurvol and B.roueSurvol.bulle then B.roueSurvol.bulle() end
  local o = B.roueSurvol
  if not o then return end
  local ou = B.RoueOu(o.genre, o.id)
  if ou == "touche" then return end
  local k = GetBindingText(B.db.roue)
  GameTooltip:AddLine(k .. (ou == "roue" and " : retirer de la roue" or " : mettre dans la roue"), B.GLACE[1], B.GLACE[2], B.GLACE[3])
  GameTooltip:Show()
end
function B.RoueSurvol(o)
  if InCombatLockdown() or B.roueVue or not B.roueContenu or B.manette then o = nil end
  if o == B.roueSurvol then return end
  B.roueSurvol = o
  B.RoueTouche()
  if o then consigne() end
end
local function bascule()
  local o = B.roueSurvol
  if not o or InCombatLockdown() then return end
  local ou, s = B.RoueOu(o.genre, o.id)
  if ou == "touche" then B.RoueDit("A déjà une touche", o.icone, ROUGE) return end
  ClearCursor()
  if ou == "roue" then
    PickupAction(s) ClearCursor() B.RoueRemplit()
    B.RoueDit("Retiré de la roue", o.icone, ROUGE)
    consigne()
    return
  end
  o.prend()
  local ok, raison = B.RoueDepose()
  if not ok then ClearCursor() end
  if ok then consigne() end
  B.RoueDit(ok and "Dans la roue" or raison or "Ne se place pas dans la roue", o.icone, not ok and ROUGE or nil)
end

B.modules[#B.modules + 1] = { "ajout à la roue", function()
  if not B.roueContenu then return end
  local b = CreateFrame("Button", "BIGILUARoueAjout", UIParent) b:SetSize(1, 1) b:SetPoint("BOTTOMLEFT") b:RegisterForClicks("AnyDown")
  b:SetScript("OnClick", B.Garde("ajout à la roue", bascule))
  -- Le jeu réécrit l'infobulle d'un objet de sac plusieurs fois par seconde : la consigne doit suivre.
  if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(t) if t == GameTooltip and B.roueSurvol and B.roueSurvol.genre == "item" then consigne() end end)
  end

  -- Cible de dépôt : absente tant que rien n'est tenu, donc jamais dans le passage.
  local r = B.Racine("BIGILUACibleRoue", "tailleRoue")
  r:SetFrameStrata("FULLSCREEN")
  local c = CreateFrame("Button", nil, r) c:SetSize(84, 84) c:SetPoint("BOTTOM", 0, 236) c:Hide()
  B.roueCible = c
  local halo = B.Lumiere(c, "lueur", 210, 210, B.GLACE, .45, "BACKGROUND") halo:SetPoint("CENTER")
  local fond = B.Image(c, "rond", nil, "BACKGROUND") fond:SetAllPoints() fond:SetVertexColor(.03, .045, .062, .94)
  local bord = B.Image(c, "anneau", nil, "OVERLAY") bord:SetPoint("TOPLEFT", -4, 4) bord:SetPoint("BOTTOMRIGHT", 4, -4) bord:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  local signe = B.Image(c, "circle-dot-dashed", 38, "ARTWORK") signe:SetPoint("CENTER") signe:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3])
  local nom = B.Texte(c, 15, "CENTER", "SemiBold") nom:SetPoint("TOP", c, "BOTTOM", 0, -6) nom:SetText("Déposer dans la roue")
  local function grandit(_, v) c:SetScale(1 + .14 * v) halo:SetAlpha(.45 + .4 * v) end
  c:SetScript("OnEnter", function() B.Ressort(c, "m_g", 1, grandit, 420, 20) end)
  c:SetScript("OnLeave", function() B.Ressort(c, "m_g", 0, grandit, 300, 26) end)
  c:SetScript("OnUpdate", function(_, dt) c.tour = (c.tour or 0) + dt * .5 signe:SetRotation(-c.tour) end)
  local function pose()
    local genre, id = GetCursorInfo()
    if not genre then return end
    local ok, raison, s = B.RoueDepose()
    if ok then B.RoueDit("Dans la roue", B.IconeAction(s)) elseif raison then B.RoueDit(raison, nil, ROUGE) end
  end
  c:SetScript("OnReceiveDrag", pose) c:SetScript("OnClick", pose)
  local BONS = { spell = true, macro = true, companion = true, mount = true, flyout = true }
  local function montre()
    local genre, id = GetCursorInfo()
    -- Une pièce d'équipement rangée d'un sac à l'autre n'a rien à faire dans la roue.
    local bon = BONS[genre] or genre == "item" and id and C_Item.GetItemSpell(id) ~= nil
    c:SetShown(bon and B.roueContenu ~= nil and not B.manette and not InCombatLockdown() and true or false)
  end
  c.m_g = 0 c:SetScript("OnShow", function() B.Tween(c, "m_o", 0, 1, .18, function(_, v) c:SetAlpha(v) end) end)
  local e = CreateFrame("Frame")
  for _, n in ipairs({ "CURSOR_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do e:RegisterEvent(n) end
  e:SetScript("OnEvent", B.Garde("cible de la roue", function(_, n)
    -- Dernier instant avant le verrou du combat : la touche rouvre la roue.
    if n == "PLAYER_REGEN_DISABLED" then B.RoueSurvol(nil) c:Hide() return end
    montre()
  end))
end }
