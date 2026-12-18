import AppKit
import SwiftData
import SwiftUI
import XCTest

@testable import Kumu

private final class MockDraggingInfo: NSObject, NSDraggingInfo {
  let draggingDestinationWindow: NSWindow?
  let draggingSourceOperationMask: NSDragOperation = .copy
  let draggingLocation: NSPoint
  let draggedImageLocation: NSPoint
  var draggedImage: NSImage? { nil }
  let draggingPasteboard: NSPasteboard
  let draggingSequenceNumber: Int = 1
  let draggingSource: Any? = nil
  var draggingFormation: NSDraggingFormation = .default
  var animatesToDestination: Bool = false
  var numberOfValidItemsForDrop: Int = 1
  var springLoadingHighlight: NSSpringLoadingHighlight { .none }

  init(window: NSWindow? = nil, location: NSPoint = .zero, pasteboard: NSPasteboard) {
    self.draggingDestinationWindow = window
    self.draggingLocation = location
    self.draggedImageLocation = location
    self.draggingPasteboard = pasteboard
  }

  func slideDraggedImage(to screenPoint: NSPoint) {}

  func enumerateDraggingItems(
    options enumOpts: NSDraggingItemEnumerationOptions = [],
    for view: NSView?,
    classes classArray: [AnyClass],
    searchOptions: [NSPasteboard.ReadingOptionKey: Any] = [:],
    using block: @escaping (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void
  ) {}

  func resetSpringLoading() {}
}

final class AppKitClipRecordListDragPolicyTests: XCTestCase {
  func testMovementBelowThresholdDoesNotBeginDrag() {
    XCTAssertFalse(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 25, y: 20)
      )
    )
  }

  func testMovementAtThresholdBeginsDrag() {
    XCTAssertTrue(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 26, y: 20)
      )
    )
  }

  func testDiagonalMovementUsesTotalDistance() {
    XCTAssertTrue(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 25, y: 24)
      )
    )
  }

  func testMissingMouseDownLocationDoesNotBeginDrag() {
    XCTAssertFalse(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: nil,
        to: NSPoint(x: 26, y: 20)
      )
    )
  }

  func testPasteboardItemRoundTripsInternalRecordID() {
    let record = ClipRecord(type: .text, text: "Hello Kumu Drag")
    let pasteboard = NSPasteboard(name: .init("kumu-drag-roundtrip-\(UUID().uuidString)"))
    pasteboard.clearContents()
    pasteboard.writeObjects([ClipRecordInternalDrag.makePasteboardItem(for: record)])

    XCTAssertEqual(ClipRecordInternalDrag.recordID(from: pasteboard), record.id)
    XCTAssertEqual(pasteboard.string(forType: .string), "Hello Kumu Drag")
  }

  @MainActor
  func testDropTargetViewRegistersExplicitTypesAndPassesHitTestThrough() {
    let view = ClipRecordDropTargetNSView(frame: NSRect(x: 0, y: 0, width: 100, height: 28))

    XCTAssertNil(view.hitTest(NSPoint(x: 50, y: 14)))
    XCTAssertTrue(view.registeredDraggedTypes.contains(ClipRecordInternalDrag.recordPasteboardType))
    XCTAssertTrue(view.registeredDraggedTypes.contains(.string))
    XCTAssertTrue(view.registeredDraggedTypes.contains(.fileURL))

    view.isDropEnabled = false
    XCTAssertTrue(view.registeredDraggedTypes.isEmpty)

    view.isDropEnabled = true
    XCTAssertTrue(view.registeredDraggedTypes.contains(ClipRecordInternalDrag.recordPasteboardType))
  }

  @MainActor
  func testDropTargetViewHandlesValidAndInvalidPasteboards() {
    let appState = AppState()
    let view = ClipRecordDropTargetNSView(frame: NSRect(x: 0, y: 0, width: 100, height: 28))
    var targetStates: [Bool] = []
    var droppedRecordID: UUID?

    view.canAcceptPasteboard = { pasteboard in
      ClipRecordInternalDrag.canAcceptDrop(from: pasteboard, appState: appState)
    }
    view.onDropTargetedChanged = { targeted in
      targetStates.append(targeted)
    }
    view.onPerformDrop = { pasteboard in
      guard
        let recordID = ClipRecordInternalDrag.resolveRecordID(
          from: pasteboard,
          appState: appState
        )
      else {
        return false
      }
      droppedRecordID = recordID
      return true
    }

    // 1. Unrelated external drag without record ID or AppState fallback is rejected
    let unrelatedPasteboard = NSPasteboard(name: .init("kumu-unrelated-\(UUID().uuidString)"))
    unrelatedPasteboard.clearContents()
    unrelatedPasteboard.setString("External text", forType: .string)
    let unrelatedInfo = MockDraggingInfo(pasteboard: unrelatedPasteboard)

    XCTAssertEqual(view.draggingEntered(unrelatedInfo), [])
    XCTAssertFalse(view.prepareForDragOperation(unrelatedInfo))
    XCTAssertTrue(targetStates.isEmpty)

    // 2. Card drag with internal pasteboard type is accepted and delivers record ID
    let record = ClipRecord(type: .text, text: "Dragged card")
    let cardPasteboard = NSPasteboard(name: .init("kumu-card-\(UUID().uuidString)"))
    cardPasteboard.clearContents()
    cardPasteboard.writeObjects([ClipRecordInternalDrag.makePasteboardItem(for: record)])
    let cardInfo = MockDraggingInfo(pasteboard: cardPasteboard)

    XCTAssertEqual(view.draggingEntered(cardInfo), .copy)
    XCTAssertEqual(view.draggingUpdated(cardInfo), .copy)
    XCTAssertEqual(targetStates, [true])
    XCTAssertTrue(view.prepareForDragOperation(cardInfo))
    XCTAssertTrue(view.performDragOperation(cardInfo))
    XCTAssertEqual(targetStates, [true, false])
    XCTAssertEqual(droppedRecordID, record.id)

    // 3. AppState fallback resolves record ID even when custom type is stripped
    let fallbackRecordID = UUID()
    appState.beginDraggingClipRecord(id: fallbackRecordID)
    XCTAssertEqual(view.draggingEntered(unrelatedInfo), .copy)
    XCTAssertTrue(view.performDragOperation(unrelatedInfo))
    XCTAssertEqual(droppedRecordID, fallbackRecordID)
  }

  @MainActor
  func testSpaceTabBarAndVerticalBottomBarExposeNativeDropTargets() throws {
    let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])
    let config = ModelConfiguration(
      "DropTargetHierarchy-\(UUID().uuidString)",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    let container = try ModelContainer(for: schema, configurations: config)
    let context = ModelContext(container)
    let space = ClipSpace(name: "Prompts", icon: "✨")
    context.insert(space)
    try context.save()

    let appState = AppState()
    let windowRect = NSRect(x: 100, y: 100, width: 640, height: 300)
    let panel = NonactivatingPanel(
      contentRect: windowRect,
      styleMask: MainWindowAppearance.panelStyleMask,
      backing: .buffered,
      defer: false
    )
    MainWindowAppearance.configure(panel)

    let hosting = NSHostingView(
      rootView: SpaceTabBar()
        .environment(\.modelContext, context)
        .environment(appState)
    )
    hosting.frame = NSRect(origin: .zero, size: windowRect.size)
    panel.contentView = hosting
    panel.orderFrontRegardless()
    hosting.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))

    func collectDropTargetViews(in view: NSView) -> [ClipRecordDropTargetNSView] {
      var result: [ClipRecordDropTargetNSView] = []
      if let target = view as? ClipRecordDropTargetNSView {
        result.append(target)
      }
      for subview in view.subviews {
        result.append(contentsOf: collectDropTargetViews(in: subview))
      }
      return result
    }

    let horizontalTargets = collectDropTargetViews(in: hosting)
    XCTAssertEqual(horizontalTargets.count, 2, "Expected drop targets for History and Prompts tabs")
    for target in horizontalTargets {
      XCTAssertTrue(
        target.registeredDraggedTypes.contains(ClipRecordInternalDrag.recordPasteboardType)
      )
      XCTAssertNil(target.hitTest(NSPoint(x: target.bounds.midX, y: target.bounds.midY)))
    }

    // Verify VerticalBottomBar also installs a native ClipRecordDropTargetNSView
    let verticalHosting = NSHostingView(
      rootView: VerticalBottomBar()
        .environment(\.modelContext, context)
        .environment(appState)
    )
    verticalHosting.frame = NSRect(origin: .zero, size: NSSize(width: 280, height: 300))
    panel.contentView = verticalHosting
    verticalHosting.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))

    let verticalTargets = collectDropTargetViews(in: verticalHosting)
    XCTAssertGreaterThanOrEqual(verticalTargets.count, 1)
    XCTAssertTrue(
      verticalTargets.allSatisfy {
        $0.registeredDraggedTypes.contains(ClipRecordInternalDrag.recordPasteboardType)
      }
    )

    panel.orderOut(nil)
  }
}
