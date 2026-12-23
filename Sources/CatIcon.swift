import SwiftUI

/// 面板左上角的圖示：和 App 圖示同一隻貓（icon/icon.html），毛色跟著現在的配色換，放在哪個角色的面板裡都不突兀
struct CatCoat {
    /// 截圖框的四個角：左耳、右耳、左下、右下
    let corners: [UInt32]
    let tile, face: UInt32

    /// 三花：App 圖示用的就是這隻
    static let calico = CatCoat(corners: [0xF2994A, 0x3B3331, 0x3B3331, 0xF2994A], tile: 0xFFF9EF, face: 0x2E2624)
    /// 奶牛貓
    static let cow = CatCoat(corners: [0x3B3331, 0x3B3331, 0xB4B8C4, 0xB4B8C4], tile: 0xFFFFFF, face: 0x2E2624)
    static let ginger = CatCoat(corners: [0xE0743A, 0x6B3420, 0x6B3420, 0xE0743A], tile: 0xFFF0E4, face: 0x4A2417)
    static let silver = CatCoat(corners: [0x544A70, 0x544A70, 0xB3A8D0, 0xB3A8D0], tile: 0xFBFAFF, face: 0x3A3350)
    static let blue = CatCoat(corners: [0x7F92FF, 0x4341A6, 0x4341A6, 0x7F92FF], tile: 0xF6F6FF, face: 0x2B2A6E)
}

struct CatIcon: View {
    let coat: CatCoat
    var size: CGFloat = 24

    var body: some View {
        Canvas { context, area in
            context.scaleBy(x: area.width / 412, y: area.height / 412)      // 座標和 icon.html 的一樣
            let line = StrokeStyle(lineWidth: 32, lineCap: .round, lineJoin: .round)
            for (i, path) in [Self.ear, Self.mirrored(Self.ear), Self.chin, Self.mirrored(Self.chin)].enumerated() {
                context.stroke(path, with: .color(Theme.hex(coat.corners[i])), style: line)
            }
            let face = GraphicsContext.Shading.color(Theme.hex(coat.face))
            for x in [132.0, 280] { context.fill(Path(ellipseIn: CGRect(x: x - 20, y: 192, width: 40, height: 40)), with: face) }
            context.stroke(Self.mouth, with: face, style: StrokeStyle(lineWidth: 15, lineCap: .round))
        }
        .background(Theme.hex(coat.tile), in: .rect(cornerRadius: size * 93 / 412, style: .continuous))
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.14), radius: 1.5, y: 0.5)
        .accessibilityHidden(true)
    }

    private static let ear = Path { p in
        p.move(to: CGPoint(x: 62, y: 184)); p.addLine(to: CGPoint(x: 62, y: 96))
        p.addCurve(to: CGPoint(x: 110, y: 74), control1: CGPoint(x: 62, y: 66), control2: CGPoint(x: 86, y: 58)); p.addLine(to: CGPoint(x: 148, y: 100))
    }
    private static let chin = Path { p in
        p.move(to: CGPoint(x: 62, y: 268)); p.addLine(to: CGPoint(x: 62, y: 286))
        p.addArc(tangent1End: CGPoint(x: 62, y: 350), tangent2End: CGPoint(x: 126, y: 350), radius: 64); p.addLine(to: CGPoint(x: 152, y: 350))
    }
    /// × 的嘴
    private static let mouth = Path { p in
        p.move(to: CGPoint(x: 187, y: 218)); p.addLine(to: CGPoint(x: 225, y: 256)); p.move(to: CGPoint(x: 225, y: 218)); p.addLine(to: CGPoint(x: 187, y: 256))
    }
    private static func mirrored(_ p: Path) -> Path { p.applying(CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 412, ty: 0)) }
}
