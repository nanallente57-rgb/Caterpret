// How often each look comes, and that none comes twice in a row (except Claude's usual one):
//   swiftc Sources/MascotLook.swift tests/mascot_look.swift -parse-as-library -o /tmp/look && /tmp/look
@main struct Test {
    static func main() {
        let n = 120_000
        func run(_ name: String, claude: Bool) {
            var look = MascotLook(), last: MascotPose?, count: [String: Int] = [:], repeats = 0, seen: [String] = [], early = 0
            for _ in 0..<n {
                look.roll()
                let p = look.pose(claude: claude, failed: false)
                if p == last, !(claude && p == .chibi) { repeats += 1 }
                if p != look.pose(claude: claude, failed: false) { repeats += 1 }        // stays for one capture
                if case .egg(let e) = p { count["egg", default: 0] += 1; if seen.count == MascotLook.eggs.count { seen = [] }; if seen.contains(e) { early += 1 }; seen.append(e) } else { count["\(p)", default: 0] += 1 }
                last = p
            }
            print(name, count.sorted { $0.key < $1.key }.map { "\($0.key) \(Int((Double($0.value) * 100 / Double(n)).rounded()))%" }.joined(separator: ", "), "| twice in a row:", repeats, "| surprise again before all were seen:", early)
        }
        run("Claude:      ", claude: true)
        run("GPT, Gemini: ", claude: false)
        var look = MascotLook(), last: [MascotPose] = [], repeats = 0, count: [String: Int] = [:]
        for _ in 0..<n { look.roll(); let p = [look.reading, look.pleased, look.sorry]; repeats += zip(p, last).filter { $0 == $1 }.count; last = p; p.forEach { count["\($0)", default: 0] += 1 } }
        print("translation: ", count.sorted { $0.key < $1.key }.map { "\($0.key) \(Int((Double($0.value) * 100 / Double(n)).rounded()))%" }.joined(separator: ", "), "| twice in a row:", repeats)
    }
}
