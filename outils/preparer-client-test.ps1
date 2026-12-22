# Met a jour le client de test depuis le vrai jeu (lecture seule) et y installe l'addon.
# A relancer apres chaque patch de WoW ou chaque modification de l'addon.
$ErrorActionPreference = 'Stop'
$vrai = 'C:\Program Files (x86)\World of Warcraft\_forever_'
$test = 'C:\Program Files (x86)\World of Warcraft\_forever_test_'
$projet = Split-Path $PSScriptRoot
# Le compte est celui du dossier WTF : rien de personnel n'est ecrit ici.
$compte = (Get-ChildItem "$vrai\WTF\Account" -Directory | Where-Object { $_.Name -match '#' } | Select-Object -First 1).Name
# Client ouvert : seul l'addon est copie, il sera pris en compte au prochain lancement.
$ouvert = [bool](Get-Process Wow -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$test\*" })
if (-not $ouvert) { foreach ($n in Get-ChildItem $test -Force | Where-Object { $_.Name -notin 'WTF','Interface','Cache','Logs','Errors','Screenshots' }) {
  $source = Join-Path $vrai $n.Name
  if (-not (Test-Path -LiteralPath $source)) { continue }
  if ($n.PSIsContainer) { robocopy $source $n.FullName /E /NJH /NJS /NP /NFL /NDL | Out-Null; if ($LASTEXITCODE -ge 8) { throw "Copie de $($n.Name) impossible" } }
  else { robocopy $vrai $test $n.Name /NJH /NJS /NP /NFL /NDL | Out-Null; if ($LASTEXITCODE -ge 8) { throw "Copie de $($n.Name) impossible" } }
} }
$addon = "$test\Interface\AddOns\BIGILUA"
robocopy "$projet\addon\BIGILUA" $addon /E /PURGE /NJH /NJS /NP /NFL /NDL | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'Installation de l''addon impossible' }
# OpenMap : la carte du monde choisie, copiee telle quelle.
$carte = "$vrai\Interface\AddOns\OpenMap"
if (Test-Path $carte) { robocopy $carte "$test\Interface\AddOns\OpenMap" /E /NJH /NJS /NP /NFL /NDL | Out-Null; if ($LASTEXITCODE -ge 8) { throw 'Copie d''OpenMap impossible' } }
$conf = "$test\WTF\Config.wtf"
if (-not (Test-Path $conf)) {
  # Reglages d'image et de son du vrai jeu, sans compte ni cache, et aucune synchronisation avec le serveur.
  $l = Get-Content "$vrai\WTF\Config.wtf" -Encoding UTF8 | Where-Object { $_ -notmatch '^SET (account|lastCharacter|CACHE|synchronize|damageMeter|playIntroMovie|scriptErrors)' }
  $l += 'SET synchronizeConfig "0"','SET synchronizeBindings "0"','SET synchronizeChatFrames "0"','SET damageMeterEnabled "1"','SET playIntroMovie "1"','SET scriptErrors "1"'
  [IO.File]::WriteAllLines($conf, [string[]]$l)
}
$b = "$test\WTF\Account\$compte"
New-Item -ItemType Directory -Force $b | Out-Null
if (-not (Test-Path -LiteralPath "$b\bindings-cache.wtf")) { Copy-Item -LiteralPath "$vrai\WTF\Account\$compte\bindings-cache.wtf" -Destination $b }
$v = foreach ($d in $vrai, $test) { (Get-FileHash "$d\Wow.exe").Hash }
if ($v[0] -ne $v[1]) { throw 'Versions differentes' }
if ($ouvert) { "Addon installe, client encore ouvert : relance-le" } else { "Client de test pret : $test\Wow.exe" }
exit 0
