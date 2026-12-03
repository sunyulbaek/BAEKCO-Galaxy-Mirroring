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

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMenu()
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
        let k = Process()
        k.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        k.arguments = ["-x", "scrcpy"]
        try? k.run(); k.waitUntilExit()
    }

    // Dock 아이콘 클릭 → 미러링 창을 앞으로
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool {
        let a = Process()
        a.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        a.arguments = ["-e", "tell application \"System Events\" to set frontmost of (first process whose name is \"scrcpy\") to true"]
        try? a.run()
        return false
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
        NSApp.mainMenu = main
    }

    // Dock 아이콘 우클릭 메뉴
    func applicationDockMenu(_ s: NSApplication) -> NSMenu? {
        let m = NSMenu()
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
