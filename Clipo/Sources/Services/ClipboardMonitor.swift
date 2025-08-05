//
//  ClipboardMonitor.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import AppKit
import Combine
import Logging
import SwiftData

class ClipboardMonitor: ObservableObject {
  private var timer: Timer?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  private let modelContext: ModelContext
  private let logger = Logger(label: "clipo.clipboard-monitor")

  @Published var isMonitoring: Bool = false

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func startMonitoring(interval: TimeInterval = 0.5) {
    guard !isMonitoring else { return }

    logger.info("开始监控剪贴板，监控间隔: \(interval) 秒")

    isMonitoring = true
    timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
      guard let self = self else { return }
      let pasteboard = NSPasteboard.general
      if pasteboard.changeCount != self.lastChangeCount {
        self.lastChangeCount = pasteboard.changeCount
        DispatchQueue.main.async {
          self.saveClipboardContent(pasteboard)
        }
      }
    }
  }

  func stopMonitoring() {
    timer?.invalidate()
    timer = nil
    isMonitoring = false
  }

  private func getSourceApplication(_ pasteboard: NSPasteboard) -> ClipRecordSource? {
    if let frontmostApp = NSWorkspace.shared.frontmostApplication,
      let appName = frontmostApp.localizedName,
      let appURL = frontmostApp.bundleURL
    {

      let bundleId = frontmostApp.bundleIdentifier ?? ""

      // 获取图标（NSImage）
      let icon = NSWorkspace.shared.icon(forFile: appURL.path)
      icon.size = NSSize(width: 24, height: 24)

      // 转换为 PNG Data
      let rep = NSBitmapImageRep(data: icon.tiffRepresentation!)
      let pngData = rep?.representation(using: .png, properties: [:])

      return ClipRecordSource(
        name: appName, bundleId: bundleId, iconData: pngData ?? Data())
    }

    return nil
  }

  func saveClipboardContent(_ pasteboard: NSPasteboard) {
    let storage = ClipboardStorage(context: modelContext)

    let source = getSourceApplication(pasteboard)
    logger.info("source: \(source?.name ?? "Unknown") (\(source?.bundleId ?? "Unknown"))")

    let textContent = pasteboard.string(forType: .string)
    let imageData = pasteboard.data(forType: .tiff)
    let filesPaths = pasteboard.data(forType: .fileURL)

    if let textContent = textContent {
      storage.addText(textContent, source: source)
    }
  }

  deinit {
    stopMonitoring()
  }
}
