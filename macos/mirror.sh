#!/bin/bash
# ─────────────────────────────────────────────────────────────
#  BAEKCO Galaxy Mirroring — 갤럭시 폰을 맥에서 원클릭 무선 미러링 (scrcpy + adb)
#  © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
# ─────────────────────────────────────────────────────────────
# 연결 우선순위: ① 이미 무선 연결됨 → ② 저장된 IP:5555 → ②-b 같은 Wi-Fi 자동 탐색
#              → ③ 무선 디버깅(mDNS) → ④ USB 꽂혀 있으면 무선 전환 → ⑤ 무선 페어링 안내
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

PORT=5555
APP_NAME="BAEKCO Galaxy Mirroring"
CREDIT="© 2027 BAEKCODE (백코드) · Developed by Sunyul Baek"
CONF="$HOME/.baekco-mirroring-ip"
[ ! -f "$CONF" ] && [ -f "$HOME/.galaxy-mirror-ip" ] && cp "$HOME/.galaxy-mirror-ip" "$CONF"
WELCOMED="$HOME/.baekco-mirroring-welcomed"
LOG="$HOME/Library/Logs/BAEKCO-Galaxy-Mirroring.log"
# scrcpy 옵션: 원하는 대로 수정 (예: -S 추가하면 폰 화면 끄고 미러링)
SCRCPY_OPTS=(--always-on-top --window-title "BAEKCO Galaxy Mirroring")

[ -z "$DRY_RUN" ] && exec >>"$LOG" 2>&1
echo "=== $(date '+%F %T') ==="

# 대화상자에 앱 아이콘 표시 (앱이 APP_ICON 경로를 넘겨줌)
ICON_CLAUSE=""; [ -n "$APP_ICON" ] && [ -f "$APP_ICON" ] && ICON_CLAUSE=" with icon (POSIX file \"$APP_ICON\")"
notify() { osascript -e "display notification \"$1\" with title \"$APP_NAME\"" >/dev/null 2>&1; }
alert()  { osascript -e "display dialog \"$1\n\n$CREDIT\" buttons {\"확인\"} default button 1 with title \"$APP_NAME\"$ICON_CLAUSE" >/dev/null 2>&1; }
ask()    { osascript -e "text returned of (display dialog \"$1\" default answer \"\" with title \"$APP_NAME\"$ICON_CLAUSE)" 2>/dev/null; }

# 처음 실행할 때 한 번: 소개 + 사용법
if [ -z "$DRY_RUN" ] && [ ! -f "$WELCOMED" ]; then
  osascript -e "display dialog \"BAEKCO Galaxy Mirroring 에 오신 걸 환영합니다!\n\n갤럭시 폰 화면을 맥에서 무선으로 보고 조작합니다.\n\n[처음 한 번만]\n 1. 폰: 설정 → 휴대전화 정보 → 소프트웨어 정보 → 빌드번호 7번 탭 (개발자 옵션 켜기)\n 2. 폰: 개발자 옵션 → USB 디버깅 켜기\n 3. 케이블로 맥과 연결 → 폰의 [USB 디버깅 허용]에서 [항상 허용] 체크\n    (USB 모드는 [충전 전용] 그대로 두면 됩니다)\n 4. 맥에서 [로컬 네트워크] 허용 창이 뜨면 [허용]\n\n[그 다음부터]\n 맥과 폰이 같은 Wi-Fi면 아이콘 더블클릭 한 번으로 무선 연결!\n\n$CREDIT\" buttons {\"시작하기\"} default button 1 with title \"$APP_NAME\"$ICON_CLAUSE" >/dev/null 2>&1
  touch "$WELCOMED"
fi

command -v scrcpy >/dev/null || { alert "scrcpy가 설치되어 있지 않습니다. 터미널에서: brew install scrcpy"; exit 1; }
command -v adb    >/dev/null || { alert "adb가 없습니다. 터미널에서: brew install --cask android-platform-tools"; exit 1; }

# ── 창은 항상 1개만 ──
# 앱을 닫고 다시 열면 이전 실행의 스크립트가 남아 있다가 뒤늦게 두 번째 창을 띄울 수 있음
# → 가장 최근 실행만 남기고, 이전 스크립트(하위 프로세스 포함)와 이전 미러링 창은 정리
PIDFILE="$HOME/.baekco-mirroring.pid"
OUR_WINDOW="scrcpy .*--window-title BAEKCO Galaxy Mirroring"
kill_tree() { local c; for c in $(pgrep -P "$1"); do kill_tree "$c"; done; kill "$1" 2>/dev/null; }
if [ -z "$DRY_RUN" ]; then
  for OLD in $(pgrep -f "^/bin/bash .*BAEKCO Galaxy Mirroring.*/mirror\.sh"); do
    # $$ 자신과 그 하위 셸은 제외
    [ "$OLD" = "$$" ] && continue
    [ "$(ps -o ppid= -p "$OLD" | tr -d ' ')" = "$$" ] && continue
    # adb 서버는 이전 스크립트의 자식일 수 있으므로 건드리지 않음
    for C in $(pgrep -P "$OLD"); do
      ps -o command= -p "$C" | grep -q "adb nodaemon" || kill_tree "$C"
    done
    kill "$OLD" 2>/dev/null; echo "stopped previous run: $OLD"
  done
  pkill -f "$OUR_WINDOW" && { echo "closed previous window"; sleep 1; }
  echo $$ > "$PIDFILE"
fi

# adb 서버를 데몬(fork-server)으로 띄우면 macOS 로컬 네트워크 권한이 빠져 'No route to host'가 남
# → 이 앱의 자식 프로세스(nodaemon)로 띄워 권한을 물려받게 함
if ! pgrep -f "adb nodaemon server" >/dev/null; then
  adb kill-server >/dev/null 2>&1
  nohup adb nodaemon server >/dev/null 2>&1 &
  for i in 1 2 3 4 5 6 7 8 9 10; do sleep 0.5; nc -z 127.0.0.1 5037 2>/dev/null && break; done
fi

wifi_serial() { adb devices | awk 'NR>1 && $2=="device" && ($1 ~ /:/ || $1 ~ /_adb-tls-connect/) {print $1; exit}'; }
usb_serial()  { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ && $1 !~ /_adb-tls/ {print $1; exit}'; }
mdns_endpoint() { adb mdns services 2>/dev/null | awk '/_adb-tls-connect/ {print $NF; exit}'; }

try_mdns() {
  local i ep
  for i in 1 2 3 4 5 6 7 8; do
    S=$(wifi_serial); [ -n "$S" ] && return 0
    ep=$(mdns_endpoint)
    [ -n "$ep" ] && adb connect "$ep" >/dev/null 2>&1
    sleep 1
  done
  S=$(wifi_serial); [ -n "$S" ]
}

# ① 이미 무선으로 연결돼 있음
S=$(wifi_serial)

# ② 지난번 IP로 재접속 (폰 재부팅 전까지 유효)
if [ -z "$S" ] && [ -f "$CONF" ]; then
  IP=$(cat "$CONF")
  # 폰 Wi-Fi 절전으로 첫 응답이 늦을 수 있어 몇 번 재시도
  for i in 1 2 3; do
    if nc -z -G 2 "$IP" "$PORT" 2>/dev/null; then
      OUT=$(adb connect "$IP:$PORT" 2>&1); echo "saved $IP: $OUT"
      case "$OUT" in *"No route to host"*) LN_BLOCKED=1 ;; esac
      sleep 1; S=$(wifi_serial); break
    fi
  done
fi

# ②-b 와이파이/장소가 바뀌어 IP가 달라졌으면 같은 망에서 5555 포트를 찾아 접속
if [ -z "$S" ]; then
  NET=$(ipconfig getifaddr en0 2>/dev/null | cut -d. -f1-3)
  if [ -n "$NET" ]; then
    for IP in $( (for i in $(seq 2 254); do (nc -z -G 1 "$NET.$i" "$PORT" 2>/dev/null && echo "$NET.$i") & done; wait) ); do
      OUT=$(adb connect "$IP:$PORT" 2>&1)
      echo "scan $IP: $OUT"
      case "$OUT" in *"No route to host"*) LN_BLOCKED=1 ;; esac
      sleep 1; S=$(wifi_serial); [ -n "$S" ] && break
    done
  fi
fi

# ③ 폰에서 '무선 디버깅'이 켜져 있으면 자동 발견 (페어링 1회 필요)
if [ -z "$S" ] && [ -n "$(mdns_endpoint)" ]; then
  try_mdns
fi

# ④ USB가 꽂혀 있으면 무선 모드로 전환
if [ -z "$S" ]; then
  U=$(usb_serial)
  if [ -n "$U" ]; then
    IP=$(adb -s "$U" shell ip -f inet addr show wlan0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')
    if [ -z "$IP" ]; then alert "폰의 Wi-Fi가 꺼져 있거나 IP를 찾지 못했습니다. 맥과 같은 Wi-Fi에 연결해 주세요."; exit 1; fi
    adb -s "$U" tcpip "$PORT" >/dev/null 2>&1
    for i in 1 2 3 4 5 6 7 8 9 10; do
      sleep 1
      adb connect "$IP:$PORT" 2>/dev/null | grep -q "connected" && break
    done
    echo "$IP" > "$CONF"
    S=$(wifi_serial)
    [ -n "$S" ] && notify "무선 전환 완료 — 이제 케이블을 뽑아도 됩니다"
  fi
fi

# 폰 포트는 열려 있는데 adb만 'No route to host' → macOS 로컬 네트워크 권한 차단
if [ -z "$S" ] && [ -n "$LN_BLOCKED" ] && [ -z "$DRY_RUN" ]; then
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_LocalNetwork"
  alert "폰은 찾았지만 macOS가 adb의 로컬 네트워크 접근을 막고 있습니다.\n\n방금 열린 [개인정보 보호 및 보안 → 로컬 네트워크]에서 [BAEKCO Galaxy Mirroring] 항목을 켠 뒤 다시 실행하세요."
  exit 1
fi

# ⑤ 아무것도 못 찾음 → 무선 페어링 (케이블 없이, 최초 1회)
if [ -z "$S" ]; then
  [ -n "$DRY_RUN" ] && { echo "NO DEVICE"; exit 2; }
  CHOICE=$(osascript -e 'button returned of (display dialog "폰을 찾지 못했습니다.\n\n방법 A) 케이블을 한 번 꽂고 다시 실행\n   · 폰에 [USB 디버깅 허용] 창이 뜨면 [항상 허용] 체크 후 허용\n   · USB 모드는 [충전 전용] 그대로 두면 됩니다\n방법 B) 폰에서 개발자 옵션 → 무선 디버깅 켜기\n   (처음이면 [무선 페어링] 버튼으로 1회 페어링)\n\n※ 맥과 폰이 같은 Wi-Fi여야 합니다." buttons {"취소", "다시 시도", "무선 페어링"} default button "다시 시도" with title "BAEKCO Galaxy Mirroring")' 2>/dev/null)
  case "$CHOICE" in
    "다시 시도") exec "$0" ;;
    "무선 페어링")
      alert "폰: 개발자 옵션 → 무선 디버깅 → [페어링 코드로 기기 페어링]을 누른 뒤, 화면에 나온 IP 주소·포트와 코드를 다음 창에 입력하세요."
      HP=$(ask "폰에 표시된 'IP 주소 및 포트' (예: 192.168.0.8:37099)") || exit 0
      CODE=$(ask "폰에 표시된 'Wi-Fi 페어링 코드' 6자리") || exit 0
      if adb pair "$HP" "$CODE" 2>&1 | grep -qi "success"; then
        notify "페어링 성공! 연결 중..."
        try_mdns || { alert "페어링은 됐지만 연결에 실패했습니다. 무선 디버깅이 켜져 있는지 확인 후 다시 실행하세요."; exit 1; }
      else
        alert "페어링 실패. IP:포트와 코드를 다시 확인하세요 (코드 창이 닫히면 코드가 바뀝니다)."; exit 1
      fi
      ;;
    *) exit 0 ;;
  esac
fi

echo "device: $S"
[ -n "$DRY_RUN" ] && exit 0

# 무선 디버깅(TLS)으로 붙었으면 5555 포트도 다시 열어 둠 → 다음엔 저장된 IP로 바로 접속
case "$S" in *_adb-tls-connect*|*:[0-9]*)
  if [ "$(adb -s "$S" shell getprop service.adb.tcp.port 2>/dev/null | tr -d '\r')" != "$PORT" ]; then
    WIP=$(adb -s "$S" shell ip -f inet addr show wlan0 2>/dev/null | awk '/inet /{sub(/\/.*/,"",$2); print $2; exit}')
    adb -s "$S" tcpip "$PORT" >/dev/null 2>&1; sleep 2
    # tcpip 전환 시 폰 adb가 재시작돼 기존(무선 디버깅 포트) 연결이 끊김 → 새 5555 연결로 갈아탐
    if [ -n "$WIP" ]; then
      for i in 1 2 3 4 5 6 7 8; do
        adb connect "$WIP:$PORT" 2>/dev/null | grep -q connected && break; sleep 1
      done
      echo "$WIP" > "$CONF"; S="$WIP:$PORT"; echo "switched to $S"
    fi
  fi ;;
esac

# USB 모드 정리: 맥은 '파일 전송(MTP)'을 기본 지원하지 않아 쓸모가 없고, 폰에 '데이터 접근 허용' 창만 띄움
# → 케이블이 꽂혀 있고 파일 전송/테더링 등이면 '충전 전용'으로 되돌림 (adb·미러링은 그대로 유지됨)
U=$(usb_serial)
if [ -n "$U" ]; then
  F=$(adb -s "$U" shell svc usb getFunctions 2>&1 | tr -d '\r')
  case "$F" in *mtp*|*ptp*|*rndis*|*ncm*|*midi*)
    adb -s "$U" shell 'svc usb setFunctions ""' >/dev/null 2>&1; echo "usb mode: $F -> charging"
    # 모드 변경 시 폰의 adb가 잠깐 재시작됨 → 무선 연결이 돌아올 때까지 대기
    sleep 3
    for i in $(seq 1 15); do
      adb devices | awk -v s="$S" '$1==s && $2=="device"{f=1} END{exit !f}' && break
      case "$S" in *:*) adb connect "$S" >/dev/null 2>&1 ;; esac
      sleep 1
    done ;;
  esac
fi

# 무선 연결의 IP 저장 (다음 번 빠른 재접속용)
case "$S" in *:*) echo "${S%%:*}" > "$CONF" ;; esac

# 연결이 잠깐 끊겼으면(offline) 다시 붙이고 시작
for i in 1 2 3 4 5; do
  [ "$(adb -s "$S" get-state 2>/dev/null)" = "device" ] && break
  case "$S" in *:*) adb disconnect "$S" >/dev/null 2>&1; adb connect "$S" >/dev/null 2>&1 ;; esac
  sleep 1
done
# 창을 띄우기 직전 한 번 더 확인: 더 최근 실행이 있거나 앱이 이미 종료됐으면 띄우지 않음
[ "$(cat "$PIDFILE" 2>/dev/null)" = "$$" ] || { echo "newer run exists - exit"; exit 0; }
if [ -n "$APP_PID" ] && ! kill -0 "$APP_PID" 2>/dev/null; then echo "app already closed - exit"; exit 0; fi
scrcpy -s "$S" "${SCRCPY_OPTS[@]}" || alert "미러링 실행 실패. 로그: ~/Library/Logs/BAEKCO-Galaxy-Mirroring.log"
