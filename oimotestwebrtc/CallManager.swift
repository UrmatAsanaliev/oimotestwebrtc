import Foundation
import WebRTC
import Combine

/// Менеджер звонков (CallManager)
/// Этот класс является "мозгом" приложения для звонков.
/// Он координирует работу между SignalingClient (сеть/сигнализация) и WebRTCClient (медиа/звук).
final class CallManager: ObservableObject {
    
    private let signalingClient: SignalingClient
    private let webRTCClient: WebRTCClient
    
    @Published var connectionState: RTCIceConnectionState = .new
    @Published var hasLocalSdp: Bool = false
    @Published var hasRemoteSdp: Bool = false
    
    init() {
        self.signalingClient = SignalingClient(url: Config.signalingServerUrl)
        self.webRTCClient = WebRTCClient()
        
        self.signalingClient.delegate = self
        self.webRTCClient.delegate = self
    }
    
    /// Устанавливает соединение с сервером сигнализации (WebSocket).
    /// Это нужно сделать перед началом любых действий (регистрация, звонок).
    func connect() {
        self.signalingClient.connect()
    }
    
    /// Выполняет вход (регистрацию) на сервере.
    /// Формирует SIP URI (адреса) на основе конфигурации пользователя.
    /// - Parameter config: Конфигурация пользователя (логин, пароль, домен и т.д.)
    func login(config: UserConfig) {
        let idUri = "sip:\(config.username)@\(config.domain)"
        let registrarUri = "sip:\(config.domain):\(config.port)"
        
        // Construct proxy URI with transport parameters as in the legacy code
        let proxy = "sip:\(config.domain):\(config.port);transport=udp;lr;rport"
        // Send login message to signaling server
        self.signalingClient.login(idUri: idUri, registrarUri: registrarUri, proxy: proxy, username: config.username, password: config.password)
    }
    
    /// Начинает исходящий звонок.
    /// 1. Просит WebRTC создать Offer (предложение с параметрами кодеков и сети).
    /// 2. Отправляет этот Offer на сервер сигнализации.
    func startCall() {
        self.webRTCClient.offer { [weak self] sdp in
            self?.hasLocalSdp = true
            self?.signalingClient.send(sdp: sdp)
        }
    }
    
    /// Отвечает на входящий звонок.
    /// 1. Просит WebRTC создать Answer (ответ на предложение звонящего).
    /// 2. Отправляет этот Answer на сервер сигнализации.
    func answerCall() {
        self.webRTCClient.answer { [weak self] sdp in
            self?.hasLocalSdp = true
            self?.signalingClient.send(sdp: sdp)
        }
    }
}

extension CallManager: SignalingClientDelegate {
    func signalClientDidConnect(_ signalClient: SignalingClient) {
        print("Signaling client connected")
    }
    
    func signalClientDidDisconnect(_ signalClient: SignalingClient) {
        print("Signaling client disconnected")
    }
    
    /// Вызывается, когда сервер присылает SDP (параметры соединения) от собеседника.
    /// Мы передаем эти параметры в WebRTCClient, чтобы он знал, как соединиться.
    func signalClient(_ signalClient: SignalingClient, didReceiveRemoteSdp sdp: RTCSessionDescription) {
        self.webRTCClient.set(remoteSdp: sdp) { [weak self] error in
            self?.hasRemoteSdp = true
            // Если мы получили Offer (входящий звонок), мы должны ответить.
            // В реальном приложении здесь можно показать экран "Входящий звонок".
        }
    }
    
    /// Вызывается, когда сервер присылает ICE Candidate (сетевой маршрут) от собеседника.
    /// Мы добавляем этот маршрут в WebRTCClient.
    func signalClient(_ signalClient: SignalingClient, didReceiveCandidate candidate: RTCIceCandidate) {
        self.webRTCClient.set(remoteCandidate: candidate)
    }
}

extension CallManager: WebRTCClientDelegate {
    /// Вызывается при изменении статуса WebRTC соединения (подключение, отключение, ошибка).
    func webRTCClient(_ client: WebRTCClient, didChangeConnectionState state: RTCIceConnectionState) {
        DispatchQueue.main.async {
            self.connectionState = state
        }
    }
    
    func webRTCClient(_ client: WebRTCClient, didReceiveData data: Data) {
        // Обработка данных из DataChannel (если используется)
    }
    
    /// Вызывается, когда WebRTC находит новый локальный ICE Candidate (наш IP адрес/порт).
    /// Мы должны отправить его собеседнику через сервер сигнализации.
    func webRTCClient(_ client: WebRTCClient, didDiscoverLocalCandidate candidate: RTCIceCandidate) {
        self.signalingClient.send(candidate: candidate)
    }
}
