extension RPC {
  static func discovery(_ method: String, params: Object) -> Object? {
    switch method {
    case "initialize":
      let versions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
      let version = params["protocolVersion"] as? String ?? ""
      return [
        "protocolVersion": versions.contains(version) ? version : versions[0],
        "capabilities": ["tools": Object()], "serverInfo": ["name": "HyprMac", "version": "0.1.0"],
      ]
    case "ping": return [:]
    case "tools/list": return ["tools": Command.all.map(\.schema)]
    default: return nil
    }
  }
}
