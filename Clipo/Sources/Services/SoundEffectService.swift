import AppKit
import Foundation
import Logging

final class SoundEffectService {
  private let logger = Logger(label: "com.getclipo.sound-effect-service")
  private var isPlaySoundEnabled: Bool
  private var copySound: NSSound?
  private var defaultsObserver: NSObjectProtocol?

  init() {
    isPlaySoundEnabled = UserDefaults.standard.value(for: Preferences.playSound)

    if let url = Bundle.main.url(forResource: "copy", withExtension: "wav") {
      self.copySound = NSSound(contentsOf: url, byReference: false)
      self.copySound?.volume = 0.0
      self.copySound?.play()
      self.copySound?.stop()
      self.copySound?.volume = 1.0
    }

    // 监听 UserDefaults 改变，同步本地缓存，避免每次播放时读取
    defaultsObserver = NotificationCenter.default.addObserver(
      forName: UserDefaults.didChangeNotification,
      object: UserDefaults.standard,
      queue: .main
    ) { [weak self] _ in
      guard let self = self else { return }
      let newValue: Bool = UserDefaults.standard.value(for: Preferences.playSound)
      if newValue != self.isPlaySoundEnabled {
        self.isPlaySoundEnabled = newValue
        self.logger.info(newValue ? "🔔 已开启复制音效" : "🔕 已关闭复制音效")
      }
    }
  }

  func playCopySoundEffect() {
    guard let copySound = copySound else {
      logger.warning("⚠️ copySound 为空，跳过播放")
      return
    }

    guard isPlaySoundEnabled else {
      logger.debug("🔇 偏好设置关闭了复制音效，跳过播放")
      return
    }

    copySound.stop()
    copySound.play()
  }

  deinit {
    if let observer = defaultsObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }
}
