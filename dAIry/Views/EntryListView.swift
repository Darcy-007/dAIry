import SwiftUI
import CoreData
import Photos
import os.log

struct EntryListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @StateObject private var storageManager = EntryStorageManager()
    
    @State private var entries: [DairyEntry] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingError = false
    
    private let logger = Logger(subsystem: "com.dairy.app", category: "EntryListView")
    
    var body: some View {
        NavigationView {
            ZStack {
                if entries.isEmpty && !isLoading {
                    EmptyStateView()
                } else {
                    entryList
                }
                
                if isLoading {
                    LoadingView()
                }
            }
            .navigationTitle("dAIry")
            .refreshable {
                await loadEntries()
            }
            .task {
                await loadEntries()
            }
            .alert("Error", isPresented: $showingError) {
                Button("OK") { }
            } message: {
                Text(errorMessage ?? "An unknown error occurred")
            }
        }
    }
    
    private var entryList: some View {
        List(entries, id: \.objectID) { entry in
            NavigationLink(destination: EntryDetailView(entry: entry)) {
                EntryRowView(entry: entry)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
        .listStyle(PlainListStyle())
    }
    
    private func loadEntries() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let fetchedEntries = try await storageManager.fetchEntries()
            await MainActor.run {
                self.entries = fetchedEntries
                self.isLoading = false
            }
            logger.info("Successfully loaded \(fetchedEntries.count) entries")
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.showingError = true
                self.isLoading = false
            }
            logger.error("Failed to load entries: \(error.localizedDescription)")
        }
    }
}

// MARK: - Entry Row View

struct EntryRowView: View {
    let entry: DairyEntry
    
    private var formattedDate: String {
        guard let date = entry.date else { return "Unknown Date" }
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        return formatter.string(from: date)
    }
    
    private var previewText: String {
        let maxLength = 120
        let narrative = entry.narrative ?? "No content available"
        
        if narrative.count <= maxLength {
            return narrative
        } else {
            let endIndex = narrative.index(narrative.startIndex, offsetBy: maxLength)
            return String(narrative[..<endIndex]) + "..."
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(formattedDate)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                if entry.photoAssetID != nil {
                    Image(systemName: "photo")
                        .foregroundColor(.blue)
                        .font(.caption)
                }
                
                if entry.stepCount > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "figure.walk")
                            .font(.caption2)
                        Text("\(entry.stepCount)")
                            .font(.caption)
                    }
                    .foregroundColor(.green)
                }
            }
            
            Text(previewText)
                .font(.body)
                .foregroundColor(.secondary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Empty State View

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "book.closed")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No Diary Entries Yet")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            Text("Your daily entries will appear here once they're generated. Make sure to grant the necessary permissions and wait for your first entry at 11 PM.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button("Check Settings") {
                // This will be implemented when SettingsView is created
                // For now, this is a placeholder
            }
            .buttonStyle(.bordered)
            .foregroundColor(.blue)
        }
        .padding()
    }
}

// MARK: - Loading View

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            
            Text("Loading entries...")
                .font(.body)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground).opacity(0.8))
    }
}

// MARK: - Preview

struct EntryListView_Previews: PreviewProvider {
    static var previews: some View {
        let context = PersistenceController.preview.container.viewContext
        
        // Create sample entries for preview
        let sampleEntry1 = DairyEntry(context: context)
        sampleEntry1.date = Date()
        sampleEntry1.narrative = "Today was a wonderful day filled with activities. I went for a long walk in the park, had lunch with friends, and spent some time reading a great book. The weather was perfect and I felt really productive."
        sampleEntry1.stepCount = 8542
        sampleEntry1.photoAssetID = "sample-photo-id"
        sampleEntry1.createdAt = Date()
        
        let sampleEntry2 = DairyEntry(context: context)
        sampleEntry2.date = Calendar.current.date(byAdding: .day, value: -1, to: Date())
        sampleEntry2.narrative = "A quiet day at home working on various projects."
        sampleEntry2.stepCount = 3421
        sampleEntry2.createdAt = Date()
        
        return Group {
            EntryListView()
                .environment(\.managedObjectContext, context)
                .previewDisplayName("With Entries")
            
            EntryListView()
                .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
                .previewDisplayName("Empty State")
        }
    }
}