import AppKit
import SwiftUI
import VeilCore

struct ScenePreview: NSViewRepresentable {
    let theme: VeilTheme
    let brightness: Double
    func makeNSView(context: Context) -> PreviewView { PreviewView(theme: theme, brightness: brightness) }
    func updateNSView(_ view: PreviewView, context: Context) {
        view.theme = theme; view.brightness = brightness; view.needsDisplay = true
    }
}
final class PreviewView: NSView {
    var theme: VeilTheme
    var brightness: Double
    init(theme: VeilTheme, brightness: Double) {
        self.theme = theme; self.brightness = brightness
        super.init(frame: .zero); wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("Unsupported initializer") }
    override func draw(_ dirtyRect: NSRect) {
        PixelSceneRenderer.draw(theme: theme, in: bounds, time: 8.3, seed: 11, brightness: brightness)
    }
}

struct SettingsView: View {
    @ObservedObject var controller: AppController
    @State private var selectedTab = "scenes"
    @State private var layoutPreview = true
    private var accent: Color { Color(red: 0.34, green: 0.87, blue: 0.79) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 15) {
                    if let icon = controller.iconImage(controller.iconStyle) {
                        Image(nsImage: icon).resizable().interpolation(.none).frame(width: 64, height: 64)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NahtVeil").font(.system(size: 29, weight: .bold, design: .rounded))
                        Text(controller.t("A little world across your screens.", "Một thế giới nhỏ trải qua các màn hình."))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(controller.shortcut.displayString).font(.system(size: 18, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 15).padding(.vertical, 10)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                    Button(controller.t("Show Veil", "Bật lớp phủ")) { controller.showOverlay() }
                        .buttonStyle(.borderedProminent).tint(accent).controlSize(.large)
                }
                Picker("", selection: $selectedTab) {
                    Text(controller.t("Scenes", "Các kiểu")).tag("scenes")
                    Text(controller.t("Preview", "Xem trước")).tag("preview")
                    Text(controller.t("Settings", "Cài đặt")).tag("settings")
                }.pickerStyle(.segmented).labelsHidden().frame(width: 360)
                if selectedTab == "scenes" {
                  LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 15) {
                    ForEach(VeilTheme.allCases, id: \.rawValue) { theme in
                        sceneCard(theme)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "display.2").font(.system(size: 28)).foregroundStyle(accent)
                        Text(controller.t("One shared canvas", "Một không gian liền mạch")).font(.headline)
                        Text(controller.t("Scenes follow your display arrangement. Fish and meteors travel between screens.", "Cảnh chạy theo bố cục màn hình. Cá và sao băng di chuyển xuyên các màn hình."))
                            .font(.callout).foregroundStyle(.secondary)
                        Text(controller.t("\(controller.displayCount) displays connected", "Đang kết nối \(controller.displayCount) màn hình"))
                            .font(.caption).foregroundStyle(accent)
                        Spacer(minLength: 0)
                    }
                    .padding(18).frame(maxWidth: .infinity, minHeight: 208, alignment: .leading)
                    .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 16))
                }
                }
                if selectedTab == "preview" {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Picker(controller.t("Scene", "Kiểu"), selection: $controller.theme) {
                                ForEach(VeilTheme.allCases, id: \.rawValue) { Text(controller.language.themeName($0)).tag($0) }
                            }.frame(width: 300)
                            Spacer()
                            Toggle(controller.t("Display layout", "Bố cục màn hình"), isOn: $layoutPreview)
                        }
                        LiveScenePreview(theme: controller.theme, brightness: controller.brightness, layout: layoutPreview)
                            .frame(height: 420).clipShape(RoundedRectangle(cornerRadius: 15))
                        Text(controller.t("Preview only — your desktop stays interactive.", "Chỉ xem trước — màn hình làm việc vẫn thao tác bình thường."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if selectedTab == "settings" {
                HStack(spacing: 18) {
                    ForEach(IconStyle.allCases, id: \.rawValue) { style in
                        Button {
                            controller.iconStyle = style
                        } label: {
                            VStack(spacing: 8) {
                                if let icon = controller.iconImage(style) {
                                    Image(nsImage: icon).resizable().interpolation(.none).frame(width: 60, height: 60)
                                }
                                Text(style.title).font(.caption)
                            }.padding(12).frame(maxWidth: .infinity)
                                .background(controller.iconStyle == style ? accent.opacity(0.15) : Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(controller.iconStyle == style ? accent : .clear))
                        }.buttonStyle(.plain)
                    }
                }
                VStack(spacing: 0) {
                    settingRow(controller.t("Keyboard shortcut", "Phím tắt"), icon: "keyboard") {
                        ShortcutRecorder(controller: controller).frame(width: 170, height: 28)
                        Button(controller.t("Reset", "Đặt lại")) { controller.changeShortcut(to: .legacyDefault) }
                    }
                    HStack {
                        Text(controller.recordingShortcut
                            ? controller.t("Press your new shortcut. Esc cancels.", "Nhấn tổ hợp mới. Esc để hủy.")
                            : controller.t("Click to record. Shortcuts inside other apps may overlap.", "Click để ghi phím. Có thể trùng phím tắt riêng của ứng dụng khác."))
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                    }.padding(.horizontal, 18).padding(.bottom, 12)
                    if let error = controller.shortcutError {
                        HStack { Text(error).font(.caption).foregroundStyle(.orange); Spacer() }
                            .padding(.horizontal, 18).padding(.bottom, 12)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Auto-start after inactivity", "Tự bật khi không thao tác"), icon: "timer") {
                        Picker("", selection: $controller.idleMinutes) {
                            Text(controller.t("Never", "Không tự bật")).tag(0)
                            ForEach([1, 3, 5, 10, 15, 30, 60], id: \.self) { value in
                                Text(controller.t("\(value) min", "\(value) phút")).tag(value)
                            }
                        }.labelsHidden().frame(width: 170)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Scene brightness", "Độ sáng của cảnh"), icon: "sun.max") {
                        Slider(value: $controller.brightness, in: 0.15...1).frame(width: 185)
                        Text("\(Int(controller.brightness * 100))%")
                            .font(.system(.callout, design: .monospaced)).frame(width: 40, alignment: .trailing)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Authenticate to dismiss", "Xác thực để tắt lớp phủ"), icon: "touchid") {
                        Toggle("", isOn: $controller.requireAuthentication).labelsHidden().toggleStyle(.switch)
                    }
                    HStack {
                        Text(controller.t("Uses Touch ID or your Mac password. NahtVeil never stores your password.", "Dùng Touch ID hoặc mật khẩu Mac. NahtVeil không lưu mật khẩu của bạn."))
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                    }.padding(.horizontal, 18).padding(.bottom, 12)
                    if controller.requireAuthentication {
                        Divider().opacity(0.4)
                        settingRow(controller.t("Touch ID activation", "Cách bật Touch ID"), icon: "hand.point.up") {
                            Picker("", selection: $controller.touchIDMode) {
                                Text(controller.t("Click / any key first", "Click / phím bất kỳ trước")).tag(TouchIDActivation.interaction)
                                Text(controller.t("Always ready", "Luôn sẵn sàng")).tag(TouchIDActivation.continuous)
                                Text(controller.t("Shortcut only", "Chỉ dùng phím tắt")).tag(TouchIDActivation.shortcutOnly)
                            }.labelsHidden().frame(width: 230)
                        }
                        HStack {
                            Text(controller.touchIDMode == .continuous
                                ? controller.t("Starts a Touch ID session as soon as the veil appears.", "Bắt đầu chờ Touch ID ngay khi lớp phủ hiện lên.")
                                : controller.t("Use \(controller.shortcut.displayString) or Esc for the Mac-password option.", "Dùng \(controller.shortcut.displayString) hoặc Esc để chọn mật khẩu Mac."))
                                .font(.caption).foregroundStyle(.secondary)
                            Spacer()
                        }.padding(.horizontal, 18).padding(.bottom, 12)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Hide from Dock", "Ẩn khỏi Dock"), icon: "dock.rectangle") {
                        Toggle("", isOn: $controller.hideDock).labelsHidden().toggleStyle(.switch)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Launch at login", "Mở cùng đăng nhập"), icon: "power") {
                        Toggle("", isOn: Binding(get: { controller.loginEnabled }, set: controller.setLoginEnabled))
                            .labelsHidden().toggleStyle(.switch)
                    }
                    if controller.loginNeedsApproval {
                        HStack {
                            Text(controller.t("Allow NahtVeil in Login Items to finish setup.", "Cho phép NahtVeil trong Mục đăng nhập để hoàn tất."))
                            Spacer()
                            Button(controller.t("Open Settings", "Mở cài đặt"), action: controller.openLoginSettings)
                        }.font(.caption).padding(.horizontal, 18).padding(.bottom, 12)
                    }
                    Divider().opacity(0.4)
                    settingRow(controller.t("Language", "Ngôn ngữ"), icon: "globe") {
                        Picker("", selection: $controller.language) {
                            ForEach(AppLanguage.allCases, id: \.rawValue) { Text($0.label).tag($0) }
                        }.labelsHidden().frame(width: 170)
                    }
                }
                .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
                }
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "cursorarrow.click.2").foregroundStyle(accent)
                    Text(controller.t("Clicks and typing are held by the veil. Press \(controller.shortcut.displayString) or Esc to leave. This is not a security lock.", "Lớp phủ giữ click và phím gõ. Nhấn \(controller.shortcut.displayString) hoặc Esc để thoát. Đây không phải khóa bảo mật."))
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                        .font(.caption).foregroundStyle(.tertiary)
                }
                if let error = controller.errorMessage {
                    Text(error).font(.callout).foregroundStyle(.orange).textSelection(.enabled)
                }
            }.padding(26)
        }
        .background(Color(red: 0.055, green: 0.065, blue: 0.105))
        .preferredColorScheme(.dark)
    }
    private func sceneCard(_ theme: VeilTheme) -> some View {
        let selected = controller.theme == theme
        return VStack(alignment: .leading, spacing: 0) {
            ScenePreview(theme: theme, brightness: controller.brightness)
                .frame(height: 128).clipped()
                .accessibilityLabel(controller.language.themeName(theme))
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(controller.language.themeName(theme)).font(.headline)
                    Spacer()
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(accent) }
                }
                Text(controller.language.themeDescription(theme)).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2).frame(height: 30, alignment: .topLeading)
                HStack {
                    Button(selected ? controller.t("Selected", "Đã chọn") : controller.t("Choose", "Chọn")) {
                        controller.theme = theme
                    }.disabled(selected)
                    Spacer()
                    Button(controller.t("Preview", "Xem thử")) {
                        controller.theme = theme; selectedTab = "preview"
                    }
                }.buttonStyle(.borderless).font(.caption.weight(.semibold))
            }.padding(13)
        }
        .background(Color.white.opacity(selected ? 0.09 : 0.045))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(selected ? accent : Color.white.opacity(0.08), lineWidth: selected ? 2 : 1))
    }
    private func settingRow<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(accent).frame(width: 22)
            Text(title).font(.callout)
            Spacer()
            content()
        }.padding(.horizontal, 18).padding(.vertical, 13)
    }
}
