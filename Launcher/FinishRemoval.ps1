# Windows holds a running executable open until both launcher processes exit.
# No user input is evaluated. Remove only the verified, retired copy and, if
# empty, its game directory. A closed pipe before commit cancels the operation.
$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath($env:WR_RemovalRoot)
$id = [Guid]::ParseExact($env:WR_RemovalId, 'N').ToString('N')
if ([System.IO.Path]::GetFileName($root) -ne 'World Race') { exit 2 }
$file = [System.IO.Path]::Combine($root, 'WorldRaceLauncher.exe.' + $id + '.remove')
function Confirm-RetiredImage {
    if (([System.IO.File]::GetAttributes($root) -band [System.IO.FileAttributes]::ReparsePoint) -or
        ([System.IO.File]::GetAttributes($file) -band [System.IO.FileAttributes]::ReparsePoint)) { exit 2 }
    $source = [System.IO.File]::OpenRead($file)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = [BitConverter]::ToString($sha.ComputeHash($source)).Replace('-', '')
        if ($hash -ne $env:WR_RemovalHash) { exit 2 }
    } finally {
        $source.Dispose()
        $sha.Dispose()
    }
}
Confirm-RetiredImage
[Console]::WriteLine('ready')
if ([Console]::ReadLine() -ne 'commit') { exit 0 }
for ($n = 0; $n -lt 600; $n++) {
    try {
        Confirm-RetiredImage
        [System.IO.File]::Delete($file)
        break
    } catch [System.UnauthorizedAccessException], [System.IO.IOException] {
        [System.Threading.Thread]::Sleep(150)
    }
}
if ([System.IO.File]::Exists($file)) { exit 1 }
for ($n = 0; $n -lt 30; $n++) {
    try {
        if (-not [System.IO.Directory]::Exists($root)) { break }
        if ([System.IO.File]::GetAttributes($root) -band [System.IO.FileAttributes]::ReparsePoint) { break }
        if ([System.IO.Directory]::GetFileSystemEntries($root).Length -ne 0) { break }
        [System.IO.Directory]::Delete($root, $false)
        break
    } catch [System.UnauthorizedAccessException], [System.IO.IOException] {
        [System.Threading.Thread]::Sleep(100)
    }
}
