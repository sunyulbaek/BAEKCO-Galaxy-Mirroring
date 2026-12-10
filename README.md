<p align="center">
  <img src="assets/icon.png" width="160" alt="BAEKCO Galaxy Mirroring">
</p>

<h1 align="center">BAEKCO Galaxy Mirroring</h1>

<p align="center">
  <b>갤럭시 폰을 PC에서 — 더블클릭 한 번으로, 케이블 없이.</b><br>
  macOS · Windows · 무료 · 오픈소스<br><br>
  <a href="https://github.com/sunyulbaek/BAEKCO-Galaxy-Mirroring/releases/latest/download/BAEKCO-Galaxy-Mirroring-macOS.zip"><b>⬇ macOS 다운로드</b></a> &nbsp;·&nbsp;
  <a href="https://github.com/sunyulbaek/BAEKCO-Galaxy-Mirroring/releases/latest/download/BAEKCO-Galaxy-Mirroring-Windows.zip"><b>⬇ Windows 다운로드</b></a> &nbsp;·&nbsp;
  <a href="https://sunyulbaek.github.io/BAEKCO-Galaxy-Mirroring/"><b>📖 홈페이지 · 사용 설명서</b></a><br><br>
  <sub>© 2027 <b>BAEKCODE (백코드)</b> · Developed by <b>Sunyul Baek</b></sub>
</p>

<p align="center">
  <img src="docs/assets/screenshot-mirroring.png" width="260" alt="미러링 화면">
  &nbsp;&nbsp;
  <img src="docs/assets/screenshot-welcome.png" width="380" alt="첫 실행 안내">
</p>

---

## ✨ 특징

- **원클릭 무선 미러링** — 아이콘 더블클릭이면 끝. 폰 화면을 PC에서 보고 마우스·키보드로 조작
- **Wi-Fi가 바뀌어도 자동 탐색** — 집 ↔ 카페처럼 폰 IP가 달라져도 같은 네트워크에서 스스로 찾음
- **케이블은 처음 한 번만** — USB로 한 번 연결하면 무선으로 전환
- **무선 디버깅(Android 11+) 페어링 지원** — 케이블 없이도 연결 가능
- **USB 모드 자동 정리** — '파일 전송' 모드면 '충전 전용'으로 되돌림
- **macOS 로컬 네트워크 권한 대응** — 네이티브 앱이 권한 요청 창을 정상적으로 띄움
- **📷 사진 바로 맥으로 (macOS, v1.1)** — 미러링 중 폰으로 찍은 사진·스크린샷과 **카톡으로 받은 사진·영상**(카톡·인스타 등이 저장한 이미지 포함)이 몇 초 만에 `~/Pictures/BAEKCO Galaxy/날짜/`로 자동 복사. 1장이면 클립보드에도 들어가 바로 ⌘V. 메뉴(사진) 또는 Dock 우클릭: 새 사진 가져오기(⌘I) · 오늘 사진 모두(⇧⌘I) · 최근 20개 · 폴더 열기(⌘O) · 자동 가져오기 켜기/끄기. 맥 → 폰은 파일을 미러링 창에 끌어다 놓으면 폰 `Download` 폴더로
- **Dock / 작업 표시줄 고정** 가능한 앱 아이콘, 첫 실행 안내, 정보(About) 창
- 엔진은 개발자들이 애용하는 [scrcpy](https://github.com/Genymobile/scrcpy) — 빠르고 지연이 적음

## 📦 설치

### macOS (13+, Apple Silicon · Intel)
```bash
brew install scrcpy
```
```bash
brew install --cask android-platform-tools
```
1. [macOS zip](https://github.com/sunyulbaek/BAEKCO-Galaxy-Mirroring/releases/latest/download/BAEKCO-Galaxy-Mirroring-macOS.zip) 압축 해제 → **응용 프로그램**으로 이동
2. 처음엔 앱 **우클릭 → 열기** ("확인되지 않은 개발자" 경고 대응)
3. 실행 중 Dock 아이콘 우클릭 → **옵션 → Dock에 유지**

### Windows (10 · 11)
1. [Windows zip](https://github.com/sunyulbaek/BAEKCO-Galaxy-Mirroring/releases/latest/download/BAEKCO-Galaxy-Mirroring-Windows.zip) 압축 해제
2. `Install.bat` 더블클릭 → 바탕화면·시작 메뉴 아이콘 생성 ("PC 보호" 창 → 추가 정보 → 실행)
3. 첫 실행 시 scrcpy(공식 릴리스)를 자동으로 내려받음
4. 폰이 인식되지 않으면 [삼성 USB 드라이버](https://developer.samsung.com/android-usb-driver) 설치

## 🚀 처음 한 번만 — 폰 설정
1. 설정 → 휴대전화 정보 → 소프트웨어 정보 → **빌드번호 7번 탭**
2. 개발자 옵션 → **USB 디버깅** 켜기
3. 케이블로 연결 → **[USB 디버깅 허용] → [항상 허용]** (USB 모드는 **충전 전용** 그대로)
4. PC 권한 허용 — Mac: **로컬 네트워크** · Windows: 방화벽 **개인 네트워크**
5. 미러링 창이 뜨면 케이블을 뽑아도 됩니다 🎉

자세한 사용법과 문제 해결은 👉 **[홈페이지](https://sunyulbaek.github.io/BAEKCO-Galaxy-Mirroring/)**

## 🧱 구조
```
macos/main.swift      macOS 앱 (Dock·About·로컬 네트워크 권한 → 연결 스크립트 실행)
macos/mirror.sh       macOS 연결 로직 (저장 IP → Wi-Fi 탐색 → mDNS → USB 전환 → 페어링)
windows/Mirror.ps1    Windows 연결 로직 (scrcpy 자동 설치 포함)
windows/Install.ps1   Windows 바로가기 설치
docs/                 GitHub Pages 홈페이지
scripts/make_icon.py  앱 아이콘 생성기
build.sh              macOS .app + 배포용 zip 빌드
```

## 🔒 보안 팁
미러링을 쓰지 않을 땐 폰의 **USB 디버깅 / 무선 디버깅을 꺼 두세요.** 공용 Wi-Fi 사용은 권장하지 않습니다.

## 📄 License
MIT © 2027 **BAEKCODE (백코드)** · Developed by **Sunyul Baek**

Powered by [scrcpy](https://github.com/Genymobile/scrcpy) (Apache-2.0) · Android Platform Tools.
Galaxy는 Samsung Electronics의 상표이며, 본 프로젝트는 삼성과 무관한 개인 프로젝트입니다.
