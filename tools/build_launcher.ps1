[CmdletBinding()]
param([string]$Target, [switch]$Tests, [string]$TestPublicKey)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$launcher = Join-Path $root 'Launcher'
if (!$Target) { $Target = Join-Path $root 'Build\WorldRace' }
$null = New-Item -ItemType Directory -Force -Path $Target
$Target = (Resolve-Path -LiteralPath $Target).ProviderPath
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $csc -PathType Leaf)) { throw 'Install Windows x64 with .NET Framework 4.8.' }
$key = Join-Path $launcher 'UpdateKey.xml'
$exe = Join-Path $Target 'WorldRaceLauncher.exe'
$flags = @('/target:winexe')
if ($Tests) {
    $flags = @('/target:exe','/define:TEST')
    $exe = Join-Path $Target 'LauncherTests.exe'
    if ($TestPublicKey) { $key = (Resolve-Path -LiteralPath $TestPublicKey).ProviderPath }
} elseif ($TestPublicKey) {throw 'The game launcher always uses the public project key.'}
$sources = @('Program.cs','Release.cs','Install.cs','Transport.cs','Window.cs','LauncherUpdate.cs','Machine.cs',
             'WindowsInstall.cs','Removal.cs','RemoveDialog.cs','WindowsFrame.cs')
if ($Tests) { $sources += 'Tests.cs' }
$files = foreach ($source in $sources) {Join-Path $launcher $source}
$flags += @('/nologo','/optimize+','/platform:x64','/codepage:65001','/nowarn:0649','/warnaserror+',
            '/reference:System.Runtime.Serialization.dll','/reference:System.Windows.Forms.dll',
            '/reference:System.Drawing.dll','/reference:System.IO.Compression.dll',
            "/win32manifest:$launcher\WorldRaceLauncher.manifest","/out:$exe","/win32icon:$launcher\WorldRace.ico","/resource:$key,UpdateKey.xml")
foreach ($name in @('Repository.txt','Notes.json','AbyssRun.png','GitHub.png','FinishRemoval.ps1')) {
    $flags += "/resource:$launcher\$name,$name"
}
& $csc @flags @files
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $exe -PathType Leaf)) {throw 'Launcher build failed.'}
Write-Output "Launcher ready in $exe"
