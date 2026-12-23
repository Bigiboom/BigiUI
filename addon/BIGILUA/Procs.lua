local _, B = ...
-- Alertes de proc : deux ailes autour du personnage, une couronne au-dessus. La forme et la couleur disent l'effet.
-- Les effets passent par le conteneur officiel, filtré par sort : le jeu les affiche en combat sans que l'addon les lise.
local IMG = [[Interface\AddOns\BIGILUA\Procs\aile_]]
-- { place, élément, charges, identifiants d'effet }. Places : 1 ailes, 2 couronne, 3 ailes extérieures, 4 couronne extérieure.
-- Deux effets de spécialisations différentes peuvent partager une place.
-- Deux charges : une aile chacune. Au-delà, les ailes se remplissent de bas en haut.
local EFFETS = {
  MAGE = { { 1, "givre", 2, 400670 }, { 1, "arcane", 1, 400589 }, { 1, "feu", 3, 400625 }, { 2, "arcane", 1, 12536 }, { 4, "givre", 1, 1300140 } },
  DRUID = { { 1, "nature", 1, 16870, 135700 }, { 2, "arcane", 1, 408255, 441260 }, { 3, "nature", 1, 16886 } },
  HUNTER = { { 1, "nature", 1, 415407 } },
  PALADIN = { { 1, "sacre", 1, 53672, 54149, 437063 }, { 2, "sacre", 1, 1311703, 1311701, 1311704, 1311705, 1328198, 1328206 } },
  PRIEST = { { 1, "sacre", 1, 27828 }, { 2, "sacre", 1, 1284536 } },
  ROGUE = { { 1, "acier", 1, 14143, 14149 }, { 2, "acier", 1, 1329326 } },
  SHAMAN = { { 1, "nature", 5, 408505 }, { 2, "givre", 1, 16246 } },
  WARLOCK = { { 1, "ombre", 1, 17941 }, { 2, "feu", 1, 440873 } },
}
-- Techniques disponibles seulement après un événement de combat (esquive, parade, cible presque morte).
local REACTIONS = {
  WARRIOR = { { 1, "acier", 7384 }, { 2, "acier", 5308 }, { 3, "feu", 6572 }, { 4, "sacre", 402927 } },
  ROGUE = { { 3, "acier", 14251 }, { 4, "acier", 1329283 } },
  HUNTER = { { 2, "acier", 1495 }, { 3, "acier", 19306 } },
  PALADIN = { { 3, "sacre", 24275 } },
}
local L, H, TOTAL = 190, 380, 660 -- une aile, puis la largeur des deux avec leur écart
local HAUT = { 0, 230, 0, 298 } -- hauteur des couronnes au-dessus du centre
local ECHELLES = { 1, 1, 1.3, 1.1 }

-- Énergie : seize images en boucle, fondues l'une dans l'autre. Le jeu verrouille le contenu d'une alerte dès sa création :
-- tout passe par ses animations, préparées à l'avance, jamais par un réglage après coup.
local PAS = 1 / 11
local function case(t, n, sens)
  local x, y = n % 4 / 4, math.floor(n / 4) / 4
  local g, d, h, b = x + .002, x + .248, y + .001, y + .249
  if sens == 0 then t:SetTexCoord(g, b, d, b, g, h, d, h) elseif sens > 0 then t:SetTexCoord(d, g, h, b) else t:SetTexCoord(g, d, h, b) end
end

-- Dessine une alerte dans « b ». Rend la barre de temps, la barre de charges et l'animation d'arrivée.
local function aile(b, place, element, charges)
  local couronne = place % 2 == 0
  local f = CreateFrame("Frame", nil, b)
  f:SetSize(couronne and H or TOTAL, couronne and L or H)
  f:SetPoint("CENTER", 0, HAUT[place] / ECHELLES[place])
  f:SetScale(ECHELLES[place])
  local pile, decoupe
  if charges > 1 then
    -- Barre invisible : elle découpe les ailes selon le nombre de charges.
    pile = B.Barre(f, { 1, 1, 1 })
    pile:SetAllPoints() pile:SetOrientation(charges > 2 and "VERTICAL" or "HORIZONTAL") pile:SetStatusBarColor(1, 1, 1, 0)
    decoupe = f:CreateMaskTexture()
    decoupe:SetTexture(charges > 2 and IMG .. "fondu" or B.BLANC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    decoupe:SetAllPoints(pile:GetStatusBarTexture())
  end
  local arrive, boucle = b:CreateAnimationGroup(), b:CreateAnimationGroup()
  boucle:SetLooping("REPEAT")
  local function pas(genre, cible, ordre, duree, lisse)
    local x = arrive:CreateAnimation(genre)
    x:SetTarget(cible) x:SetOrder(ordre) x:SetDuration(duree)
    if lisse then x:SetSmoothing(lisse) end
    return x
  end
  local function fondu(cible, ordre, duree, de, a, lisse) local x = pas("Alpha", cible, ordre, duree, lisse) x:SetFromAlpha(de) x:SetToAlpha(a) end
  for _, sens in ipairs(couronne and { 0 } or { -1, 1 }) do
    local s = CreateFrame("Frame", nil, f)
    if couronne then s:SetAllPoints() else s:SetSize(L, H) s:SetPoint(sens < 0 and "LEFT" or "RIGHT") end
    local function image(nom, couche, melange, coupe)
      local t = s:CreateTexture(nil, couche)
      t:SetTexture(IMG .. nom)
      t:SetAllPoints()
      if melange then t:SetBlendMode("ADD") end
      if sens == 0 then t:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0) elseif sens > 0 then t:SetTexCoord(1, 0, 0, 1) end
      if coupe and decoupe then t:AddMaskTexture(decoupe) end
      return t
    end
    if charges > 2 then image(element, "BACKGROUND"):SetAlpha(.2) end
    image(element, "BORDER", false, true)
    if B.db.anims then
      for n = 0, 15 do
        local t = image(element .. "f", "ARTWORK", true, true)
        case(t, n, sens) t:SetAlpha(0)
        -- Montée pendant que l'image précédente s'efface. La première monte à la fin du tour : la boucle n'a pas de raccord.
        for k, debut in ipairs({ (n + 15) % 16, n }) do
          local x = boucle:CreateAnimation("Alpha")
          x:SetTarget(t) x:SetOrder(1) x:SetStartDelay(debut * PAS) x:SetDuration(PAS)
          x:SetFromAlpha(k - 1) x:SetToAlpha(2 - k)
        end
      end
    else case(image(element .. "f", "ARTWORK", true, true), 4, sens) end
    -- Arrivée : la forme jaillit du personnage dans un éclair blanc.
    local flash = CreateFrame("Frame", nil, s)
    flash:SetAllPoints() flash:SetAlpha(0)
    local s0 = s
    s = flash
    image(element, "OVERLAY", true, true) image(element, "OVERLAY", true, true)
    s = s0
    local dx, dy = sens * -70, sens == 0 and -60 or 0
    pas("Translation", s, 1, 0):SetOffset(dx, dy) fondu(s, 1, 0, 0, 0)
    pas("Translation", s, 2, .3, "OUT"):SetOffset(-dx, -dy) fondu(s, 2, .12, 0, 1) fondu(flash, 2, .55, 1, 0, "OUT")
  end
  local temps = CreateFrame("StatusBar", nil, f)
  temps:SetAllPoints() temps:SetFrameLevel(f:GetFrameLevel() + 3)
  temps:SetStatusBarTexture(IMG .. (couronne and "filh" or "fil"))
  temps:SetStatusBarColor(1, 1, 1, .8)
  if charges == 2 then temps:GetStatusBarTexture():AddMaskTexture(decoupe) end
  temps:SetOrientation(couronne and "HORIZONTAL" or "VERTICAL")
  temps:SetMinMaxValues(0, 1) temps:SetValue(1)
  return { f = f, temps = temps, pile = pile, arrive = arrive, boucle = boucle }
end

B.modules[#B.modules + 1] = { "procs", function()
  local _, classe = UnitClass("player")
  local r = B.Racine("BIGILUAProcs", "tailleProcs", "procs")
  r:SetAlpha(B.Opacite("procs"))
  local y = 570
  local effets, reactions, exemple = EFFETS[classe] or {}, {}, nil
  -- Mode déplacement : une alerte de chaque place, pour juger de l'effet sans attendre un combat.
  local function apercu(v)
    if not exemple then
      exemple = CreateFrame("Frame", nil, r)
      exemple:SetSize(1, 1) exemple:SetPoint("CENTER", r, "BOTTOM", 0, y) exemple:SetFrameStrata("FULLSCREEN")
      local pris = {}
      for _, liste in ipairs({ effets, REACTIONS[classe] or {} }) do
        for _, e in ipairs(liste) do if not pris[e[1]] then pris[e[1]] = true exemple[#exemple + 1] = aile(exemple, e[1], e[2], 1) end end
      end
    end
    exemple:SetShown(v)
    if v and B.db.anims then for _, o in ipairs(exemple) do o.arrive:Play() o.boucle:Play() end end
  end
  B.Poignee("procs", "Alertes de proc", r, "BOTTOM", 0, y - 190, 660, 510)
  B.poignees[#B.poignees].montre = apercu

  if #effets > 0 then B.Garde("effets de proc", function()
    local a = CreateFrame("AuraContainer", nil, r, "CustomAuraContainerTemplate")
    a:SetSize(1, 1) a:SetPoint("CENTER", r, "BOTTOM", 0, y)
    for k, e in ipairs(effets) do
      local ids = {}
      for i = 4, #e do ids[e[i]] = true end
      local b = a:AddAuraSlot("proc" .. k, "HELPFUL", { candidateFilters = { includeSpellIDs = ids }, initializeFrame = function(b)
        b:SetSize(1, 1)
        b:EnableMouse(false)
        local o = aile(b, e[1], e[2], e[3])
        b:SetDurationBar(o.temps, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        if o.pile then b:SetApplicationBar(o.pile, { minApplications = 0, maxApplications = e[3] }) end
        if B.db.anims then b:AddAuraShownAnimation(o.arrive) b:AddAuraShownAnimation(o.boucle) end
      end })
      b:SetPoint("CENTER", a, "CENTER")
    end
    a:SetUnit("player")
    a:SetEnabled(true)
    B.Note("procs", #effets .. " effets suivis")
  end)() end

  for _, e in ipairs(REACTIONS[classe] or {}) do
    local nom = C_Spell.GetSpellName(e[3])
    if nom then
      local b = CreateFrame("Frame", nil, r)
      b:SetSize(1, 1) b:SetPoint("CENTER", r, "BOTTOM", 0, y) b:Hide()
      b.o, b.sort_ = aile(b, e[1], e[2], 1), nom
      b.o.temps:Hide()
      reactions[#reactions + 1] = b
    end
  end
  B.reactions = reactions
  local function pret(nom)
    if not InCombatLockdown() then return false end
    local u = C_Spell.IsSpellUsable(nom)
    if not B.Connu(u) or not u then return false end
    local i = C_Spell.GetSpellCooldown(nom)
    return not (i and i.isActive and i.isOnGCD == false)
  end
  C_Timer.NewTicker(.1, B.Garde("réactions", function()
    r:SetAlpha(B.Occupe() and 0 or B.Opacite("procs"))
    for _, b in ipairs(reactions) do
      local v = pret(b.sort_)
      if v ~= b:IsShown() then
        b:SetShown(v)
        if v and B.db.anims then b.o.arrive:Play() b.o.boucle:Play() end
        B.Signale(b.sort_, v)
      end
    end
  end))
  -- Surbrillance demandée par le jeu pour un sort précis : reportée sur la touche correspondante.
  local e = CreateFrame("Frame")
  e:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW") e:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
  e:SetScript("OnEvent", B.Garde("surbrillance", function(_, n, id) if B.Connu(id) then B.Signale(C_Spell.GetSpellName(id), n:find("SHOW") ~= nil) end end))
end }
