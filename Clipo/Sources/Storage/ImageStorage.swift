//
//  ImageStorage.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import AppKit

struct ImageStorage {
    static let shared = ImageStorage()

    private let baseURL: URL = {
        let folder = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ClipboardImages")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    func saveImage(_ image: NSImage, id: UUID) -> String? {
        let url = baseURL.appendingPathComponent("\(id).png")
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:])
        else {
            return nil
        }
        try? pngData.write(to: url)
        return url.path
    }

    func loadImage(path: String) -> NSImage? {
        NSImage(contentsOfFile: path)
    }
}
