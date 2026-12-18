import Photos
import SwiftUI

enum PhotoSource: String, CaseIterable, Identifiable {
    case all = "All Photos"
    case screenshots = "Screenshots"
    case recent = "Last 30 Days"
    case videos = "Videos"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "photo.on.rectangle"
        case .screenshots: return "camera.viewfinder"
        case .recent: return "clock"
        case .videos: return "video"
        }
    }

    var predicate: NSPredicate {
        let image = PHAssetMediaType.image.rawValue
        switch self {
        case .all:
            return NSPredicate(format: "mediaType == %ld", image)
        case .screenshots:
            return NSPredicate(
                format: "mediaType == %ld AND (mediaSubtypes & %ld) != 0",
                image,
                Int(PHAssetMediaSubtype.photoScreenshot.rawValue)
            )
        case .recent:
            let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            return NSPredicate(format: "mediaType == %ld AND creationDate >= %@", image, cutoff as NSDate)
        case .videos:
            return NSPredicate(format: "mediaType == %ld", PHAssetMediaType.video.rawValue)
        }
    }
}

struct Decision: Identifiable {
    let asset: PHAsset
    var deleted: Bool
    var id: String { asset.localIdentifier }
}

@MainActor
final class PhotoStore: ObservableObject {
    @Published private(set) var status: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var fetch: PHFetchResult<PHAsset>?
    @Published private(set) var history: [Decision] = []
    @Published var source: PhotoSource = .all {
        didSet { if source != oldValue { load() } }
    }
    @Published private(set) var lifetimeDeleted: Int = UserDefaults.standard.integer(forKey: "lifetimeDeleted")
    @Published private(set) var lifetimeBytes: Int64 = Int64(UserDefaults.standard.integer(forKey: "lifetimeBytes"))

    private var sizes: [String: Int64] = [:]

    init() {
        if hasAccess { load() }
    }

    // MARK: - Access

    var hasAccess: Bool { status == .authorized || status == .limited }

    func requestAccess() async {
        let result = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        status = result
        if hasAccess { load() }
    }

    // MARK: - Deck state

    var total: Int { fetch?.count ?? 0 }
    var currentIndex: Int { history.count }

    var current: PHAsset? {
        guard let fetch, currentIndex < fetch.count else { return nil }
        return fetch.object(at: currentIndex)
    }

    var next: PHAsset? {
        guard let fetch, currentIndex + 1 < fetch.count else { return nil }
        return fetch.object(at: currentIndex + 1)
    }

    var isFinished: Bool { total > 0 && currentIndex >= total }

    var toDelete: [PHAsset] { history.filter { $0.deleted }.map { $0.asset } }

    var freedBytes: Int64 {
        history.filter { $0.deleted }.reduce(0) { $0 + (sizes[$1.id] ?? 0) }
    }

    var freedText: String { Self.format(freedBytes) }
    var lifetimeText: String { "\(lifetimeDeleted) deleted · \(Self.format(lifetimeBytes)) freed" }

    // MARK: - Actions

    func decide(delete: Bool) {
        guard let asset = current else { return }
        if delete { sizes[asset.localIdentifier] = Self.fileSize(of: asset) }
        history.append(Decision(asset: asset, deleted: delete))
    }

    func undo() {
        _ = history.popLast()
    }

    func restore(_ asset: PHAsset) {
        if let i = history.firstIndex(where: { $0.id == asset.localIdentifier }) {
            history[i].deleted = false
        }
    }

    func commitDelete() async -> Bool {
        let list = toDelete
        guard !list.isEmpty else { return true }
        let bytes = freedBytes
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(list as NSArray)
            }
            let remaining = history.filter { !$0.deleted }
            reloadFetch()
            history = remaining
            lifetimeDeleted += list.count
            lifetimeBytes += bytes
            UserDefaults.standard.set(lifetimeDeleted, forKey: "lifetimeDeleted")
            UserDefaults.standard.set(Int(lifetimeBytes), forKey: "lifetimeBytes")
            return true
        } catch {
            return false
        }
    }

    // MARK: - Loading

    func load() {
        guard hasAccess else { return }
        history = []
        reloadFetch()
    }

    private func reloadFetch() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = source.predicate
        fetch = PHAsset.fetchAssets(with: options)
    }

    // MARK: - Helpers

    private static func fileSize(of asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        guard let first = resources.first,
              let number = first.value(forKey: "fileSize") as? NSNumber else { return 0 }
        return number.int64Value
    }

    static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
