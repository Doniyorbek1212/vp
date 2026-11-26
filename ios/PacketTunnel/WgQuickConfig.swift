import Foundation
import WireGuardKit

enum WgQuickConfigError: LocalizedError {
  case invalidLine(String)
  case missingInterface
  case missingPeer
  case invalidValue(String)

  var errorDescription: String? {
    switch self {
    case .invalidLine(let line): return "Invalid config line: \(line)"
    case .missingInterface: return "Config has no valid [Interface] PrivateKey"
    case .missingPeer: return "Config has no valid [Peer]"
    case .invalidValue(let key): return "Invalid value for \(key)"
    }
  }
}

/// Minimal wg-quick (.conf) parser that builds a WireGuardKit `TunnelConfiguration`.
/// Mirrors `WireGuardConfig.tryParse` in Dart (the app sends `toWgQuickConfig()` output
/// or a user-imported .conf). The full parser in wireguard-apple lives in the app
/// sources, not in the WireGuardKit library product, so it is not available here.
enum WgQuickConfig {
  static func parse(_ text: String, name: String? = nil) throws -> TunnelConfiguration {
    var section: String?
    var interfaceAttrs: [String: String]?
    var peerAttrs: [[String: String]] = []

    for rawLine in text.components(separatedBy: .newlines) {
      let withoutComment = rawLine.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
      let line = withoutComment.trimmingCharacters(in: .whitespaces)
      if line.isEmpty { continue }

      if line.hasPrefix("[") && line.hasSuffix("]") {
        section = line.dropFirst().dropLast().trimmingCharacters(in: .whitespaces).lowercased()
        if section == "interface" && interfaceAttrs == nil { interfaceAttrs = [:] }
        if section == "peer" { peerAttrs.append([:]) }
        continue
      }

      guard let eq = line.firstIndex(of: "=") else { throw WgQuickConfigError.invalidLine(line) }
      let key = line[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
      let value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)

      switch section {
      case "interface":
        interfaceAttrs?[key] = merged(interfaceAttrs?[key], value)
      case "peer":
        peerAttrs[peerAttrs.count - 1][key] = merged(peerAttrs[peerAttrs.count - 1][key], value)
      default:
        throw WgQuickConfigError.invalidLine(line)
      }
    }

    guard let attrs = interfaceAttrs else { throw WgQuickConfigError.missingInterface }
    let interface = try buildInterface(attrs)
    let peers = try peerAttrs.map(buildPeer)
    guard !peers.isEmpty else { throw WgQuickConfigError.missingPeer }
    return TunnelConfiguration(name: name, interface: interface, peers: peers)
  }

  // Repeated keys (e.g. two Address lines) are joined like wg-quick does.
  private static func merged(_ existing: String?, _ value: String) -> String {
    guard let existing = existing, !existing.isEmpty else { return value }
    return "\(existing),\(value)"
  }

  private static func list(_ value: String?) -> [String] {
    (value ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  }

  private static func ranges(_ value: String?, key: String) throws -> [IPAddressRange] {
    try list(value).map {
      guard let range = IPAddressRange(from: $0) else { throw WgQuickConfigError.invalidValue(key) }
      return range
    }
  }

  private static func buildInterface(_ attrs: [String: String]) throws -> InterfaceConfiguration {
    guard let privateKey = attrs["privatekey"].flatMap({ PrivateKey(base64Key: $0) }) else {
      throw WgQuickConfigError.missingInterface
    }
    var interface = InterfaceConfiguration(privateKey: privateKey)
    interface.addresses = try ranges(attrs["address"], key: "Address")
    interface.dns = list(attrs["dns"]).compactMap { DNSServer(from: $0) }
    if let mtu = attrs["mtu"] {
      guard let value = UInt16(mtu) else { throw WgQuickConfigError.invalidValue("MTU") }
      interface.mtu = value
    }
    if let port = attrs["listenport"] {
      guard let value = UInt16(port) else { throw WgQuickConfigError.invalidValue("ListenPort") }
      interface.listenPort = value
    }
    return interface
  }

  private static func buildPeer(_ attrs: [String: String]) throws -> PeerConfiguration {
    guard let publicKey = attrs["publickey"].flatMap({ PublicKey(base64Key: $0) }) else {
      throw WgQuickConfigError.missingPeer
    }
    var peer = PeerConfiguration(publicKey: publicKey)
    peer.allowedIPs = try ranges(attrs["allowedips"], key: "AllowedIPs")
    if let psk = attrs["presharedkey"] {
      guard let key = PreSharedKey(base64Key: psk) else { throw WgQuickConfigError.invalidValue("PresharedKey") }
      peer.preSharedKey = key
    }
    if let endpoint = attrs["endpoint"] {
      guard let value = Endpoint(from: endpoint) else { throw WgQuickConfigError.invalidValue("Endpoint") }
      peer.endpoint = value
    }
    if let keepalive = attrs["persistentkeepalive"] {
      guard let value = UInt16(keepalive) else { throw WgQuickConfigError.invalidValue("PersistentKeepalive") }
      peer.persistentKeepAlive = value
    }
    return peer
  }
}

/// Sums per-peer byte counters from WireGuard's UAPI runtime configuration.
enum TrafficCounters {
  static func jsonData(fromUAPI uapi: String?) -> Data {
    var rx: UInt64 = 0
    var tx: UInt64 = 0
    for line in (uapi ?? "").split(separator: "\n") {
      if line.hasPrefix("rx_bytes=") {
        rx += UInt64(line.dropFirst("rx_bytes=".count)) ?? 0
      } else if line.hasPrefix("tx_bytes=") {
        tx += UInt64(line.dropFirst("tx_bytes=".count)) ?? 0
      }
    }
    let body: [String: UInt64] = ["rxBytes": rx, "txBytes": tx]
    return (try? JSONSerialization.data(withJSONObject: body)) ?? Data()
  }
}
