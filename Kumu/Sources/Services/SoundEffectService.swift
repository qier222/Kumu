import AVFoundation
import AppKit
import Defaults
import Foundation
import Logging

final class SoundEffectService {
  private let logger = Logger(label: Constants.loggerLabel("sound-effect-service"))
  private let lock = NSLock()
  private var copySound: AVAudioPlayer?
  private var defaultsObserver: Task<Void, Never>?
  private var playSound: Bool

  init() {
    playSound = Defaults[.playSound]
    guard let url = Bundle.main.url(forResource: "copy", withExtension: "wav") else {
      logger.error("🔴 未找到 copy.wav 音频文件")
      return
    }
    copySound = try? AVAudioPlayer(contentsOf: url)
    copySound?.prepareToPlay()
    copySound?.volume = 0.2
    setupDefaultsObserver()
  }

  private func setupDefaultsObserver() {
    defaultsObserver = Task { [weak self] in
      for await value in Defaults.updates(.playSound) {
        guard let self else { return }
        self.lock.lock()
        self.playSound = value
        self.lock.unlock()
      }
    }
  }

  func playCopySoundEffect() {
    lock.lock()
    defer { lock.unlock() }

    guard let copySound = copySound else {
      logger.warning("⚠️ copySound 为空，跳过播放")
      return
    }

    guard playSound else {
      logger.debug("🔇 偏好设置关闭了复制音效，跳过播放")
      return
    }

    if copySound.isPlaying {
      copySound.currentTime = 0
    }
    copySound.play()
  }

  deinit {
    defaultsObserver?.cancel()
  }
}
