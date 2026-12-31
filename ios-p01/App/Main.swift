import SwiftUI
import ReplayKit
import UIKit

struct Picker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let v = RPSystemBroadcastPickerView(frame: CGRect(x:0,y:0,width:60,height:60))
        v.preferredExtension = Bundle.main.bundleIdentifier.map { $0 + ".Broadcast" }
        v.showsMicrophoneButton = false
        return v
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
@main struct TinyCaptureApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
struct ContentView: View {
    @State private var files: [URL] = []
    @State private var status = ""
    var body: some View {
        NavigationView {
            List {
                Section("内部音频采集") {
                    Text("点击系统广播按钮，选择 TinyCapture，开始广播。停止后返回这里刷新。仅保存 App 音频，不保存屏幕或麦克风。")
                    Picker().frame(width:60,height:60)
                    Button("刷新录音", action: refresh)
                    Text(status).font(.footnote)
                }
                Section("本地录音") {
                    ForEach(files,id: \.self) { url in ShareLink(item:url) { Label(url.lastPathComponent,systemImage:"waveform") } }
                }
            }.navigationTitle("TinyCapture P01").onAppear(perform:refresh)
        }
    }
    func refresh() {
        guard let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.tinyasr.capture") else {
            status = "App Group 不可用：请检查签名权限"; return
        }
        files = ((try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil)) ?? []).filter{$0.pathExtension == "m4a"}.sorted{$0.lastPathComponent > $1.lastPathComponent}
        status = "共享目录可用，录音 \(files.count) 个"
    }
}
