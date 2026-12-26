$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\env.ps1"
$previous = $env:ULAR_TANGGA_PLAY_TESTING
Push-Location $project
try {
    $env:ULAR_TANGGA_PLAY_TESTING = 'false'
    & "$PSScriptRoot\check.ps1"
    if (!(Test-Path -LiteralPath '.work\bundletool.jar')) { throw 'Siapkan bundletool di .work\bundletool.jar.' }
    # Gradle menjalankan verifyRelease sebelum preReleaseBuild.
    $ErrorActionPreference = 'Continue'
    flutter build appbundle --release
    $ErrorActionPreference = 'Stop'
    if ($LASTEXITCODE) { throw 'Build AAB produksi gagal.' }
    $verifyArgs = @('--production')
    if (Select-String -LiteralPath 'android/release.properties' -Pattern '^gameMode=online$' -Quiet) {
        $verifyArgs += '--online'
    }
    python -X utf8 tool/verify_testing.py @verifyArgs
    if ($LASTEXITCODE) { throw 'Verifikasi AAB produksi gagal.' }
} finally {
    $env:ULAR_TANGGA_PLAY_TESTING = $previous
    Pop-Location
}
