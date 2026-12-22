import AppKit
import SwiftUI

/// One thing she does at the caption bar. Always one whole picture of her: nothing is put together from pieces.
struct CaptionPose: Equatable {
    enum Way { case sit, lean, beside, hang, swing }
    /// The end of the bar she looks round
    enum Edge { case leading, trailing }

    let name: String
    let way: Way
    var tall: CGFloat
    /// How much of the picture is above the rail: the rest stays behind it, or hangs down in front of it when she sits.
    /// On the swing, above the board. Beside the bar: how much of its width is behind the bar.
    let line: CGFloat
    var over: CGFloat = 0           // what is below the rail comes over it once she is up: her fingers, the skirt of a sleeper
    var edge = Edge.leading
    var grip: CGPoint?              // where the rope meets the picture
    var hangs = false               // and goes on below it
    var asleep: CGPoint?            // z z z
    var egg = false                 // now and then

    var id: String { "\(way) \(name)" }
    func scaled(_ k: CGFloat) -> CaptionPose { var p = self; p.tall *= k; p.over *= k; return p }
}

extension Mascot {
    /// What is left of her when she hides behind the rail: the top of this picture
    var captionHiding: (name: String, tall: CGFloat, shows: CGFloat) {
        switch self { case .claude: ("peek", 88, 27); case .gpt: ("peek", 84, 27); case .gemini: ("peek", 78, 27) }
    }

    /// `tall` makes her head as large in every picture as it is in the one that hides. On a column and under the bar all of them are
    /// smaller, by the same amount: CaptionFigure.scale. Behind the rail or on the swing, that is all she does;
    /// only Claude jumps up on it now and then, to see what the captions are about, and falls flat on it when she is tired.
    var captionPoses: [CaptionPose] {
        func lean(_ n: String, _ l: CGFloat, _ t: CGFloat, over: CGFloat = 0) -> CaptionPose { CaptionPose(name: n, way: .lean, tall: t, line: l, over: over) }
        func swing(_ n: String, _ l: CGFloat, _ t: CGFloat) -> CaptionPose { CaptionPose(name: n, way: .swing, tall: t, line: l) }
        func sleep(_ n: String, _ w: CaptionPose.Way, _ l: CGFloat, _ t: CGFloat, _ x: CGFloat, _ y: CGFloat) -> CaptionPose { CaptionPose(name: n, way: w, tall: t, line: l, over: w == .lean ? t * (1 - l) : 0, asleep: CGPoint(x: x, y: y)) }
        switch self {
        case .claude: return [
            lean("edge", 0.965, 91), lean("peek", 0.945, 88), lean("boba", 0.69, 164), lean("notebook", 0.64, 164),
            CaptionPose(name: "popcorn", way: .sit, tall: 164, line: 0.93, egg: true), CaptionPose(name: "melon", way: .sit, tall: 164, line: 0.92, egg: true),
            CaptionPose(name: "left", way: .beside, tall: 166, line: 0.03, over: 4, edge: .trailing), CaptionPose(name: "right", way: .beside, tall: 164, line: 0.035, over: 4, edge: .leading),
            CaptionPose(name: "rope", way: .hang, tall: 220, line: 0, grip: CGPoint(x: 0.202, y: 0.034), hangs: true),
            swing("notebook", 0.885, 164), swing("book", 0.885, 161), swing("boba", 0.90, 164), swing("tea", 0.87, 167), swing("phone", 0.90, 164), swing("knees", 0.90, 161),
            sleep("flop", .sit, 0.93, 100, 0.20, 0.10), sleep("pillow", .swing, 0.86, 164, 0.80, 0.02)]
        case .gpt: return [
            lean("think", 0.76, 168), lean("shy", 0.79, 168), lean("bored", 0.81, 168), lean("peek", 0.933, 84, over: 4.8),
            CaptionPose(name: "moon", way: .hang, tall: 214, line: 0, grip: CGPoint(x: 0.53, y: 0.012)), swing("write", 0.93, 155), swing("chin", 0.90, 155), swing("wonder", 0.90, 152),
            sleep("sleep", .lean, 0.84, 133, 0.74, 0.16), sleep("doze", .swing, 0.86, 158, 0.80, 0.04)]
        case .gemini: return [
            lean("tea", 0.87, 156), lean("cheer", 0.80, 161), lean("lens", 0.86, 156), lean("peek", 0.949, 78, over: 4.2),
            swing("write", 0.74, 172), swing("quill", 0.74, 167), swing("chin", 0.74, 183), swing("wonder", 0.76, 172),
            sleep("sleep", .lean, 0.90, 137, 0.66, 0.10), sleep("curl", .swing, 0.84, 167, 0.76, 0.06)]
        }
    }
}
