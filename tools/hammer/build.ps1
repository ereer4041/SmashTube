# First run build.py <source> <stage>. The stage must be a dedicated work
# directory outside the game. Both compilers write only to this scratch mod.
param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Stage,
    [string]$GamePath = "${env:ProgramFiles(x86)}\Steam\steamapps\common\GarrysMod"
)
$ErrorActionPreference = 'Stop'
$Stage = (Resolve-Path -LiteralPath $Stage).Path
$Source = (Resolve-Path -LiteralPath $Source).Path
$content = (Resolve-Path "$PSScriptRoot/../../gamemodes/smashtube/content").Path
$mod = "$Stage/stage"
$models = "$content/models/smashtube"
$textures = "$content/materials/models/smashtube"
New-Item -ItemType Directory -Force -Path $mod,$models,$textures,"$mod/materials/models/smashtube" | Out-Null
@'
"GameInfo"
{
    game "SmashTube"
    type multiplayer_only
    FileSystem
    {
        SteamAppId 4000
        SearchPaths
        {
            game+mod+mod_write+default_write_path "|gameinfo_path|."
        }
    }
}
'@ | Set-Content -LiteralPath "$mod/gameinfo.txt" -Encoding ASCII
Copy-Item -LiteralPath "$PSScriptRoot/hammer.qc" -Destination $Stage

# VTEX reads a 24-bit TGA. LockBits returns BGR scanlines in top-down order.
Add-Type -AssemblyName System.Drawing
$image = [Drawing.Bitmap]::new("$Source/wooden_hammer_01_diff_1k.jpg")
try {
    if ($image.Width -ne 1024 -or $image.Height -ne 1024) { throw 'Expected 1024 x 1024 diffuse texture' }
    $buffer = [byte[]]::new(18 + 1024 * 1024 * 3)
    $buffer[2] = 2
    $buffer[13] = $buffer[15] = 4
    $buffer[16] = 24
    $buffer[17] = 32
    $rect = [Drawing.Rectangle]::new(0,0,1024,1024)
    $raw = $image.LockBits($rect, 'ReadOnly', 'Format24bppRgb')
    try {
        if ($raw.Stride -ne 3072) { throw 'Unexpected texture stride' }
        [Runtime.InteropServices.Marshal]::Copy($raw.Scan0,$buffer,18,$buffer.Length-18)
    } finally { $image.UnlockBits($raw) }
    [IO.File]::WriteAllBytes("$Stage/hammer.tga",$buffer)
} finally { $image.Dispose() }

Push-Location -LiteralPath $Stage
try {
    & "$GamePath/bin/win64/studiomdl.exe" -game $mod "$Stage/hammer.qc"
    if ($LASTEXITCODE) { throw 'StudioMDL failed' }
    & "$GamePath/bin/win64/vtex.exe" -nopause -game $mod -outdir "$mod/materials/models/smashtube" "$Stage/hammer.tga"
    if ($LASTEXITCODE) { throw 'VTEX failed' }
    foreach ($ext in 'mdl','vvd','dx80.vtx','dx90.vtx') {
        Copy-Item -LiteralPath "$mod/models/smashtube/v_hammer.$ext" -Destination $models
    }
    Copy-Item -LiteralPath "$mod/materials/models/smashtube/hammer.vtf" -Destination $textures
} finally { Pop-Location }
