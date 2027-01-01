# Viscera Cleanup Detail - QoL mod: optional Steam relay patch (EXPERIMENTAL).
# The game's 64-bit executable tells Steam never to relay connections (AllowP2PPacketRelay(false), once for hosting
# and once for joining). Without the relay, two players whose routers can't link directly never connect, and others
# wait through a 15-second timeout first. This changes those two calls to AllowP2PPacketRelay(true): 2 bytes each.
# Only the stock Steam executable (May 2025 build) is patched; the original is kept as UDK.exe.qol-backup.
# Run with -Off (disable-steam-relay.bat) to put the original back. uninstall.bat also restores it.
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

$StockHash   = 'DC7F7402416FB59E61821B28CBF5ED49ED21DB76BDFF3AB014824B861D065D0A'
$PatchedHash = '20EC803312CC3AD45EF230960C18C93B8A4F887E0ED8FD5EA3308EEDC8BC09B7'
# file offset -> stock bytes (xor edx,edx = false) / patched bytes (mov dl,1 = true)
$Sites = @(0x1667345, 0x166BD51)

# A folder given on the command line must be the game folder: never fall back to searching for another install.
if ($GameDir -and -not (Test-GameDir $GameDir)) {
	Write-Host "Not a Viscera Cleanup Detail folder (no UDKGame\Script\VisceraGame.u): $GameDir" -ForegroundColor Red
	Write-Host 'Nothing was changed.' -ForegroundColor Red
	exit 1
}
if (-not (Test-GameDir $GameDir)) { $GameDir = Find-GameDir }
if (-not $GameDir) {
	Write-Host 'Could not find Viscera Cleanup Detail. Run: enable-steam-relay.bat "C:\path\to\steamapps\common\Viscera"' -ForegroundColor Red
	exit 1
}
if (Get-Process -Name UDK -ErrorAction SilentlyContinue) {
	Write-Host 'The game is running. Close it and run this again.' -ForegroundColor Red
	exit 1
}
$exe = Join-Path $GameDir 'Binaries\Win64\UDK.exe'
$bak = "$exe.qol-backup"
if (-not (Test-Path $exe)) {
	Write-Host "Not found: $exe" -ForegroundColor Red
	exit 1
}
$hash = (Get-FileHash $exe -Algorithm SHA256).Hash

if ($Off) {
	if ($hash -eq $StockHash) {
		Write-Host 'Steam relay patch is not installed (the executable is the original).'
		if (Test-Path $bak) { Remove-Item $bak }
		exit 0
	}
	if ((Test-Path $bak) -and ((Get-FileHash $bak -Algorithm SHA256).Hash -eq $StockHash)) {
		Copy-Item $bak $exe -Force
		Remove-Item $bak
		Write-Host 'Steam relay patch removed: the original executable is back.' -ForegroundColor Green
		exit 0
	}
	Write-Host 'No original executable backup found. Steam > Properties > Installed Files > Verify integrity restores it.' -ForegroundColor Yellow
	exit 1
}

if ($hash -eq $PatchedHash) {
	Write-Host 'Steam relay patch is already installed.'
	exit 0
}
if ($hash -ne $StockHash) {
	Write-Host 'UDK.exe is not the version this patch was made for (the game may have been updated). Nothing was changed.' -ForegroundColor Red
	exit 1
}

$bytes = [IO.File]::ReadAllBytes($exe)
foreach ($o in $Sites) {
	if ($bytes[$o] -ne 0x33 -or $bytes[$o + 1] -ne 0xD2) {
		Write-Host ('Unexpected bytes at 0x{0:X}. Nothing was changed.' -f $o) -ForegroundColor Red
		exit 1
	}
}
if (-not (Test-Path $bak)) { Copy-Item $exe $bak }
foreach ($o in $Sites) { $bytes[$o] = 0xB2; $bytes[$o + 1] = 0x01 }
[IO.File]::WriteAllBytes($exe, $bytes)
if ((Get-FileHash $exe -Algorithm SHA256).Hash -ne $PatchedHash) {
	Copy-Item $bak $exe -Force
	Write-Host 'The patched file did not come out as expected, so the original was put back.' -ForegroundColor Red
	exit 1
}
Write-Host 'Steam relay patch installed (original saved as UDK.exe.qol-backup).' -ForegroundColor Green
Write-Host 'Both players need it for the relay to work. disable-steam-relay.bat removes it.'
exit 0
