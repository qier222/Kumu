import SwiftUI

func bitFingerprint8_FNV1a(_ input: String) -> [Int] {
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

struct ColorCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      GeometryReader { geo in
        ZStack {
          let size: CGFloat = 118
          let padding: CGFloat = 10
          let hash = bitFingerprint8_FNV1a(clipRecord.color ?? "")
          let color = ColorUtils.rgbStringToColor(clipRecord.color ?? "")

          HStack {}
            .frame(width: size, height: size)
            .background(color)
            .cornerRadius(
              topLeft: hash[0] == 1 ? size : 10,
              topRight: hash[1] == 1 ? size : 10,
              bottomLeft: hash[2] == 1 ? size : 10,
              bottomRight: hash[3] == 1 ? size : 10
            )
            .position(x: size / 2 + padding, y: size / 2 + padding)

          HStack {}
            .frame(width: size, height: size)
            .background(color)
            .cornerRadius(
              topLeft: hash[4] == 1 ? size : 10,
              topRight: hash[5] == 1 ? size : 10,
              bottomLeft: hash[6] == 1 ? size : 10,
              bottomRight: hash[7] == 1 ? size : 10
            )
            .position(x: geo.size.width - size / 2 - padding, y: size / 2 + padding)

        }
      }

      CardBottomView(clipRecord: clipRecord)
    }
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
