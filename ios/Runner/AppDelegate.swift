import Flutter
import NetworkExtension
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var vpnBridge: AegisVpnBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AegisVpnBridge") {
      let bridge = AegisVpnBridge(messenger: registrar.messenger())
      self.vpnBridge = bridge
    }
  }
}

/// Bridges Flutter MethodChannel/EventChannel to Apple's NetworkExtension framework.
final class AegisVpnBridge: NSObject, FlutterStreamHandler {
  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var eventSink: FlutterEventSink?
  private var tunnelManager: NETunnelProviderManager?
  private var statusObserver: NSObjectProtocol?

  init(messenger: FlutterBinaryMessenger) {
    self.methodChannel = FlutterMethodChannel(
      name: "com.aegisvpn/vpn",
      binaryMessenger: messenger
    )
    self.eventChannel = FlutterEventChannel(
      name: "com.aegisvpn/vpn_state",
      binaryMessenger: messenger
    )
    super.init()
    self.eventChannel.setStreamHandler(self)
    self.methodChannel.setMethodCallHandler(handleMethodCall)
    observeStatusChanges()
    // Pick up a tunnel that is already running (app relaunched while connected).
    NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, _ in
      guard let self = self, let existing = managers?.first else { return }
      DispatchQueue.main.async {
        if self.tunnelManager == nil { self.tunnelManager = existing }
        self.emitCurrentStatus()
      }
    }
  }

  deinit {
    if let observer = statusObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    emitCurrentStatus()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "prepare":
      loadOrCreateManager { manager, error in
        if let error = error {
          result(FlutterError(code: "PREPARE_FAILED", message: error.localizedDescription, details: nil))
        } else {
          self.tunnelManager = manager
          result(true)
        }
      }
    case "connect":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      connectTunnel(args: args, result: result)
    case "disconnect":
      tunnelManager?.connection.stopVPNTunnel()
      eventSink?("disconnected")
      result(nil)
    case "getStats":
      requestTunnelStats(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Asks PacketTunnelProvider.handleAppMessage for WireGuard rx/tx byte counters.
  private func requestTunnelStats(result: @escaping FlutterResult) {
    let empty: [String: Int] = ["rxBytes": 0, "txBytes": 0]
    guard
      let session = tunnelManager?.connection as? NETunnelProviderSession,
      session.status == .connected
    else {
      result(empty)
      return
    }
    do {
      try session.sendProviderMessage(Data([0])) { response in
        let json = response.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Int] }
        DispatchQueue.main.async {
          result(["rxBytes": json?["rxBytes"] ?? 0, "txBytes": json?["txBytes"] ?? 0])
        }
      }
    } catch {
      result(empty)
    }
  }

  private func loadOrCreateManager(completion: @escaping (NETunnelProviderManager?, Error?) -> Void) {
    NETunnelProviderManager.loadAllFromPreferences { managers, error in
      if let error = error {
        completion(nil, error)
        return
      }
      let manager = managers?.first ?? NETunnelProviderManager()
      completion(manager, nil)
    }
  }

  private func connectTunnel(args: [String: Any], result: @escaping FlutterResult) {
    loadOrCreateManager { manager, error in
      guard let manager = manager, error == nil else {
        result(false)
        return
      }

      let wgConfig = args["wgQuickConfig"] as? String ?? ""
      let serverName = args["serverName"] as? String ?? "AegisVPN"
      let endpoint = args["endpoint"] as? String ?? "AegisVPN"
      let killSwitch = args["killSwitch"] as? Bool ?? true

      let proto = NETunnelProviderProtocol()
      proto.providerBundleIdentifier = "com.aegisvpn.aegisVpn.PacketTunnel"
      proto.serverAddress = endpoint
      proto.providerConfiguration = [
        "wgQuickConfig": wgConfig,
        "serverName": serverName,
        "killSwitch": killSwitch
      ]
      if #available(iOS 14.0, *) {
        proto.includeAllNetworks = killSwitch
      }

      manager.protocolConfiguration = proto
      manager.localizedDescription = "AegisVPN — \(serverName)"
      manager.isEnabled = true

      manager.saveToPreferences { saveError in
        if saveError != nil {
          result(false)
          return
        }
        manager.loadFromPreferences { _ in
          do {
            try manager.connection.startVPNTunnel()
            self.tunnelManager = manager
            result(true)
          } catch {
            result(false)
          }
        }
      }
    }
  }

  private func observeStatusChanges() {
    statusObserver = NotificationCenter.default.addObserver(
      forName: .NEVPNStatusDidChange,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.emitCurrentStatus()
    }
  }

  private func emitCurrentStatus() {
    guard let status = tunnelManager?.connection.status else {
      eventSink?("disconnected")
      return
    }
    switch status {
    case .connected:
      eventSink?("connected")
    case .connecting, .reasserting:
      eventSink?("connecting")
    case .disconnecting:
      eventSink?("disconnecting")
    case .disconnected, .invalid:
      eventSink?("disconnected")
    @unknown default:
      eventSink?("disconnected")
    }
  }
}
