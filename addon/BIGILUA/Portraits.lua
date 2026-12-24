local _, B = ...
-- Portraits : modèle 3D animé en gros plan. Image fixe quand le jeu ne fournit pas le modèle (hors de vue, identité protégée) ou en grand raid.
local connu = B.Connu
local REPOS, COUP, INCANTE, LANCE = 0, 8, 51, 53 -- numéros d'animation du jeu
local RAID_ANIME = 15 -- au-delà de cet effectif, les portraits du raid restent fixes
local tous = {}

local function vrai(v, defaut) if connu(v) then return v end return defaut end

-- o : sens (1 regarde à droite, -1 à gauche), raid
function B.Portrait(c, u, l, h, o)
  local p = CreateFrame("Frame", nil, c)
  p.u, p.miroir = u, o.sens < 0
  p:SetSize(l, h)
  -- Le jeu ne sait pas découper un modèle en biais : autour d'un modèle, le cadre est droit. En raid, l'image fixe garde la coupe.
  local coupe = o.raid
  if coupe then p.fond = B.Lamelle(p, .035, .05, .065, 1) else p.fond = p:CreateTexture(nil, "BACKGROUND") p.fond:SetAllPoints() p.fond:SetColorTexture(.055, .075, .095, .8) end
  p.lueur = B.Lumiere(p, "lueur", l * 1.5, h * 1.3, B.GLACE, .5, "BACKGROUND", 1) p.lueur:SetPoint("CENTER", 0, -h * .1)
  if coupe then B.Masque(p, false, p.lueur) else p.lueur:ClearAllPoints() p.lueur:SetAllPoints() end
  p.image = p:CreateTexture(nil, "ARTWORK")
  p.image:SetAllPoints()
  p.image:SetTexCoord(.1, .9, .1, .9)
  if coupe then B.Masque(p, false, p.image) end
  -- Dégradé inférieur : fond le buste dans la barre et garde le texte lisible.
  local v = CreateFrame("Frame", nil, p)
  v:SetAllPoints() v:SetFrameLevel(p:GetFrameLevel() + 2) v.miroir = p.miroir
  p.voile = v:CreateTexture(nil, "ARTWORK")
  p.voile:SetPoint("BOTTOMLEFT") p.voile:SetPoint("BOTTOMRIGHT") p.voile:SetHeight(h * .42)
  p.voile:SetColorTexture(1, 1, 1)
  p.voile:SetGradient("VERTICAL", CreateColor(.02, .03, .04, o.raid and .75 or .9), CreateColor(.02, .03, .04, 0))
  if coupe then B.Masque(v, false, p.voile) B.Filet(v) else B.Bord(v, 3, .8, .92, 1, .22) end

  local function anime()
    if p.fixe or B.db.cadrePortraits ~= "anime" then return false end
    if o.raid and vrai(GetNumGroupMembers(), 40) > RAID_ANIME then return false end
    return vrai(UnitIsVisible(u), true) and vrai(UnitIsConnected(u), true)
  end
  -- Certaines créatures balancent la tête hors du cadre, même au repos : leur pose est figée, seuls les gestes sont joués.
  local function repos(m) if not vrai(UnitIsPlayer(u), true) and m.FreezeAnimation then m:FreezeAnimation(REPOS, 0, 0) end end
  local function cadre(m) m:SetPortraitZoom(1) m:SetFacing(.1 * o.sens) if not p.joue then repos(m) end end
  local function modele()
    if p.m then return p.m end
    local m = CreateFrame("PlayerModel", nil, p)
    m:SetAllPoints()
    m:SetFrameLevel(p:GetFrameLevel() + 1)
    -- Le cadrage est perdu à chaque chargement de modèle.
    m:SetScript("OnModelLoaded", function(s) cadre(s) if s:IsShown() then p.attendModele = nil p.image:Hide() end end)
    p.m = m
    return m
  end
  -- Ne recharge que si l'unité ou son état a changé : un rechargement interrompt l'animation. « force » : apparence modifiée. « neuf » : l'unité vient de changer.
  -- L'identité d'un monstre peut être secrète : seuls les événements disent alors que l'unité a changé.
  function p.Maj(force, neuf)
    if not UnitExists(u) then p.cle = nil return end
    local g, vif = UnitGUID(u), anime()
    local mort = vrai(UnitIsDeadOrGhost(u), false)
    local cle = connu(g) and g and g .. (vif and "+" or "-") or (vif and "?+" or "?-")
    if force or cle ~= p.cle then
      local meme = cle == p.cle and not (neuf and not connu(g))
      p.cle, p.joue = cle, nil
      local ok, e = false, nil
      if vif then
        local m = modele()
        -- Même personnage : l'ancien modèle reste visible pendant le chargement du nouveau.
        m:Show() if not meme then m:ClearModel() end
        ok, e = pcall(m.SetUnit, m, u)
        if ok then cadre(m) else B.Note("portrait " .. u, tostring(e)) end
      end
      if p.m then p.m:SetShown(ok) end
      -- L'image fixe tient la place pendant le chargement du modèle, et y reste s'il ne vient jamais.
      p.attendModele = ok and not (p.m.GetModelFileID and p.m:GetModelFileID()) or nil
      p.image:SetShown(not ok or p.attendModele or false)
      if p.image:IsShown() then pcall(SetPortraitTexture, p.image, u, true) end
      local r, v_, b = B.Couleur(u)
      p.lueur:SetVertexColor(r, v_, b, .5)
    end
    if p.attendModele and p.m.GetModelFileID and p.m:GetModelFileID() then p.attendModele = nil p.image:Hide() end
    local eteint = mort or not vrai(UnitIsConnected(u), true)
    p.image:SetDesaturated(eteint)
    p:SetAlpha(eteint and .4 or 1)
  end
  -- Image fixe imposée : elle suit une opacité secrète, le modèle 3D non.
  function p.Fixe(v) if (p.fixe or false) ~= v then p.fixe = v p.Maj() end end
  -- Geste ponctuel. « duree » nil : maintenu jusqu'au prochain geste.
  function p.Joue(n, duree)
    if not (p.m and p.m:IsShown()) or p.joue == n then return end
    p.joue = n
    p.m:SetAnimation(n)
    local tour = {}
    p.tour = tour
    if duree then C_Timer.After(duree, function() if p.tour == tour then p.joue = nil p.m:SetAnimation(REPOS) repos(p.m) end end) end
  end

  p:SetScript("OnShow", function() p.Maj(true, true) end)
  local CHANGE = { target = "PLAYER_TARGET_CHANGED", focus = "PLAYER_FOCUS_CHANGED", pet = "UNIT_PET", targettarget = "UNIT_TARGET" }
  local change = CHANGE[u] or u ~= "player" and "GROUP_ROSTER_UPDATE"
  if change then p:RegisterEvent(change) end
  for _, n in ipairs({ "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_CONNECTION" }) do p:RegisterUnitEvent(n, u) end
  p:RegisterEvent("PORTRAITS_UPDATED")
  if not o.raid then for _, n in ipairs({ "UNIT_COMBAT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_SUCCEEDED" }) do p:RegisterUnitEvent(n, u) end end
  p:SetScript("OnEvent", B.Garde("portrait " .. u, function(_, n, _, action)
    if n == change then if p:IsVisible() then p.Maj(not connu(UnitGUID(u)), true) end
    elseif n == "UNIT_COMBAT" then
      if connu(action) and action == "WOUND" and not p.joue then p.Joue(COUP, .7) end
    elseif n == "UNIT_SPELLCAST_START" or n == "UNIT_SPELLCAST_CHANNEL_START" then p.Joue(INCANTE)
    -- Seulement au bout d'une incantation : répété à chaque coup instantané, ce geste sort la tête du cadre.
    elseif n == "UNIT_SPELLCAST_SUCCEEDED" then if p.joue == INCANTE or p.joue == REPOS then p.Joue(LANCE, .9) end
    elseif n == "UNIT_SPELLCAST_STOP" or n == "UNIT_SPELLCAST_CHANNEL_STOP" then if p.joue == INCANTE then p.Joue(REPOS, .05) end
    -- Ces événements arrivent par rafales : un seul rechargement par quart de seconde.
    elseif not p.attend then
      p.attend = true
      C_Timer.After(.25, function() p.attend = nil if p:IsVisible() then p.Maj(true) end end)
    end
  end))
  tous[#tous + 1] = p
  return p
end

B.modules[#B.modules + 1] = { "portraits", function()
  -- Portée, déconnexion et changement d'unité n'ont pas tous un événement.
  C_Timer.NewTicker(.5, B.Garde("portraits", function() for _, p in ipairs(tous) do if p:IsVisible() then p.Maj() end end end))
end }
