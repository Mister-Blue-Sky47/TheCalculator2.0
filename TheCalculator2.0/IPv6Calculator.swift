import Foundation

struct IPv6Calculator {

    struct IPv6SubnetBlock: Identifiable {
        let id = UUID()
        let label: String
        let prefixNotation: String
        let compressedPrefix: String
    }

    struct IPv6Result {
        let expandedAddress: String
        let compressedAddress: String
        let prefixLength: Int
        let networkPrefix: String
        let compressedNetworkPrefix: String
        let totalSubnetsPrefix64: String
        let addressType: String
    }

    /// Baut eine eingegebene IPv6-Adresse voll aus (8 Blöcke à 4 Hex-Stellen) und ermittelt Präfix-Details
    static func calculate(address: String, prefix: Int) -> IPv6Result? {
        let cleanAddress = address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanAddress.isEmpty, prefix >= 0, prefix <= 128 else { return nil }

        guard let blocks = parseToBlocks(cleanAddress) else { return nil }
        let expanded = blocks.map { String(format: "%04x", $0) }.joined(separator: ":")
        let compressed = compressBlocks(blocks)

        let netBlocks = maskBlocks(blocks, prefixLength: prefix)
        let networkPrefix = netBlocks.map { String(format: "%04x", $0) }.joined(separator: ":") + "/\(prefix)"
        let compressedNetworkPrefix = "\(compressBlocks(netBlocks))/\(prefix)"

        let subnets64Count: String
        if prefix <= 64 {
            let diff = 64 - prefix
            if diff == 0 {
                subnets64Count = "1 (Standard /64-Netz)"
            } else if diff <= 53 {
                let count = UInt64(1) << UInt64(diff)
                let formatter = NumberFormatter()
                formatter.numberStyle = .decimal
                formatter.locale = Locale(identifier: "de_DE")
                subnets64Count = formatter.string(from: NSNumber(value: count)) ?? "\(count)"
            } else {
                subnets64Count = "2^\(diff)"
            }
        } else {
            subnets64Count = "Subnetz kleiner als /64"
        }

        return IPv6Result(
            expandedAddress: expanded,
            compressedAddress: compressed,
            prefixLength: prefix,
            networkPrefix: networkPrefix,
            compressedNetworkPrefix: compressedNetworkPrefix,
            totalSubnetsPrefix64: subnets64Count,
            addressType: classifyAddress(blocks)
        )
    }

    /// Teilt ein Basispräfix (z. B. 2001:db8:4a00::/48) in N gleich große Teilnetze auf (Aufgabe 3)
    static func splitPrefix(address: String, basePrefix: Int, desiredSubnets: Int, maxPreview: Int = 16) -> (blocks: [IPv6SubnetBlock], newPrefix: Int, error: String?) {
        guard let rawBlocks = parseToBlocks(address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()),
              basePrefix >= 1, basePrefix <= 126 else {
            return ([], basePrefix, "Ungültige IPv6-Adresse oder Basispräfix.")
        }
        guard desiredSubnets >= 2 else {
            return ([], basePrefix, "Mindestens 2 Teilnetze erforderlich.")
        }

        var extraBits = 0
        while (1 << extraBits) < desiredSubnets {
            extraBits += 1
        }
        let targetPrefix = basePrefix + extraBits
        guard targetPrefix <= 128 else {
            return ([], basePrefix, "Nicht genug Bits für \(desiredSubnets) Subnetze.")
        }

        let baseNet = maskBlocks(rawBlocks, prefixLength: basePrefix)
        let totalPossible = 1 << extraBits
        let previewCount = min(totalPossible, maxPreview)
        var results: [IPv6SubnetBlock] = []

        for idx in 0..<previewCount {
            var subBlocks = baseNet
            // Setze die extraBits an Position [basePrefix ..< targetPrefix]
            for bitOffset in 0..<extraBits {
                let bitVal = (idx >> (extraBits - 1 - bitOffset)) & 1
                if bitVal == 1 {
                    let globalBit = basePrefix + bitOffset
                    let blockIdx = globalBit / 16
                    let bitInBlock = 15 - (globalBit % 16)
                    subBlocks[blockIdx] |= UInt16(1 << bitInBlock)
                }
            }
            let fullStr = subBlocks.map { String(format: "%04x", $0) }.joined(separator: ":") + "/\(targetPrefix)"
            let compStr = "\(compressBlocks(subBlocks))/\(targetPrefix)"
            results.append(IPv6SubnetBlock(label: "Block \(idx + 1)", prefixNotation: fullStr, compressedPrefix: compStr))
        }

        return (results, targetPrefix, nil)
    }

    // MARK: - Interne Helfer (RFC 5952 konform)

    private static func parseToBlocks(_ ip: String) -> [UInt16]? {
        let doubleColonParts = ip.components(separatedBy: "::")
        guard doubleColonParts.count <= 2 else { return nil }

        if doubleColonParts.count == 2 {
            let leftStrs = doubleColonParts[0].isEmpty ? [] : doubleColonParts[0].split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            let rightStrs = doubleColonParts[1].isEmpty ? [] : doubleColonParts[1].split(separator: ":", omittingEmptySubsequences: false).map(String.init)

            let missing = 8 - (leftStrs.count + rightStrs.count)
            guard missing >= 1 else { return nil }

            let allStrs = leftStrs + Array(repeating: "0", count: missing) + rightStrs
            return parseHexArray(allStrs)
        } else {
            let parts = ip.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 8 else { return nil }
            return parseHexArray(parts)
        }
    }

    private static func parseHexArray(_ parts: [String]) -> [UInt16]? {
        guard parts.count == 8 else { return nil }
        var result: [UInt16] = []
        for part in parts {
            guard !part.isEmpty, part.count <= 4, let val = UInt16(part, radix: 16) else { return nil }
            result.append(val)
        }
        return result
    }

    private static func maskBlocks(_ blocks: [UInt16], prefixLength: Int) -> [UInt16] {
        var masked = blocks
        for i in 0..<8 {
            let blockStartBit = i * 16
            if prefixLength <= blockStartBit {
                masked[i] = 0
            } else if prefixLength < blockStartBit + 16 {
                let keepBits = prefixLength - blockStartBit
                let mask: UInt16 = 0xFFFF << (16 - keepBits)
                masked[i] &= mask
            }
        }
        return masked
    }

    private static func compressBlocks(_ blocks: [UInt16]) -> String {
        // Längste zusammenhängende Sequenz von 0-Blöcken finden (mindestens 2 Blöcke nach RFC 5952)
        var bestStart = -1
        var bestLen = 0
        var curStart = -1
        var curLen = 0

        for i in 0..<8 {
            if blocks[i] == 0 {
                if curStart == -1 { curStart = i }
                curLen += 1
                if curLen > bestLen {
                    bestLen = curLen
                    bestStart = curStart
                }
            } else {
                curStart = -1
                curLen = 0
            }
        }

        if bestLen >= 2 {
            let left = blocks[0..<bestStart].map { String($0, radix: 16) }.joined(separator: ":")
            let right = blocks[(bestStart + bestLen)..<8].map { String($0, radix: 16) }.joined(separator: ":")
            return "\(left)::\(right)"
        } else {
            return blocks.map { String($0, radix: 16) }.joined(separator: ":")
        }
    }

    private static func classifyAddress(_ blocks: [UInt16]) -> String {
        if blocks == [0, 0, 0, 0, 0, 0, 0, 1] { return "Loopback (::1)" }
        if blocks == [0, 0, 0, 0, 0, 0, 0, 0] { return "Unspezifiziert (::)" }
        if (blocks[0] & 0xFFC0) == 0xFE80 { return "Link-Local Unicast (fe80::/10)" }
        if (blocks[0] & 0xFE00) == 0xFC00 { return "Unique Local Address / ULA (fc00::/7)" }
        if (blocks[0] & 0xFF00) == 0xFF00 { return "Multicast (ff00::/8)" }
        if blocks[0] == 0x2001 && blocks[1] == 0x0DB8 { return "Dokumentations-Präfix (RFC 3849)" }
        if (blocks[0] & 0xE000) == 0x2000 { return "Global Unicast (2000::/3)" }
        return "Reservierter / Sonstiger Bereich"
    }
}
