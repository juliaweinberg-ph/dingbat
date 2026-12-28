import AppKit
import SwiftUI

/// The Dingbat bat, drawn in code so the menu bar, the widget and the app icon all share one drawing.
/// Coordinates are y-down, as in the original SVG.
enum Bat {
    private static let ear = "M50 114C8 94 -8 48 7 4C9 -3 17 -5 23 -1C60 12 92 32 105 60Z"
    private static let earInside = "M53 99C19 80 5 46 13.5 9.5C47 17 78 34 93 60C80 66 65 79 53 99Z"
    /// A smaller opening, so the ear outline stays visible at menu bar size.
    private static let earInsideSmall = "M57 90C28 74 13 44 20 15C48 26 70 42 85 61C74 67 64 77 57 90Z"
    private static let head = "M120 46C160 46 186 69 186 102C186 128 172 143 158 155C147 165 135 171 120 171S93 165 82 155C68 143 54 128 54 102C54 69 80 46 120 46Z"
    private static let body = "M88 150C88 168 83 178 75 187C68 195 72 204 82 204H158C168 204 172 195 165 187C157 178 152 168 152 150Z"
    private static let wing = "M96 172C62 154 26 116 2 60C-20 98 -27 148 -15 200C-3 183 19 183 31 203C43 186 60 185 74 197C86 194 96 186 96 172Z"
    private static let clapper = "M105 209H135C134 219 128 225 120 225S106 219 105 209Z"
    private static let nose = "M113 135C117.7 132.3 122.3 132.3 127 135C126.3 139 124 141.7 120 143C116 141.7 113.7 139 113 135Z"
    private static let smile = "M107.5 150.5C115.8 156.3 124.2 156.3 132.5 150.5"
    private static let fang = "M110 152.5L118.1 154.5L113.7 162.4Z"

    /// Just the face, for small sizes. `simple` leaves out the nose and mouth, which clog up at menu bar size.
    static let face = makeFace(simple: false)
    static let simpleFace = makeFace(simple: true)
    /// The whole character: bell body, wings, sonar waves.
    static let full = makeFull()

    private static func makeFace(simple: Bool) -> CGPath {
        let shape = outline(path(head), earOpening: simple ? earInsideSmall : earInside)
        return simple ? eyes(on: shape, simple: true) : mouth(on: eyes(on: shape, simple: false))
    }

    private static func makeFull() -> CGPath {
        // The wings sit behind everything, and the head sits in front of the body, each with a thin gap.
        let chin = path(body).subtracting(grown(path(head)))
        let gap = grown(path(head).union(path(body)).union(placed(ear)).union(mirrored(placed(ear))))
        let wings = path(wing).union(mirrored(path(wing))).subtracting(gap)
        return makeFace(simple: false).union(chin).union(wings)
            .union(path(clapper))
            .union(stroke("M91 226C102 243 138 243 149 226", 5))
            .union(stroke("M73 234C93 263 147 263 167 234", 5))
    }

    private static func eyes(on face: CGPath, simple: Bool) -> CGPath {
        var shape = face
        for (x, look) in [(89.0, 1.2), (151.0, -1.2)] {
            shape = shape.subtracting(dot(x, 105, 21.5)).union(dot(x + look, 105.8, simple ? 12 : 17))
            if !simple {
                shape = shape.subtracting(dot(x + look + 6, 99.5, 6.6)).subtracting(dot(x + look - 6.5, 112, 3.3))
            }
        }
        return shape
    }

    private static func mouth(on face: CGPath) -> CGPath {
        let tooth = path(fang).union(stroke(fang, 2))
        return face.subtracting(path(nose)).subtracting(stroke(smile, 4.5))
            .subtracting(tooth).subtracting(mirrored(tooth))
    }

    private static func outline(_ head: CGPath, earOpening: String) -> CGPath {
        // Cut the ear openings last, so they bite into the head where they meet.
        let opening = placed(earOpening)
        return head.union(placed(ear)).union(mirrored(placed(ear)))
            .subtracting(opening).subtracting(mirrored(opening))
    }

    /// Ears are drawn wide, then made narrower and taller to suit the slim face.
    private static func placed(_ earPath: String) -> CGPath {
        var fit = CGAffineTransform(a: 0.71, b: 0, c: 0, d: 1.04, tx: 24.5, ty: -12.56)
        return path(earPath).copy(using: &fit)!
    }

    private static func grown(_ shape: CGPath) -> CGPath {
        shape.union(shape.copy(strokingWithWidth: 13, lineCap: .round, lineJoin: .round, miterLimit: 10))
    }

    private static func dot(_ x: Double, _ y: Double, _ r: Double) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil)
    }

    private static func stroke(_ d: String, _ width: CGFloat) -> CGPath {
        path(d).copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }

    private static func mirrored(_ p: CGPath) -> CGPath {
        var flip = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 240, ty: 0)
        return p.copy(using: &flip)!
    }

    /// Reads the small part of SVG path syntax used above: absolute M L H C S Z.
    private static func path(_ d: String) -> CGPath {
        let p = CGMutablePath()
        let scanner = Scanner(string: d)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,")
        func number() -> CGFloat { CGFloat(scanner.scanDouble() ?? 0) }
        func point() -> CGPoint { let x = number(); return CGPoint(x: x, y: number()) }
        var command: Character = "M"
        var control = CGPoint.zero
        while !scanner.isAtEnd {
            if let letter = scanner.scanCharacters(from: .letters) { command = letter.last! }
            switch command {
            case "M": p.move(to: point())
            case "L": p.addLine(to: point())
            case "H": p.addLine(to: CGPoint(x: number(), y: p.currentPoint.y))
            case "C":
                let first = point(); control = point()
                p.addCurve(to: point(), control1: first, control2: control)
            case "S":
                let from = p.currentPoint
                let first = CGPoint(x: 2 * from.x - control.x, y: 2 * from.y - control.y)
                control = point()
                p.addCurve(to: point(), control1: first, control2: control)
            default: p.closeSubpath()
            }
        }
        return p
    }

    /// Scales `shape` to fit and centre in `rect`.
    static func fitted(_ shape: CGPath, in rect: CGRect) -> CGPath {
        let box = shape.boundingBoxOfPath
        let scale = min(rect.width / box.width, rect.height / box.height)
        var move = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.midX, y: -box.midY)
        return shape.copy(using: &move)!
    }

    /// Menu bar version: a template image, so macOS colours it for light and dark menu bars.
    static func menuBarImage(silent: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            var shape = fitted(simpleFace, in: rect.insetBy(dx: 1, dy: 0.5))
            if silent {
                let slash = CGMutablePath()
                slash.move(to: CGPoint(x: 2, y: 2)); slash.addLine(to: CGPoint(x: 16, y: 16.5))
                shape = shape
                    .subtracting(slash.copy(strokingWithWidth: 4, lineCap: .round, lineJoin: .round, miterLimit: 10))
                    .union(slash.copy(strokingWithWidth: 1.5, lineCap: .round, lineJoin: .round, miterLimit: 10))
            }
            let context = NSGraphicsContext.current!.cgContext
            context.addPath(shape)
            context.setFillColor(.black)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = silent ? "Dingbat (silent)" : "Dingbat"
        return image
    }
}

struct BatFace: Shape {
    var simple = false
    func path(in rect: CGRect) -> Path { Path(Bat.fitted(simple ? Bat.simpleFace : Bat.face, in: rect)) }
}
