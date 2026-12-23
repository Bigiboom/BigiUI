-- L'infobulle du jeu, dessinée comme l'addon l'habille. Seulement pour les photos et les films : les textes sont inventés.
local B, t = NS, GameTooltip
t:SetFrameStrata("TOOLTIP") t.shown = false
local fond = B.Carte(t, 8, .03, .045, .065, .95, "BACKGROUND", -8) B.Bord(t, 8, 1, 1, 1, .12)
local l = {}
local function vide() for _, x in ipairs(l) do x:SetText("") x.serre = nil end t.k = 0 end
local function ligne(s, r, g, b) t.k = t.k + 1 local x = l[t.k] if not x then x = B.Texte(t, t.k == 1 and 20 or 16, "LEFT") l[t.k] = x end x:SetText(s) x:SetTextColor(r or 1, g or .82, b or 0) end
function t:SetOwner(o, a) t.de, t.ou = o, a t.shown = false t.large = 0 vide() end
function t:SetText(s, r, g, b) vide() ligne(s, r, g, b) end
function t:AddLine(s, r, g, b) ligne(s, r, g, b) end
function t:SetMinimumWidth(v) t.large = v end
function t:Show()
  local w, y = (t.large or 0) - 30, 12
  for i = 1, t.k do w = math.max(w, math.min(math.max(340, w), l[i]:GetStringWidth())) end
  for i = 1, t.k do l[i]:ClearAllPoints() l[i]:SetWidth(w + 4) l[i]:SetPoint("TOPLEFT", 14, -y) y = y + l[i]:GetStringHeight() + 5 end
  t:SetSize(w + 30, y + 8)
  if t.ou == "ANCHOR_NONE" then t.shown = true return end
  t:ClearAllPoints()
  local o = t.de
  if t.ou == "ANCHOR_CURSOR" then t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", SOURIS[1] + 18, SOURIS[2] + 8)
  elseif t.ou == "ANCHOR_LEFT" then t:SetPoint("BOTTOMRIGHT", o, "TOPLEFT")
  elseif t.ou == "ANCHOR_BOTTOM" then t:SetPoint("TOP", o, "BOTTOM") elseif t.ou == "ANCHOR_TOPLEFT" then t:SetPoint("BOTTOMLEFT", o, "TOPLEFT") else t:SetPoint("BOTTOMLEFT", o, "TOPRIGHT") end
  t.shown = true
end
function t:Hide() t.shown = false end
local function objet() vide() ligne("Robe du crépuscule", .12, 1, 0) ligne("Torse, tissu", 1, 1, 1) ligne("58 Armure", 1, 1, 1) ligne("+14 Endurance", 1, 1, 1) ligne("+17 Intelligence", 1, 1, 1) ligne("Équipé : augmente les dégâts et les soins de vos sorts de 11 au maximum.", .12, 1, 0) ligne("Niveau 54 requis", 1, 1, 1) t:Show() end
local function sort_() vide() ligne("Concentration améliorée", 1, 1, 1) ligne("Vos sorts ont 6 % de chances de plus de rendre le suivant gratuit.", 1, .82, 0) end
for _, n in ipairs({ "SetItemByID", "SetBagItem", "SetInventoryItem", "SetMerchantItem", "SetBuybackItem", "SetInboxItem", "SetSendMailItem", "SetQuestLogItem", "SetQuestItem", "SetLootItem" }) do t[n] = function() objet() return true end end
for _, n in ipairs({ "SetSpellByID", "SetSpellBookItem", "SetTrainerService", "SetAction", "SetPetAction", "SetShapeshift" }) do t[n] = function() sort_() return true end end
-- Marchand, équipement et sorts : l'infobulle parle de ce qui est sous la souris.
function t:SetMerchantItem(i) vide() ligne(VENTE and VENTE[i] or "Article", 1, 1, 1) ligne("Se vend en boutique", .8, .86, .9) ligne("Clic : acheter la quantité choisie", 1, .82, 0) t:Show() return true end
local PIECES = { "Tête", "Cou", "Épaules", "Dos", "Torse", "Chemise", "Tabard", "Poignets", "Mains", "Taille", "Jambes", "Pieds", "Doigt", "Doigt", "Bijou", "Bijou", "Main droite", "Main gauche", "À distance" }
function t:SetInventoryItem(_, i) vide() local r, g, b = B.Qualite(i % 3 + 1) ligne(C_Item.GetItemNameByID(i * 5) or "Équipement", r, g, b) ligne(PIECES[i] or "", 1, 1, 1) ligne("58 Armure", 1, 1, 1) ligne("+14 Endurance", 1, 1, 1) ligne("+17 Intelligence", 1, 1, 1) ligne("Niveau 54 requis", 1, 1, 1) t:Show() return true end
