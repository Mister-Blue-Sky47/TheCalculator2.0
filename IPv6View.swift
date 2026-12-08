//
//  IPv6View.swift
//  TheCalculator2.0
//
//  Created by Steffen Beier on 16.11.26.
//

import SwiftUI

struct IPv6View: View {
    @AppStorage("IPv6View.inputAddress") private var inputAddress: String = "2001:db8:4a00::"
    @AppStorage("IPv6View.selectedPrefix") private var selectedPrefix: Int = 48
    @AppStorage("IPv6View.splitCount") private var splitCount: Int = 16

    @State private var result: IPv6Calculator.IPv6Result? = nil
    @State private var showExportSheet: Bool = false
    @State private var exportText: String = ""

    let commonPrefixes = [32, 48, 52, 56, 60, 64, 80, 96, 112, 128]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("IPv6 Subnetz & Präfix-Analyse")
                    .font(.headline)
                    .foregroundColor(.primary)

                VStack(alignment: .leading, spacing: 8) {
                    Text("IPv6-Adresse / Präfix (z. B. 2001:db8:4a00::)")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    TextField("2001:db8:4a00::", text: $inputAddress)
                        .textFieldStyle(.roundedBorder)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .monospaced()

                    HStack {
                        Text("Präfix-Länge:")
                            .font(.subheadline)

                        Picker("Präfix", selection: $selectedPrefix) {
                            ForEach(commonPrefixes, id: \.self) { prefix in
                                Text("/\(prefix)").tag(prefix)
                            }
                        }
                        .pickerStyle(.menu)

                        Spacer()

                        Stepper("Teilen in: \(splitCount)", value: $splitCount, in: 2...64)
                            .font(.caption)
                    }

                    HStack(spacing: 8) {
                        Button(action: calculate) {
                            Label("Berechnen", systemImage: "network")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }

                        Button(action: {
                            inputAddress = ""
                            result = nil
                        }) {
                            Image(systemName: "trash")
                                .padding(10)
                                .background(Color.red.opacity(0.15))
                                .foregroundColor(.red)
                                .cornerRadius(10)
                        }
                    }
                    .padding(.top, 4)
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                if let res = result {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Berechnungsergebnis")
                                .font(.headline)
                                .foregroundColor(.blue)
                            Spacer()
                            Button("Doku / Export") {
                                exportText = buildIPv6Documentation(res: res)
                                UIPasteboard.general.string = exportText
                                showExportSheet = true
                            }
                            .font(.caption.bold())
                        }

                        Divider()

                        IPv6ResultRow(label: "Adresstyp", value: res.addressType)
                        IPv6ResultRow(label: "Expandierte Adresse", value: res.expandedAddress)
                        IPv6ResultRow(label: "Komprimierte Adresse (RFC 5952)", value: res.compressedAddress)
                        IPv6ResultRow(label: "Netzwerk-Präfix (voll)", value: res.networkPrefix)
                        IPv6ResultRow(label: "Netzwerk-Präfix (komprimiert)", value: res.compressedNetworkPrefix)
                        IPv6ResultRow(label: "Mögliche /64 Subnetze", value: res.totalSubnetsPrefix64)

                        let splitOutcome = IPv6Calculator.splitPrefix(
                            address: inputAddress,
                            basePrefix: selectedPrefix,
                            desiredSubnets: splitCount
                        )
                        if !splitOutcome.blocks.isEmpty {
                            Divider()
                            Text("Präfix-Aufteilung (neues Präfix /\(splitOutcome.newPrefix))")
                                .font(.subheadline.bold())
                                .foregroundColor(.blue)
                            ForEach(splitOutcome.blocks.prefix(8)) { block in
                                Text("\(block.label): \(block.compressedPrefix)")
                                    .font(.system(size: 12, design: .monospaced))
                            }
                        }

                        Divider()
                        IPv6ResultRow(label: "Reverse DNS (ip6.arpa)", value: generateReversePTR(for: res.expandedAddress))
                    }
                    .padding()
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(12)
                }
            }
            .padding()
        }
        .onAppear { calculate() }
        .onChange(of: inputAddress) { _, _ in calculate() }
        .onChange(of: selectedPrefix) { _, _ in calculate() }
        .sheet(isPresented: $showExportSheet) {
            NavigationStack {
                ScrollView {
                    Text(exportText)
                        .font(.system(size: 12, design: .monospaced))
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .navigationTitle("IPv6 Dokumentation")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        ShareLink(item: exportText) {
                            Label("Teilen", systemImage: "square.and.arrow.up")
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Fertig") { showExportSheet = false }
                    }
                }
            }
        }
    }

    private func calculate() {
        result = IPv6Calculator.calculate(address: inputAddress, prefix: selectedPrefix)
    }

    private func generateReversePTR(for expandedIP: String) -> String {
        let hexDigits = expandedIP.replacingOccurrences(of: ":", with: "")
        guard hexDigits.count == 32 else { return "Ungültig" }
        let reversedNibbles = Array(hexDigits).reversed().map { String($0) }
        return reversedNibbles.joined(separator: ".") + ".ip6.arpa"
    }

    private func buildIPv6Documentation(res: IPv6Calculator.IPv6Result) -> String {
        """
        ### IPv6 Präfix-Dokumentation
        - **Eingabe:** `\(inputAddress)/\(res.prefixLength)`
        - **Adresstyp:** \(res.addressType)
        - **Expandiert:** `\(res.expandedAddress)`
        - **Komprimiert (RFC 5952):** `\(res.compressedAddress)`
        - **Netzwerk-Präfix:** `\(res.compressedNetworkPrefix)`
        - **Verfügbare /64-Netze:** \(res.totalSubnetsPrefix64)
        - **Reverse PTR:** `\(generateReversePTR(for: res.expandedAddress))`
        """
    }
}

struct IPv6ResultRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .monospaced()
                .foregroundColor(.primary)
                .textSelection(.enabled)
        }
    }
}
