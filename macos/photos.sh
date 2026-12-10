#!/bin/bash
# ─────────────────────────────────────────────────────────────
#  BAEKCO Galaxy Mirroring — 폰 사진·스크린샷을 맥으로 가져오기
#  © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
# ─────────────────────────────────────────────────────────────
#  사용법: photos.sh new      마지막으로 가져온 뒤 새로 찍은 것 (자동 가져오기가 매번 호출)
#          photos.sh today    오늘 찍은 것 전부
#          photos.sh recent N 최근 N개
#          photos.sh reset    지금 시점을 기준으로 표시만 (예전 사진은 안 가져옴)
#  저장 위치: ~/Pictures/BAEKCO Galaxy/YYYY-MM-DD/
#  출력(stdout): 가져온 파일 수. 새 파일이 1개면 클립보드에도 복사해 바로 ⌘V 가능.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
MODE="${1:-new}"; N="${2:-20}"
DEST_ROOT="$HOME/Pictures/BAEKCO Galaxy"
STATE="$HOME/.baekco-mirroring-photos-last"
LOG="$HOME/Library/Logs/BAEKCO-Galaxy-Mirroring.log"
# 가져올 곳: ① 카메라·스크린샷·화면녹화 ② 카톡 대화방에서 받은 사진/영상(앱 저장소, 원본 JPEG/MP4)
#            ③ 카톡·인스타·라인 등 앱이 '사진' 폴더에 저장한 이미지 (/sdcard/Pictures/<앱>/)
DIRS="/sdcard/DCIM/Camera /sdcard/DCIM/Screenshots /sdcard/DCIM/Screen\ recordings"
KAKAO="/sdcard/Android/data/com.kakao.talk/contents"

# 동시에 두 번 돌지 않게 (자동 가져오기 + 수동 실행)
LOCK="${TMPDIR:-/tmp}/baekco-photos.lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  [ -n "$(find "$LOCK" -maxdepth 0 -mmin +10 2>/dev/null)" ] && rm -rf "$LOCK" && mkdir "$LOCK" || { echo 0; exit 0; }
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

# 연결된 폰 1대 고르기 (무선 5555 > USB > 기타)
SERIAL=$(adb devices 2>/dev/null | awk 'NR>1 && $2=="device"{print $1}' \
  | awk '{p=3} /:5555$/{p=1} !/[:.]/{p=2} {print p" "$0}' | sort -n | head -1 | cut -d' ' -f2)
if [ -z "$SERIAL" ]; then echo "NODEVICE"; exit 2; fi

NOW=$(adb -s "$SERIAL" shell date +%s 2>/dev/null | tr -d '\r')
if [ "$MODE" = baseline ] || [ "$MODE" = reset ]; then
  # baseline: 기준점이 없을 때만 / reset: 지금을 새 기준점으로 (앱 시작 시 — 예전 사진은 안 가져옴)
  { [ "$MODE" = reset ] || [ ! -f "$STATE" ]; } && echo "${NOW:-$(date +%s)}" > "$STATE"; echo 0; exit 0
fi

# 'new'는 최근 변경분만 훑어서 빠르게 (4초마다 호출됨)
SINCE=$(cat "$STATE" 2>/dev/null || echo "$NOW"); AGE=""
[ "$MODE" = new ] && AGE="-mmin -$(( (${NOW:-0} - SINCE) / 60 + 2 ))"
MEDIA="\\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.heic' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.mov' \\)"
# 폰의 미디어 목록: "수정시각|경로" (카톡 썸네일은 120KB 이하라 제외)
LIST=$(adb -s "$SERIAL" shell "
  for d in $DIRS; do [ -d \"\$d\" ] && find \"\$d\" -maxdepth 1 -type f ! -name '.*' $AGE -exec stat -c '%Y|%n' {} + 2>/dev/null; done
  [ -d $KAKAO ] && find $KAKAO \\( -path '*/Mg==/*' -o -path '*/Mw==/*' \\) -type f -size +120k $AGE -exec stat -c '%Y|%n' {} + 2>/dev/null
  find /sdcard/Pictures -mindepth 1 -maxdepth 2 -type f ! -name '.*' $MEDIA $AGE -exec stat -c '%Y|%n' {} + 2>/dev/null
" | tr -d '\r' | sort -n)
# 아직 저장 중일 수 있는 3초 이내 파일은 다음 회차에
LIST=$(echo "$LIST" | awk -F'|' -v n="${NOW:-9999999999}" '$1<=n-3')

case "$MODE" in
  new)    [ -f "$STATE" ] || echo "$NOW" > "$STATE"
          SEL=$(echo "$LIST" | awk -F'|' -v s="$SINCE" '$1>s') ;;
  today)  MID=$(adb -s "$SERIAL" shell 'date -d "$(date +%Y-%m-%d) 00:00:00" +%s' 2>/dev/null | tr -d '\r')
          SEL=$(echo "$LIST" | awk -F'|' -v s="${MID:-0}" '$1>=s') ;;
  recent) SEL=$(echo "$LIST" | tail -n "$N") ;;
  *)      echo "usage: $0 new|today|recent N|baseline"; exit 1 ;;
esac
SEL=$(echo "$SEL" | sed '/^$/d')
[ -z "$SEL" ] && { echo 0; exit 0; }

COUNT=0; LASTFILE=""; MAXT=$(cat "$STATE" 2>/dev/null || echo 0)
while IFS='|' read -r T P; do
  [ -z "$P" ] && continue
  DAY=$(date -r "$T" +%F); OUT="$DEST_ROOT/$DAY"; mkdir -p "$OUT"
  case "$P" in
    "$KAKAO"/*)   # 카톡 원본은 확장자 없는 해시 이름 → "카톡_시각_해시.jpg" 로
      H=$(basename "$P" | cut -c1-8)
      EXIST=$(ls "$OUT"/카톡_*_"$H".* 2>/dev/null | head -1)
      [ -n "$EXIST" ] && { [ "$T" -gt "$MAXT" ] && MAXT=$T; continue; }
      F="$OUT/카톡_$(date -r "$T" +%H%M%S)_$H" ;;
    /sdcard/Pictures/*)
      APPDIR=$(basename "$(dirname "$P")"); [ "$APPDIR" = Pictures ] && APPDIR=사진폴더
      F="$OUT/${APPDIR}_$(basename "$P")" ;;
    *) F="$OUT/$(basename "$P")" ;;
  esac
  if [ ! -s "$F" ]; then
    # 파일이 아직 쓰이는 중(녹화 등)일 수 있으니 실패하면 다음 회차에 재시도
    adb -s "$SERIAL" pull -a "$P" "$F" >/dev/null 2>&1 || { rm -f "$F"; continue; }
    case "$P" in "$KAKAO"/*)
      case "$(file -b --mime-type "$F")" in
        image/jpeg) mv "$F" "$F.jpg"; F="$F.jpg" ;; image/png) mv "$F" "$F.png"; F="$F.png" ;;
        image/gif) mv "$F" "$F.gif"; F="$F.gif" ;; image/webp) mv "$F" "$F.webp"; F="$F.webp" ;;
        video/*) mv "$F" "$F.mp4"; F="$F.mp4" ;; *) rm -f "$F"; continue ;;   # 사진·영상이 아니면 버림
      esac ;;
    esac
    COUNT=$((COUNT+1)); LASTFILE="$F"
  fi
  [ "$T" -gt "$MAXT" ] && MAXT=$T
done <<< "$SEL"
[ "$MODE" = new ] && echo "$MAXT" > "$STATE"

# 새로 가져온 게 사진 1장이면 클립보드에 넣어 바로 붙여넣기
if [ "$COUNT" -eq 1 ]; then
  case "$(echo "${LASTFILE##*.}" | tr A-Z a-z)" in
    jpg|jpeg|png|heic|webp)
      CLIP="${TMPDIR:-/tmp}/baekco-clip.png"
      sips -s format png "$LASTFILE" --out "$CLIP" >/dev/null 2>&1 && \
      osascript -e "set the clipboard to (read (POSIX file \"$CLIP\") as «class PNGf»)" >/dev/null 2>&1 ;;
  esac
fi
[ "$COUNT" -gt 0 ] && echo "$(date '+%F %T') photos[$MODE]: $COUNT → $DEST_ROOT (last: $LASTFILE)" >> "$LOG"
echo "$COUNT"
[ -n "$LASTFILE" ] && echo "$LASTFILE"
exit 0
