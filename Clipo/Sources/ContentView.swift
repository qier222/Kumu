import AppKit
import SwiftData
import SwiftUI

struct VisualEffectView: NSViewRepresentable {
  let material: NSVisualEffectView.Material
  let blendingMode: NSVisualEffectView.BlendingMode

  init(
    material: NSVisualEffectView.Material = .hudWindow,
    blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
  ) {
    self.material = material
    self.blendingMode = blendingMode
  }

  func makeNSView(context _: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = material
    view.blendingMode = blendingMode
    view.state = .active
    return view
  }

  func updateNSView(_ nsView: NSVisualEffectView, context _: Context) {
    nsView.material = material
    nsView.blendingMode = blendingMode
  }
}

// 包装一个可以拖动窗口的透明 NSView
struct WindowDraggableArea: NSViewRepresentable {
  func makeNSView(context _: Context) -> NSView {
    let view = MouseTrackingView()
    return view
  }

  func updateNSView(_: NSView, context _: Context) {}
}

// 自定义 NSView，处理鼠标按下事件
class MouseTrackingView: NSView {
  override func mouseDown(with event: NSEvent) {
    // 拿到当前 NSWindow，并执行拖动
    window?.performDrag(with: event)
  }

  override var acceptsFirstResponder: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
  }

  @available(*, unavailable)
  required init?(coder _: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
}

public struct ContentView: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @EnvironmentObject private var appState: AppState

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      // 拖拽区域
      ZStack {
        Color.clear
        WindowDraggableArea()
      }
      .frame(height: 40)  // 拖动区域高度
      .background(.clear)

      ScrollView {
        VStack(spacing: 8) {
          // 调试信息
          if items.isEmpty {
            Text("暂无剪贴板数据")
              .foregroundColor(.secondary)
              .padding()
          } else {
            HStack {
              Text("共 \(items.count) 个项目")
                .font(.caption)
                .foregroundColor(.secondary)

              Spacer()

              // 辅助功能权限状态指示器
              HStack(spacing: 4) {
                Circle()
                  .fill(appState.pasteService.checkAccessibilityPermission() ? .green : .red)
                  .frame(width: 6, height: 6)
                Text("辅助功能")
                  .font(.caption2)
                  .foregroundColor(.secondary)
              }
              .onTapGesture {
                if !appState.pasteService.checkAccessibilityPermission() {
                  appState.pasteService.requestAccessibilityPermission()
                }
              }

              // 调试测试菜单
              Menu {
                Button("请求辅助功能权限") {
                  appState.pasteService.requestAccessibilityPermission()
                }
              } label: {
                Image(systemName: "hammer.circle")
                  .font(.caption)
                  .foregroundColor(.blue)
              }
              .buttonStyle(.plain)

              Button("清空") {
                let storage = ClipboardStorage(context: modelContext)
                storage.truncate()
              }
              .font(.caption)
              .foregroundColor(.red)
              .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white)
            .cornerRadius(8)
          }

          ForEach(items) { item in
            if item.type == .image {
              ImageCardView(clipboardItem: item)
            } else {
              TextCardView(clipboardItem: item)
            }
          }
        }
        .padding(.top, 8)
      }
      .padding(.horizontal, 8)
      .padding(.bottom, 8)
      .background(.clear)
    }
    //        .background(
    //            VisualEffectView(material: .menu, blendingMode: .behindWindow)
    //        )
    .background(.white.opacity(0.1))
    .cornerRadius(26)
    .overlay(
      RoundedRectangle(cornerRadius: 26)
        .strokeBorder(.black.opacity(0.15), lineWidth: 0.5)
    )
  }
}

struct ContentView_Previews: PreviewProvider {
  static var previews: some View {
    ContentView()
  }
}
