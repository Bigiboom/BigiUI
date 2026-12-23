-- Ce que BigiTools demande au jeu et que le simulateur n'a pas encore. Chargé avant BigiTools.
for n in ("SetBackdrop SetBackdropColor SetBackdropBorderColor SetClampedToScreen StartMoving StopMovingOrSizing SetHighlightTexture SetMaxLines SetTextInsets SetMaxLetters SetFontObject SetAutoFocus SetFocus ClearFocus"):gmatch("%S+") do METHODES[n] = true end
StaticPopupDialogs, tinsert = StaticPopupDialogs or {}, table.insert
-- Ici une unité vaut un pixel (échelle effective 1) : hauteur physique 768, la hauteur de référence du jeu.
function GetPhysicalScreenSize() return 1920, 768 end
function UnitFullName() return "Elyan Brume", nil end
POS = { 5177, -3412, 1 }
function UnitPosition() return POS[1], POS[2], 0, POS[3] end
CHAT_OUVERT = {}
ChatFrameUtil = ChatFrameUtil or {}
function ChatFrameUtil.OpenChat(s) CHAT_OUVERT[#CHAT_OUVERT + 1] = s end
GetLocale = GetLocale or function() return "frFR" end
C_QuestLog.GetTitleForQuestID = C_QuestLog.GetTitleForQuestID or function() return "Plumes pour Grull" end
INFOBULLES = {}
TooltipDataProcessor = { AddTooltipPostCall = function(genre, f) INFOBULLES[#INFOBULLES + 1] = f end }
CAPTURES = 0
function Screenshot() CAPTURES = CAPTURES + 1 EV("SCREENSHOT_SUCCEEDED") end
