//
//  ConnectionTracker.swift
//  testLocalProxy
//
//  Created by peter on 2025-08-22.
//

import Foundation
import Network

class ConnectionTracker {
    static let shared = ConnectionTracker()
    
    private var activeConnections: [UInt64: ConnectionInfo] = [:]
    private let queue = DispatchQueue(label: "connection.tracker", attributes: .concurrent)
    private var timer: DispatchSourceTimer?
    
    struct ConnectionInfo {
        let id: UInt64
        let type: String // "ServerConnection" or "LayerMinusBridge"
        let createdAt: Date
        let host: String?
        let port: Int?
        weak var serverConnection: AnyObject?  // 使用 AnyObject 避免循环引用
        weak var bridge: AnyObject?
    }
    
    private init() {
        startMonitoring()
    }
    
    func trackServerConnection(_ connection: AnyObject, id: UInt64, host: String? = nil, port: Int? = nil) {
        queue.async(flags: .barrier) {
            self.activeConnections[id] = ConnectionInfo(
                id: id,
                type: "ServerConnection",
                createdAt: Date(),
                host: host,
                port: port,
                serverConnection: connection,
                bridge: nil
            )
            print("📊 TRACKER: Added ServerConnection #\(id), total active: \(self.activeConnections.count)")
        }
    }
    
    func trackBridge(_ bridge: AnyObject, for connectionId: UInt64, host: String, port: Int) {
        queue.async(flags: .barrier) {
            if var info = self.activeConnections[connectionId] {
                let newInfo = ConnectionInfo(
                    id: info.id,
                    type: "Both",
                    createdAt: info.createdAt,
                    host: host,
                    port: port,
                    serverConnection: info.serverConnection,
                    bridge: bridge
                )
                self.activeConnections[connectionId] = newInfo
                print("📊 TRACKER: Added LayerMinusBridge to connection #\(connectionId)")
            }
        }
    }
    
    func untrackConnection(_ id: UInt64) {
        queue.async(flags: .barrier) {
            if let info = self.activeConnections.removeValue(forKey: id) {
                let lifetime = Date().timeIntervalSince(info.createdAt)
                print("📊 TRACKER: Removed connection #\(id) after \(String(format: "%.2f", lifetime)) seconds")
                print("📊 TRACKER: Remaining active connections: \(self.activeConnections.count)")
            }
        }
    }
    
    private func startMonitoring() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 10, repeating: 10)  // 每10秒报告一次
        timer.setEventHandler { [weak self] in
            self?.printStatus()
        }
        timer.resume()
        self.timer = timer
    }
    
    private func printStatus() {
        queue.async {
            print("\n" + String(repeating: "=", count: 60))
            print("📊 CONNECTION STATUS REPORT at \(Date())")
            print(String(repeating: "=", count: 60))
            
            if self.activeConnections.isEmpty {
                print("✅ No active connections - All cleaned up!")
            } else {
                print("⚠️ Active connections: \(self.activeConnections.count)")
                
                for (id, info) in self.activeConnections {
                    let lifetime = Date().timeIntervalSince(info.createdAt)
                    let serverAlive = info.serverConnection != nil
                    let bridgeAlive = info.bridge != nil
                    
                    print("  • Connection #\(id):")
                    print("    - Type: \(info.type)")
                    print("    - Target: \(info.host ?? "unknown"):\(info.port ?? 0)")
                    print("    - Lifetime: \(String(format: "%.2f", lifetime)) seconds")
                    print("    - ServerConnection: \(serverAlive ? "✅ ALIVE" : "❌ DEALLOCATED")")
                    print("    - LayerMinusBridge: \(bridgeAlive ? "✅ ALIVE" : "❌ DEALLOCATED")")
                    
                    // 检测潜在的内存泄漏
                    if lifetime > 60 {
                        print("    ⚠️ WARNING: Connection alive for > 60 seconds!")
                    }
                }
            }
            print(String(repeating: "=", count: 60) + "\n")
        }
    }
    
    func forceCleanupCheck() {
        queue.async {
            print("\n🔍 FORCE CLEANUP CHECK")
            var cleanedCount = 0
            for (id, info) in self.activeConnections {
                if info.serverConnection == nil && info.bridge == nil {
                    print("  • Connection #\(id) has no live references, removing from tracker")
                    self.activeConnections.removeValue(forKey: id)
                    cleanedCount += 1
                }
            }
            print("  • Cleaned up \(cleanedCount) stale entries")
            print("  • Active connections after cleanup: \(self.activeConnections.count)\n")
        }
    }
    
    // 停止监控（用于清理）
    func stopMonitoring() {
        timer?.cancel()
        timer = nil
    }
}
