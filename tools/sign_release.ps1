# Windows publisher only. The launcher embeds the public half. No private key enters the checkout.
[CmdletBinding(DefaultParameterSetName='Sign')]
param(
    [Parameter(Mandatory, ParameterSetName='Init')][switch]$Initialize,
    [Parameter(Mandatory, ParameterSetName='Sign')][string]$InputFile,
    [Parameter(Mandatory, ParameterSetName='Sign')][string]$OutputFile,
    [Parameter(Mandatory, ParameterSetName='Verify')][string]$Verify,
    [string]$KeyDirectory = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'World Race\Publishing'),
    [string]$PublicKey
)
$ErrorActionPreference = 'Stop'
if (!$PublicKey) { $PublicKey = Join-Path (Split-Path $PSScriptRoot -Parent) 'Launcher\UpdateKey.xml' }
Add-Type -AssemblyName System.Security
$privateKey = Join-Path $KeyDirectory 'publisher.dpapi'
$entropy = [Text.Encoding]::UTF8.GetBytes('World Race Windows release signing v1')
$scope = [Security.Cryptography.DataProtectionScope]::CurrentUser
$options = [Security.Cryptography.CspParameters]::new(24)
$options.Flags = [Security.Cryptography.CspProviderFlags]::CreateEphemeralKey
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(3072, $options)
$rsa.PersistKeyInCsp = $false
try {
    if ($Initialize) {
        if ((Test-Path -LiteralPath $privateKey) -or (Test-Path -LiteralPath $PublicKey)) {throw 'Key already present. Refusing to replace it.'}
        $null = New-Item -ItemType Directory -Force -Path $KeyDirectory
        $secret = $rsa.ExportCspBlob($true)
        try {
            $locked = [Security.Cryptography.ProtectedData]::Protect($secret,$entropy,$scope)
            [IO.File]::WriteAllBytes($privateKey,$locked)
        } finally { [Array]::Clear($secret,0,$secret.Length) }
        [IO.File]::WriteAllText($PublicKey,$rsa.ToXmlString($false),[Text.Encoding]::ASCII)
        Write-Output 'Created a protected per-user publisher key and a public verification key.'
        return
    }
    $public = [IO.File]::ReadAllText($PublicKey).Trim()
    if ($Verify) {
        $rsa.FromXmlString($public)
        $lines = [IO.File]::ReadAllLines($Verify)
        if ($lines.Count -ne 2 -or !$rsa.VerifyData([Convert]::FromBase64String($lines[1]),'SHA256',[Convert]::FromBase64String($lines[0]))) {
            throw 'Invalid release manifest signature'
        }
        Write-Output 'Release signature verified.'
        return
    }
    if (Test-Path -LiteralPath $OutputFile) {throw 'Use a new release folder.'}
    $secret = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($privateKey),$entropy,$scope)
    try { $rsa.ImportCspBlob($secret) } finally { [Array]::Clear($secret,0,$secret.Length) }
    if ($rsa.ToXmlString($false) -cne $public) {throw 'Wrong signing key for this launcher.'}
    $payload = [IO.File]::ReadAllBytes($InputFile)
    $signature = $rsa.SignData($payload,'SHA256')
    $lines = @([Convert]::ToBase64String($signature),[Convert]::ToBase64String($payload))
    [IO.File]::WriteAllLines($OutputFile,$lines,[Text.Encoding]::ASCII)
    Write-Output 'Signed World Race release.'
} finally { $rsa.Dispose() }
