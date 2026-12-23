local _, B = ...
-- Page « Manette » des réglages : la manette au trait, et ce que fait chaque bouton. Les boutons s'éclairent quand ils sont enfoncés.
local M = B.Manette
-- Bouton, place sur la silhouette (512 x 256), côté du texte, usage dans les fenêtres.
local PLACES = {
  { "PADLTRIGGER", -112, 142, -1, "Défiler vers le haut" }, { "PADLSHOULDER", -112, 112, -1, "Onglet précédent" }, { "PADDUP", -58, -14, -1, "Se déplacer" }, { "PADLSTICK", -112, 40, -1, nil }, { "PADBACK", -38, 62, -1, nil },
  { "PADRTRIGGER", 112, 142, 1, "Défiler vers le bas" }, { "PADRSHOULDER", 112, 112, 1, "Onglet suivant" }, { "PAD4", 108, 66, 1, "Mettre un sort sur la croix" }, { "PAD2", 135, 40, 1, "Fermer" }, { "PAD3", 81, 40, 1, "Clic droit : utiliser, vendre…" }, { "PAD1", 108, 14, 1, "Valider" }, { "PADRSTICK", 58, -14, 1, "Défiler, déplacer la carte" },
}
local DEPART = { PADDUP = 2, PAD3 = 5, PAD4 = 6, PAD2 = 7, PAD1 = 8 }
local FIXES = { [5] = "Interagir, attaquer", [6] = "Observer la cible", [7] = "Retour", [8] = "Sauter" }
local JEU = { GAMEPADLEFTMOD = "Sorts de gauche", GAMEPADRIGHTMOD = "Sorts de droite", INTERACTSOFTTARGET = "Interagir" }
-- L'usage en jeu vient des liaisons du jeu lui-même : rien n'est supposé.
local function usage(k)
  local a = GetBindingAction(k, true) or ""
  if a:find("BIGILUARoue", 1, true) or B.manette and k == M.ToucheRoue() then return "La roue" end
  if a:find("BIGILUAPad", 1, true) then a = GetBindingAction(k) or "" end
  local i = tonumber(a:match("^GAMEPADACTIONBUTTON(%d)")) or a == "" and DEPART[k]
  if i then return FIXES[i] or "Quatre sorts" end
  if JEU[a] then return JEU[a] end
  if a ~= "" then return _G["BINDING_NAME_" .. a] or "Réservé au jeu" end
  return k:find("TRIGGER") and "Changer de groupe de sorts" or "Selon le jeu"
end
function B.PageManette(p, large)
  local c = CreateFrame("Frame", nil, p)
  c:SetSize(large, 330) c:SetPoint("TOPLEFT")
  local etat = B.Texte(c, 16, "CENTER") etat:SetPoint("TOP", 0, -2)
  local m = CreateFrame("Frame", nil, c) m:SetSize(400, 200) m:SetPoint("TOP", 0, -78)
  local corps = B.Image(m, "m_corps", nil, "BACKGROUND") corps:SetAllPoints() corps:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) corps:SetAlpha(.07)
  local trait = B.Image(m, "m_contour", nil, "BORDER") trait:SetAllPoints() trait:SetVertexColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) trait:SetAlpha(.75)
  local n, l = { [-1] = 0, [1] = 0 }, {}
  for _, d in ipairs(PLACES) do
    local k, cote = d[1], d[4]
    local e = .78
    -- Sur la silhouette.
    local s = M.Symbole(m, k:find("STICK") and 34 or k == "PADDUP" and 40 or 18, k) s:SetPoint("CENTER", d[2] * e, d[3] * e)
    s.halo = B.Lumiere(s, "lueur", 64, 64, B.GLACE, 1, "BACKGROUND", -2) s.halo:SetPoint("CENTER") s.halo:SetAlpha(0)
    -- Et dans la liste, avec son usage.
    local i = n[cote] n[cote] = i + 1
    local r = CreateFrame("Frame", nil, c) r:SetSize(222, 40)
    local y = -26 - i * (cote < 0 and 56 or 42)
    if cote < 0 then r:SetPoint("TOPLEFT", 0, y) else r:SetPoint("TOPRIGHT", 0, y) end
    local g = CreateFrame("Frame", nil, r) g:SetSize(36, 36) g:SetPoint("LEFT")
    M.Symbole(g, 24, k):SetPoint("CENTER")
    r.t = B.Texte(r, 15, "LEFT") r.t:SetPoint("LEFT", 44, d[5] and 9 or 0) r.t:SetSize(178, 19) r.t:SetWordWrap(false)
    if d[5] then local a = B.Texte(r, 13, "LEFT") a:SetPoint("LEFT", 44, -10) a:SetSize(178, 17) a:SetWordWrap(false) a:SetText(d[5]) a:SetTextColor(.66, .75, .8) end
    l[#l + 1] = { k = k, s = s, t = r.t, e = 0 }
  end
  local h = 0
  c:SetScript("OnUpdate", B.Garde("page de la manette", function(_, dt)
    for _, b in ipairs(l) do
      local bas = M.Enfoncee(b.k) or b.k == "PADDUP" and (M.Enfoncee("PADDDOWN") or M.Enfoncee("PADDLEFT") or M.Enfoncee("PADDRIGHT"))
      b.e = B.Vers(b.e, bas and 1 or 0, dt, bas and 30 or 7)
      b.s.halo:SetAlpha(b.e < .01 and 0 or b.e)
    end
    h = h - dt
    if h > 0 then return end
    h = .5
    for _, b in ipairs(l) do b.t:SetText(usage(b.k)) end
    etat:SetText(B.manette and "Mode manette actif" or B.db.eteints.manette and "Mode manette désactivé" or "En attente : le premier bouton de la manette active ce mode")
    if B.manette then etat:SetTextColor(B.GLACE[1], B.GLACE[2], B.GLACE[3]) else etat:SetTextColor(.74, .81, .85) end
  end))
  return 340
end
