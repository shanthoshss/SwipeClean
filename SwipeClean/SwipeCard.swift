import Photos
import SwiftUI
import UIKit

enum SwipeCommand {
    case keep, delete
}

struct SwipeCard: View {
    let asset: PHAsset
    @Binding var command: SwipeCommand?
    let onDecision: (Bool) -> Void

    @State private var offset: CGSize = .zero
    @State private var decided = false
    private let threshold: CGFloat = 110

    var body: some View {
        let progress = max(-1, min(1, offset.width / threshold))
        ZStack {
            AssetImage(asset: asset, style: .card)

            VStack {
                HStack {
                    stamp("KEEP", color: .green, angle: -12)
                        .opacity(Double(max(progress, 0)))
                    Spacer()
                    stamp("DELETE", color: .red, angle: 12)
                        .opacity(Double(max(-progress, 0)))
                }
                .padding(24)
                Spacer()
            }

            if asset.mediaType == .video {
                VStack {
                    Spacer()
                    HStack {
                        Label(durationText, systemImage: "play.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                        Spacer()
                    }
                    .padding(16)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
        .offset(x: offset.width, y: offset.height * 0.25)
        .rotationEffect(.degrees(Double(offset.width) / 18))
        .gesture(drag)
        .onChange(of: command) { cmd in
            guard let cmd else { return }
            command = nil
            fling(cmd == .delete ? -1 : 1)
        }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { offset = $0.translation }
            .onEnded { value in
                if value.translation.width > threshold {
                    fling(1)
                } else if value.translation.width < -threshold {
                    fling(-1)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { offset = .zero }
                }
            }
    }

    private func fling(_ direction: CGFloat) {
        guard !decided else { return }
        decided = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeOut(duration: 0.22)) {
            offset = CGSize(width: direction * 700, height: 0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            onDecision(direction < 0)
        }
    }

    private var durationText: String {
        let s = Int(asset.duration)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func stamp(_ text: String, color: Color, angle: Double) -> some View {
        Text(text)
            .font(.title.weight(.heavy))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 4))
            .rotationEffect(.degrees(angle))
    }
}
