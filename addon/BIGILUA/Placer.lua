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
  B.Bouton(c, 200, 34, "Tout remettre en place", function() B.db.places = {} B.Echelles() end):SetPoint("CENTER", 0, -56)
  for i, p in ipairs(B.poignees) do
    local z = CreateFrame("Button", nil, p.racine)
    z:SetFrameStrata("FULLSCREEN")
    z:SetIgnoreParentAlpha(true)
    if p.sur then z:SetAllPoints(p.sur) z:SetParent(p.racine)
    else
      -- Les coins des cadres sont comptés depuis le bas au milieu de l'écran, ceux du menu et du groupe depuis les bords.
      local ancre = (p.place == "menu" or p.place == "groupe" or p.place == "raid" or p.place == "quetes" or p.place == "suivi") and p.point or "BOTTOM"
      z:SetPoint(p.point, p.racine, ancre, p.x, p.y)
      z:SetSize(p.l, p.h)
    end
    -- Le groupe et le raid partent du même coin : la zone du groupe, plus petite, reste saisissable au-dessus.
    if p.place == "groupe" then z:SetFrameLevel(z:GetFrameLevel() + 5) end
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
      local a = B.db.places[p.place] or { 0, 0 }
      local ax, ay = a[1], a[2]
      z:SetScript("OnUpdate", function()
        local u, v = GetCursorPosition()
        -- Par pas de 4 : les éléments s'alignent entre eux sans effort.
        B.db.places[p.place] = { math.floor((ax + (u - x) / e) / 4 + .5) * 4, math.floor((ay + (v - y) / e) / 4 + .5) * 4 }
        B.Echelles()
      end)
    end)
    z:SetScript("OnDragStop", function() z:SetScript("OnUpdate", nil) end)
    zones[i] = z
  end
  voile:SetScript("OnShow", function() for _, p in ipairs(B.poignees) do if p.montre then p.montre(true) end end for _, z in ipairs(zones) do z:Show() end end)
  voile:SetScript("OnHide", function() for _, p in ipairs(B.poignees) do if p.montre then p.montre(false) end end for _, z in ipairs(zones) do z:SetScript("OnUpdate", nil) z:Hide() end end)
  voile:RegisterEvent("PLAYER_REGEN_DISABLED")
  voile:SetScript("OnEvent", finit)
  voile:Hide()
end
function B.Deplacer()
  if InCombatLockdown() then UIErrorsFrame:AddMessage("BIGILUA : les éléments se déplacent hors combat.", 1, .5, .4) return end
  if not voile then construit() end
  if BIGILUAFenetre then BIGILUAFenetre:Hide() end
  voile:Show()
end
