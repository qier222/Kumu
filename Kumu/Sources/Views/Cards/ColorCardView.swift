import SwiftUI

struct ColorCardView: View {
  let clipRecord: ClipRecord
  @Environment(\.colorScheme) private var colorScheme

  private func bitFingerprint8_FNV1a(_ input: String) -> [Int] {
    let bytes = Array(input.utf8)
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    let prime: UInt64 = 0x100_0000_01b3
    for b in bytes {
      hash ^= UInt64(b)
      hash &*= prime
    }
    let firstByte = UInt8(truncatingIfNeeded: hash)  // 取低 8 位
    var bits: [Int] = []
    for i in (0..<8).reversed() {
      bits.append(((firstByte >> i) & 0x01) == 1 ? 1 : 0)
    }
    return bits
  }

  var body: some View {
    VStack(spacing: 0) {

      let size: CGFloat = 124
      let padding: CGFloat = 10
      let hash = bitFingerprint8_FNV1a(clipRecord.color ?? "")
      let color = ColorUtils.rgbStringToColor(clipRecord.color ?? "")

      HStack {
        Text(clipRecord.text ?? "")
          .frame(alignment: .leading)
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
          .lineLimit(1)
      }
      .fixedSize()
      .background(.background)
      .cornerRadius(.infinity)
      .shadow(
        color: .black.opacity(0.1),
        radius: 8,
        x: 0,
        y: 1
      )
      .padding(10)
      .frame(maxWidth: .infinity, alignment: .leading)

      GeometryReader { geo in
        HStack {}
          .frame(width: size, height: size)
          .background(color)
          .cornerRadius(
            topLeft: hash[0] == 1 ? size : padding,
            topRight: hash[1] == 1 ? size : padding,
            bottomLeft: hash[2] == 1 ? size : padding,
            bottomRight: hash[3] == 1 ? size : padding
          )
          .position(x: size / 2 + padding, y: size / 2)

        HStack {}
          .frame(width: size, height: size)
          .background(color)
          .cornerRadius(
            topLeft: hash[4] == 1 ? size : padding,
            topRight: hash[5] == 1 ? size : padding,
            bottomLeft: hash[6] == 1 ? size : padding,
            bottomRight: hash[7] == 1 ? size : padding
          )
          .position(x: geo.size.width - size / 2 - padding, y: size / 2)
      }
    }

    VStack {
      Spacer()

      let colorFormat = ColorUtils.getColorFormat(clipRecord.text ?? "")
      CardBottomView(clipRecord: clipRecord, title: "Color", extraInfo: colorFormat)
    }
  }
}
