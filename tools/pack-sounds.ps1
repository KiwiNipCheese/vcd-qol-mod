# Packs sounds into a package the game can load. make-mod.ps1 does this for a mod's Sounds folder; by hand:
#
#   powershell -ExecutionPolicy Bypass -File pack-sounds.ps1 -Sounds C:\MyMod\Sounds -Out C:\MyMod\Content\MyModSounds.upk
#
# Every .ogg file (Ogg Vorbis: Audacity, File > Export) becomes a SoundCue with the file's name plus "Cue":
#   Zap.ogg        ->  MyModSounds.ZapCue
#   FireLoop.ogg   ->  MyModSounds.FireLoopCue    a name ending in Loop repeats until the game stops it
# The package name is the name of the .upk file and must be different from every other package.
# The volume and distances are those of the game's own welder.
param(
	[Parameter(Mandatory = $true)][string]$Sounds,
	[Parameter(Mandatory = $true)][string]$Out,
	[single]$Volume = 0.6,
	[single]$FullVolumeRadius = 512,		# 50 units are about a metre
	[single]$SilentRadius = 1200
)
$ErrorActionPreference = 'Stop'
$latin = [Text.Encoding]::GetEncoding(28591)

# Channels, sample rate and length of an Ogg Vorbis file.
function Read-Ogg([string]$path) {
	$d = [IO.File]::ReadAllBytes($path)
	$t = $latin.GetString($d)
	$h = $t.IndexOf([string][char]1 + 'vorbis', [StringComparison]::Ordinal)
	if (-not $t.StartsWith('OggS', [StringComparison]::Ordinal) -or $h -lt 0 -or $h -gt 200) { throw "$path isn't an Ogg Vorbis file. In Audacity: File > Export, format Ogg Vorbis." }
	$last = $t.LastIndexOf('OggS', [StringComparison]::Ordinal)
	$channels = [int]$d[$h + 11]
	$rate = [BitConverter]::ToInt32($d, $h + 12)
	$frames = [BitConverter]::ToInt64($d, $last + 6)
	if ($channels -lt 1 -or $channels -gt 2) { throw "$path has $channels channels: use mono or stereo." }
	if ($frames -le 0) { throw "$path is empty or damaged." }
	return @{ Data = $d; Channels = $channels; Rate = $rate; Bytes = [int]($frames * $channels * 2); Duration = [single]($frames / $rate) }
}

$files = @(Get-ChildItem -LiteralPath $Sounds -File | Where-Object { $_.Extension -eq '.ogg' } | Sort-Object Name)
if ($files.Count -eq 0) { throw "No .ogg files in $Sounds" }
foreach ($f in $files) { if ($f.BaseName -notmatch '^[A-Za-z][A-Za-z0-9_]*$') { throw "$($f.Name): use letters, digits and _ only in the name." } }

# --- names, and the pieces a package is made of
$names = New-Object 'System.Collections.Generic.List[string]'
function Get-Name([string]$s) { $i = $names.IndexOf($s); if ($i -lt 0) { $names.Add($s); $i = $names.Count - 1 }; return $i }
function Join-Bytes { $m = New-Object IO.MemoryStream; foreach ($a in $args) { $b = [byte[]]$a; $m.Write($b, 0, $b.Length) }; return , $m.ToArray() }
function Get-Ints { $m = New-Object IO.MemoryStream; foreach ($a in $args) { $b = [BitConverter]::GetBytes([int]$a); $m.Write($b, 0, 4) }; return , $m.ToArray() }
function Get-Prop([string]$name, [string]$type, [byte[]]$value) { return , (Join-Bytes (Get-Ints (Get-Name $name) 0 (Get-Name $type) 0 $value.Length 0) $value) }
function Get-FloatProp([string]$name, [single]$v) { return , (Get-Prop $name 'FloatProperty' ([BitConverter]::GetBytes($v))) }
function Get-IntProp([string]$name, [int]$v) { return , (Get-Prop $name 'IntProperty' ([BitConverter]::GetBytes($v))) }
function Get-End { return , (Get-Ints (Get-Name 'None') 0) }
$null = Get-Name 'None'

$imports = @(
	@('Core', 'Package', 0, 'Core'), @('Core', 'Package', 0, 'Engine'),
	@('Core', 'Class', -2, 'SoundCue'), @('Core', 'Class', -2, 'SoundNodeAttenuation'),
	@('Core', 'Class', -2, 'SoundNodeWave'), @('Core', 'Class', -2, 'SoundNodeLooping'))
$cCue = -3; $cAtt = -4; $cWave = -5; $cLoop = -6
$asset = [uint64]0xf000400000000; $sub = [uint64]0x7000000000000

# --- the objects: for each sound its cue, the cue's nodes and the sound itself
$objects = New-Object 'System.Collections.Generic.List[object]'
foreach ($f in $files) {
	$s = Read-Ogg $f.FullName
	$loop = $f.BaseName -match 'loop$'
	$cue = $objects.Count + 1; $att = $cue + 1; $wave = $att + 1
	if ($loop) { $loopNode = $att + 1; $wave = $att + 2 }
	$first = if ($loop) { $loopNode } else { $wave }
	$length = if ($loop) { [single]10000 } else { $s.Duration }
	$nodes = if ($loop) { Get-Ints 3 $att 250 0 $loopNode 450 0 $wave 650 0 } else { Get-Ints 2 $att 250 0 $wave 450 0 }
	$objects.Add(@{ Class = $cCue; Outer = 0; Name = "$($f.BaseName)Cue"; Flags = $asset; Body = (Join-Bytes (Get-Ints -1) `
		(Get-Prop 'SoundClass' 'NameProperty' (Get-Ints (Get-Name 'WeaponBulletEffects') 0)) (Get-Prop 'FirstNode' 'ObjectProperty' (Get-Ints $att)) `
		(Get-FloatProp 'VolumeMultiplier' $Volume) (Get-FloatProp 'Duration' $length) (Get-End) $nodes) })
	$objects.Add(@{ Class = $cAtt; Outer = $cue; Name = 'SoundNodeAttenuation_0'; Flags = $sub; Body = (Join-Bytes (Get-Ints -1) `
		(Get-FloatProp 'RadiusMin' $FullVolumeRadius) (Get-FloatProp 'RadiusMax' $SilentRadius) (Get-Prop 'ChildNodes' 'ArrayProperty' (Get-Ints 1 $first)) (Get-End)) })
	if ($loop) { $objects.Add(@{ Class = $cLoop; Outer = $cue; Name = 'SoundNodeLooping_0'; Flags = $sub; Body = (Join-Bytes (Get-Ints -1) `
		(Get-Prop 'ChildNodes' 'ArrayProperty' (Get-Ints 1 $wave)) (Get-End)) }) }
	$objects.Add(@{ Class = $cWave; Outer = 0; Name = $f.BaseName; Flags = $asset; Ogg = $s.Data; Body = (Join-Bytes (Get-Ints -1) `
		(Get-FloatProp 'Duration' $s.Duration) (Get-IntProp 'NumChannels' $s.Channels) (Get-IntProp 'SampleRate' $s.Rate) `
		(Get-IntProp 'RawPCMDataSize' $s.Bytes) (Get-End)) })
	'{0}: {1:0.00} s, {2} Hz, {3}{4}' -f "$($f.BaseName)Cue", $s.Duration, $s.Rate, $(if ($s.Channels -eq 1) { 'mono' } else { 'stereo' }), $(if ($loop) { ', repeats' })
}
foreach ($i in $imports) { $null = Get-Name $i[0]; $null = Get-Name $i[1]; $null = Get-Name $i[3] }
foreach ($o in $objects) { $null = Get-Name $o.Name }

# --- the tables in front of the objects
$nameTable = New-Object IO.MemoryStream
foreach ($n in $names) { $b = Join-Bytes (Get-Ints ($n.Length + 1)) $latin.GetBytes($n) ([byte[]]@(0)) ([BitConverter]::GetBytes([uint64]0x7001000000000)); $nameTable.Write($b, 0, $b.Length) }
$importTable = New-Object IO.MemoryStream
foreach ($i in $imports) { $b = Get-Ints (Get-Name $i[0]) 0 (Get-Name $i[1]) 0 $i[2] (Get-Name $i[3]) 0; $importTable.Write($b, 0, $b.Length) }
$nameAt = 129
$importAt = $nameAt + [int]$nameTable.Length
$exportAt = $importAt + [int]$importTable.Length
$dependsAt = $exportAt + 68 * $objects.Count
$bodyAt = $dependsAt + 4 * $objects.Count

$exportTable = New-Object IO.MemoryStream
$bodies = New-Object IO.MemoryStream
foreach ($o in $objects) {
	$at = $bodyAt + [int]$bodies.Length
	$bodies.Write($o.Body, 0, $o.Body.Length)
	if ($o.Ogg) {
		# seven blocks: the uncompressed sound (none), PC, and five other platforms (none). Each says where its data is in the file.
		foreach ($k in 0..6) {
			[byte[]]$data = New-Object byte[] 0
			if ($k -eq 1) { $data = $o.Ogg }
			$b = Get-Ints 0 $data.Length $data.Length ($bodyAt + [int]$bodies.Length + 16)
			$bodies.Write($b, 0, 16)
			$bodies.Write($data, 0, $data.Length)
		}
	}
	$size = $bodyAt + [int]$bodies.Length - $at
	$b = Join-Bytes (Get-Ints $o.Class 0 $o.Outer (Get-Name $o.Name) 0 0) ([BitConverter]::GetBytes([uint64]$o.Flags)) (Get-Ints $size $at 0 0 0 0 0 0 0)
	$exportTable.Write($b, 0, $b.Length)
}

$n = $names.Count; $e = $objects.Count
$head = Join-Bytes ([BitConverter]::GetBytes([uint32]2653586369)) (Get-Ints 867 $bodyAt 5) $latin.GetBytes("None`0") (Get-Ints 1) `
	(Get-Ints $n $nameAt $e $exportAt $imports.Count $importAt $dependsAt $bodyAt 0 0 0) ([guid]::NewGuid().ToByteArray()) (Get-Ints 1 $e $n $e 10907 0 0 0 0 0 0)
if ($head.Length -ne $nameAt) { throw "header is $($head.Length) bytes" }
$folder = Split-Path -Parent ([IO.Path]::GetFullPath($Out))
if (-not (Test-Path $folder)) { New-Item -ItemType Directory $folder | Out-Null }
[IO.File]::WriteAllBytes([IO.Path]::GetFullPath($Out), (Join-Bytes $head $nameTable.ToArray() $importTable.ToArray() $exportTable.ToArray() (New-Object byte[] (4 * $e)) $bodies.ToArray()))
"$([IO.Path]::GetFileName($Out)): $($files.Count) sound(s)"
