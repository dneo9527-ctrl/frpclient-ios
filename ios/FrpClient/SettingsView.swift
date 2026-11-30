import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var controller: FrpcController
    @EnvironmentObject private var keepAlive: KeepAlive
    @AppStorage("frpcAppearance") private var appearance = "system"

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        BrandMark()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("FrpClient").font(.title2.bold())
                            Text("你的私有服务连接工具").font(.footnote).foregroundColor(.secondary)
                        }
                    }.padding(.horizontal, 4)
                    appearanceCard
                    backgroundCard
                    privacyCard
                    aboutCard
                }.padding().frame(maxWidth: 700).frame(maxWidth: .infinity)
            }
            .background(AppTheme.background)
            .navigationTitle("设置").navigationBarTitleDisplayMode(.inline)
        }.navigationViewStyle(.stack)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("外观", systemImage: "circle.lefthalf.filled").font(.headline)
            Picker("外观", selection: $appearance) {
                Text("跟随系统").tag("system")
                Text("浅色").tag("light")
                Text("深色").tag("dark")
            }.pickerStyle(.segmented).accessibilityIdentifier("frpc.appearance")
            Text("深色使用纯黑背景，外观选择会保存在本机。")
                .font(.footnote).foregroundColor(.secondary)
        }.cardStyle()
    }

    private var backgroundCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $controller.backgroundEnabled) {
                Label("后台连接辅助", systemImage: "location.circle").font(.headline)
            }.frame(minHeight: 44)
            Text("会记住此开关的选择。使用粗略定位争取后台运行时间；位置不保存、不上传。锁屏、低电量或系统回收仍可能中断连接，不能保证一直在线。")
                .font(.footnote).foregroundColor(.secondary)
            if controller.backgroundEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    Text(keepAlive.authorizationText)
                    Text(keepAlive.activityText).foregroundColor(.secondary)
                }.font(.footnote)
                VStack(alignment: .leading, spacing: 8) {
                    Button("允许定位", action: keepAlive.requestPermission)
                        .frame(minHeight: 44)
                    if keepAlive.canRequestAlways {
                        Button("升级为始终允许", action: keepAlive.requestAlways)
                            .frame(minHeight: 44)
                    }
                    if let settings = URL(string: UIApplication.openSettingsURLString) {
                        Link("打开系统设置", destination: settings).frame(minHeight: 44)
                    }
                }.font(.subheadline).buttonStyle(.bordered)
                Text("切到其他客户端后，请保留 FrpClient 后台运行；从多任务界面划掉会终止隧道。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }.cardStyle()
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("本机与隐私", systemImage: "lock.shield").font(.headline).foregroundColor(.primary)
            Text("三组服务器、密钥、TOML 和配置名称保存在本机钥匙串。安装包不预置服务器或访问密钥；需要你自行填写或导入。")
            Text("连接会访问你配置的中继与远程服务。App 不内置账号、广告或分析 SDK，不自动上传配置和诊断日志。")
            Text("“复制诊断摘要”只复制状态与版本，不包含地址、密钥、配置名称、模型名称或原始日志。高级 TOML 和完整日志仍可能包含私人信息，请谨慎截图或分享。")
        }.font(.footnote).foregroundColor(.secondary).cardStyle()
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("关于", systemImage: "info.circle").font(.headline)
            LabeledContentRow(title: "App 版本", value: appVersion).accessibilityIdentifier("frpc.version.app")
            LabeledContentRow(title: "frp 内核", value: controller.frpVersion).accessibilityIdentifier("frpc.version.core")
            Text("App 版本与 frp 内核版本分别更新。")
                .font(.caption).foregroundColor(.secondary)
            if let releaseURL = URL(string: "https://github.com/dneo9527-ctrl/frpclient-ios/releases") {
                Link(destination: releaseURL) {
                    Label("查看 GitHub 发布版本", systemImage: "arrow.up.right.square")
                        .frame(minHeight: 44)
                }.font(.subheadline)
            }
            Text("仅在点击发布链接时打开网页，不会自动下载或安装更新。")
                .font(.caption).foregroundColor(.secondary)
        }.cardStyle()
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "\(version) (\(build))"
    }
}

private struct LabeledContentRow: View {
    let title: String
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundColor(.secondary)
            Spacer(minLength: 12)
            Text(value).textSelection(.enabled)
        }.font(.subheadline)
    }
}
