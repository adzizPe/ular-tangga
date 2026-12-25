$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\env.ps1"
$previous = $env:ULAR_TANGGA_PLAY_TESTING
Push-Location $project
try {
    if ((Get-PSDrive -Name D).Free -lt 2GB) { throw 'Ruang D kurang dari 2 GB.' }
    $env:ULAR_TANGGA_PLAY_TESTING = 'true'
    $ErrorActionPreference = 'Continue'
    flutter build appbundle --release
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE) { throw 'Build AAB pengujian gagal.' }
} finally {
    $env:ULAR_TANGGA_PLAY_TESTING = $previous
    Pop-Location
}
