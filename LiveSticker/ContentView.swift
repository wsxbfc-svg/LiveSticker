import SwiftUI
import PhotosUI
import Photos
import UniformTypeIdentifiers
import UIKit

struct ContentView: View {
    @State private var selection: PhotosPickerItem?
    @State private var processor = LivePhotoProcessor()
    @State private var caption = "哈哈哈哈！"
    @State private var style: CutoutStyle = .outlined
    @State private var textAtTop = true
    @State private var isWorking = false
    @State private var status = "选择一张实况照片，开始制作你的动态表情。"
    @State private var gifURL: URL?
    @State private var showShare = false
    @State private var showSaved = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero
                    PhotosPicker(selection: $selection, matching: .livePhotos, photoLibrary: .shared()) {
                        HStack(spacing: 12) {
                            Image(systemName: "livephoto").font(.title2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("选择 Live Photo").font(.headline)
                                Text("直接从 iPhone 相册导入实况照片").font(.caption).foregroundStyle(.white.opacity(0.65))
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.12)))
                    }
                    .disabled(isWorking)

                    VStack(alignment: .leading, spacing: 12) {
                        Label("抠图风格", systemImage: "person.crop.rectangle")
                            .font(.headline)
                        HStack(spacing: 10) {
                            styleButton(.natural, title: "真人原貌", detail: "透明背景")
                            styleButton(.outlined, title: "贴纸描边", detail: "白色轮廓")
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Label("表情文字", systemImage: "textformat")
                            .font(.headline)
                        TextField("输入表情文字，例如：无语了", text: $caption)
                            .textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.never)
                        Picker("文字位置", selection: $textAtTop) {
                            Text("顶部").tag(true)
                            Text("底部").tag(false)
                        }
                        .pickerStyle(.segmented)
                    }

                    Button {
                        Task { await makeSticker() }
                    } label: {
                        HStack {
                            if isWorking { ProgressView().tint(.white) }
                            Text(isWorking ? "正在制作…" : "✦ 生成动态表情")
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(LinearGradient(colors: [Color(red: 0.55, green: 0.46, blue: 1), Color(red: 0.28, green: 0.48, blue: 1)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 15))
                    }
                    .disabled(selection == nil || isWorking)

                    if isWorking || !status.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView(value: processor.progress)
                                .tint(.purple)
                            Text(status).font(.caption).foregroundStyle(.white.opacity(0.7))
                        }
                    }

                    if let gifURL {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("你的动态表情").font(.headline)
                            GIFPreview(url: gifURL)
                                .frame(maxWidth: .infinity)
                                .frame(height: 220)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                            HStack {
                                Button { showShare = true } label: {
                                    Label("分享 GIF", systemImage: "square.and.arrow.up")
                                        .frame(maxWidth: .infinity).padding(13)
                                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                }
                                Button { Task { await saveGIF() } } label: {
                                    Label("保存到照片", systemImage: "square.and.arrow.down")
                                        .frame(maxWidth: .infinity).padding(13)
                                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                    Text("照片处理在本机完成。首次使用需要下载 Apple 系统内置的视觉模型资源（无需上传照片）。")
                        .font(.footnote).foregroundStyle(.white.opacity(0.45))
                }
                .padding(18)
            }
            .background(Color(red: 0.045, green: 0.06, blue: 0.11).ignoresSafeArea())
            .navigationTitle("LiveSticker")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selection) { _, newValue in
                guard newValue != nil else { return }
                gifURL = nil
                status = "已选择实况照片。选择风格和文字，然后生成。"
            }
            .sheet(isPresented: $showShare) {
                if let gifURL { ShareSheet(items: [gifURL]) }
            }
            .alert("完成", isPresented: $showSaved) {
                Button("好的", role: .cancel) {}
            } message: { Text("GIF 已保存到照片图库。") }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("YOUR MOMENT, YOUR STICKER")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(2).foregroundStyle(Color.purple.opacity(0.9))
            Text("把瞬间变成\n专属动态表情")
                .font(.system(size: 35, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("导入实况照片 · AI 自动抠图 · 一键导出 GIF")
                .font(.subheadline).foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
    }

    private func styleButton(_ value: CutoutStyle, title: String, detail: String) -> some View {
        Button { style = value } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(title).font(.subheadline.bold())
                    Spacer()
                    if style == value { Image(systemName: "checkmark.circle.fill").foregroundStyle(.purple) }
                }
                Text(detail).font(.caption).foregroundStyle(.white.opacity(0.55))
            }
            .padding(13).frame(maxWidth: .infinity, alignment: .leading)
            .background(style == value ? Color.purple.opacity(0.18) : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(style == value ? Color.purple : Color.white.opacity(0.12)))
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func makeSticker() async {
        guard let selection, let identifier = selection.itemIdentifier else {
            status = "无法读取该照片的资源标识。请重新从实况照片筛选器中选择。"
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            let url = try await processor.createGIF(assetIdentifier: identifier, caption: caption, style: style, textAtTop: textAtTop)
            gifURL = url
            status = "制作完成！可以分享或保存 GIF。"
        } catch {
            status = "制作失败：\(error.localizedDescription)"
        }
    }

    @MainActor
    private func saveGIF() async {
        guard let gifURL else { return }
        do {
            try await PhotoLibrarySaver.saveGIF(at: gifURL)
            showSaved = true
        } catch { status = "保存失败：\(error.localizedDescription)" }
    }
}

enum CutoutStyle { case natural, outlined }

struct GIFPreview: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> UIImageView {
        let v = UIImageView()
        v.contentMode = .scaleAspectFit
        v.clipsToBounds = true
        return v
    }
    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.image = UIImage.animatedImage(with: GIFFrames.frames(url: url), duration: 1.8)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
