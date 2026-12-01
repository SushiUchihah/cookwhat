# Builds the web version of CookWhat and publishes it to https://cookwhat-ten.vercel.app
# Run from the cookwhat folder:   .\deploy-web.ps1
# (Don't have a terminal open INSIDE build\web while running this: Windows locks the folder.)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

Write-Host 'Building web app...'
if (Test-Path build\web) { Remove-Item -Recurse -Force build\web }
flutter build web --release

Write-Host 'Publishing to Vercel...'
vercel link --yes --project cookwhat --cwd build\web | Out-Null
vercel deploy build\web --prod --yes

Write-Host 'Done: https://cookwhat-ten.vercel.app'
