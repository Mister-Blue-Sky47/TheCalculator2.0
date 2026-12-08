//
//  SubnetView.swift
//  TheCalculator2.0
//
//  Created by Steffen Beier on 16.11.26.
//

import SwiftUI
import VisionKit
import Vision

private struct StoredVLSMRequirement: Codable {
    var name: String
    var hosts: Int
}

private struct SubnetWorkspaceState: Codable {
    var selectedTab: Int
    var ipInput: String
    var cidrInput: Int
    var flsmDesiredSubnets: Int
    var vlsmBaseIP: String
    var vlsmBaseCIDR: Int
    var requirements: [StoredVLSMRequirement]
    var checkIPInput: String
    var checkSubnetInput: String
    var overlapEntries: [OverlapCheckItem]
}

struct SubnetView: View {
    private static let stateKey = "SubnetView.workspaceState.v2"

    @State private var selectedTab: Int = 0

    // Standard Subnet & FLSM States
    @State private var ipInput: String = "192.168.1.0"
    @State private var cidrInput: Int = 24
    @State private var flsmDesiredSubnets: Int = 4
    @State private var showScanner: Bool = false

    // VLSM-Rechner States
    @State private var vlsmBaseIP: String = "192.168.10.0"
    @State private var vlsmBaseCIDR: Int = 24
    @State private var newSubnetName: String = ""
    @State private var newSubnetHosts: String = ""
    @State private var requirements: [(name: String, hosts: Int)] = [
        ("Verwaltung", 50),
        ("Schulung", 20),
        ("Server", 5),
        ("PtP-Link", 2)
    ]

    // Check & Overlap States
    @State private var checkIPInput: String = "192.168.10.42"
    @State private var checkSubnetInput: String = "192.168.10.0/26"
    @State private var newOverlapLabel: String = ""
    @State private var newOverlapCIDR: String = ""
    @State private var overlapEntries: [OverlapCheckItem] = [
        OverlapCheckItem(label: "LAN-A", cidrNotation: "192.168.10.0/25"),
        OverlapCheckItem(label: "LAN-B", cidrNotation: "192.168.10.128/26")
    ]

    // Export & Doku Sheet States
    @State private var selectedExportFormat: ExportFormat = .markdown
    @State private var exportTitle: String = "Netzplan"
    @State private var exportSubnetsList: [SubnetResult] = []
    @State private var showExportSheet: Bool = false

    private var computedResult: SubnetResult? {
        SubnetCalculator.calculateSubnet(ipStr: ipInput, cidr: cidrInput)
    }

    private var flsmOutcome: (subnets: [SubnetResult], error: String?) {
        SubnetCalculator.calculateFLSM(baseIP: ipInput, baseCIDR: cidrInput, desiredSubnets: flsmDesiredSubnets)
    }

    private var vlsmOutcome: VLSMPlanOutcome {
        let cleanIP = vlsmBaseIP.trimmingCharacters(in: .whitespacesAndNewlines)
        return SubnetCalculator.calculateVLSM(baseIP: cleanIP, baseCIDR: vlsmBaseCIDR, requirements: requirements)
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Subnetz Modus", selection: $selectedTab) {
                Text("Subnetz & FLSM").tag(0)
                Text("VLSM Planer").tag(1)
                Text("Check & Overlap").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .onChange(of: selectedTab) { _, _ in saveState() }

            if selectedTab == 0 {
                standardSubnetView
            } else if selectedTab == 1 {
                vlsmPlannerView
            } else {
                troubleshootingView
            }
        }
        .onAppear { loadState() }
        .onDisappear { saveState() }
        .sheet(isPresented: $showScanner) {
            IPDocumentScannerView { scannedText in
                let extractedIP = extractIPAddress(from: scannedText)
                if !extractedIP.isEmpty {
                    ipInput = extractedIP
                    saveState()
                }
            }
        }
        .sheet(isPresented: $showExportSheet) {
            exportSheetView
        }
    }

    // MARK: - Tab 0: Standard Subnetz & FLSM Ansicht
    private var standardSubnetView: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("IPv4 Subnetz-Berechnung")
                            .font(.headline)
                        Spacer()
                        Button(action: { showScanner = true }) {
                            Label("IP Scannen", systemImage: "camera.viewfinder")
                                .font(.caption)
                                .fontWeight(.bold)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue.opacity(0.15))
                        .foregroundColor(.blue)
                    }

                    HStack {
                        TextField("IP-Adresse", text: $ipInput)
                            .keyboardType(.numbersAndPunctuation)
                            .autocorrectionDisabled(true)
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: ipInput) { _, _ in saveState() }

                        Picker("/", selection: $cidrInput) {
                            ForEach(0...32, id: \.self) { prefix in
                                Text("/\(prefix)").tag(prefix)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: cidrInput) { _, _ in saveState() }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                if let res = computedResult {
                    VStack(spacing: 10) {
                        ResultRow(label: "Netz-ID:", value: "\(res.networkAddress)/\(res.cidr)")
                        ResultRow(label: "Subnetzmaske:", value: res.netmask)
                        ResultRow(label: "Wildcard-Maske:", value: res.wildcard)
                        ResultRow(label: "Broadcast:", value: res.broadcastAddress)
                        ResultRow(label: "Host-Bereich:", value: "\(res.firstHost) – \(res.lastHost)")
                        ResultRow(label: "Nutzbare Hosts:", value: "\(res.usableHosts)")
                    }
                    .padding()
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(12)

                    flsmSectionCard(baseResult: res)
                } else {
                    Text("Ungültige IP-Adresse")
                        .foregroundColor(.red)
                }
            }
            .padding(.horizontal)
        }
    }

    private func flsmSectionCard(baseResult: SubnetResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("FLSM-Aufteilung")
                    .font(.headline)
                Spacer()
                if !flsmOutcome.subnets.isEmpty {
                    Button {
                        exportTitle = "FLSM-Netzplan \(baseResult.networkAddress)/\(baseResult.cidr)"
                        exportSubnetsList = flsmOutcome.subnets
                        showExportSheet = true
                    } label: {
                        Label("Doku / Export", systemImage: "square.and.arrow.up")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            Stepper("Gewünschte Teilnetze: \(flsmDesiredSubnets)", value: $flsmDesiredSubnets, in: 2...256)
                .onChange(of: flsmDesiredSubnets) { _, _ in saveState() }

            if let error = flsmOutcome.error {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.12))
                    .cornerRadius(8)
            } else {
                Text("Erzeugt \(flsmOutcome.subnets.count) gleich große Teilnetze:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ForEach(flsmOutcome.subnets) { sub in
                    subnetCardRow(sub)
                }
            }
        }
        .padding()
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }

    // MARK: - Tab 1: VLSM Planer Ansicht
    private var vlsmPlannerView: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("VLSM Basis-Netzwerk")
                        .font(.headline)

                    HStack {
                        TextField("Basis-IP (z.B. 192.168.10.0)", text: $vlsmBaseIP)
                            .keyboardType(.numbersAndPunctuation)
                            .autocorrectionDisabled(true)
                            .textFieldStyle(.roundedBorder)
                            .onChange(of: vlsmBaseIP) { _, _ in saveState() }

                        Picker("/", selection: $vlsmBaseCIDR) {
                            ForEach(1...30, id: \.self) { prefix in
                                Text("/\(prefix)").tag(prefix)
                            }
                        }
                        .pickerStyle(.menu)
                        .onChange(of: vlsmBaseCIDR) { _, _ in saveState() }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Neues Subnetz anfordern")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    HStack {
                        TextField("Netz-Name (z.B. BAR)", text: $newSubnetName)
                            .textFieldStyle(.roundedBorder)

                        TextField("Hosts", text: $newSubnetHosts)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)

                        Button(action: addRequirement) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(.plain)
                    }

                    if !requirements.isEmpty {
                        ForEach(Array(requirements.enumerated()), id: \.offset) { idx, req in
                            HStack {
                                Text("\(req.name) (\(req.hosts) Hosts)")
                                    .font(.caption)
                                    .monospaced()
                                Spacer()
                                Button(role: .destructive) {
                                    requirements.remove(at: idx)
                                    saveState()
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(UIColor.tertiarySystemBackground))
                            .cornerRadius(6)
                        }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Erzeugte VLSM-Aufteilung")
                            .font(.headline)
                        Spacer()
                        if !vlsmOutcome.subnets.isEmpty {
                            Button {
                                exportTitle = "VLSM-Netzplan \(vlsmOutcome.baseNetworkCIDR)"
                                exportSubnetsList = vlsmOutcome.subnets
                                showExportSheet = true
                            } label: {
                                Label("Doku", systemImage: "square.and.arrow.up")
                                    .font(.caption.bold())
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        if !requirements.isEmpty {
                            Button("Leeren") {
                                requirements.removeAll()
                                saveState()
                            }
                            .font(.caption)
                            .foregroundColor(.red)
                        }
                    }

                    Text("Basis: \(vlsmOutcome.baseNetworkCIDR) | Belegt: \(vlsmOutcome.usedAddresses) / \(vlsmOutcome.totalAvailableAddresses) Adressen (Frei: \(vlsmOutcome.remainingAddresses))")
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    if let err = vlsmOutcome.errorMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundColor(.red)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.12))
                            .cornerRadius(8)
                    }

                    if vlsmOutcome.subnets.isEmpty && vlsmOutcome.errorMessage == nil {
                        Text("Keine Subnetz-Anforderungen vorhanden.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(vlsmOutcome.subnets) { res in
                            subnetCardRow(res)
                        }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)
            }
            .padding(.horizontal)
        }
    }

    // MARK: - Tab 2: Subnetz-Zugehörigkeit & Überlappung
    private var troubleshootingView: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("IP-in-Subnetz Prüfung")
                        .font(.headline)

                    TextField("Host-IP (z. B. 192.168.10.42)", text: $checkIPInput)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled(true)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: checkIPInput) { _, _ in saveState() }

                    TextField("Ziel-Subnetz (z. B. 192.168.10.0/26)", text: $checkSubnetInput)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled(true)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: checkSubnetInput) { _, _ in saveState() }

                    if let isInside = SubnetCalculator.isIP(checkIPInput, insideSubnet: checkSubnetInput) {
                        Label(
                            isInside ? "IP liegt IM Subnetz \(checkSubnetInput)" : "IP liegt NICHT im Subnetz \(checkSubnetInput)",
                            systemImage: isInside ? "checkmark.circle.fill" : "xmark.octagon.fill"
                        )
                        .font(.subheadline.bold())
                        .foregroundColor(isInside ? .green : .red)
                    } else {
                        Text("Bitte gültige IPv4-Adresse und Subnetz im Format IP/CIDR eingeben.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Subnetz-Überlappungsprüfung")
                        .font(.headline)

                    HStack {
                        TextField("Name (z. B. VLAN 20)", text: $newOverlapLabel)
                            .textFieldStyle(.roundedBorder)
                        TextField("IP/CIDR", text: $newOverlapCIDR)
                            .keyboardType(.numbersAndPunctuation)
                            .autocorrectionDisabled(true)
                            .textFieldStyle(.roundedBorder)
                        Button {
                            let label = newOverlapLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                            let cidrText = newOverlapCIDR.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !cidrText.isEmpty else { return }
                            overlapEntries.append(OverlapCheckItem(label: label.isEmpty ? "Netz \(overlapEntries.count + 1)" : label, cidrNotation: cidrText))
                            newOverlapLabel = ""
                            newOverlapCIDR = ""
                            saveState()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(Array(overlapEntries.enumerated()), id: \.element.id) { idx, item in
                        HStack {
                            Text("\(item.label): \(item.cidrNotation)")
                                .font(.caption)
                                .monospaced()
                            Spacer()
                            Button(role: .destructive) {
                                overlapEntries.remove(at: idx)
                                saveState()
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                            }
                        }
                        .padding(8)
                        .background(Color(UIColor.tertiarySystemBackground))
                        .cornerRadius(8)
                    }

                    let warnings = SubnetCalculator.checkOverlaps(entries: overlapEntries)
                    if warnings.isEmpty {
                        Label("Keine Überlappungen oder Ausrichtungsfehler erkannt.", systemImage: "checkmark.shield.fill")
                            .font(.caption.bold())
                            .foregroundColor(.green)
                    } else {
                        ForEach(warnings, id: \.self) { warning in
                            Text(warning)
                                .font(.caption)
                                .foregroundColor(.red)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.red.opacity(0.12))
                                .cornerRadius(8)
                        }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)
            }
            .padding(.horizontal)
        }
    }

    private func subnetCardRow(_ res: SubnetResult) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(res.name)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
                Spacer()
                Text("\(res.networkAddress)/\(res.cidr)")
                    .font(.system(.body, design: .monospaced))
                    .fontWeight(.bold)
            }

            HStack {
                Text("Bereich: \(res.firstHost) – \(res.lastHost)")
                    .font(.caption)
                    .monospaced()
                    .foregroundColor(.gray)
                Spacer()
                Text("\(res.usableHosts) Hosts")
                    .font(.caption)
                    .fontWeight(.semibold)
            }
        }
        .padding(10)
        .background(Color(UIColor.systemBackground))
        .cornerRadius(8)
    }

    // MARK: - Export & Cisco IOS Sheet
    private var exportSheetView: some View {
        let standardExport = SubnetCalculator.exportSubnets(exportSubnetsList, title: exportTitle, format: selectedExportFormat)
        let ciscoConfig = SubnetCalculator.generateCiscoConfig(subnets: exportSubnetsList)
        let combinedOutput = "\(standardExport)\n\n\(ciscoConfig)"

        return NavigationStack {
            VStack(spacing: 12) {
                Picker("Format", selection: $selectedExportFormat) {
                    ForEach(ExportFormat.allCases, id: \.self) { fmt in
                        Text(fmt.rawValue).tag(fmt)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)

                ScrollView {
                    Text(combinedOutput)
                        .font(.system(size: 12, design: .monospaced))
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
            .navigationTitle("Netzplan & Cisco IOS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    ShareLink(item: combinedOutput) {
                        Label("Teilen", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fertig") { showExportSheet = false }
                }
            }
        }
    }

    // MARK: - Hilfsfunktionen & Persistenz
    private func addRequirement() {
        guard !newSubnetName.isEmpty, let hosts = Int(newSubnetHosts), hosts > 0 else { return }
        requirements.append((name: newSubnetName, hosts: hosts))
        newSubnetName = ""
        newSubnetHosts = ""
        saveState()
    }

    private func extractIPAddress(from text: String) -> String {
        let pattern = #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#
        if let range = text.range(of: pattern, options: .regularExpression) {
            return String(text[range])
        }
        return ""
    }

    private func saveState() {
        let storedReqs = requirements.map { StoredVLSMRequirement(name: $0.name, hosts: $0.hosts) }
        let state = SubnetWorkspaceState(
            selectedTab: selectedTab,
            ipInput: ipInput,
            cidrInput: cidrInput,
            flsmDesiredSubnets: flsmDesiredSubnets,
            vlsmBaseIP: vlsmBaseIP,
            vlsmBaseCIDR: vlsmBaseCIDR,
            requirements: storedReqs,
            checkIPInput: checkIPInput,
            checkSubnetInput: checkSubnetInput,
            overlapEntries: overlapEntries
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.stateKey)
        }
    }

    private func loadState() {
        guard let data = UserDefaults.standard.data(forKey: Self.stateKey),
              let state = try? JSONDecoder().decode(SubnetWorkspaceState.self, from: data) else { return }
        selectedTab = state.selectedTab
        ipInput = state.ipInput
        cidrInput = state.cidrInput
        flsmDesiredSubnets = state.flsmDesiredSubnets
        vlsmBaseIP = state.vlsmBaseIP
        vlsmBaseCIDR = state.vlsmBaseCIDR
        requirements = state.requirements.map { ($0.name, $0.hosts) }
        checkIPInput = state.checkIPInput
        checkSubnetInput = state.checkSubnetInput
        overlapEntries = state.overlapEntries
    }
}

// MARK: - Hilfs-Controller für Live-Dokumenten-Scannen / OCR via VisionKit
struct IPDocumentScannerView: UIViewControllerRepresentable {
    var completion: (String) -> Void
    @Environment(\.presentationMode) var presentationMode

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scannerViewController = VNDocumentCameraViewController()
        scannerViewController.delegate = context.coordinator
        return scannerViewController
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var parent: IPDocumentScannerView

        init(_ parent: IPDocumentScannerView) {
            self.parent = parent
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var fullText = ""
            let queue = DispatchQueue(label: "com.calculatormaki.ocr", qos: .userInitiated)

            queue.async {
                for i in 0..<scan.pageCount {
                    let image = scan.imageOfPage(at: i)
                    if let cgImage = image.cgImage {
                        let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                        let request = VNRecognizeTextRequest { request, _ in
                            guard let observations = request.results as? [VNRecognizedTextObservation] else { return }
                            for observation in observations {
                                if let bestCandidate = observation.topCandidates(1).first {
                                    fullText += bestCandidate.string + "\n"
                                }
                            }
                        }
                        request.recognitionLevel = .accurate
                        try? requestHandler.perform([request])
                    }
                }

                DispatchQueue.main.async {
                    self.parent.completion(fullText)
                    self.parent.presentationMode.wrappedValue.dismiss()
                }
            }
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.presentationMode.wrappedValue.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

struct ResultRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.bold)
        }
    }
}
