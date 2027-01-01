# Viscera Cleanup Detail - QoL mod: optional modern Steam networking (EXPERIMENTAL).
# Puts QoLSteamNet in front of the game's Steam library: Binaries\Win64\steam_api64.dll is renamed to
# steam_api64_o.dll and ModernNetworking\steam_api64.dll takes its place. Everything is passed to the original,
# except the game's connections, which then go through Steam's modern networking (Valve's relay network) instead of
# the 2013 peer-to-peer system. Every player in a session needs it. Run with -Off (disable-modern-networking.bat) to
# put the original back; uninstall.bat does too. A QoLSteamNet.off file in Binaries\Win64 switches it off without
# removing it. It writes Binaries\Win64\QoLSteamNet.log.
param([string]$GameDir = '', [switch]$Off)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Test-GameDir([string]$d) {
	return $d -and (Test-Path "$d\UDKGame\Script\VisceraGame.u")		# not Join-Path: that stops on a drive that isn't there
}

function Find-GameDir {
	$d = $here
	while ($d) {
		if (Test-GameDir $d) { return $d }
		$p = Split-Path -Parent $d
		if ($p -eq $d) { break }
		$d = $p
	}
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

$StockHash = '8AB1B0786E8CC05417027177D6F8436EECD937CBC194F5E5A60B2E24CCC517DA'   # the game's steam_api64.dll
$ShimHash  = 'B3A46D7C820CFFF40A9921B32DB3E64C444C8948F2F8C6B9D240CE7AB6C2F80D'   # ModernNetworking\steam_api64.dll (1.4.1)
$OldShimHashes = @('9BAC22078555664D9C74F86DF60CB31EB07363DF39DFE9DC419BF071F03C3BD4', 'F6BC5C5E4C9568A2D7327AC868926F7C9D7FE4543BA82F09C9CA327BB4A35C7C', '7F23034AF4B1BC5EE44C8A1FCE6EDFBCB4275144EF2F3CF4E583B4EDEF3F56B2', '34A74A454E32FB78F1F272BD0F6AEDE72777435C4ABB5A473C88EECB1E0D5498', '3588626919DFE36CFFFF61F2D035D3EC20DD573CE1057DF199C709ECDED8D7AB')   # earlier versions it updates: 1.0, 1.1, 1.1.1 (also in 1.2.0), 1.2.1 (1.2.1-1.2.3), 1.3.0 (1.3.0-1.4.0)

# A folder given on the command line must be the game folder: never fall back to searching for another install.
if ($GameDir -and -not (Test-GameDir $GameDir)) {
	Write-Host "Not a Viscera Cleanup Detail folder (no UDKGame\Script\VisceraGame.u): $GameDir" -ForegroundColor Red
	Write-Host 'Nothing was changed.' -ForegroundColor Red
	exit 1
}
if (-not (Test-GameDir $GameDir)) { $GameDir = Find-GameDir }
if (-not $GameDir) {
	Write-Host 'Could not find Viscera Cleanup Detail. Run: enable-modern-networking.bat "C:\path\to\steamapps\common\Viscera"' -ForegroundColor Red
	exit 1
}
if (Get-Process -Name UDK -ErrorAction SilentlyContinue) {
	Write-Host 'The game is running. Close it and run this again.' -ForegroundColor Red
	exit 1
}
$bin  = Join-Path $GameDir 'Binaries\Win64'
$api  = Join-Path $bin 'steam_api64.dll'
$orig = Join-Path $bin 'steam_api64_o.dll'
function Hash([string]$p) { if (Test-Path $p) { return (Get-FileHash $p -Algorithm SHA256).Hash } return '' }
$apiHash = Hash $api; $origHash = Hash $orig

if ($Off) {
	if ($apiHash -eq $StockHash) {
		Write-Host 'Modern networking is not installed (the game has its original Steam library).'
		exit 0
	}
	if ($origHash -eq $StockHash) {
		Copy-Item $orig $api -Force
		if ((Hash $api) -ne $StockHash) { Write-Host 'Could not put the original Steam library back.' -ForegroundColor Red; exit 1 }
		Remove-Item $orig
		Remove-Item (Join-Path $bin 'QoLSteamNet.mode'), (Join-Path $bin 'QoLSteamNet.off') -ErrorAction SilentlyContinue
		Write-Host 'Modern networking removed: the game has its original Steam library again.' -ForegroundColor Green
		exit 0
	}
	Write-Host 'The original Steam library (steam_api64_o.dll) is missing. Steam > Properties > Installed Files > Verify integrity restores it.' -ForegroundColor Yellow
	exit 1
}

$shim = Join-Path $here 'ModernNetworking\steam_api64.dll'
if ((Hash $shim) -ne $ShimHash) {
	Write-Host "ModernNetworking\steam_api64.dll is missing or damaged. Nothing was changed." -ForegroundColor Red
	exit 1
}
if ($apiHash -eq $ShimHash) {
	if ($origHash -eq $StockHash) { Write-Host 'Modern networking is already installed.'; exit 0 }
	Write-Host 'The original Steam library (steam_api64_o.dll) is missing. Steam > Properties > Installed Files > Verify integrity restores it.' -ForegroundColor Red
	exit 1
}
if (($OldShimHashes -contains $apiHash) -and ($origHash -eq $StockHash)) {
	Copy-Item $shim $api -Force
	if ((Hash $api) -ne $ShimHash) { Write-Host 'Updating did not work. Run disable-modern-networking.bat, then this again.' -ForegroundColor Red; exit 1 }
	Write-Host 'Modern networking updated to this version.' -ForegroundColor Green
	exit 0
}
if ($apiHash -ne $StockHash) {
	Write-Host 'steam_api64.dll is not the version this was made for (the game may have been updated). Nothing was changed.' -ForegroundColor Red
	exit 1
}
Copy-Item $api $orig -Force
if ((Hash $orig) -ne $StockHash) { Write-Host 'Could not save the original Steam library. Nothing was changed.' -ForegroundColor Red; exit 1 }
Copy-Item $shim $api -Force
if ((Hash $api) -ne $ShimHash) {
	Copy-Item $orig $api -Force
	Write-Host 'Installing did not work, so the original was put back.' -ForegroundColor Red
	exit 1
}
Write-Host 'Modern networking installed (the original is kept as steam_api64_o.dll).' -ForegroundColor Green
Write-Host 'Every player in a session needs it. disable-modern-networking.bat removes it.'
Write-Host "Check $bin\QoLSteamNet.log after starting the game: it should say 'SteamNetworkingMessages002 acquired'."
exit 0
