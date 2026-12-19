# Installe les outils du pipeline Karaka sur Windows :
# Claude Code, Antigravity CLI (agy), GitHub CLI (gh) et Godot 4.6.2.
#
# A lancer depuis la racine du depot, dans PowerShell (pas besoin d'etre administrateur) :
#   powershell -ExecutionPolicy Bypass -File outils\installer-pipeline.ps1
#
# Le script peut etre relance sans risque : il saute ce qui est deja installe.

$ErrorActionPreference = 'Stop'
$GodotVersion = '4.6.2'
$GodotDossier = Join-Path $env:USERPROFILE "Outils\Godot-$GodotVersion"

function Test-Commande([string]$nom) {
    return [bool](Get-Command $nom -ErrorAction SilentlyContinue)
}

function Ajouter-AuPath([string]$dossier) {
    $actuel = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ($null -eq $actuel) { $actuel = '' }
    $deja = $actuel -split ';' | Where-Object { $_ -and ($_.TrimEnd('\') -ieq $dossier.TrimEnd('\')) }
    if (-not $deja) {
        $nouveau = if ($actuel) { $actuel.TrimEnd(';') + ';' + $dossier } else { $dossier }
        [Environment]::SetEnvironmentVariable('Path', $nouveau, 'User')
        Write-Host "    ajoute au PATH : $dossier"
    }
    if (-not ($env:Path -split ';' | Where-Object { $_.TrimEnd('\') -ieq $dossier.TrimEnd('\') })) {
        $env:Path = $env:Path.TrimEnd(';') + ';' + $dossier
    }
}

function Lancer-Installeur([string]$url) {
    # Lance l'installeur officiel dans un PowerShell separe, pour qu'un "exit" dans
    # son script ne ferme pas celui-ci.
    & powershell -NoProfile -ExecutionPolicy Bypass -Command "irm '$url' | iex"
    if ($LASTEXITCODE -ne 0) { throw "L'installeur $url a echoue (code $LASTEXITCODE)." }
}

# ---------------------------------------------------------------- Claude Code
Write-Host "`n[1/4] Claude Code"
if (Test-Commande 'claude') {
    Write-Host "    deja installe"
} else {
    Lancer-Installeur 'https://claude.ai/install.ps1'
}
Ajouter-AuPath (Join-Path $env:USERPROFILE '.local\bin')

# ---------------------------------------------------------------- Antigravity CLI
Write-Host "`n[2/4] Antigravity CLI (agy)"
if (Test-Commande 'agy') {
    Write-Host "    deja installe"
} else {
    Lancer-Installeur 'https://antigravity.google/cli/install.ps1'
}
Ajouter-AuPath (Join-Path $env:LOCALAPPDATA 'agy\bin')

# ---------------------------------------------------------------- GitHub CLI
Write-Host "`n[3/4] GitHub CLI (gh)"
if (Test-Commande 'gh') {
    Write-Host "    deja installe"
} else {
    & winget install --id GitHub.cli -e --accept-source-agreements --accept-package-agreements
    if ($LASTEXITCODE -ne 0) { throw "winget n'a pas pu installer GitHub CLI (code $LASTEXITCODE)." }
}
$ghDossier = Join-Path $env:ProgramFiles 'GitHub CLI'
if (Test-Path $ghDossier) { Ajouter-AuPath $ghDossier }

# ---------------------------------------------------------------- Godot
Write-Host "`n[4/4] Godot $GodotVersion (version standard)"
$consoleExe = "Godot_v$GodotVersion-stable_win64_console.exe"
if (Test-Path (Join-Path $GodotDossier $consoleExe)) {
    Write-Host "    deja installe dans $GodotDossier"
} else {
    New-Item -ItemType Directory -Force -Path $GodotDossier | Out-Null
    $zip = Join-Path $env:TEMP "godot-$GodotVersion.zip"
    $url = "https://github.com/godotengine/godot-builds/releases/download/$GodotVersion-stable/Godot_v$GodotVersion-stable_win64.exe.zip"
    Write-Host "    telechargement (environ 80 Mo)..."
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $url -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $GodotDossier -Force
    Remove-Item $zip
}
# Commande "godot" : godot.cmd pour PowerShell et CMD, et un petit script sans
# extension pour Git Bash (que Claude Code utilise). Les deux appellent la version
# "console" de Godot, qui affiche ses messages dans le terminal.
$cmd = "@echo off`r`n`"%~dp0$consoleExe`" %*`r`n"
[IO.File]::WriteAllText((Join-Path $GodotDossier 'godot.cmd'), $cmd)
$sh = "#!/bin/sh`nexec `"`$(dirname `"`$0`")/$consoleExe`" `"`$@`"`n"
[IO.File]::WriteAllText((Join-Path $GodotDossier 'godot'), $sh)
Ajouter-AuPath $GodotDossier

# ---------------------------------------------------------------- Verification
Write-Host "`n---- Verification"
$ok = $true
foreach ($c in @('claude', 'agy', 'gh', 'godot', 'git')) {
    if (Test-Commande $c) {
        Write-Host ("    OK    {0}" -f $c)
    } else {
        Write-Host ("    MANQUE {0}" -f $c)
        $ok = $false
    }
}

Write-Host @"

---- Prochaines etapes (dans un NOUVEAU terminal, pour que le PATH soit a jour)
  1. claude          -> connexion a ton compte Claude dans le navigateur
  2. agy             -> connexion a ton compte Google, puis /model : Gemini Helium, reflexion elevee
  3. gh auth login   -> connexion a GitHub
  4. godot --version -> doit afficher 4.6.2
"@
if (-not $ok) { Write-Host "Au moins un outil manque : copie la sortie de ce script a Claude." }
