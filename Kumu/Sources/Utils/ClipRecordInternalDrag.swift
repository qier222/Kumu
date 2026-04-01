import Foundation
import Logging
import UniformTypeIdentifiers

enum ClipRecordInternalDrag {
  static let recordType = UTType(exportedAs: "\(Constants.bundleIdentifier).clip-record-id")
  private static let logger = Logger(label: Constants.loggerLabel("clip-record-internal-drag"))

  static func registerRecordID(_ recordID: UUID, on provider: NSItemProvider) {
    logger.info("🧷 注册卡片内部拖拽载荷: \(recordID.uuidString)")
    provider.registerDataRepresentation(forTypeIdentifier: recordType.identifier, visibility: .all)
    { completion in
      completion(Data(recordID.uuidString.utf8), nil)
      return nil
    }
  }

  static func decodeRecordID(from data: Data) -> UUID? {
    guard let uuidString = String(data: data, encoding: .utf8) else {
      return nil
    }
    return UUID(uuidString: uuidString)
  }

  static func canLoadRecordID(from providers: [NSItemProvider]) -> Bool {
    let canLoad = providers.contains { $0.hasItemConformingToTypeIdentifier(recordType.identifier) }
    logger.info(
      "🪝 检查拖拽载荷: providers=\(providers.count), canLoadRecordID=\(canLoad)"
    )
    return canLoad
  }

  static func loadRecordID(from providers: [NSItemProvider]) async -> UUID? {
    guard
      let provider = providers.first(where: {
        $0.hasItemConformingToTypeIdentifier(recordType.identifier)
      })
    else {
      logger.error("❌ providers 中没有找到 recordID 载荷")
      return nil
    }

    return await loadRecordID(from: provider)
  }

  static func loadRecordID(from provider: NSItemProvider) async -> UUID? {
    await withCheckedContinuation { continuation in
      provider.loadDataRepresentation(forTypeIdentifier: recordType.identifier) { data, _ in
        let recordID = data.flatMap(decodeRecordID(from:))
        if let recordID {
          logger.info("✅ 成功解析拖拽卡片 ID: \(recordID.uuidString)")
        } else {
          logger.error("❌ 解析拖拽卡片 ID 失败")
        }
        continuation.resume(returning: recordID)
      }
    }
  }
}
