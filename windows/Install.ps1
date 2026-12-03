# BAEKCO Galaxy Mirroring — Windows 설치 (바탕화면·시작 메뉴 바로가기 생성)
# © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
$AppName = 'BAEKCO Galaxy Mirroring'
$Src  = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dest = Join-Path $env:LOCALAPPDATA 'BAEKCO Galaxy Mirroring\app'
New-Item -ItemType Directory -Force -Path $Dest | Out-Null
Copy-Item (Join-Path $Src '*') $Dest -Recurse -Force

$ws = New-Object -ComObject WScript.Shell
$target = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$argList = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dest\Mirror.ps1`""
$places = @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('Programs')) ''))
foreach ($p in $places) {
  $lnk = $ws.CreateShortcut((Join-Path $p "$AppName.lnk"))
  $lnk.TargetPath = $target; $lnk.Arguments = $argList; $lnk.WorkingDirectory = $Dest
  $lnk.IconLocation = "$Dest\icon.ico,0"; $lnk.WindowStyle = 7
  $lnk.Description = '갤럭시 폰을 PC에서 원클릭 무선 미러링 · © 2027 BAEKCODE · Sunyul Baek'
  $lnk.Save()
}
[System.Windows.Forms.MessageBox]::Show("설치 완료!`n`n바탕화면과 시작 메뉴에 '$AppName' 아이콘이 생겼습니다.`n작업 표시줄에 고정하려면 아이콘 우클릭 → [작업 표시줄에 고정].`n`n© 2027 BAEKCODE (백코드) · Developed by Sunyul Baek", $AppName) | Out-Null
$r = [System.Windows.Forms.MessageBox]::Show('지금 바로 실행할까요?', $AppName, 'YesNo')
if ($r -eq 'Yes') { Start-Process $target -ArgumentList $argList -WindowStyle Hidden }
