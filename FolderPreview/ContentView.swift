//
//  ContentView.swift
//  FolderPreview
//
//  Created by Adnann Muratovic on 02.01.26.
//

import SwiftUI

struct ContentView: View {
    @State private var extensionEnabled = false
    @State private var checkingStatus = true

    var body: some View {
        VStack(spacing: 24) {
            // App Icon
            ZStack {
                Image(systemName: "folder.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(extensionEnabled ? .green : .blue)

                Image(systemName: extensionEnabled ? "checkmark.circle.fill" : "questionmark.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.white, extensionEnabled ? .green : .blue)
                    .offset(x: 24, y: 20)
            }
            .animation(.easeInOut(duration: 0.3), value: extensionEnabled)

            // Title
            Text("FolderPreview")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("Quick Look for Folders & ZIP Archives")
                .font(.headline)
                .foregroundColor(.secondary)

            // Status Badge
            if checkingStatus {
                ProgressView()
                    .scaleEffect(0.8)
            } else {
                StatusBadge(isEnabled: extensionEnabled)
            }

            Divider()
                .padding(.horizontal, 40)

            if extensionEnabled {
                // Ready to use
                VStack(spacing: 16) {
                    Text("Ready to Use")
                        .font(.headline)
                        .foregroundColor(.green)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: "1.circle.fill")
                                .foregroundColor(.blue)
                            Text("Select a folder or ZIP file in Finder")
                        }

                        HStack(spacing: 12) {
                            Image(systemName: "2.circle.fill")
                                .foregroundColor(.blue)
                            Text("Press Space to preview contents")
                        }
                    }
                    .font(.body)
                }
            } else {
                // Setup instructions
                VStack(alignment: .leading, spacing: 16) {
                    Text("How to Enable")
                        .font(.headline)

                    InstructionRow(number: 1, text: "Open System Settings")
                    InstructionRow(number: 2, text: "Go to General → Login Items & Extensions")
                    InstructionRow(number: 3, text: "Click FolderPreview, enable Quick Look")
                }
                .padding(.horizontal, 20)

                // Open Settings Button
                Button(action: openExtensionSettings) {
                    Label("Open Extension Settings", systemImage: "gear")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            Spacer()

            // Refresh & Footer
            HStack {
                Button(action: checkExtensionStatus) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh status")

                Spacer()

                Text("Version 1.0")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
        }
        .padding(32)
        .frame(minWidth: 420, minHeight: 480)
        .onAppear {
            checkExtensionStatus()
        }
    }

    private func openExtensionSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") {
            NSWorkspace.shared.open(url)
        }
    }

    private func checkExtensionStatus() {
        checkingStatus = true

        // Check if the extension is enabled by looking for it in the PlugIns
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // Simple heuristic: check if extension exists in app bundle
            if let plugInsURL = Bundle.main.builtInPlugInsURL {
                let extensionURL = plugInsURL.appendingPathComponent("PreviewExtension.appex")
                extensionEnabled = FileManager.default.fileExists(atPath: extensionURL.path)
            }
            checkingStatus = false
        }
    }
}

struct StatusBadge: View {
    let isEnabled: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isEnabled ? Color.green : Color.orange)
                .frame(width: 8, height: 8)

            Text(isEnabled ? "Extension Installed" : "Setup Required")
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill((isEnabled ? Color.green : Color.orange).opacity(0.15))
        )
    }
}

struct InstructionRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(.blue))

            Text(text)
                .font(.body)
        }
    }
}

#Preview {
    ContentView()
}
