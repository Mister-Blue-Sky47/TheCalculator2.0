import Foundation

// MARK: - Subnetz Ergebnis-Struktur
struct SubnetResult: Identifiable, Codable {
    let id: UUID
    let name: String
    let networkAddress: String
    let netmask: String
    let wildcard: String
    let broadcastAddress: String
    let firstHost: String
    let lastHost: String
    let totalHosts: Int
    let usableHosts: Int
    let cidr: Int

    init(
        id: UUID = UUID(),
        name: String,
        networkAddress: String,
        netmask: String,
        wildcard: String,
        broadcastAddress: String,
        firstHost: String,
        lastHost: String,
        totalHosts: Int,
        usableHosts: Int,
        cidr: Int
    ) {
        self.id = id
        self.name = name
        self.networkAddress = networkAddress
        self.netmask = netmask
        self.wildcard = wildcard
        self.broadcastAddress = broadcastAddress
        self.firstHost = firstHost
        self.lastHost = lastHost
        self.totalHosts = totalHosts
        self.usableHosts = usableHosts
        self.cidr = cidr
    }
}

struct VLSMPlanOutcome {
    let baseNetworkCIDR: String
    let baseRange: String
    let totalAvailableAddresses: Int
    let usedAddresses: Int
    let remainingAddresses: Int
    let subnets: [SubnetResult]
    let errorMessage: String?
}

struct OverlapCheckItem: Identifiable, Codable {
    let id: UUID
    let label: String
    let cidrNotation: String

    init(id: UUID = UUID(), label: String, cidrNotation: String) {
        self.id = id
        self.label = label
        self.cidrNotation = cidrNotation
    }
}

// MARK: - Subnetz, FLSM, VLSM & Troubleshooting Logik
class SubnetCalculator {

    static func ipToUInt32(_ ip: String) -> UInt32? {
        let parts = ip.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var octets: [UInt32] = []
        for part in parts {
            guard !part.isEmpty, let val = UInt32(part), val <= 255 else { return nil }
            octets.append(val)
        }
        return (octets[0] << 24) | (octets[1] << 16) | (octets[2] << 8) | octets[3]
    }

    static func uint32ToIP(_ ipInt: UInt32) -> String {
        return "\(ipInt >> 24 & 255).\(ipInt >> 16 & 255).\(ipInt >> 8 & 255).\(ipInt & 255)"
    }

    static func maskForCIDR(_ cidr: Int) -> UInt32 {
        guard cidr > 0 else { return 0 }
        guard cidr < 32 else { return 0xFFFF_FFFF }
        return 0xFFFF_FFFF << (32 - cidr)
    }

    // Berechnet einzelnes Subnetz aus IP und CIDR (/0 bis /32)
    static func calculateSubnet(ipStr: String, cidr: Int, name: String = "Netzwerk") -> SubnetResult? {
        guard let ipInt = ipToUInt32(ipStr), cidr >= 0 && cidr <= 32 else { return nil }

        let maskInt = maskForCIDR(cidr)
        let wildcardInt = ~maskInt
        let networkInt = ipInt & maskInt
        let broadcastInt = networkInt | wildcardInt

        let totalAddresses64 = UInt64(1) << UInt64(32 - cidr)
        let totalHosts = totalAddresses64 > UInt64(Int.max) ? Int.max : Int(totalAddresses64)
        let usableHosts: Int
        if cidr == 32 {
            usableHosts = 1
        } else if cidr == 31 {
            usableHosts = 2 // RFC 3021 Punkt-zu-Punkt
        } else {
            usableHosts = max(0, totalHosts - 2)
        }

        let firstHostInt = (cidr >= 31) ? networkInt : networkInt + 1
        let lastHostInt = (cidr >= 31) ? broadcastInt : broadcastInt - 1

        return SubnetResult(
            name: name,
            networkAddress: uint32ToIP(networkInt),
            netmask: uint32ToIP(maskInt),
            wildcard: uint32ToIP(wildcardInt),
            broadcastAddress: uint32ToIP(broadcastInt),
            firstHost: uint32ToIP(firstHostInt),
            lastHost: uint32ToIP(lastHostInt),
            totalHosts: totalHosts,
            usableHosts: usableHosts,
            cidr: cidr
        )
    }

    // MARK: - FLSM: Gleichmäßige Netzaufteilung (Aufgabe 1)
    static func calculateFLSM(baseIP: String, baseCIDR: Int, desiredSubnets: Int) -> (subnets: [SubnetResult], error: String?) {
        guard let rawIP = ipToUInt32(baseIP), baseCIDR >= 0, baseCIDR <= 30 else {
            return ([], "Ungültige Basis-IP oder ungültiges Präfix.")
        }
        guard desiredSubnets >= 2 else {
            return ([], "Mindestens 2 Teilnetze erforderlich.")
        }

        var extraBits = 0
        while (1 << extraBits) < desiredSubnets {
            extraBits += 1
        }

        let newCIDR = baseCIDR + extraBits
        guard newCIDR <= 30 else {
            return ([], "Für \(desiredSubnets) Subnetze werden +\(extraBits) Netzbits benötigt (/\(newCIDR)) – zu wenig Hostbits im /\(baseCIDR)-Netz.")
        }

        let baseMask = maskForCIDR(baseCIDR)
        let baseNetwork = rawIP & baseMask
        let blockSize = UInt32(1) << UInt32(32 - newCIDR)
        let actualSubnetCount = 1 << extraBits

        var results: [SubnetResult] = []
        for idx in 0..<actualSubnetCount {
            let subNetInt = baseNetwork + UInt32(idx) * blockSize
            if let res = calculateSubnet(ipStr: uint32ToIP(subNetInt), cidr: newCIDR, name: "Subnetz \(idx + 1)") {
                results.append(res)
            }
        }
        return (results, nil)
    }

    // MARK: - VLSM: Streng geprüfte bedarfsgerechte Aufteilung (Aufgabe 2)
    static func calculateVLSM(baseIP: String, baseCIDR: Int, requirements: [(name: String, hosts: Int)]) -> VLSMPlanOutcome {
        guard let rawIPInt = ipToUInt32(baseIP), baseCIDR >= 1 && baseCIDR <= 30 else {
            return VLSMPlanOutcome(
                baseNetworkCIDR: "-",
                baseRange: "-",
                totalAvailableAddresses: 0,
                usedAddresses: 0,
                remainingAddresses: 0,
                subnets: [],
                errorMessage: "Ungültige Basis-IP-Adresse oder unzulässiges Präfix (erlaubt: /1 bis /30)."
            )
        }

        // Basis-Netz exakt auf seine Netz-ID und Broadcast-Obergrenze festnageln!
        let baseMask = maskForCIDR(baseCIDR)
        let baseNetworkInt = rawIPInt & baseMask
        let baseBroadcastInt = baseNetworkInt | (~baseMask)
        let baseTotalUInt64 = UInt64(1) << UInt64(32 - baseCIDR)
        let baseTotalInt = Int(min(baseTotalUInt64, UInt64(Int.max)))
        let baseCIDRLabel = "\(uint32ToIP(baseNetworkInt))/\(baseCIDR)"
        let baseRangeLabel = "\(uint32ToIP(baseNetworkInt)) – \(uint32ToIP(baseBroadcastInt))"

        guard !requirements.isEmpty else {
            return VLSMPlanOutcome(
                baseNetworkCIDR: baseCIDRLabel,
                baseRange: baseRangeLabel,
                totalAvailableAddresses: baseTotalInt,
                usedAddresses: 0,
                remainingAddresses: baseTotalInt,
                subnets: [],
                errorMessage: nil
            )
        }

        // Nach Host-Bedarf absteigend sortieren (VLSM-Grundregel)
        let sortedReqs = requirements.sorted { $0.hosts > $1.hosts }
        var cursor64 = UInt64(baseNetworkInt)
        let limit64 = UInt64(baseBroadcastInt)
        var results: [SubnetResult] = []
        var usedSum = 0

        for req in sortedReqs {
            guard req.hosts > 0 else {
                return VLSMPlanOutcome(
                    baseNetworkCIDR: baseCIDRLabel,
                    baseRange: baseRangeLabel,
                    totalAvailableAddresses: baseTotalInt,
                    usedAddresses: usedSum,
                    remainingAddresses: max(0, baseTotalInt - usedSum),
                    subnets: results,
                    errorMessage: "Ungültiger Host-Bedarf (\(req.hosts)) für '\(req.name)'."
                )
            }

            // Benötigte Hostbits (+2 für Netz-ID und Broadcast)
            let neededAddresses = UInt64(req.hosts) + 2
            var hostBits = 2
            while (UInt64(1) << UInt64(hostBits)) < neededAddresses {
                hostBits += 1
            }

            let reqCIDR = 32 - hostBits
            guard reqCIDR >= baseCIDR else {
                return VLSMPlanOutcome(
                    baseNetworkCIDR: baseCIDRLabel,
                    baseRange: baseRangeLabel,
                    totalAvailableAddresses: baseTotalInt,
                    usedAddresses: usedSum,
                    remainingAddresses: max(0, baseTotalInt - usedSum),
                    subnets: results,
                    errorMessage: "Teilnetz '\(req.name)' (\(req.hosts) Hosts $\rightarrow$ /\(reqCIDR)) ist größer als das gesamte Basisnetz \(baseCIDRLabel)!"
                )
            }

            let blockSize64 = UInt64(1) << UInt64(hostBits)
            // Blockgrenze ausrichten (Alignment auf Vielfaches der Blockgröße)
            let alignedStart64 = ((cursor64 + blockSize64 - 1) / blockSize64) * blockSize64
            let blockEnd64 = alignedStart64 + blockSize64 - 1

            // Prüfen, ob unzulässige Bits außerhalb des Basisnetzes berührt würden
            guard blockEnd64 <= limit64 else {
                return VLSMPlanOutcome(
                    baseNetworkCIDR: baseCIDRLabel,
                    baseRange: baseRangeLabel,
                    totalAvailableAddresses: baseTotalInt,
                    usedAddresses: usedSum,
                    remainingAddresses: max(0, baseTotalInt - usedSum),
                    subnets: results,
                    errorMessage: "Adressraum-Überlauf bei '\(req.name)' (\(req.hosts) Hosts): Benötigt Block bis \(uint32ToIP(UInt32(min(blockEnd64, UInt64(UInt32.max))))), aber \(baseCIDRLabel) endet bei \(uint32ToIP(baseBroadcastInt))!"
                )
            }

            if let res = calculateSubnet(ipStr: uint32ToIP(UInt32(alignedStart64)), cidr: reqCIDR, name: req.name) {
                results.append(res)
                usedSum += res.totalHosts
                cursor64 = blockEnd64 + 1
            }
        }

        return VLSMPlanOutcome(
            baseNetworkCIDR: baseCIDRLabel,
            baseRange: baseRangeLabel,
            totalAvailableAddresses: baseTotalInt,
            usedAddresses: usedSum,
            remainingAddresses: max(0, baseTotalInt - usedSum),
            subnets: results,
            errorMessage: nil
        )
    }

    // MARK: - Subnetz-Zugehörigkeit & Überlappungsprüfung (Aufgabe 4 / 255.0)
    static func isIP(_ ipStr: String, insideSubnet subnetCIDR: String) -> Bool? {
        let parts = subnetCIDR.split(separator: "/")
        guard parts.count == 2,
              let ipVal = ipToUInt32(ipStr),
              let netIP = ipToUInt32(String(parts[0])),
              let cidr = Int(parts[1]), cidr >= 0, cidr <= 32 else { return nil }
        let mask = maskForCIDR(cidr)
        return (ipVal & mask) == (netIP & mask)
    }

    static func checkOverlaps(entries: [OverlapCheckItem]) -> [String] {
        struct ParsedNet {
            let label: String
            let cidrText: String
            let start: UInt32
            let end: UInt32
            let isAligned: Bool
        }

        var parsed: [ParsedNet] = []
        var warnings: [String] = []

        for entry in entries {
            let parts = entry.cidrNotation.trimmingCharacters(in: .whitespaces).split(separator: "/")
            guard parts.count == 2,
                  let ipVal = ipToUInt32(String(parts[0])),
                  let cidr = Int(parts[1]), cidr >= 0, cidr <= 32 else {
                warnings.append("⚠️ Ungültiges Format bei '\(entry.label)': \(entry.cidrNotation)")
                continue
            }
            let mask = maskForCIDR(cidr)
            let netStart = ipVal & mask
            let netEnd = netStart | (~mask)
            let aligned = (ipVal == netStart)
            if !aligned {
                warnings.append("⚠️ '\(entry.label)' (\(entry.cidrNotation)) ist keine saubere Netz-ID (korrekt wäre \(uint32ToIP(netStart))/\(cidr)).")
            }
            parsed.append(ParsedNet(label: entry.label, cidrText: entry.cidrNotation, start: netStart, end: netEnd, isAligned: aligned))
        }

        for i in 0..<parsed.count {
            for j in (i + 1)..<parsed.count {
                let a = parsed[i]
                let b = parsed[j]
                if a.start <= b.end && b.start <= a.end {
                    warnings.append("🚨 Überlappung: '\(a.label)' (\(a.cidrText)) und '\(b.label)' (\(b.cidrText)) überschneiden sich im Adressbereich!")
                }
            }
        }
        return warnings
    }

    // MARK: - Dokumentation & Export (Markdown, CSV, JSON, Cisco-IOS)
    static func exportSubnets(_ subnets: [SubnetResult], title: String, format: ExportFormat) -> String {
        switch format {
        case .txt:
            var lines = ["=== \(title) ==="]
            for s in subnets {
                lines.append("\(s.name): \(s.networkAddress)/\(s.cidr) | Maske: \(s.netmask) | Bereich: \(s.firstHost) - \(s.lastHost) | Broadcast: \(s.broadcastAddress) | Hosts: \(s.usableHosts)")
            }
            return lines.joined(separator: "\n")

        case .csv:
            var lines = ["Name;Netz-ID;CIDR;Subnetzmaske;Wildcard;Erster Host;Letzter Host;Broadcast;Nutzbare Hosts"]
            for s in subnets {
                lines.append("\"\(s.name)\";\"\(s.networkAddress)\";\"/\(s.cidr)\";\"\(s.netmask)\";\"\(s.wildcard)\";\"\(s.firstHost)\";\"\(s.lastHost)\";\"\(s.broadcastAddress)\";\"\(s.usableHosts)\"")
            }
            return lines.joined(separator: "\n")

        case .json:
            if let data = try? JSONEncoder().encode(subnets),
               let str = String(data: data, encoding: .utf8) {
                return str
            }
            return "[]"

        case .markdown:
            var lines = [
                "### \(title)",
                "",
                "| Teilnetz | Netz-ID | Subnetzmaske | Nutzbarer Hostbereich | Broadcast | Hosts |",
                "| --- | --- | --- | --- | --- | --- |"
            ]
            for s in subnets {
                lines.append("| \(s.name) | `\(s.networkAddress)/\(s.cidr)` | `\(s.netmask)` | `\(s.firstHost)` – `\(s.lastHost)` | `\(s.broadcastAddress)` | \(s.usableHosts) |")
            }
            return lines.joined(separator: "\n")
        }
    }

    static func generateCiscoConfig(subnets: [SubnetResult]) -> String {
        var lines = ["! Cisco IOS Interface-Konfiguration (generiert mit TheCalculator 2.0)"]
        for (idx, s) in subnets.enumerated() {
            lines.append("interface GigabitEthernet0/\(idx)")
            lines.append(" description \(s.name)")
            lines.append(" ip address \(s.firstHost) \(s.netmask)")
            lines.append(" no shutdown")
            lines.append("!")
        }
        return lines.joined(separator: "\n")
    }
}
