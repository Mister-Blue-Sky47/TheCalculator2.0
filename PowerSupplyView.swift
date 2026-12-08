import SwiftUI

private struct PowerSupplyWorkspaceState: Codable {
    var cpuID: UUID
    var gpuID: UUID
    var motherboardID: UUID
    var storageID: UUID
    var peripheralsID: UUID
    var customWattInputs: [String: String]
    var isCustomMode: [String: Bool]
}

struct PowerSupplyView: View {
    private static let stateKey = "PowerSupplyView.workspaceState.v1"

    @State private var selectedCPU: PCComponent = PowerSupplyCalculator.presetComponents[1]
    @State private var selectedGPU: PCComponent = PowerSupplyCalculator.presetComponents[6]
    @State private var selectedMotherboard: PCComponent = PowerSupplyCalculator.presetComponents[10]
    @State private var selectedStorage: PCComponent = PowerSupplyCalculator.presetComponents[12]
    @State private var selectedPeripherals: PCComponent = PowerSupplyCalculator.presetComponents[14]

    @State private var customWattInputs: [ComponentCategory: String] = [:]
    @State private var isCustomMode: [ComponentCategory: Bool] = [:]

    var body: some View {
        let currentSelection = [selectedCPU, selectedGPU, selectedMotherboard, selectedStorage, selectedPeripherals]
        let result = PowerSupplyCalculator.calculateTotalWattage(selectedComponents: currentSelection)

        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    Text("EMPFOHLENES NETZTEIL")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(.secondary)

                    Text("\(result.recommendedPSU) Watt")
                        .font(.system(size: 40, weight: .bold, design: .monospaced))
                        .foregroundColor(.orange)

                    Divider()

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Komponenten-Basisverbrauch:")
                            Spacer()
                            Text("\(Int(result.sumWatt)) W")
                                .bold()
                        }
                        HStack {
                            Text("Inkl. Lastspitzen & Puffer (+30%):")
                            Spacer()
                            Text("\(Int(result.sumWatt * 1.3)) W")
                                .bold()
                        }
                        Text("💡 Hinweis: Diese Leistungsklasse bietet optimale Effizienz im Last-Sweet-Spot und fängt Lastspitzen (Transients) sicher ab.")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                    .font(.system(size: 12))
                }
                .padding(16)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                .shadow(radius: 2)

                Group {
                    componentSection(title: "Prozessor (CPU)", selection: $selectedCPU, category: .cpu)
                    componentSection(title: "Grafikkarte (GPU)", selection: $selectedGPU, category: .gpu)
                    componentSection(title: "Mainboard & RAM", selection: $selectedMotherboard, category: .motherboard)
                    componentSection(title: "Speichermedien", selection: $selectedStorage, category: .storage)
                    componentSection(title: "Kühlung & Lüfter", selection: $selectedPeripherals, category: .peripherals)
                }
            }
            .padding()
        }
        .onAppear { loadState() }
        .onDisappear { saveState() }
        .onChange(of: selectedCPU) { _, _ in saveState() }
        .onChange(of: selectedGPU) { _, _ in saveState() }
        .onChange(of: selectedMotherboard) { _, _ in saveState() }
        .onChange(of: selectedStorage) { _, _ in saveState() }
        .onChange(of: selectedPeripherals) { _, _ in saveState() }
        .navigationTitle("Netzteil-Rechner")
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func componentSection(title: String, selection: Binding<PCComponent>, category: ComponentCategory) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.blue)

            if isCustomMode[category] == true {
                HStack {
                    TextField("Watt", text: Binding(
                        get: { customWattInputs[category] ?? "\(Int(selection.wrappedValue.typicalWattage))" },
                        set: { newValue in
                            customWattInputs[category] = newValue
                            if let val = Double(newValue.replacingOccurrences(of: ",", with: ".")) {
                                selection.wrappedValue = PCComponent(name: "Eigener Wert (\(title))", category: category, typicalWattage: val, isCustom: true)
                            }
                            saveState()
                        }
                    ))
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)

                    Text("W")
                        .foregroundColor(.secondary)

                    Button("Presets") {
                        isCustomMode[category] = false
                        saveState()
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                }
                .padding(10)
                .background(Color(.tertiarySystemBackground))
                .cornerRadius(8)
            } else {
                Menu {
                    Picker(title, selection: selection) {
                        ForEach(PowerSupplyCalculator.presetComponents.filter { $0.category == category }) { comp in
                            Text("\(comp.name) (\(Int(comp.typicalWattage)) W)").tag(comp)
                        }
                    }

                    Button("Eigener Wert (Watt eingeben)...") {
                        isCustomMode[category] = true
                        saveState()
                    }
                } label: {
                    HStack {
                        Text("\(selection.wrappedValue.name) (\(Int(selection.wrappedValue.typicalWattage)) W)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(2)

                        Spacer()

                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemBackground))
                    .cornerRadius(8)
                }
            }
        }
    }

    private func saveState() {
        var customDict: [String: String] = [:]
        var modeDict: [String: Bool] = [:]
        for (k, v) in customWattInputs { customDict[k.rawValue] = v }
        for (k, v) in isCustomMode { modeDict[k.rawValue] = v }

        let state = PowerSupplyWorkspaceState(
            cpuID: selectedCPU.id,
            gpuID: selectedGPU.id,
            motherboardID: selectedMotherboard.id,
            storageID: selectedStorage.id,
            peripheralsID: selectedPeripherals.id,
            customWattInputs: customDict,
            isCustomMode: modeDict
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.stateKey)
        }
    }

    private func loadState() {
        guard let data = UserDefaults.standard.data(forKey: Self.stateKey),
              let state = try? JSONDecoder().decode(PowerSupplyWorkspaceState.self, from: data) else { return }

        if let c = PowerSupplyCalculator.presetComponents.first(where: { $0.id == state.cpuID }) { selectedCPU = c }
        if let g = PowerSupplyCalculator.presetComponents.first(where: { $0.id == state.gpuID }) { selectedGPU = g }
        if let m = PowerSupplyCalculator.presetComponents.first(where: { $0.id == state.motherboardID }) { selectedMotherboard = m }
        if let s = PowerSupplyCalculator.presetComponents.first(where: { $0.id == state.storageID }) { selectedStorage = s }
        if let p = PowerSupplyCalculator.presetComponents.first(where: { $0.id == state.peripheralsID }) { selectedPeripherals = p }

        for (kRaw, v) in state.customWattInputs {
            if let cat = ComponentCategory(rawValue: kRaw) { customWattInputs[cat] = v }
        }
        for (kRaw, v) in state.isCustomMode {
            if let cat = ComponentCategory(rawValue: kRaw) { isCustomMode[cat] = v }
        }
    }
}
