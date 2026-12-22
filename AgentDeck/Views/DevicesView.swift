import SwiftUI

struct DevicesView: View {
    @Environment(AppStore.self) private var store
    @State private var isPairing = false
    @State private var disconnecting: Device?

    var body: some View {
        NavigationStack {
            List(store.devices) { device in
                DeviceRow(device: device)
                    .listSectionSeparator(.hidden, edges: .top)
                    .swipeActions {
                        Button("Disconnect", systemImage: "xmark") { disconnecting = device }.tint(.red)
                    }
                    .contextMenu {
                        Button("Disconnect", systemImage: "xmark", role: .destructive) { disconnecting = device }
                    }
            }
            .listStyle(.plain)
            .overlay {
                if store.devices.isEmpty {
                    ContentUnavailableView {
                        Label("No devices yet", systemImage: "laptopcomputer")
                    } description: {
                        Text("Connect the computer or server where your bots will work.")
                    } actions: {
                        Button("Connect Device") { isPairing = true }.primaryCapsule()
                    }
                }
            }
            .background(Color.canvas)
            .navigationTitle("Devices")
            .toolbar {
                Button("Connect Device", systemImage: "plus") { isPairing = true }
                    .accessibilityIdentifier("connectDevice")
            }
            .sheet(isPresented: $isPairing) { PairDeviceView() }
            .alert("Disconnect this device?", isPresented: .init(get: { disconnecting != nil }, set: { if !$0 { disconnecting = nil } }), presenting: disconnecting) { device in
                Button("Disconnect", role: .destructive) { store.disconnect(device.id) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Its bots stop working until you move them to another device.")
            }
        }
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
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 12)
            .background(Color.canvas)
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
        dismiss()
    }
}
