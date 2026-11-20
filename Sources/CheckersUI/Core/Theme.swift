import AppKit
import SceneKit
import CheckersEngine

public typealias PlatformColor = NSColor
public typealias PlatformFont = NSFont

/// Central palette and typography for every UI component.
/// Change `Theme.current` before creating scenes to restyle the whole game.
public struct Theme {
    public var background: PlatformColor
    public var boardLight: PlatformColor
    public var boardDark: PlatformColor
    public var boardFrame: PlatformColor
    public var boardLabel: PlatformColor
    public var redPiece: PlatformColor
    public var whitePiece: PlatformColor
    public var kingTrim: PlatformColor

    public var highlightSelected: PlatformColor
    public var highlightTarget: PlatformColor
    public var highlightLastMove: PlatformColor
    public var highlightMovable: PlatformColor

    public var buttonPrimary: PlatformColor
    public var buttonSecondary: PlatformColor
    public var buttonSelected: PlatformColor
    public var buttonText: PlatformColor
    public var panel: PlatformColor
    public var text: PlatformColor
    public var mutedText: PlatformColor

    public var fontWeight: PlatformFont.Weight

    nonisolated(unsafe) public static var current = Theme.classic

    public static let classic = Theme(
        background: .hex(0x1B2333),
        boardLight: .hex(0xF1E4C8),
        boardDark: .hex(0xA4805F),
        boardFrame: .hex(0x6A5038),
        boardLabel: .hex(0xE8D7B4),
        redPiece: .hex(0xB3261E),
        whitePiece: .hex(0xF2EBDD),
        kingTrim: .hex(0xE0B341),
        highlightSelected: .hex(0xF5D547, alpha: 0.75),
        highlightTarget: .hex(0x4ADE80, alpha: 0.7),
        highlightLastMove: .hex(0x60A5FA, alpha: 0.45),
        highlightMovable: .hex(0xF5D547, alpha: 0.28),
        buttonPrimary: .hex(0x2F9E6E),
        buttonSecondary: .hex(0x3A4660),
        buttonSelected: .hex(0xC9962B),
        buttonText: .hex(0xF8F5EE),
        panel: .hex(0x111827, alpha: 0.88),
        text: .hex(0xF5F1E8),
        mutedText: .hex(0xA8B0C2),
        fontWeight: .semibold
    )

    public func color(for piece: PieceColor) -> PlatformColor {
        piece == .red ? redPiece : whitePiece
    }
}

public extension PlatformColor {
    static func hex(_ value: UInt32, alpha: CGFloat = 1) -> PlatformColor {
        PlatformColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
                      green: CGFloat((value >> 8) & 0xFF) / 255,
                      blue: CGFloat(value & 0xFF) / 255,
                      alpha: alpha)
    }

    func lighter(_ amount: CGFloat = 0.2) -> PlatformColor {
        blended(withFraction: amount, of: .white) ?? self
    }

    func darker(_ amount: CGFloat = 0.2) -> PlatformColor {
        blended(withFraction: amount, of: .black) ?? self
    }
}

/// Factory for the few material styles the kit uses.
public enum Materials {
    public static func glossy(_ color: PlatformColor, shininess: CGFloat = 60) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = color
        m.specular.contents = PlatformColor(white: 0.6, alpha: 1)
        m.shininess = shininess
        return m
    }

    public static func matte(_ color: PlatformColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = color
        return m
    }

    /// Unlit, optionally translucent material for overlays and highlights.
    public static func flat(_ color: PlatformColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        m.isDoubleSided = true
        m.writesToDepthBuffer = false
        m.blendMode = .alpha
        return m
    }
}
