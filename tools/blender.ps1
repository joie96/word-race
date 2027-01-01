param(
    [ValidateSet('Open', 'Export', 'Check')][string]$Action = 'Open',
    [string]$Source
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$art = Join-Path $root 'Art'
$blender = $env:BLENDER_EXE
if (!$blender) { $blender = "$env:LOCALAPPDATA\Programs\blender-4.5.10-windows-x64\blender.exe" }
if (!(Test-Path -LiteralPath $blender -PathType Leaf)) {
    $blender = (Get-Command blender.exe -ErrorAction Stop).Source
}

function Export-Model([string]$inputFile, [string]$outputFile) {
    $options = @('--background', '--factory-startup', '--disable-autoexec')
    if ($inputFile) { $options += $inputFile }
    $applyModifiers = if ($inputFile -like "$art\Vehicles\*") { 'True' } else { 'False' }
    $export = "import bpy,sys; result=bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB', export_apply=$applyModifiers, export_yup=True, use_visible=True, export_cameras=False, export_lights=False); assert 'FINISHED' in result"
    & $blender @options --python-exit-code 1 --python-expr $export -- $outputFile
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $outputFile)) { throw 'GLB export failed' }
}

if ($Action -eq 'Check') {
    $godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Links\godot_console.exe"
    if (!(Test-Path $godot)) { $godot = (Get-Command godot_console.exe).Source }
    $temp = Join-Path $env:TEMP "world-race-$([guid]::NewGuid())"
    $null = New-Item -ItemType Directory -Path $temp
    try {
        Copy-Item -LiteralPath "$PSScriptRoot\probe\project.godot" -Destination $temp
        Export-Model '' "$temp\probe.glb"
        & $godot --headless --path $temp --import
        if ($LASTEXITCODE -ne 0 -or !(Get-ChildItem "$temp\.godot\imported\probe.glb-*.scn" | Where-Object Length)) {
            throw 'Godot scene import failed'
        }
        Write-Output 'Blender -> GLB -> Godot: OK'
    } finally { Remove-Item -LiteralPath $temp -Recurse -Force }
    return
}

if ($Action -eq 'Open') {
    foreach ($folder in 'Vehicles', 'Tracks', 'Environment') {
        $null = New-Item -ItemType Directory -Force -Path (Join-Path $art $folder)
    }
}
$inputFile = $null
if ($Source) {
    $inputFile = (Get-Item -LiteralPath (Join-Path $art $Source)).FullName
    if (!$inputFile.StartsWith("$art\", [StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetExtension($inputFile) -ne '.blend') {
        throw 'Expected a .blend file inside Art'
    }
}
if ($Action -eq 'Open') {
    if ($inputFile) { Start-Process $blender -ArgumentList "--disable-autoexec `"$inputFile`"" -WorkingDirectory $art }
    else { Start-Process $blender -WorkingDirectory $art }
    return
}
if (!$inputFile) { throw 'Export requires -Source relative to Art' }
$relative = $inputFile.Substring($art.Length + 1)
$outputFile = Join-Path "$root\Game\assets" ([IO.Path]::ChangeExtension($relative, 'glb'))
$null = New-Item -ItemType Directory -Force -Path (Split-Path $outputFile -Parent)
Export-Model $inputFile $outputFile
Write-Output $outputFile