//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import XCTest
@testable import ITProPrint

final class ESCLTests: XCTestCase {
    private let capabilitiesXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <scan:ScannerCapabilities xmlns:scan="http://schemas.hp.com/imaging/escl/2011/05/03" xmlns:pwg="http://www.pwg.org/schemas/2010/12/sm">
      <pwg:Version>2.63</pwg:Version>
      <pwg:MakeAndModel>Canon MF440</pwg:MakeAndModel>
      <scan:Platen>
        <scan:PlatenInputCaps>
          <scan:MaxWidth>2550</scan:MaxWidth>
          <scan:MaxHeight>3508</scan:MaxHeight>
          <scan:SettingProfiles><scan:SettingProfile>
            <scan:ColorModes><scan:ColorMode>RGB24</scan:ColorMode><scan:ColorMode>Grayscale8</scan:ColorMode></scan:ColorModes>
            <scan:DocumentFormats><pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat><pwg:DocumentFormat>application/pdf</pwg:DocumentFormat></scan:DocumentFormats>
            <scan:SupportedResolutions><scan:DiscreteResolutions>
              <scan:DiscreteResolution><scan:XResolution>600</scan:XResolution><scan:YResolution>600</scan:YResolution></scan:DiscreteResolution>
              <scan:DiscreteResolution><scan:XResolution>300</scan:XResolution><scan:YResolution>300</scan:YResolution></scan:DiscreteResolution>
            </scan:DiscreteResolutions></scan:SupportedResolutions>
          </scan:SettingProfile></scan:SettingProfiles>
        </scan:PlatenInputCaps>
      </scan:Platen>
      <scan:Adf>
        <scan:AdfSimplexInputCaps><scan:MaxWidth>2550</scan:MaxWidth><scan:MaxHeight>4200</scan:MaxHeight></scan:AdfSimplexInputCaps>
        <scan:AdfDuplexInputCaps><scan:MaxWidth>2550</scan:MaxWidth></scan:AdfDuplexInputCaps>
      </scan:Adf>
    </scan:ScannerCapabilities>
    """

    func testParsesCapabilities() {
        let caps = ScannerCapabilities.parse(Data(capabilitiesXML.utf8))
        XCTAssertEqual(caps.makeAndModel, "Canon MF440")
        XCTAssertEqual(caps.sources, [.platen, .feeder, .feederDuplex])
        XCTAssertEqual(caps.colorModes, ["RGB24", "Grayscale8"])
        XCTAssertEqual(caps.resolutions, [300, 600])
        XCTAssertEqual(caps.formats, ["image/jpeg", "application/pdf"])
        XCTAssertEqual(caps.maxWidth, 2550)
        XCTAssertEqual(caps.maxHeight, 4200)
    }

    func testScanSettingsXML() {
        var caps = ScannerCapabilities()
        caps.maxWidth = 2400
        let settings = ScanSettings(source: .feederDuplex, colorMode: "Grayscale8", resolution: 200, paper: .a4)
        let xml = settings.xml(capabilities: caps)
        XCTAssertTrue(xml.contains("<pwg:InputSource>Feeder</pwg:InputSource>"))
        XCTAssertTrue(xml.contains("<scan:Duplex>true</scan:Duplex>"))
        XCTAssertTrue(xml.contains("<pwg:Width>2400</pwg:Width>"), "clamped to the scanner maximum")
        XCTAssertTrue(xml.contains("<pwg:Height>3508</pwg:Height>"))
        XCTAssertTrue(xml.contains("<scan:XResolution>200</scan:XResolution>"))
        XCTAssertTrue(xml.contains("<scan:ColorMode>Grayscale8</scan:ColorMode>"))
    }

    func testDeviceURLsAndGrouping() {
        let device = Device(name: "Office", services: [
            ServiceRecord(type: .ipp, name: "Office", host: "office.local.", port: 631, txt: ["rp": "ipp/print", "ty": "Brother MFC"]),
            ServiceRecord(type: .ipps, name: "Office", host: "office.local.", port: 443, txt: ["rp": "/ipp/print"]),
            ServiceRecord(type: .uscan, name: "Office", host: "office.local.", port: 80, txt: ["rs": "/eSCL"]),
        ])
        XCTAssertEqual(device.printURL?.absoluteString, "ipps://office.local.:443/ipp/print", "IPPS preferred")
        XCTAssertEqual(device.scanURL?.absoluteString, "http://office.local.:80/eSCL")
        XCTAssertEqual(device.model, "Brother MFC")
        XCTAssertTrue(device.isPrinter && device.isScanner)
    }

    func testLocalHosts() {
        XCTAssertTrue(URLHost.isLocal("printer.local."))
        XCTAssertTrue(URLHost.isLocal("192.168.1.20"))
        XCTAssertTrue(URLHost.isLocal("172.20.0.5"))
        XCTAssertFalse(URLHost.isLocal("172.40.0.5"))
        XCTAssertFalse(URLHost.isLocal("example.com"))
        XCTAssertEqual(URLHost.format("fe80::1"), "[fe80::1]")
    }
}
