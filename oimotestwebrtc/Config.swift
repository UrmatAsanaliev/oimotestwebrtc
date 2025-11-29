import Foundation

struct Config {
    static let signalingServerUrl = URL(string: "ws://YOUR_SIGNALING_SERVER_IP:8080")! // Замените на ваш адрес
    static let defaultStunServer = "stun:stun.l.google.com:19302"
}

struct UserConfig {
    let username: String
    let domain: String
    let password: String
    let port: Int
    let realm: String
    let timeoutSec: Int
}

