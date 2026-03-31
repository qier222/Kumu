import SwiftUI

struct CustomRoundedCorners: Shape {
  var topLeft: CGFloat
  var topRight: CGFloat
  var bottomLeft: CGFloat
  var bottomRight: CGFloat

  func path(in rect: CGRect) -> Path {
    var path = Path()

    let width = rect.width
    let height = rect.height

    // 限制半径不能超过宽高的一半
    let tl = min(min(topLeft, height / 2), width / 2)
    let tr = min(min(topRight, height / 2), width / 2)
    let bl = min(min(bottomLeft, height / 2), width / 2)
    let br = min(min(bottomRight, height / 2), width / 2)

    // 起点：左上角
    path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))

    // 顶边
    path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
    path.addArc(
      center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr), radius: tr,
      startAngle: Angle(degrees: -90), endAngle: Angle(degrees: 0), clockwise: false)

    // 右边
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
    path.addArc(
      center: CGPoint(x: rect.maxX - br, y: rect.maxY - br), radius: br,
      startAngle: Angle(degrees: 0), endAngle: Angle(degrees: 90), clockwise: false)

    // 底边
    path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
    path.addArc(
      center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl), radius: bl,
      startAngle: Angle(degrees: 90), endAngle: Angle(degrees: 180), clockwise: false)

    // 左边
    path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
    path.addArc(
      center: CGPoint(x: rect.minX + tl, y: rect.minY + tl), radius: tl,
      startAngle: Angle(degrees: 180), endAngle: Angle(degrees: 270), clockwise: false)

    path.closeSubpath()
    return path
  }
}

extension View {
  func cornerRadius(
    topLeft: CGFloat, topRight: CGFloat, bottomLeft: CGFloat, bottomRight: CGFloat
  ) -> some View {
    clipShape(
      CustomRoundedCorners(
        topLeft: topLeft, topRight: topRight, bottomLeft: bottomLeft, bottomRight: bottomRight))
  }
}
