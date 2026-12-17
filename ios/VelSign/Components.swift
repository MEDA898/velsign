import SwiftUI
import UIKit

struct ParticlesBackground: View {
    private let dots: [(x: CGFloat, y: CGFloat, size: CGFloat, speed: CGFloat, opacity: Double)] = {
        var arr: [(CGFloat, CGFloat, CGFloat, CGFloat, Double)] = []
        var seed: UInt64 = 1234567
        func rand() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) % 1000) / 1000.0
        }
        for _ in 0..<38 {
            arr.append((rand(), rand(), 1.5 + rand() * 2.5, 0.008 + rand() * 0.015, 0.15 + Double(rand()) * 0.35))
        }
        return arr
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for dot in dots {
                    let y = (dot.y + CGFloat(t) * dot.speed).truncatingRemainder(dividingBy: 1.0)
                    let rect = CGRect(
                        x: dot.x * size.width,
                        y: y * size.height,
                        width: dot.size,
                        height: dot.size
                    )
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(Color.white.opacity(dot.opacity))
                    )
                }
            }
        }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 24
    var borderColor: Color = Theme.cardBorder
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.cardFill)
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial.opacity(0.35))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
    }
}

struct PillBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.15))
            .clipShape(Capsule())
    }
}

struct FloatingTabBar: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                let selected = state.selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        state.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundColor(selected ? (state.accentBlue ? Theme.blue : Theme.green) : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selected ? (state.accentBlue ? Theme.blue : Theme.green).opacity(0.16) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            Capsule(style: .continuous)
                .fill(Color(hex: "111824").opacity(0.92))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
        )
    }
}

struct PrimarySplitButton: View {
    let title: String
    let subtitle: String
    let action: () -> Void
    let trailingAction: () -> Void
    var color: Color = Theme.green

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: 14) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 22, weight: .bold))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                        Text(subtitle)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .opacity(0.9)
                    }
                    Spacer()
                }
                .foregroundColor(.black)
                .padding(.horizontal, 20)
                .frame(height: 78)
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(Color.black.opacity(0.18))
                .frame(width: 1, height: 44)

            Button(action: trailingAction) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 64, height: 78)
            }
            .buttonStyle(.plain)
        }
        .background(
            LinearGradient(
                colors: [color, color.opacity(0.82)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: color.opacity(0.28), radius: 18, y: 8)
    }
}

struct ScreenHeader: View {
    let title: String
    let subtitle: String
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.green, Theme.greenDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                Image(systemName: "cube.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.black)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    if let badge {
                        PillBadge(text: badge, color: Theme.blue)
                    }
                    Image(systemName: "snowflake")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.blue.opacity(0.8))
                }
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer()
        }
    }
}
