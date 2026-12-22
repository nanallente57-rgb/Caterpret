/// What each picture shows
enum MascotPose: Hashable {
    case chibi, half, stand, listen                                 // chibi and half (and stand) show the same gesture
    case focus, calm, smile, grin, shy, sad, pout, wow              // busts drawn alike, so one can turn into another
    case egg(String)                                                // Claude's surprises
    var file: String { if case .egg(let n) = self { "egg-\(n)" } else { "\(self)" } }
}

/// How the character looks for one capture (or until the main window is closed). It is rolled when a new one begins and
/// then stays, so nobody changes while the answer is being read. GPT and Gemini take turns between a chibi and a normal drawing. Claude is always a chibi: mostly the usual one, now and then a surprise.
struct MascotLook {
    static let eggs = ["magnifier", "typing", "writing_quill_fast", "reading_book", "paint", "idea", "binoculars", "music_headphones", "tea", "boba",
                       "cake", "noodles", "popcorn", "watermelon", "coffee_jitter", "cat_ears", "cheer", "crown", "starry_eyes", "thumbsup",
                       "yes_sign", "salute", "victory_flag", "star_hold", "whale_plush", "game_controller", "balloon", "bug_squash", "desk_sleep", "sparkle_ojou"]
    static let sorry = ["sweat", "cry", "dogeza", "soul_leave", "tired_flop", "panic"]
    /// How many captures have a surprise
    static let odds = 0.4

    private(set) var egg: (usual: String, sorry: String)?
    private var small = Bool.random()
    private var mood = Int.random(in: 0..<6)
    private var lastEgg = "", lastSorry = ""
    private var bag: [String] = [], sorryBag: [String] = []         // every surprise comes once before one comes again

    init() {}
    /// Always the same: for the README pictures
    init(egg: String?) { (small, mood) = (true, 0); if let egg { self.egg = (egg, Self.sorry[0]) } }

    static var rolled: MascotLook { var l = MascotLook(); l.roll(); return l }

    mutating func roll() {
        small.toggle()
        mood = (mood + (Bool.random() ? 1 : 5)) % 6                 // never a multiple of 2 or 3: no set repeats itself
        egg = Double.random(in: 0..<1) < Self.odds ? (Self.draw(&bag, Self.eggs, not: &lastEgg), Self.draw(&sorryBag, Self.sorry, not: &lastSorry)) : nil
    }
    private static func draw(_ bag: inout [String], _ all: [String], not last: inout String) -> String {
        if bag.isEmpty { bag = all.shuffled(); if bag.last == last { bag.swapAt(0, bag.count - 1) } }
        last = bag.removeLast()
        return last
    }

    /// The formula window and the main one
    func pose(claude: Bool, failed: Bool) -> MascotPose {
        guard claude else { return small ? .chibi : .half }
        return egg.map { .egg(failed ? $0.sorry : $0.usual) } ?? .chibi
    }
    /// The translation window
    var reading: MascotPose { [.focus, .calm][mood % 2] }
    var pleased: MascotPose { [.smile, .grin, .shy][mood % 3] }
    var sorry: MascotPose { [.sad, .pout, .wow][mood % 3] }
}
