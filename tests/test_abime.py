# Fichiers de réglages abîmés ou anciens : l'interface se charge quand même.
import os, sys, pathlib
ici = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(ici))
os.environ.setdefault("BIGILUA_PUBLIC", "1")
import client
ko = 0
for nom, lua in {
    "vide": "BIGILUA_DB = nil", "pas une table": "BIGILUA_DB = 'cassé'", "profils cassés": "BIGILUA_DB = { version = 5, profils = 3, attribue = 'x' }",
    "profil cassé": "BIGILUA_DB = { version = 5, profils = { ['Général'] = 'x', autre = { modes = 4, lameLarge = 'grand', anims = 7 } } }",
    "version cassée": "BIGILUA_DB = { version = 'a', lameHaut = {} , places = 9 }", "tables cassées": "BIGILUA_DB = { version = 5, profils = { ['Général'] = { places = { lames = 5, joueur = { 'a' } }, opacites = { suivi = 'x' }, carteTaille = 3, couleurs = { vie = { 1 } }, modes = { lames = 2 } } } }",
    "conversations cassées": "BIGILUA_DB = { version = 5, messages = { a = 3, b = {}, c = { l = { 'x', { t = 'y' } } } } }", "messages cassés": "BIGILUA_DB = { version = 5, messages = 'x' }",
    "0.11": "BIGILUA_DB = { version = 5, lamesFixes = true, visages = false, lameHaut = 60, places = { lames = { 10, 20 } } }",
}.items():
    try:
        os.environ["BIGILUA_REGLAGES"] = lua; rt = client.monte(); j = rt.eval("table.concat(BIGILUA_DB.journal, '\\n')")
        bon = rt.eval("NS.db ~= nil and BIGILUALame1 ~= nil and type(NS.db.modes) == 'table'") and "ERREUR" not in j
        if nom == "0.11": bon = bon and rt.eval("NS.db.lameHaut == 60 and NS.db.modes.lames == 'toujours' and NS.db.cadrePortraits == 'image' and NS.db.places.lames[1] == 10")
        d = "" if bon else [x for x in j.splitlines() if "ERREUR" in x][:2]
    except Exception as e: bon, d = False, str(e)[:300]
    ko += not bon; print("ok  " if bon else "KO  ", "réglages : " + nom, d)
sys.exit(1 if ko else 0)
