# Viscera Cleanup Detail - QoL mod: installer.
# Installs the modded script packages (VisceraGame.u, plus VisceraGameContent.u when included) and raises the network rate limits in UDKEngine.ini.
# Every replaced file is backed up first; run uninstall.bat to restore them.
param([string]$GameDir = '')

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Test-GameDir([string]$d) {
	return $d -and (Test-Path "$d\UDKGame\Script\VisceraGame.u")		# not Join-Path: that stops on a drive that isn't there
}

function Find-GameDir {
	# 1) The mod folder was placed somewhere inside the game folder.
	$d = $here
	while ($d) {
		if (Test-GameDir $d) { return $d }
		$p = Split-Path -Parent $d
		if ($p -eq $d) { break }
		$d = $p
	}
	# 2) Steam libraries.
	$steam = $null
	try { $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath } catch {}
	$libs = @()
	if ($steam) {
		$libs += $steam
		$vdf = "$steam\steamapps\libraryfolders.vdf"
		if (Test-Path $vdf) {
			foreach ($m in [regex]::Matches((Get-Content $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) {
				$libs += $m.Groups[1].Value -replace '\\\\', '\'
			}
		}
	}
	foreach ($l in $libs) {
		$c = "$($l.TrimEnd('\'))\steamapps\common\Viscera"
		if (Test-GameDir $c) { return $c }
	}
	return $null
}

function Set-IniValue([string[]]$lines, [string]$section, [string]$key, [string]$value) {
	$out = New-Object System.Collections.Generic.List[string]
	$inSection = $false; $done = $false; $seenSection = $false
	foreach ($line in $lines) {
		if ($line -match '^\s*\[(.+)\]\s*$') {
			if ($inSection -and -not $done) { $out.Add("$key=$value"); $done = $true }
			$inSection = ($matches[1] -eq $section)
			if ($inSection) { $seenSection = $true }
		}
		elseif ($inSection -and $line -match ('^\s*' + [regex]::Escape($key) + '\s*=')) {
			if (-not $done) { $out.Add("$key=$value"); $done = $true }
			continue
		}
		$out.Add($line)
	}
	if ($inSection -and -not $done) { $out.Add("$key=$value"); $done = $true }
	if (-not $seenSection) { $out.Add(''); $out.Add("[$section]"); $out.Add("$key=$value") }
	return ,$out.ToArray()
}

# Makes the engine look for packages in our own Mods folder too (Paths: sounds and models, ScriptPaths: code). $plus is '+' in
# a Default*.ini file, which adds to the engine's own list. Lines that are there already aren't added twice.
function Add-ModsFolder([string[]]$lines, [string]$plus) {
	$want = @("${plus}Paths=..\..\Mods", "${plus}ScriptPaths=..\..\Mods")
	$out = New-Object System.Collections.Generic.List[string]
	$inSection = $false; $at = -1
	foreach ($line in $lines) {
		if ($line -match '^\s*\[(.+)\]\s*$') { $inSection = ($matches[1] -eq 'Core.System') }
		elseif ($inSection -and $want -contains $line.Trim()) { continue }
		$out.Add($line)
		if ($inSection -and $line.Trim() -ne '') { $at = $out.Count }
	}
	if ($at -lt 0) { $out.Add('[Core.System]'); $at = $out.Count }
	$out.InsertRange($at, [string[]]$want)
	return ,$out.ToArray()
}

# A folder given on the command line must be the game folder: never fall back to searching for another install.
if ($GameDir -and -not (Test-GameDir $GameDir)) {
	Write-Host "Not a Viscera Cleanup Detail folder (no UDKGame\Script\VisceraGame.u): $GameDir" -ForegroundColor Red
	Write-Host 'Nothing was changed.' -ForegroundColor Red
	exit 1
}
if (-not (Test-GameDir $GameDir)) { $GameDir = Find-GameDir }
if (-not $GameDir) {
	Write-Host 'Could not find Viscera Cleanup Detail. Run: install.bat "C:\path\to\steamapps\common\Viscera"' -ForegroundColor Red
	exit 1
}
Write-Host "Game folder: $GameDir"

if (Get-Process -Name UDK -ErrorAction SilentlyContinue) {
	Write-Host 'The game is running. Close it and run the installer again.' -ForegroundColor Red
	exit 1
}

# Script packages this mod can replace, with the hashes of the stock files it was built from (Steam build of May 2025).
# A package missing from this folder must be stock: a later build of the mod may have replaced it, and the
# packages are compiled against each other, so it is put back.
$Packages = @(
	@{ Name = 'VisceraGame.u';        Stock = '64DFFF24ED066D922ACC3311648852717B569C63050CEC1BBABAE3FA33FBEFC4' },
	@{ Name = 'VisceraGameContent.u'; Stock = 'EE0D08992DCB0D4A1187C1CB2E6356B7B02683F7BE53D9226FE60D5E47228FB2' },
	@{ Name = 'VisceraUI.u';          Stock = 'A6004E2A1629DB6E23069549D18658BF2E9893476FF5DFB6D7E47EB5870F8DCD' }   # menus, since 1.2.0
)

# Check every package first, so a mismatch changes nothing.
$plan = @()
foreach ($pk in $Packages) {
	$target = Join-Path $GameDir ('UDKGame\Script\' + $pk.Name)
	$bak = "$target.qol-backup"
	$modFile = Join-Path $here $pk.Name
	$curHash = (Get-FileHash $target -Algorithm SHA256).Hash
	$bakIsStock = (Test-Path $bak) -and ((Get-FileHash $bak -Algorithm SHA256).Hash -eq $pk.Stock)

	if (-not (Test-Path $modFile)) {
		if ($curHash -eq $pk.Stock) { $action = 'stock' }
		elseif ($bakIsStock) { $action = 'restore' }
		else { $action = 'bad' }
	}
	else {
		$modHash = (Get-FileHash $modFile -Algorithm SHA256).Hash
		if ($curHash -eq $modHash) { $action = 'same' }
		elseif ($curHash -eq $pk.Stock) { $action = 'fresh' }
		elseif ($bakIsStock) { $action = 'upgrade' }
		else { $action = 'bad' }
	}
	if ($action -eq 'bad') {
		Write-Host "$($pk.Name) does not match the game version this mod was built for (the game may have been updated)." -ForegroundColor Red
		Write-Host 'Nothing was changed. The mod needs rebuilding against the new version.' -ForegroundColor Red
		exit 1
	}
	$plan += @{ Name = $pk.Name; Target = $target; Bak = $bak; Mod = $modFile; Action = $action }
}

# Save games (the office, reports, stats): copied into Saves\QoL-backups\<date and time>\ before anything changes, on
# every install. The last 10 backups are kept. The game folder's Saves and, in installed mode, the one in My Games.
$savesSub = 'Viscera'
$defEngine = Join-Path $GameDir 'UDKGame\Config\DefaultEngine.ini'
if (Test-Path $defEngine) {
	$m = Select-String -Path $defEngine -Pattern '^\s*MyDocumentsSubDirName\s*=\s*(.+?)\s*$' | Select-Object -First 1
	if ($m) { $savesSub = $m.Matches[0].Groups[1].Value }
}
$saveDirs = @(Join-Path $GameDir 'Saves')
$docsDir = [Environment]::GetFolderPath('MyDocuments')
if ($docsDir) {
	$saveDirs += Join-Path $docsDir ('My Games\' + $savesSub + '\Saves')
	$saveDirs += Join-Path $docsDir ('My Games\' + $savesSub + '\UDKGame\Saves')
}
$stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'
foreach ($sd in $saveDirs) {
	$saves = @(Get-ChildItem -Path $sd -Filter '*.sav' -File -ErrorAction SilentlyContinue)
	if ($saves.Count -eq 0) { continue }
	$root = Join-Path $sd 'QoL-backups'
	$dest = Join-Path $root $stamp
	New-Item -ItemType Directory -Path $dest -Force | Out-Null
	foreach ($s in $saves) { Copy-Item $s.FullName (Join-Path $dest $s.Name) -Force }
	$copied = @(Get-ChildItem -Path $dest -Filter '*.sav' -File).Count
	if ($copied -ne $saves.Count) {
		Write-Host "Could not back up your saves in $sd. Nothing was changed." -ForegroundColor Red
		exit 1
	}
	Write-Host "Saves backed up ($copied files, your office included) to $dest"
	Get-ChildItem -Path $root -Directory | Sort-Object Name -Descending | Select-Object -Skip 10 | Remove-Item -Recurse -Force
}

foreach ($p in $plan) {
	switch ($p.Action) {
		'same'    { Write-Host "$($p.Name): mod already installed." }
		'stock'   { }
		'fresh'   {
			if (-not (Test-Path $p.Bak)) { Copy-Item $p.Target $p.Bak }
			Copy-Item $p.Mod $p.Target -Force
			Write-Host "$($p.Name): installed (original saved as $($p.Name).qol-backup)."
		}
		'upgrade' {
			Copy-Item $p.Mod $p.Target -Force
			Write-Host "$($p.Name): replaced an earlier build of this mod (original still saved as $($p.Name).qol-backup)."
		}
		'restore' {
			Copy-Item $p.Bak $p.Target -Force
			Remove-Item $p.Bak
			Write-Host "$($p.Name): this build uses the original, so it was restored."
		}
	}
}

# Connection stats helper: a small new file the game's script reads tab-screen stats and connecting progress
# through. It only reports anything when modern networking is enabled. Nothing of the game's is replaced.
$statsDll = Join-Path $here 'UserCode\QoLNetStats.dll'
$userCode = Join-Path $GameDir 'Binaries\Win64\UserCode'
if (Test-Path $statsDll) {
	if (-not (Test-Path $userCode)) { New-Item -ItemType Directory -Path $userCode | Out-Null }
	Copy-Item $statsDll (Join-Path $userCode 'QoLNetStats.dll') -Force
	Write-Host "Connection stats helper installed in $userCode"
}

# Mod loader: its helper file, and the mods that come with this version, one folder each in Mods (a folder of our own in the
# folder for mods, which it already searches). Other mods there are left alone.
$router = Join-Path $here 'UserCode\QoLRouter.dll'
if (Test-Path $router) {
	if (-not (Test-Path $userCode)) { New-Item -ItemType Directory -Path $userCode | Out-Null }
	Copy-Item $router (Join-Path $userCode 'QoLRouter.dll') -Force
	$modsDir = Join-Path $GameDir 'Mods'
	if (-not (Test-Path $modsDir)) { New-Item -ItemType Directory -Path $modsDir | Out-Null }
	Write-Host "Mod loader installed. Mods go in $modsDir"
	foreach ($m in @(Get-ChildItem -Path (Join-Path $here 'Mods') -Directory -ErrorAction SilentlyContinue)) {
		$to = Join-Path $modsDir $m.Name
		if (Test-Path $to) { Remove-Item $to -Recurse -Force }		# an earlier version of this same mod
		Copy-Item $m.FullName $to -Recurse
		Write-Host "Mod installed: $($m.Name)"
	}
}

# Modern networking is standard since 1.3.1: installed (or updated to this version) with the mod, through the same
# script enable-modern-networking.bat runs, with all its checks. Options > QoL > Networking can still switch the game
# to the old networking, and disable-modern-networking.bat removes it. If it can't be installed (the game's Steam
# library isn't the expected version), the mod still installs and plays with the original networking.
Write-Host ''
& (Join-Path $here 'modern-networking.ps1') -GameDir $GameDir
if ($LASTEXITCODE -ne 0) {
	Write-Host 'Modern networking was not installed, so the game keeps its original networking. Everything else works.' -ForegroundColor Yellow
}
Write-Host ''

# Custom models: a new content package (nothing of the game's is replaced). Only the local player's view uses it;
# players without it see the stock models.
# Each tool is a base model plus one package per upgrade part (ProgSniffer_*.upk, ProgMop_*.upk, ...) and its
# animations (ProgAnims_<Tool>.upk). Packages not in this build
# (parts dropped since, the old single ProgAssets.upk) are removed so the folder always matches the build.
$assetsDir = Join-Path $GameDir 'UDKGame\Content\VCDProgression'
$models = @(Get-ChildItem -Path $here -Filter '*.upk' | Where-Object { $_.Name -like 'Prog*_*.upk' })
if ($models.Count -gt 0) {
	if (-not (Test-Path $assetsDir)) { New-Item -ItemType Directory -Path $assetsDir | Out-Null }
	Get-ChildItem -Path $assetsDir -Filter '*.upk' | Where-Object { $models.Name -notcontains $_.Name } | Remove-Item -Force
	foreach ($m in $models) { Copy-Item $m.FullName (Join-Path $assetsDir $m.Name) -Force }
	Write-Host "Custom models: $($models.Count) package(s) installed in $assetsDir"
}
elseif (Test-Path $assetsDir) {
	# This build has no custom models: left over from the progression mod, which this replaces.
	Remove-Item $assetsDir -Recurse -Force
	Write-Host "Removed the progression mod's custom models ($assetsDir)."
}
# An early version put the models in Content\QoLMod; nothing uses that any more.
$old = Join-Path $GameDir 'UDKGame\Content\QoLMod'
if (Test-Path $old) { Remove-Item $old -Recurse -Force }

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

$settings = Join-Path $here 'QoLSettings.ini'

# Writes a file but keeps its timestamp. The engine rebuilds UDKEngine.ini / UDKGame.ini from the Default*.ini files
# whenever their timestamps differ from the ones stored in [IniVersion], throwing away everything written there, so a
# Default file must never look changed.
function Write-KeepTime([string]$path, $lines) {
	$t = (Get-Item $path).LastWriteTimeUtc
	Set-Content -Path $path -Value $lines -Encoding ASCII
	(Get-Item $path).LastWriteTimeUtc = $t
}

function Set-NetRates($lines) {
	# The joining player's requested rate and the host's ceilings (bytes/s). The rate the host actually gives each
	# player is the HostSendRateKB setting; the ceilings only need to be above it.
	$lines = Set-IniValue $lines 'Engine.Player' 'ConfiguredInternetSpeed' '500000'
	$lines = Set-IniValue $lines 'Engine.Player' 'ConfiguredLanSpeed' '500000'
	$lines = Set-IniValue $lines 'IpDrv.TcpNetDriver' 'MaxClientRate' '500000'
	$lines = Set-IniValue $lines 'IpDrv.TcpNetDriver' 'MaxInternetClientRate' '500000'
	$lines = Set-IniValue $lines 'IpDrv.TcpNetDriver' 'NetServerMaxTickRate' '60'
	# Online play goes through Steam's driver, which does NOT pick up the lines above: it needs its own (without them
	# it runs at 10 KB/s).
	$lines = Set-IniValue $lines 'OnlineSubsystemSteamworks.IpNetDriverSteamworks' 'MaxClientRate' '500000'
	$lines = Set-IniValue $lines 'OnlineSubsystemSteamworks.IpNetDriverSteamworks' 'MaxInternetClientRate' '500000'
	$lines = Set-IniValue $lines 'OnlineSubsystemSteamworks.IpNetDriverSteamworks' 'NetServerMaxTickRate' '60'
	return ,$lines
}

$configDirs = @(Get-ConfigDirs $GameDir)
foreach ($cfg in $configDirs) {
	# Network rates: in the file the game reads (UDKEngine.ini) and in the one it is rebuilt from (DefaultEngine.ini).
	foreach ($name in @('DefaultEngine.ini', 'UDKEngine.ini')) {
		$ini = Join-Path $cfg $name
		if (-not (Test-Path $ini)) {
			if ($name -eq 'UDKEngine.ini') { Write-Host "Not found: $ini (start the game once, then rerun)." -ForegroundColor Yellow }
			continue
		}
		if (-not (Test-Path "$ini.qol-backup")) { Copy-Item $ini "$ini.qol-backup" }
		$lines = Set-NetRates (Get-Content $ini)
		$lines = Add-ModsFolder $lines $(if ($name -like 'Default*') { '+' } else { '' })
		if ($name -like 'Default*') { Write-KeepTime $ini $lines } else { Set-Content -Path $ini -Value $lines -Encoding ASCII }
		# Read it back, so a failed write can't go unnoticed.
		$ok = (Select-String -Path $ini -Pattern '^\s*MaxInternetClientRate\s*=\s*500000\s*$').Count -ge 2
		if ($ok) { Write-Host "Network rates set in $ini" }
		else { Write-Host "Could not set the network rates in $ini" -ForegroundColor Red }
		if ((Select-String -Path $ini -Pattern '^\+?(Script)?Paths=\.\.\\\.\.\\Mods\s*$').Count -eq 2) { Write-Host "Mods folder set in $ini" }
		else { Write-Host "Could not set the mods folder in $ini" -ForegroundColor Red }
	}

	# Player limit. When a game starts hosting (UWorld::Listen) the engine caps every player's connection at
	# 10 KB/s if the game allows more than 16 players, and VCD allows 32: that, not the rate settings, held all
	# online play to 10 KB/s. 16 players (the most below that check) keeps the full rate. In the file the game reads and the one it is rebuilt from.
	foreach ($name in @('DefaultGame.ini', 'UDKGame.ini')) {
		$gameIni = Join-Path $cfg $name
		if (-not (Test-Path $gameIni)) { continue }
		if (-not (Test-Path "$gameIni.qol-backup")) { Copy-Item $gameIni "$gameIni.qol-backup" }
		$lines = Set-IniValue (Get-Content $gameIni) 'Engine.GameInfo' 'MaxPlayers' '16'
		if ($name -like 'Default*') { Write-KeepTime $gameIni $lines } else { Set-Content -Path $gameIni -Value $lines -Encoding ASCII }
		if (Select-String -Path $gameIni -Pattern '^\s*MaxPlayers\s*=\s*16\s*$' -Quiet) { Write-Host "Player limit 16 (full network rate) set in $gameIni" }
		else { Write-Host "Could not set the player limit in $gameIni" -ForegroundColor Red }
	}

	# QoL feature settings: added once, so later edits survive reinstalls. Also into DefaultGame.ini, so they survive
	# the engine rebuilding UDKGame.ini. On a reinstall, settings this version adds are appended to the section with
	# their defaults; the ones already there are left as you set them.
	foreach ($name in @('DefaultGame.ini', 'UDKGame.ini')) {
		$gameIni = Join-Path $cfg $name
		if (-not (Test-Path $settings) -or -not (Test-Path $gameIni)) { continue }
		if (Select-String -Path $gameIni -Pattern '^\s*\[VisceraGame\.VCQoLConfig\]' -Quiet) {
			$lines = @(Get-Content $gameIni)
			$have = @{}
			$inSec = $false
			foreach ($l in $lines) {
				if ($l -match '^\s*\[(.+)\]\s*$') { $inSec = ($matches[1] -eq 'VisceraGame.VCQoLConfig') }
				elseif ($inSec -and $l -match '^\s*([A-Za-z0-9_]+)\s*=') { $have[$matches[1]] = $true }
			}
			$added = @()
			foreach ($l in @(Get-Content $settings)) {
				if ($l -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*)$' -and -not $have.ContainsKey($matches[1])) {
					$lines = Set-IniValue $lines 'VisceraGame.VCQoLConfig' $matches[1] $matches[2]
					$added += $matches[1]
				}
			}
			if ($added.Count -gt 0) {
				if (-not (Test-Path "$gameIni.qol-backup")) { Copy-Item $gameIni "$gameIni.qol-backup" }
				if ($name -like 'Default*') { Write-KeepTime $gameIni $lines } else { Set-Content -Path $gameIni -Value $lines -Encoding ASCII }
				Write-Host "QoL settings in $gameIni kept as you set them; new ones added: $($added -join ', ')"
			}
			else { Write-Host "QoL settings already in $gameIni (left as you set them)." }
			continue
		}
		if (-not (Test-Path "$gameIni.qol-backup")) { Copy-Item $gameIni "$gameIni.qol-backup" }
		$lines = @(Get-Content $gameIni) + @('') + @(Get-Content $settings)
		if ($name -like 'Default*') { Write-KeepTime $gameIni $lines } else { Set-Content -Path $gameIni -Value $lines -Encoding ASCII }
		Write-Host "QoL settings added to $gameIni"
	}
}
# Host game menu: an "Office (co-op)" game type next to Cleanup and Speedrun, to host your own office online with
# all the usual host settings (the mod opens your office with its save, whatever level is picked). Its name goes in
# the English localization file. An earlier version added a level entry for this instead; that one is removed.
function Remove-IniSection([string[]]$lines, [string]$section) {
	$out = New-Object System.Collections.Generic.List[string]
	$skip = $false
	foreach ($line in $lines) {
		if ($line -match '^\s*\[(.+)\]\s*$') { $skip = ($matches[1] -eq $section) }
		if (-not $skip) { $out.Add($line) }
	}
	while ($out.Count -gt 0 -and $out[$out.Count - 1].Trim() -eq '') { $out.RemoveAt($out.Count - 1) }
	return ,$out.ToArray()
}
$typeSection = 'VCGame_QoLOffice VCUIDataProvider_GameInfo'
$oldSection = 'VC_JanitorOffice_QoLHost VCUIDataProvider_MapInfo'
$entryFiles = @()
foreach ($cfg in $configDirs) {
	$p = Join-Path $cfg 'VCProviders.ini'
	# the menu lists the highest SortOrder first: Cleanup (300), Office (co-op), Speedrun (280)
	if (Test-Path $p) { $entryFiles += @{ Path = $p; Keys = [ordered]@{ GameClass = '"VisceraGame.VCGame_QoLOffice"';
		PreviewImageMarkup = '""'; GamePicAspectRatio = '1.0'; SortOrder = '290' } } }
}
$loc = Join-Path $GameDir 'UDKGame\Localization\INT\VCProviders.int'
if (Test-Path $loc) {
	$entryFiles += @{ Path = $loc; Keys = [ordered]@{ FriendlyName = '"Office (co-op)"';
		Description = '"Host your own office.\n\nPick your office and host it with the usual\nhost settings. Friends join you there, and jobs\nstarted on the office computer take everyone\nalong. (Also on the main menu: Office (co-op).)"' } }
}
foreach ($e in $entryFiles) {
	if (-not (Test-Path "$($e.Path).qol-backup")) { Copy-Item $e.Path "$($e.Path).qol-backup" }
	$before = @(Get-Content $e.Path)
	$lines = Remove-IniSection $before $oldSection
	foreach ($k in $e.Keys.Keys) { $lines = Set-IniValue $lines $typeSection $k $e.Keys[$k] }
	if (($before -join "`n") -ne ($lines -join "`n")) {
		Set-Content -Path $e.Path -Value $lines -Encoding ASCII
		Write-Host "Office (co-op) game type set in $($e.Path)"
	}
}

if ($configDirs.Count -gt 1) {
	Write-Host 'Note: this game reads its settings from My Games (installed mode); edit QoL settings in the UDKGame.ini there.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Done: VCD QoL mod 1.4.1 beta with the mod loader installed. Every player in a session needs this same version.' -ForegroundColor Green
exit 0
