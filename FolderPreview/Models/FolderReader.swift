//
//  FolderReader.swift
//  FolderPreview
//
//  Created by Adnann Muratovic on 02.01.26.
//

import Foundation

struct FolderReader {

    static func readContents(of url: URL) throws -> [FileItem] {
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .localizedNameKey
        ]

        let contents = try FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        )

        return contents.compactMap { fileURL in
            do {
                let resourceValues = try fileURL.resourceValues(forKeys: Set(keys))
                let isDirectory = resourceValues.isDirectory ?? false
                let size = resourceValues.fileSize.map { Int64($0) }
                let dateModified = resourceValues.contentModificationDate

                // Count items inside folders
                var itemCount: Int? = nil
                if isDirectory {
                    itemCount = countItems(in: fileURL)
                }

                return FileItem(
                    name: resourceValues.localizedName ?? fileURL.lastPathComponent,
                    url: fileURL,
                    size: size,
                    dateModified: dateModified,
                    isDirectory: isDirectory,
                    itemCount: itemCount
                )
            } catch {
                return nil
            }
        }.sorted { item1, item2 in
            // Folders first, then alphabetically
            if item1.isDirectory != item2.isDirectory {
                return item1.isDirectory
            }
            return item1.name.localizedCaseInsensitiveCompare(item2.name) == .orderedAscending
        }
    }

    private static func countItems(in url: URL) -> Int? {
        do {
            let contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            return contents.count
        } catch {
            return nil
        }
    }
}

// MARK: - Folder Size Calculator
struct FolderSizeCalculator {

    /// Calculate total size of folder contents (non-recursive for performance)
    static func calculateSize(of url: URL) -> Int64 {
        var totalSize: Int64 = 0

        let keys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey, .totalFileAllocatedSizeKey]

        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles],
            errorHandler: nil
        ) else {
            return 0
        }

        for case let fileURL as URL in enumerator {
            do {
                let resourceValues = try fileURL.resourceValues(forKeys: keys)

                // Skip directories, only count file sizes
                if resourceValues.isDirectory == false {
                    // Use allocated size if available (more accurate for disk usage)
                    if let allocatedSize = resourceValues.totalFileAllocatedSize {
                        totalSize += Int64(allocatedSize)
                    } else if let fileSize = resourceValues.fileSize {
                        totalSize += Int64(fileSize)
                    }
                }
            } catch {
                continue
            }
        }

        return totalSize
    }
}
