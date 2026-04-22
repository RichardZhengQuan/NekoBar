import AppKit

@MainActor
final class StatusPetController: NSObject, StatusMenuControllerDelegate {
    private enum DefaultsKey {
        static let selectedPet = "selectedPet"
    }

    private let statusItem: NSStatusItem
    private let loginItemService: LoginItemService
    private let defaults: UserDefaults
    private let petRenderer = DigitalCatRenderer()

    private var menuController: StatusMenuController!
    private var selectedPet: MenuBarPet
    private var overlapState: DigitalCatOverlapState = .clear
    private var activePose: DigitalCatPose = .idle
    private var stageAnchorPosition = DigitalCatRenderer.stageTravelWidth / 2
    private var stagePosition = DigitalCatRenderer.stageTravelWidth / 2
    private var facingRight = true
    private var animationFrame = 0
    private var poseFrame = 0
    private var poseFrameBase = 0
    private var poseTicksRemaining = 0
    private var blinkCooldownTicks = 18
    private var earTwitchCooldownTicks = 36
    private var tailFlickCooldownTicks = 30
    private var motionCooldownTicks = 72
    private var cursorLookCooldownTicks = 0
    private var reduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    private var animationTimer: Timer?
    private var screenObserver: NSObjectProtocol?
    private var accessibilityObserver: NSObjectProtocol?
    private var buttonAppearanceObservation: NSKeyValueObservation?
    private var appAppearanceObservation: NSKeyValueObservation?

    init(loginItemService: LoginItemService, defaults: UserDefaults = .standard) {
        self.loginItemService = loginItemService
        self.defaults = defaults
        self.selectedPet = Self.storedPet(in: defaults)
        self.statusItem = NSStatusBar.system.statusItem(withLength: DigitalCatRenderer.stageSize.width)

        super.init()

        resetStageAnchor(for: selectedPet)
        menuController = StatusMenuController(
            delegate: self,
            launchAtLoginAvailable: loginItemService.isSupported
        )

        configureStatusItem()
        updateAnimationTimer()
        refreshPoseAndImage()
        observeScreenChanges()
        observeAccessibilityChanges()
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let accessibilityObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(accessibilityObserver)
        }
        animationTimer?.invalidate()
        buttonAppearanceObservation?.invalidate()
        appAppearanceObservation?.invalidate()
    }

    func statusMenuControllerWillOpenMenu(_ controller: StatusMenuController) {
        triggerClickReaction()
        menuController.update(
            selectedPet: selectedPet,
            launchAtLoginEnabled: loginItemService.isEnabled
        )
    }

    func statusMenuController(_ controller: StatusMenuController, didSelectPet pet: MenuBarPet) {
        guard pet != selectedPet else {
            menuController.update(
                selectedPet: selectedPet,
                launchAtLoginEnabled: loginItemService.isEnabled
            )
            return
        }

        selectedPet = pet
        defaults.set(pet.rawValue, forKey: DefaultsKey.selectedPet)
        resetBehavior()
        resetStageAnchor(for: pet)
        facingRight = true
        startBehavior(reduceMotionEnabled ? .alert : .bounce, duration: reduceMotionEnabled ? 2 : 5)
        updateButtonImage()
        menuController.update(
            selectedPet: selectedPet,
            launchAtLoginEnabled: loginItemService.isEnabled
        )
    }

    func statusMenuControllerDidRequestAbout(_ controller: StatusMenuController) {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    func statusMenuController(
        _ controller: StatusMenuController,
        didSetLaunchAtLogin enabled: Bool
    ) {
        do {
            try loginItemService.setEnabled(enabled)
            menuController.update(
                selectedPet: selectedPet,
                launchAtLoginEnabled: loginItemService.isEnabled
            )
        } catch {
            showError(error)
        }
    }

    func statusMenuControllerDidRequestQuit(_ controller: StatusMenuController) {
        NSApp.terminate(nil)
    }

    private func configureStatusItem() {
        statusItem.autosaveName = "com.nekobar.pet"
        statusItem.behavior = [.removalAllowed, .terminationOnRemoval]
        statusItem.length = DigitalCatRenderer.stageSize.width
        statusItem.menu = menuController.menu

        guard let button = statusItem.button else {
            return
        }

        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.isBordered = false
        button.toolTip = "NekoBar pet stage"
        button.setAccessibilityLabel("NekoBar menu bar pet stage")

        observeAppearanceChanges(for: button)
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshPoseAndImage()
            }
        }
    }

    private func observeAccessibilityChanges() {
        accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleAccessibilityDisplayOptionsChanged()
            }
        }
    }

    private func observeAppearanceChanges(for button: NSStatusBarButton) {
        buttonAppearanceObservation = button.observe(
            \.effectiveAppearance,
            options: [.initial, .new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.updateButtonImage()
            }
        }

        appAppearanceObservation = NSApp.observe(
            \.effectiveAppearance,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.updateButtonImage()
            }
        }
    }

    private func handleAccessibilityDisplayOptionsChanged() {
        reduceMotionEnabled = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        resetBehavior()
        updateAnimationTimer()
        refreshPoseAndImage()
    }

    private func refreshPoseAndImage() {
        overlapState = detectedOverlapState()
        updateButtonImage()
    }

    private func updateButtonImage() {
        guard let button = statusItem.button else {
            return
        }

        let colorMode = MenuBarCatAppearanceResolver.colorMode(for: button)
        button.image = petRenderer.image(
            pet: selectedPet,
            pose: activePose,
            overlapState: overlapState,
            colorMode: colorMode,
            animationFrame: currentPoseFrame,
            stageOffset: stagePosition,
            facingRight: facingRight
        )
    }

    private static func storedPet(in defaults: UserDefaults) -> MenuBarPet {
        guard
            let rawValue = defaults.string(forKey: DefaultsKey.selectedPet),
            let pet = MenuBarPet(rawValue: rawValue)
        else {
            return .cat
        }

        return pet
    }

    private func updateAnimationTimer() {
        animationTimer?.invalidate()
        animationTimer = nil

        let interval = reduceMotionEnabled ? 0.36 : 0.12
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.advanceAnimationFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    private func advanceAnimationFrame() {
        animationFrame = (animationFrame + 1) % 360
        overlapState = detectedOverlapState()
        advanceBehavior()
        updateButtonImage()
    }

    private var currentPoseFrame: Int {
        activePose == .idle ? poseFrameBase + poseFrame : poseFrame
    }

    private func advanceBehavior() {
        if poseTicksRemaining > 0 {
            poseTicksRemaining -= 1
            poseFrame += 1
            updateStageNudgeForCurrentBehavior()

            if poseTicksRemaining == 0 {
                resetBehavior()
            }
            return
        }

        if cursorLookCooldownTicks > 0 {
            cursorLookCooldownTicks -= 1
        }

        decrementIdleCooldowns()

        if startCursorLookIfNeeded() {
            return
        }

        if blinkCooldownTicks == 0 {
            startIdleMicroAction(frameBase: 7, duration: 1)
            blinkCooldownTicks = nextBlinkCooldown()
            return
        }

        if earTwitchCooldownTicks == 0 {
            startIdleMicroAction(frameBase: Bool.random() ? 2 : 11, duration: 2)
            earTwitchCooldownTicks = nextEarTwitchCooldown()
            return
        }

        if tailFlickCooldownTicks == 0 {
            startIdleMicroAction(frameBase: 1, duration: 4)
            tailFlickCooldownTicks = nextTailFlickCooldown()
            return
        }

        if motionCooldownTicks == 0 {
            startRandomSurpriseBehavior()
            motionCooldownTicks = nextMotionCooldown()
            return
        }

        resetBehavior()
    }

    private func triggerClickReaction() {
        startBehavior(
            reduceMotionEnabled ? .alert : .bounce,
            duration: reduceMotionEnabled ? 2 : 5
        )
        refreshPoseAndImage()
    }

    private func startCursorLookIfNeeded() -> Bool {
        guard cursorLookCooldownTicks == 0, let buttonFrame = statusButtonFrameInScreen() else {
            return false
        }

        let mouseLocation = NSEvent.mouseLocation
        let attentionFrame = buttonFrame.insetBy(dx: -90, dy: -48)
        guard attentionFrame.contains(mouseLocation) else {
            return false
        }

        let distanceFromCenter = mouseLocation.x - buttonFrame.midX
        let pose: DigitalCatPose
        if abs(distanceFromCenter) < 7 {
            pose = .alert
        } else {
            pose = distanceFromCenter < 0 ? .lookLeft : .lookRight
        }

        startBehavior(pose, duration: reduceMotionEnabled ? 2 : 3)
        cursorLookCooldownTicks = reduceMotionEnabled ? 8 : 10
        return true
    }

    private func startRandomSurpriseBehavior() {
        let choices: [(pose: DigitalCatPose, duration: Int)]
        if reduceMotionEnabled {
            choices = [
                (.lookLeft, 2),
                (.lookRight, 2),
                (.alert, 2),
                (.stretch, 3)
            ]
        } else {
            choices = [
                (.lookLeft, 3),
                (.lookRight, 3),
                (.alert, 3),
                (.hop, 4),
                (.bounce, 5),
                (.stretch, 5)
            ]
        }

        let petChoices = selectedPet.surpriseBehaviors(reduceMotionEnabled: reduceMotionEnabled)
        guard let behavior = (petChoices.isEmpty ? choices : petChoices).randomElement() else {
            activePose = .idle
            return
        }

        startBehavior(behavior.pose, duration: behavior.duration)
    }

    private func startBehavior(_ pose: DigitalCatPose, duration: Int, frameBase: Int = 0) {
        activePose = pose
        if pose == .lookLeft {
            facingRight = false
        } else if pose == .lookRight {
            facingRight = true
        }
        poseFrame = 0
        poseFrameBase = frameBase
        poseTicksRemaining = max(duration, 1)
        updateStageNudgeForCurrentBehavior()
    }

    private func startIdleMicroAction(frameBase: Int, duration: Int) {
        startBehavior(.idle, duration: duration, frameBase: frameBase)
    }

    private func updateStageNudgeForCurrentBehavior() {
        let direction: CGFloat = facingRight ? 1 : -1
        let nudge: CGFloat
        switch activePose {
        case .hop:
            nudge = poseFrame == 1 || poseFrame == 2 ? 2 : 0
        case .bounce:
            nudge = poseFrame == 1 || poseFrame == 2 ? 1 : 0
        case .stretch:
            nudge = -1 * direction
        case .alert:
            nudge = 0
        case .lookLeft, .lookRight:
            nudge = 0
        case .idle:
            nudge = 0
        }

        let maxPosition = DigitalCatRenderer.stageTravelWidth
        stagePosition = min(max(stageAnchorPosition + (nudge * direction), 0), maxPosition)
    }

    private func resetStageAnchor(for pet: MenuBarPet) {
        stageAnchorPosition = pet.initialStagePosition
        stagePosition = stageAnchorPosition
    }

    private func resetBehavior() {
        activePose = .idle
        poseFrame = 0
        poseFrameBase = 0
        poseTicksRemaining = 0
        stagePosition = stageAnchorPosition
    }

    private func decrementIdleCooldowns() {
        blinkCooldownTicks = max(0, blinkCooldownTicks - 1)
        earTwitchCooldownTicks = max(0, earTwitchCooldownTicks - 1)
        tailFlickCooldownTicks = max(0, tailFlickCooldownTicks - 1)
        motionCooldownTicks = max(0, motionCooldownTicks - 1)
    }

    private func nextBlinkCooldown() -> Int {
        reduceMotionEnabled ? Int.random(in: 9...20) : Int.random(in: 16...42)
    }

    private func nextEarTwitchCooldown() -> Int {
        reduceMotionEnabled ? Int.random(in: 20...44) : Int.random(in: 28...68)
    }

    private func nextTailFlickCooldown() -> Int {
        reduceMotionEnabled ? Int.random(in: 22...52) : Int.random(in: 24...64)
    }

    private func nextMotionCooldown() -> Int {
        reduceMotionEnabled ? Int.random(in: 38...86) : Int.random(in: 46...116)
    }

    private func showError(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert(error: error)
        alert.messageText = "NekoBar could not update Launch at Login."
        alert.runModal()
    }

    private func detectedOverlapState() -> DigitalCatOverlapState {
        guard
            let buttonFrame = statusButtonFrameInScreen(),
            let notchColumnFrame = notchColumnFrame(for: buttonFrame)
        else {
            return .clear
        }

        let overlapFrame = buttonFrame.intersection(notchColumnFrame)
        guard !overlapFrame.isNull, overlapFrame.width > 0 else {
            return .clear
        }

        let comparisonWidth = min(buttonFrame.width, notchColumnFrame.width)
        guard comparisonWidth > 0 else {
            return .partial
        }

        return (overlapFrame.width / comparisonWidth) >= 0.85 ? .full : .partial
    }

    private func statusButtonFrameInScreen() -> CGRect? {
        guard let button = statusItem.button, let window = button.window else {
            return nil
        }

        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func notchColumnFrame(for buttonFrame: CGRect) -> CGRect? {
        guard
            let screen = NSScreen.screens.first(where: { $0.frame.contains(buttonFrame.midPoint) }),
            screen.safeAreaInsets.top > 0,
            let leftArea = screen.auxiliaryTopLeftArea,
            let rightArea = screen.auxiliaryTopRightArea
        else {
            return nil
        }

        let notchWidth = rightArea.minX - leftArea.maxX
        guard notchWidth.isFinite, notchWidth > 0 else {
            return nil
        }

        return CGRect(
            x: leftArea.maxX,
            y: screen.frame.minY,
            width: notchWidth,
            height: screen.frame.height
        )
    }
}

private extension MenuBarPet {
    var initialStagePosition: CGFloat {
        switch self {
        case .bird, .duck, .owl:
            return 8
        case .bear, .panda, .hamster:
            return DigitalCatRenderer.stageTravelWidth / 2
        case .rabbit, .deer:
            return 4
        default:
            return 12
        }
    }

    var stageSpeed: CGFloat {
        switch self {
        case .bird:
            return 1.45
        case .rabbit, .deer:
            return 1.25
        case .dog, .shiba, .corgi:
            return 1.05
        case .fox, .redPanda, .otter:
            return 0.9
        case .duck:
            return 0.75
        case .cat:
            return 0.7
        case .owl, .hamster:
            return 0.52
        case .bear, .panda:
            return 0.36
        }
    }

    var activeMotionMultiplier: CGFloat {
        switch self {
        case .bird, .rabbit, .deer:
            return 1.8
        case .dog, .shiba, .corgi, .fox, .redPanda:
            return 1.45
        case .otter, .duck:
            return 1.2
        case .bear, .panda, .hamster, .owl:
            return 0.9
        case .cat:
            return 1.25
        }
    }

    var pausesOften: Bool {
        switch self {
        case .bear, .panda, .hamster, .owl:
            return true
        default:
            return false
        }
    }

    var randomTurnInterval: Int {
        switch self {
        case .bird, .rabbit:
            return 24
        case .dog, .shiba, .corgi, .fox:
            return 36
        case .bear, .panda, .owl:
            return 86
        default:
            return 58
        }
    }

    func surpriseBehaviors(reduceMotionEnabled: Bool) -> [(pose: DigitalCatPose, duration: Int)] {
        if reduceMotionEnabled {
            switch self {
            case .bear, .panda, .hamster, .owl:
                return [(.lookLeft, 3), (.lookRight, 3), (.stretch, 6)]
            case .bird, .rabbit, .deer:
                return [(.lookLeft, 3), (.lookRight, 3), (.alert, 3), (.hop, 3)]
            default:
                return [(.lookLeft, 3), (.lookRight, 3), (.alert, 3)]
            }
        }

        switch self {
        case .bird:
            return [(.hop, 7), (.bounce, 6), (.lookLeft, 4), (.lookRight, 4), (.alert, 5)]
        case .rabbit, .deer:
            return [(.hop, 8), (.hop, 7), (.lookLeft, 4), (.lookRight, 4), (.alert, 5)]
        case .dog, .shiba, .corgi:
            return [(.bounce, 8), (.hop, 7), (.lookLeft, 4), (.lookRight, 4), (.alert, 5)]
        case .bear, .panda, .hamster:
            return [(.stretch, 9), (.lookLeft, 4), (.lookRight, 4), (.alert, 5)]
        case .owl:
            return [(.alert, 6), (.lookLeft, 4), (.lookRight, 4), (.stretch, 8)]
        case .otter, .duck:
            return [(.bounce, 6), (.stretch, 8), (.lookLeft, 4), (.lookRight, 4), (.alert, 5)]
        case .cat, .fox, .redPanda:
            return [(.lookLeft, 4), (.lookRight, 4), (.alert, 5), (.hop, 7), (.bounce, 7), (.stretch, 8)]
        }
    }
}

private extension CGRect {
    var midPoint: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}
