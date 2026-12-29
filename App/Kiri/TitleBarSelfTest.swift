#if DEBUG || KIRI_SELFTEST
import AppKit
import KiriKit

/// `-KiriTitleBarTest YES` and part of `-KiriBehaviorTest`. The setting
/// for a double-click applies to this launch only.
extension SelfTest {
    /// A real full-screen transition would bring the test app to the front.
    private static func checkFullScreenToolbar(_ window: NSWindow) {
        let other = DocumentWindow.makeWindow()
        defer { other.closeEmpty() }
        let otherToolbar = other.toolbar
        let center = NotificationCenter.default
        report(window.toolbar?.isVisible == true, "the window starts with a visible toolbar")
        center.post(name: NSWindow.didEnterFullScreenNotification, object: window)
        report(window.toolbar == nil, "full screen removes the empty toolbar above the tabs")
        report(other.toolbar === otherToolbar && otherToolbar?.isVisible == true, "the other window keeps its toolbar")
        center.post(name: NSWindow.didExitFullScreenNotification, object: window)
        report(window.toolbar?.isVisible == true && window.toolbarStyle == .unified && window.titlebarAppearsTransparent,
               "leaving full screen restores the tall transparent title bar")
    }

    static func titleBarStage(_ window: NSWindow) async {
        checkFullScreenToolbar(window)
        guard window.occlusionState.contains(.visible), let screen = window.screen else {
            print("SELFTEST SKIP a double-click on the top bar (the window is covered or the screen locked: SwiftUI isn't updating it)")
            fflush(stdout)
            return
        }
        let given = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)[TitleBarAction.key] as? String
        let start = window.frame
        defer {
            setArgument(TitleBarAction.key, given)
            window.setFrame(start, display: true)
        }
        func wait(_ seconds: Double = 3, until done: () -> Bool) async -> Bool {
            let clock = ContinuousClock()
            let begin = clock.now
            while clock.now - begin < .seconds(seconds) {
                if done() { return true }
                try? await Task.sleep(for: .milliseconds(20))
            }
            return done()
        }
        /// Clicks between the traffic lights and the first button, where
        /// the top bar is empty at any width (posted to this app only).
        func click(_ count: Int) async {
            for number in 1...count {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    if let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: 86, y: window.frame.height - 26), modifierFlags: [],
                                                  timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                  context: nil, eventNumber: 0, clickCount: number,
                                                  pressure: type == .leftMouseDown ? 1 : 0) {
                        NSApp.postEvent(e, atStart: false)
                    }
                }
            }
            // Longer than a double-click may take, so the next one is its own.
            try? await Task.sleep(for: .seconds(NSEvent.doubleClickInterval + 0.3))
        }
        func size() -> String { "\(Int(window.frame.width)) × \(Int(window.frame.height))" }
        func isBig() -> Bool {
            window.frame.width >= screen.visibleFrame.width * 0.9 && window.frame.height >= screen.visibleFrame.height * 0.9
        }

        // The size to come back to, smaller than any screen.
        var small = start
        small.size = NSSize(width: 700, height: 480)
        window.setFrame(small, display: true)
        for (setting, name) in [("Maximize", "zooms"), ("Fill", "fills the screen with")] {
            setArgument(TitleBarAction.key, setting)
            await click(1)
            report(window.frame == small, "one click on the top bar changes nothing (\(setting), \(size()))")
            await click(2)
            report(await wait(until: isBig), "a double-click on the top bar \(name) the window (\(size()))")
            await click(2)
            if setting == "Fill" {
                // macOS does the same with the title bar of any window.
                report(isBig(), "another one leaves it filled (\(size()))")
            } else {
                report(await wait { window.frame == small }, "another one brings its size and place back (\(setting), \(size()))")
            }
            window.setFrame(small, display: true)
        }

        setArgument(TitleBarAction.key, "None")
        await click(2)
        report(window.frame == small && !window.isMiniaturized, "with the setting on Do Nothing it does nothing (\(size()))")

        setArgument(TitleBarAction.key, "Minimize")
        await click(2)
        report(await wait { window.isMiniaturized }, "with the setting on Minimize it minimizes the window")
        window.deminiaturize(nil)
        _ = await wait { !window.isMiniaturized && window.occlusionState.contains(.visible) }
    }
}

#endif
