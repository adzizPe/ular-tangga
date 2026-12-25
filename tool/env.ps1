# Dot-source dalam proses PowerShell proyek.
$project = Split-Path -Parent $PSScriptRoot
$work = Join-Path $project '.work'
$env:PUB_CACHE = "$work\pub"
$env:GRADLE_USER_HOME = "$work\gradle"
$env:TEMP = "$work\tmp"
$env:TMP = $env:TEMP
$env:ANDROID_USER_HOME = "$work\android-user"
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:DART_SUPPRESS_ANALYTICS = 'true'
New-Item -ItemType Directory -Force $env:PUB_CACHE,$env:GRADLE_USER_HOME,$env:TEMP,$env:ANDROID_USER_HOME | Out-Null
if(Test-Path "$work\flutter\bin\flutter.bat"){
    $env:FLUTTER_ROOT = "$work\flutter"
    $env:Path = "$env:FLUTTER_ROOT\bin;$env:Path"
}
Get-PSDrive C,D
