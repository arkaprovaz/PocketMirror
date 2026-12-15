import AVFoundation
import SwiftUI

enum PlaygroundReaction: String, CaseIterable, Identifiable {
    case hearts = "❤️"
    case thumbsUp = "👍"
    case confetti = "🎉"
    case fire = "🔥"
    case sparkles = "✨"
    case balloons = "🎈"

    var id: String { rawValue }

    var nativeReactionType: AVCaptureReactionType? {
        switch self {
        case .hearts: return .heart
        case .thumbsUp: return .thumbsUp
        case .confetti: return .confetti
        case .fire: return .fireworks
        case .sparkles: return .lasers
        case .balloons: return .balloons
        }
    }
}

struct FloatingReactionParticle: Identifiable {
    let id = UUID()
    let emoji: String
    let startXFraction: CGFloat
    let scale: CGFloat
    let duration: Double
    let driftX: CGFloat
}

@MainActor
@Observable
final class ReactionAnimator {
    var particles: [FloatingReactionParticle] = []

    func burst(_ reaction: PlaygroundReaction) {
        let count = reaction == .confetti ? 14 : 9
        var created: [FloatingReactionParticle] = []
        for _ in 0..<count {
            let p = FloatingReactionParticle(
                emoji: reaction.rawValue,
                startXFraction: CGFloat.random(in: 0.15...0.85),
                scale: CGFloat.random(in: 0.85...1.45),
                duration: Double.random(in: 1.2...1.9),
                driftX: CGFloat.random(in: -36...36)
            )
            created.append(p)
        }
        particles.append(contentsOf: created)

        let idsToRemove = Set(created.map(\.id))
        Task {
            try? await Task.sleep(for: .seconds(2.1))
            particles.removeAll { idsToRemove.contains($0.id) }
        }
    }
}

struct ReactionOverlayView: View {
    let particles: [FloatingReactionParticle]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(particles) { particle in
                    SingleParticleView(particle: particle, containerSize: geo.size)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct SingleParticleView: View {
    let particle: FloatingReactionParticle
    let containerSize: CGSize

    @State private var animate = false

    var body: some View {
        Text(particle.emoji)
            .font(.system(size: 28 * particle.scale))
            .position(
                x: containerSize.width * particle.startXFraction + (animate ? particle.driftX : 0),
                y: animate ? containerSize.height * 0.12 : containerSize.height * 0.88
            )
            .opacity(animate ? 0 : 1)
            .scaleEffect(animate ? 1.15 : 0.6)
            .onAppear {
                withAnimation(.easeOut(duration: particle.duration)) {
                    animate = true
                }
            }
    }
}
