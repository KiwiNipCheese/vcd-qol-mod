# Compiles a mod for the mod loader with the compiler that comes with the game, and puts the finished mod together.
#
#   powershell -ExecutionPolicy Bypass -File make-mod.ps1 -Mod C:\path\to\MyMod [-GameDir "D:\...\common\Viscera"]
#
# MyMod\mod.txt             see docs\mod-txt.md
# MyMod\Src\Classes\*.uc    the code; the package gets the folder's name (MyMod.u)
# MyMod\Sounds\*.ogg        optional: your sounds, packed as MyModSounds.upk (see pack-sounds.ps1)
# MyMod\Content\*           optional: your own .upk packages
#
# The finished mod is MyMod\Built\MyMod: copy that folder into Viscera\Mods to play it.
# The game must be closed, with the QoL mod and its mod loader installed. While compiling, the script adds a source folder and
# a few lines to UDKEngine.ini, and takes both out again.
param([Parameter(Mandatory = $true)][string]$Mod, [string]$GameDir = '')
$ErrorActionPreference = 'Stop'

function Find-Game {
	$steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
	if (-not $steam) { return }
	$libs = @($steam)
	$vdf = "$steam\steamapps\libraryfolders.vdf"
	if (Test-Path $vdf) { foreach ($m in [regex]::Matches((Get-Content $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' } }
	foreach ($l in $libs) { if (Test-Path "$l\steamapps\common\Viscera\UDKGame\Script\VisceraGame.u") { return "$l\steamapps\common\Viscera" } }
}

$Mod = (Resolve-Path $Mod).Path.TrimEnd('\')
$name = Split-Path -Leaf $Mod
if ($name -notmatch '^[A-Za-z][A-Za-z0-9_]*$') { throw "The mod folder's name becomes the package's name: use letters, digits and _ only, not '$name'." }
if (-not (Test-Path "$Mod\mod.txt")) { throw "No mod.txt in $Mod" }
if (-not (Get-ChildItem "$Mod\Src\Classes\*.uc" -ErrorAction SilentlyContinue)) { throw "No .uc files in $Mod\Src\Classes" }

if (-not $GameDir) { $GameDir = Find-Game }
if (-not $GameDir) { throw 'Could not find the game: give its folder with -GameDir.' }
$GameDir = $GameDir.TrimEnd('\')
$script = "$GameDir\UDKGame\Script"
$ini = "$GameDir\UDKGame\Config\UDKEngine.ini"
$dev = "$GameDir\Development"
if (-not (Test-Path "$script\VisceraGame.u")) { throw "Not a Viscera Cleanup Detail folder: $GameDir" }
if (-not (Test-Path $ini)) { throw 'Start the game once first: it has no UDKEngine.ini yet.' }
if (-not (Test-Path "$GameDir\Binaries\Win64\UserCode\QoLRouter.dll")) { throw 'Install the QoL mod with the mod loader first.' }
if (Get-Process UDK -ErrorAction SilentlyContinue) { throw 'Close the game first.' }
if (Test-Path $dev) { throw "$dev already exists. If it's yours, move it away first: this script makes and removes a folder with that name." }
if (Test-Path "$script\$name.u") { throw "$name is already the name of one of the game's packages (or left over from another compile): $script\$name.u" }

function Get-ScriptHashes { Get-ChildItem "$script\*.u" | ForEach-Object { $_.Name + (Get-FileHash $_.FullName).Hash } | Sort-Object }
$before = Get-ScriptHashes
$keep = [IO.File]::ReadAllBytes($ini)
$log = "$Mod\Built\make.log"
$built = $false
New-Item -ItemType Directory "$Mod\Built\$name" -Force | Out-Null
try {
	New-Item -ItemType Directory "$dev\Src\$name" | Out-Null
	Copy-Item "$Mod\Src\Classes" "$dev\Src\$name\Classes" -Recurse
	$lines = [Text.Encoding]::Default.GetString($keep) -split "`r?`n"
	$game = 'OnlineSubsystemSteamworks', 'VisceraGame', 'VisceraGameContent', 'VisceraUI', 'VisceraSanta', 'VCDSWGame'
	$listed = @($lines | Where-Object { $_ -match '^EditPackages=' } | ForEach-Object { $_.Substring(13).Trim() })
	$add = @($game | Where-Object { $listed -notcontains $_ }) + $name
	$out = foreach ($l in $lines) {
		if ($l.StartsWith('ModEditPackages=')) { continue }
		$l
		if ($l.Trim() -eq '[UnrealEd.EditorEngine]') { foreach ($p in $add) { "ModEditPackages=$p" } }
	}
	[IO.File]::WriteAllText($ini, ($out -join "`r`n"), [Text.Encoding]::Default)
	Push-Location "$GameDir\Binaries\Win64"
	$ErrorActionPreference = 'Continue'
	& "$GameDir\Binaries\Win64\UDK.com" make -unattended -nopause -nohomedir -nodelete 2>&1 | Out-File $log -Encoding utf8
	$ErrorActionPreference = 'Stop'
	Pop-Location
	if (Test-Path "$script\$name.u") { Move-Item "$script\$name.u" "$Mod\Built\$name\$name.u" -Force; $built = $true }
}
finally {
	[IO.File]::WriteAllBytes($ini, $keep)
	if (Test-Path $dev) { Remove-Item $dev -Recurse -Force }
}
Select-String $log -Pattern '\) : (Error|Warning)|^(Success|Failure)' | ForEach-Object { $_.Line -replace '^.*\\Development\\Src\\', '' } | Select-Object -Unique
if (Compare-Object $before (Get-ScriptHashes)) { throw "The compiler changed the game's own packages, which it shouldn't. Run the QoL mod's install.bat again." }
if (-not $built -and (Select-String $log -Pattern 'No scripts need recompiling' -Quiet)) {
	# The engine rebuilds UDKEngine.ini when its Default files look changed (a game update, daylight saving), without our lines.
	throw 'The game skipped the mod, because it wanted to renew its settings file first. Start the game once, quit, and try again.'
}
if (-not $built) { throw "Not compiled. The whole story is in $log" }
Copy-Item "$Mod\mod.txt" "$Mod\Built\$name" -Force
if (Get-ChildItem "$Mod\Sounds\*.ogg" -ErrorAction SilentlyContinue) { & "$PSScriptRoot\pack-sounds.ps1" -Sounds "$Mod\Sounds" -Out "$Mod\Built\$name\${name}Sounds.upk" }
if (Test-Path "$Mod\Content") { Copy-Item "$Mod\Content\*" "$Mod\Built\$name" -Recurse -Force }
"Done. Copy this folder into $GameDir\Mods :"
"$Mod\Built\$name"
