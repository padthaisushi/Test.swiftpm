import Foundation

/// How the text is written into the target note.
enum ObsidianWriteMode: String, CaseIterable, Identifiable {
    case append
    case create
    case overwrite

    var id: String { rawValue }

    var label: String {
        switch self {
        case .append: return "追記"
        case .create: return "新規作成"
        case .overwrite: return "上書き"
        }
    }
}

/// Which mechanism is used to reach the vault.
enum ObsidianWriteMethod: String, CaseIterable, Identifiable {
    /// Opens the Obsidian app via `obsidian://new`.
    case uri
    /// Writes the Markdown file directly into the vault folder (no app switch).
    case folder

    var id: String { rawValue }

    var label: String {
        switch self {
        case .uri: return "Obsidian URL"
        case .folder: return "フォルダに直接"
        }
    }
}

enum ObsidianWriterError: LocalizedError {
    case emptyPath
    case noVaultFolder
    case cannotAccessFolder

    var errorDescription: String? {
        switch self {
        case .emptyPath: return "ノートのパスを入力してください。"
        case .noVaultFolder: return "設定で Vault フォルダを選択してください。"
        case .cannotAccessFolder: return "Vault フォルダにアクセスできません。設定でフォルダを選び直してください。"
        }
    }
}

enum ObsidianWriter {
    /// Normalizes "Inbox/メモ" into "Inbox/メモ.md" and strips leading/trailing slashes.
    static func normalizedNotePath(_ raw: String) throws -> String {
        var path = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while path.hasPrefix("/") { path.removeFirst() }
        while path.hasSuffix("/") { path.removeLast() }
        guard !path.isEmpty else { throw ObsidianWriterError.emptyPath }
        if !path.lowercased().hasSuffix(".md") {
            path += ".md"
        }
        return path
    }

    // MARK: - Obsidian URL scheme

    /// Builds an `obsidian://new` URL. See https://help.obsidian.md/Extending+Obsidian/Obsidian+URI
    static func uri(vault: String, notePath: String, content: String, mode: ObsidianWriteMode) throws -> URL {
        let path = try normalizedNotePath(notePath)
        // Obsidian expects the file path without the extension.
        let file = String(path.dropLast(3))

        var params: [(String, String)] = []
        let trimmedVault = vault.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedVault.isEmpty {
            params.append(("vault", trimmedVault))
        }
        params.append(("file", file))
        params.append(("content", content))
        switch mode {
        case .append: params.append(("append", "true"))
        case .overwrite: params.append(("overwrite", "true"))
        case .create: break
        }

        let query = params
            .map { "\($0.0)=\(percentEncode($0.1))" }
            .joined(separator: "&")
        return URL(string: "obsidian://new?\(query)")!
    }

    /// Strict RFC 3986 encoding so that `&`, `+`, `=`, `#` etc. inside the note survive.
    private static func percentEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    // MARK: - Direct folder access

    /// Resolves the saved security-scoped bookmark of the vault folder.
    static func resolveVaultFolder(bookmark: Data) throws -> (url: URL, refreshedBookmark: Data?) {
        var isStale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
        var refreshed: Data?
        if isStale {
            if url.startAccessingSecurityScopedResource() {
                defer { url.stopAccessingSecurityScopedResource() }
                refreshed = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
            }
        }
        return (url, refreshed)
    }

    static func makeBookmark(for folderURL: URL) throws -> Data {
        guard folderURL.startAccessingSecurityScopedResource() else {
            throw ObsidianWriterError.cannotAccessFolder
        }
        defer { folderURL.stopAccessingSecurityScopedResource() }
        return try folderURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// Writes the note into the vault folder and returns the vault-relative path that was written.
    @discardableResult
    static func writeToFolder(vaultURL: URL, notePath: String, content: String, mode: ObsidianWriteMode) throws -> String {
        var path = try normalizedNotePath(notePath)
        guard vaultURL.startAccessingSecurityScopedResource() else {
            throw ObsidianWriterError.cannotAccessFolder
        }
        defer { vaultURL.stopAccessingSecurityScopedResource() }

        let fm = FileManager.default
        var fileURL = vaultURL.appendingPathComponent(path)

        if mode == .create {
            // Same behaviour as Obsidian: "Note.md" -> "Note 1.md" if it already exists.
            let base = String(path.dropLast(3))
            var counter = 1
            while fm.fileExists(atPath: fileURL.path) {
                path = "\(base) \(counter).md"
                fileURL = vaultURL.appendingPathComponent(path)
                counter += 1
            }
        }

        try fm.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        var coordinatorError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: fileURL, options: .forMerging, error: &coordinatorError) { url in
            do {
                var text = content
                if mode == .append, fm.fileExists(atPath: url.path) {
                    let existing = try String(contentsOf: url, encoding: .utf8)
                    if existing.isEmpty {
                        text = content
                    } else if existing.hasSuffix("\n") {
                        text = existing + content
                    } else {
                        text = existing + "\n" + content
                    }
                }
                if !text.hasSuffix("\n") { text += "\n" }
                try text.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                writeError = error
            }
        }
        if let error = coordinatorError ?? writeError { throw error }
        return path
    }
}
