import AVFoundation
import CoreLocation
import Flutter
import LocalAuthentication
import Network
import NetworkExtension
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let nativeBridge = EdufyiNativeCoordinator()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = nativeBridge
    nativeBridge.syncNotificationStatusOnLaunch()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    nativeBridge.registerChannels(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

private final class EdufyiNativeCoordinator: NSObject,
  FlutterStreamHandler,
  UNUserNotificationCenterDelegate,
  CLLocationManagerDelegate,
  PHPickerViewControllerDelegate,
  UIDocumentPickerDelegate,
  UIDocumentInteractionControllerDelegate
{
  private let deviceInfoChannelName = "com.edufyi.hr_gps_companion/device_info"
  private let platformBridgeChannelName = "com.edufyi.hr_gps_companion/platform_bridge"
  private let trackingMethodChannelName = "com.edufyi.hr_gps_companion/background_tracking"
  private let trackingEventChannelName = "com.edufyi.hr_gps_companion/background_tracking_events"

  private var channelsBound = false
  private var trackingEventSink: FlutterEventSink?
  private var audioPlayer: AVAudioPlayer?
  private var docInteractionController: UIDocumentInteractionController?

  private lazy var locationManager: CLLocationManager = {
    let manager = CLLocationManager()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyBest
    manager.distanceFilter = kCLCLocationDistanceFilterNoneValueCompat
    return manager
  }()

  private static var kCLCLocationDistanceFilterNoneValueCompat: CLLocationDistance {
    return kCLDistanceFilterNone
  }

  private let pathMonitor = NWPathMonitor()
  private let pathMonitorQueue = DispatchQueue(label: "com.edufyi.hr.network.monitor")
  private var isNetworkConnected = true
  private var currentConnectionIsWifi = false
  private var cachedNotificationsAuthorized = false

  private var pendingPickResult: FlutterResult?
  private var pendingPickMaxBytes: Int = 10 * 1024 * 1024
  private var pendingPickCompressMaxDim: Int = 1400

  // Shift tracking telemetry state (persisted in UserDefaults)
  private let defaults = UserDefaults.standard
  private let kIsRunning = "edufyi_ios_tracking_running"
  private let kEmployeeId = "edufyi_ios_tracking_emp_id"
  private let kIntervalSeconds = "edufyi_ios_tracking_interval"
  private let kAccuracyThreshold = "edufyi_ios_tracking_accuracy"
  private let kStartedAtMs = "edufyi_ios_tracking_started_ms"
  private let kLastHeartbeatMs = "edufyi_ios_tracking_heartbeat_ms"
  private let kLastFixTimestampMs = "edufyi_ios_tracking_fix_ms"
  private let kLastLatitude = "edufyi_ios_tracking_lat"
  private let kLastLongitude = "edufyi_ios_tracking_lng"
  private let kLastAccuracyMeters = "edufyi_ios_tracking_acc"
  private let kTotalFixes = "edufyi_ios_tracking_total_fixes"
  private let kDeviceRegId = "device_registration_id"
  private let kTrackingSessionId = "tracking_session_id"
  private var trackingTimer: Timer?

  override init() {
    super.init()
    pathMonitor.pathUpdateHandler = { [weak self] path in
      self?.isNetworkConnected = (path.status == .satisfied)
      self?.currentConnectionIsWifi = path.usesInterfaceType(.wifi)
    }
    pathMonitor.start(queue: pathMonitorQueue)
  }

  deinit {
    trackingTimer?.invalidate()
    pathMonitor.cancel()
  }

  func syncNotificationStatusOnLaunch() {
    UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
      let status = settings.authorizationStatus
      self?.cachedNotificationsAuthorized =
        (status == .authorized || status == .provisional || status == .ephemeral)
    }
  }

  func registerChannels(messenger: FlutterBinaryMessenger) {
    if channelsBound { return }
    channelsBound = true

    let deviceChannel = FlutterMethodChannel(
      name: deviceInfoChannelName,
      binaryMessenger: messenger
    )
    deviceChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleDeviceInfoCall(call, result: result)
    }

    let bridgeChannel = FlutterMethodChannel(
      name: platformBridgeChannelName,
      binaryMessenger: messenger
    )
    bridgeChannel.setMethodCallHandler { [weak self] call, result in
      self?.handlePlatformBridgeCall(call, result: result)
    }

    let trackingMethodChannel = FlutterMethodChannel(
      name: trackingMethodChannelName,
      binaryMessenger: messenger
    )
    trackingMethodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleTrackingMethodCall(call, result: result)
    }

    let trackingEventChannel = FlutterEventChannel(
      name: trackingEventChannelName,
      binaryMessenger: messenger
    )
    trackingEventChannel.setStreamHandler(self)

    if defaults.bool(forKey: kIsRunning) && hasForegroundLocationPermission() {
      resumeLocationUpdatesIfAuthorized()
    }
  }

  // MARK: - UNUserNotificationCenterDelegate

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound, .badge, .list])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    completionHandler()
  }

  // MARK: - FlutterStreamHandler (Background Tracking Events)

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    trackingEventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    trackingEventSink = nil
    return nil
  }

  // MARK: - Device Info & Wi-Fi Channel

  private func handleDeviceInfoCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getDeviceInfo":
      result(readDeviceInfo())
    case "getWifiInfo":
      readWifiInfo(completion: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func readDeviceInfo() -> [String: Any?] {
    let infoDict = Bundle.main.infoDictionary ?? [:]
    let versionName = (infoDict["CFBundleShortVersionString"] as? String) ?? "2.0.0"
    let buildNumber = (infoDict["CFBundleVersion"] as? String) ?? "2"
    let hwModel = hardwareMachineIdentifier()

    return [
      "platform": "iOS",
      "manufacturer": "Apple",
      "brand": "Apple",
      "model": hwModel.isEmpty ? UIDevice.current.model : hwModel,
      "device": UIDevice.current.name,
      "hardware": hwModel.isEmpty ? UIDevice.current.model : hwModel,
      "osVersion": UIDevice.current.systemVersion,
      "sdkInt": nil,
      "securityPatch": nil,
      "packageName": Bundle.main.bundleIdentifier ?? "com.edufyi.hrGpsCompanion",
      "appVersion": versionName,
      "buildNumber": buildNumber,
      "isPhysicalDevice": !isSimulatorEnvironment(),
      "hasForegroundPermission": hasForegroundLocationPermission(),
      "hasBackgroundPermission": hasBackgroundLocationPermission(),
      "isLocationServiceEnabled": CLLocationManager.locationServicesEnabled(),
    ]
  }

  private func readWifiInfo(completion: @escaping FlutterResult) {
    if #available(iOS 14.0, *) {
      NEHotspotNetwork.fetchCurrent { [weak self] network in
        guard let self else {
          completion([
            "isWifiConnected": false,
            "ssid": nil,
            "bssid": nil,
          ])
          return
        }
        if let network {
          completion([
            "isWifiConnected": true,
            "ssid": network.ssid,
            "bssid": network.bssid,
          ])
        } else {
          completion([
            "isWifiConnected": self.currentConnectionIsWifi,
            "ssid": nil,
            "bssid": nil,
          ])
        }
      }
    } else {
      completion([
        "isWifiConnected": currentConnectionIsWifi,
        "ssid": nil,
        "bssid": nil,
      ])
    }
  }

  private func hardwareMachineIdentifier() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    let mirror = Mirror(reflecting: systemInfo.machine)
    let identifier = mirror.children.reduce(into: "") { partial, element in
      guard let value = element.value as? Int8, value != 0 else { return }
      partial.append(Character(UnicodeScalar(UInt8(value))))
    }
    return identifier
  }

  private func isSimulatorEnvironment() -> Bool {
    #if targetEnvironment(simulator)
      return true
    #else
      return false
    #endif
  }

  // MARK: - Platform Bridge Channel

  private func handlePlatformBridgeCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    let args = call.arguments as? [String: Any] ?? [:]

    switch call.method {
    case "pickFile":
      let imagesOnly = (args["imagesOnly"] as? Bool) ?? false
      pendingPickMaxBytes = (args["maxBytes"] as? Int) ?? (10 * 1024 * 1024)
      pendingPickCompressMaxDim = (args["compressMaxDim"] as? Int) ?? 1400
      if let existing = pendingPickResult {
        existing(nil)
        pendingPickResult = nil
      }
      pendingPickResult = result
      DispatchQueue.main.async { [weak self] in
        self?.presentFileOrPhotoPicker(imagesOnly: imagesOnly)
      }

    case "printOrSavePayslipHtml":
      let html = (args["htmlContent"] as? String) ?? ""
      let jobName = (args["jobName"] as? String) ?? "Edufyi_Payslip"
      if html.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        result(FlutterError(code: "INVALID_HTML", message: "Payslip HTML content is empty.", details: nil))
        return
      }
      DispatchQueue.main.async {
        let controller = UIPrintInteractionController.shared
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .general
        printInfo.jobName = jobName
        controller.printInfo = printInfo
        controller.printFormatter = UIMarkupTextPrintFormatter(markupText: html)
        controller.present(animated: true) { _, completed, _ in
          result(completed)
        }
      }

    case "exportStructuredPayslipPdf":
      do {
        let path = try buildStructuredPayslipPdf(payload: args)
        result(path)
      } catch {
        result(FlutterError(code: "PDF_ERROR", message: error.localizedDescription, details: nil))
      }

    case "shareFile":
      let filePath = (args["filePath"] as? String) ?? ""
      let title = (args["title"] as? String) ?? "Share Document"
      DispatchQueue.main.async { [weak self] in
        result(self?.shareLocalFile(filePath: filePath, title: title) ?? false)
      }

    case "openFile":
      let filePath = (args["filePath"] as? String) ?? ""
      DispatchQueue.main.async { [weak self] in
        result(self?.openLocalFile(filePath: filePath) ?? false)
      }

    case "openExternalUrl":
      let urlString = (args["url"] as? String) ?? ""
      guard let url = URL(string: urlString) else {
        result(false)
        return
      }
      DispatchQueue.main.async {
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      }

    case "setTrackingContext":
      let devId = (args["deviceRegistrationId"] as? String) ?? ""
      let sessId = (args["trackingSessionId"] as? String) ?? ""
      defaults.set(devId, forKey: kDeviceRegId)
      defaults.set(sessId, forKey: kTrackingSessionId)
      result(true)

    case "canCheckBiometrics":
      let ctx = LAContext()
      var authError: NSError?
      let canEval = ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError)
      result(canEval)

    case "authenticateBiometric":
      let subtitle = (args["subtitle"] as? String) ?? "Verify Face ID or Touch ID to continue"
      let ctx = LAContext()
      ctx.localizedFallbackTitle = "Use Password"
      var authError: NSError?
      guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
        result(false)
        return
      }
      ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: subtitle) { success, _ in
        DispatchQueue.main.async {
          result(success)
        }
      }

    case "playNotificationChime":
      let type = (args["type"] as? String) ?? "notification"
      playSynthesizedChime(type: type)
      result(true)

    case "showLocalNotification":
      let rawId = args["id"] as? Int ?? Int(Date().timeIntervalSince1970) % 100000
      let title = (args["title"] as? String) ?? "Edufyi HR ONE"
      let body = (args["body"] as? String) ?? ""
      let playSound = (args["playSound"] as? Bool) ?? true
      scheduleLocalNotification(id: rawId, title: title, body: body, playSound: playSound)
      result(true)

    case "requestNotificationPermission":
      requestNotificationPermission { granted in
        result(granted)
      }

    case "areNotificationsEnabled":
      checkNotificationsEnabled { enabled in
        result(enabled)
      }

    case "syncAppBadgeCount":
      let count = max(0, (args["count"] as? Int) ?? 0)
      syncBadgeCount(count)
      result(true)

    case "openAppNotificationSettings":
      let targetUrlString: String
      if #available(iOS 16.0, *) {
        targetUrlString = UIApplication.openNotificationSettingsURLString
      } else {
        targetUrlString = UIApplication.openSettingsURLString
      }
      guard let url = URL(string: targetUrlString) else {
        result(false)
        return
      }
      DispatchQueue.main.async {
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Notifications & Crystal Chime (iOS)

  private func checkNotificationsEnabled(completion: @escaping (Bool) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
      let status = settings.authorizationStatus
      let granted = (status == .authorized || status == .provisional || status == .ephemeral)
      self?.cachedNotificationsAuthorized = granted
      DispatchQueue.main.async {
        completion(granted)
      }
    }
  }

  private func requestNotificationPermission(completion: @escaping (Bool) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        self?.cachedNotificationsAuthorized = true
        DispatchQueue.main.async {
          UIApplication.shared.registerForRemoteNotifications()
          completion(true)
        }
      case .notDetermined:
        UNUserNotificationCenter.current().requestAuthorization(
          options: [.alert, .sound, .badge]
        ) { [weak self] granted, _ in
          self?.cachedNotificationsAuthorized = granted
          DispatchQueue.main.async {
            if granted {
              UIApplication.shared.registerForRemoteNotifications()
            }
            completion(granted)
          }
        }
      case .denied:
        self?.cachedNotificationsAuthorized = false
        DispatchQueue.main.async {
          completion(false)
        }
      @unknown default:
        DispatchQueue.main.async {
          completion(false)
        }
      }
    }
  }

  private func scheduleLocalNotification(
    id: Int,
    title: String,
    body: String,
    playSound: Bool
  ) {
    UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
      let status = settings.authorizationStatus
      let allowed = (status == .authorized || status == .provisional || status == .ephemeral)
      self?.cachedNotificationsAuthorized = allowed
      guard allowed else { return }

      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = playSound ? .default : nil

      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
      let req = UNNotificationRequest(
        identifier: "edufyi_hr_\(id)",
        content: content,
        trigger: trigger
      )
      UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
  }

  private func syncBadgeCount(_ count: Int) {
    DispatchQueue.main.async {
      if #available(iOS 16.0, *) {
        UNUserNotificationCenter.current().setBadgeCount(count, withCompletionHandler: nil)
      } else {
        UIApplication.shared.applicationIconBadgeNumber = count
      }
    }
  }

  private func playSynthesizedChime(type: String) {
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self else { return }
      let notes: [Double]
      switch type {
      case "announcement":
        notes = [698.46, 880.0, 1046.5] // F5 -> A5 -> C6
      case "success":
        notes = [523.25, 659.25, 783.99, 1046.5] // C5 -> E5 -> G5 -> C6
      default:
        notes = [523.25, 659.25, 783.99] // C5 -> E5 -> G5
      }

      let sampleRate = 44100.0
      let stepSec = 0.085
      let tailSec = 0.14
      let totalSamples = Int((Double(notes.count) * stepSec + tailSec) * sampleRate)
      var pcm = [Int16](repeating: 0, count: totalSamples)

      for (idx, freq) in notes.enumerated() {
        let start = Int(Double(idx) * stepSec * sampleRate)
        let toneLen = Int((stepSec + 0.09) * sampleRate)
        for i in 0..<toneLen {
          let p = start + i
          if p >= totalSamples { break }
          let t = Double(i) / sampleRate
          let env = min(1.0, t / 0.015) * exp(-4.8 * t)
          let wave = sin(2.0 * .pi * freq * t) + 0.25 * sin(4.0 * .pi * freq * t)
          let sampleVal = Double(pcm[p]) + wave * env * 7200.0
          pcm[p] = Int16(max(-32767.0, min(32767.0, sampleVal)))
        }
      }

      let wavData = buildWavData(samples: pcm, sampleRate: Int(sampleRate))
      DispatchQueue.main.async {
        do {
          try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
          try AVAudioSession.sharedInstance().setActive(true)
          let player = try AVAudioPlayer(data: wavData)
          player.prepareToPlay()
          player.play()
          self.audioPlayer = player
        } catch {
          // Audio playback is best-effort only.
        }
      }
    }
  }

  private func buildWavData(samples: [Int16], sampleRate: Int) -> Data {
    let dataByteCount = samples.count * 2
    let riffChunkSize = 36 + dataByteCount
    var data = Data(capacity: 44 + dataByteCount)

    func appendUInt32(_ value: UInt32) {
      var le = value.littleEndian
      data.append(UnsafeBufferPointer(start: &le, count: 1))
    }
    func appendUInt16(_ value: UInt16) {
      var le = value.littleEndian
      data.append(UnsafeBufferPointer(start: &le, count: 1))
    }

    data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
    appendUInt32(UInt32(riffChunkSize))
    data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
    data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
    appendUInt32(16)
    appendUInt16(1) // PCM
    appendUInt16(1) // Mono
    appendUInt32(UInt32(sampleRate))
    appendUInt32(UInt32(sampleRate * 2))
    appendUInt16(2)
    appendUInt16(16)
    data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
    appendUInt32(UInt32(dataByteCount))
    samples.withUnsafeBufferPointer { ptr in
      data.append(ptr)
    }
    return data
  }

  // MARK: - Background Tracking Method Channel (CoreLocation)

  private func handleTrackingMethodCall(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) {
    let args = call.arguments as? [String: Any] ?? [:]

    switch call.method {
    case "startTrackingService":
      guard hasForegroundLocationPermission() else {
        result(
          FlutterError(
            code: "PERMISSION_DENIED",
            message: "Foreground location permission is required.",
            details: nil
          )
        )
        return
      }
      let empId = (args["employeeId"] as? String) ?? ""
      let interval = max(10, (args["intervalSeconds"] as? Int) ?? 30)
      let accuracy = (args["accuracyThresholdMeters"] as? Double) ?? 50.0
      let devId = (args["deviceRegistrationId"] as? String) ?? ""
      let sessId = (args["trackingSessionId"] as? String) ?? ""

      let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
      defaults.set(true, forKey: kIsRunning)
      defaults.set(empId, forKey: kEmployeeId)
      defaults.set(interval, forKey: kIntervalSeconds)
      defaults.set(accuracy, forKey: kAccuracyThreshold)
      defaults.set(nowMs, forKey: kStartedAtMs)
      defaults.set(nowMs, forKey: kLastHeartbeatMs)
      if !devId.isEmpty { defaults.set(devId, forKey: kDeviceRegId) }
      if !sessId.isEmpty { defaults.set(sessId, forKey: kTrackingSessionId) }

      resumeLocationUpdatesIfAuthorized()
      emitTelemetrySnapshot(eventType: "service_started")
      result(readTelemetrySnapshot())

    case "stopTrackingService":
      defaults.set(false, forKey: kIsRunning)
      trackingTimer?.invalidate()
      trackingTimer = nil
      locationManager.allowsBackgroundLocationUpdates = false
      locationManager.stopUpdatingLocation()
      emitTelemetrySnapshot(eventType: "service_stopped")
      result(readTelemetrySnapshot())

    case "updateTrackingInterval":
      let interval = max(10, (args["intervalSeconds"] as? Int) ?? 30)
      defaults.set(interval, forKey: kIntervalSeconds)
      if defaults.bool(forKey: kIsRunning) {
        scheduleHeartbeatTimer(intervalSeconds: interval)
      }
      result(true)

    case "getTrackingSnapshot":
      result(readTelemetrySnapshot())

    case "clearInterruptionFlag":
      result(true)

    case "openBatteryOptimizationSettings":
      guard let url = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      DispatchQueue.main.async {
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func resumeLocationUpdatesIfAuthorized() {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      if self.hasBackgroundLocationPermission() || self.hasForegroundLocationPermission() {
        if let modes = Bundle.main.infoDictionary?["UIBackgroundModes"] as? [String],
           modes.contains("location")
        {
          self.locationManager.allowsBackgroundLocationUpdates = true
        }
        self.locationManager.pausesLocationUpdatesAutomatically = false
        self.locationManager.startUpdatingLocation()
        let interval = max(10, self.defaults.integer(forKey: self.kIntervalSeconds))
        self.scheduleHeartbeatTimer(intervalSeconds: interval == 0 ? 30 : interval)
      }
    }
  }

  private func scheduleHeartbeatTimer(intervalSeconds: Int) {
    trackingTimer?.invalidate()
    trackingTimer = Timer.scheduledTimer(
      withTimeInterval: TimeInterval(intervalSeconds),
      repeats: true
    ) { [weak self] _ in
      guard let self, self.defaults.bool(forKey: self.kIsRunning) else { return }
      let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
      self.defaults.set(nowMs, forKey: self.kLastHeartbeatMs)
      self.locationManager.requestLocation()
      self.emitTelemetrySnapshot(eventType: "heartbeat")
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard defaults.bool(forKey: kIsRunning), let loc = locations.last else { return }
    let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
    defaults.set(nowMs, forKey: kLastHeartbeatMs)
    defaults.set(nowMs, forKey: kLastFixTimestampMs)
    defaults.set(loc.coordinate.latitude, forKey: kLastLatitude)
    defaults.set(loc.coordinate.longitude, forKey: kLastLongitude)
    defaults.set(loc.horizontalAccuracy, forKey: kLastAccuracyMeters)
    defaults.set(defaults.integer(forKey: kTotalFixes) + 1, forKey: kTotalFixes)
    emitTelemetrySnapshot(eventType: "location_fix")
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Wait for next CoreLocation interval update gracefully.
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    emitTelemetrySnapshot(eventType: "permission_changed")
  }

  private func hasForegroundLocationPermission() -> Bool {
    let status = locationManager.authorizationStatus
    return status == .authorizedWhenInUse || status == .authorizedAlways
  }

  private func hasBackgroundLocationPermission() -> Bool {
    return locationManager.authorizationStatus == .authorizedAlways
  }

  private func readTelemetrySnapshot() -> [String: Any?] {
    let isRunning = defaults.bool(forKey: kIsRunning)
    let startedMs = defaults.object(forKey: kStartedAtMs) as? Int64
    let heartbeatMs = defaults.object(forKey: kLastHeartbeatMs) as? Int64
    let fixTimeMs = defaults.object(forKey: kLastFixTimestampMs) as? Int64
    let hasLat = defaults.object(forKey: kLastLatitude) != nil
    let hasLng = defaults.object(forKey: kLastLongitude) != nil
    let accVal = defaults.object(forKey: kLastAccuracyMeters) as? Double

    return [
      "isServiceRunning": isRunning,
      "employeeId": defaults.string(forKey: kEmployeeId) ?? "",
      "intervalSeconds": max(10, defaults.integer(forKey: kIntervalSeconds) == 0 ? 30 : defaults.integer(forKey: kIntervalSeconds)),
      "accuracyThresholdMeters": defaults.double(forKey: kAccuracyThreshold) == 0 ? 50.0 : defaults.double(forKey: kAccuracyThreshold),
      "startedAtMs": startedMs,
      "lastHeartbeatMs": heartbeatMs,
      "lastFixTimestampMs": fixTimeMs,
      "lastLatitude": hasLat ? defaults.double(forKey: kLastLatitude) : nil,
      "lastLongitude": hasLng ? defaults.double(forKey: kLastLongitude) : nil,
      "lastAccuracyMeters": accVal,
      "totalFixes": defaults.integer(forKey: kTotalFixes),
      "hasForegroundPermission": hasForegroundLocationPermission(),
      "hasBackgroundPermission": hasBackgroundLocationPermission(),
      "hasNotificationPermission": cachedNotificationsAuthorized,
      "isGpsEnabled": CLLocationManager.locationServicesEnabled(),
      "isIgnoringBatteryOptimizations": true,
      "isBatterySaverEnabled": ProcessInfo.processInfo.isLowPowerModeEnabled,
      "isNetworkConnected": isNetworkConnected,
      "wasInterruptedUnexpectedly": false,
      "interruptionReason": "",
    ]
  }

  private func emitTelemetrySnapshot(eventType: String) {
    guard let sink = trackingEventSink else { return }
    var snapshot = readTelemetrySnapshot()
    snapshot["eventType"] = eventType
    DispatchQueue.main.async {
      sink(snapshot)
    }
  }

  // MARK: - Top ViewController, Picker, PDF & File Helpers

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    let keyWindow = activeScene?.windows.first { $0.isKeyWindow } ?? activeScene?.windows.first
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private func presentFileOrPhotoPicker(imagesOnly: Bool) {
    guard let presenter = topViewController() else {
      pendingPickResult?(nil)
      pendingPickResult = nil
      return
    }
    if imagesOnly {
      var config = PHPickerConfiguration(photoLibrary: .shared())
      config.selectionLimit = 1
      config.filter = .images
      let picker = PHPickerViewController(configuration: config)
      picker.delegate = self
      presenter.present(picker, animated: true)
    } else {
      let types: [UTType] = [.pdf, .image, .data, .item]
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
      picker.delegate = self
      picker.allowsMultipleSelection = false
      presenter.present(picker, animated: true)
    }
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let provider = results.first?.itemProvider,
          provider.canLoadObject(ofClass: UIImage.self)
    else {
      pendingPickResult?(nil)
      pendingPickResult = nil
      return
    }
    provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
      guard let self else { return }
      if let image = object as? UIImage {
        self.encodePickedImage(image, suggestedName: "upload_\(Int(Date().timeIntervalSince1970)).jpg")
      } else {
        DispatchQueue.main.async {
          self.pendingPickResult?(nil)
          self.pendingPickResult = nil
        }
      }
    }
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    guard let fileUrl = urls.first else {
      pendingPickResult?(nil)
      pendingPickResult = nil
      return
    }
    let fileName = fileUrl.lastPathComponent
    let ext = fileUrl.pathExtension.lowercased()
    let mime: String
    switch ext {
    case "pdf":
      mime = "application/pdf"
    case "png":
      mime = "image/png"
    case "jpg", "jpeg":
      mime = "image/jpeg"
    case "webp":
      mime = "image/webp"
    default:
      mime = "application/octet-stream"
    }

    if mime.hasPrefix("image/"), let img = UIImage(contentsOfFile: fileUrl.path) {
      encodePickedImage(img, suggestedName: fileName)
      return
    }

    do {
      let data = try Data(contentsOf: fileUrl)
      if data.count > pendingPickMaxBytes {
        let mb = String(format: "%.1f", Double(pendingPickMaxBytes) / (1024.0 * 1024.0))
        pendingPickResult?(
          FlutterError(
            code: "FILE_TOO_LARGE",
            message: "File exceeds the \(mb) MB limit.",
            details: nil
          )
        )
        pendingPickResult = nil
        return
      }
      let b64 = data.base64EncodedString()
      pendingPickResult?([
        "fileName": fileName,
        "mimeType": mime,
        "sizeBytes": data.count,
        "base64Data": b64,
        "dataUrl": "data:\(mime);base64,\(b64)",
      ])
    } catch {
      pendingPickResult?(
        FlutterError(code: "PICK_FAILED", message: error.localizedDescription, details: nil)
      )
    }
    pendingPickResult = nil
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPickResult?(nil)
    pendingPickResult = nil
  }

  private func encodePickedImage(_ image: UIImage, suggestedName: String) {
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self else { return }
      let maxDim = CGFloat(self.pendingPickCompressMaxDim)
      let scaleRatio = min(1.0, maxDim / max(image.size.width, image.size.height))
      let targetSize = CGSize(
        width: max(1, floor(image.size.width * scaleRatio)),
        height: max(1, floor(image.size.height * scaleRatio))
      )
      let renderer = UIGraphicsImageRenderer(size: targetSize)
      let resized = renderer.image { _ in
        image.draw(in: CGRect(origin: .zero, size: targetSize))
      }

      var quality: CGFloat = 0.85
      var data = resized.jpegData(compressionQuality: quality) ?? Data()
      while data.count > self.pendingPickMaxBytes && quality > 0.35 {
        quality -= 0.1
        if let compressed = resized.jpegData(compressionQuality: quality) {
          data = compressed
        }
      }

      let finalName = suggestedName.lowercased().hasSuffix(".jpg") || suggestedName.lowercased().hasSuffix(".jpeg")
        ? suggestedName
        : "\(suggestedName).jpg"
      let b64 = data.base64EncodedString()

      DispatchQueue.main.async {
        self.pendingPickResult?([
          "fileName": finalName,
          "mimeType": "image/jpeg",
          "sizeBytes": data.count,
          "base64Data": b64,
          "dataUrl": "data:image/jpeg;base64,\(b64)",
        ])
        self.pendingPickResult = nil
      }
    }
  }

  private func buildStructuredPayslipPdf(payload: [String: Any]) throws -> String {
    func str(_ key: String, _ fallback: String = "-") -> String {
      guard let raw = payload[key] else { return fallback }
      let s = String(describing: raw).trimmingCharacters(in: .whitespacesAndNewlines)
      return s.isEmpty || s == "null" ? fallback : s
    }

    let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842)
    let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

    let data = renderer.pdfData { ctx in
      ctx.beginPage()
      let cg = ctx.cgContext

      // Header Banner
      cg.setFillColor(UIColor(red: 14 / 255, green: 116 / 255, blue: 144 / 255, alpha: 1).cgColor)
      cg.fill(CGRect(x: 0, y: 0, width: 595, height: 84))

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.boldSystemFont(ofSize: 20),
        .foregroundColor: UIColor.white,
      ]
      let subAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 11, weight: .medium),
        .foregroundColor: UIColor(white: 1.0, alpha: 0.9),
      ]
      "Edufyi HR ONE · Official Payslip".draw(at: CGPoint(x: 32, y: 20), withAttributes: titleAttrs)
      "Pay Period: \(str("monthLabel")) · Status: \(str("status"))".draw(
        at: CGPoint(x: 32, y: 48),
        withAttributes: subAttrs
      )

      let headingAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.boldSystemFont(ofSize: 12),
        .foregroundColor: UIColor(red: 15 / 255, green: 118 / 255, blue: 110 / 255, alpha: 1),
      ]
      let labelAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
        .foregroundColor: UIColor.darkGray,
      ]
      let valueAttrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.boldSystemFont(ofSize: 10.5),
        .foregroundColor: UIColor.black,
      ]

      var y: CGFloat = 104
      "Employee & Pay Period Details".draw(at: CGPoint(x: 32, y: y), withAttributes: headingAttrs)
      y += 20

      let infoBox = CGRect(x: 32, y: y, width: 531, height: 88)
      cg.setFillColor(UIColor(red: 244 / 255, green: 248 / 255, blue: 251 / 255, alpha: 1).cgColor)
      cg.fill(infoBox)
      cg.setStrokeColor(UIColor(red: 210 / 255, green: 222 / 255, blue: 230 / 255, alpha: 1).cgColor)
      cg.stroke(infoBox)

      func drawPair(x: CGFloat, rowY: CGFloat, label: String, value: String) {
        label.draw(at: CGPoint(x: x, y: rowY), withAttributes: labelAttrs)
        String(value.prefix(34)).draw(at: CGPoint(x: x, y: rowY + 13), withAttributes: valueAttrs)
      }

      drawPair(x: 44, rowY: y + 10, label: "Employee Name", value: str("employeeName"))
      drawPair(x: 230, rowY: y + 10, label: "Employee ID", value: str("employeeId"))
      drawPair(x: 405, rowY: y + 10, label: "Department", value: str("department"))

      drawPair(x: 44, rowY: y + 48, label: "Designation", value: str("designation"))
      drawPair(
        x: 230,
        rowY: y + 48,
        label: "Paid / Working Days",
        value: "\(str("paidDays", "0")) / \(str("workingDays", "30")) (LOP: \(str("lopDays", "0")))"
      )
      drawPair(x: 405, rowY: y + 48, label: "Bank / IFSC", value: "\(str("bankName")) · \(str("accountNumber"))")

      y += 108

      let earnings = (payload["earningsList"] as? [[String: Any]]) ?? []
      let deductions = (payload["deductionsList"] as? [[String: Any]]) ?? []
      let rowCount = max(earnings.count, deductions.count, 1)

      "Earnings".draw(at: CGPoint(x: 32, y: y), withAttributes: headingAttrs)
      "Deductions".draw(at: CGPoint(x: 312, y: y), withAttributes: headingAttrs)
      y += 18

      let tableHeight = CGFloat(20 + rowCount * 22)
      let tableRect = CGRect(x: 32, y: y, width: 531, height: tableHeight)
      cg.stroke(tableRect)
      cg.move(to: CGPoint(x: 297, y: y))
      cg.addLine(to: CGPoint(x: 297, y: y + tableHeight))
      cg.strokePath()

      var ey = y + 10
      for i in 0..<rowCount {
        if i < earnings.count {
          let item = earnings[i]
          let name = String(describing: item["name"] ?? "")
          let amt = String(describing: item["amount"] ?? "0")
          String(name.prefix(26)).draw(at: CGPoint(x: 42, y: ey), withAttributes: labelAttrs)
          amt.draw(at: CGPoint(x: 215, y: ey), withAttributes: valueAttrs)
        }
        if i < deductions.count {
          let item = deductions[i]
          let name = String(describing: item["name"] ?? "")
          let amt = String(describing: item["amount"] ?? "0")
          String(name.prefix(26)).draw(at: CGPoint(x: 308, y: ey), withAttributes: labelAttrs)
          amt.draw(at: CGPoint(x: 480, y: ey), withAttributes: valueAttrs)
        }
        ey += 22
      }

      y += tableHeight + 18
      let totalRect = CGRect(x: 32, y: y, width: 531, height: 68)
      cg.setFillColor(UIColor(red: 244 / 255, green: 248 / 255, blue: 251 / 255, alpha: 1).cgColor)
      cg.fill(totalRect)
      cg.stroke(totalRect)

      drawPair(x: 44, rowY: y + 10, label: "Gross Earnings", value: str("grossEarningsFormatted", "0"))
      drawPair(x: 220, rowY: y + 10, label: "Total Deductions", value: str("totalDeductionsFormatted", "0"))
      drawPair(x: 400, rowY: y + 10, label: "Net Pay", value: str("netPayFormatted", "0"))

      let netWords = str("netPayInWords", "")
      if netWords != "-" {
        String("In words: \(netWords)".prefix(85)).draw(
          at: CGPoint(x: 44, y: y + 48),
          withAttributes: labelAttrs
        )
      }

      "System-generated official payslip from Edufyi HR ONE".draw(
        at: CGPoint(x: 32, y: 804),
        withAttributes: labelAttrs
      )
    }

    let safeEmp = str("employeeId", "EMP").replacingOccurrences(
      of: "[^A-Za-z0-9_-]",
      with: "_",
      options: .regularExpression
    )
    let safeMonth = str("month", "Payslip").replacingOccurrences(
      of: "[^A-Za-z0-9_-]",
      with: "_",
      options: .regularExpression
    )
    let outUrl = FileManager.default.temporaryDirectory.appendingPathComponent(
      "Payslip_\(safeEmp)_\(safeMonth).pdf"
    )
    try data.write(to: outUrl, options: .atomic)
    return outUrl.path
  }

  private func shareLocalFile(filePath: String, title: String) -> Bool {
    guard !filePath.isEmpty, FileManager.default.fileExists(atPath: filePath),
          let presenter = topViewController()
    else { return false }
    let fileUrl = URL(fileURLWithPath: filePath)
    let activity = UIActivityViewController(activityItems: [fileUrl], applicationActivities: nil)
    activity.setValue(title, forKey: "subject")
    if let popover = activity.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY,
        width: 1,
        height: 1
      )
    }
    presenter.present(activity, animated: true)
    return true
  }

  private func openLocalFile(filePath: String) -> Bool {
    guard !filePath.isEmpty, FileManager.default.fileExists(atPath: filePath) else {
      return false
    }
    let controller = UIDocumentInteractionController(url: URL(fileURLWithPath: filePath))
    controller.delegate = self
    docInteractionController = controller
    return controller.presentPreview(animated: true)
  }

  func documentInteractionControllerViewControllerForPreview(
    _ controller: UIDocumentInteractionController
  ) -> UIViewController {
    return topViewController() ?? UIViewController()
  }
}
