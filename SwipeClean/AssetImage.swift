import Photos
import SwiftUI

struct AssetImage: View {
    enum Style { case card, thumb }

    let asset: PHAsset
    var style: Style = .card
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.secondarySystemBackground)
                if let image {
                    switch style {
                    case .card:
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .blur(radius: 40)
                            .opacity(0.6)
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: geo.size.width, height: geo.size.height)
                    case .thumb:
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                } else {
                    ProgressView()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .task(id: asset.localIdentifier) { load() }
    }

    private func load() {
        image = nil
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        let target = style == .card ? CGSize(width: 1200, height: 1600) : CGSize(width: 300, height: 300)
        let mode: PHImageContentMode = style == .card ? .aspectFit : .aspectFill
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: target,
            contentMode: mode,
            options: options
        ) { img, _ in
            if let img {
                DispatchQueue.main.async { image = img }
            }
        }
    }
}
