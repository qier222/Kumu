//
//  ImageCardView.swift
//  Clipo
//
//  Created by Max on 2025/7/23.
//

import AppKit
import SwiftUI

struct ImageCardView: View {
  let clipboardItem: ClipRecord

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      // if let imagePath = clipboardItem.imagePath,
      //   let nsImage = NSImage(contentsOfFile: imagePath)
      // {
      //   Image(nsImage: nsImage)
      //     .resizable()
      //     .scaledToFit()
      //     .frame(maxWidth: .infinity, maxHeight: .infinity)
      // } else {
      //   // 显示占位符图片或错误状态
      //   RoundedRectangle(cornerRadius: 8)
      //     .fill(Color.gray.opacity(0.3))
      //     .frame(maxWidth: .infinity, maxHeight: .infinity)
      //     .overlay(
      //       Text("图片加载失败")
      //         .foregroundColor(.gray)
      //         .font(.caption)
      //     )
      // }
    }
    .padding(8)
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
