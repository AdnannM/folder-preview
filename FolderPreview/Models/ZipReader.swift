//
//  ZipReader.swift
//  FolderPreview
//
//  Created by Adnann Muratovic on 02.01.26.
//

import Foundation

struct ZipEntry {
    let name: String
    let size: Int64
    let isDirectory: Bool
    let dateModified: Date?
}

struct ZipReader {

    static func readContents(of url: URL) throws -> [FileItem] {
        // Start accessing security-scoped resource for sandboxed apps
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let entries = try parseZipEntries(at: url)

        // Only show top-level items (not nested in subdirectories)
        let topLevelEntries = filterTopLevelEntries(entries, allEntries: entries)

        return topLevelEntries.map { entry in
            FileItem(
                name: entry.name,
                url: url.appendingPathComponent(entry.name),
                size: entry.isDirectory ? nil : entry.size,
                dateModified: entry.dateModified,
                isDirectory: entry.isDirectory,
                itemCount: entry.isDirectory ? countItemsInZipFolder(named: entry.name, in: entries) : nil
            )
        }.sorted { item1, item2 in
            if item1.isDirectory != item2.isDirectory {
                return item1.isDirectory
            }
            return item1.name.localizedCaseInsensitiveCompare(item2.name) == .orderedAscending
        }
    }

    private static func countItemsInZipFolder(named folderName: String, in entries: [ZipEntry]) -> Int {
        var children = Set<String>()
        let prefix = folderName + "/"

        for entry in entries {
            if entry.name.hasPrefix(prefix) {
                let remainder = String(entry.name.dropFirst(prefix.count))
                let components = remainder.split(separator: "/", omittingEmptySubsequences: true)
                if let firstComponent = components.first {
                    children.insert(String(firstComponent))
                }
            }
        }

        return children.count
    }

    private static func filterTopLevelEntries(_ entries: [ZipEntry], allEntries: [ZipEntry]) -> [ZipEntry] {
        var topLevel: [String: ZipEntry] = [:]

        for entry in entries {
            let components = entry.name.split(separator: "/", omittingEmptySubsequences: true)
            guard let firstComponent = components.first else { continue }

            let topLevelName = String(firstComponent)

            if components.count == 1 {
                topLevel[topLevelName] = entry
            } else if topLevel[topLevelName] == nil {
                topLevel[topLevelName] = ZipEntry(
                    name: topLevelName,
                    size: 0,
                    isDirectory: true,
                    dateModified: entry.dateModified
                )
            }
        }

        return Array(topLevel.values)
    }

    private static func parseZipEntries(at url: URL) throws -> [ZipEntry] {
        // Read file data
        let fileHandle = try FileHandle(forReadingFrom: url)
        defer { try? fileHandle.close() }

        guard let data = try fileHandle.readToEnd() else {
            throw ZipError.invalidArchive
        }

        var entries: [ZipEntry] = []

        // Find End of Central Directory (EOCD)
        guard let eocdOffset = findEOCD(in: data) else {
            throw ZipError.invalidArchive
        }

        // Handle ZIP64 format
        var centralDirOffset: UInt64
        var entryCount: UInt64

        // Check for ZIP64 end of central directory locator
        let zip64LocatorOffset = eocdOffset - 20
        if zip64LocatorOffset >= 0 && data.readUInt32(at: zip64LocatorOffset) == 0x07064b50 {
            // ZIP64 format
            let zip64EOCDOffset = Int(data.readUInt64(at: zip64LocatorOffset + 8))
            centralDirOffset = data.readUInt64(at: zip64EOCDOffset + 48)
            entryCount = data.readUInt64(at: zip64EOCDOffset + 32)
        } else {
            // Standard ZIP format
            centralDirOffset = UInt64(data.readUInt32(at: eocdOffset + 16))
            entryCount = UInt64(data.readUInt16(at: eocdOffset + 10))
        }

        var offset = Int(centralDirOffset)

        for _ in 0..<entryCount {
            guard offset + 46 <= data.count else { break }

            // Verify central directory signature (0x02014b50)
            let signature = data.readUInt32(at: offset)
            guard signature == 0x02014b50 else { break }

            let compressedSize = data.readUInt32(at: offset + 20)
            let uncompressedSize = data.readUInt32(at: offset + 24)
            let fileNameLength = Int(data.readUInt16(at: offset + 28))
            let extraFieldLength = Int(data.readUInt16(at: offset + 30))
            let commentLength = Int(data.readUInt16(at: offset + 32))

            // DOS date/time
            let dosTime = data.readUInt16(at: offset + 12)
            let dosDate = data.readUInt16(at: offset + 14)
            let modDate = dosDateTimeToDate(date: dosDate, time: dosTime)

            // Read filename
            let fileNameStart = offset + 46
            let fileNameEnd = fileNameStart + fileNameLength
            guard fileNameEnd <= data.count else { break }

            let fileNameData = data[fileNameStart..<fileNameEnd]
            let fileName = String(data: fileNameData, encoding: .utf8)
                ?? String(data: fileNameData, encoding: .isoLatin1)
                ?? ""

            let isDirectory = fileName.hasSuffix("/") || (uncompressedSize == 0 && compressedSize == 0 && !fileName.contains("."))
            let cleanName = fileName.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

            if !cleanName.isEmpty && !cleanName.hasPrefix("__MACOSX") && !cleanName.hasPrefix(".") {
                entries.append(ZipEntry(
                    name: cleanName,
                    size: Int64(uncompressedSize),
                    isDirectory: isDirectory,
                    dateModified: modDate
                ))
            }

            offset += 46 + fileNameLength + extraFieldLength + commentLength
        }

        return entries
    }

    private static func findEOCD(in data: Data) -> Int? {
        let signature: [UInt8] = [0x50, 0x4b, 0x05, 0x06]
        let minEOCDSize = 22

        guard data.count >= minEOCDSize else { return nil }

        let searchStart = max(0, data.count - 65557)

        for i in stride(from: data.count - minEOCDSize, through: searchStart, by: -1) {
            if data[i] == signature[0] &&
               data[i + 1] == signature[1] &&
               data[i + 2] == signature[2] &&
               data[i + 3] == signature[3] {
                return i
            }
        }

        return nil
    }

    private static func dosDateTimeToDate(date: UInt16, time: UInt16) -> Date? {
        var components = DateComponents()
        components.year = Int((date >> 9) & 0x7F) + 1980
        components.month = Int((date >> 5) & 0x0F)
        components.day = Int(date & 0x1F)
        components.hour = Int((time >> 11) & 0x1F)
        components.minute = Int((time >> 5) & 0x3F)
        components.second = Int((time & 0x1F) * 2)

        return Calendar.current.date(from: components)
    }

    enum ZipError: Error, LocalizedError {
        case invalidArchive
        case unsupportedFormat

        var errorDescription: String? {
            switch self {
            case .invalidArchive: return "Invalid or corrupted ZIP archive"
            case .unsupportedFormat: return "Unsupported ZIP format"
            }
        }
    }
}

private extension Data {
    func readUInt16(at offset: Int) -> UInt16 {
        guard offset + 2 <= count else { return 0 }
        return self.withUnsafeBytes { ptr in
            ptr.load(fromByteOffset: offset, as: UInt16.self)
        }
    }

    func readUInt32(at offset: Int) -> UInt32 {
        guard offset + 4 <= count else { return 0 }
        return self.withUnsafeBytes { ptr in
            ptr.load(fromByteOffset: offset, as: UInt32.self)
        }
    }

    func readUInt64(at offset: Int) -> UInt64 {
        guard offset + 8 <= count else { return 0 }
        return self.withUnsafeBytes { ptr in
            ptr.load(fromByteOffset: offset, as: UInt64.self)
        }
    }
}
