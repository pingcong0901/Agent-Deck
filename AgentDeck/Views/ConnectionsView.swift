import SwiftUI
import VisionKit

/// Devices where bots work, and services they may use.
struct ConnectionsView: View {
    private enum Section: Hashable { case devices, tools }

    @Environment(AppStore.self) private var store
    @State private var section = Section.devices
    @State private var isPairing = false
    @State private var isAddingServer = false
    @State private var disconnecting: Device?
    @State private var opened: ToolLink?

    var body: some View {
        NavigationStack {
            List {
                switch section {
                case .devices: devices
                case .tools: tools
                }
            }
            .listStyle(.plain)
            .overlay { if section == .devices, store.devices.isEmpty { emptyState } }
            .background(Color.canvas)
            .safeAreaInset(edge: .top) { sectionPicker }
            .navigationTitle("Connections")
            .toolbar { addButton }
            .sheet(isPresented: $isPairing) { PairDeviceView() }
            .sheet(isPresented: $isAddingServer) { ServerEditorView() }
            .sheet(item: $opened) { ToolView(toolID: $0.id) }
            .alert("Disconnect this device?", isPresented: .init(get: { disconnecting != nil }, set: { if !$0 { disconnecting = nil } }), presenting: disconnecting) { device in
                Button("Disconnect", role: .destructive) { store.disconnect(device.id) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Its bots stop working until you move their project to another device.")
            }
        }
    }

    private var sectionPicker: some View {
        Picker("Connections", selection: $section) {
            Text("Devices").tag(Section.devices)
            Text("Tools").tag(Section.tools)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var addButton: some View {
        switch section {
        case .devices:
            Button("Connect Device", systemImage: "plus") { isPairing = true }
                .accessibilityIdentifier("connectDevice")
        case .tools:
            Button("Add MCP Server", systemImage: "plus") { isAddingServer = true }
                .accessibilityIdentifier("addServer")
        }
    }

    private var devices: some View {
        ForEach(store.devices) { device in
            DeviceRow(device: device)
                .listSectionSeparator(.hidden, edges: .top)
                .swipeActions {
                    Button("Disconnect", systemImage: "xmark") { disconnecting = device }.tint(.red)
                }
                .contextMenu {
                    Button("Disconnect", systemImage: "xmark", role: .destructive) { disconnecting = device }
                }
        }
    }

    private var tools: some View {
        ForEach(store.tools) { tool in
            Button { opened = tool } label: { ToolRow(tool: tool) }
                .listSectionSeparator(.hidden, edges: .top)
                .accessibilityIdentifier("tool-\(tool.name)")
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No devices yet", systemImage: "laptopcomputer")
        } description: {
            Text("Connect the computer or server where your bots will work.")
        } actions: {
            Button("Connect Device") { isPairing = true }.primaryCapsule()
        }
    }
}

private struct ToolRow: View {
    let tool: ToolLink

    var body: some View {
        HStack(spacing: 14) {
            BotAvatar(symbol: tool.symbol, size: 42)
            VStack(alignment: .leading, spacing: 4) {
                Text(tool.name).font(.body.weight(.medium))
                if tool.isCustom { Text(verbatim: tool.address).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer()
            if tool.isConnected {
                Image(systemName: "checkmark.circle.fill").accessibilityLabel("Connected")
            } else {
                Text("Connect").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
        .contentShape(.rect)
    }
}

private struct ToolView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let toolID: ToolLink.ID

    var body: some View {
        NavigationStack {
            if let index = store.tools.firstIndex(where: { $0.id == toolID }) {
                details(store.tools[index], index: index)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func details(_ tool: ToolLink, index: Int) -> some View {
        VStack(spacing: 24) {
            BotAvatar(symbol: tool.symbol, size: 84)
            VStack(spacing: 8) {
                Text(tool.name).font(.title2.bold())
                Text("You choose which bots may use it. Important actions still need your approval.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
            Button {
                store.tools[index].isConnected.toggle()
                store.save()
                dismiss()
            } label: {
                Text(tool.isConnected ? "Disconnect" : "Connect").fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .controlSize(.extraLarge)
            .primaryCapsule()
            .accessibilityIdentifier("toggleTool")
            if tool.isCustom {
                Button("Delete Server", role: .destructive) {
                    dismiss()
                    store.deleteTool(toolID)
                }
                .tint(.red)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button(role: .close) { dismiss() } }
        }
    }
}

private struct ServerEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""

    private var isValid: Bool {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespaces)), url.scheme == "https", url.host() != nil else { return false }
        return !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField(text: $address) { Text(verbatim: "https://") }
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Only add servers you trust. The address must start with https.")
                }
                .listRowBackground(Color.card)
            }
            .canvasList()
            .navigationTitle("Add MCP Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        store.tools.append(ToolLink(name: name, symbol: "server.rack", isConnected: true, address: address.trimmingCharacters(in: .whitespaces)))
                        store.save()
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct DeviceRow: View {
    let device: Device

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            BotAvatar(symbol: device.symbol)
            VStack(alignment: .leading, spacing: 4) {
                Text(device.name).font(.headline)
                HStack(spacing: 6) {
                    Circle().fill(device.isOnline ? .green : .secondary).frame(width: 7, height: 7)
                    Text(device.isOnline ? "Online" : "Offline")
                    Text(verbatim: "·")
                    Text(device.system)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(device.clis) { cli in
                        Text(cli.name)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.card, in: .capsule)
                    }
                }
                .padding(.top, 6)
            }
        }
        .padding(.vertical, 10)
    }
}

private struct PairDeviceView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var isScanning = false
    @FocusState private var isFocused: Bool

    private let length = 6

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                BotAvatar(symbol: "laptopcomputer.and.iphone", size: 84)
                VStack(spacing: 8) {
                    Text("Enter the pairing code").font(.title2.bold())
                    Text("Open Agent Deck Connector on your computer and type the 6-digit code it shows.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                TextField(text: $code) { Text(verbatim: "000000") }
                    .font(.system(size: 34, weight: .semibold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .focused($isFocused)
                    .padding(.vertical, 14)
                    .background(Color.card, in: .capsule)
                    .accessibilityLabel("Pairing code")
                    .accessibilityIdentifier("pairingCode")
                    .onChange(of: code) { code = String(code.filter(\.isNumber).prefix(length)) }

                Button(action: connect) {
                    Text("Connect").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .controlSize(.extraLarge)
                .primaryCapsule()
                .disabled(code.count != length)
                .accessibilityIdentifier("connect")
                if DataScannerViewController.isSupported {
                    Button("Scan QR Code", systemImage: "qrcode.viewfinder") { isScanning = true }
                        .controlSize(.large)
                        .secondaryCapsule()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .frame(maxWidth: .infinity)
            .background(Color.canvas)
            .fullScreenCover(isPresented: $isScanning) { scanner }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .onAppear { isFocused = true }
        }
    }

    // Any code works until the backend exists.
    private func connect() {
        store.devices.append(Device(name: String(localized: "New Computer"), symbol: "desktopcomputer", system: "macOS", isOnline: true, clis: [.claudeCode]))
        store.save()
        dismiss()
    }

    private var scanner: some View {
        CodeScanner { value in
            let digits = value.filter(\.isNumber)
            guard digits.count == length else { return }
            code = digits
            isScanning = false
        }
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            Button("Cancel") { isScanning = false }
                .controlSize(.extraLarge)
                .buttonStyle(.glass)
                .padding(32)
        }
    }
}

/// The system camera scanner. iOS asks for camera access the first time.
private struct CodeScanner: UIViewControllerRepresentable {
    let onFound: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        try? scanner.startScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let onFound: (String) -> Void

        init(onFound: @escaping (String) -> Void) {
            self.onFound = onFound
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                if let value = code.payloadStringValue { onFound(value) }
            }
        }
    }
}
