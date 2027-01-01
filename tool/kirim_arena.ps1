param(
    [string]$Pengguna,
    [ValidateRange(1,65535)][int]$Port = 22,
    [switch]$PeriksaSaja
)
$ErrorActionPreference = 'Stop'
$alamat = '129.226.88.24'
$nama = 'Arena-Rimba-9.0.3.zip'
$folder = Join-Path (Split-Path -Parent $PSScriptRoot) 'build\releases'
$arsip = Join-Path $folder $nama
$scp = (Get-Command -Name scp.exe -CommandType Application -ErrorAction Stop).Source
$hash = (Get-FileHash -LiteralPath $arsip -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Output "Paket lokal $arsip"
Write-Output "SHA-256 $hash"
if ($PeriksaSaja) {
    Write-Output 'Pemeriksaan lokal selesai. Tidak ada koneksi ke VPS.'
    return
}
if (!$Pengguna) {
    $Pengguna = (Read-Host 'Nama pengguna SSH VPS').Trim()
}
if ($Pengguna -notmatch '^[a-zA-Z_][a-zA-Z0-9_.-]{0,63}$') {
    throw 'Masukkan hanya nama pengguna SSH.'
}
if (!$PSBoundParameters.ContainsKey('Port')) {
    $isian = (Read-Host 'Port SSH VPS (Enter untuk 22)').Trim()
    if ($isian) {
        if ($isian -notmatch '^[0-9]{1,5}$' -or [int]$isian -lt 1 -or [int]$isian -gt 65535) {
            throw 'Port SSH harus berupa angka 1 sampai 65535.'
        }
        $Port = [int]$isian
    }
}
$tujuan = "${Pengguna}@${alamat}:./$nama"
Write-Output "Mengirim $nama ke folder home $Pengguna di $alamat melalui port $Port."
Push-Location -LiteralPath $folder
try {
    & $scp -P $Port -o ConnectTimeout=12 $nama $tujuan
    if ($LASTEXITCODE -ne 0) {
        throw 'Pengiriman gagal. Periksa akun, port dan akses SSH. Tidak ada perintah instalasi yang dijalankan.'
    }
} finally {
    Pop-Location
}
Write-Output 'Unggahan selesai. Tempel perintah berikut di terminal VPS dengan akun yang sama untuk memeriksa berkas.'
Write-Output "cd ~ && echo '$hash  $nama' | sha256sum -c -"
