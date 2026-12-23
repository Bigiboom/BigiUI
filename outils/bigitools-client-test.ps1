# Ouvre l'application BigiTools sur le client de test au lieu du jeu habituel. La base de personnages reste la même.
# -Essai : vérifie et prépare, sans ouvrir l'application.
param([switch]$Essai)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
function Show-Avis($t) { if ($Essai) { "AVIS : $t" } else { [void][Windows.Forms.MessageBox]::Show($t, 'BigiTools (client de test)') } }
$wow = 'C:\Program Files (x86)\World of Warcraft'
$test = "$wow\_forever_test_"
$app = Join-Path (Split-Path (Split-Path $PSScriptRoot)) 'BigiTools\app\dist\BigiTools-win32-x64\BigiTools.exe'
if (-not (Test-Path -LiteralPath $app)) { Show-Avis "Application introuvable : $app"; exit 1 }
# Une seule fenêtre est permise : la seconde ne ferait que ramener la première, réglée sur le jeu habituel.
if (Get-Process BigiTools -ErrorAction SilentlyContinue) { Show-Avis "BigiTools est déjà ouvert. Le fermer, puis relancer ce raccourci."; exit 1 }
# Nouvelle construction prête dans dist-next : mise en place ici, application fermée. L'ancienne est gardée dans dist-ancien.
$actuel = Split-Path $app
$dist = Split-Path (Split-Path $actuel)
$neuf = "$dist\dist-next\BigiTools-win32-x64"
if ((Test-Path -LiteralPath "$neuf\BigiTools.exe") -and -not $Essai) {
  $garde = "$dist\dist-ancien\BigiTools-$(Get-Date -Format 'yyyy-MM-dd-HHmmss')"
  New-Item -ItemType Directory -Force "$dist\dist-ancien" | Out-Null
  try {
    Move-Item -LiteralPath $actuel -Destination $garde
    try { Move-Item -LiteralPath $neuf -Destination $actuel } catch { Move-Item -LiteralPath $garde -Destination $actuel; throw }
  } catch { Show-Avis "Mise à jour de l'application impossible : $($_.Exception.Message)"; exit 1 }
}
# L'addon garde banque, courrier et métiers de chaque personnage. Parti de zéro dans le client de test, il les ferait disparaître
# des fiches de l'application jusqu'à la prochaine visite : sa mémoire est reprise du jeu habituel, lu sans être modifié.
foreach ($source in Get-ChildItem "$wow\_forever_\WTF\Account\*\SavedVariables\BigiTools.lua") {
  $compte = $source.Directory.Parent.Name
  $dossier = "$test\WTF\Account\$compte\SavedVariables"
  $cible = "$dossier\BigiTools.lua"
  if (-not (Test-Path -LiteralPath $dossier)) { continue }
  if ((Test-Path -LiteralPath $cible) -and (Select-String -LiteralPath $cible -SimpleMatch '["bank"]' -Quiet)) { continue }
  if (Get-Process Wow -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$test\*" }) {
    Show-Avis "À faire une seule fois : fermer complètement le client de test, puis relancer ce raccourci avant le jeu."; exit 1
  }
  Copy-Item -LiteralPath $source.FullName -Destination $cible -Force
}
if ($Essai) { "Prêt : $app sur $test"; exit 0 }
$env:BIGITOOLS_WOW_DIR = $test.Replace('\', '/')
Remove-Item Env:ELECTRON_RUN_AS_NODE -ErrorAction SilentlyContinue
Start-Process -FilePath $app -WorkingDirectory (Split-Path $app)
