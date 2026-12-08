import SwiftUI

private struct ElektroWorkspaceState: Codable {
    var subTab: Int
    var inputU: String
    var inputI: String
    var inputR: String
    var inputP: String
    var inputVoltage: String
    var inputCurrent: String
    var inputLength: String
    var inputCrossSection: String
    var inputLoadW: String
    var inputBatV: String
    var inputBatAh: String
    var ring1: ResistorColor
    var ring2: ResistorColor
    var multiplier: ResistorColor
    var tolerance: ResistorColor
    var r1Text: String
    var r2Text: String
    var batteryCapacityInput: String
    var startSoCInput: String
    var targetSoCInput: String
    var selectedPowerKW: Double
    var includeLosses: Bool
    var triangleU: String
    var triangleI: String
    var triangleCosPhi: String
    var pZuInput: String
    var pAbInput: String
    var pVerlustInput: String
}

struct ElektroView: View {
    private static let stateKey = "ElektroView.workspaceState.v1"

    @State private var subTab = 0
    @FocusState private var isInputFocused: Bool

    // Ohm'sches Gesetz State
    @State private var inputU: String = ""
    @State private var inputI: String = ""
    @State private var inputR: String = ""
    @State private var inputP: String = ""
    @State private var ohmResult: ElektroCalculator.OhmsLawResult? = nil

    // Spannungsfall State
    @State private var inputVoltage: String = "230"
    @State private var inputCurrent: String = "16"
    @State private var inputLength: String = "25"
    @State private var inputCrossSection: String = "1.5"
    @State private var dropResult: (dropVolts: Double, dropPercent: Double)? = nil

    // USV State
    @State private var inputLoadW: String = "450"
    @State private var inputBatV: String = "24"
    @State private var inputBatAh: String = "18"
    @State private var usvMinutes: Double? = nil

    // Widerstand / Farbcode State
    @State private var ring1: ResistorColor = .brown
    @State private var ring2: ResistorColor = .black
    @State private var multiplier: ResistorColor = .red
    @State private var tolerance: ResistorColor = .gold
    @State private var r1Text: String = "100"
    @State private var r2Text: String = "220"

    // E-Mobilität State
    @State private var batteryCapacityInput: String = "68"
    @State private var startSoCInput: String = "20"
    @State private var targetSoCInput: String = "80"
    @State private var selectedPowerKW: Double = 11.0
    @State private var includeLosses: Bool = true

    // Leistungsarten
    @State private var triangleU: String = "230"
    @State private var triangleI: String = "10"
    @State private var triangleCosPhi: String = "0.85"
    @State private var triangleResult: ElektroCalculator.PowerTriangleResult? = nil

    @State private var pZuInput: String = "1000"
    @State private var pAbInput: String = "850"
    @State private var pVerlustInput: String = ""
    @State private var efficiencyResult: ElektroCalculator.EfficiencyPowerResult? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Elektro Auswahl", selection: $subTab) {
                    Text("Ohm / P").tag(0)
                    Text("Spannungsfall").tag(1)
                    Text("USV").tag(2)
                    Text("Widerstand").tag(3)
                    Text("E-Mobilität").tag(4)
                    Text("Leistung").tag(5)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .onChange(of: subTab) { _, _ in
                    isInputFocused = false
                    saveState()
                }

                switch subTab {
                case 0: ohmView
                case 1: voltageDropView
                case 2: usvView
                case 3: resistorColorView
                case 4: eMobilityView
                case 5: powerTypesView
                default: EmptyView()
                }
            }
            .focused($isInputFocused)
            .padding(.bottom, 12)
        }
        .onAppear { loadState() }
        .onDisappear { saveState() }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") {
                    isInputFocused = false
                    saveState()
                }
                .fontWeight(.bold)
            }
        }
    }

    // MARK: - 1. Ohm'sches Gesetz View
    private var ohmView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ohm'sches Gesetz & Leistung (2 Werte eingeben)").font(.caption).fontWeight(.bold).foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("U (Volt):").font(.caption2)
                    TextField("Spannung U", text: $inputU).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("I (Ampere):").font(.caption2)
                    TextField("Strom I", text: $inputI).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("R (Ohm):").font(.caption2)
                    TextField("Widerstand R", text: $inputR).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("P (Watt):").font(.caption2)
                    TextField("Leistung P", text: $inputP).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
            }

            HStack(spacing: 8) {
                Button("Berechnen") {
                    let u = Double(inputU.replacingOccurrences(of: ",", with: "."))
                    let i = Double(inputI.replacingOccurrences(of: ",", with: "."))
                    let r = Double(inputR.replacingOccurrences(of: ",", with: "."))
                    let p = Double(inputP.replacingOccurrences(of: ",", with: "."))
                    ohmResult = ElektroCalculator.calculateOhmsLaw(u: u, i: i, r: r, p: p)
                    saveState()
                }
                .buttonStyle(.borderedProminent)

                Button("Reset") {
                    inputU = ""; inputI = ""; inputR = ""; inputP = ""; ohmResult = nil
                    saveState()
                }
                .buttonStyle(.bordered)
            }

            if let res = ohmResult {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ergebnis:").font(.caption).bold()
                    Text("Spannung U: \(String(format: "%.2f", res.u)) V").font(.system(size: 13, design: .monospaced))
                    Text("Strom I: \(String(format: "%.2f", res.i)) A").font(.system(size: 13, design: .monospaced))
                    Text("Widerstand R: \(String(format: "%.2f", res.r)) Ω").font(.system(size: 13, design: .monospaced))
                    Text("Leistung P: \(String(format: "%.2f", res.p)) W").font(.system(size: 13, design: .monospaced))
                }
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    // MARK: - 2. Spannungsfall View
    private var voltageDropView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Spannungsfall Leitungsberechnung (Kupfer γ=56)").font(.caption).fontWeight(.bold).foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("U (Volt):").font(.caption2)
                    TextField("Nennspannung", text: $inputVoltage).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("I (Ampere):").font(.caption2)
                    TextField("Belastung", text: $inputCurrent).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("L (Meter):").font(.caption2)
                    TextField("Leitungslänge", text: $inputLength).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("A (mm²):").font(.caption2)
                    TextField("Querschnitt", text: $inputCrossSection).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
            }

            Button("Spannungsfall berechnen") {
                if let u = Double(inputVoltage.replacingOccurrences(of: ",", with: ".")),
                   let i = Double(inputCurrent.replacingOccurrences(of: ",", with: ".")),
                   let l = Double(inputLength.replacingOccurrences(of: ",", with: ".")),
                   let a = Double(inputCrossSection.replacingOccurrences(of: ",", with: ".")) {
                    dropResult = ElektroCalculator.calculateVoltageDrop(voltage: u, current: i, lengthMeter: l, crossSection: a)
                    saveState()
                }
            }
            .buttonStyle(.borderedProminent)

            if let res = dropResult {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Spannungsfall ΔU: \(String(format: "%.2f", res.dropVolts)) V").font(.system(size: 13, weight: .bold, design: .monospaced))
                    Text("Prozentual: \(String(format: "%.2f", res.dropPercent)) %").font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(res.dropPercent > 3.0 ? .red : .green)
                }
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    // MARK: - 3. USV Puffer View
    private var usvView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("USV Akku Pufferzeit-Berechnung (Wirkungsgrad ~85%)").font(.caption).fontWeight(.bold).foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("Last (Watt):").font(.caption2)
                    TextField("Last W", text: $inputLoadW).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("Akku (Volt):").font(.caption2)
                    TextField("Akkuspannung", text: $inputBatV).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                GridRow {
                    Text("Kapazität (Ah):").font(.caption2)
                    TextField("Kapazität Ah", text: $inputBatAh).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
            }

            Button("Pufferzeit Berechnen") {
                if let w = Double(inputLoadW.replacingOccurrences(of: ",", with: ".")),
                   let v = Double(inputBatV.replacingOccurrences(of: ",", with: ".")),
                   let ah = Double(inputBatAh.replacingOccurrences(of: ",", with: ".")) {
                    usvMinutes = ElektroCalculator.calculateUSVRuntime(loadWatt: w, batteryVolts: v, batteryAh: ah)
                    saveState()
                }
            }
            .buttonStyle(.borderedProminent)

            if let mins = usvMinutes {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Erwartete Pufferzeit:").font(.caption).bold()
                    Text("\(String(format: "%.1f", mins)) Minuten (\(String(format: "%.2f", mins / 60.0)) Std.)")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                }
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    // MARK: - 4. Widerstand & Farbcode View
    private var resistorColorView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("4-Ring Farbcode Dekoder").font(.caption).fontWeight(.bold).foregroundColor(.blue)

            HStack(spacing: 0) {
                Rectangle().fill(Color.gray.opacity(0.4)).frame(width: 20, height: 4)
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(UIColor.tertiarySystemBackground))
                        .frame(height: 36)
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 2).fill(ring1.displayColor).frame(width: 8, height: 28)
                        RoundedRectangle(cornerRadius: 2).fill(ring2.displayColor).frame(width: 8, height: 28)
                        RoundedRectangle(cornerRadius: 2).fill(multiplier.displayColor).frame(width: 8, height: 28)
                        Spacer().frame(width: 16)
                        RoundedRectangle(cornerRadius: 2).fill(tolerance.displayColor).frame(width: 8, height: 28)
                    }
                }
                Rectangle().fill(Color.gray.opacity(0.4)).frame(width: 20, height: 4)
            }
            .padding(.horizontal, 8)

            VStack(spacing: 4) {
                HStack {
                    Text("1. Ring:").font(.caption2).frame(width: 60, alignment: .leading)
                    Picker("", selection: $ring1) {
                        ForEach([ResistorColor.brown, .red, .orange, .yellow, .green, .blue, .violet, .gray, .white], id: \.self) { c in
                            Text(c.rawValue).tag(c)
                        }
                    }.pickerStyle(.menu).labelsHidden()
                }
                HStack {
                    Text("2. Ring:").font(.caption2).frame(width: 60, alignment: .leading)
                    Picker("", selection: $ring2) {
                        ForEach([ResistorColor.black, .brown, .red, .orange, .yellow, .green, .blue, .violet, .gray, .white], id: \.self) { c in
                            Text(c.rawValue).tag(c)
                        }
                    }.pickerStyle(.menu).labelsHidden()
                }
                HStack {
                    Text("Multipl.:").font(.caption2).frame(width: 60, alignment: .leading)
                    Picker("", selection: $multiplier) {
                        ForEach(ResistorColor.allCases, id: \.self) { c in
                            Text(c.rawValue).tag(c)
                        }
                    }.pickerStyle(.menu).labelsHidden()
                }
                HStack {
                    Text("Toleranz:").font(.caption2).frame(width: 60, alignment: .leading)
                    Picker("", selection: $tolerance) {
                        ForEach([ResistorColor.brown, .red, .green, .blue, .violet, .gray, .gold, .silver], id: \.self) { c in
                            Text("\(c.rawValue) (\(c.toleranceString))").tag(c)
                        }
                    }.pickerStyle(.menu).labelsHidden()
                }
            }

            let res4Band = ResistorCalculator.calculate4Band(ring1: ring1, ring2: ring2, multiplier: multiplier, tolerance: tolerance)
            HStack {
                Text("Widerstand:").font(.subheadline).bold()
                Spacer()
                Text("\(res4Band.formatted) \(res4Band.tol)")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
            }
            .padding(.top, 4)

            Divider()

            Text("Reihen- & Parallelschaltung").font(.caption).fontWeight(.bold).foregroundColor(.blue)
            HStack(spacing: 8) {
                VStack(alignment: .leading) {
                    Text("R1 (Ω)").font(.caption2)
                    TextField("R1", text: $r1Text).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
                VStack(alignment: .leading) {
                    Text("R2 (Ω)").font(.caption2)
                    TextField("R2", text: $r2Text).textFieldStyle(.roundedBorder).keyboardType(.decimalPad)
                }
            }

            if let v1 = Double(r1Text.replacingOccurrences(of: ",", with: ".")),
               let v2 = Double(r2Text.replacingOccurrences(of: ",", with: ".")) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Reihe (R1+R2):").font(.caption2).foregroundColor(.gray)
                        Text(ResistorCalculator.formatOhm(ResistorCalculator.series(r1: v1, r2: v2)))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("Parallel (R1||R2):").font(.caption2).foregroundColor(.gray)
                        Text(ResistorCalculator.formatOhm(ResistorCalculator.parallel(r1: v1, r2: v2)))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                }
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    // MARK: - 5. E-Mobilität & Ladezeit View
    private var eMobilityView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("E-Mobilität & Ladeinfrastruktur (inkl. ~10% Verluste)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("Akkukap. (kWh):").font(.caption2)
                    TextField("kWh", text: $batteryCapacityInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
                GridRow {
                    Text("Start-SoC (%):").font(.caption2)
                    TextField("Start %", text: $startSoCInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numberPad)
                }
                GridRow {
                    Text("Ziel-SoC (%):").font(.caption2)
                    TextField("Ziel %", text: $targetSoCInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numberPad)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Ladeleistung:").font(.caption2)
                    Spacer()
                    Text(String(format: "%.1f kW", selectedPowerKW))
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.blue)
                }

                Slider(value: $selectedPowerKW, in: 2.2...350.0, step: 2.5)
                    .accentColor(.blue)

                HStack(spacing: 6) {
                    Button("11kW") { selectedPowerKW = 11.0; saveState() }
                    Button("22kW") { selectedPowerKW = 22.0; saveState() }
                    Button("150kW") { selectedPowerKW = 150.0; saveState() }
                    Button("165kW") { selectedPowerKW = 165.0; saveState() }
                }
                .buttonStyle(.bordered)
                .font(.system(size: 10))
            }

            Toggle("Ladeverluste einrechnen (~10%)", isOn: $includeLosses)
                .font(.caption2)

            Divider()

            HStack {
                Text("Berechnete Ladezeit:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(calculateChargingTime())
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    // MARK: - 6. Leistungsarten
    private var powerTypesView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Leistungsdreieck (Wirk-, Schein- & Blindleistung)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("U (Volt):").font(.caption2)
                    TextField("Spannung U", text: $triangleU)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
                GridRow {
                    Text("I (Ampere):").font(.caption2)
                    TextField("Strom I", text: $triangleI)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
                GridRow {
                    Text("cos φ:").font(.caption2)
                    TextField("0.0 bis 1.0", text: $triangleCosPhi)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
            }

            Button("Leistungsdreieck berechnen") {
                let u = Double(triangleU.replacingOccurrences(of: ",", with: "."))
                let i = Double(triangleI.replacingOccurrences(of: ",", with: "."))
                let pf = Double(triangleCosPhi.replacingOccurrences(of: ",", with: "."))
                triangleResult = ElektroCalculator.calculatePowerTriangle(voltageU: u, currentI: i, cosPhi: pf)
                saveState()
            }
            .buttonStyle(.borderedProminent)

            if let tri = triangleResult {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Wirkleistung P: \(String(format: "%.2f", tri.activePowerW)) W")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                    Text("Scheinleistung S: \(String(format: "%.2f", tri.apparentPowerVA)) VA")
                        .font(.system(size: 13, design: .monospaced))
                    Text("Blindleistung Q: \(String(format: "%.2f", tri.reactivePowerVar)) var")
                        .font(.system(size: 13, design: .monospaced))
                }
            }

            Divider()

            Text("Nutz- & Verlustleistung / Wirkungsgrad")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.blue)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("Zugeführt P_zu (W):").font(.caption2)
                    TextField("Eingang W", text: $pZuInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
                GridRow {
                    Text("Nutz P_ab (W):").font(.caption2)
                    TextField("Ausgang W", text: $pAbInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
                GridRow {
                    Text("Verlust P_V (W):").font(.caption2)
                    TextField("Optional", text: $pVerlustInput)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                }
            }

            Button("Nutz- & Verlustleistung berechnen") {
                let pZu = Double(pZuInput.replacingOccurrences(of: ",", with: "."))
                let pAb = Double(pAbInput.replacingOccurrences(of: ",", with: "."))
                let pV = Double(pVerlustInput.replacingOccurrences(of: ",", with: "."))
                efficiencyResult = ElektroCalculator.calculateUsefulAndLossPower(inputPowerW: pZu, usefulPowerW: pAb, lossPowerW: pV)
                saveState()
            }
            .buttonStyle(.bordered)

            if let eff = efficiencyResult {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nutzleistung P_ab: \(String(format: "%.2f", eff.usefulPowerW)) W")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                    Text("Verlustleistung P_V: \(String(format: "%.2f", eff.lossPowerW)) W")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.orange)
                    Text("Wirkungsgrad η: \(String(format: "%.1f", eff.efficiencyPercent)) %")
                        .font(.system(size: 13, design: .monospaced))
                }
            }
        }
        .padding(10)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(8)
        .padding(.horizontal, 8)
    }

    private func calculateChargingTime() -> String {
        let capacity = Double(batteryCapacityInput.replacingOccurrences(of: ",", with: ".")) ?? 0
        let startSoC = Double(startSoCInput.replacingOccurrences(of: ",", with: ".")) ?? 0
        let targetSoC = Double(targetSoCInput.replacingOccurrences(of: ",", with: ".")) ?? 0

        guard capacity > 0, targetSoC > startSoC, selectedPowerKW > 0 else {
            return "Ungültig"
        }

        var totalSeconds: Double = 0
        let step = 1.0
        var currentSoC = startSoC

        while currentSoC < targetSoC {
            let nextSoC = min(currentSoC + step, targetSoC)
            let segmentPercent = nextSoC - currentSoC
            let energySegmentKW = capacity * (segmentPercent / 100.0)

            var currentPower = selectedPowerKW
            if selectedPowerKW > 50.0 {
                if currentSoC >= 90.0 {
                    currentPower = min(currentPower, 25.0)
                } else if currentSoC >= 80.0 {
                    currentPower = min(currentPower, 50.0)
                }
            }

            let effectivePower = includeLosses ? currentPower / 1.10 : currentPower
            let hoursForSegment = energySegmentKW / effectivePower
            totalSeconds += hoursForSegment * 3600

            currentSoC = nextSoC
        }

        if totalSeconds < 60 {
            return String(format: "%.0f s", totalSeconds)
        } else if totalSeconds < 3600 {
            let m = Int(totalSeconds) / 60
            let s = Int(totalSeconds) % 60
            return "\(m) min \(s) s"
        } else {
            let h = Int(totalSeconds) / 3600
            let m = (Int(totalSeconds) % 3600) / 60
            return "\(h) h \(m) min"
        }
    }

    private func saveState() {
        let state = ElektroWorkspaceState(
            subTab: subTab,
            inputU: inputU, inputI: inputI, inputR: inputR, inputP: inputP,
            inputVoltage: inputVoltage, inputCurrent: inputCurrent, inputLength: inputLength, inputCrossSection: inputCrossSection,
            inputLoadW: inputLoadW, inputBatV: inputBatV, inputBatAh: inputBatAh,
            ring1: ring1, ring2: ring2, multiplier: multiplier, tolerance: tolerance,
            r1Text: r1Text, r2Text: r2Text,
            batteryCapacityInput: batteryCapacityInput, startSoCInput: startSoCInput, targetSoCInput: targetSoCInput,
            selectedPowerKW: selectedPowerKW, includeLosses: includeLosses,
            triangleU: triangleU, triangleI: triangleI, triangleCosPhi: triangleCosPhi,
            pZuInput: pZuInput, pAbInput: pAbInput, pVerlustInput: pVerlustInput
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: Self.stateKey)
        }
    }

    private func loadState() {
        guard let data = UserDefaults.standard.data(forKey: Self.stateKey),
              let state = try? JSONDecoder().decode(ElektroWorkspaceState.self, from: data) else { return }
        subTab = state.subTab
        inputU = state.inputU; inputI = state.inputI; inputR = state.inputR; inputP = state.inputP
        inputVoltage = state.inputVoltage; inputCurrent = state.inputCurrent; inputLength = state.inputLength; inputCrossSection = state.inputCrossSection
        inputLoadW = state.inputLoadW; inputBatV = state.inputBatV; inputBatAh = state.inputBatAh
        ring1 = state.ring1; ring2 = state.ring2; multiplier = state.multiplier; tolerance = state.tolerance
        r1Text = state.r1Text; r2Text = state.r2Text
        batteryCapacityInput = state.batteryCapacityInput; startSoCInput = state.startSoCInput; targetSoCInput = state.targetSoCInput
        selectedPowerKW = state.selectedPowerKW; includeLosses = state.includeLosses
        triangleU = state.triangleU; triangleI = state.triangleI; triangleCosPhi = state.triangleCosPhi
        pZuInput = state.pZuInput; pAbInput = state.pAbInput; pVerlustInput = state.pVerlustInput
    }
}
