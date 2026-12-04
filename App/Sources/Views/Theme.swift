import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// 北欧の昼〜夕方の雪山：白い雪・濃い針葉樹・銅の管・木の湯船・温度で色が変わる湯
enum Theme {
    // 雪
    static let snow = Color(hex: 0xF6F4F0)
    static let snowShade = Color(hex: 0xDCE5EC)
    static let snowLine = Color(hex: 0xCAD6E0)
    static let snowDeep = Color(hex: 0xB7C7D4)
    // 空（昼から夕方の光。グラデーションは空にだけ使う）
    static let skyTop = Color(hex: 0x95B1D2)
    static let skyMid = Color(hex: 0xC8D2E5)
    static let skyLow = Color(hex: 0xF4D8C6)
    static let ridgeFar = Color(hex: 0xB9C6DA)
    static let ridgeNear = Color(hex: 0xE9EEF4)
    // 針葉樹
    static let fir = Color(hex: 0x2F4B40)
    static let firDeep = Color(hex: 0x1F352D)
    static let firLight = Color(hex: 0x5D7E6C)
    // 銅
    static let copper = Color(hex: 0xC07A4C)
    static let copperLight = Color(hex: 0xE8B48A)
    static let copperDeep = Color(hex: 0x8A4C2C)
    // 木
    static let wood = Color(hex: 0xA2734E)
    static let woodLight = Color(hex: 0xD3AA82)
    static let woodDeep = Color(hex: 0x6C4931)
    static let stone = Color(hex: 0x9AA3AA)
    static let stoneDeep = Color(hex: 0x6E777F)
    // 文字（真っ黒にしない）
    static let ink = Color(hex: 0x22342D)
    static let inkSoft = Color(hex: 0x56665F)
    static let paper = Color(hex: 0xFBF9F5)
    // 湯の温度
    static let hot = Color(hex: 0xEE8443)
    static let warm = Color(hex: 0xE9A3A2)
    static let cool = Color(hex: 0x86C7D9)
    static let star = Color(hex: 0xF0B548)
    /// 帰る・警告の小さな印だけ
    static let alert = Color(hex: 0xC9543E)

    // 角丸の段階
    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 22

    // 書体：丸ゴシック。題字と数字は太く、本文は medium
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static func label(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .medium, design: .rounded) }

    /// 温度 → 湯の色（冷たい＝水色、ぬるい＝桃、熱い＝橙）
    static func water(_ temp: Int) -> Color {
        let stops: [(Double, (Double, Double, Double))] = [
            (6, (0x86, 0xC7, 0xD9)), (22, (0xB9, 0xC8, 0xE4)), (36, (0xE9, 0xA3, 0xA2)), (52, (0xEF, 0x99, 0x66)), (75, (0xEE, 0x7C, 0x3A)),
        ]
        let t = Double(temp)
        var lo = stops[0], hi = stops[stops.count - 1]
        for k in 0..<(stops.count - 1) where t >= stops[k].0 && t <= stops[k + 1].0 {
            lo = stops[k]
            hi = stops[k + 1]
        }
        let x = hi.0 == lo.0 ? 0 : min(1, max(0, (t - lo.0) / (hi.0 - lo.0)))
        func m(_ a: Double, _ b: Double) -> Double { (a + (b - a) * x) / 255 }
        return Color(.sRGB, red: m(lo.1.0, hi.1.0), green: m(lo.1.1, hi.1.1), blue: m(lo.1.2, hi.1.2))
    }

    /// 帯の色（図鑑・札）
    static func band(_ b: Int) -> Color {
        [cool, Color(hex: 0xA9C3E0), warm, Color(hex: 0xEE9E73), hot][min(max(b, 0), 4)]
    }
}

/// 木の札のボタン（下に固定する主なボタン）
struct WoodButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(prominent ? 18 : 15, .bold))
            .foregroundStyle(prominent ? Theme.paper : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: prominent ? 54 : 48)
            .background {
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                    .fill(prominent ? Theme.copperDeep : Theme.paper)
                    .overlay(alignment: .bottom) {
                        // 下辺だけ厚く：押せる板に見せる
                        RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                            .stroke(prominent ? Theme.woodDeep : Theme.snowDeep, lineWidth: 1)
                    }
                    .shadow(color: (prominent ? Theme.woodDeep : Theme.snowDeep), radius: 0, y: configuration.isPressed ? 1 : 3)
            }
            .offset(y: configuration.isPressed ? 2 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 温度の札（小さな丸い札）
struct TempTag: View {
    let temp: Int
    var small = false
    var body: some View {
        Text(verbatim: "\(temp)°")
            .font(Theme.number(small ? 11 : 13))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, small ? 5 : 7)
            .padding(.vertical, small ? 1 : 2)
            .background(Capsule().fill(Theme.water(temp).opacity(0.45)))
            .overlay(Capsule().stroke(Theme.water(temp), lineWidth: 1))
    }
}
