import Logging
import SwiftUI

public struct NewSpaceButton: View {
  public var body: some View {
    Button(action: {
      _ = Services.shared.clipSpaceStorageService.createSpace(name: "Untitled")
    }) {
      Image(systemName: "plus")
        .foregroundColor(.primary)
        .font(.system(size: 13, weight: .semibold))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    .buttonBorderShape(.circle)
    .buttonStyle(.glass)
    .frame(width: 36, height: 36, alignment: .center)
    .cornerRadius(99)
    .shadow(color: .black.opacity(0.1), radius: 8)
  }
}
