//
//  PreviewViewController.swift
//  PreviewExtension
//
//  Created by Adnann Muratovic on 02.01.26.
//

import Cocoa
import Quartz
import SwiftUI

class PreviewViewController: NSViewController, QLPreviewingController {

    override var nibName: NSNib.Name? {
        return NSNib.Name("PreviewViewController")
    }

    override func loadView() {
        super.loadView()
    }

    func preparePreviewOfFile(at url: URL) async throws {
        // Start accessing security-scoped resource
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let items: [FileItem]
        let title: String

        // Check if it's a folder
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)

        if exists && isDirectory.boolValue {
            items = try FolderReader.readContents(of: url)
            title = url.lastPathComponent
        } else if url.pathExtension.lowercased() == "zip" {
            items = try ZipReader.readContents(of: url)
            title = url.lastPathComponent
        } else {
            throw PreviewError.unsupportedFileType
        }

        await MainActor.run {
            let fileListView = FileListView(
                title: title,
                itemCount: items.count,
                items: items,
                rootURL: url,
                currentURL: url
            )

            // Clear existing subviews
            for subview in self.view.subviews {
                subview.removeFromSuperview()
            }

            let hostingView = NSHostingView(rootView: fileListView)
            hostingView.translatesAutoresizingMaskIntoConstraints = false

            self.view.addSubview(hostingView)

            NSLayoutConstraint.activate([
                hostingView.topAnchor.constraint(equalTo: self.view.topAnchor),
                hostingView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                hostingView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor),
                hostingView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor)
            ])
        }
    }

    enum PreviewError: Error {
        case unsupportedFileType
    }
}
