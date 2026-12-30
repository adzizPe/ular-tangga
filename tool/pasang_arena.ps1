param(
    [switch]$PeriksaSaja,
    [switch]$CekPublik
)
$ErrorActionPreference = 'Stop'
$target = 'ubuntu@129.226.88.24'
$arena = 'https://rimba.129-226-88-24.sslip.io/api/games/snakes/health'
$scriptFile = Join-Path $PSScriptRoot 'pasang_arena.sh'
$archive = Join-Path (Split-Path -Parent $PSScriptRoot) 'build\releases\Arena-Rimba-9.0.0.zip'

function Test-RimbaOnline {
    Write-Host 'Menguji HTTPS Arena dari laptop...'
    try {
        $health = Invoke-RestMethod -UseBasicParsing -Uri $arena -Method Get -TimeoutSec 15 -MaximumRedirection 0
    } catch {
        throw ('HTTPS Arena belum dapat diperiksa. ' + $_.Exception.GetBaseException().Message)
    }
    if ($health.arena -ne 9 -or $true -ne $health.turn) {
        throw 'Respons Arena atau konfigurasi TURN belum sesuai.'
    }
    Write-Host 'HTTPS ARENA OK. Konfigurasi TURN terdeteksi.'
    $socket = [Net.WebSockets.ClientWebSocket]::new()
    $limit = [Threading.CancellationTokenSource]::new(12000)
    try {
        $url = [uri]('wss://' + ([uri]$arena).Authority + '/socket.io/?EIO=4&transport=websocket')
        $null = $socket.ConnectAsync($url, $limit.Token).GetAwaiter().GetResult()
        $buffer = [byte[]]::new(2048)
        $frame = $socket.ReceiveAsync([ArraySegment[byte]]::new($buffer), $limit.Token).GetAwaiter().GetResult()
        $hello = [Text.Encoding]::UTF8.GetString($buffer, 0, $frame.Count)
        if (!$frame.EndOfMessage -or !$hello.StartsWith('0{') -or !($hello.Substring(1) | ConvertFrom-Json).sid) {
            throw 'Paket pembuka Engine.IO tidak sesuai.'
        }
        Write-Host 'WEBSOCKET OK. Uji suara di dua HP masih diperlukan.'
    } catch {
        throw ('Jalur WebSocket Arena belum terverifikasi. ' + $_.Exception.GetBaseException().Message)
    } finally {
        $socket.Dispose()
        $limit.Dispose()
    }
}

if ($CekPublik) {
    Test-RimbaOnline
    return
}
$scp = (Get-Command -Name scp.exe -CommandType Application).Source
$ssh = (Get-Command -Name ssh.exe -CommandType Application).Source
$installer = [IO.File]::ReadAllText($scriptFile).Replace("`r`n", "`n")
$zipHash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
if (!$installer.Contains("ZIP_SHA=$zipHash")) {
    throw 'Paket lokal bukan paket Arena 9.0.0 yang sudah dikirim. Periksa arsip sebelum melanjutkan.'
}
$stage = Join-Path ([IO.Path]::GetTempPath()) ('rimba-' + [guid]::NewGuid().ToString('N') + '.sh')
try {
    [IO.File]::WriteAllText($stage, $installer, [Text.UTF8Encoding]::new($false))
    $sha = (Get-FileHash -LiteralPath $stage -Algorithm SHA256).Hash.ToLowerInvariant()
    $remote = 'pasang-arena-' + $sha.Substring(0,12) + '.sh'
    $command = "cd /home/ubuntu && echo '$sha  $remote' | sha256sum -c - && sudo -H /bin/bash ./$remote"
    if ($PeriksaSaja) {
        Write-Host "Paket dan skrip lokal sesuai untuk $target. Tidak ada koneksi ke VPS."
        return
    }
    Write-Host '1/3 Mengirim skrip pemasangan. Masukkan sandi SSH di terminal jika diminta.'
    & $scp -P 22 -o StrictHostKeyChecking=yes -o ConnectTimeout=15 $stage "${target}:./$remote"
    if ($LASTEXITCODE -ne 0) { throw 'Pengiriman skrip gagal. Pemasangan belum dimulai.' }
    Write-Host '2/3 Masuk ke VPS. Sandi SSH bisa diminta lagi, lalu sudo atau Certbot dapat meminta masukan.'
    & $ssh -tt -p 22 -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -o ServerAliveInterval=20 $target $command
    if ($LASTEXITCODE -ne 0) { throw 'Pemasangan belum selesai. Periksa pesan terakhir di atas.' }
    Write-Host '3/3 Pemeriksaan dari luar VPS'
    Test-RimbaOnline
} finally {
    if (Test-Path -LiteralPath $stage -PathType Leaf) { Remove-Item -LiteralPath $stage -Force }
}
