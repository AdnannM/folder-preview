//
//  FileListView.swift
//  FolderPreview
//
//  Created by Adnann Muratovic on 02.01.26.
//

import SwiftUI
import AppKit
import Combine

// MARK: - Tree Node Model
class TreeNode: Identifiable, ObservableObject {
    let id = UUID()
    let item: FileItem
    let depth: Int
    @Published var isExpanded: Bool = false
    @Published var children: [TreeNode]? = nil
    @Published var isLoading: Bool = false

    var onUpdate: (() -> Void)?
    private var childCancellables: [AnyCancellable] = []

    init(item: FileItem, depth: Int = 0) {
        self.item = item
        self.depth = depth
    }

    func loadChildren() {
        guard item.isDirectory, children == nil else { return }
        isLoading = true

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            do {
                let childItems = try FolderReader.readContents(of: self.item.url)
                let childNodes = childItems.map { TreeNode(item: $0, depth: self.depth + 1) }

                DispatchQueue.main.async {
                    // Set up child observation
                    self.childCancellables.removeAll()
                    for child in childNodes {
                        child.onUpdate = { [weak self] in
                            self?.onUpdate?()
                        }
                        let cancellable = child.objectWillChange.sink { [weak self] _ in
                            self?.onUpdate?()
                        }
                        self.childCancellables.append(cancellable)
                    }

                    self.children = childNodes
                    self.isLoading = false
                    self.onUpdate?()
                }
            } catch {
                DispatchQueue.main.async {
                    self.children = []
                    self.isLoading = false
                    self.onUpdate?()
                }
            }
        }
    }
}

// MARK: - Main View
struct FileListView: View {
    let title: String
    let itemCount: Int
    let items: [FileItem]
    let rootURL: URL?
    let currentURL: URL?
    let onNavigate: ((URL) -> Void)?
    let onGoBack: (() -> Void)?
    let canGoBack: Bool

    @StateObject private var viewModel: TreeViewModel
    @State private var totalSize: Int64? = nil

    init(
        title: String,
        itemCount: Int,
        items: [FileItem],
        rootURL: URL? = nil,
        currentURL: URL? = nil,
        canGoBack: Bool = false,
        onNavigate: ((URL) -> Void)? = nil,
        onGoBack: (() -> Void)? = nil
    ) {
        self.title = title
        self.itemCount = itemCount
        self.items = items
        self.rootURL = rootURL
        self.currentURL = currentURL ?? rootURL
        self.canGoBack = canGoBack
        self.onNavigate = onNavigate
        self.onGoBack = onGoBack
        self._viewModel = StateObject(wrappedValue: TreeViewModel(items: items))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header with breadcrumb and total size
            HeaderView(
                title: title,
                itemCount: itemCount,
                folderURL: currentURL,
                totalSize: totalSize
            )

            Divider()
                .opacity(0.5)

            // Column headers
            ColumnHeaderView()

            Divider()
                .opacity(0.3)

            // Tree list
            if viewModel.rootNodes.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "folder")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary.opacity(0.4))
                    Text("Empty Folder")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(viewModel.flattenedNodes.enumerated()), id: \.element.id) { index, node in
                            TreeRowView(node: node, isAlternate: index % 2 == 1)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Divider()
                .opacity(0.5)

            // Bottom toolbar
            BottomToolbar(url: currentURL)
        }
        .frame(minWidth: 580, minHeight: 420)
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            calculateTotalSize()
        }
    }

    private func calculateTotalSize() {
        guard let url = currentURL else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let size = FolderSizeCalculator.calculateSize(of: url)
            DispatchQueue.main.async {
                self.totalSize = size
            }
        }
    }
}

// MARK: - Tree View Model
class TreeViewModel: ObservableObject {
    @Published var rootNodes: [TreeNode] = []
    @Published private var updateTrigger: UUID = UUID()
    private var cancellables: [AnyCancellable] = []

    init(items: [FileItem]) {
        let nodes = items.map { TreeNode(item: $0, depth: 0) }
        self.rootNodes = nodes
        setupObservation(for: nodes)
    }

    private func setupObservation(for nodes: [TreeNode]) {
        for node in nodes {
            node.onUpdate = { [weak self] in
                DispatchQueue.main.async {
                    self?.updateTrigger = UUID()
                }
            }
            let cancellable = node.objectWillChange.sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.updateTrigger = UUID()
                }
            }
            cancellables.append(cancellable)
        }
    }

    var flattenedNodes: [TreeNode] {
        _ = updateTrigger // Force dependency on trigger
        var result: [TreeNode] = []
        for node in rootNodes {
            flatten(node: node, into: &result)
        }
        return result
    }

    private func flatten(node: TreeNode, into result: inout [TreeNode]) {
        result.append(node)
        if node.isExpanded, let children = node.children {
            for child in children {
                flatten(node: child, into: &result)
            }
        }
    }
}

// MARK: - Tree Row View
struct TreeRowView: View {
    @ObservedObject var node: TreeNode
    let isAlternate: Bool
    @State private var isHovering = false

    init(node: TreeNode, isAlternate: Bool = false) {
        self.node = node
        self.isAlternate = isAlternate
    }

    var body: some View {
        HStack(spacing: 0) {
            // Indentation + Disclosure
            HStack(spacing: 0) {
                // Indentation
                Color.clear
                    .frame(width: CGFloat(node.depth) * 22)

                // Disclosure triangle
                if node.item.isDirectory {
                    Button(action: toggleExpand) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                            .frame(width: 18, height: 18)
                            .rotationEffect(.degrees(node.isExpanded ? 90 : 0))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .animation(.easeInOut(duration: 0.2), value: node.isExpanded)
                } else {
                    Color.clear.frame(width: 18)
                }
            }

            // Icon - bigger size
            Image(nsImage: node.item.icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 20, height: 20)
                .padding(.leading, 4)

            // Name
            Text(node.item.name)
                .font(.system(size: 13))
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.leading, 10)

            Spacer(minLength: 16)

            // Loading indicator
            if node.isLoading {
                ProgressView()
                    .scaleEffect(0.5)
                    .frame(width: 16, height: 16)
                    .padding(.trailing, 8)
            }

            // Size
            Text(node.item.formattedSize)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .frame(width: 85, alignment: .trailing)

            // Spacer between columns
            Spacer()
                .frame(width: 28)

            // Date
            Text(node.item.formattedDate)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .frame(width: 145, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 34)
        .background(backgroundColor)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
        .onTapGesture {
            if node.item.isDirectory {
                toggleExpand()
            }
        }
    }

    private var backgroundColor: Color {
        if isHovering {
            return Color(NSColor.selectedContentBackgroundColor).opacity(0.4)
        }
        if isAlternate {
            return Color(NSColor.separatorColor).opacity(0.05)
        }
        return Color.clear
    }

    private func toggleExpand() {
        if node.isExpanded && node.children == nil {
            node.loadChildren()
        } else if !node.isExpanded && node.children == nil {
            node.loadChildren()
        }

        withAnimation(.easeInOut(duration: 0.2)) {
            node.isExpanded.toggle()
        }

        // Force view refresh
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            node.objectWillChange.send()
        }
    }
}

// MARK: - Header View
struct HeaderView: View {
    let title: String
    let itemCount: Int
    let folderURL: URL?
    let totalSize: Int64?

    init(title: String, itemCount: Int, folderURL: URL? = nil, totalSize: Int64? = nil) {
        self.title = title
        self.itemCount = itemCount
        self.folderURL = folderURL
        self.totalSize = totalSize
    }

    private var breadcrumbPath: String? {
        guard let url = folderURL else { return nil }
        let components = url.pathComponents
        // Get last 2-3 parent components for context
        if components.count > 2 {
            let relevantComponents = components.suffix(3).dropLast()
            return relevantComponents.joined(separator: " / ")
        }
        return nil
    }

    private var formattedTotalSize: String? {
        guard let size = totalSize else { return nil }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Breadcrumb path
            if let breadcrumb = breadcrumbPath {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text(breadcrumb)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.8))
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 4)
            }

            // Main header
            HStack(spacing: 14) {
                // Folder icon with subtle shadow
                ZStack {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.85), Color.blue],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: .blue.opacity(0.25), radius: 3, x: 0, y: 2)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)

                    HStack(spacing: 8) {
                        Text("\(itemCount) item\(itemCount == 1 ? "" : "s")")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        if let sizeStr = formattedTotalSize {
                            Text("•")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.5))
                            Text(sizeStr)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, breadcrumbPath == nil ? 14 : 10)
        }
    }
}

// MARK: - Column Header View
struct ColumnHeaderView: View {
    var body: some View {
        HStack(spacing: 0) {
            Text("Name")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 44)

            Text("Size")
                .frame(width: 85, alignment: .trailing)

            Spacer()
                .frame(width: 28)

            Text("Modified")
                .frame(width: 145, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundColor(.secondary)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color(NSColor.separatorColor).opacity(0.08))
    }
}

// MARK: - Bottom Toolbar
struct BottomToolbar: View {
    let url: URL?
    @State private var isCopied = false
    @State private var isPathHovering = false
    @State private var isCopyHovering = false
    @State private var isTerminalHovering = false
    @State private var isFinderHovering = false

    var body: some View {
        HStack(spacing: 8) {
            // Path display
            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.8))

                Text(url?.path ?? "")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isPathHovering ? Color.secondary.opacity(0.1) : Color.clear)
            )
            .onHover { isPathHovering = $0 }
            .onTapGesture { copyPath() }
            .help("Click to copy path")

            Spacer()

            // Buttons
            HStack(spacing: 4) {
                ToolbarButton(
                    icon: isCopied ? "checkmark" : "doc.on.doc",
                    label: isCopied ? "Copied" : "Copy",
                    isHovering: $isCopyHovering
                ) {
                    copyPath()
                }

                Divider()
                    .frame(height: 16)
                    .opacity(0.5)

                ToolbarButton(
                    icon: "folder",
                    label: "Finder",
                    isHovering: $isFinderHovering
                ) {
                    openInFinder()
                }

                ToolbarButton(
                    icon: "terminal",
                    label: "Terminal",
                    isHovering: $isTerminalHovering
                ) {
                    openInTerminal()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(NSColor.separatorColor).opacity(0.08))
    }

    private func copyPath() {
        guard let path = url?.path else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        withAnimation(.easeInOut(duration: 0.2)) { isCopied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeInOut(duration: 0.2)) { isCopied = false }
        }
    }

    private func openInFinder() {
        guard let url = url else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.path)
    }

    private func openInTerminal() {
        guard let folderURL = url else { return }

        // Method 1: Try using open command with Terminal
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-a", "Terminal", folderURL.path]

        do {
            try task.run()
        } catch {
            // Method 2: Fallback - open Terminal and use AppleScript
            let script = """
            tell application "Terminal"
                activate
                do script "cd '\(folderURL.path.replacingOccurrences(of: "'", with: "'\\''"))'"
            end tell
            """
            if let appleScript = NSAppleScript(source: script) {
                var errorInfo: NSDictionary?
                appleScript.executeAndReturnError(&errorInfo)
            }
        }
    }
}

// MARK: - Toolbar Button
struct ToolbarButton: View {
    let icon: String
    let label: String
    @Binding var isHovering: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundColor(isHovering ? .primary : .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovering ? Color(NSColor.selectedContentBackgroundColor).opacity(0.15) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }
}

#Preview {
    FileListView(
        title: "Sample Folder",
        itemCount: 3,
        items: [
            FileItem(name: "Documents", url: URL(fileURLWithPath: "/tmp/Documents"), size: nil, dateModified: Date(), isDirectory: true, itemCount: 5),
            FileItem(name: "photo.jpg", url: URL(fileURLWithPath: "/tmp/photo.jpg"), size: 1024000, dateModified: Date(), isDirectory: false, itemCount: nil)
        ],
        currentURL: URL(fileURLWithPath: "/Users/demo/Documents")
    )
}
