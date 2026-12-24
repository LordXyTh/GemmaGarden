import SwiftUI
import SwiftData

/// The main dashboard screen showing scan history and a floating action button.
struct HomeView: View {
    @Query(sort: \PlantScan.timestamp, order: .reverse)
    private var scans: [PlantScan]

    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = HomeViewModel()
    @State private var showScanner = false

    var body: some View {
        NavigationStack {
            Group {
                if scans.isEmpty {
                    emptyState
                } else {
                    scanList
                }
            }
            .navigationTitle("GemmaGarden")
            .overlay(alignment: .bottomTrailing) {
                fab
            }
            .fullScreenCover(isPresented: $showScanner) {
                ScannerView()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Plants Scanned", systemImage: "leaf.circle")
        } description: {
            Text("No plants scanned yet. Tap + to start!")
        }
    }

    // MARK: - Scan List

    private var scanList: some View {
        List {
            ForEach(scans) { scan in
                PlantScanRow(scan: scan)
            }
            .onDelete(perform: deleteScans)
        }
        .listStyle(.plain)
    }

    // MARK: - Floating Action Button

    private var fab: some View {
        Button {
            showScanner = true
        } label: {
            Image(systemName: "plus")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(.green, in: Circle())
                .shadow(color: .green.opacity(0.3), radius: 8, y: 4)
        }
        .padding(24)
    }

    // MARK: - Actions

    private func deleteScans(at offsets: IndexSet) {
        for index in offsets {
            viewModel.deleteScan(scans[index], from: modelContext)
        }
    }
}

#Preview {
    HomeView()
        .modelContainer(for: PlantScan.self, inMemory: true)
}
