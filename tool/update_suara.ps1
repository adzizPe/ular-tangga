param([switch]$PeriksaSaja)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$target = 'ubuntu@129.226.88.24'
$source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'update_suara.sh'))
foreach ($name in 'index','arena') {
    $path = Join-Path $project "server\$name.mjs"
    $js = [IO.File]::ReadAllText($path).Replace("`r`n","`n")
    if ($js -match '(?m)^RIMBA_JS_EOF$') { throw 'Penanda heredoc tidak aman.' }
    $source = $source.Replace("@@$($name.ToUpperInvariant())@@",$js.TrimEnd("`n"))
}
$output = Join-Path $project 'build\releases'
[void][IO.Directory]::CreateDirectory($output)
$file = Join-Path $output 'Suara-Arena-9.0.3.sh'
[IO.File]::WriteAllText($file,$source.Replace("`r`n","`n"),[Text.UTF8Encoding]::new($false))
$hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "Pembaruan Arena siap di $file"
if ($PeriksaSaja) { return }
$remote = "suara-$($hash.Substring(0,16)).sh"
Write-Host 'Pembaruan memulai ulang layanan rimba. Jalankan saat tidak ada pertandingan.'
Write-Host 'Masukkan sandi VPS jika diminta oleh SSH atau sudo.'
& scp.exe -o StrictHostKeyChecking=yes -o ConnectTimeout=15 $file "${target}:./$remote"
if ($LASTEXITCODE) { throw 'Unggahan gagal. Server belum diubah.' }
$command = "cd /home/ubuntu && echo '$hash  $remote' | sha256sum -c - && sudo -H bash ./$remote"
& ssh.exe -tt -o StrictHostKeyChecking=yes -o ConnectTimeout=15 $target $command
if ($LASTEXITCODE) { throw 'Pembaruan Arena belum terverifikasi. Periksa pesan VPS.' }
$result = Invoke-RestMethod -Uri 'https://rimba.129-226-88-24.sslip.io/api/games/snakes/health' -TimeoutSec 12
if ($result.publicVoice -ne $true -or $result.turn -ne $true) { throw 'Suara publik belum terdeteksi di HTTPS.' }
Write-Host 'Suara Arena telah aktif di HTTPS. Uji dengan dua HP versi 9.0.3.'
