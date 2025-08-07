//
//  TextCardView.swift
//  Clipo
//
//  Created by Max on 2025/7/23.
//

import SwiftUI

struct TextCardView: View {
  let clipboardItem: ClipRecord

  var body: some View {
    VStack {
      ZStack {
        VStack {
          Text(clipboardItem.textContent ?? "")
            .font(.body)
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Spacer()
        }.padding(8)

        VStack {
          Spacer()

          HStack {
            if let iconData = clipboardItem.sourceAppIconData {
              Image(nsImage: NSImage(data: iconData) ?? NSImage())
                .resizable()
                .frame(width: 24, height: 24)
                .cornerRadius(8)
                .shadow(
                  color: Color.black.opacity(0.16),
                  radius: 6,
                  x: 0,
                  y: 2
                )
            } else {
              Image(systemName: "questionmark.circle")
                .resizable()
                .frame(width: 24, height: 24)
                .cornerRadius(8)
            }
            Text(clipboardItem.sourceApp ?? "Unknown")
              .font(.body)
              .foregroundColor(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(8)
          .background(.white.opacity(0.8))
        }
      }
    }
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
