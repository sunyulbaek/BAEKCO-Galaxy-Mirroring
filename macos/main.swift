// BAEKCO Galaxy Mirroring — macOS app
// © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
//
// 왜 네이티브 앱인가?
//  macOS(15+)는 로컬 네트워크 접근에 앱별 허용이 필요하다. 스크립트/애플릿은 허용 창을 띄우지 못해
//  adb 무선 연결이 'No route to host'로 막힌다. 이 앱이 직접 로컬 네트워크 접속을 시도해 허용 창을 띄우고,
//  하위 프로세스(adb/scrcpy)가 그 권한을 물려받는다.
import AppKit
import Network

let APP_NAME = "BAEKCO Galaxy Mirroring"
let CREDIT = "© 2027 BAEKCODE (백코드) · Developed by Sunyul Baek"
let home = FileManager.default.homeDirectoryForCurrentUser.path

final class AppDelegate: NSObject, NSApplicationDelegate {
    var proc: Process?
    let photoQueue = DispatchQueue(label: "photos")   // 가져오기는 한 번에 하나씩
    var needsReset = true                              // 앱 시작 시점을 '새 사진' 기준점으로
    let photosDir = home + "/Pictures/BAEKCO Galaxy"
    var autoImport: Bool {
        get { UserDefaults.standard.object(forKey: "autoImport") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoImport") }
    }

    var isDuplicate = false

    func applicationDidFinishLaunching(_ n: Notification) {
        // 앱은 1개만: 이미 실행 중이면 그쪽 창을 앞으로 보내고 조용히 종료 (다른 폴더의 복사본 포함)
        let me = NSRunningApplication.current
        if let other = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .first(where: { $0.processIdentifier != me.processIdentifier && !$0.isTerminated }) {
            isDuplicate = true
            other.activate(options: [])
            bringMirrorToFront()
            NSApp.terminate(nil)
            return
        }
        buildMenu()
        startAutoImport()
        DispatchQueue.global().async {
            self.triggerLocalNetworkPermission()
            self.runMirror()
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    // 1) 로컬 네트워크 권한 요청 트리거
    func triggerLocalNetworkPermission() {
        let saved = (try? String(contentsOfFile: home + "/.baekco-mirroring-ip", encoding: .utf8))
        let ip = saved?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "192.168.0.1"
        let sem = DispatchSemaphore(value: 0)
        let c = NWConnection(host: NWEndpoint.Host(ip), port: 5555, using: .tcp)
        c.stateUpdateHandler = { st in
            switch st { case .ready, .failed, .cancelled, .waiting: sem.signal(); default: break }
        }
        c.start(queue: .global())
        _ = sem.wait(timeout: .now() + 3)
        c.cancel()
    }

    // 2) 연결 스크립트 실행 (개발용 오버라이드 경로가 있으면 우선 사용)
    func runMirror() {
        let override = home + "/Library/Application Support/BAEKCO Galaxy Mirroring/mirror.sh"
        let script = FileManager.default.fileExists(atPath: override)
            ? override : Bundle.main.path(forResource: "mirror", ofType: "sh")!
        var env = ProcessInfo.processInfo.environment
        env["APP_ICON"] = Bundle.main.path(forResource: "AppIcon", ofType: "icns") ?? ""
        env["APP_PID"] = String(ProcessInfo.processInfo.processIdentifier)
        env["SCRCPY_ICON_PATH"] = Bundle.main.path(forResource: "window-icon", ofType: "png") ?? ""
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [script]
        p.environment = env
        proc = p
        try? p.run()
        p.waitUntilExit()
    }

    // Dock에서 '종료' → 미러링 창도 함께 닫기
    func applicationWillTerminate(_ n: Notification) {
        if isDuplicate { return }   // 중복 실행이 종료될 때는 기존 창을 건드리지 않음
        // 폰을 찾는 중에 닫아도 연결 스크립트가 남아 나중에 창을 띄우지 않도록 먼저 종료
        if let p = proc, p.isRunning {
            let pid = p.processIdentifier
            kill(pid, SIGSTOP)  // 안내 창이 닫혀도 스크립트가 다음 단계로 넘어가지 않게
            let d = Process()   // 떠 있던 안내 창도 함께 닫기
            d.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
            d.arguments = ["-P", String(pid), "-x", "osascript"]
            try? d.run(); d.waitUntilExit()
            p.terminate(); kill(pid, SIGCONT)
        }
        let k = Process()
        k.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        k.arguments = ["-f", "scrcpy .*--window-title BAEKCO Galaxy Mirroring"]
        try? k.run(); k.waitUntilExit()
    }

    // Dock 아이콘 클릭 → 미러링 창을 앞으로
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool {
        bringMirrorToFront()
        return false
    }

    func bringMirrorToFront() {
        let a = Process()
        a.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        a.arguments = ["-e", "tell application \"System Events\" to set frontmost of (first process whose name is \"scrcpy\") to true"]
        try? a.run()
    }

    // ── 사진 가져오기 (폰 → 맥) ──────────────────────────────
    func script(_ name: String) -> String {
        let override = home + "/Library/Application Support/BAEKCO Galaxy Mirroring/\(name).sh"
        return FileManager.default.fileExists(atPath: override)
            ? override : Bundle.main.path(forResource: name, ofType: "sh")!
    }

    /// photos.sh 실행 → (가져온 개수, 마지막 파일). 폰이 없으면 nil
    func runPhotos(_ args: [String]) -> (Int, String)? {
        let p = Process(); let out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [script("photos")] + args
        p.standardOutput = out; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        let lines = (String(data: data, encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
        guard let first = lines.first, let n = Int(first) else { return nil }
        return (n, lines.count > 1 ? lines[1] : "")
    }

    func notify(_ text: String) {
        let a = Process()
        a.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        a.arguments = ["-e", "display notification \"\(text)\" with title \"\(APP_NAME)\" sound name \"Pop\""]
        try? a.run()
    }

    func describe(_ n: Int) -> String {
        n == 1 ? "사진 1장을 맥으로 가져왔어요 — 클립보드에 복사됨 (⌘V로 바로 붙여넣기)"
               : "\(n)개를 맥으로 가져왔어요 → 사진 › BAEKCO Galaxy"
    }

    // 자동 가져오기: 미러링 중 폰에서 찍은 사진·스크린샷이 몇 초 안에 맥으로
    func startAutoImport() {
        Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { _ in
            guard self.autoImport else { return }
            self.photoQueue.async {
                if self.needsReset {
                    if self.runPhotos(["reset"]) != nil { self.needsReset = false }
                    return
                }
                if let (n, _) = self.runPhotos(["new"]), n > 0 { self.notify(self.describe(n)) }
            }
        }
    }

    func manualImport(_ args: [String]) {
        photoQueue.async {
            guard let (n, last) = self.runPhotos(args) else {
                DispatchQueue.main.async { self.alert("폰이 연결되어 있지 않아요.\n먼저 미러링을 연결해 주세요.") }
                return
            }
            if n == 0 { self.notify("새로 가져올 사진이 없어요 (이미 가져온 사진은 건너뜀)"); return }
            self.notify(self.describe(n))
            DispatchQueue.main.async {
                if !last.isEmpty { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: last)]) }
            }
        }
    }

    func alert(_ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = APP_NAME; a.informativeText = text; a.runModal()
    }

    @objc func importNew()    { manualImport(["new"]) }
    @objc func importToday()  { manualImport(["today"]) }
    @objc func importRecent() { manualImport(["recent", "20"]) }
    @objc func openPhotos() {
        try? FileManager.default.createDirectory(atPath: photosDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: photosDir))
    }
    @objc func toggleAuto() {
        autoImport.toggle()
        if autoImport { needsReset = true }   // 다시 켜면 그 시점부터 새로 찍은 것만
        buildMenu()
    }

    func photoMenu() -> NSMenu {
        let m = NSMenu(title: "사진")
        let auto = NSMenuItem(title: "자동 가져오기 (새 사진·스크린샷·카톡 사진)", action: #selector(toggleAuto), keyEquivalent: "")
        auto.state = autoImport ? .on : .off
        m.addItem(auto)
        m.addItem(.separator())
        m.addItem(withTitle: "새 사진 지금 가져오기", action: #selector(importNew), keyEquivalent: "i")
        m.addItem(withTitle: "오늘 찍은 사진 모두 가져오기", action: #selector(importToday), keyEquivalent: "I")
        m.addItem(withTitle: "최근 20개 가져오기", action: #selector(importRecent), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "가져온 사진 폴더 열기", action: #selector(openPhotos), keyEquivalent: "o")
        let tip = NSMenuItem(title: "맥 → 폰: 파일을 미러링 창에 끌어다 놓기 (폰 Download 폴더)", action: nil, keyEquivalent: "")
        tip.isEnabled = false; m.addItem(tip)
        return m
    }

    @objc func showAbout() {
        let credits = NSAttributedString(
            string: "갤럭시 폰을 맥에서 — 더블클릭 한 번으로, 케이블 없이.\n\nPowered by scrcpy · Android Platform Tools\n\(CREDIT)",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .applicationName: APP_NAME])
    }

    @objc func openSite() {
        NSWorkspace.shared.open(URL(string: "https://sunyulbaek.github.io/BAEKCO-Galaxy-Mirroring/")!)
    }

    @objc func openLog() {
        NSWorkspace.shared.open(URL(fileURLWithPath: home + "/Library/Logs/BAEKCO-Galaxy-Mirroring.log"))
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let m = NSMenu()
        m.addItem(withTitle: "\(APP_NAME) 정보", action: #selector(showAbout), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "홈페이지 · 사용 설명서", action: #selector(openSite), keyEquivalent: "")
        m.addItem(withTitle: "로그 보기", action: #selector(openLog), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "\(APP_NAME) 종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = m
        let photoItem = NSMenuItem(); photoItem.submenu = photoMenu(); main.addItem(photoItem)
        NSApp.mainMenu = main
    }

    // Dock 아이콘 우클릭 메뉴
    func applicationDockMenu(_ s: NSApplication) -> NSMenu? {
        let m = NSMenu()
        for item in photoMenu().items { m.addItem(item.copy() as! NSMenuItem) }
        m.addItem(.separator())
        m.addItem(withTitle: "정보 (About)", action: #selector(showAbout), keyEquivalent: "")
        m.addItem(withTitle: "사용 설명서", action: #selector(openSite), keyEquivalent: "")
        return m
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)   // Dock에 표시 → 'Dock에 유지' 가능
app.run()
