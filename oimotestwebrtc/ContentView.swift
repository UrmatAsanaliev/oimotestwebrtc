//
//  ContentView.swift
//  oimotestwebrtc
//
//  Created by Urmat Asanaliev on 27/11/25.
//

import SwiftUI
import WebRTC

struct ContentView: View {
    @StateObject private var callManager = CallManager()
    
    var body: some View {
        VStack(spacing: 20) {
            Text("WebRTC Audio Call")
                .font(.largeTitle)
            
            Text("Status: \(callManager.connectionState.description)")
                .padding()
            
            HStack {
                Button(action: {
                    callManager.connect()
                }) {
                    Text("Connect Signaling")
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
            
            HStack {
                Button(action: {
                    callManager.startCall()
                }) {
                    Text("Start Call")
                        .padding()
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                
                Button(action: {
                    callManager.answerCall()
                }) {
                    Text("Answer Call")
                        .padding()
                        .background(Color.orange)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
            }
            
            if callManager.hasLocalSdp {
                Text("Local SDP Generated")
                    .foregroundColor(.green)
            }
            
            if callManager.hasRemoteSdp {
                Text("Remote SDP Received")
                    .foregroundColor(.green)
            }
        }
    }
}

extension RTCIceConnectionState {
    var description: String {
        switch self {
        case .new: return "New"
        case .checking: return "Checking"
        case .connected: return "Connected"
        case .completed: return "Completed"
        case .failed: return "Failed"
        case .disconnected: return "Disconnected"
        case .closed: return "Closed"
        case .count: return "Count"
        @unknown default: return "Unknown"
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
