local _, B = ...
-- Grimoire : un livre ouvert. Les familles de sorts à gauche sont ses chapitres, la molette tourne les pages. Clic : lancer. Glisser : poser sur une barre.
local JOUEUR, FAMILIER = Enum.SpellBookSpellBank.Player, Enum.SpellBookSpellBank.Pet
B.ModuleFenetre("grimoire", function()
  local G = B.GLACE
  local f, choix, filtre = nil, 1, ""
  -- Mêmes règles que le grimoire du jeu : rangs inférieurs masqués sur demande, une recherche montre tout.
  -- Les menus de sorts restent toujours visibles, pour pouvoir les poser sur une barre.
  local function montre(i, banque)
    if filtre ~= "" then return true end
    if not C_CVar.GetCVarBool("ShowAllSpellRanks") and C_SpellBook.IsSpellBookItemLowRank and C_SpellBook.IsSpellBookItemLowRank(i, banque) then return false end
    return C_CVar.GetCVarBool("spellBookHideFlyouts") or not (C_SpellBook.IsSpellBookItemLooseFlyoutMember and C_SpellBook.IsSpellBookItemLooseFlyoutMember(i, banque))
  end
  local function familles()
    local l = {}
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local s = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if s and not s.shouldHide and s.numSpellBookItems > 0 then l[#l + 1] = { nom = s.name, icone = s.iconID, de = s.itemIndexOffset + 1, a = s.itemIndexOffset + s.numSpellBookItems, banque = JOUEUR } end
    end
    local n = C_SpellBook.HasPetSpells()
    if n and n > 0 then l[#l + 1] = { nom = "Familier", icone = "paw-print", de = 1, a = n, banque = FAMILIER } end
    -- Dernier chapitre : ce que le maître de classe peut encore enseigner.
    local v = B.SortsAVenir()
    for _, k in ipairs(l) do k.n = 0 for i = k.de, k.a do if C_SpellBook.GetSpellBookItemInfo(i, k.banque) and montre(i, k.banque) then k.n = k.n + 1 end end end
    if #v > 0 then l[#l + 1] = { nom = "À apprendre", de = 1, a = 0, n = #v, avenir = v } end
    return l
  end
  -- Sort à apprendre : son niveau, puis son prix s'il a été relevé chez un maître.
  local function avenir(nom, niveau)
    local c = B.CoutSort and B.CoutSort(nom, niveau)
    return (niveau and niveau <= UnitLevel("player") and "Chez le maître" or "Niveau " .. (niveau or "?")) .. (c and "  " .. B.Argent(c) or "")
  end
  local function sorts(fam)
    local l = {}
    for _, k in ipairs(filtre == "" and { fam[choix] } or fam) do for _, s in ipairs(k.avenir or {}) do
      if filtre == "" or B.Pli(s.nom):find(filtre, 1, true) then l[#l + 1] = { i = #l + 1, nom = s.nom, icone = C_Spell.GetSpellTexture(s.id), id = s.id, futur = true, sous = avenir(s.nom, s.niveau) } end
    end end
    for _, k in ipairs(filtre == "" and { fam[choix] } or fam) do
      for i = k.de, k.a do
        local s = C_SpellBook.GetSpellBookItemInfo(i, k.banque)
        if s and s.name and montre(i, k.banque) and (filtre == "" or B.Pli(s.name):find(filtre, 1, true)) then
          local futur = s.itemType == Enum.SpellBookItemType.FutureSpell
          l[#l + 1] = { i = i, banque = k.banque, nom = s.name, icone = s.iconID, id = s.spellID, menu = s.itemType == Enum.SpellBookItemType.Flyout and s.actionID or nil, passif = s.isPassive, futur = futur, sous = futur and avenir(s.name, C_SpellBook.GetSpellBookItemLevelLearned(i, k.banque)) or s.isPassive and "Passif" or s.itemType == Enum.SpellBookItemType.Flyout and "Menu de sorts" or s.subName or "" }
        end
      end
    end
    -- Ordre : sorts utilisables, passifs, puis sorts à apprendre.
    local function poids(s) return s.futur and 3 or s.passif and 2 or 1 end
    table.sort(l, function(a, b) local x, y = poids(a), poids(b) if x ~= y then return x < y end return a.i < b.i end)
    return l
  end
  local function maj(_, neuf)
    local fam = familles()
    if not fam[choix] then choix = 1 end
    if not fam[1] then return end
    f.familles.Donne(fam)
    f.sorts.Donne(sorts(fam), neuf, filtre == "" and fam[choix].nom or "Recherche")
  end
  f = B.Fen({ cle = "grimoire", titre = "Grimoire", scene = "plein", maj = B.Garde("grimoire", maj), evs = { "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP" } })
  local br = f.Bloc(340, 34, "TOPLEFT", 1230, -214, { dx = 60, delai = .15 })
  local champ = B.Recherche(br, 340, function(t) filtre = B.Pli(t) maj(nil, true) end) champ:SetPoint("TOPLEFT")
  local bg = f.Bloc(310, 34, "TOPLEFT", 118, -862, { dx = -80, delai = .1 })
  f.rangs = B.Segments(bg, { "Rang le plus haut", "Tous les rangs" }, function(i) C_CVar.SetCVar("ShowAllSpellRanks", i == 2 and "1" or "0") maj(nil, true) end) f.rangs:SetPoint("TOPLEFT") f.rangs.Va(C_CVar.GetCVarBool("ShowAllSpellRanks") and 2 or 1, true)
  -- Les écoles : un sommaire en grandes lettres.
  local bf = f.Bloc(300, 580, "TOPLEFT", 118, -262, { dx = -80, delai = .05 })
  f.familles = B.Liste(bf, 300, 580, 64, function(r)
    r.lame = CreateFrame("Frame", nil, r) r.lame:SetPoint("LEFT", 0, 0) r.lame:SetSize(8, 38) B.Lamelle(r.lame, G[1], G[2], G[3], 1) r.lame:SetAlpha(0)
    r.g = B.Lumiere(r, "fuite", 300, 46, G, .2, "BACKGROUND") r.g:SetPoint("LEFT", 6, 0) r.g:SetAlpha(0)
    r.t = B.Texte(r, 36, "LEFT", "Light") r.t:SetSize(300, 44) r.t:SetWordWrap(false)
    r.n = B.Texte(r, 17, "RIGHT") r.n:SetPoint("RIGHT", -22, -3) r.n:SetTextColor(.78, .85, .89)
    r.m_s = 0
    function r.Choix(_, v) r.t:SetPoint("LEFT", 4 + 26 * v, 0) local a = math.max(0, math.min(1, v)) r.lame:SetAlpha(a) r.g:SetAlpha(a * .24) local k = .68 + .32 * v r.t:SetTextColor(k, k + .05 * (1 - v), k + .09 * (1 - v)) end
    r:SetScript("OnEnter", function() if r.rang ~= choix then B.Ressort(r, "m_s", .4, r.Choix) end end)
    r:SetScript("OnLeave", function() if r.rang ~= choix then B.Ressort(r, "m_s", 0, r.Choix) end end)
    r:SetScript("OnClick", function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) choix = r.rang filtre = "" champ:SetText("") maj(nil, true) end)
  end, function(r, d, k)
    r.rang = k
    -- Nom d'école long : lettres réduites, son nombre de sorts reste visible.
    -- Police nommée ici : juste après le lancement du jeu, elle n'est pas chargée et GetFont ne rend rien.
    local police = B.POLICE:gsub("Medium", "Light")
    local corps = 36 repeat r.t:SetFont(police, corps * B.CORPS, B.CONTOUR) r.t:SetText(d.nom) corps = corps - 2 until corps < 22 or (r.t:GetUnboundedStringWidth() or 0) < 210
    r.n:SetText(d.n)
    B.Ressort(r, "m_s", k == choix and filtre == "" and 1 or 0, r.Choix)
  end, 1, 6)
  f.familles:SetPoint("TOPLEFT")
  local function bulle(r) GameTooltip:SetOwner(r, "ANCHOR_RIGHT") GameTooltip:SetSpellBookItem(r.donnee.i, r.donnee.banque) GameTooltip:Show() end
  -- Livre : deux pages, vingt-quatre sorts affichés.
  local LP, HP, PAR = 690, 712, 12
  local livre = f.Bloc(LP * 2, HP, "TOPLEFT", 438, -272, { dy = -30, duree = .4, descend = 30 })
  B.Ombre(livre, .85)
  local function feuille(p, gauche, sous) local t = p:CreateTexture(nil, "BACKGROUND", nil, sous) t:SetTexture(B.IMG .. "feuille") if gauche then t:SetTexCoord(1, 0, 0, 1) end return t end
  local pg, pd = feuille(livre, true, 0), feuille(livre, false, 0)
  pg:SetSize(LP, HP) pg:SetPoint("TOPLEFT") pd:SetSize(LP, HP) pd:SetPoint("TOPRIGHT")
  local bougie = B.Lumiere(livre, "lueur", 1500, 1000, { 1, .8, .5 }, .16, "BACKGROUND", 2) bougie:SetPoint("CENTER", 0, 120)
  local chapitre = B.Encre(B.Texte(livre, 40, "LEFT", "Light")) chapitre:SetPoint("TOPLEFT", 62, -34)
  local folio = B.Encre(B.Texte(livre, 17, "RIGHT"), .75) folio:SetPoint("TOPRIGHT", -84, -50)
  local rien = B.Encre(B.Texte(livre, 26, "LEFT", "Light"), .8) rien:SetPoint("TOPLEFT", 64, -120)
  local cases, page, tous = {}, 1, {}
  -- Un chapitre qui tient sur le livre ouvert se partage entre les deux pages, par lignes entières.
  local function gauche_() return #tous < PAR * 2 and math.min(PAR, math.max(4, math.ceil(#tous / 4) * 2)) or PAR end
  local function pages() return math.max(1, math.ceil(#tous / (PAR * 2))) end
  f.sorts = { rangs = cases }
  local encres = {}
  -- Une page à la fois (1 à gauche, 2 à droite) : la feuille qui passe cache l'une et dévoile l'autre.
  local function remplit(cote)
    for k, r in ipairs(cases) do
      if not cote or (k > PAR and 2 or 1) == cote then
        local g, d = gauche_(), nil
        if k <= PAR then d = k <= g and tous[(page - 1) * PAR * 2 + k] or nil else d = tous[(page - 1) * PAR * 2 + g + k - PAR] end
        r.donnee = d r:SetShown(d ~= nil)
        -- Page peu remplie : les lignes s'écartent.
        local n = (k - 1) % PAR r:SetPoint("TOPLEFT", (k > PAR and LP + 66 or 56) + (n % 2) * 284, (g <= 8 and #tous <= 16 and -124 or -104) - math.floor(n / 2) * (g <= 8 and #tous <= 16 and 126 or g <= 10 and #tous <= 20 and 108 or 92))
        if d then r.c.Met(d.icone) r.c.i:SetDesaturated(d.futur) r.t:SetText(d.nom) r.s:SetText(d.sous) r:SetAlpha(d.futur and .66 or 1) end
      end
    end
    B.VerifiePrise()
    if cote ~= 2 then chapitre:SetText(f.sorts.nom_ or "") rien:SetText(#tous == 0 and "Aucun sort à ce nom." or "") f.avant:SetShown(page > 1) end
    if cote ~= 1 then folio:SetText(pages() > 1 and "page " .. page .. " sur " .. pages() or #tous .. (#tous > 1 and " sorts" or " sort")) f.apres:SetShown(page < pages()) end
  end
  local vol = CreateFrame("Frame", nil, livre) vol:SetFrameLevel(livre:GetFrameLevel() + 14) vol:SetSize(2, HP * .969) vol:SetPoint("TOP", 0, -HP * .013) vol:Hide()
  local flanc = CreateFrame("Frame", nil, vol) flanc:SetAllPoints()
  local feuil = flanc:CreateTexture(nil, "BACKGROUND", nil, 1) feuil:SetTexture(B.IMG .. "feuille")
  -- Ombres et liseré de la feuille qui tourne.
  local om = flanc:CreateTexture(nil, "BACKGROUND", nil, 2) om:SetColorTexture(.12, .06, .03)
  local bord = flanc:CreateTexture(nil, "BACKGROUND", nil, 3) bord:SetColorTexture(1, .95, .82) bord:SetWidth(2)
  local porte = flanc:CreateTexture(nil, "BACKGROUND", nil, 0) porte:SetTexture(B.IMG .. "fuite") porte:SetVertexColor(.08, .04, .02)
  local pans = {}
  for k = 1, 2 do
    local p = CreateFrame("Frame", nil, livre) pans[k] = p p:SetClipsChildren(true) p:SetPoint(k == 1 and "TOPRIGHT" or "TOPLEFT", livre, "TOP") p:SetSize(LP, HP) p:SetFrameLevel(livre:GetFrameLevel() + 3)
    encres[k] = CreateFrame("Frame", nil, p) encres[k]:SetPoint("TOPLEFT", livre) encres[k]:SetSize(LP * 2, HP)
  end
  chapitre:SetParent(encres[1]) rien:SetParent(encres[1]) folio:SetParent(encres[2])
  local function repose() for k = 1, 2 do pans[k]:SetWidth(LP) pans[k]:SetFrameLevel(livre:GetFrameLevel() + 3) encres[k]:SetAlpha(1) end end
  local LB, HB = LP * .96, HP * .969
  local function tourne(sens)
    local depart, arrivee = sens > 0 and 2 or 1, sens > 0 and 1 or 2
    if not B.db.anims then remplit() return end
    -- Une page déjà en vol se pose d'abord.
    if vol:IsShown() then remplit() repose() end
    remplit(depart) vol:Show() vol.pose = false
    local pan, encre = pans[arrivee], encres[arrivee]
    B.Tween(vol, "m_p", 0, 1, .3, function(_, v)
      -- La largeur de la feuille passe à zéro à la reliure, puis augmente de l'autre côté.
      local x = math.cos(v * math.pi) * sens
      local l, d = math.max(1, math.abs(x) * LB), x > 0
      local ici, la = d and "LEFT" or "RIGHT", d and "RIGHT" or "LEFT"
      feuil:SetTexCoord(d and 0 or .949, d and .949 or 0, .02, .971)
      feuil:ClearAllPoints() feuil:SetPoint("TOP" .. ici, vol, "TOP") feuil:SetSize(l, HB)
      om:ClearAllPoints() om:SetAllPoints(feuil) om:SetAlpha(.5 * (1 - math.abs(x)))
      bord:ClearAllPoints() bord:SetPoint("TOP" .. la, feuil, "TOP" .. la) bord:SetPoint("BOTTOM" .. la, feuil, "BOTTOM" .. la) bord:SetAlpha(.8 * (1 - math.abs(x)))
      local p = math.min(70, LB - l) porte:SetTexCoord(d and 0 or 1, d and 1 or 0, 0, 1) porte:ClearAllPoints() porte:SetPoint("TOP" .. ici, feuil, "TOP" .. la) porte:SetSize(math.max(1, p), HB) porte:SetAlpha(.55)
      -- L'ancien contenu s'efface, le nouveau est dessiné sur la feuille qui arrive.
      if v < .5 then encre:SetAlpha(1 - math.max(0, v - .2) / .3)
      else
        if not vol.pose then vol.pose = true remplit(arrivee) encre:SetAlpha(1) pan:SetFrameLevel(vol:GetFrameLevel() + 4) end
        pan:SetWidth(math.max(1, l))
      end
      if v > .9 then flanc:SetAlpha((1 - v) / .1) else flanc:SetAlpha(1) end
    end, 0, B.Douce, function() repose() remplit() vol:Hide() end)
  end
  local function va_(n) n = math.max(1, math.min(pages(), n)) if n == page then return end local s = n > page and 1 or -1 page = n if B.LachePrise then B.LachePrise() end PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) tourne(s) end
  function f.sorts.Roule(_, sens) va_(page - sens) end
  livre:EnableMouseWheel(true) livre:SetScript("OnMouseWheel", f.sorts.Roule)
  local ancien
  function f.sorts.Donne(l, neuf, nom)
    tous = l
    if neuf then page = 1 end
    page = math.min(page, pages())
    f.sorts.nom_ = nom
    -- Changer de chapitre tourne une page, dans le sens du sommaire. Taper une recherche ne fait rien bouger.
    if neuf and ancien and ancien ~= choix and filtre == "" and f.t > .3 then tourne(choix > ancien and 1 or -1) else remplit() end
    ancien = choix
  end
  local function bulle(r) GameTooltip:SetOwner(r, "ANCHOR_RIGHT") if r.donnee.banque then GameTooltip:SetSpellBookItem(r.donnee.i, r.donnee.banque) else GameTooltip:SetSpellByID(r.donnee.id) end GameTooltip:Show() end
  for k = 1, PAR * 2 do
    local r = CreateFrame("Button", nil, encres[k > PAR and 2 or 1]) cases[k] = r
    local droite, n = k > PAR, (k - 1) % PAR
    r:SetSize(276, 84) r:SetPoint("TOPLEFT", (droite and LP + 66 or 56) + (n % 2) * 284, -104 - math.floor(n / 2) * 92)
    -- Texte doré au survol.
    r.or_ = B.Lumiere(r, "lueur", 330, 130, { 1, .72, .3 }, 1, "BACKGROUND") r.or_:SetPoint("CENTER", -20, 0) r.or_:SetAlpha(0)
    r.c = B.Case(r, 60) r.c:SetPoint("LEFT", 2, 0)
    r.t = B.Encre(B.Texte(r, 18, "LEFT")) r.t:SetPoint("TOPLEFT", 72, -19) r.t:SetSize(208, 23) r.t:SetWordWrap(false)
    r.s = B.Encre(B.Texte(r, 15, "LEFT"), .66) r.s:SetPoint("TOPLEFT", 72, -44)
    local function leve(_, v) r.or_:SetAlpha(.42 * math.max(0, v)) r.c:SetScale(1 + .1 * v) end
    function r.Vif(v) B.Ressort(r, "m_i", v, leve, 420, 22) end
    r:RegisterForDrag("LeftButton")
    local function prend() local d = r.donnee if d and not d.futur and not d.passif and not InCombatLockdown() then C_SpellBook.PickupSpellBookItem(d.i, d.banque) end end
    r:SetScript("OnDragStart", prend)
    r:SetScript("OnClick", function() local d = r.donnee if d and d.menu and B.VoletOuvre then B.VoletOuvre(d.menu, r) end end)
    r:SetScript("OnMouseWheel", f.sorts.Roule)
    r:SetScript("OnEnter", function()
      local d = r.donnee
      if not d then return end
      if InCombatLockdown() or d.futur or d.passif or d.menu then r.Vif(1) bulle(r) return end
      B.Prise(r, { type1 = "spell", spell = d.id, juste = function() return r.donnee and r.donnee.id == d.id end, entre = function() r.Vif(1) bulle(r) B.RoueSurvol({ genre = "spell", id = d.id, icone = d.icone, prend = prend, bulle = function() bulle(r) end }) end, sort = function() r.Vif(0) B.RoueSurvol(nil) GameTooltip:Hide() end, glisse = prend, roule = f.sorts.Roule })
    end)
    r:SetScript("OnLeave", function() local d = r.donnee if InCombatLockdown() or d and (d.futur or d.passif or d.menu) then r.Vif(0) GameTooltip:Hide() end end)
  end
  -- Le coin de page se clique.
  local function coin(texte, sens, point, x)
    local b = CreateFrame("Button", nil, livre) b:SetSize(160, 34) b:SetPoint(point, x, 34) b:SetFrameLevel(livre:GetFrameLevel() + 5)
    b.t = B.Encre(B.Texte(b, 18, sens > 0 and "RIGHT" or "LEFT", "SemiBold"), .8) b.t:SetPoint(sens > 0 and "RIGHT" or "LEFT") b.t:SetText(texte)
    b:SetScript("OnEnter", function() B.Encre(b.t, 1) end) b:SetScript("OnLeave", function() B.Encre(b.t, .8) end) b:SetScript("OnClick", function() va_(page + sens) end)
    return b
  end
  f.avant, f.apres = coin("Page précédente", -1, "BOTTOMLEFT", 62), coin("Page suivante", 1, "BOTTOMRIGHT", -84)
  B.Origine(f, SpellbookMicroButton)
end)

-- Talents : trois arbres horizontaux, progression de gauche à droite.
-- Clic gauche : ajouter un point. Clic droit : le reprendre. Rien n'est définitif avant « Valider ».
B.ModuleFenetre("talents", function()
  local G = B.GLACE
  local X0, LARGE, HAUT, YN = 384, 1270, 258, 214
  local COULEURS = {}
  for i = 1, 3 do COULEURS[i] = select(2, B.Spe(i)) end
  -- Décor lié à la spécialisation : change au clic sur un arbre ou à l'ajout d'un point, pas au survol.
  local montre
  local function lieu(i) if montre == i then return end montre = i local e, c = B.Spe(i) e[2] = .46 B.FondLieu(e, 0, c, true) end
  local f, noeuds, traits, courants, groupe = nil, {}, {}, {}, 1
  -- Un arbre en grand, avec le nom de chaque talent ; les deux autres en résumé. La vue des trois arbres reste au choix.
  local ouvertA, GRAND, PETIT = 1, 582, 96
  local function trois() return B.db.talentsVue == "trois" end
  local function haut(i) return trois() and HAUT or i == ouvertA and GRAND or PETIT end
  local function sommet(i) local y = 0 for k = 1, i - 1 do y = y + haut(k) end return y end
  local config, neuve
  local function definition(n)
    local e = n.activeEntry and n.activeEntry.entryID or n.nextEntry and n.nextEntry.entryID or n.entryIDs[1]
    local i = e and C_Traits.GetEntryInfo(config, e)
    return i and i.definitionID and C_Traits.GetDefinitionInfo(i.definitionID)
  end
  local function permis() return not InCombatLockdown() and groupe == C_SpecializationInfo.GetActiveSpecGroup() end
  local function bulle(b)
    local n, d = b.n, definition(b.n)
    -- Une place fixe au-dessus des colonnes : aucun talent n'est jamais caché.
    -- Elle s'aligne sur la colonne du talent, sans atteindre les boutons à droite.
    local x, y = b:GetLeft(), f.arbre:GetLeft()
    GameTooltip:SetOwner(b, "ANCHOR_NONE") GameTooltip:ClearAllPoints() GameTooltip:SetPoint("BOTTOMLEFT", f.arbre, "TOPLEFT", math.max(140, math.min(440, x and y and x - y - 40 or 480)), 26)
    GameTooltip:SetMinimumWidth(520)
    if d and d.spellID then GameTooltip:SetSpellByID(d.spellID) elseif d then GameTooltip:SetText(d.overrideName or "", 1, 1, 1) end
    GameTooltip:AddLine("Rang " .. n.currentRank .. " sur " .. n.maxRanks, B.GLACE[1], B.GLACE[2], B.GLACE[3])
    if not n.meetsEdgeRequirements then GameTooltip:AddLine("Il manque le talent relié.", 1, .5, .45) elseif not n.isAvailable then GameTooltip:AddLine(b.seuil or "Pas assez de points dans cet arbre.", 1, .5, .45) end
    GameTooltip:Show()
  end
  -- Au survol, met en évidence les prérequis du talent.
  local function chemin(b)
    local vus, n = {}, 0
    if b then
      local function remonte(x) if vus[x] then return end vus[x] = true n = n + 1 for _, t in ipairs(traits) do if t.sert and t.b == x then t.vu = true remonte(t.a) end end end
      for _, t in ipairs(traits) do t.vu = false end
      remonte(b)
    end
    local net_ = n < 2
    for _, x in ipairs(noeuds) do if x:IsShown() then local v = (net_ or vus[x]) and 1 or .4 if (x.m_d or 1) ~= v then B.Tween(x, "m_d", x.m_d or 1, v, .12, function(_, q) x:SetAlpha(q) end) end end end
    for _, t in ipairs(traits) do for _, l in ipairs(t.l) do l:SetAlpha((net_ or t.vu) and 1 or .3) l:SetThickness(not net_ and t.vu and 4 or t.actif and 2 or 1.5) end end
  end
  local maj
  local function noeud(i)
    local b = noeuds[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.arbre)
    b:SetSize(50, 50)
    b:SetFrameLevel(f.arbre:GetFrameLevel() + 4)
    b.c = CreateFrame("Frame", nil, b) b.c:SetSize(50, 50) b.c:SetPoint("CENTER")
    b.halo = B.Lumiere(b.c, "lueur", 90, 90, G, 1, "BACKGROUND") b.halo:SetPoint("CENTER")
    local nuit = B.Image(b.c, "rond", 48, "BORDER") nuit:SetPoint("CENTER") nuit:SetVertexColor(.03, .045, .06, 1)
    b.i = b.c:CreateTexture(nil, "ARTWORK") b.i:SetSize(40, 40) b.i:SetPoint("CENTER") b.i:SetTexCoord(.08, .92, .08, .92) B.Rond(b.i)
    b.o = B.Image(b.c, "orbite", 50, "OVERLAY") b.o:SetPoint("CENTER")
    b.tour = B.Lumiere(b.c, "orbitefuite", 62, 62, G, 1, "OVERLAY", 2) b.tour:SetPoint("CENTER") b.tour:SetAlpha(0)
    b.onde = B.Lumiere(b.c, "orbite", 50, 50, G, 1, "OVERLAY", 3) b.onde:SetPoint("CENTER") b.onde:SetAlpha(0)
    b.t = B.Texte(b.c, 15, "CENTER", "SemiBold") b.t:SetPoint("LEFT", b.c, "CENTER", 30, 0) b.t:SetSize(36, 20)
    b.nom_ = B.Texte(b.c, 14, "CENTER") b.nom_:SetPoint("TOP", b.c, "BOTTOM", 0, -3) b.nom_:SetSize(150, 44) b.nom_:SetWordWrap(true) b.nom_:SetMaxLines(2) b.nom_:SetJustifyV("TOP") -- dans la largeur de sa colonne
    b.verrou = B.Image(b.c, "cadenas", 17, "OVERLAY") b.verrou:SetPoint("CENTER", 15, 15) b.verrou:SetVertexColor(.8, .86, .9)
    -- « + » : un point peut y être placé maintenant.
    b.plus_ = CreateFrame("Frame", nil, b.c) b.plus_:SetSize(19, 19) b.plus_:SetPoint("CENTER", 17, 17) b.plus_:SetFrameLevel(b.c:GetFrameLevel() + 3)
    B.Image(b.plus_, "rond", 19, "BACKGROUND"):SetPoint("CENTER") local pl = B.Texte(b.plus_, 17, "CENTER", "SemiBold") pl:SetPoint("CENTER", 0, 1) pl:SetText("+") pl:SetTextColor(.03, .05, .07) pl:SetShadowColor(0, 0, 0, 0)
    -- Un point posé mais pas encore validé garde un anneau doré.
    b.neuf = B.Lumiere(b.c, "orbite", 60, 60, B.OR, 1, "OVERLAY", 4) b.neuf:SetPoint("CENTER") b.neuf:Hide()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local function taille(_, v) b.c:SetScale((b.gros or 1) * (1 + .2 * v)) b.tour:SetAlpha(math.max(0, math.min(1, v))) end
    b:SetScript("OnEnter", function() b.vise = true b:SetFrameLevel(f.arbre:GetFrameLevel() + 9) B.Ressort(b, "m_z", 1, taille, 420, 18) chemin(b) bulle(b) b.Nomme(true) end)
    -- Au survol, la condition qui manque remplace le nom : il est déjà écrit en tête de l'infobulle.
    function b.Nomme(v)
      local n = b.n
      local manque = v and not (n.currentRank > 0) and (not n.meetsEdgeRequirements and "Talent relié à prendre" or not n.isAvailable and b.seuil) or nil
      b.nom_:SetSize((manque and 260 or b.place or 176) / (b.gros or 1), 44) b.nom_:SetText(manque or b.nomme_ or "")
      if manque then b.nom_:SetTextColor(1, .6, .5) elseif b.clair then b.nom_:SetTextColor(.92, .95, .97) else b.nom_:SetTextColor(.74, .8, .84) end
    end
    b:SetScript("OnLeave", function() b.vise = false b:SetFrameLevel(f.arbre:GetFrameLevel() + 4) B.Ressort(b, "m_z", 0, taille, 300, 24) chemin() b.Nomme() GameTooltip:SetMinimumWidth(0) GameTooltip:Hide() end)
    function b.Entre(_, v) b:SetAlpha(v) b:SetPoint("CENTER", f.arbre, "TOPLEFT", b.px + 46 * (1 - v), -b.py) end
    b:SetScript("OnClick", B.Garde("talent", function(_, bouton)
      if not permis() then return end
      local n, fait = b.n, nil
      if bouton == "RightButton" then fait = n.canRefundRank and C_Traits.RefundRank(config, n.ID)
      elseif n.canPurchaseRank then if #n.entryIDs > 1 and not n.activeEntry then fait = C_Traits.SetSelection(config, n.ID, n.entryIDs[1]) else fait = C_Traits.PurchaseRank(config, n.ID) end end
      if fait then
        -- Une onde part du talent.
        for i, t in ipairs(courants) do if b.rangee == i then lieu(i, 0) B.Tween(t, "m_b", 1, 0, 1.1, function(_, v) t.brume:SetAlpha(.15 + .5 * v) end) end end
        B.Tween(b, "m_e", 0, 1, .24, function(_, v) b.onde:SetSize(50 + 22 * v, 50 + 22 * v) b.onde:SetAlpha((1 - v) * (bouton == "RightButton" and .4 or 1)) b.i:SetScale(1 - .1 * math.sin(math.min(1, v * 1.5) * math.pi)) end)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) f.Rafraichit() bulle(b)
      end
    end))
    noeuds[i] = b
    return b
  end
  local function courant(i)
    local t = courants[i]
    if t then return t end
    t = f.Bloc(1500, HAUT, "TOPLEFT", 0, -YN - (i - 1) * HAUT, { dx = -60, delai = .06 + i * .07 })
    t.c = COULEURS[(i - 1) % 3 + 1]
    -- Fond de l'arbre.
    local terre = CreateFrame("Frame", nil, t) terre:SetSize(LARGE + 180, HAUT - 18) terre:SetPoint("LEFT", X0 - 90, 0) terre:SetFrameLevel(t:GetFrameLevel()) local tf = terre:CreateTexture(nil, "BACKGROUND") tf:SetAllPoints() tf:SetColorTexture(1, 1, 1)
    local function sombre(petit) tf:SetGradient("HORIZONTAL", CreateColor(.02, .027, .037, .36), CreateColor(.02, .027, .037, petit and .02 or .2)) end
    -- Les étages : un filet entre deux.
    t.filets = {}
    for k = 1, 9 do local x = terre:CreateTexture(nil, "ARTWORK") x:SetColorTexture(1, 1, 1, .04) x:SetSize(1, HAUT - 18) x:Hide() t.filets[k] = x end
    -- Étages accessibles éclairés, avec le nombre de points manquants pour le suivant.
    t.ouvert = CreateFrame("Frame", nil, t) t.ouvert:SetPoint("LEFT", X0 - 90, 0) t.ouvert:SetSize(200, HAUT - 18) t.ouvert:SetFrameLevel(t:GetFrameLevel() + 1) local to = t.ouvert:CreateTexture(nil, "BACKGROUND") to:SetAllPoints() to:SetColorTexture(1, 1, 1) do local x, y, z = .03 + t.c[1] * .09, .035 + t.c[2] * .09, .045 + t.c[3] * .09 to:SetGradient("HORIZONTAL", CreateColor(x, y, z, .68), CreateColor(x, y, z, .12)) end
    t.bord = CreateFrame("Frame", nil, t) t.bord:SetSize(1, HAUT - 18) t.bord:SetFrameLevel(t:GetFrameLevel() + 2) t.bord.x = t.bord:CreateTexture(nil, "ARTWORK") t.bord.x:SetAllPoints() t.bord.x:SetColorTexture(t.c[1], t.c[2], t.c[3], .4)
    t.manque = B.Texte(t, 16, "LEFT", "SemiBold") t.manque:SetPoint("TOPLEFT", t, "LEFT", 122, -52) t.manque:SetTextColor(t.c[1] * .5 + .5, t.c[2] * .5 + .5, t.c[3] * .5 + .5)
    -- Clic sur le nom de l'arbre : change le décor.
    local nomme = CreateFrame("Button", nil, t) nomme:SetPoint("LEFT", 100, 0) nomme:SetSize(180, 130)
    nomme:SetScript("OnEnter", function() B.Anime(t, "m_n", 1, 14, function(_, v) t.brume:SetAlpha(.15 + .3 * v) end) end)
    nomme:SetScript("OnLeave", function() B.Anime(t, "m_n", 0, 8, function(_, v) t.brume:SetAlpha(.15 + .3 * v) end) end)
    nomme:SetScript("OnClick", function() lieu(i) if not trois() and ouvertA ~= i then ouvertA = i GameTooltip:Hide() maj(nil, true) end end) t.nomme = nomme
    -- La hauteur de chaque bande suit la vue choisie.
    function t.Cale()
      local h, petit = haut(i), not trois() and i ~= ouvertA
      t.y = -YN - sommet(i) t:SetHeight(h) f.sale = true
      for _, x in ipairs({ terre, t.ouvert, t.bord }) do x:SetHeight(h - 18) end
      for _, x in ipairs(t.filets) do x:SetHeight(h - 18) end
      t.petit = petit sombre(petit) nomme:SetSize(petit and 1560 or 180, petit and h - 18 or 130)
      t.n:SetFont(B.POLICE:gsub("Medium", "Light"), (petit and 52 or 68) * B.CORPS, B.CONTOUR) t.n:SetPoint("LEFT", 118, petit and 16 or 44) t.t:SetPoint("LEFT", 122, petit and -24 or -4)
      t.aide:SetShown(petit) t.manque:SetAlpha(petit and 0 or 1) t.ouvert:SetAlpha(petit and .7 or 1) t.bord:SetAlpha(petit and 0 or 1)
    end
    t.aide = B.Texte(t, 15, "RIGHT") t.aide:SetPoint("RIGHT", t, "LEFT", X0 + LARGE - 5, 0) t.aide:SetText("Ouvrir cet arbre") t.aide:SetTextColor(t.c[1] * .5 + .5, t.c[2] * .5 + .5, t.c[3] * .5 + .5)
    t.brume = B.Lumiere(t, "lueur", 1500, 400, t.c, .15, "BACKGROUND") t.brume:SetPoint("CENTER", t, "LEFT", 420, 0)
    t.n = B.Texte(t, 74, "LEFT", "Light") t.n:SetPoint("LEFT", 118, 44) t.n:SetTextColor(t.c[1], t.c[2], t.c[3])
    t.t = B.Texte(t, 20, "LEFT") t.t:SetPoint("LEFT", 122, -10) t.t:SetTextColor(.82, .87, .9)
    courants[i] = t
    return t
  end
  function maj(_, neuf)
    neuve = neuf
    config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(groupe)
    local info = config and C_Traits.GetConfigInfo(config)
    local arbre = info and info.treeIDs[1]
    f.arbre:SetShown(arbre ~= nil) for _, t in ipairs(courants) do t:SetShown(arbre ~= nil) end
    if not arbre then f.valider:Hide() f.annuler:Hide() f.activer:Hide() f.detail:SetText("Talents indisponibles pour l'instant.") return end
    local l, y0, y1 = {}, 1e9, -1e9
    for _, id in ipairs(C_Traits.GetTreeNodes(arbre)) do
      local n = C_Traits.GetNodeInfo(config, id)
      if n and n.isVisible and n.ID ~= 0 and #n.entryIDs > 0 then l[#l + 1] = n y0, y1 = math.min(y0, n.posY), math.max(y1, n.posY) end
    end
    -- L'arbre du jeu est couché : ses étages deviennent la distance parcourue, ses colonnes la hauteur dans le courant.
    local arbres = C_Traits.GetGroupDisplayInfoByTreeID(arbre)
    table.sort(arbres, function(a, b) return a.orderIndex < b.orderIndex end)
    local ids, bornes = {}, {}
    for i, a in ipairs(arbres) do ids[i] = a.groupID bornes[a.groupID] = { 1e9, -1e9, i } end
    local function de(n) for _, g in ipairs(n.groupIDs) do if bornes[g] then return bornes[g] end end end
    for _, n in ipairs(l) do local b = de(n) if b then b[1], b[2] = math.min(b[1], n.posX), math.max(b[2], n.posX) end end
    local pose, etages, vus = {}, {}, {}
    for _, n in ipairs(l) do if not vus[n.posY] then vus[n.posY] = true etages[#etages + 1] = n.posY end end
    table.sort(etages)
    for k, y in ipairs(etages) do vus[y] = k end
    local ouverts, attend = {}, {}
    for _, id in ipairs(C_Traits.GetStagedChanges and C_Traits.ConfigHasStagedChanges(config) and C_Traits.GetStagedChanges(config) or {}) do attend[id] = true end
    local resume, pris, cles = {}, {}, {}
    for _, n in ipairs(l) do local g = de(n) if g and n.currentRank > 0 then pris[g[3]] = (pris[g[3]] or 0) + 1 elseif g and n.maxRanks == 1 then cles[g[3]] = (cles[g[3]] or 0) + 1 end end
    local monnaie = C_Traits.GetTreeCurrencyInfo(config, arbre, false)[1]
    local aPlacer = monnaie and (monnaie.quantity or 0) > 0
    for i, n in ipairs(l) do
      local b, g = noeud(i), de(n) or { n.posX, n.posX + 1, 1 }
      local A, large = g[3], not trois() and g[3] == ouvertA
      local c = COULEURS[(g[3] - 1) % 3 + 1]
      local colonne = (n.posX - g[1]) / math.max(1, g[2] - g[1]) - .5
      local y = sommet(A) + haut(A) * .5 + colonne * (haut(A) - (large and 150 or 84)) - (large and 10 or 0)
      local x = X0 + 30 + (n.posY - y0) / math.max(1, y1 - y0) * (LARGE - 60)
      -- Un arbre résumé n'aligne que les talents pris. Sans aucun point, il montre ses talents majeurs, ceux d'un seul rang.
      local apercu = not trois() and not large and not pris[A] and n.maxRanks == 1
      local efface = not trois() and not large and n.currentRank == 0 and not apercu
      if not trois() and not large and not efface then resume[A] = (resume[A] or 0) + 1 x, y = X0 - 20 + (resume[A] - 1) * math.min(136, 1090 / math.max(1, (pris[A] or cles[A] or 1) - 1)), sommet(A) + haut(A) * .5 end
      b.efface = efface
      local serre = not trois() and not large and (pris[A] or 0) > 12 -- trop serrés : le rang reste dans l'infobulle
      b.n, b.px, b.py, b.rangee, pose[n.ID] = n, x, y, g[3], b
      local nom = arbres[g[3]] and arbres[g[3]].displayName b.seuil = nom and "Demande " .. (vus[n.posY] - 1) * 5 .. " points en " .. nom .. "."
      b:ClearAllPoints()
      if neuf then B.Tween(b, "m_a", 0, 1, .2, b.Entre, (x - X0) / LARGE * .1) b.Entre(nil, 0) else b.Entre(nil, 1) end
      local d = definition(n)
      b.i:SetTexture(d and (d.overrideIcon or d.spellID and C_Spell.GetSpellTexture(d.spellID)))
      local pris, plein = n.currentRank > 0, n.currentRank >= n.maxRanks
      local ouvert = pris or n.canPurchaseRank
      b.pris, b.pret = pris, n.canPurchaseRank or false
      b.plus_:SetShown(b.pret and aPlacer and (large or trois()))
      b.i:SetDesaturation(ouvert and 0 or .8) b.i:SetAlpha(pris and 1 or ouvert and 1 or .8)
      -- Un étage est ouvert dès qu'un de ses talents l'est ; le cadenas ne reste que là où il manque le talent relié.
      if n.isAvailable or pris then ouverts[g[3]] = math.max(ouverts[g[3]] or 0, vus[n.posY]) end
      b.verrou:SetShown(n.isAvailable and not n.meetsEdgeRequirements and not pris)
      b.halo:SetVertexColor(c[1], c[2], c[3], pris and (plein and .34 or .24) or 0)
      b.tour:SetVertexColor(c[1], c[2], c[3]) b.onde:SetVertexColor(c[1], c[2], c[3])
      if pris then b.o:SetVertexColor(c[1], c[2], c[3]) elseif ouvert then b.o:SetVertexColor(1, 1, 1) else b.o:SetVertexColor(.6, .75, .85) end
      b.oa = pris and 1 or ouvert and 1 or .6 b.o:SetAlpha(b.oa)
      b.t:SetText(n.currentRank .. "/" .. n.maxRanks)
      if plein then b.t:SetTextColor(c[1], c[2], c[3]) elseif ouvert then b.t:SetTextColor(.92, .95, .97) else b.t:SetTextColor(.7, .77, .81) end
      b.t:SetAlpha((apercu or serre) and 0 or ouvert and 1 or .78)
      b.neuf:SetShown(attend[n.ID] or false)
      b.nomme_, b.clair = d and (d.overrideName or d.spellID and C_Spell.GetSpellName(d.spellID)) or "", ouvert
      b.nom_:SetShown(large) b.place = (LARGE - 60) / math.max(1, #etages - 1) - 22 -- jamais plus large que sa colonne
      b.gros = (n.maxRanks == 1 and 1.24 or 1.08) * (large and 1.12 or trois() and 1 or 1.02) b.c:SetScale(b.gros) b.Nomme(b.vise)
      b:SetShown(not efface)
    end
    for i = #l + 1, #noeuds do noeuds[i]:Hide() end
    local k, traces = 0, {}
    for _, n in ipairs(l) do for _, e in ipairs(n.visibleEdges) do
      local a, b = pose[n.ID], pose[e.targetNode]
      -- Le jeu déclare certains liens dans les deux sens : un seul tracé, du premier étage vers le suivant.
      if a and b and vus[b.n.posY] < vus[a.n.posY] then a, b = b, a end
      local paire = a and b and math.min(a.n.ID, b.n.ID) .. "-" .. math.max(a.n.ID, b.n.ID)
      if paire and traces[paire] then a = nil elseif paire then traces[paire] = true end
      if a and b and not a.efface and not b.efface and (trois() or a.rangee == ouvertA) then
        k = k + 1
        local t = traits[k]
        if not t then t = { l = {}, x = {}, y = {}, g = B.Lumiere(f.arbre, "point", 26, 26, G, 1, "BORDER"), f = B.Image(f.arbre, "fleche", 14, "BORDER") } for q = 1, 3 do t.l[q] = f.arbre:CreateLine(nil, "BACKGROUND", nil, 1) end traits[k] = t end
        local c = COULEURS[(de(n) or { 0, 0, 1 })[3]] or COULEURS[1]
        t.a, t.b, t.actif, t.sert = a, b, e.isActive, true
        -- Le lien suit la trame : droit devant, puis il tourne entre deux étages.
        local X, Y, droit = t.x, t.y, math.abs(a.py - b.py) < 4 or vus[a.n.posY] == vus[b.n.posY]
        -- Il part après le rang et s'arrête en pointe au bord du talent qu'il ouvre.
        local meme = vus[a.n.posY] == vus[b.n.posY]
        local ax, bx = meme and a.px or a.px + math.max(82, 68 * (a.gros or 1)), meme and b.px or b.px - 38
        local ay, by = meme and a.py + (b.py > a.py and (trois() and 26 or 50 * a.gros) or -30) or a.py, meme and b.py + (b.py > a.py and -34 or 34) or b.py
        local pli = bx - 34
        X[1], Y[1], X[4], Y[4] = ax, ay, bx, by
        X[3], Y[3], X[2], Y[2] = droit and bx or pli, droit and by or b.py, droit and ax or pli, droit and ay or a.py
        t.f:ClearAllPoints() t.f:SetPoint("CENTER", f.arbre, "TOPLEFT", bx, -by) t.f:SetRotation(meme and (b.py > a.py and 0 or math.pi) or math.pi / 2) t.f:Show()
        if e.isActive then t.f:SetVertexColor(c[1], c[2], c[3], 1) else t.f:SetVertexColor(.72, .8, .85, .8) end
        t.long = 0
        for q, l in ipairs(t.l) do
          l:SetThickness(e.isActive and 2 or 1.5)
          if e.isActive then l:SetColorTexture(c[1], c[2], c[3], .95) else l:SetColorTexture(.72, .8, .85, .5) end
          l:SetStartPoint("TOPLEFT", f.arbre, X[q], -Y[q]) l:SetEndPoint("TOPLEFT", f.arbre, X[q + 1], -Y[q + 1])
          local d = math.sqrt((X[q + 1] - X[q]) ^ 2 + (Y[q + 1] - Y[q]) ^ 2) t[q] = d t.long = t.long + d l:SetShown(d > 1)
        end
        t.g:SetVertexColor(c[1], c[2], c[3], 1) t.g:SetAlpha(0) t.g:Show()
      end
    end end
    for i = k + 1, #traits do local t = traits[i] t.actif, t.sert = false, false for _, l in ipairs(t.l) do l:Hide() end t.g:Hide() t.f:Hide() end
    for _, b in ipairs(noeuds) do b.m_d = 1 end
    for _, b in ipairs(noeuds) do if b.vise and b:IsShown() then chemin(b) bulle(b) end end
    local depense = {}
    for _, g in ipairs(#ids > 0 and C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do depense[g.traitNodeGroupID] = g.currencyInfos[1] and g.currencyInfos[1].spent or 0 end
    local suivant_, du_ -- premier étage fermé de l'arbre ouvert, et ce qu'il lui manque
    for i, a in ipairs(arbres) do
      local t, n = courant(i), depense[a.groupID] or 0
      t.Cale()
      t.t:SetText(a.displayName) t.n:SetText(n)
      -- Limite des étages accessibles. Un étage demande cinq points de plus que le précédent.
      local e, pas = math.max(1, ouverts[i] or 1), (LARGE - 60) / math.max(1, #etages - 1)
      local fini_, but = e >= #etages, 0
      but = fini_ and LARGE + 180 or 134 + (e - .5) * pas
      B.Tween(t, "m_l", neuf and 120 or t.m_l or but, but, .5, function(_, v) t.ouvert:SetWidth(math.max(60, v)) t.bord:ClearAllPoints() t.bord:SetPoint("RIGHT", t, "LEFT", X0 - 90 + v, 0) end, 0)
      t.bord:SetShown(not fini_)
      for k, x in ipairs(t.filets) do x:SetShown(k < #etages and k ~= e and not t.petit) x:SetPoint("LEFT", 134 + (k - .5) * pas, 0) end
      local reste_ = e * 5 - n
      t.manque:SetText(reste_ > 0 and "encore " .. reste_ .. (reste_ > 1 and " points" or " point") .. "\npour l'étage suivant" or "") t.manque:SetShown(not fini_)
      if i == ouvertA and not trois() and not fini_ and reste_ > 0 then suivant_, du_ = e + 1, reste_ end
    end
    for k = 1, math.max(#etages, #f.paliers) do
      local t = f.paliers[k]
      if not t then t = B.Texte(f.arbre, 15, "CENTER") t:SetTextColor(.78, .85, .89) f.paliers[k] = t end
      t:SetText(k == 1 and "départ" or (k - 1) * 5 .. " pts" .. (k == suivant_ and " : encore " .. du_ or "")) t:SetShown(k <= #etages)
      if k == suivant_ then t:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else t:SetTextColor(.78, .85, .89) end
      t:SetPoint("CENTER", f.arbre, "TOPLEFT", X0 + 30 + (k - 1) * (LARGE - 60) / math.max(1, #etages - 1), -1)
    end
    local m = C_Traits.GetTreeCurrencyInfo(config, arbre, false)[1]
    local reste = m and m.quantity or 0
    f.detail:SetText(reste == 0 and "Aucun point à placer" or reste == 1 and "1 point à placer" or reste .. " points à placer")
    if reste > 0 then f.detail:SetTextColor(B.OR[1], B.OR[2], B.OR[3]) else f.detail:SetTextColor(.82, .88, .91) end
    local attente = C_Traits.ConfigHasStagedChanges(config)
    local poses = 0 for _ in pairs(attend) do poses = poses + 1 end
    f.valider.t:SetText(poses > 0 and "Valider (" .. poses .. ")" or "Valider")
    f.valider:SetShown(attente) f.annuler:SetShown(attente)
    f.activer:SetShown(not f.charge.but and groupe ~= C_SpecializationInfo.GetActiveSpecGroup())
    f.segments:SetShown((GetNumSpecGroups() or 1) > 1)
  end
  f = B.Fen({ cle = "talents", titre = "Talents", scene = "plein", ouvre = function() montre = B.MaSpe() ouvertA = montre or 1 groupe = C_SpecializationInfo.GetActiveSpecGroup() or 1 f.segments.Va(groupe, true) end, maj = B.Garde("talents", maj),
    evs = { "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED" } })
  local bs = f.Bloc(500, 40, "TOPLEFT", 660, -130, { dx = -50, delai = .06 })
  f.segments = B.Segments(bs, { "Principale", "Secondaire" }, function(i) groupe = i maj(nil, true) end)
  f.segments:SetPoint("TOPLEFT")
  f.activer = B.Bouton(bs, 170, 34, "Activer celle-ci", function() if not InCombatLockdown() and not f.charge.but then f.charge.Commence(groupe) C_SpecializationInfo.SetActiveSpecGroup(groupe) end end, true) f.activer:SetPoint("LEFT", f.segments, "RIGHT", 40, 0)
  -- Changement de spécialisation : une barre prend la place du bouton pendant l'incantation.
  -- « but » : la spécialisation demandée ; « sort » : l'incantation reconnue ; « bilan » : la fin est affichée.
  local ch = CreateFrame("Frame", nil, bs) f.charge = ch
  ch:SetSize(300, 34) ch:SetPoint("LEFT", f.segments, "RIGHT", 40, 0) ch:Hide()
  ch.b = B.BarreRonde(ch, G, nil, 30) ch.b:SetSize(300, 34) ch.b:SetPoint("CENTER") ch.b:SetMinMaxValues(0, 1)
  ch.t = B.Texte(ch.b, 16, "LEFT", "SemiBold") ch.t:SetPoint("LEFT", 20, 0) ch.t:SetDrawLayer("OVERLAY", 7)
  ch.n = B.Texte(ch.b, 16, "RIGHT", "SemiBold") ch.n:SetPoint("RIGHT", -20, 0) ch.n:SetDrawLayer("OVERLAY", 7)
  ch.aide = B.Texte(ch, 14, "LEFT") ch.aide:SetPoint("TOPLEFT", ch, "BOTTOMLEFT", 8, -4) ch.aide:SetTextColor(.78, .85, .89)
  local NOMS = { "Principale", "Secondaire" }
  local function teinte(c, k) ch.b:SetStatusBarColor(c[1] * k, c[2] * k, c[3] * k) end
  function ch.Commence(g)
    ch.but, ch.sort, ch.bilan, ch.quand = g, nil, nil, GetTime()
    teinte(G, .62) ch.b:SetValue(0) ch.t:SetText("Activation : " .. (NOMS[g] or g)) ch.n:SetText("") ch.aide:SetText("Bouger ou appuyer sur Échap annule.")
    f.activer:Hide() ch:SetAlpha(1) ch:Show()
  end
  function ch.Finit(ok, texte)
    if not ch.but or ch.bilan then return end
    ch.bilan = GetTime()
    teinte(ok and { .45, .85, .6 } or B.ROUGE, .62) ch.b:SetValue(1) ch.t:SetText(texte or ok and (NOMS[ch.but] or ch.but) .. " activée" or "Changement annulé") ch.n:SetText("") ch.aide:SetText("")
    -- Fenêtre fermée ou non, le bilan s'efface seul.
    C_Timer.After(1.4, B.Garde("changement de spécialisation", function() if ch.bilan then ch.but, ch.bilan, ch.sort = nil, nil, nil ch:Hide() f.Rafraichit() end end))
  end
  ch:SetScript("OnUpdate", B.Garde("changement de spécialisation", function()
    if ch.bilan or not ch.but then return end
    if not ch.sort then if GetTime() - ch.quand > 2 then ch.Finit(false, "Impossible pour l'instant") end return end
    local nom, _, _, debut, fin = UnitCastingInfo("player")
    if not B.Connu(nom) or not B.Connu(debut) or not B.Connu(fin) or not nom or fin <= debut then return end
    local reste = math.max(0, fin / 1000 - GetTime())
    ch.b:SetValue(math.max(0, math.min(1, 1 - reste / ((fin - debut) / 1000)))) ch.n:SetText(("%.1f s"):format(reste):gsub("%.", ",", 1))
  end))
  local suit = CreateFrame("Frame")
  for _, n in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_STOP" }) do suit:RegisterUnitEvent(n, "player") end
  suit:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
  suit:SetScript("OnEvent", B.Garde("changement de spécialisation", function(_, n, _, sort)
    if not ch.but or ch.bilan then return end
    if n == "ACTIVE_TALENT_GROUP_CHANGED" then ch.Finit(true) return end
    if n == "UNIT_SPELLCAST_START" then ch.sort = ch.sort or sort or true return end
    -- Seule la fin de cette incantation compte ; une réussite attend le changement lui-même.
    if not ch.sort or B.Connu(sort) and B.Connu(ch.sort) and sort ~= ch.sort then return end
    if n == "UNIT_SPELLCAST_SUCCEEDED" then ch.reussi = true ch.b:SetValue(1) ch.n:SetText("")
      C_Timer.After(1.5, B.Garde("changement de spécialisation", function() ch.reussi = nil if ch.but then ch.Finit(C_SpecializationInfo.GetActiveSpecGroup() == ch.but) end end))
    elseif ch.reussi then return
    -- Fin sans précision : l'ordre des annonces n'est pas garanti, la spécialisation active tranche un peu plus tard.
    elseif n == "UNIT_SPELLCAST_STOP" then C_Timer.After(.6, B.Garde("changement de spécialisation", function() if ch.but and not ch.reussi then ch.Finit(C_SpecializationInfo.GetActiveSpecGroup() == ch.but) end end))
    else ch.Finit(false) end
  end))
  f.arbre = f.Bloc(1700, 780, "TOPLEFT", 0, -YN, { duree = .2 })
  f.paliers = {}
  local bvue bvue = B.Bouton(f.Bloc(170, 34, "TOPLEFT", 1570, -132, { dx = 50, delai = .06, coin = 0 }), 170, 34, "", function() B.db.talentsVue = not trois() and "trois" or nil bvue.Nomme() maj(nil, true) end) bvue:SetPoint("TOPLEFT")
  function bvue.Nomme() bvue.t:SetText(trois() and "Un arbre en grand" or "Les trois arbres") end bvue.Nomme()
  -- Décor assombri.
  B.Nuit(f, 1760, 960, 200, -130, .5)
  -- Les liens passent devant les territoires.
  f.arbre:SetFrameLevel(f:GetFrameLevel() + 4)
  local bv = f.Bloc(300, 40, "TOPLEFT", 1250, -132, { delai = .1, coin = 190 })
  f.valider = B.Bouton(bv, 150, 38, "Valider", function() if not InCombatLockdown() then C_Traits.CommitConfig(config) f.Rafraichit() end end, true) f.valider:SetPoint("RIGHT")
  f.annuler = B.Bouton(bv, 120, 38, "Annuler", function() C_Traits.RollbackConfig(config) f.Rafraichit() end) f.annuler:SetPoint("RIGHT", -162, 0)
  -- Animations : impulsion sur les liens actifs, pulsation des talents disponibles, anneau au survol.
  local t = 0
  f.arbre:SetScript("OnUpdate", B.Garde("courants", function(_, dt)
    t = t + dt
    if not B.db.anims then return end
    for i, x in ipairs(traits) do
      if x.actif then
        local v = (t * .55 + i * .37) % 1.6
        if v < 1 then
          local d, q = v * x.long, 1
          while q < 3 and d > x[q] do d = d - x[q] q = q + 1 end
          local p = x[q] > 0 and d / x[q] or 0
          x.g:SetPoint("CENTER", f.arbre, "TOPLEFT", x.x[q] + (x.x[q + 1] - x.x[q]) * p, -(x.y[q] + (x.y[q + 1] - x.y[q]) * p)) x.g:SetAlpha(math.sin(v * math.pi))
        else x.g:SetAlpha(0) end
      end
    end
    for i, b in ipairs(noeuds) do
      if b.pret then b.o:SetAlpha(.62 + .38 * math.sin(t * 2.2 + i)) end
      if b.vise then b.tour:SetRotation(-t * 4) end
    end
    for i, c in ipairs(courants) do c.bord.x:SetAlpha(.7 + .3 * math.sin(t * 1.6 + i)) end
  end))
  B.Origine(f, TalentMicroButton)
end)
