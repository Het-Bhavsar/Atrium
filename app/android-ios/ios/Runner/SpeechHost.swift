// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// Speech to text on the phone itself (pigeons/pod.dart, SpeechHostApi). Every request asks for on-device recognition,
// so no sound leaves the phone; without an offline model for the phone's language it is "unavailable".
import AVFoundation
import Flutter
import Speech

final class SpeechHost: SpeechHostApi {
  private let events: SpeechFlutterApi
  private let engine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var words = ""
  private var quiet: DispatchWorkItem?
  /// Listening ends this long after the last new word.
  private static let quietSeconds = 2.5
  private static let firstWordSeconds = 8.0

  init(messenger: FlutterBinaryMessenger) { events = SpeechFlutterApi(binaryMessenger: messenger) }

  private static func recognizer() -> SFSpeechRecognizer? {
    guard let r = SFSpeechRecognizer(), r.isAvailable, r.supportsOnDeviceRecognition else { return nil }
    return r
  }

  private static func mayRecognize() async -> Bool {
    await withCheckedContinuation { k in SFSpeechRecognizer.requestAuthorization { k.resume(returning: $0 == .authorized) } }
  }

  private static func mayRecord() async -> Bool {
    await withCheckedContinuation { k in AVAudioSession.sharedInstance().requestRecordPermission { k.resume(returning: $0) } }
  }

  @MainActor
  func listen() async throws -> String? {
    // Before the permission prompts: no point asking on a phone that can't do it.
    guard let recognizer = SpeechHost.recognizer() else { return "unavailable" }
    guard await SpeechHost.mayRecognize(), await SpeechHost.mayRecord() else { return "denied" }
    if task != nil { finish(tell: false) }
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.record, mode: .measurement, options: .duckOthers)
    try session.setActive(true, options: .notifyOthersOnDeactivation)
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0 else { finish(tell: false); return "unavailable" }
    let r = SFSpeechAudioBufferRecognitionRequest()
    r.requiresOnDeviceRecognition = true
    r.shouldReportPartialResults = true
    request = r
    words = ""
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in r.append(buffer) }
    engine.prepare()
    do { try engine.start() } catch { finish(tell: false); return "unavailable" }
    task = recognizer.recognitionTask(with: r) { [weak self] result, error in
      DispatchQueue.main.async {
        guard let self, self.request === r else { return }
        if let result {
          self.words = result.bestTranscription.formattedString
          if result.isFinal { self.finish(tell: true); return }
          self.send(done: false)
          self.arm(SpeechHost.quietSeconds)
        } else if error != nil {
          self.finish(tell: true)
        }
      }
    }
    arm(SpeechHost.firstWordSeconds)
    return nil
  }

  func stop() throws { if task != nil { finish(tell: true) } }

  private func arm(_ seconds: Double) {
    quiet?.cancel()
    let w = DispatchWorkItem { [weak self] in self?.finish(tell: true) }
    quiet = w
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
  }

  private func finish(tell: Bool) {
    quiet?.cancel()
    quiet = nil
    if engine.isRunning { engine.stop() }
    if request != nil { engine.inputNode.removeTap(onBus: 0) }
    request?.endAudio()
    request = nil
    task?.cancel()
    task = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    if tell { send(done: true) }
  }

  private func send(done: Bool) {
    let api = events
    let said = words
    Task { @MainActor in try? await api.onWords(words: said, done: done) }
  }

  func recognizeFile(path: String) async throws -> String {
    guard let recognizer = SpeechHost.recognizer() else {
      throw PigeonError(code: "unavailable", message: "This phone has no offline speech recogniser", details: nil)
    }
    guard await SpeechHost.mayRecognize() else {
      throw PigeonError(code: "denied", message: "Speech recognition is not allowed", details: nil)
    }
    let r = SFSpeechURLRecognitionRequest(url: URL(fileURLWithPath: path))
    r.requiresOnDeviceRecognition = true
    r.shouldReportPartialResults = false
    return await withCheckedContinuation { k in
      var open = true
      recognizer.recognitionTask(with: r) { result, error in
        guard open else { return }
        if let result, result.isFinal {
          open = false
          k.resume(returning: result.bestTranscription.formattedString)
        } else if error != nil {
          // "No speech detected" arrives as an error: nothing heard is a result here.
          open = false
          k.resume(returning: "")
        }
      }
    }
  }
}
