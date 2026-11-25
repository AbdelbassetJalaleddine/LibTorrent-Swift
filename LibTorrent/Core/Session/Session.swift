//
//  Session.swift
//  LibTorrent
//
//  Created by Daniil Vinogradov on 03/07/2024.
//

import Foundation

/// Folders whose security-scoped access is currently open.
private enum StorageAccess {
    nonisolated(unsafe) static var accessedPaths: Set<String> = []
}

@objc public extension StorageModel {
    @discardableResult
    func resolveSequrityScopes() -> Bool {
        do {
            var isStale = false

            url = try URL(resolvingBookmarkData: pathBookmark, bookmarkDataIsStale: &isStale)
            resolved = true

            // Keep access to the folder for as long as the app runs: libtorrent
            // reads and writes the torrent files there at any time. (Stopping the
            // access right away made every file operation fail with "Operation
            // not permitted" after the app restarted, so torrents in custom
            // storages hung in "Checking files".) Started once per folder, so
            // repeated calls don't stack up.
            if StorageAccess.accessedPaths.contains(url.path) {
                allowed = true
            } else {
                allowed = url.startAccessingSecurityScopedResource()
                if allowed { StorageAccess.accessedPaths.insert(url.path) }
            }
            print("Path - \(url) | write permissions - \(allowed)")

            // The bookmark is outdated (e.g. the folder moved): save a fresh one.
            // A full bookmark (not .minimalBookmark) keeps the access permission.
            if isStale {
                let newBookmark = try url.bookmarkData(options: [])
                pathBookmark = newBookmark
            }

            return allowed
        } catch {
            allowed = false
            resolved = false
            print(error)
            return false
        }
    }
}

extension StorageModel: Codable {
    public convenience init(uuid: UUID, name: String, pathBookmark: Data) {
        self.init()
        self.uuid = uuid
        self.name = name
        self.pathBookmark = pathBookmark
    }

    public required convenience init(from decoder: any Decoder) throws {
        self.init()

        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        pathBookmark = try container.decode(Data.self, forKey: .pathBookmark)
        uuid = try container.decode(UUID.self, forKey: .uuid)
        url = try container.decode(URL.self, forKey: .url)
    }
    
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(pathBookmark, forKey: .pathBookmark)
        try container.encode(uuid, forKey: .uuid)
        try container.encode(url, forKey: .url)
    }

    private enum CodingKeys: CodingKey {
        case name
        case pathBookmark
        case uuid
        case url
    }
}

extension StorageModel: Identifiable {
    public var id: UUID { uuid }
}
