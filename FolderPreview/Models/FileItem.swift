//
//  FileItem.swift
//  FolderPreview
//
//  Created by Adnann Muratovic on 02.01.26.
//

import Foundation
import AppKit
import UniformTypeIdentifiers

struct FileItem: Identifiable {
    let id = UUID()
    let name: String
    let url: URL
    let size: Int64?
    let dateModified: Date?
    let isDirectory: Bool
    let itemCount: Int? // For folders: number of items inside

    var icon: NSImage {
        if isDirectory {
            // Use system folder icon
            return NSWorkspace.shared.icon(for: UTType.folder)
        }
        // Get icon based on file extension
        if let type = UTType(filenameExtension: url.pathExtension) {
            return NSWorkspace.shared.icon(for: type)
        }
        return NSWorkspace.shared.icon(for: UTType.data)
    }

    var formattedSize: String {
        if isDirectory {
            if let count = itemCount {
                return "\(count) item\(count == 1 ? "" : "s")"
            }
            return "--"
        }
        guard let size = size else { return "--" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var formattedDate: String {
        guard let date = dateModified else { return "--" }
        let formatter = DateFormatter()

        // Check if date is today or yesterday
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "'Today,' HH:mm"
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "'Yesterday,' HH:mm"
        } else if calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            // Same year - show day month, time
            formatter.dateFormat = "d MMM, HH:mm"
        } else {
            // Different year - show full date
            formatter.dateFormat = "d MMM yyyy, HH:mm"
        }

        return formatter.string(from: date)
    }
}
