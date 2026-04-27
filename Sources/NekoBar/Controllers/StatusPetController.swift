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
    private var petPosition = PetStagePosition(initialX: DigitalCatRenderer.stageTravelWidth / 2)
    private var facingDirection: PetFacingDirection = .right
    private var poseAnimation = PetPoseAnimation()
    private var behaviorPhase: PetBehaviorPhase = .idle(ticksRemaining: 8)
    private let behaviorScheduler = PetBehaviorScheduler()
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

        resetStagePosition(for: selectedPet)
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
        resetStagePosition(for: pet)
        facingDirection = .right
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
            pose: poseAnimation.pose,
            overlapState: overlapState,
            colorMode: colorMode,
            animationFrame: poseAnimation.currentFrame,
            stageOffset: petPosition.x,
            facingRight: facingDirection.isFacingRight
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
        overlapState = detectedOverlapState()
        advanceBehavior()
        poseAnimation.advanceFrame()
        updateButtonImage()
    }

    private func advanceBehavior() {
        if cursorLookCooldownTicks > 0 {
            cursorLookCooldownTicks -= 1
        }

        switch behaviorPhase {
        case .walking:
            advanceWalking()
        case .idle(let ticksRemaining):
            advanceIdle(ticksRemaining: ticksRemaining)
        case .performing(let ticksRemaining):
            advanceTimedAction(ticksRemaining: ticksRemaining, resumesWithLongPause: false)
        case .sleeping(let ticksRemaining):
            advanceTimedAction(ticksRemaining: ticksRemaining, resumesWithLongPause: true)
        }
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

        let petCenterX = buttonFrame.minX + petPosition.x + (DigitalCatRenderer.petGridWidth / 2)
        let distanceFromCenter = mouseLocation.x - petCenterX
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

    private func advanceWalking() {
        updateFacingTowardTarget()
        poseAnimation.start(.walk)

        let arrived = petPosition.advanceTowardTarget(by: movementStep)
        if arrived {
            startScheduledAction(behaviorScheduler.arrivalAction(
                currentX: petPosition.x,
                bounds: petPosition.bounds,
                pet: selectedPet,
                reduceMotionEnabled: reduceMotionEnabled
            ))
        }
    }

    private func advanceIdle(ticksRemaining: Int) {
        poseAnimation.start(.idle)

        if startCursorLookIfNeeded() {
            return
        }

        let nextTicksRemaining = ticksRemaining - 1
        guard nextTicksRemaining <= 0 else {
            behaviorPhase = .idle(ticksRemaining: nextTicksRemaining)
            return
        }

        startScheduledAction(behaviorScheduler.nextRoamAction(
            currentX: petPosition.x,
            bounds: petPosition.bounds,
            pet: selectedPet,
            reduceMotionEnabled: reduceMotionEnabled
        ))
    }

    private func advanceTimedAction(ticksRemaining: Int, resumesWithLongPause: Bool) {
        let nextTicksRemaining = ticksRemaining - 1
        guard nextTicksRemaining <= 0 else {
            behaviorPhase = resumesWithLongPause
                ? .sleeping(ticksRemaining: nextTicksRemaining)
                : .performing(ticksRemaining: nextTicksRemaining)
            return
        }

        startScheduledAction(.idle(ticks: behaviorScheduler.nextPauseDuration(
            pet: selectedPet,
            reduceMotionEnabled: reduceMotionEnabled,
            prefersLongPause: resumesWithLongPause
        )))
    }

    private func startBehavior(_ pose: DigitalCatPose, duration: Int, frameBase: Int = 0) {
        startScheduledAction(.pose(pose, duration: max(duration, 1), frameBase: frameBase))
    }

    private func startScheduledAction(_ action: PetScheduledAction) {
        switch action {
        case .walk(let targetX):
            petPosition.setTarget(targetX)
            updateFacingTowardTarget()
            poseAnimation.start(.walk)
            behaviorPhase = .walking
        case .idle(let ticks):
            poseAnimation.start(.idle)
            behaviorPhase = .idle(ticksRemaining: max(ticks, 1))
        case .pose(let pose, let duration, let frameBase):
            if pose == .lookLeft {
                facingDirection = .left
            } else if pose == .lookRight {
                facingDirection = .right
            }

            poseAnimation.start(pose, frameBase: frameBase)
            behaviorPhase = .performing(ticksRemaining: max(duration, 1))
        case .sleep(let duration):
            poseAnimation.start(.sleep)
            behaviorPhase = .sleeping(ticksRemaining: max(duration, 1))
        case .turn(let duration):
            facingDirection.turnAround()
            poseAnimation.start(.idle)
            behaviorPhase = .performing(ticksRemaining: max(duration, 1))
        }
    }

    private func updateFacingTowardTarget() {
        let delta = petPosition.targetX - petPosition.x
        guard abs(delta) > 0.1 else {
            return
        }

        facingDirection = delta > 0 ? .right : .left
    }

    private var movementStep: CGFloat {
        let multiplier: CGFloat = reduceMotionEnabled ? 0.45 : 1
        return max(selectedPet.stageSpeed * multiplier, 0.16)
    }

    private func resetStagePosition(for pet: MenuBarPet) {
        petPosition.reset(to: pet.initialStagePosition)
    }

    private func resetBehavior() {
        poseAnimation.reset()
        petPosition.setTarget(petPosition.x)
        behaviorPhase = .idle(ticksRemaining: behaviorScheduler.nextPauseDuration(
            pet: selectedPet,
            reduceMotionEnabled: reduceMotionEnabled,
            prefersLongPause: false
        ))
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

        let petFrame = CGRect(
            x: buttonFrame.minX + petPosition.x,
            y: buttonFrame.minY,
            width: min(DigitalCatRenderer.petGridWidth, buttonFrame.width),
            height: buttonFrame.height
        )
        let overlapFrame = petFrame.intersection(notchColumnFrame)
        guard !overlapFrame.isNull, overlapFrame.width > 0 else {
            return .clear
        }

        let comparisonWidth = min(petFrame.width, notchColumnFrame.width)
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

private enum PetFacingDirection {
    case left
    case right

    var isFacingRight: Bool {
        self == .right
    }

    mutating func turnAround() {
        self = self == .right ? .left : .right
    }
}

private enum PetBehaviorPhase {
    case walking
    case idle(ticksRemaining: Int)
    case performing(ticksRemaining: Int)
    case sleeping(ticksRemaining: Int)
}

private enum PetScheduledAction {
    case walk(targetX: CGFloat)
    case idle(ticks: Int)
    case pose(DigitalCatPose, duration: Int, frameBase: Int)
    case sleep(duration: Int)
    case turn(duration: Int)
}

private struct PetStagePosition {
    private(set) var x: CGFloat
    private(set) var targetX: CGFloat
    let bounds: ClosedRange<CGFloat>

    init(
        initialX: CGFloat,
        bounds: ClosedRange<CGFloat> = 0...DigitalCatRenderer.stageTravelWidth
    ) {
        self.bounds = bounds
        let clampedX = min(max(initialX, bounds.lowerBound), bounds.upperBound)
        self.x = clampedX
        self.targetX = clampedX
    }

    mutating func reset(to newX: CGFloat) {
        let clampedX = clamped(newX)
        x = clampedX
        targetX = clampedX
    }

    mutating func setTarget(_ newTargetX: CGFloat) {
        targetX = clamped(newTargetX)
    }

    mutating func advanceTowardTarget(by distance: CGFloat) -> Bool {
        let delta = targetX - x
        guard abs(delta) > 0.1 else {
            x = targetX
            return true
        }

        let step = min(abs(delta), max(distance, 0))
        x = clamped(x + (delta > 0 ? step : -step))
        return abs(targetX - x) <= 0.1
    }

    private func clamped(_ value: CGFloat) -> CGFloat {
        min(max(value, bounds.lowerBound), bounds.upperBound)
    }
}

private struct PetPoseAnimation {
    private(set) var pose: DigitalCatPose = .idle
    private var frame = 0
    private var frameBase = 0

    var currentFrame: Int {
        pose == .idle ? frameBase + frame : frame
    }

    mutating func start(_ nextPose: DigitalCatPose, frameBase nextFrameBase: Int = 0) {
        guard pose != nextPose || frameBase != nextFrameBase else {
            return
        }

        pose = nextPose
        frame = 0
        frameBase = nextFrameBase
    }

    mutating func reset() {
        pose = .idle
        frame = 0
        frameBase = 0
    }

    mutating func advanceFrame() {
        frame = (frame + 1) % 360
    }
}

private struct PetBehaviorScheduler {
    func nextRoamAction(
        currentX: CGFloat,
        bounds: ClosedRange<CGFloat>,
        pet: MenuBarPet,
        reduceMotionEnabled: Bool
    ) -> PetScheduledAction {
        let roll = Int.random(in: 0..<100)
        let sleepChance = pet.pausesOften ? 18 : 8
        let sitChance = sleepChance + (pet.pausesOften ? 24 : 16)
        let turnChance = sitChance + (pet.randomTurnInterval <= 36 ? 18 : 10)

        if roll < sleepChance {
            return .sleep(duration: sleepDuration(reduceMotionEnabled: reduceMotionEnabled))
        }

        if roll < sitChance {
            return .pose(.sit, duration: sitDuration(reduceMotionEnabled: reduceMotionEnabled), frameBase: 0)
        }

        if roll < turnChance {
            return .turn(duration: turnDuration(reduceMotionEnabled: reduceMotionEnabled))
        }

        return .walk(targetX: nextTargetX(
            currentX: currentX,
            bounds: bounds,
            reduceMotionEnabled: reduceMotionEnabled
        ))
    }

    func arrivalAction(
        currentX: CGFloat,
        bounds: ClosedRange<CGFloat>,
        pet: MenuBarPet,
        reduceMotionEnabled: Bool
    ) -> PetScheduledAction {
        let roll = Int.random(in: 0..<100)
        if roll < 14 {
            return .turn(duration: turnDuration(reduceMotionEnabled: reduceMotionEnabled))
        }

        if roll < 36 {
            return .pose(
                outwardLookPose(currentX: currentX, bounds: bounds),
                duration: reduceMotionEnabled ? 3 : 5,
                frameBase: 0
            )
        }

        if roll < 48, let behavior = pet.surpriseBehaviors(
            reduceMotionEnabled: reduceMotionEnabled
        ).randomElement() {
            return .pose(behavior.pose, duration: behavior.duration, frameBase: 0)
        }

        if roll < 60 {
            return .pose(.sit, duration: sitDuration(reduceMotionEnabled: reduceMotionEnabled), frameBase: 0)
        }

        if roll < 68 {
            return .sleep(duration: sleepDuration(reduceMotionEnabled: reduceMotionEnabled))
        }

        return .idle(ticks: nextPauseDuration(
            pet: pet,
            reduceMotionEnabled: reduceMotionEnabled,
            prefersLongPause: false
        ))
    }

    func nextPauseDuration(
        pet: MenuBarPet,
        reduceMotionEnabled: Bool,
        prefersLongPause: Bool
    ) -> Int {
        if prefersLongPause || pet.pausesOften {
            return reduceMotionEnabled ? Int.random(in: 8...18) : Int.random(in: 18...48)
        }

        return reduceMotionEnabled ? Int.random(in: 5...12) : Int.random(in: 8...24)
    }

    private func nextTargetX(
        currentX: CGFloat,
        bounds: ClosedRange<CGFloat>,
        reduceMotionEnabled: Bool
    ) -> CGFloat {
        let span = bounds.upperBound - bounds.lowerBound
        let minimumTravel = min(span * 0.45, reduceMotionEnabled ? 12 : 18)
        guard span > 0 else {
            return currentX
        }

        if Bool.random() {
            return oppositeSideTarget(currentX: currentX, bounds: bounds)
        }

        for _ in 0..<8 {
            let candidate = CGFloat.random(in: bounds.lowerBound...bounds.upperBound)
            if abs(candidate - currentX) >= minimumTravel {
                return candidate
            }
        }

        return oppositeSideTarget(currentX: currentX, bounds: bounds)
    }

    private func oppositeSideTarget(currentX: CGFloat, bounds: ClosedRange<CGFloat>) -> CGFloat {
        let midpoint = (bounds.lowerBound + bounds.upperBound) / 2
        let edgeInset = min(CGFloat.random(in: 0...6), (bounds.upperBound - bounds.lowerBound) / 3)

        if currentX < midpoint {
            return bounds.upperBound - edgeInset
        }

        return bounds.lowerBound + edgeInset
    }

    private func outwardLookPose(currentX: CGFloat, bounds: ClosedRange<CGFloat>) -> DigitalCatPose {
        let midpoint = (bounds.lowerBound + bounds.upperBound) / 2
        return currentX < midpoint ? .lookLeft : .lookRight
    }

    private func sitDuration(reduceMotionEnabled: Bool) -> Int {
        reduceMotionEnabled ? Int.random(in: 4...9) : Int.random(in: 8...18)
    }

    private func sleepDuration(reduceMotionEnabled: Bool) -> Int {
        reduceMotionEnabled ? Int.random(in: 8...16) : Int.random(in: 20...44)
    }

    private func turnDuration(reduceMotionEnabled: Bool) -> Int {
        reduceMotionEnabled ? 2 : Int.random(in: 3...6)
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
