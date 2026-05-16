enum SpaceNameEditingPolicy {
  static func shouldSaveAfterFocusChange(
    isEditing: Bool,
    isFocused: Bool,
    isEmojiPickerPresented: Bool
  ) -> Bool {
    isEditing && !isFocused && !isEmojiPickerPresented
  }

  static func shouldSaveAfterReturnKey(hasMarkedText: Bool) -> Bool {
    !hasMarkedText
  }

  static func shouldSaveAfterDeferredOutsideClick(
    isEmojiPickerPresented: Bool,
    isInsideEmojiHitRegion: Bool
  ) -> Bool {
    !isEmojiPickerPresented && !isInsideEmojiHitRegion
  }
}
