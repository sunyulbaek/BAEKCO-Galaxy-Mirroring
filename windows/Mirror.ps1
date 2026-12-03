# ─────────────────────────────────────────────────────────────
#  BAEKCO Galaxy Mirroring (Windows) — 갤럭시 폰을 PC에서 원클릭 무선 미러링
#  © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
# ─────────────────────────────────────────────────────────────
#  연결 우선순위: ① 이미 무선 연결 → ② 저장된 IP:5555 → ②-b 같은 Wi-Fi 자동 탐색
#               → ③ 무선 디버깅(mDNS) → ④ USB 꽂혀 있으면 무선 전환 → ⑤ 무선 페어링 안내
$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms, Microsoft.VisualBasic

$AppName = 'BAEKCO Galaxy Mirroring'
$Credit  = '© 2027 BAEKCODE (백코드) · Developed by Sunyul Baek'
$Here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Data    = Join-Path $env:LOCALAPPDATA 'BAEKCO Galaxy Mirroring'
$Scrcpy  = Join-Path $Data 'scrcpy'
$Conf    = Join-Path $Data 'last-ip.txt'
$Log     = Join-Path $Data 'mirroring.log'
$Port    = 5555
New-Item -ItemType Directory -Force -Path $Data | Out-Null
function Log($m) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m" | Add-Content -Path $Log -Encoding UTF8 }
function Msg($text, $buttons = 'OK', $icon = 'Information') {
  [System.Windows.Forms.MessageBox]::Show("$text`n`n$Credit", $AppName, $buttons, $icon)
}
Log '=== start ==='

# ── scrcpy(+adb) 준비: 없으면 공식 GitHub 릴리스에서 자동 다운로드 ──
$ScrcpyExe = Get-ChildItem -Path $Scrcpy -Recurse -Filter scrcpy.exe | Select-Object -First 1
if (-not $ScrcpyExe) {
  $r = Msg "처음 실행이라 미러링 엔진(scrcpy, 공식 오픈소스)을 내려받습니다. (약 10MB)`n계속할까요?" 'OKCancel'
  if ($r -ne 'OK') { exit }
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $rel = Invoke-RestMethod 'https://api.github.com/repos/Genymobile/scrcpy/releases/latest' -Headers @{ 'User-Agent' = 'BAEKCO-Galaxy-Mirroring' }
    $asset = $rel.assets | Where-Object { $_.name -like 'scrcpy-win64-*.zip' } | Select-Object -First 1
    $zip = Join-Path $env:TEMP $asset.name
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $Scrcpy -Force
    Remove-Item $zip
    Log "scrcpy installed: $($asset.name)"
  } catch { Msg "다운로드 실패: $($_.Exception.Message)`n인터넷 연결을 확인하세요." 'OK' 'Error'; exit 1 }
  $ScrcpyExe = Get-ChildItem -Path $Scrcpy -Recurse -Filter scrcpy.exe | Select-Object -First 1
}
$Bin = $ScrcpyExe.DirectoryName
$Adb = Join-Path $Bin 'adb.exe'
function adb { & $Adb @args 2>&1 }

if (Get-Process scrcpy -ErrorAction SilentlyContinue) {
  (New-Object -ComObject WScript.Shell).AppActivate($AppName) | Out-Null; exit
}

# ── 처음 실행 안내 (1회) ──
$Welcomed = Join-Path $Data 'welcomed'
if (-not (Test-Path $Welcomed)) {
  Msg ("BAEKCO Galaxy Mirroring 에 오신 걸 환영합니다!`n`n갤럭시 폰 화면을 PC에서 무선으로 보고 조작합니다.`n`n" +
       "[처음 한 번만]`n 1. 폰: 설정 → 휴대전화 정보 → 소프트웨어 정보 → 빌드번호 7번 탭`n" +
       " 2. 폰: 개발자 옵션 → USB 디버깅 켜기`n" +
       " 3. 케이블로 PC와 연결 → 폰의 [USB 디버깅 허용]에서 [항상 허용] 체크`n" +
       "    (USB 모드는 [충전 전용] 그대로 두면 됩니다)`n" +
       "    ※ 폰이 인식되지 않으면 '삼성 USB 드라이버'를 설치하세요`n" +
       " 4. Windows 방화벽 창이 뜨면 [개인 네트워크] 허용`n`n" +
       "[그 다음부터]`n PC와 폰이 같은 Wi-Fi면 아이콘 더블클릭 한 번으로 무선 연결!") | Out-Null
  New-Item -ItemType File -Path $Welcomed -Force | Out-Null
}

adb start-server | Out-Null
function WifiSerial { (adb devices) | Select-String '^\S+:\d+\s+device$|_adb-tls-connect\S*\s+device$' | ForEach-Object { ($_ -split '\s+')[0] } | Select-Object -First 1 }
function UsbSerial  { (adb devices) | Select-String '^\S+\s+device$' | ForEach-Object { ($_ -split '\s+')[0] } | Where-Object { $_ -notmatch ':' -and $_ -notmatch '_adb-tls' } | Select-Object -First 1 }
function MdnsEndpoint { (adb mdns services) | Select-String '_adb-tls-connect' | ForEach-Object { ($_ -split '\s+')[-1] } | Select-Object -First 1 }
function PortOpen($ip, $ms = 600) {
  $c = New-Object Net.Sockets.TcpClient
  try { $ok = $c.ConnectAsync($ip, $Port).Wait($ms) -and $c.Connected } catch { $ok = $false } finally { $c.Close() }
  return $ok
}

# ① 이미 무선 연결
$S = WifiSerial

# ② 저장된 IP
if (-not $S -and (Test-Path $Conf)) {
  $ip = (Get-Content $Conf -Raw).Trim()
  foreach ($i in 1..3) { if (PortOpen $ip 2000) { Log "saved $ip : $(adb connect "${ip}:$Port")"; Start-Sleep 1; $S = WifiSerial; break } }
}

# ②-b 같은 Wi-Fi(/24)에서 5555 포트 탐색
if (-not $S) {
  $myIps = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -match '^(192\.168|10\.|172\.(1[6-9]|2\d|3[01]))' -and $_.PrefixOrigin -ne 'WellKnown' } | Select-Object -ExpandProperty IPAddress
  foreach ($me in $myIps) {
    $net = ($me -split '\.')[0..2] -join '.'
    $tasks = @{}
    foreach ($h in 2..254) { $c = New-Object Net.Sockets.TcpClient; $tasks["$net.$h"] = @($c, $c.ConnectAsync("$net.$h", $Port)) }
    Start-Sleep -Milliseconds 1200
    $found = $tasks.GetEnumerator() | Where-Object { $_.Value[1].Status -eq 'RanToCompletion' -and $_.Value[0].Connected } | ForEach-Object { $_.Key }
    $tasks.Values | ForEach-Object { $_[0].Close() }
    foreach ($ip in $found) { Log "scan $ip : $(adb connect "${ip}:$Port")"; Start-Sleep 1; $S = WifiSerial; if ($S) { break } }
    if ($S) { break }
  }
}

# ③ 무선 디버깅(mDNS)
if (-not $S) {
  foreach ($i in 1..6) { $ep = MdnsEndpoint; if ($ep) { adb connect $ep | Out-Null }; Start-Sleep 1; $S = WifiSerial; if ($S) { break } }
}

# ④ USB → 무선 전환
if (-not $S) {
  $U = UsbSerial
  if ($U) {
    $ipLine = (adb -s $U shell ip -f inet addr show wlan0) | Select-String 'inet (\d+\.\d+\.\d+\.\d+)'
    $ip = if ($ipLine) { $ipLine.Matches[0].Groups[1].Value }
    if (-not $ip) { Msg '폰의 Wi-Fi가 꺼져 있거나 IP를 찾지 못했습니다. PC와 같은 Wi-Fi에 연결해 주세요.' 'OK' 'Warning'; exit 1 }
    adb -s $U tcpip $Port | Out-Null
    foreach ($i in 1..10) { Start-Sleep 1; if ((adb connect "${ip}:$Port") -match 'connected') { break } }
    $ip | Set-Content $Conf
    $S = WifiSerial
  }
}

# ⑤ 못 찾음 → 안내 / 무선 페어링
if (-not $S) {
  $r = Msg ("폰을 찾지 못했습니다.`n`n방법 A) 케이블을 한 번 꽂고 [다시 시도]`n   · 폰의 [USB 디버깅 허용]에서 [항상 허용]`n   · 인식이 안 되면 삼성 USB 드라이버 설치`n" +
            "방법 B) 폰: 개발자 옵션 → 무선 디버깅 켜기 → [무시]를 눌러 페어링 코드로 연결`n`n※ PC와 폰이 같은 Wi-Fi여야 합니다.") 'AbortRetryIgnore' 'Question'
  if ($r -eq 'Retry') { & $MyInvocation.MyCommand.Path; exit }
  if ($r -eq 'Ignore') {
    $hp = [Microsoft.VisualBasic.Interaction]::InputBox("폰: 무선 디버깅 → [페어링 코드로 기기 페어링]`n화면의 'IP 주소 및 포트' (예: 192.168.0.8:37099)", $AppName)
    $code = [Microsoft.VisualBasic.Interaction]::InputBox("'Wi-Fi 페어링 코드' 6자리", $AppName)
    if ((adb pair $hp $code) -match 'Success') {
      foreach ($i in 1..8) { $ep = MdnsEndpoint; if ($ep) { adb connect $ep | Out-Null }; Start-Sleep 1; $S = WifiSerial; if ($S) { break } }
    }
    if (-not $S) { Msg '페어링/연결 실패. IP:포트와 코드를 다시 확인하세요.' 'OK' 'Error'; exit 1 }
  } else { exit }
}
Log "device: $S"

# 무선 디버깅(TLS)으로 붙었으면 5555 포트도 열어 둠 → 다음엔 바로 접속
if ($S -match '_adb-tls' -or ((adb -s $S shell getprop service.adb.tcp.port) -join '').Trim() -ne "$Port") {
  $ipLine = (adb -s $S shell ip -f inet addr show wlan0) | Select-String 'inet (\d+\.\d+\.\d+\.\d+)'
  if ($ipLine) { $wip = $ipLine.Matches[0].Groups[1].Value; adb -s $S tcpip $Port | Out-Null; Start-Sleep 2; adb connect "${wip}:$Port" | Out-Null; $wip | Set-Content $Conf; $S = "${wip}:$Port" }
}
if ($S -match '^(\d+\.\d+\.\d+\.\d+):') { $Matches[1] | Set-Content $Conf }

# USB 모드 정리 (파일 전송 등 → 충전 전용). 미러링은 USB 모드와 무관
$U = UsbSerial
if ($U) {
  $f = (adb -s $U shell svc usb getFunctions) -join ''
  if ($f -match 'mtp|ptp|rndis|ncm|midi') {
    adb -s $U shell 'svc usb setFunctions ""' | Out-Null; Log "usb mode: $f -> charging"; Start-Sleep 3
    foreach ($i in 1..15) { if ((adb devices) -match [regex]::Escape($S) + '\s+device') { break }; adb connect $S | Out-Null; Start-Sleep 1 }
  }
}

# ── 미러링 시작 ──
$env:SCRCPY_ICON_PATH = Join-Path $Here 'window-icon.png'
$out = & (Join-Path $Bin 'scrcpy.exe') -s $S --always-on-top --window-title $AppName 2>&1
$out | ForEach-Object { Log $_ }
if ($LASTEXITCODE -ne 0) { Msg "미러링 실행 실패. 로그: $Log" 'OK' 'Error' | Out-Null }
