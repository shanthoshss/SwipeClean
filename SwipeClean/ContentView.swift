import Photos
import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var store: PhotoStore

    var body: some View {
        if store.hasAccess {
            MainView()
        } else {
            PermissionView()
        }
    }
}

struct PermissionView: View {
    @EnvironmentObject var store: PhotoStore

    private var blocked: Bool { store.status == .denied || store.status == .restricted }

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "photo.stack")
                .font(.system(size: 72))
                .foregroundStyle(.tint)
            Text("SwipeClean")
                .font(.largeTitle.bold())
            Text("Swipe left to delete, right to keep. Nothing is removed until you review and confirm, and deleted photos stay in Recently Deleted for 30 days.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)
            Spacer()
            if blocked {
                Text("Photo access is turned off. Enable it in Settings to continue.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                Button("Allow Photo Access") {
                    Task { await store.requestAccess() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Spacer().frame(height: 24)
        }
        .padding()
    }
}

struct MainView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var command: SwipeCommand?
    @State private var showReview = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                header
                if store.total == 0 {
                    emptyState
                } else if store.isFinished {
                    finishedState
                } else {
                    deck
                    controls
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .navigationTitle("SwipeClean")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Picker("Source", selection: $store.source) {
                            ForEach(PhotoSource.allCases) { s in
                                Label(s.rawValue, systemImage: s.icon).tag(s)
                            }
                        }
                    } label: {
                        Label(store.source.rawValue, systemImage: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Review (\(store.toDelete.count))") { showReview = true }
                        .disabled(store.toDelete.isEmpty)
                }
            }
            .sheet(isPresented: $showReview) {
                ReviewView().environmentObject(store)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            ProgressView(value: Double(store.currentIndex), total: Double(max(store.total, 1)))
            HStack {
                Text("\(store.currentIndex) of \(store.total)")
                Spacer()
                if !store.toDelete.isEmpty {
                    Text("\(store.toDelete.count) marked · \(store.freedText)")
                        .foregroundStyle(.red)
                }
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var deck: some View {
        ZStack {
            if let next = store.next {
                AssetImage(asset: next, style: .card)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .scaleEffect(0.95)
                    .opacity(0.7)
            }
            if let current = store.current {
                SwipeCard(asset: current, command: $command) { delete in
                    store.decide(delete: delete)
                }
                .id(current.localIdentifier)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var controls: some View {
        HStack(spacing: 28) {
            circleButton("trash", color: .red) { command = .delete }
            circleButton("arrow.uturn.backward", color: .gray, size: 52) { store.undo() }
                .disabled(store.history.isEmpty)
                .opacity(store.history.isEmpty ? 0.4 : 1)
            circleButton("checkmark", color: .green) { command = .keep }
        }
    }

    private func circleButton(_ icon: String, color: Color, size: CGFloat = 64, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(color)
                .frame(width: size, height: size)
                .background(Circle().fill(color.opacity(0.14)))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
            Text("Nothing here")
                .font(.title3.bold())
            Text("No items in \(store.source.rawValue). Try another source from the menu.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    private var finishedState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "sparkles")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("All caught up")
                .font(.title.bold())
            if store.toDelete.isEmpty {
                Text("You kept everything in \(store.source.rawValue).")
                    .foregroundStyle(.secondary)
            } else {
                Text("\(store.toDelete.count) items marked · \(store.freedText)")
                    .foregroundStyle(.secondary)
                Button("Review & delete") { showReview = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
            }
            Button("Undo last") { store.undo() }
                .buttonStyle(.bordered)
            Text(store.lifetimeText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            Spacer()
        }
    }
}

struct ReviewView: View {
    @EnvironmentObject var store: PhotoStore
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var failed = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 4)]

    var body: some View {
        NavigationStack {
            Group {
                if store.toDelete.isEmpty {
                    Text("Nothing marked for deletion.")
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(store.toDelete, id: \.localIdentifier) { asset in
                                Button {
                                    store.restore(asset)
                                } label: {
                                    Color.clear
                                        .aspectRatio(1, contentMode: .fit)
                                        .overlay { AssetImage(asset: asset, style: .thumb) }
                                        .overlay(alignment: .topTrailing) {
                                            Image(systemName: "xmark.circle.fill")
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.6))
                                                .padding(4)
                                        }
                                        .clipped()
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(4)
                    }
                    Text("Tap a photo to keep it instead.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !store.toDelete.isEmpty {
                    Button {
                        busy = true
                        Task {
                            let ok = await store.commitDelete()
                            busy = false
                            if ok { dismiss() } else { failed = true }
                        }
                    } label: {
                        Text("Delete \(store.toDelete.count) items · \(store.freedText)")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                    .disabled(busy)
                    .padding()
                    .background(.bar)
                }
            }
            .navigationTitle("Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Couldn't delete", isPresented: $failed) {
                Button("OK") {}
            } message: {
                Text("Photos wasn't able to delete these items. Nothing was changed.")
            }
        }
    }
}
