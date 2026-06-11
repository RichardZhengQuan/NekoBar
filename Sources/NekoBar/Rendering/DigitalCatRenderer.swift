import AppKit

enum MenuBarPet: String, CaseIterable, Equatable {
    case cat
    case dog
    case rabbit
    case fox
    case panda
    case bird
    case hamster
    case bear
    case otter
    case redPanda
    case duck
    case owl
    case shiba
    case corgi
    case deer

    var title: String {
        switch self {
        case .cat:
            return "Cat"
        case .dog:
            return "Dog"
        case .rabbit:
            return "Rabbit"
        case .fox:
            return "Fox"
        case .panda:
            return "Panda"
        case .bird:
            return "Bird"
        case .hamster:
            return "Hamster"
        case .bear:
            return "Bear"
        case .otter:
            return "Otter"
        case .redPanda:
            return "Red Panda"
        case .duck:
            return "Duck"
        case .owl:
            return "Owl"
        case .shiba:
            return "Shiba"
        case .corgi:
            return "Corgi"
        case .deer:
            return "Deer"
        }
    }
}

enum DigitalCatOverlapState: Equatable {
    case clear
    case partial
    case full
}

enum DigitalCatPose: Equatable {
    case idle
    case walk
    case lookLeft
    case lookRight
    case alert
    case hop
    case bounce
    case stretch
    case sit
    case sleep
}

enum DigitalCatColorMode: Equatable {
    case black
    case white

    var color: NSColor {
        switch self {
        case .black:
            return NSColor(deviceWhite: 0, alpha: 1)
        case .white:
            return NSColor(deviceWhite: 1, alpha: 1)
        }
    }
}

struct MenuBarCatAppearanceResolver {
    static func colorMode(for button: NSStatusBarButton?) -> DigitalCatColorMode {
        let appearance = button?.effectiveAppearance ?? NSApp.effectiveAppearance
        return colorMode(for: appearance)
    }

    static func colorMode(for appearance: NSAppearance) -> DigitalCatColorMode {
        if let match = appearance.bestMatch(from: knownAppearanceNames) {
            return isDarkAppearance(match) ? .white : .black
        }

        if let luminance = resolvedLabelLuminance(for: appearance) {
            return luminance >= 0.5 ? .white : .black
        }

        return .black
    }

    private static let knownAppearanceNames: [NSAppearance.Name] = [
        .aqua,
        .darkAqua,
        .vibrantLight,
        .vibrantDark,
        .accessibilityHighContrastAqua,
        .accessibilityHighContrastDarkAqua,
        .accessibilityHighContrastVibrantLight,
        .accessibilityHighContrastVibrantDark
    ]

    private static func isDarkAppearance(_ name: NSAppearance.Name) -> Bool {
        switch name {
        case .darkAqua,
            .vibrantDark,
            .accessibilityHighContrastDarkAqua,
            .accessibilityHighContrastVibrantDark:
            return true
        default:
            return false
        }
    }

    private static func resolvedLabelLuminance(for appearance: NSAppearance) -> CGFloat? {
        var resolvedColor: NSColor?
        appearance.performAsCurrentDrawingAppearance {
            resolvedColor = NSColor.labelColor.usingColorSpace(.deviceRGB)
        }

        guard let color = resolvedColor else {
            return nil
        }

        return (0.2126 * color.redComponent)
            + (0.7152 * color.greenComponent)
            + (0.0722 * color.blueComponent)
    }
}

struct DigitalCatRenderer {
    static let petGridWidth: CGFloat = 18
    static let stageGridWidth: CGFloat = 64
    static let stageTravelWidth = stageGridWidth - petGridWidth
    static let stageSize = NSSize(width: stageGridWidth, height: 18)
    static let defaultSize = stageSize

    func image(
        pet: MenuBarPet,
        pose: DigitalCatPose,
        overlapState: DigitalCatOverlapState,
        colorMode: DigitalCatColorMode,
        animationFrame: Int,
        stageOffset: CGFloat,
        facingRight: Bool,
        size: NSSize = Self.defaultSize
    ) -> NSImage {
        let pixelFrame = Self.pixelFrame(
            pet: pet,
            pose: pose,
            overlapState: overlapState,
            animationFrame: animationFrame
        )
        let image = NSImage(size: size, flipped: false) { bounds in
            guard let context = NSGraphicsContext.current else {
                return false
            }

            context.shouldAntialias = false
            context.imageInterpolation = .none

            colorMode.color.setFill()
            pixelFrame.filledBlocks.forEach {
                $0.fill(in: bounds, stageOffset: stageOffset, mirrored: !facingRight)
            }

            context.cgContext.saveGState()
            context.cgContext.setBlendMode(.clear)
            NSColor.black.setFill()
            pixelFrame.cutoutBlocks.forEach {
                $0.fill(in: bounds, stageOffset: stageOffset, mirrored: !facingRight)
            }
            context.cgContext.restoreGState()

            return true
        }
        image.isTemplate = false
        return image
    }

    private static func pixelFrame(
        pet: MenuBarPet,
        pose: DigitalCatPose,
        overlapState: DigitalCatOverlapState,
        animationFrame: Int
    ) -> PixelFrame {
        if pose == .sit {
            return sitFrame(animationFrame: animationFrame)
        }

        if pose == .sleep {
            return sleepFrame(animationFrame: animationFrame)
        }

        switch pet {
        case .cat:
            return catPixelFrame(
                pose: pose,
                overlapState: overlapState,
                animationFrame: animationFrame
            )
        case .dog:
            return dogFrame(pose: pose, animationFrame: animationFrame)
        case .rabbit:
            return rabbitFrame(pose: pose, animationFrame: animationFrame)
        case .fox:
            return foxFrame(pose: pose, animationFrame: animationFrame)
        case .panda:
            return pandaFrame(pose: pose, animationFrame: animationFrame)
        case .bird:
            return birdFrame(pose: pose, animationFrame: animationFrame)
        case .hamster:
            return hamsterFrame(pose: pose, animationFrame: animationFrame)
        case .bear:
            return bearFrame(pose: pose, animationFrame: animationFrame)
        case .otter:
            return otterFrame(pose: pose, animationFrame: animationFrame)
        case .redPanda:
            return redPandaFrame(pose: pose, animationFrame: animationFrame)
        case .duck:
            return duckFrame(pose: pose, animationFrame: animationFrame)
        case .owl:
            return owlFrame(pose: pose, animationFrame: animationFrame)
        case .shiba:
            return shibaFrame(pose: pose, animationFrame: animationFrame)
        case .corgi:
            return corgiFrame(pose: pose, animationFrame: animationFrame)
        case .deer:
            return deerFrame(pose: pose, animationFrame: animationFrame)
        }
    }

    private static func catPixelFrame(
        pose: DigitalCatPose,
        overlapState: DigitalCatOverlapState,
        animationFrame: Int
    ) -> PixelFrame {
        if overlapState == .full, pose == .idle {
            return alertFrame(animationFrame: animationFrame)
        }

        if overlapState == .partial, pose == .idle {
            return curiousFrame(animationFrame: animationFrame)
        }

        switch pose {
        case .idle:
            return idleFrame(animationFrame: animationFrame)
        case .walk:
            return walkFrame(animationFrame: animationFrame)
        case .lookLeft:
            return lookFrame(direction: .left, animationFrame: animationFrame)
        case .lookRight:
            return lookFrame(direction: .right, animationFrame: animationFrame)
        case .alert:
            return alertFrame(animationFrame: animationFrame)
        case .hop:
            return hopFrame(animationFrame: animationFrame)
        case .bounce:
            return bounceFrame(animationFrame: animationFrame)
        case .stretch:
            return stretchFrame(animationFrame: animationFrame)
        case .sit:
            return sitFrame(animationFrame: animationFrame)
        case .sleep:
            return sleepFrame(animationFrame: animationFrame)
        }
    }

    private static func idleFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 18)
        let tail = tailPose(for: phase)
        let ear: EarPose
        if phase == 2 {
            ear = .leftTwitch
        } else if phase == 11 {
            ear = .rightTwitch
        } else {
            ear = .neutral
        }

        if phase == 7 {
            return catFrame(tail: tail, eyes: .blink, ear: ear)
        }

        if (12...14).contains(phase) {
            return catFrame(
                headOffsetX: 1,
                tail: tail,
                eyes: .lookRight,
                ear: ear,
                frontPawRaised: phase == 13
            )
        }

        if phase >= 15 {
            return catFrame(
                headOffsetX: -1,
                tail: tail,
                eyes: .lookLeft,
                ear: ear
            )
        }

        return catFrame(
            tail: tail,
            eyes: phase == 4 ? .mischief : .bright,
            ear: ear,
            frontPawRaised: phase == 5
        )
    }

    private static func curiousFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 8)
        let direction: Direction = phase < 4 ? .left : .right
        return lookFrame(direction: direction, animationFrame: animationFrame)
    }

    private static func lookFrame(direction: Direction, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 6)
        let headOffset = direction == .left ? -1 : 1
        let eyes: EyePose = direction == .left ? .lookLeft : .lookRight
        let tail: TailPose = phase % 2 == 0 ? .high : .upright
        let ear: EarPose = direction == .left ? .leftTwitch : .rightTwitch

        return catFrame(
            headOffsetX: headOffset,
            tail: tail,
            eyes: eyes,
            ear: ear,
            frontPawRaised: phase == 2 || phase == 3
        )
    }

    private static func walkFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 8)
        let bob = phase == 1 || phase == 5 ? -1 : 0
        let headOffsetX = phase == 2 || phase == 3 ? 1 : 0
        let tail: TailPose = phase % 4 < 2 ? .right : .upright
        let ear: EarPose = phase == 4 ? .rightTwitch : .neutral

        return catFrame(
            headOffsetX: headOffsetX,
            headOffsetY: bob,
            bodyOffsetY: bob,
            tail: tail,
            eyes: .bright,
            ear: ear,
            frontPawRaised: phase == 1 || phase == 2 || phase == 5
        )
    }

    private static func alertFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 6)
        return catFrame(
            headOffsetY: phase == 1 ? -1 : 0,
            bodyOffsetY: phase == 1 ? -1 : 0,
            tail: phase % 2 == 0 ? .upright : .high,
            eyes: .surprised,
            ear: .bothHigh,
            frontPawRaised: true
        )
    }

    private static func hopFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 6)
        let lift: Int
        switch phase {
        case 1, 2:
            lift = -2
        case 3:
            lift = -1
        default:
            lift = 0
        }

        return catFrame(
            headOffsetY: lift,
            bodyOffsetY: lift,
            tail: phase % 2 == 0 ? .upright : .high,
            eyes: .bright,
            ear: phase == 2 ? .bothHigh : .neutral,
            frontPawRaised: phase == 0 || phase == 3
        )
    }

    private static func bounceFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 5)
        if phase == 0 || phase == 4 {
            return catFrame(
                headOffsetY: 1,
                bodyOffsetY: 1,
                tail: .high,
                eyes: .mischief,
                ear: .bothHigh,
                frontPawRaised: true
            )
        }

        let lift = phase == 1 || phase == 2 ? -2 : -1
        return catFrame(
            headOffsetY: lift,
            bodyOffsetY: lift,
            tail: .upright,
            eyes: .surprised,
            ear: .bothHigh,
            frontPawRaised: phase == 2
        )
    }

    private static func stretchFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 8)
        var filledBlocks = [
            PixelBlock(x: 4, y: 5, width: 2, height: 3),
            PixelBlock(x: 10, y: 5, width: 2, height: 3),
            PixelBlock(x: 5, y: 7, width: 7, height: 3),
            PixelBlock(x: 4, y: 8, width: 9, height: 2),
            PixelBlock(x: 3, y: 11, width: 11, height: 3),
            PixelBlock(x: 3, y: 14, width: 3, height: 2),
            PixelBlock(x: 8, y: 14, width: 2, height: 1),
            PixelBlock(x: 12, y: 14, width: 2, height: 2),
            PixelBlock(x: 14, y: 8, width: 2, height: 5),
            PixelBlock(x: 16, y: 7, width: 1, height: 2)
        ]

        if phase == 2 || phase == 3 {
            filledBlocks.append(PixelBlock(x: 2, y: 13, width: 2, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: phase < 4 ? 6 : 7, y: 8, width: 1, height: 1),
                PixelBlock(x: phase < 4 ? 9 : 10, y: 8, width: 1, height: 1)
            ]
        )
    }

    private static func sitFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 18)
        let ear: EarPose = phase == 3 ? .leftTwitch : phase == 12 ? .rightTwitch : .neutral
        var filledBlocks = earBlocks(headX: 5, headY: 4, pose: ear)
        filledBlocks.append(contentsOf: [
            PixelBlock(x: 6, y: 4, width: 6, height: 2),
            PixelBlock(x: 5, y: 6, width: 8, height: 4),
            PixelBlock(x: 6, y: 10, width: 7, height: 4),
            PixelBlock(x: 5, y: 13, width: 9, height: 3),
            PixelBlock(x: 7, y: 15, width: 2, height: 1),
            PixelBlock(x: 11, y: 15, width: 2, height: 1),
            PixelBlock(x: 13, y: 11, width: 3, height: 2),
            PixelBlock(x: 15, y: 10, width: 2, height: 1)
        ])

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: eyeBlocks(phase == 7 ? .blink : .bright, headX: 5, headY: 4)
        )
    }

    private static func sleepFrame(animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 14)
        let breath = phase == 4 || phase == 5 ? -1 : 0
        let zOffset = phase < 7 ? 0 : 1
        let filledBlocks = [
            PixelBlock(x: 4, y: 7 + breath, width: 2, height: 3),
            PixelBlock(x: 8, y: 7 + breath, width: 2, height: 3),
            PixelBlock(x: 4, y: 9 + breath, width: 7, height: 4),
            PixelBlock(x: 3, y: 12 + breath, width: 12, height: 3),
            PixelBlock(x: 5, y: 14 + breath, width: 9, height: 2),
            PixelBlock(x: 13, y: 10 + breath, width: 4, height: 2),
            PixelBlock(x: 15, y: 9 + breath, width: 2, height: 1),
            PixelBlock(x: 13 + zOffset, y: 4, width: 3, height: 1),
            PixelBlock(x: 15 + zOffset, y: 3, width: 2, height: 1)
        ]

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 5, y: 11 + breath, width: 2, height: 1),
                PixelBlock(x: 8, y: 11 + breath, width: 2, height: 1)
            ]
        )
    }

    private static func catFrame(
        headOffsetX: Int = 0,
        headOffsetY: Int = 0,
        bodyOffsetY: Int = 0,
        tail: TailPose,
        eyes: EyePose,
        ear: EarPose,
        frontPawRaised: Bool = false
    ) -> PixelFrame {
        let headX = 5 + headOffsetX
        let headY = 4 + headOffsetY
        let bodyY = 10 + bodyOffsetY

        var filledBlocks = earBlocks(headX: headX, headY: headY, pose: ear)
        filledBlocks.append(contentsOf: [
            PixelBlock(x: headX + 1, y: headY, width: 6, height: 2),
            PixelBlock(x: headX, y: headY + 2, width: 8, height: 3),
            PixelBlock(x: headX + 1, y: headY + 5, width: 6, height: 1),
            PixelBlock(x: 6, y: bodyY, width: 7, height: 4),
            PixelBlock(x: 5, y: bodyY + 2, width: 9, height: 2),
            PixelBlock(x: 11, y: bodyY + 4, width: 2, height: 2)
        ])

        if frontPawRaised {
            filledBlocks.append(PixelBlock(x: 6, y: bodyY + 3, width: 2, height: 1))
        } else {
            filledBlocks.append(PixelBlock(x: 6, y: bodyY + 4, width: 2, height: 2))
        }

        filledBlocks.append(contentsOf: tailBlocks(tail, bodyY: bodyY))

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: eyeBlocks(eyes, headX: headX, headY: headY)
        )
    }

    private static func dogFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        let lift = motionLift(for: pose, phase: phase, activeLift: -2, activeWhen: phase % 4 == 1)
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 6 + lift, width: 8, height: 4),
            PixelBlock(x: 5 + headOffsetX, y: 4 + lift, width: 2, height: 3),
            PixelBlock(x: 10 + headOffsetX, y: 4 + lift, width: 2, height: 3),
            PixelBlock(x: 5, y: 10 + lift, width: 8, height: 4),
            PixelBlock(x: 4, y: 13 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 13 + lift, width: 2, height: 2)
        ]

        if phase % 4 < 2 || pose == .alert {
            filledBlocks.append(contentsOf: [
                PixelBlock(x: 13, y: 8 + lift, width: 2, height: 5),
                PixelBlock(x: 15, y: 7 + lift, width: 1, height: 2)
            ])
        } else {
            filledBlocks.append(contentsOf: [
                PixelBlock(x: 13, y: 10 + lift, width: 4, height: 2),
                PixelBlock(x: 16, y: 9 + lift, width: 1, height: 1)
            ])
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 6 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 9 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 8 + headOffsetX, y: 9 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func rabbitFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(
            for: pose,
            phase: phase,
            activeLift: -2,
            activeWhen: phase % 4 == 1 || phase % 4 == 2
        )
        let earLift = pose == .alert || phase == 2 ? -1 : 0
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 6 + headOffsetX, y: 2 + lift + earLift, width: 2, height: 6),
            PixelBlock(x: 10 + headOffsetX, y: 2 + lift, width: 2, height: 6),
            PixelBlock(x: 5 + headOffsetX, y: 7 + lift, width: 8, height: 4),
            PixelBlock(x: 6, y: 11 + lift, width: 7, height: 4),
            PixelBlock(x: 5, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 14, y: 12 + lift, width: 2, height: 2)
        ]

        if pose == .stretch {
            filledBlocks.append(PixelBlock(x: 3, y: 14 + lift, width: 3, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 9 + lift, width: 1, height: 1),
                PixelBlock(x: 10 + headOffsetX, y: 9 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func foxFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(for: pose, phase: phase, activeLift: -2, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 10 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 5 + headOffsetX, y: 7 + lift, width: 7, height: 3),
            PixelBlock(x: 6 + headOffsetX, y: 10 + lift, width: 5, height: 1),
            PixelBlock(x: 6, y: 11 + lift, width: 7, height: 4),
            PixelBlock(x: 5, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 13, y: 8 + lift, width: 3, height: 6),
            PixelBlock(x: 15, y: 7 + lift, width: 2, height: 3)
        ]

        if phase % 5 == 0 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 12, y: 7 + lift, width: 1, height: 2))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 10 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func pandaFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 5 == 2)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 3),
            PixelBlock(x: 11 + headOffsetX, y: 4 + lift, width: 3, height: 3),
            PixelBlock(x: 5 + headOffsetX, y: 6 + lift, width: 8, height: 5),
            PixelBlock(x: 6, y: 11 + lift, width: 7, height: 4),
            PixelBlock(x: 5, y: 13 + lift, width: 2, height: 2),
            PixelBlock(x: 12, y: 13 + lift, width: 2, height: 2),
            PixelBlock(x: 8, y: 15 + lift, width: 3, height: 1)
        ]

        if pose == .stretch {
            filledBlocks.append(contentsOf: [
                PixelBlock(x: 3, y: 12 + lift, width: 3, height: 2),
                PixelBlock(x: 13, y: 12 + lift, width: 3, height: 2)
            ])
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 6 + headOffsetX, y: 8 + lift, width: 2, height: 2),
                PixelBlock(x: 10 + headOffsetX, y: 8 + lift, width: 2, height: 2),
                PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func birdFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(
            for: pose,
            phase: phase,
            activeLift: -1,
            activeWhen: true,
            idleLiftWhen: phase == 2
        )
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 7 + headOffsetX, y: 5 + lift, width: 5, height: 4),
            PixelBlock(x: 6 + headOffsetX, y: 8 + lift, width: 7, height: 5),
            PixelBlock(x: 4, y: 9 + lift, width: 3, height: 3),
            PixelBlock(x: 12, y: 8 + lift, width: 3, height: 2),
            PixelBlock(x: 8, y: 13 + lift, width: 2, height: 2),
            PixelBlock(x: 11, y: 13 + lift, width: 2, height: 2)
        ]

        if phase % 4 < 2 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 4, y: 8 + lift, width: 3, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 10 + headOffsetX, y: 7 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func hamsterFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 5 + headOffsetX, y: 5 + lift, width: 3, height: 3),
            PixelBlock(x: 11 + headOffsetX, y: 5 + lift, width: 3, height: 3),
            PixelBlock(x: 5 + headOffsetX, y: 7 + lift, width: 9, height: 5),
            PixelBlock(x: 4, y: 11 + lift, width: 10, height: 4),
            PixelBlock(x: 5, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 3, height: 2)
        ]

        if pose == .stretch {
            filledBlocks.append(PixelBlock(x: 3, y: 13 + lift, width: 3, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 9 + lift, width: 1, height: 1),
                PixelBlock(x: 11 + headOffsetX, y: 9 + lift, width: 1, height: 1),
                PixelBlock(x: 9 + headOffsetX, y: 10 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func bearFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 5 == 2)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 3),
            PixelBlock(x: 11 + headOffsetX, y: 4 + lift, width: 3, height: 3),
            PixelBlock(x: 4 + headOffsetX, y: 6 + lift, width: 10, height: 6),
            PixelBlock(x: 5, y: 11 + lift, width: 9, height: 4),
            PixelBlock(x: 4, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 12, y: 14 + lift, width: 3, height: 2)
        ]

        if pose == .alert {
            filledBlocks.append(PixelBlock(x: 8, y: 12 + lift, width: 3, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 11 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 9 + headOffsetX, y: 10 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func otterFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 5 + headOffsetX, y: 5 + lift, width: 7, height: 5),
            PixelBlock(x: 6, y: 10 + lift, width: 7, height: 5),
            PixelBlock(x: 4, y: 13 + lift, width: 4, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 3, height: 1),
            PixelBlock(x: 13, y: 10 + lift, width: 4, height: 2),
            PixelBlock(x: 15, y: 9 + lift, width: 2, height: 1)
        ]

        if phase % 5 == 0 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 3, y: 11 + lift, width: 3, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 10 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 8 + headOffsetX, y: 9 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func redPandaFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(for: pose, phase: phase, activeLift: -2, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 11 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 5 + headOffsetX, y: 7 + lift, width: 8, height: 4),
            PixelBlock(x: 6, y: 11 + lift, width: 7, height: 4),
            PixelBlock(x: 5, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 13, y: 8 + lift, width: 3, height: 6),
            PixelBlock(x: 15, y: 7 + lift, width: 2, height: 3)
        ]

        if phase % 4 < 2 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 12, y: 13 + lift, width: 4, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 11 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 3, height: 1)
            ]
        )
    }

    private static func duckFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 7 + headOffsetX, y: 5 + lift, width: 5, height: 4),
            PixelBlock(x: 12 + headOffsetX, y: 7 + lift, width: 3, height: 2),
            PixelBlock(x: 5, y: 9 + lift, width: 9, height: 5),
            PixelBlock(x: 4, y: 12 + lift, width: 4, height: 2),
            PixelBlock(x: 8, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 3, height: 1)
        ]

        if phase % 5 == 0 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 4, y: 8 + lift, width: 2, height: 2))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 10 + headOffsetX, y: 7 + lift, width: 1, height: 1)
            ]
        )
    }

    private static func owlFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 14)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 5 == 2)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 11 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 4 + headOffsetX, y: 7 + lift, width: 10, height: 6),
            PixelBlock(x: 5, y: 12 + lift, width: 8, height: 3),
            PixelBlock(x: 6, y: 15 + lift, width: 2, height: 1),
            PixelBlock(x: 11, y: 15 + lift, width: 2, height: 1)
        ]

        if phase == 6 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 2, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 6 + headOffsetX, y: 9 + lift, width: 2, height: phase == 4 ? 1 : 2),
                PixelBlock(x: 10 + headOffsetX, y: 9 + lift, width: 2, height: phase == 4 ? 1 : 2),
                PixelBlock(x: 8 + headOffsetX, y: 11 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func shibaFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(for: pose, phase: phase, activeLift: -2, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 10 + headOffsetX, y: 4 + lift, width: 3, height: 4),
            PixelBlock(x: 5 + headOffsetX, y: 7 + lift, width: 8, height: 4),
            PixelBlock(x: 5, y: 11 + lift, width: 8, height: 4),
            PixelBlock(x: 4, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 13, y: 8 + lift, width: 3, height: 2),
            PixelBlock(x: 15, y: 7 + lift, width: 2, height: 4),
            PixelBlock(x: 13, y: 6 + lift, width: 2, height: 1)
        ]

        if phase % 4 < 2 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 14, y: 11 + lift, width: 2, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 7 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 10 + headOffsetX, y: 8 + lift, width: 1, height: 1),
                PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func corgiFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 10)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 4 + headOffsetX, y: 5 + lift, width: 2, height: 4),
            PixelBlock(x: 10 + headOffsetX, y: 5 + lift, width: 2, height: 4),
            PixelBlock(x: 4 + headOffsetX, y: 8 + lift, width: 8, height: 4),
            PixelBlock(x: 5, y: 12 + lift, width: 10, height: 3),
            PixelBlock(x: 4, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 12, y: 14 + lift, width: 3, height: 2),
            PixelBlock(x: 15, y: 11 + lift, width: 2, height: 2)
        ]

        if phase % 4 < 2 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 3, y: 13 + lift, width: 2, height: 1))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 6 + headOffsetX, y: 10 + lift, width: 1, height: 1),
                PixelBlock(x: 9 + headOffsetX, y: 10 + lift, width: 1, height: 1),
                PixelBlock(x: 7 + headOffsetX, y: 11 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func deerFrame(pose: DigitalCatPose, animationFrame: Int) -> PixelFrame {
        let phase = positiveModulo(animationFrame, by: 12)
        let lift = motionLift(for: pose, phase: phase, activeLift: -1, activeWhen: phase % 4 == 1)
        let headOffsetX = pose == .lookLeft ? -1 : pose == .lookRight ? 1 : 0
        var filledBlocks = [
            PixelBlock(x: 5 + headOffsetX, y: 5 + lift, width: 2, height: 4),
            PixelBlock(x: 11 + headOffsetX, y: 5 + lift, width: 2, height: 4),
            PixelBlock(x: 6 + headOffsetX, y: 8 + lift, width: 7, height: 4),
            PixelBlock(x: 6, y: 12 + lift, width: 7, height: 3),
            PixelBlock(x: 5, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 11, y: 14 + lift, width: 2, height: 2),
            PixelBlock(x: 4 + headOffsetX, y: 3 + lift, width: 1, height: 3),
            PixelBlock(x: 3 + headOffsetX, y: 2 + lift, width: 3, height: 1),
            PixelBlock(x: 13 + headOffsetX, y: 3 + lift, width: 1, height: 3),
            PixelBlock(x: 12 + headOffsetX, y: 2 + lift, width: 3, height: 1)
        ]

        if phase % 5 == 0 || pose == .alert {
            filledBlocks.append(PixelBlock(x: 14, y: 10 + lift, width: 2, height: 2))
        }

        return PixelFrame(
            filledBlocks: filledBlocks,
            cutoutBlocks: [
                PixelBlock(x: 8 + headOffsetX, y: 10 + lift, width: 1, height: 1),
                PixelBlock(x: 11 + headOffsetX, y: 10 + lift, width: 1, height: 1),
                PixelBlock(x: 9 + headOffsetX, y: 11 + lift, width: 2, height: 1)
            ]
        )
    }

    private static func motionLift(
        for pose: DigitalCatPose,
        phase: Int,
        activeLift: Int,
        activeWhen: Bool,
        idleLiftWhen: Bool = false
    ) -> Int {
        if pose == .walk {
            return phase % 4 == 1 ? max(activeLift, -1) : 0
        }

        if pose == .hop || pose == .bounce {
            return activeWhen ? activeLift : 0
        }

        return idleLiftWhen ? activeLift : 0
    }

    private static func earBlocks(headX: Int, headY: Int, pose: EarPose) -> [PixelBlock] {
        let leftY = pose == .leftTwitch || pose == .bothHigh ? headY - 3 : headY - 2
        let rightY = pose == .rightTwitch || pose == .bothHigh ? headY - 3 : headY - 2
        let leftHeight = pose == .leftTwitch || pose == .bothHigh ? 4 : 3
        let rightHeight = pose == .rightTwitch || pose == .bothHigh ? 4 : 3

        return [
            PixelBlock(x: headX + 1, y: leftY, width: 2, height: leftHeight),
            PixelBlock(x: headX + 5, y: rightY, width: 2, height: rightHeight)
        ]
    }

    private static func eyeBlocks(_ eyes: EyePose, headX: Int, headY: Int) -> [PixelBlock] {
        switch eyes {
        case .bright:
            return [
                PixelBlock(x: headX + 2, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 5, y: headY + 3, width: 1, height: 1)
            ]
        case .mischief:
            return [
                PixelBlock(x: headX + 2, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 5, y: headY + 2, width: 2, height: 1),
                PixelBlock(x: headX + 4, y: headY + 4, width: 1, height: 1)
            ]
        case .blink:
            return [
                PixelBlock(x: headX + 2, y: headY + 3, width: 2, height: 1),
                PixelBlock(x: headX + 5, y: headY + 3, width: 2, height: 1)
            ]
        case .lookLeft:
            return [
                PixelBlock(x: headX + 1, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 4, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 3, y: headY + 4, width: 1, height: 1)
            ]
        case .lookRight:
            return [
                PixelBlock(x: headX + 3, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 6, y: headY + 3, width: 1, height: 1),
                PixelBlock(x: headX + 4, y: headY + 4, width: 1, height: 1)
            ]
        case .surprised:
            return [
                PixelBlock(x: headX + 2, y: headY + 2, width: 1, height: 2),
                PixelBlock(x: headX + 5, y: headY + 2, width: 1, height: 2),
                PixelBlock(x: headX + 4, y: headY + 4, width: 1, height: 1)
            ]
        }
    }

    private static func tailBlocks(_ tail: TailPose, bodyY: Int) -> [PixelBlock] {
        switch tail {
        case .high:
            return [
                PixelBlock(x: 13, y: bodyY - 2, width: 2, height: 5),
                PixelBlock(x: 15, y: bodyY - 3, width: 1, height: 2)
            ]
        case .upright:
            return [
                PixelBlock(x: 14, y: bodyY - 3, width: 2, height: 6),
                PixelBlock(x: 13, y: bodyY - 4, width: 2, height: 1)
            ]
        case .right:
            return [
                PixelBlock(x: 13, y: bodyY + 1, width: 4, height: 2),
                PixelBlock(x: 16, y: bodyY, width: 1, height: 2)
            ]
        case .left:
            return [
                PixelBlock(x: 3, y: bodyY + 1, width: 3, height: 2),
                PixelBlock(x: 2, y: bodyY, width: 1, height: 2)
            ]
        }
    }

    private static func tailPose(for phase: Int) -> TailPose {
        switch phase % 6 {
        case 0:
            return .high
        case 1, 2:
            return .right
        case 3:
            return .upright
        default:
            return .left
        }
    }

    private static func positiveModulo(_ value: Int, by divisor: Int) -> Int {
        let remainder = value % divisor
        return remainder >= 0 ? remainder : remainder + divisor
    }
}

private enum Direction {
    case left
    case right
}

private enum TailPose {
    case high
    case upright
    case right
    case left
}

private enum EyePose {
    case bright
    case mischief
    case blink
    case lookLeft
    case lookRight
    case surprised
}

private enum EarPose {
    case neutral
    case leftTwitch
    case rightTwitch
    case bothHigh
}

private struct PixelFrame {
    var filledBlocks: [PixelBlock]
    var cutoutBlocks: [PixelBlock]
}

private struct PixelBlock {
    static let gridSize = 18

    var x: Int
    var y: Int
    var width: Int
    var height: Int

    func fill(in bounds: NSRect, stageOffset: CGFloat, mirrored: Bool) {
        let cellSize = min(bounds.width, bounds.height) / CGFloat(Self.gridSize)
        let stageGridWidth = max(CGFloat(Self.gridSize), floor(bounds.width / cellSize))
        let originX = bounds.minX + ((bounds.width - (cellSize * stageGridWidth)) / 2)
        let originY = bounds.minY + ((bounds.height - (cellSize * CGFloat(Self.gridSize))) / 2)
        let drawX = mirrored ? Self.gridSize - x - width : x
        let drawY = Self.gridSize - y - height
        let availableOffset = max(0, stageGridWidth - CGFloat(Self.gridSize))
        let crispOffset = min(max(stageOffset.rounded(), 0), availableOffset)

        NSBezierPath(rect: NSRect(
            x: originX + ((CGFloat(drawX) + crispOffset) * cellSize),
            y: originY + (CGFloat(drawY) * cellSize),
            width: CGFloat(width) * cellSize,
            height: CGFloat(height) * cellSize
        )).fill()
    }
}
