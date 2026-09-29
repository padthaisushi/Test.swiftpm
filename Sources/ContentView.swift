import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @AppStorage("obsidian.method") private var methodRaw = ObsidianWriteMethod.uri.rawValue
    @AppStorage("obsidian.vaultName") private var vaultName = ""
    @AppStorage("obsidian.vaultBookmark") private var vaultBookmark = Data()
    @AppStorage("obsidian.notePath") private var notePath = "Inbox"
    @AppStorage("obsidian.addTimestamp") private var addTimestamp = true

    @Environment(\.openURL) private var openURL

    @State private var text = ""
    @State private var mode: ObsidianWriteMode = .append
    @State private var status: String?
    @State private var isError = false
    @State private var showSettings = false

    private var method: ObsidianWriteMethod {
        ObsidianWriteMethod(rawValue: methodRaw) ?? .uri
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("書き込み先") {
                    TextField("ノートのパス (例: Inbox/メモ)", text: $notePath)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("モード", selection: $mode) {
                        ForEach(ObsidianWriteMode.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Toggle("日時を先頭に付ける", isOn: $addTimestamp)
                }

                Section("内容") {
                    TextEditor(text: $text)
                        .frame(minHeight: 200)
                }

                Section {
                    Button {
                        send()
                    } label: {
                        Label("Obsidian に書き込む", systemImage: "square.and.pencil")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } footer: {
                    if let status {
                        Text(status).foregroundStyle(isError ? .red : .green)
                    } else {
                        Text("方法: \(method.label)")
                    }
                }
            }
            .navigationTitle("Obsidian メモ")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var composedContent: String {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard addTimestamp else { return body }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return "## \(formatter.string(from: Date()))\n\(body)"
    }

    private func send() {
        status = nil
        do {
            switch method {
            case .uri:
                let url = try ObsidianWriter.uri(vault: vaultName, notePath: notePath, content: composedContent, mode: mode)
                openURL(url) { accepted in
                    if accepted {
                        report("Obsidian に送信しました。")
                        text = ""
                    } else {
                        report("Obsidian を開けませんでした。アプリがインストールされているか確認してください。", error: true)
                    }
                }
            case .folder:
                guard !vaultBookmark.isEmpty else { throw ObsidianWriterError.noVaultFolder }
                let resolved = try ObsidianWriter.resolveVaultFolder(bookmark: vaultBookmark)
                if let refreshed = resolved.refreshedBookmark { vaultBookmark = refreshed }
                let written = try ObsidianWriter.writeToFolder(vaultURL: resolved.url, notePath: notePath, content: composedContent, mode: mode)
                report("\(written) に書き込みました。")
                text = ""
            }
        } catch {
            report(error.localizedDescription, error: true)
        }
    }

    private func report(_ message: String, error: Bool = false) {
        status = message
        isError = error
    }
}

struct SettingsView: View {
    @AppStorage("obsidian.method") private var methodRaw = ObsidianWriteMethod.uri.rawValue
    @AppStorage("obsidian.vaultName") private var vaultName = ""
    @AppStorage("obsidian.vaultBookmark") private var vaultBookmark = Data()
    @AppStorage("obsidian.vaultFolderName") private var vaultFolderName = ""

    @Environment(\.dismiss) private var dismiss
    @State private var showPicker = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("方法", selection: $methodRaw) {
                        ForEach(ObsidianWriteMethod.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Obsidian URL: Obsidian アプリを開いて書き込みます。\nフォルダに直接: Vault フォルダ内の .md ファイルをアプリを切り替えずに更新します。")
                }

                if methodRaw == ObsidianWriteMethod.uri.rawValue {
                    Section {
                        TextField("Vault 名", text: $vaultName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } footer: {
                        Text("空欄の場合は Obsidian で最後に開いた Vault に書き込まれます。")
                    }
                } else {
                    Section {
                        LabeledContent("Vault フォルダ", value: vaultFolderName.isEmpty ? "未選択" : vaultFolderName)
                        Button("フォルダを選択…") { showPicker = true }
                    } footer: {
                        Text("ファイルアプリで「このiPhone内/Obsidian/<Vault名>」や iCloud Drive の Vault フォルダを選んでください。")
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("設定")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let url):
                    do {
                        vaultBookmark = try ObsidianWriter.makeBookmark(for: url)
                        vaultFolderName = url.lastPathComponent
                        errorMessage = nil
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
