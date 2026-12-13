import passKit
import SwiftUI

struct EntryListView: View {
    let entries: [PasswordTableEntry]
    let host: String?
    let onSelect: (PasswordTableEntry) -> Void
    let onCancel: () -> Void

    @State private var query = ""

    private var suggested: [PasswordTableEntry] {
        guard let host, !host.isEmpty else { return [] }
        return entries.filter { $0.matches(host) }
    }

    private var searchResults: [PasswordTableEntry] {
        entries.filter { $0.matches(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    if !suggested.isEmpty {
                        Section("Suggested Passwords") { rows(suggested) }
                        Section("Other Passwords") { rows(entries.filter { entry in !suggested.contains { $0 === entry } }) }
                    } else {
                        rows(entries)
                    }
                } else {
                    rows(searchResults)
                }
            }
            .listStyle(.plain)
            .searchable(text: $query)
            .navigationTitle(host ?? "Pass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
        }
    }

    private func rows(_ list: [PasswordTableEntry]) -> some View {
        ForEach(list, id: \.passwordEntity.path) { entry in
            Button {
                onSelect(entry)
            } label: {
                VStack(alignment: .leading) {
                    Text(entry.title).foregroundStyle(.primary)
                    if !entry.subtitle.isEmpty {
                        Text(entry.subtitle).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
