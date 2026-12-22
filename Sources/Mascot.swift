import SwiftUI

/// The characters in the windows. They come with the model: whoever's API key does the reading shows up by herself.
/// With a model on this Mac they hide; knocking on its heading in the settings finds them (LocalModelSection).
/// The pictures are fan art with a license of their own, see Resources/mascots/NOTICE.md
enum Mascot: String, CaseIterable, Identifiable {
    case claude, gpt, gemini
    /// Who keeps a local model company (nobody until found and picked), and whether the others come with their keys
    static let localKey = "mascot", cloudKey = "mascot.cloud"
    var id: String { rawValue }
    var name: String { switch self { case .claude: T("Claude 娘"); case .gpt: T("GPT 龍娘"); case .gemini: T("Gemini 娘") } }
    init(_ s: CloudService) { switch s { case .claude: self = .claude; case .openai: self = .gpt; case .gemini: self = .gemini } }

    @MainActor func image(_ pose: MascotPose) -> NSImage? { image(named: pose.file) }
    @MainActor func image(named file: String) -> NSImage? {
        let name = "\(rawValue)-\(file)"
        if let i = Self.loaded[name] { return i }
        let i = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "mascots").flatMap(NSImage.init(contentsOf:))
        Self.loaded[name] = i
        return i
    }
    @MainActor private static var loaded: [String: NSImage] = [:]
}

/// Who stands in the windows right now. Views keep one as a property: a new key or model brings the right one at once.
@MainActor
struct MascotChoice: DynamicProperty {
    @AppStorage(Mascot.localKey) private var local = ""
    @AppStorage(Mascot.cloudKey) private var withKeys = true
    @AppStorage(CloudService.keyedKey) private var keys = ""
    @AppStorage("engine") private var engine = ""
    @AppStorage("cloud.service") private var cloud = ""

    /// nil: nobody
    func who() -> Mascot? {
        _ = (engine, cloud, keys)
        let service = CloudService.current, online = Settings.engine == .cloud && service.hasKey
        guard let m = online ? (withKeys ? Mascot(service) : nil) : Mascot(rawValue: local) else { return nil }
        return m.image(.smile) == nil ? nil : m      // also when the pictures were taken out of the app
    }
}

/// She sits behind the upper edge of a card in the settings. A click sends her down, until only the tips of her hair, horns or
/// ears show, or brings her up again: then she keeps the windows company.
struct MascotPerch: View {
    let who: Mascot
    let up: Bool
    var leaving = false
    let click: () -> Void
    @State private var at = Place.below     // she comes up from below when she first appears
    @State private var near = false
    @Environment(\.accessibilityReduceMotion) private var still
    static let height: CGFloat = 56
    private enum Place { case below, peeking, up }

    var body: some View {
        if let i = who.image(near && up ? .grin : .smile) {
            let tall = Self.height - 5, spare: CGFloat = 8      // more of her below the edge, for when she jumps
            Button(action: click) {
                Image(nsImage: i).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(height: tall + spare)
                    .shadow(color: .black.opacity(0.22), radius: 1.2)       // white hair on a white page
                    .offset(y: at == .below ? tall + spare : at == .up ? spare : tall + spare - (near ? 24 : 16))
                    .frame(height: Self.height, alignment: .bottom).clipped()
                    .contentShape(Rectangle().offset(y: up ? 0 : Self.height - 22))
            }
            .buttonStyle(.plain)
            .onHover { over in withAnimation(still ? nil : .spring(duration: 0.25)) { near = over } }
            .onChange(of: leaving ? Place.below : up ? .up : .peeking, initial: true) { _, to in withAnimation(still ? nil : .spring(duration: 0.5, bounce: 0.42)) { at = to } }
            .help(up ? T("讓\(who.name)休息") : T("叫\(who.name)出來")).accessibilityLabel(who.name).accessibilityAddTraits(up ? .isSelected : [])
        }
    }
}

/// A picture that melts into the window: it fades towards the bottom and the left, so what lies on top stays readable.
struct MascotArt: View {
    let who: Mascot?
    let pose: MascotPose
    let height: CGFloat
    var width: CGFloat = .infinity
    /// Where the fade to the bottom begins and ends, as parts of the height
    var fade: (from: CGFloat, to: CGFloat) = (0.55, 1)
    /// How much of the width the fade at the left takes
    var side: CGFloat = 0.22

    var body: some View {
        if let i = who?.image(pose) {
            Image(nsImage: i).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(maxWidth: width, maxHeight: height).fixedSize(horizontal: width == .infinity, vertical: false)
                .mask(LinearGradient(stops: [.init(color: .black, location: fade.from), .init(color: .clear, location: fade.to)], startPoint: .top, endPoint: .bottom))
                .mask(LinearGradient(stops: [.init(color: side > 0 ? .clear : .black, location: 0), .init(color: .black, location: side)], startPoint: .leading, endPoint: .trailing))
                .id(i).transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: pose)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// Next to the captured formula. A surprise is a sticker of its own and stands free, the others fade into the window.
struct FormulaMascot: View {
    let who: Mascot?
    let look: MascotLook
    let failed: Bool

    var body: some View {
        let pose = look.pose(claude: who == .claude, failed: failed)
        switch pose {
        case .egg: MascotArt(who: who, pose: pose, height: 158, width: 150, fade: (0.84, 1), side: 0).frame(width: 150, height: 158, alignment: .bottom).padding(.top, 8).padding(.trailing, -4)
        default: MascotArt(who: who, pose: pose, height: 190, fade: (0.6, 0.98)).padding(.top, 5).padding(.trailing, -2)
        }
    }
}

/// At the bottom of the main window's sidebar: another look each time the window is opened
struct SidebarMascot: View {
    let who: Mascot?
    @State private var look = MascotLook.rolled

    var body: some View {
        let pose = look.pose(claude: who == .claude, failed: false)
        Group {
            switch pose {
            case .egg: MascotArt(who: who, pose: pose, height: 196, width: 186, fade: (0.88, 1), side: 0).padding(.bottom, 6)
            case .half: MascotArt(who: who, pose: .stand, height: 300, fade: (0.72, 1), side: 0)
            default: MascotArt(who: who, pose: pose, height: 230, fade: (0.8, 1), side: 0)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { if $0.object is MainWindow { look.roll() } }
    }
}
