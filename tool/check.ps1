param([switch]$Release)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$expected = Get-Content -LiteralPath "$PSScriptRoot\assets.json" -Encoding UTF8 -Raw | ConvertFrom-Json
foreach ($entry in $expected.PSObject.Properties) {
    $file = Get-Item -LiteralPath (Join-Path $root $entry.Name)
    if ($file.LinkType -or (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -ne $entry.Value) {
        throw "Periksa aset $($entry.Name)"
    }
}
$actual = Get-ChildItem -LiteralPath "$root\assets" -Recurse -File
if ($actual.Count -ne @($expected.PSObject.Properties).Count) { throw 'Daftar aset tidak sesuai.' }
Write-Output "$($actual.Count) berkas sesuai SHA-256."
$gradle = Get-Content -LiteralPath "$root\android\app\build.gradle.kts" -Raw
$yaml = Get-Content -LiteralPath "$root\pubspec.yaml" -Raw
$activity = Get-Content -LiteralPath "$root\android\app\src\main\kotlin\com\games\ulartangga\MainActivity.kt" -Raw
if (!$gradle.Contains('applicationId = "com.games.ulartangga"') -or !$gradle.Contains('namespace = "com.games.ulartangga"') -or !$activity.StartsWith('package com.games.ulartangga') -or !$yaml.Contains('version: 9.0.1+10')) {throw 'Identitas paket berubah.'}
Write-Output 'Ular Tangga com.games.ulartangga 9.0.1+10'
Get-PSDrive C,D
if ($Release) {
    if (!(Test-Path "$root\android\release.properties") -or !(Test-Path "$root\android\key.properties")) {
        throw 'Belum ada konfigurasi produksi lengkap. Lihat docs/release.md.'
    }
    Push-Location "$root\android"
    try {
        & .\gradlew.bat :app:verifyRelease --no-daemon
        if ($LASTEXITCODE -ne 0) { throw 'Prasyarat produksi gagal.' }
    } finally {Pop-Location}
}
