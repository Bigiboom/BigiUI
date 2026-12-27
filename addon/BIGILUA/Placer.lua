local _, B = ...
-- Mode déplacement : chaque élément montre sa zone, on la fait glisser. Clic droit : retour à sa place d'origine.
local voile, zones = nil, {}
local function finit() if voile then voile:Hide() end end
local function construit()
  voile = CreateFrame("Frame", "BIGILUAPlacer", B.Racine("BIGILUARacinePlacer"))
  voile:SetAllPoints(UIParent)
  voile:SetFrameStrata("DIALOG")
  B.Aplat(voile, 0, 0, 0, .45)
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAPlacer"
  -- Commandes au-dessus des zones : aucune ne doit masquer « Terminé ».
  local c = CreateFrame("Frame", "BIGILUAPlacerCommandes", voile)
  c:SetSize(420, 190) c:SetPoint("CENTER", -560, 345) c:SetFrameStrata("FULLSCREEN_DIALOG") c:EnableMouse(true)
  B.Aplat(c, .03, .045, .06, .94)
  local t = B.Texte(c, 26, "CENTER") t:SetPoint("CENTER", 0, 66) t:SetText("Glissez les éléments")
  local d = B.Texte(c, 16, "CENTER") d:SetPoint("CENTER", 0, 34) d:SetText("Clic droit sur un élément : position d'origine.") d:SetTextColor(.7, .77, .82)
  B.Bouton(c, 200, 38, "Terminé", finit, true):SetPoint("CENTER", 0, -10)
  local tout tout = B.Bouton(c, 200, 34, "Tout remettre en place", function()
    if not tout.sur_ then local jeton = {} tout.sur_ = jeton B.Arme() tout.t:SetText("Confirmer") C_Timer.After(4, function() if tout.sur_ == jeton then tout.sur_ = nil tout.t:SetText("Tout remettre en place") end end) return end
    if B.Double() then return end
    tout.sur_ = nil tout.t:SetText("Tout remettre en place") B.db.places = {}
    -- Les tailles posées par la disposition partent avec elle, celles du joueur restent.
    for _, x in ipairs(B.DISPOSITIONS) do if x.cle == B.db.disposition then for k, v in pairs(x.echelles or {}) do if B.db.echelles and B.db.echelles[k] == v then B.db.echelles[k] = nil end end end end
    B.db.disposition = nil B.Echelles()
  end) tout:SetPoint("CENTER", 0, -56)
  for i, p in ipairs(B.poignees) do
    local z = CreateFrame("Button", nil, p.racine)
    z:SetFrameStrata("FULLSCREEN")
    z:SetIgnoreParentAlpha(true)
    if p.sur then z:SetAllPoints(p.sur) z:SetParent(p.racine)
    else
      -- Les coins des cadres sont comptés depuis le bas au milieu de l'écran, les autres éléments depuis le bord où ils sont posés.
      local ancre = B.BORDS[p.place] and p.point or "BOTTOM"
      z:SetPoint(p.point, p.racine, ancre, p.x, p.y)
      z:SetSize(p.l, p.h)
    end
    -- Des zones se recouvrent (groupe et raid, souffle et grands titres) : la plus petite reste saisissable au-dessus.
    local s = p.sur or z local l, h = s:GetWidth(), s:GetHeight() z:SetFrameLevel(10 + math.max(0, 40 - math.floor(l * h / 5000)))
    local pale = p.montre and .22 or .88
    local f = B.Aplat(z, .16, .27, .34, pale)
    local n = B.Texte(z, 15, "CENTER") n:SetPoint("CENTER") n:SetText(p.titre)
    z:SetScript("OnEnter", function() f:SetColorTexture(.3, .52, .64, p.montre and .35 or .95) end)
    z:SetScript("OnLeave", function() f:SetColorTexture(.16, .27, .34, pale) end)
    z:RegisterForClicks("RightButtonUp")
    z:SetScript("OnClick", function() B.db.places[p.place] = nil B.Echelles() end)
    z:RegisterForDrag("LeftButton")
    z:SetScript("OnDragStart", function()
      local e = UIParent:GetEffectiveScale() * UIParent:GetHeight() / 1080
      local x, y = GetCursorPosition()
      local a = B.db.places[p.place] or p.depart and p.depart() or { 0, 0 }
      local ax, ay = a[1], a[2]
      z:SetScript("OnUpdate", function()
        local u, v = GetCursorPosition()
        -- Par pas de 4 : les éléments s'alignent entre eux sans effort.
        B.db.places[p.place] = { math.floor((ax + (u - x) / e) / 4 + .5) * 4, math.floor((ay + (v - y) / e) / 4 + .5) * 4 }
        B.Echelles()
      end)
    end)
    z:SetScript("OnDragStop", function() z:SetScript("OnUpdate", nil) B.GardePlace(p) end)
    zones[i] = z
  end
  voile:SetScript("OnShow", function() for _, p in ipairs(B.poignees) do if p.montre then p.montre(true) end end for _, z in ipairs(zones) do z:Show() end end)
  voile:SetScript("OnHide", function() for _, p in ipairs(B.poignees) do if p.montre then p.montre(false) end end tout.sur_ = nil tout.t:SetText("Tout remettre en place")
    -- Un combat peut couper un déplacement en cours : la place atteinte est gardée comme au relâchement.
    for i, z in ipairs(zones) do if z:GetScript("OnUpdate") then B.GardePlace(B.poignees[i]) end z:SetScript("OnUpdate", nil) z:Hide() end end)
  voile:RegisterEvent("PLAYER_REGEN_DISABLED")
  voile:SetScript("OnEvent", finit)
  voile:Hide()
end
function B.Deplacer()
  if InCombatLockdown() then UIErrorsFrame:AddMessage("BigiUI : les éléments se déplacent hors combat.", 1, .5, .4) return end
  if not voile then construit() end
  if BIGILUAFenetre then BIGILUAFenetre:Hide() end
  voile:Show()
end

-- Première installation : la disposition se choisit d'un clic. La question ne revient pas.
function B.Accueil()
  if InCombatLockdown() or B.accueil_ then return end
  local f = CreateFrame("Frame", "BIGILUAAccueil", UIParent) B.accueil_ = f
  f:SetSize(900, 338) f:SetPoint("TOP", 0, -376) f:SetFrameStrata("FULLSCREEN") f:EnableMouse(true)
  B.Carte(f, 14, .035, .05, .065, .96)
  local t = B.Texte(f, 24, "LEFT", "Light") t:SetPoint("TOPLEFT", 26, -18) t:SetText("Disposition de départ")
  local s = B.Texte(f, 15, "LEFT") s:SetPoint("TOPLEFT", 26, -50) s:SetTextColor(.74, .82, .86) s:SetText("Un clic l'essaie aussitôt derrière cette fenêtre. Modifiable à tout moment dans les réglages.")
  UISpecialFrames[#UISpecialFrames + 1] = "BIGILUAAccueil"
  local l = {}
  local function peint() for _, b in ipairs(l) do local la = (B.db.disposition or "centre") == b.disposition b.fond_:SetVertexColor(la and B.GLACE[1] or .7, la and B.GLACE[2] or .82, la and B.GLACE[3] or .9, la and .26 or .07) end end
  for i, x in ipairs({ { "centre", "Exploration : le milieu reste dégagé." }, { "resserre", "En groupe, conseillé : tout est proche." }, { "soigneur", "Soin : groupe agrandi, près du centre." } }) do
    for _, d in ipairs(B.DISPOSITIONS) do if d.cle == x[1] then
      local b = CreateFrame("Button", nil, f) b:SetSize(274, 206) b:SetPoint("TOPLEFT", 26 + (i - 1) * 287, -78) b.disposition = d.cle
      b.fond_ = B.Carte(b, 8, .7, .82, .9, .07) B.Schema(b, d):SetPoint("TOP", 0, -4) B.Survol(b, 8, .1)
      local n = B.Texte(b, 17, "LEFT", "SemiBold") n:SetPoint("TOPLEFT", 12, -159) n:SetText(d.nom)
      local p = B.Texte(b, 14, "LEFT") p:SetPoint("TOPLEFT", 12, -181) p:SetText(x[2]) p:SetTextColor(.74, .82, .86)
      b:SetScript("OnClick", function() if InCombatLockdown() then return end B.PoseDisposition(d) peint() end)
      l[#l + 1] = b
    end end
  end
  peint()
  B.Bouton(f, 250, 34, "Garder cette disposition", function() f:Hide() end, true):SetPoint("BOTTOMRIGHT", -26, 12)
  f:SetScript("OnHide", function() if not f.combat_ and not f:IsShown() then BIGILUA_DB.accueilVu, BIGILUA_DB.accueil = true, nil end end)
  -- En combat, la question se retire et revient ensuite.
  f:RegisterEvent("PLAYER_REGEN_DISABLED") f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_REGEN_DISABLED" then if f:IsShown() then f.combat_ = true f:Hide() end elseif f.combat_ then f.combat_ = nil f:Show() end
  end)
end
B.modules[#B.modules + 1] = { "accueil", function()
  if BIGILUA_DB.accueil ~= "attente" then return end
  -- Après la page « Découvrir », hors combat, et jamais par-dessus la question de la manette.
  local essaie
  essaie = B.Garde("accueil", function()
    if BIGILUA_DB.accueil ~= "attente" or B.accueil_ then return end
    local m = B.Manette and B.Manette.question
    if InCombatLockdown() or not B.db.vu or B.fenetre and B.fenetre:IsShown() or m and m:IsShown() then C_Timer.After(1, essaie) return end
    B.Accueil()
  end)
  C_Timer.After(4, essaie)
end }
