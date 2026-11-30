import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var controller: FrpcController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showSecrets = false
    @State private var showOptions = false
    @State private var showLog = false
    @State private var showReplaceConfirmation = false
    @State private var connectAfterReplace = false
    @State private var copiedAddress = false
    @State private var showCertificateImporter = false
    @State private var certificateImportSlot = 0
    @State private var showAdvancedConfirmation = false
    @State private var showRecoveryPreparation = false
    @State private var showRecoveryRestore = false
    @State private var showRename = false
    @State private var renameDraft = ""
    @State private var showTOMLImporter = false
    @State private var tomlImportSlot = 0
    @State private var pendingTOML: String?
    @State private var showImportConfirmation = false
    @State private var importError = ""
    @State private var showImportError = false
    @State private var copiedDiagnostics = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    profileSelector
                    connectionCard
                    configurationCard
                    diagnosticsCard
                    Text("在聊天客户端的 Ollama 服务器设置中填入上方本机地址。电脑上的 Ollama 和发布端 frpc 也需保持运行。")
                        .font(.footnote).foregroundColor(.secondary).padding(.horizontal, 4)
                }
                .padding().frame(maxWidth: 700).frame(maxWidth: .infinity)
            }
            .dismissKeyboardWhenScrolling()
            .background(AppTheme.background)
            .navigationBarHidden(true)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") { dismissKeyboard() }.accessibilityLabel("完成输入").accessibilityIdentifier("frpc.keyboard.done")
                }
            }
            .onChange(of: controller.selectedSlot) { _ in
                showSecrets = false
                copiedAddress = false
                showReplaceConfirmation = false
                showAdvancedConfirmation = false
                showRecoveryPreparation = false
                showRecoveryRestore = false
                clearPendingImport()
                showRename = false
            }
            .onChange(of: controller.canEdit) { canEdit in
                if !canEdit { clearPendingImport() }
            }
            .onDisappear {
                showSecrets = false
                showRename = false
                clearPendingImport()
            }
            .onChange(of: scenePhase) { phase in
                if phase != .active { showSecrets = false }
            }
            .alert("使用基础表单替换自定义配置？", isPresented: $showReplaceConfirmation) {
                Button("保留自定义配置", role: .cancel) {}
                Button("替换为基础配置", role: .destructive) {
                    if controller.applyForm(), connectAfterReplace { controller.start() }
                }
            } message: {
                Text("基础表单会重新生成配置，未包含的高级选项将被移除。如需保留，请使用高级 TOML 连接。")
            }
            .alert("切换到高级 TOML？", isPresented: $showAdvancedConfirmation) {
                Button("取消", role: .cancel) {}
                Button("保存当前表单并切换") {
                    if controller.applyForm() { controller.formMode = false }
                }
                Button("使用现有 TOML，舍弃表单修改", role: .destructive) {
                    controller.formMode = false
                }
            } message: {
                Text("高级模式使用 TOML 内容连接。请选择保存当前表单，或使用已有的 TOML。")
            }
            .alert("保护原数据后重新配置？", isPresented: $showRecoveryPreparation) {
                Button("取消", role: .cancel) {}
                Button("保护原数据并重新配置", role: .destructive) {
                    if controller.preserveAndResetConfig() {
                        showSecrets = false
                        showOptions = false
                    }
                }
            } message: {
                Text("先把原配置保存在本机钥匙串的恢复副本中，写入并读回确认后，才创建三组空白配置。备份失败不会替换原数据；已有的不同恢复副本也不会被覆盖。此操作不会把配置发送到其他设备。")
            }
            .alert("恢复钥匙串中的原配置？", isPresented: $showRecoveryRestore) {
                Button("取消", role: .cancel) {}
                Button("恢复原配置") {
                    if controller.restoreRecoveryConfig() { showSecrets = false }
                }
            } message: {
                Text("恢复副本会重新成为当前配置，副本仍会保留。仅在三组配置均为空白时可恢复，避免覆盖新的设置。原数据若已损坏或来自较新版本，恢复后可能仍需对应版本或原配置来源。")
            }
            .sheet(isPresented: $showRename) { renameSheet }
            .alert("替换当前配置？", isPresented: $showImportConfirmation) {
                Button("取消", role: .cancel) { clearPendingImport() }
                Button("导入并替换", role: .destructive) {
                    guard controller.canEdit, controller.selectedSlot == tomlImportSlot,
                          let text = pendingTOML else {
                        clearPendingImport()
                        return
                    }
                    _ = controller.importTOML(text)
                    showSecrets = false
                    clearPendingImport()
                }
            } message: {
                Text("导入文件会替换当前槽位的 TOML 和表单草稿。验证并保存成功后才应用；其他两组配置不变。文件只在本机读取，请确认来源。")
            }
            .alert("无法导入 TOML", isPresented: $showImportError) {
                Button("好", role: .cancel) {}
            } message: { Text(importError) }
            .fileImporter(isPresented: $showCertificateImporter, allowedContentTypes: [.data, .text], allowsMultipleSelection: false) { result in
                if controller.selectedSlot == certificateImportSlot,
                   case .success(let urls) = result, let url = urls.first {
                    _ = controller.importCertificate(from: url)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private var profileSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Label("VPS 配置", systemImage: "server.rack").font(.headline)
                    Text(controller.slotTitle(controller.selectedSlot))
                        .font(.subheadline).lineLimit(2)
                }
                Spacer(minLength: 12)
                Button {
                    renameDraft = controller.profileName
                    showRename = true
                } label: {
                    Image(systemName: "pencil").frame(width: 44, height: 44)
                }.buttonStyle(.bordered).disabled(!controller.canEdit)
                    .accessibilityLabel("重命名当前配置").accessibilityIdentifier("frpc.rename")
            }
            Picker("选择 VPS 配置", selection: Binding(get: { controller.selectedSlot }, set: { slot in
                _ = controller.selectSlot(slot)
            })) {
                ForEach(0..<3) { slot in Text("配置 \(slot + 1)").tag(slot) }
            }.pickerStyle(.segmented).accessibilityIdentifier("frpc.slots").disabled(!controller.canEdit)
            Text(controller.canEdit ? "切换时保存当前草稿。三组地址、密钥和高级设置独立保存在本机钥匙串。" : controller.configEditMessage)
                .font(.footnote).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }.cardStyle()
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            BrandMark()
            VStack(alignment: .leading, spacing: 4) {
                Text("连接你的私有服务").font(.title2.bold())
                Text("FrpClient · STCP 连接工具")
                    .font(.footnote).foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 4)
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: phaseSymbol).font(.title2).foregroundColor(phaseColor).frame(width: 30)
                VStack(alignment: .leading, spacing: 5) {
                    Text(controller.phase.title).font(.headline)
                    if !controller.statusDetail.isEmpty {
                        Text(controller.statusDetail).font(.subheadline).foregroundColor(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if controller.isBusy {
                    ProgressView().accessibilityLabel("正在处理连接")
                }
            }
            if !controller.lastError.isEmpty {
                Label(controller.lastError, systemImage: "exclamationmark.circle")
                    .font(.subheadline).foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            connectionActions
            connectionMetadata
            VStack(alignment: .leading, spacing: 8) {
                Text("测试结果").font(.caption.weight(.semibold)).foregroundColor(.secondary)
                Text(controller.testResult).font(.subheadline)
                    .foregroundColor(controller.phase == .ready ? .green : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !controller.models.isEmpty {
                    DisclosureGroup("可用模型（\(controller.models.count)）") {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(controller.models.prefix(20).enumerated()), id: \.offset) { _, model in
                                Text(model).font(.footnote.monospaced()).textSelection(.enabled)
                            }
                            if controller.models.count > 20 {
                                Text("其余模型可在聊天客户端中查看。").font(.caption).foregroundColor(.secondary)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    }.font(.subheadline)
                }
            }
            Text("测试只验证模型列表接口，不代表模型已完成推理。")
                .font(.caption).foregroundColor(.secondary)
            Divider()
            endpointRow
        }.cardStyle()
    }

    @ViewBuilder private var connectionActions: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 10) {
                connectAction
                testAction
            }
        } else {
            HStack(spacing: 10) {
                connectAction
                testAction
            }
        }
    }

    @ViewBuilder private var connectAction: some View {
        if controller.canStop {
            Button(action: controller.stop) {
                connectionActionLabel("停止连接", systemImage: "stop.fill")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).tint(.red)
            .disabled(controller.phase == .stopping)
        } else {
            Button(action: { applyFormOrConnect(connect: true) }) {
                connectionActionLabel("保存并连接", systemImage: "bolt.horizontal.fill")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).foregroundColor(AppTheme.onAccent).disabled(!controller.canEdit)
            .accessibilityIdentifier("frpc.connect")
        }
    }

    @ViewBuilder private func connectionActionLabel(_ title: String, systemImage: String) -> some View {
        if dynamicTypeSize.isAccessibilitySize { Text(title) }
        else { Label(title, systemImage: systemImage) }
    }

    private var testAction: some View {
        Button(action: controller.testTunnel) {
            HStack(spacing: 6) {
                if controller.isTesting { ProgressView() }
                Text(controller.isTesting ? "正在测试" : "测试连接")
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!controller.isRunning || controller.isBusy || controller.isTesting)
        .accessibilityIdentifier("frpc.test")
    }

    @ViewBuilder private var connectionMetadata: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    Label("STCP · VPS 中转", systemImage: "point.3.connected.trianglepath.dotted")
                    successfulCheck
                }
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Label("STCP · VPS 中转", systemImage: "point.3.connected.trianglepath.dotted")
                    Spacer(minLength: 0)
                    successfulCheck
                }
            }
        }.font(.caption).foregroundColor(.secondary)
    }

    @ViewBuilder private var successfulCheck: some View {
        if let checked = controller.lastModelCheck {
            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 3) {
                Text("最近成功验证")
                Text(checked, style: .time)
            }
        }
    }

    @ViewBuilder private var endpointRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                endpointDetails
                copyEndpointAction
            }
        } else {
            HStack(spacing: 10) {
                endpointDetails
                Spacer(minLength: 0)
                copyEndpointAction
            }
        }
    }

    private var endpointDetails: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("本机隧道入口").font(.caption).foregroundColor(.secondary)
            Text(controller.endpoint.isEmpty ? "连接后显示" : controller.endpoint)
                .font(.footnote.monospaced()).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var copyEndpointAction: some View {
        Button {
            UIPasteboard.general.string = controller.endpoint
            copiedAddress = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedAddress = false }
        } label: {
            Label(copiedAddress ? "已复制" : "复制", systemImage: copiedAddress ? "checkmark" : "doc.on.doc")
                .font(.footnote).fixedSize(horizontal: false, vertical: true)
        }.frame(minWidth: 44, minHeight: 44).disabled(controller.endpoint.isEmpty)
    }

    private var configurationCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("配置 \(controller.selectedSlot + 1) 的连接设置", systemImage: "slider.horizontal.3").font(.headline)
            if controller.storageState != .available { storageRecoveryCard }
            Picker("配置方式", selection: Binding(get: { controller.formMode }, set: { form in
                if !form && controller.formMode { showAdvancedConfirmation = true }
                else { controller.formMode = form }
            })) {
                Text("基础表单").tag(true)
                Text("高级 TOML").tag(false)
            }.pickerStyle(.segmented).disabled(!controller.canEdit)
            if controller.formMode { basicForm } else { advancedEditor }
            if !controller.storageMessage.isEmpty {
                Text(controller.storageMessage).font(.footnote).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !controller.canEdit {
                Label(controller.configEditMessage, systemImage: "lock").font(.footnote).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if controller.recoveryAvailable {
                recoveryBackupCard
            }
        }.cardStyle()
    }

    private var storageRecoveryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(storageRecoveryTitle, systemImage: "exclamationmark.triangle")
                .font(.subheadline.weight(.semibold)).foregroundColor(.orange)
            Text(storageRecoveryExplanation)
                .font(.footnote).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if controller.canRetryConfigRead {
                Button("重试读取", action: controller.retryConfigRead)
                    .buttonStyle(.bordered).font(.footnote)
            }
            if controller.canPrepareRecovery {
                Button("保护原数据后重新配置") { showRecoveryPreparation = true }
                    .buttonStyle(.bordered).font(.footnote)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.orange.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var recoveryBackupCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("钥匙串中保留了原配置副本", systemImage: "archivebox")
                .font(.subheadline.weight(.semibold))
            Text("恢复副本只保存在本机。恢复不会覆盖已填写的新配置，也不会删除副本。")
                .font(.footnote).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if controller.canRestoreRecovery {
                Button("恢复原配置") { showRecoveryRestore = true }
                    .buttonStyle(.bordered).font(.footnote)
            } else {
                Text("三组配置均为空白、停止连接后，才能恢复原配置。")
                    .font(.caption).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.accentColor.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var storageRecoveryTitle: String {
        switch controller.storageState {
        case .available: return "配置可以使用"
        case .temporarilyUnavailable: return "配置暂时无法读取"
        case .corrupt: return "配置数据无法识别"
        case .unsupportedVersion: return "当前版本不支持此配置格式"
        }
    }

    private var storageRecoveryExplanation: String {
        switch controller.storageState {
        case .available: return ""
        case .temporarilyUnavailable:
            return controller.configEditMessage
        case .corrupt:
            return "原数据已保留，当前无法载入。可以先重试读取；若需重新填写，必须先成功保存恢复副本。"
        case .unsupportedVersion:
            return "当前版本无法读取这种配置格式。优先使用保存它的版本；也可保护原数据后重新填写，恢复副本会保留在本机钥匙串。"
        }
    }

    private var basicForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            if controller.isCustomConfig {
                Label("已载入自定义配置。保存基础表单前会确认是否替换高级选项。", systemImage: "info.circle")
                    .font(.footnote).foregroundColor(.orange)
            }
            entry("服务器地址", placeholder: "例如 frp.example.com", text: $controller.profile.serverAddr).keyboardType(.URL).accessibilityIdentifier("frpc.field.serverAddr")
            entry("服务器端口", placeholder: "7000", text: $controller.profile.serverPort).keyboardType(.numberPad)
            secretEntry("认证 Token", placeholder: "与中继服务器一致", text: $controller.profile.token)
            secretEntry("访问密钥", placeholder: "与电脑发布端一致", text: $controller.profile.secretKey)
            Toggle("显示密钥", isOn: $showSecrets).font(.subheadline)
            DisclosureGroup("高级连接选项", isExpanded: $showOptions) {
                VStack(alignment: .leading, spacing: 14) {
                    entry("目标代理名称", placeholder: "ollama", text: $controller.profile.serverName)
                    entry("本机访问器名称", placeholder: "ollama-visitor-ios", text: $controller.profile.visitorName)
                    entry("本机端口", placeholder: "11434", text: $controller.profile.bindPort).keyboardType(.numberPad)
                    entry("发布端用户（可留空）", placeholder: "与发布端配置一致", text: $controller.profile.serverUser)
                    Toggle("验证系统信任的服务器证书", isOn: $controller.profile.useSystemCA).font(.subheadline)
                    Text("开启前，中继服务器需配置受信任且域名匹配的证书。现有自签证书可能被拒绝，也可导入对应的 CA 证书。")
                        .font(.caption).foregroundColor(.secondary)
                    HStack {
                        Button("导入 CA 证书") {
                            certificateImportSlot = controller.selectedSlot
                            showCertificateImporter = true
                        }
                        if !controller.profile.trustedCaFile.isEmpty {
                            Spacer()
                            Button("移除 CA", role: .destructive) { controller.profile.trustedCaFile = "" }
                        }
                    }.font(.footnote).buttonStyle(.bordered)
                    if !controller.profile.trustedCaFile.isEmpty {
                        Label(URL(fileURLWithPath: controller.profile.trustedCaFile).lastPathComponent, systemImage: "checkmark.shield")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }.padding(.top, 12)
            }.font(.subheadline)
            Button("保存配置") { applyFormOrConnect(connect: false) }.buttonStyle(.bordered)
        }.disabled(!controller.canEdit)
    }

    private var advancedEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("粘贴完整 frpc 配置。连接时使用这里的内容，高级选项会保留。配置含密钥，请勿分享截图。")
                .font(.footnote).foregroundColor(.secondary)
            TextEditor(text: $controller.configText)
                .font(.system(.footnote, design: .monospaced))
                .autocapitalization(.none).disableAutocorrection(true)
                .frame(minHeight: 260).padding(8)
                .clearEditorBackground()
                .background(AppTheme.inset)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(.separator).opacity(0.4)))
                .accessibilityLabel("高级 TOML 配置")
            Button {
                dismissKeyboard()
                tomlImportSlot = controller.selectedSlot
                showTOMLImporter = true
            } label: {
                Label("从文件导入 TOML", systemImage: "square.and.arrow.down")
                    .frame(minHeight: 44)
            }.buttonStyle(.bordered)
                .fileImporter(isPresented: $showTOMLImporter, allowedContentTypes: [.data, .text], allowsMultipleSelection: false) { result in
                    prepareTOMLImport(result)
                }
            advancedSaveActions.font(.subheadline).buttonStyle(.bordered)
        }.disabled(!controller.canEdit)
    }

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            diagnosticsHeader
            Text("摘要只包含版本与运行状态。日志在本机查看，分享前请检查内容。")
                .font(.caption).foregroundColor(.secondary)
            DisclosureGroup(isExpanded: $showLog) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("日志仅用于排查当前连接。").font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Button("清空", action: controller.clearLog)
                            .font(.footnote).frame(minWidth: 44, minHeight: 44)
                    }
                    ScrollView {
                        Text(controller.logText.isEmpty ? "暂无日志" : controller.logText)
                            .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }.frame(height: 180).padding(10)
                        .background(AppTheme.inset)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }.padding(.top, 12)
            } label: {
                Text("查看本机日志").font(.subheadline)
            }
        }.cardStyle()
    }

    @ViewBuilder private var advancedSaveActions: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                saveAdvancedAction
                readAdvancedAction
            }
        } else {
            HStack {
                saveAdvancedAction
                Spacer()
                readAdvancedAction
            }
        }
    }

    private var saveAdvancedAction: some View {
        Button("保存配置") { controller.saveConfig() }.frame(minHeight: 44)
    }

    private var readAdvancedAction: some View {
        Button("从 TOML 读取表单") { controller.importAdvancedConfig() }.frame(minHeight: 44)
    }

    @ViewBuilder private var diagnosticsHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                Label("连接诊断", systemImage: "waveform.path.ecg").font(.headline)
                copyDiagnosticsAction
            }
        } else {
            HStack(alignment: .top) {
                Label("连接诊断", systemImage: "waveform.path.ecg").font(.headline)
                Spacer(minLength: 8)
                copyDiagnosticsAction
            }
        }
    }

    private var copyDiagnosticsAction: some View {
        Button {
            UIPasteboard.general.string = controller.diagnosticSummary()
            copiedDiagnostics = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedDiagnostics = false }
        } label: {
            Label(copiedDiagnostics ? "已复制" : "复制摘要", systemImage: copiedDiagnostics ? "checkmark" : "doc.on.doc")
                .font(.footnote).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
        }
    }

    private func entry(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(.secondary)
            TextField(placeholder, text: text).textFieldStyle(.roundedBorder)
                .autocapitalization(.none).disableAutocorrection(true).accessibilityLabel(title)
                .frame(minHeight: 44)
        }
    }

    private func secretEntry(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundColor(.secondary)
            Group {
                if showSecrets { TextField(placeholder, text: text) }
                else { SecureField(placeholder, text: text) }
            }.textFieldStyle(.roundedBorder)
                .autocapitalization(.none).disableAutocorrection(true).accessibilityLabel(title)
                .frame(minHeight: 44)
        }
    }

    private var renameSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Text("为配置 \(controller.selectedSlot + 1) 起一个便于辨认的名称。名称只保存在本机钥匙串。")
                    .font(.footnote).foregroundColor(.secondary)
                TextField("例如 家里电脑", text: $renameDraft)
                    .textFieldStyle(.roundedBorder).frame(minHeight: 44)
                    .autocapitalization(.none).disableAutocorrection(true)
                    .accessibilityLabel("配置名称").accessibilityIdentifier("frpc.rename.name")
                Text("最多 32 个字符。留空使用默认名称。")
                    .font(.caption).foregroundColor(.secondary)
                if !controller.lastError.isEmpty {
                    Text(controller.lastError).font(.footnote).foregroundColor(.red)
                }
                if !controller.storageMessage.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Label("存储状态", systemImage: "externaldrive")
                            .font(.caption.weight(.semibold))
                        Text(controller.storageMessage).font(.footnote)
                    }.foregroundColor(.secondary)
                        .accessibilityIdentifier("frpc.rename.storageStatus")
                }
                Spacer()
            }.padding().background(AppTheme.background)
                .navigationTitle("重命名配置").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showRename = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            if controller.renameProfile(renameDraft) { showRename = false }
                        }.disabled(!controller.canEdit).accessibilityIdentifier("frpc.rename.save")
                    }
                }
        }.navigationViewStyle(.stack)
    }

    private func prepareTOMLImport(_ result: Result<[URL], Error>) {
        guard controller.selectedSlot == tomlImportSlot, controller.canEdit else { return }
        guard case .success(let urls) = result, let url = urls.first else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var data = Data()
            while data.count < 131_073 {
                guard let chunk = try handle.read(upToCount: min(16_384, 131_073 - data.count)), !chunk.isEmpty else { break }
                data.append(chunk)
            }
            guard data.count <= 131_072 else {
                importError = "文件超过 128 KiB，请缩小配置后再导入。"
                showImportError = true
                return
            }
            guard let text = String(data: data, encoding: .utf8), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                importError = "请选择非空的 UTF-8 TOML 文本文件。"
                showImportError = true
                return
            }
            pendingTOML = text
            showImportConfirmation = true
        } catch {
            importError = "文件无法读取，请重新选择本机可访问的 TOML 文本文件。"
            showImportError = true
        }
    }

    private func clearPendingImport() {
        pendingTOML = nil
        showImportConfirmation = false
        showTOMLImporter = false
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func applyFormOrConnect(connect: Bool) {
        if controller.formMode {
            if controller.isCustomConfig {
                connectAfterReplace = connect
                showReplaceConfirmation = true
            } else if controller.applyForm(), connect {
                controller.start()
            }
        } else if connect {
            controller.start()
        } else {
            controller.saveConfig()
        }
    }

    private var phaseColor: Color {
        switch controller.phase {
        case .ready: return .green
        case .running: return .blue
        case .connecting, .reconnecting, .stopping, .apiUnavailable: return .orange
        case .failed: return .red
        case .stopped: return .secondary
        }
    }

    private var phaseSymbol: String {
        switch controller.phase {
        case .ready: return "checkmark.circle.fill"
        case .connecting: return "antenna.radiowaves.left.and.right"
        case .running: return "network"
        case .apiUnavailable: return "exclamationmark.bubble"
        case .reconnecting: return "arrow.triangle.2.circlepath"
        case .stopping: return "pause.circle.fill"
        case .failed: return "exclamationmark.circle.fill"
        case .stopped: return "power.circle"
        }
    }
}
