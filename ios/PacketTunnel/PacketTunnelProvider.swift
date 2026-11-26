import NetworkExtension
import WireGuardKit
import os.log

/// iOS Network Extension running the WireGuard tunnel through WireGuardKit.
/// The app passes the wg-quick config in `providerConfiguration["wgQuickConfig"]`
/// (see `AegisVpnBridge.connectTunnel` in AppDelegate.swift).
final class PacketTunnelProvider: NEPacketTunnelProvider {
  private let logger = OSLog(subsystem: "com.aegisvpn.packetTunnel", category: "tunnel")

  private lazy var adapter: WireGuardAdapter = {
    WireGuardAdapter(with: self) { [weak self] _, message in
      guard let self = self else { return }
      os_log("%{public}@", log: self.logger, type: .debug, message)
    }
  }()

  override func startTunnel(
    options: [String: NSObject]?,
    completionHandler: @escaping (Error?) -> Void
  ) {
    guard
      let protocolConfig = protocolConfiguration as? NETunnelProviderProtocol,
      let wgQuickConfig = protocolConfig.providerConfiguration?["wgQuickConfig"] as? String,
      !wgQuickConfig.isEmpty
    else {
      completionHandler(NSError(domain: "com.aegisvpn", code: 1001, userInfo: [
        NSLocalizedDescriptionKey: "Missing WireGuard configuration"
      ]))
      return
    }

    let tunnelConfiguration: TunnelConfiguration
    do {
      tunnelConfiguration = try WgQuickConfig.parse(wgQuickConfig, name: "AegisVPN")
    } catch {
      os_log("Invalid WireGuard config: %{public}@", log: logger, type: .error, error.localizedDescription)
      completionHandler(error)
      return
    }

    os_log("Starting WireGuard tunnel", log: logger, type: .info)
    adapter.start(tunnelConfiguration: tunnelConfiguration) { [weak self] adapterError in
      if let adapterError = adapterError, let self = self {
        os_log("WireGuard start failed: %{public}@", log: self.logger, type: .error, String(describing: adapterError))
      }
      completionHandler(adapterError)
    }
  }

  override func stopTunnel(
    with reason: NEProviderStopReason,
    completionHandler: @escaping () -> Void
  ) {
    os_log("Stopping WireGuard tunnel (reason: %d)", log: logger, type: .info, reason.rawValue)
    adapter.stop { [weak self] adapterError in
      if let adapterError = adapterError, let self = self {
        os_log("WireGuard stop failed: %{public}@", log: self.logger, type: .error, String(describing: adapterError))
      }
      completionHandler()
    }
  }

  /// Any message from the app is a stats request; replies `{"rxBytes":N,"txBytes":N}`.
  override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
    guard let completionHandler = completionHandler else { return }
    adapter.getRuntimeConfiguration { uapi in
      completionHandler(TrafficCounters.jsonData(fromUAPI: uapi))
    }
  }
}
