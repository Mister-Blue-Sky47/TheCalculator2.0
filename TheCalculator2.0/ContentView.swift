import SwiftUI

enum CalculatorMode: String, CaseIterable, Identifiable {
    case basic = "BASIC"
    case scientific = "SCIENTIFIC"
    case units = "EINHEITEN"
    case subnet = "SUBNET (v4)"
    case ipv6 = "IPv6"
    case diag = "DIAGNOSE"
    case elektro = "ELEKTRO"
    case hexBin = "BASE/HEX"
<<<<<<< Updated upstream
=======
    case psu = "NETZTEIL (PC)"
    case itOverlays = "IT-Overlays"
    case rpnStats = "RPN & STATS"
    case sokoban = "Sokoban Mini-Game"
    case volleyball = "Volleyball"
>>>>>>> Stashed changes
    
    var id: String { self.rawValue }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case proDark = "Pro Dark"
    case cyberPurple = "Cyber Purple"
    case classicApple = "Classic Apple"
    case matrixGreen = "Matrix Green"
    
    var id: String { self.rawValue }
    
    var digitButtonColor: Color {
        switch self {
        case .proDark: return Color(UIColor.darkGray)
        case .cyberPurple: return Color(UIColor.systemPurple).opacity(0.8)
        case .classicApple: return Color(UIColor.systemGray)
        case .matrixGreen: return Color(UIColor.systemGreen).opacity(0.2)
        }
    }
    
    var operatorButtonColor: Color {
        switch self {
        case .proDark, .classicApple: return .orange
        case .cyberPurple: return .purple
        case .matrixGreen: return .green
        }
    }
}

struct HistoryItem: Identifiable {
    let id = UUID()
    let expression: String
    let result: String
}

struct PhysicsConstant: Identifiable {
    let id = UUID()
    let name: String
    let symbol: String
    let value: Double
    let unit: String
}

struct ContentView: View {
    @State private var selectedMode: CalculatorMode = .basic
    @State private var currentTheme: AppTheme = .matrixGreen
    
    @State private var displayValue: String = "0"
    @State private var formulaDisplay: String = ""
    @State private var formulaExpression: String = ""
    @State private var isTypingNewNumber: Bool = true
    @State private var hasEvaluatedResult: Bool = false
    
    @State private var useOrderOfOperations: Bool = true
    @State private var useRadDegrees: Bool = false
    
    @State private var memoryValue: Double = 0.0
    @State private var hasMemory: Bool = false
    
    // Sheets
    @State private var history: [HistoryItem] = []
    @State private var showHistorySheet: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showConstantsSheet: Bool = false
    
    // Dice State
    @State private var selectedDiceSides: Int = 6
    
    @State private var showNerdFact: Bool = false
    @State private var currentFact: String = ""
    
    let nerdFacts = [
        "42 ist die Antwort auf die Frage nach dem Leben, dem Universum und dem ganzen Rest.",
        "In ASCII entspricht 42 dem Sternchen (*).",
        "42 ist die Summe der ersten 6 geraden Zahlen: 2 + 4 + 6 + 8 + 10 + 12."
    ]
    
    let physicsConstants: [PhysicsConstant] = [
        PhysicsConstant(name: "Lichtgeschwindigkeit", symbol: "c", value: 299792458, unit: "m/s"),
        PhysicsConstant(name: "Gravitationskonstante", symbol: "G", value: 6.67430e-11, unit: "m³/(kg·s²)"),
        PhysicsConstant(name: "Planck-Wirkungsquantum", symbol: "h", value: 6.62607015e-34, unit: "J·s"),
        PhysicsConstant(name: "Elementarladung", symbol: "e", value: 1.602176634e-19, unit: "C"),
        PhysicsConstant(name: "Avogadro-Konstante", symbol: "N_A", value: 6.02214076e23, unit: "mol⁻¹"),
        PhysicsConstant(name: "Boltzmann-Konstante", symbol: "k_B", value: 1.380649e-23, unit: "J/K"),
        PhysicsConstant(name: "Euler'sche Zahl", symbol: "e", value: Double(M_E), unit: "Zahl"),
        PhysicsConstant(name: "Kreiszahl", symbol: "π", value: Double.pi, unit: "Zahl")
    ]

    var body: some View {
        VStack(spacing: 4) {
            
            // 1. HEADER
            HStack(spacing: 4) {
                Picker("Modus", selection: $selectedMode) {
                    ForEach(CalculatorMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(UIColor.tertiarySystemBackground))
                .cornerRadius(8)
                .fixedSize()
                
                Button(action: { showHistorySheet = true }) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 14, weight: .bold))
                        .padding(6)
                        .background(Color(UIColor.tertiarySystemBackground))
                        .foregroundColor(currentTheme == .matrixGreen ? .green : .blue)
                        .cornerRadius(8)
                }
                
                Button(action: { showSettingsSheet = true }) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 14, weight: .bold))
                        .padding(6)
                        .background(Color(UIColor.tertiarySystemBackground))
                        .foregroundColor(.gray)
                        .cornerRadius(8)
                }
                
                Spacer(minLength: 4)
                
                if selectedMode == .basic || selectedMode == .scientific {
                    Toggle(isOn: $useOrderOfOperations) {
                        Text(useOrderOfOperations ? "Math" : "Tisch")
                            .font(.caption2)
                            .fontWeight(.bold)
                    }
                    .toggleStyle(.button)
                    .tint(currentTheme.operatorButtonColor)
                }
                
                if selectedMode == .scientific {
                    Picker("Winkel", selection: $useRadDegrees) {
                        Text("DEG").tag(false)
                        Text("RAD").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 85)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 2)
            
            // 2. DAS ECHTE 4-ZEILIGE PRO-DISPLAY (Visuell klar strukturiert)
            VStack(alignment: .trailing, spacing: 3) {
                // Zeile 1: Modus & System-Status
                HStack {
                    Text("SYS: READY")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                    Spacer()
                    Text("MODE: \(selectedMode.rawValue)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.secondary)
                    if selectedMode == .scientific {
                        Text("• \(useRadDegrees ? "RAD" : "DEG")")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.orange)
                    }
                }
                
                // Zeile 2: Formelanzeige
                Text(formulaDisplay.isEmpty ? " " : formulaDisplay)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.gray)
                    .lineLimit(1)
                
                // Zeile 3: Register / Speicher / Status Info
                HStack {
                    if hasMemory {
                        Text("MEM: \(formatResult(memoryValue))")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.orange)
                    }
                    Spacer()
                    if displayValue == "42" || displayValue == "42,0" || displayValue == "42.0" {
                        Text("(Ultimate Answer)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.purple)
                    }
                }
                
                // Zeile 4: Großer Haupt-Ausgabewert
                Text(displayValue)
                    .font(.system(size: 32, weight: .bold, design: .monospaced))
                    .minimumScaleFactor(0.35)
                    .lineLimit(1)
                    .foregroundColor(currentTheme == .matrixGreen ? .green : .primary)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(UIColor.secondarySystemBackground))
            .cornerRadius(10)
            .padding(.horizontal, 8)
            
            // 3. DYNAMISCHER INHALT
            Group {
                switch selectedMode {
                case .basic:
                    basicCalculatorGrid
                case .scientific:
                    scientificCalculatorGrid
                case .units:
                    UnitConverterView().dismissKeyboardOnTap()
                case .subnet:
                    SubnetView().dismissKeyboardOnTap()
                case .ipv6:
                    IPv6View().dismissKeyboardOnTap()
                case .diag:
                    NetworkDiagnosticView().dismissKeyboardOnTap()
                case .elektro:
                    ElektroView().dismissKeyboardOnTap()
                case .hexBin:
                    hexBinView.dismissKeyboardOnTap()
                }
            }
            .frame(maxHeight: .infinity)
        }
        .alert(isPresented: $showNerdFact) {
            Alert(title: Text("42 – Die Antwort auf ALLES"), message: Text(currentFact), dismissButton: .default(Text("OK")))
        }
        .sheet(isPresented: $showHistorySheet) {
            historySheetView
        }
        .sheet(isPresented: $showSettingsSheet) {
            settingsSheetView
        }
        .sheet(isPresented: $showConstantsSheet) {
            constantsSheetView
        }
    }
    
    // MARK: - Constants Sheet
    private var constantsSheetView: some View {
        NavigationView {
            List(physicsConstants) { item in
                Button(action: {
                    let valStr = String(item.value)
                    appendDigit(valStr)
                    showConstantsSheet = false
                }) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.body)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)
                            Text("\(item.symbol) = \(item.value) \(item.unit)")
                                .font(.caption)
                                .fontDesign(.monospaced)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                            .foregroundColor(.blue)
                    }
                }
            }
            .navigationTitle("Naturkonstanten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fertig") { showConstantsSheet = false }
                }
            }
        }
    }
    
    // MARK: - Settings / Theme Sheet
    private var settingsSheetView: some View {
        NavigationView {
            Form {
                Section(header: Text("Design & Theme")) {
                    Picker("Farb-Stimmung", selection: $currentTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                    .pickerStyle(.menu)
                }
                
                Section(header: Text("Würfel-Einstellungen")) {
                    Picker("Würfel-Seiten", selection: $selectedDiceSides) {
                        Text("d6 (6-seitig)").tag(6)
                        Text("d10 (10-seitig)").tag(10)
                        Text("d20 (20-seitig)").tag(20)
                        Text("d100 (100-seitig)").tag(100)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section(header: Text("Über TheCalculator 2.0")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("2.0 (Build 2026.11)")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Entwickler")
                        Spacer()
                        Text("maKI Edition / Steffen")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Einstellungen & Themes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fertig") { showSettingsSheet = false }
                }
            }
        }
    }
    
    // MARK: - History Sheet
    private var historySheetView: some View {
        NavigationView {
            List {
                if history.isEmpty {
                    Text("Noch keine Berechnungen im Verlauf")
                        .foregroundColor(.secondary)
                        .italic()
                } else {
                    ForEach(history.reversed()) { item in
                        Button(action: {
                            displayValue = item.result
                            formulaExpression = item.result
                            formulaDisplay = "\(item.expression) ="
                            showHistorySheet = false
                        }) {
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(item.expression)
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                Text("= \(item.result)")
                                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                                    .foregroundColor(.primary)
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .onDelete(perform: deleteHistoryItem)
                }
            }
            .navigationTitle("Rechenverlauf (Tape)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !history.isEmpty {
                        Button("Löschen") { history.removeAll() }
                            .foregroundColor(.red)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fertig") { showHistorySheet = false }
                }
            }
        }
    }
    
    private func deleteHistoryItem(at offsets: IndexSet) {
        let reversedIndices = offsets.map { history.count - 1 - $0 }
        for index in reversedIndices {
            history.remove(at: index)
        }
    }
    
    // MARK: - Basic Tastatur Grid (Inkl. KLAMMER ( & SWAP)
    private var basicCalculatorGrid: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                calcButton("MC", color: Color(UIColor.systemGray4), textColor: .primary) { memoryClear() }
                calcButton("MR", color: Color(UIColor.systemGray4), textColor: .primary) { memoryRecall() }
                calcButton("M+", color: Color(UIColor.systemGray4), textColor: .primary) { memoryAdd() }
                calcButton("M-", color: Color(UIColor.systemGray4), textColor: .primary) { memorySub() }
            }
            HStack(spacing: 4) {
                calcButton("C", color: Color(UIColor.systemRed)) { clear() }
                calcButton("(", color: Color(UIColor.systemGray2)) { appendSymbol("(") }
                calcButton(")", color: Color(UIColor.systemGray2)) { appendSymbol(")") }
                calcButton("%", color: Color(UIColor.systemGray2)) { applySmartPercentage() }
            }
            HStack(spacing: 4) {
                calcButton("7", color: currentTheme.digitButtonColor) { appendDigit("7") }
                calcButton("8", color: currentTheme.digitButtonColor) { appendDigit("8") }
                calcButton("9", color: currentTheme.digitButtonColor) { appendDigit("9") }
                calcButton("÷", color: currentTheme.operatorButtonColor) { appendSymbol("÷") }
            }
            HStack(spacing: 4) {
                calcButton("4", color: currentTheme.digitButtonColor) { appendDigit("4") }
                calcButton("5", color: currentTheme.digitButtonColor) { appendDigit("5") }
                calcButton("6", color: currentTheme.digitButtonColor) { appendDigit("6") }
                calcButton("×", color: currentTheme.operatorButtonColor) { appendSymbol("×") }
            }
            HStack(spacing: 4) {
                calcButton("1", color: currentTheme.digitButtonColor) { appendDigit("1") }
                calcButton("2", color: currentTheme.digitButtonColor) { appendDigit("2") }
                calcButton("3", color: currentTheme.digitButtonColor) { appendDigit("3") }
                calcButton("-", color: currentTheme.operatorButtonColor) { appendSymbol("-") }
            }
            HStack(spacing: 4) {
                calcButton("0", color: currentTheme.digitButtonColor) { appendDigit("0") }
                calcButton(",", color: currentTheme.digitButtonColor) { appendComma() }
                calcButton("DEL", color: Color(UIColor.systemRed)) { deleteLastChar() }
                calcButton("+", color: currentTheme.operatorButtonColor) { appendSymbol("+") }
            }
            
            GeometryReader { geo in
                HStack(spacing: 4) {
                    calcButton("SWAP", color: .indigo) { swapOperands() }
                        .frame(width: (geo.size.width - 8) * 0.20)
                    
                    calcButton("42", color: .purple) { trigger42Fact() }
                        .frame(width: (geo.size.width - 8) * 0.20)
                    
                    calcButton("=", color: currentTheme.operatorButtonColor) { calculateResult() }
                        .frame(width: (geo.size.width - 8) * 0.60)
                }
            }
            .frame(height: 42)
        }
        .padding(.horizontal, 8)
    }
    
    // MARK: - Scientific Tastatur Grid (INHALTE ERHALTEN!)
    private var scientificCalculatorGrid: some View {
        VStack(spacing: 4) {
            VStack(spacing: 3) {
                HStack(spacing: 3) {
                    squareScientificButton("sin") { applyScientificFunc("sin") }
                    squareScientificButton("cos") { applyScientificFunc("cos") }
                    squareScientificButton("tan") { applyScientificFunc("tan") }
                    squareScientificButton("asin") { applyScientificFunc("asin") }
                    squareScientificButton("acos") { applyScientificFunc("acos") }
                }
                HStack(spacing: 3) {
                    squareScientificButton("atan") { applyScientificFunc("atan") }
                    squareScientificButton("x²") { applyScientificFunc("square") }
                    squareScientificButton("xʸ") { appendSymbol("^") }
                    squareScientificButton("√") { applyScientificFunc("sqrt") }
                    squareScientificButton("n!") { applyScientificFunc("factorial") }
                }
                HStack(spacing: 3) {
                    squareScientificButton("ln") { applyScientificFunc("ln") }
                    squareScientificButton("log") { applyScientificFunc("log10") }
                    squareScientificButton("e") { appendDigit(String(M_E)) }
                    squareScientificButton("π") { appendDigit(String(Double.pi)) }
                    squareScientificButton("CONST") { showConstantsSheet = true }
                }
                HStack(spacing: 3) {
                    squareScientificButton("rnd") { generateRandomFloat() }
                    squareScientificButton("🎲d\(selectedDiceSides)") { generateDiceRoll() }
                    squareScientificButton("Rnd100") { generateRandomInt100() }
                    squareScientificButton("mod") { appendSymbol("mod") }
                    squareScientificButton("1/x") { applyReciprocal() }
                }
            }
            .padding(.horizontal, 8)
            
            basicCalculatorGrid
        }
    }
    
    private func squareScientificButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            hideKeyboard()
            action()
        }) {
            Text(label)
                .font(.system(size: 11, weight: .bold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(UIColor.systemIndigo))
                .foregroundColor(.white)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Base / Hex View
    private var hexBinView: some View {
        VStack(spacing: 4) {
            ScrollView {
                VStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Bitweise Logik-Operationen").font(.caption).fontWeight(.bold).foregroundColor(.blue)
                        HStack(spacing: 4) {
                            calcButton("AND", color: Color(UIColor.systemBlue)) { applyBitwiseOp("&") }
                            calcButton("OR", color: Color(UIColor.systemBlue)) { applyBitwiseOp("|") }
                            calcButton("XOR", color: Color(UIColor.systemBlue)) { applyBitwiseOp("^") }
                            calcButton("NOT", color: Color(UIColor.systemBlue)) { applyBitwiseNot() }
                            calcButton("<<", color: Color(UIColor.systemBlue)) { applyBitwiseOp("<<") }
                            calcButton(">>", color: Color(UIColor.systemBlue)) { applyBitwiseOp(">>") }
                        }
                        .frame(height: 32)
                    }
                    .padding(8)
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(8)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Basen & ASCII").font(.caption).fontWeight(.bold).foregroundColor(.blue)
                        
                        let cleanText = displayValue.replacingOccurrences(of: ",", with: ".")
                        if let val = Double(cleanText), val <= Double(Int64.max) && val >= Double(Int64.min) {
                            let intVal = Int64(val)
                            let res = BaseCalculator.convert(value: intVal)
                            Text("DEC: \(res.dec)").font(.system(size: 13, design: .monospaced))
                            Text("HEX: \(res.hex)").font(.system(size: 13, design: .monospaced))
                            Text("BIN: \(res.bin)").font(.system(size: 13, design: .monospaced))
                            if intVal >= 32 && intVal <= 126, let unicode = UnicodeScalar(Int(intVal)) {
                                Text("ASCII: '\(Character(unicode))'").font(.system(size: 13, design: .monospaced)).foregroundColor(.green).fontWeight(.bold)
                            } else {
                                Text("ASCII: (Nicht druckbar)").font(.caption2).foregroundColor(.secondary)
                            }
                        } else {
                            Text("Bereichsüberschreitung (Overflow)").font(.caption).foregroundColor(.red).bold()
                            Text("Wert zu groß für Int64-Konvertierung").font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(8)
                }
                .padding(.horizontal, 8)
            }
            
            HStack(spacing: 3) {
                calcButton("A", color: Color(UIColor.systemPurple)) { appendDigit("A") }
                calcButton("B", color: Color(UIColor.systemPurple)) { appendDigit("B") }
                calcButton("C", color: Color(UIColor.systemPurple)) { appendDigit("C") }
                calcButton("D", color: Color(UIColor.systemPurple)) { appendDigit("D") }
                calcButton("E", color: Color(UIColor.systemPurple)) { appendDigit("E") }
                calcButton("F", color: Color(UIColor.systemPurple)) { appendDigit("F") }
            }
            .frame(height: 32)
            .padding(.horizontal, 8)
            
            basicCalculatorGrid
        }
    }
    
    // MARK: - Button Generator
    private func calcButton(_ label: String, color: Color = .blue, textColor: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: {
            hideKeyboard()
            action()
        }) {
            Text(label)
                .font(.system(size: 13, weight: .bold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(color)
                .foregroundColor(textColor)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - MATH & RANDOM HELPER
    private func generateRandomFloat() {
        let rndVal = Double.random(in: 0.0...1.0)
        let formatted = formatResult(rndVal)
        displayValue = formatted
        formulaExpression = formatted
        isTypingNewNumber = true
    }
    
    private func generateDiceRoll() {
        let roll = Int.random(in: 1...selectedDiceSides)
        displayValue = String(roll)
        formulaExpression = String(roll)
        isTypingNewNumber = true
    }
    
    private func generateRandomInt100() {
        let roll = Int.random(in: 1...100)
        displayValue = String(roll)
        formulaExpression = String(roll)
        isTypingNewNumber = true
    }
    
    private func applyReciprocal() {
        guard let val = Double(displayValue.replacingOccurrences(of: ",", with: ".")), val != 0 else {
            displayValue = "Division durch 0"
            isTypingNewNumber = true
            return
        }
        let res = 1.0 / val
        displayValue = formatResult(res)
        formulaDisplay = "1/(\(formatResult(val))) ="
        formulaExpression = formatResult(res)
        hasEvaluatedResult = true
        isTypingNewNumber = true
    }
    
    // MARK: - SWAP OPERANDS LOGIK
    private func swapOperands() {
        let tokens = formulaExpression.components(separatedBy: " ").filter { !$0.isEmpty }
        if tokens.count == 3 {
            let left = tokens[0]
            let op = tokens[1]
            let right = tokens[2]
            
            formulaExpression = "\(right) \(op) \(left)"
            formulaDisplay = formulaExpression
            displayValue = right
        }
    }
    
    // MARK: - EINGABELOGIK
    private func appendDigit(_ digit: String) {
        if hasEvaluatedResult {
            displayValue = digit
            formulaExpression = digit
            hasEvaluatedResult = false
            isTypingNewNumber = false
        } else if isTypingNewNumber {
            displayValue = digit
            formulaExpression += digit
            isTypingNewNumber = false
        } else {
            if displayValue == "0" {
                displayValue = digit
                formulaExpression = String(formulaExpression.dropLast()) + digit
            } else {
                displayValue += digit
                formulaExpression += digit
            }
        }
        formulaDisplay = formulaExpression
    }
    
    private func appendSymbol(_ symbol: String) {
        if hasEvaluatedResult {
            formulaExpression = displayValue + " " + symbol + " "
            hasEvaluatedResult = false
        } else {
            if formulaExpression.hasSuffix(" ") {
                formulaExpression = String(formulaExpression.dropLast(2)) + symbol + " "
            } else {
                formulaExpression += " " + symbol + " "
            }
        }
        formulaDisplay = formulaExpression
        isTypingNewNumber = true
    }
    
    private func appendComma() {
        if hasEvaluatedResult {
            displayValue = "0,"
            formulaExpression = "0."
            hasEvaluatedResult = false
            isTypingNewNumber = false
        } else if isTypingNewNumber {
            displayValue = "0,"
            formulaExpression += "0."
            isTypingNewNumber = false
        } else if !displayValue.contains(",") {
            displayValue += ","
            formulaExpression += "."
        }
        formulaDisplay = formulaExpression
    }
    
    private func deleteLastChar() {
        if !displayValue.isEmpty && displayValue != "0" {
            displayValue.removeLast()
            if displayValue.isEmpty { displayValue = "0" }
        }
        if !formulaExpression.isEmpty {
            formulaExpression.removeLast()
        }
        formulaDisplay = formulaExpression
    }
    
    private func clear() {
        displayValue = "0"
        formulaDisplay = ""
        formulaExpression = ""
        isTypingNewNumber = true
        hasEvaluatedResult = false
    }
    
    private func trigger42Fact() {
        currentFact = nerdFacts.randomElement() ?? nerdFacts[0]
        showNerdFact = true
    }
    
    private func applySmartPercentage() {
        guard let current = Double(displayValue.replacingOccurrences(of: ",", with: ".")) else { return }
        
        if useOrderOfOperations {
            let pct = current / 100.0
            displayValue = formatResult(pct)
            
            var components = formulaExpression.components(separatedBy: " ").filter { !$0.isEmpty }
            if !components.isEmpty {
                components[components.count - 1] = formatResult(pct).replacingOccurrences(of: ",", with: ".")
                formulaExpression = components.joined(separator: " ")
            } else {
                formulaExpression = formatResult(pct).replacingOccurrences(of: ",", with: ".")
            }
            formulaDisplay = formulaExpression
        } else {
            let cleanExpr = formulaExpression.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
            let tokens = cleanExpr.components(separatedBy: " ").filter { !$0.isEmpty }
            
            if tokens.count >= 2, let baseVal = Double(tokens[0]) {
                let res = baseVal * (current / 100.0)
                displayValue = formatResult(res)
                formulaDisplay = "\(formatResult(baseVal)) × \(formatResult(current))% ="
                formulaExpression = formatResult(res)
                hasEvaluatedResult = true
                history.append(HistoryItem(expression: "\(formatResult(baseVal)) × \(formatResult(current))%", result: formatResult(res)))
            } else {
                let pct = current / 100.0
                displayValue = formatResult(pct)
                formulaExpression = formatResult(pct).replacingOccurrences(of: ",", with: ".")
                formulaDisplay = formulaExpression
            }
        }
    }
    
    private func applyBitwiseOp(_ op: String) {
        appendSymbol(op)
    }
    
    private func applyBitwiseNot() {
        guard let val = Int64(displayValue.replacingOccurrences(of: ",", with: ".")) else { return }
        displayValue = String(~val)
    }
    
    // MARK: - EVALUATOR
    private func calculateResult() {
        let cleanExpr = formulaExpression.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        
        if cleanExpr.contains("/ 0") || cleanExpr.contains("÷ 0") {
            displayValue = "Division durch 0 nicht möglich"
            isTypingNewNumber = true
            hasEvaluatedResult = true
            return
        }
        
        if containsHexOrBitwise(cleanExpr) {
            if let hexResult = evaluateBitwiseExpression(cleanExpr) {
                let resStr = String(hexResult)
                displayValue = resStr
                formulaDisplay = "\(formulaExpression) ="
                history.append(HistoryItem(expression: formulaExpression, result: resStr))
                formulaExpression = resStr
            } else {
                displayValue = "Syntaxfehler"
            }
            hasEvaluatedResult = true
            isTypingNewNumber = true
            return
        }
        
        let result: Double?
        if useOrderOfOperations {
            result = evaluateMathExpression(cleanExpr)
        } else {
            result = evaluateSequentialExpression(cleanExpr)
        }
        
        if let res = result {
            if res.isInfinite || res.isNaN {
                displayValue = "Ungültiger Wert"
            } else {
                let formattedRes = formatResult(res)
                displayValue = formattedRes
                formulaDisplay = "\(formulaExpression) ="
                history.append(HistoryItem(expression: formulaExpression, result: formattedRes))
                formulaExpression = formattedRes
            }
            hasEvaluatedResult = true
            isTypingNewNumber = true
        } else {
            displayValue = "Syntaxfehler"
            hasEvaluatedResult = true
            isTypingNewNumber = true
        }
    }
    
    private func containsHexOrBitwise(_ expr: String) -> Bool {
        let bitwiseOps = ["&", "|", "^", "<<", ">>"]
        let hexChars = ["A", "B", "C", "D", "E", "F"]
        return bitwiseOps.contains(where: { expr.contains($0) }) || hexChars.contains(where: { expr.contains($0) })
    }
    
    private func evaluateBitwiseExpression(_ expr: String) -> Int64? {
        let tokens = expr.components(separatedBy: " ").filter { !$0.isEmpty }
        if tokens.count == 3 {
            let op = tokens[1]
            guard let val1 = Int64(tokens[0], radix: 16) ?? Int64(tokens[0]),
                  let val2 = Int64(tokens[2], radix: 16) ?? Int64(tokens[2]) else { return nil }
            
            switch op {
            case "&": return val1 & val2
            case "|": return val1 | val2
            case "^": return val1 ^ val2
            case "<<": return val1 << min(val2, 63)
            case ">>": return val1 >> min(val2, 63)
            default: break
            }
        } else if tokens.count == 1, let val = Int64(tokens[0], radix: 16) ?? Int64(tokens[0]) {
            return val
        }
        return nil
    }

    private func evaluateMathExpression(_ expr: String) -> Double? {
        var clean = expr.replacingOccurrences(of: "=", with: "").trimmingCharacters(in: .whitespaces)
        
        while clean.hasPrefix("×") || clean.hasPrefix("÷") || clean.hasPrefix("*") || clean.hasPrefix("/") || clean.hasPrefix("%") {
            clean = String(clean.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        
        guard !clean.isEmpty else { return nil }
        
        if containsHexOrBitwise(clean) {
            if let bitRes = evaluateBitwiseExpression(clean) {
                return Double(bitRes)
            }
            return nil
        }
        
        let tokens = clean.components(separatedBy: " ").filter { !$0.isEmpty }
        if tokens.count == 3 && tokens[1] == "^" {
            if let a = Double(tokens[0]), let b = Double(tokens[2]) {
                return pow(a, b)
            }
        }
        
        if clean.contains("mod") || clean.contains("%") {
            let modSymbol = clean.contains("mod") ? "mod" : "%"
            let parts = clean.components(separatedBy: " \(modSymbol) ")
            if parts.count == 2 {
                if let leftVal = evaluateMathExpression(parts[0]), let rightVal = evaluateMathExpression(parts[1]), rightVal != 0 {
                    return fmod(leftVal, rightVal)
                }
                return nil
            }
        }

        let formatted = clean
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            
        let doubleExpr = formatted.components(separatedBy: " ")
        if doubleExpr.contains("") || formatted.contains("**") || formatted.contains("//") || formatted.contains("++") {
            return nil
        }

        let parsedExpr = NSExpression(format: formatted)
        if let result = parsedExpr.expressionValue(with: nil, context: nil) as? NSNumber {
            return result.doubleValue
        }
        
        return nil
    }
    
    private func evaluateSequentialExpression(_ expr: String) -> Double? {
        var clean = expr.replacingOccurrences(of: "=", with: "").trimmingCharacters(in: .whitespaces)
        
        while let rangeOfOpen = clean.range(of: "("), let rangeOfClose = clean.range(of: ")") {
            let innerExpr = String(clean[rangeOfOpen.upperBound..<rangeOfClose.lowerBound])
            if let innerResult = evaluateSequentialExpression(innerExpr) {
                clean.replaceSubrange(rangeOfOpen.lowerBound...rangeOfClose.upperBound, with: "\(innerResult)")
            } else {
                break
            }
        }
        
        let tokens = clean.components(separatedBy: " ").filter { !$0.isEmpty }
        guard var runningResult = Double(tokens.first ?? "") else { return nil }
        
        var idx = 1
        while idx < tokens.count - 1 {
            let op = tokens[idx]
            guard let nextVal = Double(tokens[idx + 1]) else { break }
            
            switch op {
            case "+": runningResult += nextVal
            case "-": runningResult -= nextVal
            case "×", "*": runningResult *= nextVal
            case "÷", "/":
                if nextVal == 0 { return nil }
                runningResult /= nextVal
            case "^": runningResult = pow(runningResult, nextVal)
            case "mod", "%":
                if nextVal == 0 { return nil }
                runningResult = fmod(runningResult, nextVal)
            default: break
            }
            idx += 2
        }
        return runningResult
    }
    
    private func applyScientificFunc(_ function: String) {
        guard let val = Double(displayValue.replacingOccurrences(of: ",", with: ".")) else { return }
        var res: Double = 0.0
        
        let angleMultiplier = useRadDegrees ? 1.0 : (.pi / 180.0)
        let invAngleMultiplier = useRadDegrees ? 1.0 : (180.0 / .pi)
        
        switch function {
        case "sin": res = sin(val * angleMultiplier)
        case "cos": res = cos(val * angleMultiplier)
        case "tan": res = tan(val * angleMultiplier)
        case "asin":
            guard val >= -1.0 && val <= 1.0 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = asin(val) * invAngleMultiplier
        case "acos":
            guard val >= -1.0 && val <= 1.0 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = acos(val) * invAngleMultiplier
        case "atan": res = atan(val) * invAngleMultiplier
        case "sqrt":
            guard val >= 0 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = sqrt(val)
        case "square": res = val * val
        case "ln":
            guard val > 0 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = log(val)
        case "log10":
            guard val > 0 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = log10(val)
        case "factorial":
            guard val >= 0 && val <= 170 else { displayValue = "Ungültiger Wert"; isTypingNewNumber = true; return }
            res = factorial(Int(val))
        default: break
        }
        
        let exprStr = "\(function)(\(formatResult(val)))"
        formulaDisplay = "\(exprStr) ="
        let resStr = formatResult(res)
        displayValue = resStr
        formulaExpression = resStr
        history.append(HistoryItem(expression: exprStr, result: resStr))
        hasEvaluatedResult = true
        isTypingNewNumber = true
    }
    
    private func factorial(_ n: Int) -> Double {
        guard n >= 0 else { return 0 }
        if n == 0 || n == 1 { return 1 }
        var fact: Double = 1
        for i in 2...min(n, 170) { fact *= Double(i) }
        return fact
    }
    
    private func memoryClear() { memoryValue = 0.0; hasMemory = false }
    private func memoryRecall() { displayValue = formatResult(memoryValue); isTypingNewNumber = true }
    private func memoryAdd() {
        if let val = Double(displayValue.replacingOccurrences(of: ",", with: ".")) {
            memoryValue += val; hasMemory = true; isTypingNewNumber = true
        }
    }
    private func memorySub() {
        if let val = Double(displayValue.replacingOccurrences(of: ",", with: ".")) {
            memoryValue -= val; hasMemory = true; isTypingNewNumber = true
        }
    }
    
    private func formatResult(_ val: Double) -> String {
        if val.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", val)
        } else {
            return String(format: "%.4f", val).replacingOccurrences(of: ".", with: ",")
        }
    }
    
    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
