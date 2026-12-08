import XCTest
@testable import TheCalculator2_0

final class CalculatorTests: XCTestCase {

    func testBase64AndHashes() {
        let encoded = BaseCalculator.encodeBase64("maKI")
        XCTAssertEqual(encoded, "bWFLSQ==")
        XCTAssertEqual(BaseCalculator.decodeBase64(encoded), "maKI")
        XCTAssertNil(BaseCalculator.decodeBase64("%%%ungültig%%%"))

        let sha256abc = BaseCalculator.hash("abc", algorithm: .sha256)
        XCTAssertTrue(sha256abc.hasPrefix("ba7816bf8f01cfea414140de5dae2223"))

        let md5abc = BaseCalculator.hash("abc", algorithm: .md5)
        XCTAssertEqual(md5abc, "900150983cd24fb0d6963f7d28e17f72")
    }

    func testNetworkDiagnosticMACAndPorts() {
        let raspi = NetworkDiagnosticCalculator.lookupMAC("70:81:05:AA:BB:CC")
        XCTAssertTrue(raspi.isValid)
        XCTAssertEqual(raspi.vendor, "Raspberry Pi Trading Ltd")

        let randomMAC = NetworkDiagnosticCalculator.lookupMAC("02:00:00:11:22:33")
        XCTAssertTrue(randomMAC.isValid)
        XCTAssertTrue(randomMAC.vendor.contains("Private / Zufällige MAC"))

        let invalidMAC = NetworkDiagnosticCalculator.lookupMAC("12:34")
        XCTAssertFalse(invalidMAC.isValid)

        XCTAssertTrue(NetworkDiagnosticCalculator.standardPorts.contains { $0.port == 443 && $0.name == "HTTPS" })
    }

    func testBausteinAScientific() {
        XCTAssertEqual(ScientificCalculator.log2Value(8), 3.0)
        XCTAssertNil(ScientificCalculator.log2Value(0))
        XCTAssertEqual(ScientificCalculator.expValue(0), 1.0)
        XCTAssertEqual(ScientificCalculator.deltaPercent(from: 100, to: 125), 25.0)
        XCTAssertNil(ScientificCalculator.deltaPercent(from: 0, to: 50))
    }

    func testBausteinCRPNAndStats() {
        var s = RPNStatsCalculator.push(10, onto: [])
        s = RPNStatsCalculator.push(5, onto: s)
        let diff = RPNStatsCalculator.applyBinary("-", on: s)
        XCTAssertNil(diff.error)
        XCTAssertEqual(diff.stack.first, 5.0)

        let swapped = RPNStatsCalculator.swapTopTwo(in: [1, 2, 3])
        XCTAssertEqual(swapped, [2, 1, 3])

        let summary = RPNStatsCalculator.summarize(samples: [2, 4, 6])
        XCTAssertEqual(summary?.mean, 4.0)
        XCTAssertEqual(summary?.sum, 12.0)
    }

    // Regressionstest gegen den 0,424 x 5000 = 2.120.000 Komma-Bug
    func testDecimalMultiplicationRegression() {
        let product = 0.424 * 5000.0
        XCTAssertEqual(product, 2120.0, accuracy: 1e-6)
    }

    // Übungsblatt Aufgabe 1 (FLSM) & Aufgabe 2 (VLSM)
    func testFLSMAndVLSMFromExerciseSheet() {
        let flsm = SubnetCalculator.calculateFLSM(baseIP: "192.168.10.0", baseCIDR: 24, desiredSubnets: 4)
        XCTAssertNil(flsm.error)
        XCTAssertEqual(flsm.subnets.count, 4)
        XCTAssertEqual(flsm.subnets[0].cidr, 26)
        XCTAssertEqual(flsm.subnets[0].usableHosts, 62)
        XCTAssertEqual(flsm.subnets[3].networkAddress, "192.168.10.192")

        let vlsm = SubnetCalculator.calculateVLSM(
            baseIP: "172.16.32.0",
            baseCIDR: 22,
            requirements: [("A", 400), ("B", 120), ("C", 25), ("D", 2)]
        )
        XCTAssertNil(vlsm.errorMessage)
        XCTAssertEqual(vlsm.subnets.count, 4)
        XCTAssertEqual(vlsm.subnets[0].networkAddress, "172.16.32.0")
        XCTAssertEqual(vlsm.subnets[0].cidr, 23)
        XCTAssertEqual(vlsm.subnets[1].networkAddress, "172.16.34.0")
        XCTAssertEqual(vlsm.subnets[1].cidr, 25)
        XCTAssertEqual(vlsm.subnets[2].networkAddress, "172.16.34.128")
        XCTAssertEqual(vlsm.subnets[2].cidr, 27)
        XCTAssertEqual(vlsm.subnets[3].networkAddress, "172.16.34.160")
        XCTAssertEqual(vlsm.subnets[3].cidr, 30)

        // Überlauf-Check: 400 Hosts dürfen in ein /24-Netz NICHT hineinpassen
        let overflow = SubnetCalculator.calculateVLSM(baseIP: "192.168.1.0", baseCIDR: 24, requirements: [("ZuGroß", 400)])
        XCTAssertNotNil(overflow.errorMessage)
    }

    // Übungsblatt Aufgabe 3 (IPv6) & Aufgabe 4 (Überlappungsprüfung)
    func testIPv6AndOverlapCheck() {
        let ipv6 = IPv6Calculator.calculate(address: "2001:db8:4a00::", prefix: 48)
        XCTAssertEqual(ipv6?.totalSubnetsPrefix64, "65.536")
        XCTAssertEqual(ipv6?.compressedAddress, "2001:db8:4a00::")

        let split = IPv6Calculator.splitPrefix(address: "2001:db8:4a00::", basePrefix: 48, desiredSubnets: 16)
        XCTAssertNil(split.error)
        XCTAssertEqual(split.newPrefix, 52)
        XCTAssertEqual(split.blocks[1].compressedPrefix, "2001:db8:4a10::/52")

        let warnings = SubnetCalculator.checkOverlaps(entries: [
            OverlapCheckItem(label: "Netz 1", cidrNotation: "10.50.16.0/23"),
            OverlapCheckItem(label: "Netz 2", cidrNotation: "10.50.17.128/25")
        ])
        XCTAssertFalse(warnings.isEmpty)
    }
}
