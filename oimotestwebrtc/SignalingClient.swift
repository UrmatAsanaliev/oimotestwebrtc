import Foundation
import WebRTC

protocol SignalingClientDelegate: AnyObject {
    func signalClientDidConnect(_ signalClient: SignalingClient)
    func signalClientDidDisconnect(_ signalClient: SignalingClient)
    func signalClient(_ signalClient: SignalingClient, didReceiveRemoteSdp sdp: RTCSessionDescription)
    func signalClient(_ signalClient: SignalingClient, didReceiveCandidate candidate: RTCIceCandidate)
}

/// Клиент сигнализации (SignalingClient)
/// Отвечает за обмен служебными сообщениями с сервером через WebSocket.
/// Передает SDP (параметры сессии) и ICE Candidates (сетевые маршруты).
final class SignalingClient {
    
    private let webSocket: URLSessionWebSocketTask
    weak var delegate: SignalingClientDelegate?
    
    init(url: URL) {
        self.webSocket = URLSession.shared.webSocketTask(with: url)
    }
    
    /// Устанавливает соединение с WebSocket сервером.
    func connect() {
        self.webSocket.resume()
        self.readMessage()
    }
    
    /// Отправляет локальный SDP (Session Description Protocol) на сервер.
    /// SDP содержит информацию о кодеках, шифровании и медиа-потоках.
    func send(sdp rtcSdp: RTCSessionDescription) {
        let message = Message.sdp(SessionDescription(from: rtcSdp))
        do {
            let data = try JSONEncoder().encode(message)
            let message = URLSessionWebSocketTask.Message.data(data)
            self.webSocket.send(message) { error in
                if let error = error {
                    debugPrint("Error sending sdp: \(error)")
                }
            }
        } catch {
            debugPrint("Error encoding sdp: \(error)")
        }
    }
    
    /// Отправляет локальный ICE Candidate на сервер.
    /// ICE Candidate содержит IP-адрес и порт, через которые можно соединиться с устройством.
    func send(candidate rtcIceCandidate: RTCIceCandidate) {
        let message = Message.candidate(IceCandidate(from: rtcIceCandidate))
        do {
            let data = try JSONEncoder().encode(message)
            let message = URLSessionWebSocketTask.Message.data(data)
            self.webSocket.send(message) { error in
                if let error = error {
                    debugPrint("Error sending candidate: \(error)")
                }
            }
        } catch {
            debugPrint("Error encoding candidate: \(error)")
        }
    }
    
    /// Отправляет запрос на регистрацию (Login) на сервер.
    /// Данные отправляются в формате JSON.
    func login(idUri: String, registrarUri: String, proxy: String, username: String, password: String) {
        let loginData = LoginData(idUri: idUri, registrarUri: registrarUri, proxy: proxy, username: username, password: password)
        let message = Message.login(loginData)
        do {
            let data = try JSONEncoder().encode(message)
            let message = URLSessionWebSocketTask.Message.data(data)
            self.webSocket.send(message) { error in
                if let error = error {
                    debugPrint("Error sending login: \(error)")
                }
            }
        } catch {
            debugPrint("Error encoding login: \(error)")
        }
    }
    
    /// Постоянно слушает входящие сообщения от WebSocket сервера.
    private func readMessage() {
        self.webSocket.receive { [weak self] result in
            switch result {
            case .success(let message):
                switch message {
                case .data(let data):
                    self?.handleMessage(from: data)
                case .string(let string):
                    if let data = string.data(using: .utf8) {
                        self?.handleMessage(from: data)
                    }
                @unknown default:
                    debugPrint("Unknown message type")
                }
                self?.readMessage() // Продолжаем слушать следующие сообщения
            case .failure(let error):
                debugPrint("Error receiving message: \(error)")
                self?.delegate?.signalClientDidDisconnect(self!)
            }
        }
    }
    
    /// Разбирает полученное сообщение (JSON) и вызывает соответствующие методы делегата.
    private func handleMessage(from data: Data) {
        do {
            let message = try JSONDecoder().decode(Message.self, from: data)
            switch message {
            case .sdp(let sessionDescription):
                self.delegate?.signalClient(self, didReceiveRemoteSdp: sessionDescription.rtcSessionDescription)
            case .candidate(let iceCandidate):
                self.delegate?.signalClient(self, didReceiveCandidate: iceCandidate.rtcIceCandidate)
            case .login(_):
                // Ответ на логин (если сервер присылает его в таком же формате)
                break
            }
        } catch {
            debugPrint("Error decoding message: \(error)")
        }
    }
}

// MARK: - Codable Models

enum Message: Codable {
    case sdp(SessionDescription)
    case candidate(IceCandidate)
    case login(LoginData)
}

struct LoginData: Codable {
    let idUri: String
    let registrarUri: String
    let proxy: String
    let username: String
    let password: String // Warning: Sending password in plain text over JSON is not secure unless WSS is used
}

struct SessionDescription: Codable {
    let sdp: String
    let type: String
    
    init(from rtcSdp: RTCSessionDescription) {
        self.sdp = rtcSdp.sdp
        switch rtcSdp.type {
        case .offer:    self.type = "offer"
        case .prAnswer: self.type = "prAnswer"
        case .answer:   self.type = "answer"
        @unknown default: fatalError("Unknown RTCSdpType")
        }
    }
    
    var rtcSessionDescription: RTCSessionDescription {
        let type: RTCSdpType
        switch self.type {
        case "offer":    type = .offer
        case "prAnswer": type = .prAnswer
        case "answer":   type = .answer
        default: fatalError("Unknown sdp type: \(self.type)")
        }
        return RTCSessionDescription(type: type, sdp: self.sdp)
    }
}

struct IceCandidate: Codable {
    let sdp: String
    let sdpMLineIndex: Int32
    let sdpMid: String?
    
    init(from rtcIceCandidate: RTCIceCandidate) {
        self.sdp = rtcIceCandidate.sdp
        self.sdpMLineIndex = rtcIceCandidate.sdpMLineIndex
        self.sdpMid = rtcIceCandidate.sdpMid
    }
    
    var rtcIceCandidate: RTCIceCandidate {
        return RTCIceCandidate(sdp: self.sdp, sdpMLineIndex: self.sdpMLineIndex, sdpMid: self.sdpMid)
    }
}
