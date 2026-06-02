import Foundation
import CoreGraphics

public enum Theme {
    public struct RGBColor: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double
        public let opacity: Double

        public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.opacity = opacity
        }
    }

    public enum Palette {
        public static let boardLight = RGBColor(red: 0.933, green: 0.929, blue: 0.820)
        public static let boardDark = RGBColor(red: 0.467, green: 0.588, blue: 0.329)
        public static let table = RGBColor(red: 0.188, green: 0.204, blue: 0.180)
        public static let panel = RGBColor(red: 0.945, green: 0.941, blue: 0.902)
        public static let control = RGBColor(red: 0.859, green: 0.878, blue: 0.800)
        public static let accent = RGBColor(red: 0.565, green: 0.733, blue: 0.388)
        public static let warning = RGBColor(red: 0.843, green: 0.251, blue: 0.200)
        public static let darkText = RGBColor(red: 0.118, green: 0.129, blue: 0.118)
        public static let lightPiece = RGBColor(red: 0.973, green: 0.961, blue: 0.878)
        public static let darkPiece = RGBColor(red: 0.157, green: 0.169, blue: 0.157)
        public static let moveStripe = RGBColor(red: 0, green: 0, blue: 0, opacity: 0.045)
        public static let boardHighlight = RGBColor(red: 1.000, green: 0.859, blue: 0.286, opacity: 0.34)
        public static let modalScrim = RGBColor(red: 0, green: 0, blue: 0, opacity: 0.42)
    }

    public enum Typography {
        public static let titleSize: CGFloat = 20
        public static let headingSize: CGFloat = 14
        public static let bodySize: CGFloat = 13
        public static let moveSize: CGFloat = 14
        public static let coordinateSize: CGFloat = 12
    }

    public enum Spacing {
        public static let boardMargin: CGFloat = 24
        public static let panelPadding: CGFloat = 18
        public static let controlGap: CGFloat = 10
        public static let sectionGap: CGFloat = 14
        public static let squarePiecePadding: CGFloat = 6
    }

    public enum Radius {
        public static let control: CGFloat = 6
        public static let card: CGFloat = 8
        public static let modal: CGFloat = 8
    }

    public enum Animation {
        public static let pieceMoveDuration: Double = 0.18
    }
}

#if canImport(SwiftUI)
import SwiftUI

public extension Theme.RGBColor {
    var swiftUIColor: SwiftUI.Color {
        SwiftUI.Color(red: red, green: green, blue: blue, opacity: opacity)
    }
}
#endif
