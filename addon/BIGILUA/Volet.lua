local _, B = ...
-- Menus de sorts du jeu (portails, auras, postures, démons…) : une action de barre qui ouvre une rangée de sorts.
-- Celui du jeu exige ses propres boutons. Celui-ci est préparé hors combat, puis s'ouvre en code sécurisé : il sert aussi en combat.
local COTE, PAS, LIGNE = 46, 54, 8
local tete, volets = nil, {}

-- Sorts connus d'un menu, chacun à son plus haut rang : le jeu les donne du plus bas au plus haut.
function B.SortsVolet(id)
  local l = {}
  local _, _, nombre, connu = GetFlyoutInfo(id)
  if not connu then return l end
  for i = 1, nombre or 0 do
    local sort, remplace, su, nom = GetFlyoutSlotInfo(id, i)
    if su and nom then
      local d = l[#l]
      if d and d.nom == nom then d.sort, d.vu = sort, remplace or sort else l[#l + 1] = { sort = sort, vu = remplace or sort, nom = nom } end
    end
  end
  return l
end
function B.NomVolet(id) return (GetFlyoutInfo(id)) end

local BASCULE = [[
  local a = self:GetEffectiveAttribute("action", button)
  if self:GetEffectiveAttribute("type", button) ~= "action" or not a then return end
  local genre, id = GetActionInfo(a)
  if genre ~= "flyout" then return end
  local v = owner:GetFrameRef("volet" .. id)
  if not v or (down and true or false) ~= (self:GetAttribute("voletAppui") and true or false) then return false end
  if OUVERT and OUVERT:IsShown() then
    OUVERT:Hide()
    if OUVERT:GetAttribute("volet") == id then return false end
  end
  OUVERT = v
  v:ClearAllPoints()
  v:SetPoint("BOTTOM", owner:GetFrameRef("lame" .. (self:GetAttribute("base") or 0)) or self, "TOP", 0, 16)
  v:Show()
  v:RegisterAutoHide(4)
  v:SetBindingClick(true, "ESCAPE", "BIGILUAVoletFerme")
  return false
]]
-- Bouton d'action qui sait ouvrir un menu. appui : à l'appui (touche) plutôt qu'au relâchement (clic).
function B.VoletPose(b, appui)
  if not tete then return end
  b:SetAttribute("voletAppui", appui or nil)
  tete:WrapScript(b, "OnClick", BASCULE)
end
-- Une touche ouvre le menu au-dessus de la lame qui la montre. Emplacement d'origine : il ne change pas avec la posture.
function B.VoletLame(emplacement, clic) if tete then tete:SetFrameRef("lame" .. emplacement, clic) end end

local function case(v, i)
  local c = CreateFrame("Button", nil, v, "SecureActionButtonTemplate")
  c:SetSize(COTE, COTE)
  c:RegisterForClicks("AnyUp")
  c:SetAttribute("useOnKeyDown", false)
  c:SetAttribute("type", "spell")
  c.c = B.Case(c, COTE) c.c:SetAllPoints()
  c:SetScript("OnEnter", function() c.c:SetScale(1.08) GameTooltip:SetOwner(c, "ANCHOR_TOP") GameTooltip:SetSpellByID(c.vu) GameTooltip:Show() end)
  c:SetScript("OnLeave", function() c.c:SetScale(1) GameTooltip:Hide() end)
  tete:WrapScript(c, "OnClick", [[ return nil, "fini" ]], [[ self:GetParent():Hide() ]])
  v.cases[i] = c
  return c
end
local function volet(id)
  local v = CreateFrame("Frame", "BIGILUAVolet" .. id, B.voletRacine, "SecureHandlerShowHideTemplate")
  v:Hide()
  v:SetFrameStrata("TOOLTIP")
  v:SetClampedToScreen(true)
  v:EnableMouse(true)
  v:SetAttribute("volet", id)
  v:SetAttribute("_onhide", [[ self:ClearBindings() ]])
  v.cases = {}
  B.Carte(v, 14, .02, .03, .045, .9)
  B.Filet(v)
  v:HookScript("OnShow", function() B.voletVu = v v:SetAlpha(0) B.Tween(v, "m_v", 0, 1, .12, function(_, x) v:SetAlpha(x) end) end)
  v:HookScript("OnHide", function() if B.voletVu == v then B.voletVu = nil end GameTooltip:Hide() end)
  volets[id] = v
  tete:SetFrameRef("volet" .. id, v)
  return v
end
local function prepare()
  if not tete then return end
  if InCombatLockdown() then tete.aRefaire = true return end
  tete.aRefaire = nil
  for i = 1, GetNumFlyouts() do
    local id = GetFlyoutID(i)
    local l = B.SortsVolet(id)
    local v = volets[id]
    if #l > 0 then
      v = v or volet(id)
      for k, s in ipairs(l) do
        local c = v.cases[k] or case(v, k)
        c.vu = s.vu
        c:SetAttribute("spell", s.sort)
        c.c.i:SetTexture(C_Spell.GetSpellTexture(s.vu))
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", 10 + (k - 1) % LIGNE * PAS, -10 - math.floor((k - 1) / LIGNE) * PAS)
        c:Show()
      end
      v:SetSize(math.min(#l, LIGNE) * PAS + 12, math.ceil(#l / LIGNE) * PAS + 12)
    end
    if v then for k = #l + 1, #v.cases do v.cases[k]:Hide() end if #l == 0 then v:Hide() end end
  end
end
-- Depuis le grimoire, hors combat. Placé en coordonnées d'écran : accroché à la page, il la rendrait intouchable au combat suivant.
function B.VoletOuvre(id, cadre)
  local v = volets[id]
  if not v or InCombatLockdown() then return end
  if v:IsShown() then v:Hide() return end
  if B.voletVu then B.voletVu:Hide() end
  local x, _, l = cadre:GetRect()
  if not x then return end
  local e = cadre:GetEffectiveScale() / v:GetEffectiveScale()
  v:ClearAllPoints() v:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (x + l / 2) * e, cadre:GetTop() * e + 6) v:Show()
  v.cadre = cadre
  if not cadre.volet_ then cadre.volet_ = true cadre:HookScript("OnHide", function() local o = B.voletVu if o and o.cadre == cadre and not InCombatLockdown() then o:Hide() end end) end
  tete:SetFrameRef("ouvert", v)
  tete:Execute([[ OUVERT = self:GetFrameRef("ouvert") OUVERT:RegisterAutoHide(4) OUVERT:SetBindingClick(true, "ESCAPE", "BIGILUAVoletFerme") ]])
end

B.modules[#B.modules + 1] = { "volet", function()
  if not (GetNumFlyouts and GetFlyoutInfo and GetFlyoutSlotInfo) then return end
  B.voletRacine = B.Racine("BIGILUARacineVolet", "tailleLames")
  tete = CreateFrame("Frame", "BIGILUATeteVolet", B.voletRacine, "SecureHandlerBaseTemplate")
  local ferme = CreateFrame("Button", "BIGILUAVoletFerme", B.voletRacine, "SecureActionButtonTemplate")
  ferme:RegisterForClicks("AnyDown")
  tete:WrapScript(ferme, "OnClick", [[ if OUVERT then OUVERT:Hide() end return false ]])
  prepare()
  local prevu
  for _, n in ipairs({ "SPELLS_CHANGED", "SPELL_FLYOUT_UPDATE", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do tete:RegisterEvent(n) end
  tete:SetScript("OnEvent", B.Garde("volet", function(_, n)
    if n == "PLAYER_REGEN_ENABLED" and not tete.aRefaire or prevu then return end
    prevu = true
    C_Timer.After(.4, B.Garde("volet", function() prevu = false prepare() end))
  end))
end }
