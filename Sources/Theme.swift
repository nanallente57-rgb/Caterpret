import SwiftUI
import AppKit

/// 介面風格（設定 › 外觀）：和 Pearlite 同一套，只換 App 的外殼——側邊欄、背景、強調色、標題字。
/// 字幕條浮在影片上，永遠是深色，不受影響。
/// 沒選過（auto）：有角色在就用她的配色，她不在就用系統的。自己選過三種之一以後，角色來去都不會再動它。
enum UITheme: String, CaseIterable, Identifiable {
    case auto, native, zeiss, claude
    static let key = "uiTheme"
    static let own: [UITheme] = [.native, .zeiss, .claude]
    static var picked: UITheme { UITheme(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .auto }
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto, .native: T("系統")
        case .zeiss: T("冷色")
        case .claude: T("暖色")
        }
    }
    func look(with who: Mascot?) -> Look {
        switch self {
        case .auto: who?.look ?? .native
        case .native: .native
        case .zeiss: .zeiss
        case .claude: .claude
        }
    }
}

/// 一套配色；nil＝系統的
struct Look {
    enum Title { case plain, light, serif }
    let name: String
    var accent, paper, sidebar, glass: Color?
    var title = Title.plain
    /// 冷色和暖色是照淺色設計的，視窗固定淺色；角色的配色深淺都有
    var lightOnly = false
    /// 面板圖示的毛色
    var cat = CatCoat.calico

    static let native = Look(name: "native")
    /// 冷白實驗台、極細的線；藍色只用在選取和指示（參考 stringers 的 Zeiss 研究）
    static let zeiss = Look(name: "zeiss", accent: Theme.hex(0x0A4AB4), paper: Theme.hex(0xF4F6F9), sidebar: Theme.hex(0xE9EDF2), glass: Theme.hex(0xF2F5FA), title: .light, lightOnly: true, cat: .cow)
    /// 米白紙面、珊瑚色；標題用襯線（宋體）（參考 awesome-design-md 的 Claude 研究）。玻璃會把顏色變濃，所以用偏橘的米色，直接用紙色會變成橄欖綠
    static let claude = Look(name: "claude", accent: Theme.hex(0xCC785C), paper: Theme.hex(0xFAF9F5), sidebar: Theme.hex(0xF5F0E8), glass: Theme.hex(0xFFF6EF), title: .serif, lightOnly: true, cat: .ginger)
}

/// 從她們身上取的顏色：強調色＝頭髮或眼睛，紙色＝衣服
extension Mascot {
    var look: Look {
        switch self {
        case .claude: Look(name: "with-claude", accent: Theme.dynamic(light: 0xBC5630, dark: 0xD9703F), paper: Theme.dynamic(light: 0xFDF6EF, dark: 0x2B211C),
                           sidebar: Theme.dynamic(light: 0xF8E9DC, dark: 0x35281F), glass: Theme.dynamic(light: 0xFFEFE2, dark: 0x3A2A20), title: .serif, cat: .ginger)
        case .gpt: Look(name: "with-gpt", accent: Theme.dynamic(light: 0x6E6190, dark: 0x8F83B8), paper: Theme.dynamic(light: 0xFBFAFD, dark: 0x232227),
                        sidebar: Theme.dynamic(light: 0xF1EFF5, dark: 0x2B2930), glass: Theme.dynamic(light: 0xFAF8FD, dark: 0x2E2B35), title: .light, cat: .silver)
        case .gemini: Look(name: "with-gemini", accent: Theme.dynamic(light: 0x5A59C2, dark: 0x7B7AE2), paper: Theme.dynamic(light: 0xF3F3FE, dark: 0x1F1E33),
                           sidebar: Theme.dynamic(light: 0xE5E5FB, dark: 0x28274A), glass: Theme.dynamic(light: 0xEBEBFF, dark: 0x2C2B52), cat: .blue)
        }
    }
}

@MainActor
enum Theme {
    // ── 共用的樣子（整個 App 一致）──────────────────────────────────────
    /// 小圓角：輸入框、色票、縮圖、清單列、小按鈕
    static let radiusSmall: CGFloat = 6
    /// 卡片圓角：選圖小卡、最近的圖、選圖框
    static let radiusCard: CGFloat = 8
    /// 滑過：淡淡的灰底
    static let hoverFill = Color.primary.opacity(0.08)

    static var current: Look { UITheme.picked.look(with: MascotChoice().who()) }
    static var accent: Color { current.accent ?? .accentColor }
    /// 主視窗背景；nil＝系統的
    static var window: Color? { current.paper }
    static var windowScheme: ColorScheme? { current.lightOnly ? .light : nil }

    /// 大標題（工具名稱）
    static func titleFont(_ size: CGFloat) -> Font {
        switch current.title {
        case .serif: .custom("Songti TC", size: size + 1).weight(.bold)
        case .light: .system(size: size, weight: .medium)
        case .plain: .system(size: size, weight: .semibold)
        }
    }

    /// AppKit 視窗的底色（SwiftUI 的 containerBackground 只管 SwiftUI 自己開的視窗）
    static func paint(_ w: NSWindow) {
        w.backgroundColor = window.map { NSColor($0) } ?? .windowBackgroundColor
        w.appearance = windowScheme == .light ? NSAppearance(named: .aqua) : nil
    }

    // ── 工具 ──
    nonisolated static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    nonisolated static func nsHex(_ v: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    nonisolated static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { ap in
            ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? nsHex(dark) : nsHex(light)
        })
    }
}

extension View {
    /// 浮動視窗的底：系統的半透明材質；外部風格在上面鋪一層自己的紙色，還是透得出一點後面
    func panelSurface(_ material: NSVisualEffectView.Material) -> some View { background { PanelSurface(material: material) } }

    /// 選單列面板的底：系統的玻璃；外部風格只帶一點自己的顏色
    func panelGlass(radius: CGFloat) -> some View {
        background(Theme.window?.opacity(0.25) ?? .clear, in: .rect(cornerRadius: radius, style: .continuous))
            .glassEffect(Theme.current.glass.map { .regular.tint($0.opacity(0.5)) } ?? .regular, in: .rect(cornerRadius: radius, style: .continuous))
    }

    /// 整個視窗的內容都套這個：強調色、深淺色；換風格或換語言時整個重畫（資料都在 model 裡，不會掉）
    /// 設定視窗換配色時不重畫：打到一半的金鑰和角色的動作都在畫面裡
    func caterpretStyle(redraw: Bool = true) -> some View { modifier(CaterpretStyle(redraw: redraw)) }

    /// 側邊欄底色和圖示顏色（外部風格才換；側邊欄的圖示系統預設用系統強調色，要另外指定）
    @ViewBuilder func sidebarSurface() -> some View {
        if let c = Theme.current.sidebar {
            self.scrollContentBackground(.hidden).background(c)
        } else {
            self
        }
    }
}

private struct PanelSurface: View {
    let material: NSVisualEffectView.Material
    private let look = LookNow()       // 視窗開著時換風格也要跟著換
    var body: some View { ZStack { VisualEffect(material: material); look.now.paper?.opacity(0.65) } }
}

private struct CaterpretStyle: ViewModifier {
    let redraw: Bool
    private let look = LookNow()
    @AppStorage("uiLanguage") private var language = "zh-Hant"
    func body(content: Content) -> some View {
        let l = look.now
        content.tint(l.accent).preferredColorScheme(l.lightOnly ? .light : nil).id(redraw ? l.name + language : language)
            .onChange(of: l.name) { NSApp.windows.forEach { if $0 is MainWindow || $0 is GlassPanel || $0 is TranscriptWindow { Theme.paint($0) } } }
    }
}

/// 現在的配色；放在畫面裡，選了別的風格、角色來了或走了，畫面就跟著換
@MainActor
struct LookNow: DynamicProperty {
    @AppStorage(UITheme.key) private var picked = UITheme.auto.rawValue
    private let here = MascotChoice()
    var now: Look { (UITheme(rawValue: picked) ?? .auto).look(with: here.who()) }
}
