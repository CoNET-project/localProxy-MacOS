//
//  ContentView.swift
//  testLocalProxy
//
//  Created by peter on 2025-08-19.
//

import SwiftUI


struct ContentView: View {
    // 用 lazy 确保只在第一次用到时创建
      private lazy var server: Server = {
          do {
              // 预览里不要启动真实 Server
              #if DEBUG
              if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
                  // 给预览一个“假”的 Server；或直接 fatalError/return 占位
                  return try! Server() // 不会 start
              }
              #endif

              let s = try Server(port: 8888)
              try s.start()
              return s
          } catch {
              // 你也可以换成 assert / 自定义错误展示
              fatalError("Failed to start SOCKS server: \(error)")
          }
      }()

      init() {
          _ = server   // 触发 lazy 初始化
      }

    var body: some View {
        VStack {
            Image(systemName: "globe")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Hello, world!")
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
