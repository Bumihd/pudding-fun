// Pudding Fun: kleiner Desktop-Helper ohne Python.
//
// Schreibt alle 500 ms eine JSON-Zeile auf stdout, die der Hund (Godot) liest:
//   {"type":"desktop","platforms":[{"id","x1","x2","y","wx","ww"}]}   sichtbare Fenster-Oberkanten
//   {"type":"front","bundle":"com.apple.Safari"}                     aktive App (Fokus zurückgeben)
//   {"type":"break_reminder"}                                        nach langer Arbeit ohne Pause
//
// Liest nur Position und Größe der Fenster (keine Titel, keine Inhalte, keine Berechtigung nötig).
// Beendet sich selbst, sobald der Hund weg ist (stdin geschlossen).
//
//   swiftc -O helper/desktop.swift -o helper/pudding-desktop
//   helper/pudding-desktop [--break-after 90] [--pause 5] [--repeat 30]

import Cocoa
import CoreGraphics

setvbuf(stdout, nil, _IOLBF, 0)

let minW = 80.0, minH = 40.0, minSegment = 24.0

func arg(_ name: String, _ fallback: Double) -> Double {
    let a = CommandLine.arguments
    if let i = a.firstIndex(of: name), i + 1 < a.count, let v = Double(a[i + 1]) { return v }
    return fallback
}

// Nebenaufgabe für install_launcher.sh: PNG pixelig vergrößert als Finder-Symbol setzen.
//   pudding-desktop --set-icon <bild.png> <datei>
if let i = CommandLine.arguments.firstIndex(of: "--set-icon"), CommandLine.arguments.count > i + 2 {
    let src = CommandLine.arguments[i + 1], dest = CommandLine.arguments[i + 2]
    guard let img = NSImage(contentsOfFile: src) else { exit(1) }
    let big = NSImage(size: NSSize(width: 512, height: 512))
    big.lockFocus()
    NSGraphicsContext.current?.imageInterpolation = .none
    img.draw(in: NSRect(x: 0, y: 0, width: 512, height: 512))
    big.unlockFocus()
    exit(NSWorkspace.shared.setIcon(big, forFile: dest, options: []) ? 0 : 1)
}

let breakAfter = arg("--break-after", 90) * 60   // 0 = aus
let pauseLen = arg("--pause", 5) * 60
let repeatEvery = arg("--repeat", 30) * 60

func emit(_ obj: [String: Any]) {
    if let data = try? JSONSerialization.data(withJSONObject: obj), let s = String(data: data, encoding: .utf8) {
        print(s)
    }
}

struct Win { let id: Int; let x, y, w, h: Double }

func screenInfo() -> (screen: CGRect, visible: CGRect)? {
    guard let main = NSScreen.screens.first else { return nil }
    let f = main.frame, v = main.visibleFrame, h = f.height
    // Cocoa zählt y von unten, CG von oben
    return (CGRect(x: f.minX, y: 0, width: f.width, height: h),
            CGRect(x: v.minX, y: h - (v.minY + v.height), width: v.width, height: v.height))
}

func listWindows() -> [Win] {
    let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
    guard let raw = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { return [] }
    var out: [Win] = []
    for w in raw {
        let layer = w[kCGWindowLayer as String] as? Int ?? 0
        let alpha = w[kCGWindowAlpha as String] as? Double ?? 1
        let owner = w[kCGWindowOwnerName as String] as? String ?? ""
        if layer != 0 || alpha < 0.1 || owner == "Godot" { continue }
        guard let bd = w[kCGWindowBounds as String] as? NSDictionary,
              let b = CGRect(dictionaryRepresentation: bd as CFDictionary) else { continue }
        if b.width < minW || b.height < minH { continue }
        out.append(Win(id: w[kCGWindowNumber as String] as? Int ?? 0,
                       x: b.minX, y: b.minY, w: b.width, h: b.height))
    }
    return out   // vorderstes zuerst
}

func subtract(_ segs: [(Double, Double)], _ a: Double, _ b: Double) -> [(Double, Double)] {
    var out: [(Double, Double)] = []
    for (s, e) in segs {
        if b <= s || a >= e { out.append((s, e)); continue }
        if a > s { out.append((s, a)) }
        if b < e { out.append((b, e)) }
    }
    return out
}

func platforms() -> [[String: Any]] {
    guard let (screen, visible) = screenInfo() else { return [] }
    let wins = listWindows()
    let topLimit = visible.minY + 34, bottomLimit = visible.maxY - 8
    var result: [[String: Any]] = []
    for (i, win) in wins.enumerated() {
        if win.y < topLimit || win.y > bottomLimit { continue }
        var segs = [(max(screen.minX, win.x), min(screen.maxX, win.x + win.w))]
        for front in wins[..<i] where front.y <= win.y && win.y < front.y + front.h {
            segs = subtract(segs, front.x, front.x + front.w)
        }
        for (s, e) in segs where e - s >= minSegment {
            result.append(["id": win.id, "x1": s, "x2": e, "y": win.y, "wx": win.x, "ww": win.w])
        }
    }
    return result
}

// Hund weg (stdin zu) -> Helper beenden
Thread.detachNewThread {
    while readLine() != nil {}
    exit(0)
}

var lastFront = ""
var workStart = Date()
var lastReminder: Date? = nil

Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
    emit(["type": "desktop", "platforms": platforms()])

    if let app = NSWorkspace.shared.frontmostApplication, let bid = app.bundleIdentifier,
       !bid.hasPrefix("org.godotengine"), app.localizedName != "Godot", bid != lastFront {
        lastFront = bid
        emit(["type": "front", "bundle": bid])
    }

    if breakAfter > 0 {
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        let now = Date()
        if idle >= pauseLen {
            workStart = now          // Pause gemacht
            lastReminder = nil
        } else if now.timeIntervalSince(workStart) >= breakAfter,
                  lastReminder == nil || now.timeIntervalSince(lastReminder!) >= repeatEvery {
            lastReminder = now
            emit(["type": "break_reminder"])
        }
    }
}
RunLoop.main.run()
