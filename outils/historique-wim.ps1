# Donne au client de test l'historique de WIM du vrai jeu (lecture seule). BIGILUA le reprend a la connexion.
# La copie reste sur cet ordinateur, dans un petit addon a part ; il peut etre supprime une fois la reprise faite.
$ErrorActionPreference = 'Stop'
$jeu = 'C:\Program Files (x86)\World of Warcraft'
$source = Get-ChildItem "$jeu\_forever_\WTF\Account" -Directory | ForEach-Object { Get-Item -LiteralPath "$($_.FullName)\SavedVariables\WIM.lua" -ErrorAction SilentlyContinue } | Sort-Object LastWriteTime | Select-Object -Last 1
if (-not $source) { throw 'Aucun historique WIM' }
$cible = "$jeu\_forever_test_\Interface\AddOns\BIGILUA_WIM"
New-Item -ItemType Directory -Force $cible | Out-Null
Copy-Item -LiteralPath $source.FullName -Destination "$cible\Historique.lua"
[IO.File]::WriteAllText("$cible\BIGILUA_WIM.toc", "## Interface: 16001`n## Title: BIGILUA - historique WIM`n`nHistorique.lua`n")
"Historique pret : $cible"
