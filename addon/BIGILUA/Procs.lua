local _, B = ...
-- Alertes de proc : une lame par effet, de chaque côté du personnage, toujours à la même place.
-- Les effets passent par le conteneur officiel, filtré par sort : le jeu les affiche en combat sans que l'addon les lise.
local L, H = 46, 98
local GIVRE, ARCANE, FEU, SACRE = { .5, .85, 1 }, { .78, .55, 1 }, { 1, .5, .18 }, { 1, .84, .42 }
local NATURE, OMBRE, ACIER = { .5, 1, .55 }, { .66, .42, 1 }, { 1, .36, .28 }

-- { place, couleur, identifiants d'effet }. Places : 1 gauche, 2 droite, 3 gauche extérieure, 4 droite extérieure.
-- Deux effets de spécialisations différentes peuvent partager une place.
local EFFETS = {
  MAGE = { { 1, GIVRE, 400670 }, { 1, ARCANE, 400589 }, { 1, FEU, 400625 }, { 2, ARCANE, 12536 }, { 4, GIVRE, 1300140 } },
  DRUID = { { 1, NATURE, 16870, 135700 }, { 2, ARCANE, 408255, 441260 }, { 3, NATURE, 16886 } },
  HUNTER = { { 1, NATURE, 415407 } },
  PALADIN = { { 1, SACRE, 53672, 54149, 437063 }, { 2, SACRE, 1311703, 1311701, 1311704, 1311705, 1328198, 1328206 } },
  PRIEST = { { 1, SACRE, 27828 }, { 2, SACRE, 1284536 } },
  ROGUE = { { 1, ACIER, 14143, 14149 }, { 2, ACIER, 1329326 } },
  SHAMAN = { { 1, GIVRE, 16246 }, { 2, NATURE, 408505 } },
  WARLOCK = { { 1, OMBRE, 17941 }, { 2, FEU, 440873 } },
}
-- Techniques disponibles seulement après un événement de combat (esquive, parade, cible presque morte).
local REACTIONS = {
  WARRIOR = { { 1, ACIER, 7384 }, { 2, ACIER, 5308 }, { 3, ACIER, 6572 }, { 4, SACRE, 402927 } },
  ROGUE = { { 3, ACIER, 14251 }, { 4, ACIER, 1329283 } },
  HUNTER = { { 2, NATURE, 1495 }, { 3, NATURE, 19306 } },
  PALADIN = { { 3, SACRE, 24275 } },
}

local function place(i) local g = i % 2 == 1 return (g and -1 or 1) * (i > 2 and 310 or 180), g end

-- Dessine une lame dans « b ». Rend les pièces à remplir et les deux animations : arrivée, puis pulsation.
local function lame(b, c, gauche)
  local f = CreateFrame("Frame", nil, b)
  f:SetSize(L, H) f:SetPoint("CENTER")
  local halo = B.Lumiere(f, "lueur", 150, 210, c, 1, "BACKGROUND", 1) halo:SetPoint("CENTER") halo:SetAlpha(.4)
  B.Lamelle(f, .02, .03, .04, .8, "BACKGROUND", 3)
  local i = f:CreateTexture(nil, "ARTWORK")
  i:SetSize(H, H) i:SetPoint("CENTER") i:SetTexCoord(.07, .93, .07, .93)
  B.Masque(f, false, i)
  local d = CreateFrame("Frame", nil, f)
  d:SetSize(7, H) d:SetPoint("CENTER", gauche and -36 or 36, 0)
  local t = B.Barre(d, c)
  t:SetAllPoints() t:SetOrientation("VERTICAL")
  B.Lamelle(d, .02, .03, .04, .7)
  B.Masque(d, false, t:GetStatusBarTexture())
  local s = CreateFrame("Frame", nil, f)
  s:SetAllPoints() s:SetFrameLevel(f:GetFrameLevel() + 4)
  local n = B.Texte(s, 24, "CENTER", "SemiBold") n:SetPoint("BOTTOM", -4, 4)
  local nom = B.Texte(s, 15, "CENTER") nom:SetPoint("TOP", s, "BOTTOM", -8, -7) nom:SetSize(150, 18) nom:SetWordWrap(false)
  local eclat = B.Lumiere(s, "cone", 120, 250, c, 1, "OVERLAY") eclat:SetPoint("CENTER") eclat:SetAlpha(0)
  local a, p = b:CreateAnimationGroup(), b:CreateAnimationGroup()
  local function pas(g, genre, cible, ordre, duree, lisse)
    local x = g:CreateAnimation(genre)
    x:SetTarget(cible) x:SetOrder(ordre) x:SetDuration(duree)
    if lisse then x:SetSmoothing(lisse) end
    return x
  end
  -- Décalage immédiat vers l'extérieur, puis retour à la position finale.
  local dx = gauche and -46 or 46
  pas(a, "Translation", f, 1, 0):SetOffset(dx, 0)
  local x = pas(a, "Alpha", f, 1, 0) x:SetFromAlpha(0) x:SetToAlpha(0)
  pas(a, "Translation", f, 2, .26, "OUT"):SetOffset(-dx, 0)
  x = pas(a, "Alpha", f, 2, .16) x:SetFromAlpha(0) x:SetToAlpha(1)
  x = pas(a, "Alpha", eclat, 2, .6, "OUT") x:SetFromAlpha(.95) x:SetToAlpha(0)
  x = pas(p, "Alpha", halo, 1, .75, "IN_OUT") x:SetFromAlpha(.3) x:SetToAlpha(.75)
  p:SetLooping("BOUNCE")
  return { f = f, icone = i, temps = t, cadran = d, n = n, nom = nom, arrive = a, pulse = p }
end

B.modules[#B.modules + 1] = { "procs", function()
  if not B.db.procs then return end
  local _, classe = UnitClass("player")
  local r = B.Racine("BIGILUAProcs", "tailleCadres", "procs")
  local y = 570
  B.Poignee("procs", "Alertes de proc", r, "BOTTOM", 0, y - 80, 720, 150)
  local effets, reactions = EFFETS[classe] or {}, {}

  if #effets > 0 then B.Garde("effets de proc", function()
    local a = CreateFrame("AuraContainer", nil, r, "CustomAuraContainerTemplate")
    a:SetSize(1, 1) a:SetPoint("CENTER", r, "BOTTOM", 0, y)
    for k, e in ipairs(effets) do
      local ids = {}
      for i = 3, #e do ids[e[i]] = true end
      local px, gauche = place(e[1])
      local b = a:AddAuraSlot("proc" .. k, "HELPFUL", { candidateFilters = { includeSpellIDs = ids }, initializeFrame = function(b)
        b:SetSize(L, H)
        b:EnableMouse(false)
        local o = lame(b, e[2], gauche)
        b:SetIcon(o.icone)
        b:SetSpellName(o.nom)
        b:SetApplicationCount(o.n, {})
        b:SetDurationBar(o.temps, { direction = Enum.StatusBarTimerDirection.RemainingTime })
        if B.db.anims then b:AddAuraShownAnimation(o.arrive) b:AddAuraShownAnimation(o.pulse) end
      end })
      b:SetPoint("CENTER", a, "CENTER", px, 0)
    end
    a:SetUnit("player")
    a:SetEnabled(true)
    B.Note("procs", #effets .. " effets suivis")
  end)() end

  for _, e in ipairs(REACTIONS[classe] or {}) do
    local nom = C_Spell.GetSpellName(e[3])
    if nom then
      local px, gauche = place(e[1])
      local b = CreateFrame("Frame", nil, r)
      b:SetSize(L, H) b:SetPoint("CENTER", r, "BOTTOM", px, y) b:Hide()
      b.o, b.sort_ = lame(b, e[2], gauche), nom
      b.o.icone:SetTexture(C_Spell.GetSpellTexture(e[3]))
      b.o.nom:SetText(nom)
      b.o.cadran:Hide()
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
    r:SetAlpha(B.Occupe() and 0 or 1)
    for _, b in ipairs(reactions) do
      local v = pret(b.sort_)
      if v ~= b:IsShown() then
        b:SetShown(v)
        if v and B.db.anims then b.o.arrive:Play() b.o.pulse:Play() end
        B.Signale(b.sort_, v)
      end
    end
  end))
  -- Surbrillance demandée par le jeu pour un sort précis : reportée sur la touche correspondante.
  local e = CreateFrame("Frame")
  e:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW") e:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
  e:SetScript("OnEvent", B.Garde("surbrillance", function(_, n, id) if B.Connu(id) then B.Signale(C_Spell.GetSpellName(id), n:find("SHOW") ~= nil) end end))
end }
