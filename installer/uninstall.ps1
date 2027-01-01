# Viscera Cleanup Detail - QoL mod: uninstaller.
# Restores the script packages and .ini files saved by install.bat.
param([string]$GameDir = '')

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Test-GameDir([string]$d) {
	return $d -and (Test-Path "$d\UDKGame\Script\VisceraGame.u")		# not Join-Path: that stops on a drive that isn't there
}

# Config folders the game may read. Normally UDKGame\Config in the game folder, but in "installed mode" (e.g. a
# Steam library under Program Files) the game reads Documents\My Games\<MyDocumentsSubDirName>\UDKGame\Config
# instead and ignores the game folder's copies. Every one that exists is handled.
function Get-ConfigDirs([string]$gameDir) {
	$dirs = @(Join-Path $gameDir 'UDKGame\Config')
	$sub = 'Viscera'
	$def = Join-Path $gameDir 'UDKGame\Config\DefaultEngine.ini'
	if (Test-Path $def) {
		$m = Select-String -Path $def -Pattern '^\s*MyDocumentsSubDirName\s*=\s*(.+?)\s*$' | Select-Object -First 1
		if ($m) { $sub = $m.Matches[0].Groups[1].Value }
	}
	$docs = [Environment]::GetFolderPath('MyDocuments')
	if ($docs) {
		$user = Join-Path $docs ('My Games\' + $sub + '\UDKGame\Config')
		if (Test-Path $user) { $dirs += $user }
	}
	return $dirs
}

# A folder given on the command line must be the game folder: never fall back to searching for another install.
if ($GameDir -and -not (Test-GameDir $GameDir)) {
	Write-Host "Not a Viscera Cleanup Detail folder (no UDKGame\Script\VisceraGame.u): $GameDir" -ForegroundColor Red
	Write-Host 'Nothing was changed.' -ForegroundColor Red
	exit 1
}
if (-not (Test-GameDir $GameDir)) {
	$d = $here
	while ($d -and -not (Test-GameDir $d)) {
		$p = Split-Path -Parent $d
		if ($p -eq $d) { $d = $null; break }
		$d = $p
	}
	$GameDir = $d
}
if (-not $GameDir) {
	try {
		$steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
		$libs = @($steam)
		$vdf = "$steam\steamapps\libraryfolders.vdf"
		if (Test-Path $vdf) {
			foreach ($m in [regex]::Matches((Get-Content $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' }
		}
		foreach ($l in $libs) { $c = "$($l.TrimEnd('\'))\steamapps\common\Viscera"; if (Test-GameDir $c) { $GameDir = $c; break } }
	} catch {}
}
if (-not $GameDir) {
	Write-Host 'Could not find Viscera Cleanup Detail. Run: uninstall.bat "C:\path\to\steamapps\common\Viscera"' -ForegroundColor Red
	exit 1
}
if (Get-Process -Name UDK -ErrorAction SilentlyContinue) {
	Write-Host 'The game is running. Close it and run the uninstaller again.' -ForegroundColor Red
	exit 1
}

$restored = $false
foreach ($f in @('UDKGame\Script\VisceraGame.u', 'UDKGame\Script\VisceraGameContent.u', 'UDKGame\Script\VisceraUI.u', 'Binaries\Win64\UDK.exe')) {
	$p = Join-Path $GameDir $f
	if (Test-Path "$p.qol-backup") {
		Copy-Item "$p.qol-backup" $p -Force
		Remove-Item "$p.qol-backup"
		Write-Host "Restored $f"
		$restored = $true
	}
}
# Connection stats helper (a file the mod added).
$statsDll = Join-Path $GameDir 'Binaries\Win64\UserCode\QoLNetStats.dll'
if (Test-Path $statsDll) {
	Remove-Item $statsDll -Force
	Write-Host 'Removed Binaries\Win64\UserCode\QoLNetStats.dll'
	$restored = $true
}
# Mod loader: its helper, its own files, and the mods that came with this version. Mods added by hand are kept (without the
# loader they do nothing).
$router = Join-Path $GameDir 'Binaries\Win64\UserCode\QoLRouter.dll'
if (Test-Path $router) {
	Remove-Item $router -Force
	Write-Host 'Removed the mod loader'
	$restored = $true
}
$modsDir = Join-Path $GameDir 'Mods'
Remove-Item (Join-Path $modsDir 'loader.log'), (Join-Path $modsDir 'loading-mods.txt') -ErrorAction SilentlyContinue
foreach ($m in @(Get-ChildItem -Path (Join-Path $here 'Mods') -Directory -ErrorAction SilentlyContinue)) {
	$to = Join-Path $modsDir $m.Name
	if (Test-Path $to) { Remove-Item $to -Recurse -Force; Write-Host "Removed mod $($m.Name)" }
}
if ((Test-Path $modsDir) -and -not (Get-ChildItem $modsDir -Force)) { Remove-Item $modsDir }
# Modern networking: the original Steam library was kept as steam_api64_o.dll.
$api = Join-Path $GameDir 'Binaries\Win64\steam_api64.dll'
$apiOrig = Join-Path $GameDir 'Binaries\Win64\steam_api64_o.dll'
if ((Test-Path $apiOrig) -and (Get-FileHash $apiOrig -Algorithm SHA256).Hash -eq '8AB1B0786E8CC05417027177D6F8436EECD937CBC194F5E5A60B2E24CCC517DA') {
	Copy-Item $apiOrig $api -Force
	Remove-Item $apiOrig
	Remove-Item (Join-Path $GameDir 'Binaries\Win64\QoLSteamNet.mode'), (Join-Path $GameDir 'Binaries\Win64\QoLSteamNet.off') -ErrorAction SilentlyContinue
	Write-Host 'Restored Binaries\Win64\steam_api64.dll'
	$restored = $true
}
# Settings: the game folder's config and, in installed mode, the one in My Games.
foreach ($cfg in @(Get-ConfigDirs $GameDir)) {
	foreach ($f in @('DefaultEngine.ini', 'DefaultGame.ini', 'UDKEngine.ini', 'UDKGame.ini', 'VCProviders.ini')) {
		$p = Join-Path $cfg $f
		if (Test-Path "$p.qol-backup") {
			Copy-Item "$p.qol-backup" $p -Force
			Remove-Item "$p.qol-backup"
			Write-Host "Restored $p"
			$restored = $true
		}
	}
}
# The host menu's office entry name.
$p = Join-Path $GameDir 'UDKGame\Localization\INT\VCProviders.int'
if (Test-Path "$p.qol-backup") {
	Copy-Item "$p.qol-backup" $p -Force
	Remove-Item "$p.qol-backup"
	Write-Host "Restored $p"
	$restored = $true
}
foreach ($d in @('UDKGame\Content\VCDProgression', 'UDKGame\Content\QoLMod')) {
	$p = Join-Path $GameDir $d
	if (Test-Path $p) {
		Remove-Item $p -Recurse -Force
		Write-Host "Removed $d (custom models)"
		$restored = $true
	}
}
if (-not $restored) {
	Write-Host 'No backups found. Steam > Properties > Installed Files > Verify integrity also restores the original files.' -ForegroundColor Yellow
}
exit 0
