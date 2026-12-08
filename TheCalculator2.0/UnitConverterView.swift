//
//  UnitConverterView.swift
//  TheCalculator2.0
//
//  Created by Steffen Beier on 16.11.26.
//

import SwiftUI

struct UnitConverterView: View {
    private static let stateKey = "UnitConverterView.workspaceState.v1"

    @State private var inputValue: String = "1"
    @State private var selectedCategory: String = "Zeit"
    @State private var sourceUnit: String = "Nanosekunde (ns)"
    @State private var targetUnit: String = "Jahr (a, 365,25 d)"
    @FocusState private var isInputFocused: Bool

    @State private var isUpdatingRates: Bool = false
    @State private var updateMessage: String? = nil
    @State private var ratesRevision: Int = 0
    @State private var rateStatusText: String = UnitCalculator.lastRateUpdateText

    private let categories = ["Zeit", "Länge", "Gewicht", "Temperatur", "Datenrate", "Speicher", "Währung"]

    var convertedValue: String {
        let _ = ratesRevision
        guard let val = Double(inputValue.replacingOccurrences(of: ",", with: ".")) else { return "0" }

        if selectedCategory == "Zeit" {
            return convertTime(val: val, from: sourceUnit, to: targetUnit)
        }

        switch selectedCategory {
        case "Länge":
            return UnitCalculator.convertLength(val: val, from: sourceUnit, to: targetUnit)
        case "Gewicht":
            return UnitCalculator.convertMass(val: val, from: sourceUnit, to: targetUnit)
        case "Temperatur":
            return UnitCalculator.convertTemperature(val: val, from: sourceUnit, to: targetUnit)
        case "Datenrate":
            return UnitCalculator.convertDataRate(val: val, from: sourceUnit, to: targetUnit)
        case "Speicher":
            return UnitCalculator.convertStorage(val: val, from: sourceUnit, to: targetUnit)
        case "Währung":
            return UnitCalculator.convertCurrency(val: val, from: sourceUnit, to: targetUnit)
        default:
            return "0"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 1. Kategorie-Auswahl
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kategorie auswählen:")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)

                    Picker("Kategorie", selection: $selectedCategory) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onChange(of: selectedCategory) { _, _ in
                        isInputFocused = false
                        resetUnitsForCategory()
                        saveState()
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                if selectedCategory == "Währung" {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Button(action: fetchLiveExchangeRates) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.clockwise.circle.fill")
                                    Text(isUpdatingRates ? "Lade Kurse..." : "Tagesaktuelle Kurse laden")
                                }
                                .font(.caption)
                                .fontWeight(.semibold)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue.opacity(0.15))
                            .foregroundColor(.blue)
                            .disabled(isUpdatingRates)

                            if let msg = updateMessage {
                                Text(msg)
                                    .font(.caption2)
                                    .foregroundColor(msg.contains("Fehler") ? .orange : .green)
                            }
                            Spacer()
                        }

                        Text(rateStatusText)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(12)
                }

                // 2. Wert-Eingabe
                VStack(alignment: .leading, spacing: 6) {
                    Text("Wert eingeben:")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)

                    TextField("Wert", text: $inputValue)
                        .keyboardType(.decimalPad)
                        .focused($isInputFocused)
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: inputValue) { _, _ in saveState() }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                // 3. Von / Nach Einheiten
                VStack(alignment: .leading, spacing: 12) {
                    Text("Einheiten")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Von:")
                            .font(.caption2)
                            .bold()
                            .foregroundColor(.secondary)

                        Picker("Von", selection: $sourceUnit) {
                            ForEach(availableUnits(), id: \.self) { unit in
                                Text(unit).tag(unit)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(Color(UIColor.systemBackground))
                        .cornerRadius(8)
                        .onChange(of: sourceUnit) { _, _ in saveState() }
                    }

                    HStack {
                        Spacer()
                        Button(action: {
                            let temp = sourceUnit
                            sourceUnit = targetUnit
                            targetUnit = temp
                            saveState()
                        }) {
                            Label("Einheiten tauschen", systemImage: "arrow.up.arrow.down.circle.fill")
                                .font(.caption)
                                .fontWeight(.bold)
                        }
                        .buttonStyle(.bordered)
                        .tint(.orange)
                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nach:")
                            .font(.caption2)
                            .bold()
                            .foregroundColor(.secondary)

                        Picker("Nach", selection: $targetUnit) {
                            ForEach(availableUnits(), id: \.self) { unit in
                                Text(unit).tag(unit)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(Color(UIColor.systemBackground))
                        .cornerRadius(8)
                        .onChange(of: targetUnit) { _, _ in saveState() }
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                // 4. Ergebnis-Box
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ergebnis:")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)

                    HStack {
                        Text(convertedValue)
                            .font(.system(size: 22, weight: .bold, design: .monospaced))
                            .foregroundColor(.orange)
                            .minimumScaleFactor(0.45)
                            .lineLimit(1)

                        Spacer()

                        Text(targetUnit)
                            .font(.subheadline)
                            .bold()
                            .foregroundColor(.primary)
                            .lineLimit(1)
                    }
                    .padding(12)
                    .background(Color(UIColor.systemBackground))
                    .cornerRadius(8)
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                Spacer(minLength: 0)
            }
            .padding(.horizontal)
            .padding(.top, 4)
        }
        .onAppear { loadState() }
        .onDisappear { saveState() }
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

    // MARK: - Zeit-Umrechnung (Basis: Sekunden)
    private func convertTime(val: Double, from: String, to: String) -> String {
        let factorsToSeconds: [String: Double] = [
            "Nanosekunde (ns)": 1e-9,
            "Mikrosekunde (µs)": 1e-6,
            "Millisekunde (ms)": 1e-3,
            "Sekunde (s)": 1.0,
            "Minute (min)": 60.0,
            "Stunde (h)": 3600.0,
            "Tag (d)": 86_400.0,
            "Woche (w)": 604_800.0,
            "Jahr (a, 365 d)": 31_536_000.0,
            "Jahr (a, 365,25 d)": 31_557_600.0
        ]
        guard let fFrom = factorsToSeconds[from], let fTo = factorsToSeconds[to], fTo > 0 else {
            return "0"
        }
        let result = (val * fFrom) / fTo
        if result == 0 { return "0" }
        if abs(result) < 1e-5 || abs(result) >= 1e9 {
            return String(format: "%.6e", result).replacingOccurrences(of: ".", with: ",")
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "de_DE")
        formatter.maximumFractionDigits = 8
        return formatter.string(from: NSNumber(value: result)) ?? "\(result)"
    }

    private func resetUnitsForCategory() {
        let units = availableUnits()
        if let first = units.first, let second = units.dropFirst().first {
            sourceUnit = first
            targetUnit = second
        }
    }

    private func availableUnits() -> [String] {
        switch selectedCategory {
        case "Zeit":
            return [
                "Nanosekunde (ns)",
                "Mikrosekunde (µs)",
                "Millisekunde (ms)",
                "Sekunde (s)",
                "Minute (min)",
                "Stunde (h)",
                "Tag (d)",
                "Woche (w)",
                "Jahr (a, 365 d)",
                "Jahr (a, 365,25 d)"
            ]
        case "Länge":
            return ["Millimeter (mm)", "Zentimeter (cm)", "Dezimeter (dm)", "Meter (m)", "Kilometer (km)", "Zoll / Inch (in)", "Fuß / Feet (ft)", "Yard (yd)", "Meilen (mi)", "Seemeile (nmi)"]
        case "Gewicht":
            return ["Milligramm (mg)", "Gramm (g)", "Kilogramm (kg)", "Tonne (t)", "Unze (oz)", "Pfund (lb)"]
        case "Temperatur":
            return ["Grad Celsius (°C)", "Grad Fahrenheit (°F)", "Kelvin (K)"]
        case "Datenrate":
            return ["Bit/s (bps)", "Kbit/s (Kbps)", "Mbit/s (Mbps)", "Gbit/s (Gbps)", "Tbit/s (Tbps)", "Megabyte/s (MB/s)", "Gigabyte/s (GB/s)"]
        case "Speicher":
            return ["Bit (bit)", "Byte (B)", "Kilobyte (KB)", "Megabyte (MB)", "Gigabyte (GB)", "Terabyte (TB)", "Petabyte (PB)", "Kibibyte (KiB)", "Mebibyte (MiB)", "Gibibyte (GiB)", "Tebibyte (TiB)"]
        case "Währung":
            return ["EUR (€)", "USD ($)", "GBP (£)", "CHF (Fr.)", "CNY (¥ - China)", "JPY (¥ - Japan)", "PLN (zł)", "CZK (Kč)", "DKK (kr.)", "DEM (DM - historisch)", "DDR (Mark der DDR - historisch)"]
        default:
            return []
        }
    }

    private func fetchLiveExchangeRates() {
        isUpdatingRates = true
        updateMessage = nil
        UnitCalculator.updateLiveRates { success in
            isUpdatingRates = false
            rateStatusText = UnitCalculator.lastRateUpdateText
            if success {
                ratesRevision += 1
                updateMessage = "Kurse aktualisiert"
            } else {
                updateMessage = "Fehler – Fallback aktiv"
            }
        }
    }

    private func saveState() {
        let dict: [String: String] = [
            "inputValue": inputValue,
            "selectedCategory": selectedCategory,
            "sourceUnit": sourceUnit,
            "targetUnit": targetUnit
        ]
        UserDefaults.standard.set(dict, forKey: Self.stateKey)
    }

    private func loadState() {
        guard let dict = UserDefaults.standard.dictionary(forKey: Self.stateKey) as? [String: String] else { return }
        if let v = dict["inputValue"] { inputValue = v }
        if let c = dict["selectedCategory"], categories.contains(c) { selectedCategory = c }
        if let s = dict["sourceUnit"], availableUnits().contains(s) { sourceUnit = s }
        if let t = dict["targetUnit"], availableUnits().contains(t) { targetUnit = t }
    }
}
