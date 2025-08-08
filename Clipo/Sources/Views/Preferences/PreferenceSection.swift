//
//  PreferenceSection.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct PreferenceSection<Content: View>: View {
  let title: String
  let content: Content
  
  init(title: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }
  
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title)
        .font(.headline)
        .fontWeight(.semibold)
      
      VStack(spacing: 12) {
        content
      }
      .padding(16)
      .background(Color(NSColor.controlBackgroundColor))
      .cornerRadius(8)
    }
  }
}

#Preview {
  PreferenceSection(title: "示例设置") {
    VStack(spacing: 8) {
      Toggle("启用功能", isOn: .constant(true))
      Toggle("另一个选项", isOn: .constant(false))
    }
  }
  .padding()
}
