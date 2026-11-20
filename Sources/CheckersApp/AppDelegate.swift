import AppKit
import SceneKit
import CheckersEngine
import CheckersUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var coordinator: GameCoordinator!

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMainMenu()

        let view = GameView(frame: NSRect(x: 0, y: 0, width: 1200, height: 860))
        let director = SceneDirector(view: view)
        view.director = director

        window = NSWindow(contentRect: view.frame,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Checkers"
        window.contentView = view
        window.contentMinSize = NSSize(width: 720, height: 600)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)

        coordinator = GameCoordinator(director: director)
        coordinator.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func buildMainMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Checkers", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
    }
}

/// App-level navigation between the menu and game scenes.
final class GameCoordinator {
    private let director: SceneDirector
    private var difficulty: Difficulty = .medium

    init(director: SceneDirector) {
        self.director = director
    }

    func start() {
        showMenu(animated: false)
    }

    private func showMenu(animated: Bool = true) {
        let menu = MenuScene(difficulty: difficulty)
        menu.onPlay = { [weak self] difficulty in
            self?.difficulty = difficulty
            self?.startGame()
        }
        menu.onQuit = { NSApp.terminate(nil) }
        director.present(menu, transitionDuration: animated ? 0.5 : 0)
    }

    private func startGame() {
        let game = GameScene(difficulty: difficulty)
        game.onMenu = { [weak self] in self?.showMenu() }
        director.present(game)
    }
}

/// SCNView that forwards mouse input to the scene director.
final class GameView: SCNView {
    var director: SceneDirector?
    private var trackingArea: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    // A press becomes a click on release unless the pointer moved far enough to count as a drag.
    private var pressLocation: CGPoint?
    private var lastDragLocation: CGPoint = .zero
    private var isDragging = false
    private let dragThreshold: CGFloat = 4

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        pressLocation = point
        lastDragLocation = point
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressLocation, let director, director.acceptsDrag else { return }
        let point = convert(event.locationInWindow, from: nil)
        if !isDragging && hypot(point.x - start.x, point.y - start.y) > dragThreshold {
            isDragging = true
            NSCursor.closedHand.set()
        }
        guard isDragging else { return }
        director.handleDrag(dx: point.x - lastDragLocation.x, dy: point.y - lastDragLocation.y)
        lastDragLocation = point
    }

    override func mouseUp(with event: NSEvent) {
        defer { pressLocation = nil; isDragging = false }
        if isDragging {
            NSCursor.arrow.set()
        } else if let start = pressLocation {
            director?.handleClick(at: start)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 8
        director?.handleZoom(by: 1 - delta * 0.005)
    }

    override func magnify(with event: NSEvent) {
        director?.handleZoom(by: 1 - event.magnification)
    }

    override func mouseMoved(with event: NSEvent) {
        let overButton = director?.handlePointerMoved(to: convert(event.locationInWindow, from: nil)) ?? false
        (overButton ? NSCursor.pointingHand : NSCursor.arrow).set()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        director?.viewDidResize()
    }
}
