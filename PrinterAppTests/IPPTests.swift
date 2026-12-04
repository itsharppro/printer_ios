//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import XCTest
@testable import ITProPrint

final class IPPTests: XCTestCase {
    func testEncodesGetPrinterAttributesRequest() {
        let data = IPPCodec.encode(operation: .getPrinterAttributes, requestId: 7, operationAttributes: [
            IPPOutAttribute(IPPTag.charset, "attributes-charset", .text("utf-8")),
            IPPOutAttribute(IPPTag.keyword, "requested-attributes", list: [.text("printer-state"), .text("marker-levels")]),
        ])
        let bytes = [UInt8](data)
        XCTAssertEqual(Array(bytes[0..<8]), [0x02, 0x00, 0x00, 0x0B, 0x00, 0x00, 0x00, 0x07])
        XCTAssertEqual(bytes[8], IPPTag.operationAttributes)
        XCTAssertEqual(bytes.last, IPPTag.end)
        // second value of requested-attributes has an empty name (length 0)
        let marker = Data("marker-levels".utf8)
        let range = data.range(of: marker)!
        let lengthIndex = range.lowerBound - 2
        let nameIndex = lengthIndex - 2
        XCTAssertEqual([bytes[nameIndex], bytes[nameIndex + 1]], [0x00, 0x00])
    }

    func testDecodesPrinterAttributesResponse() throws {
        var data = Data([0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01])     // successful-ok, request 1
        data.append(IPPTag.operationAttributes)
        append(&data, IPPTag.charset, "attributes-charset", Data("utf-8".utf8))
        data.append(IPPTag.printerAttributes)
        append(&data, IPPTag.enumeration, "printer-state", int32(3))
        append(&data, IPPTag.keyword, "printer-state-reasons", Data("toner-low-warning".utf8))
        append(&data, IPPTag.textWithoutLanguage, "printer-make-and-model", Data("HP LaserJet Pro".utf8))
        append(&data, IPPTag.nameWithoutLanguage, "marker-names", Data("Black Cartridge".utf8))
        append(&data, IPPTag.nameWithoutLanguage, "", Data("Cyan Cartridge".utf8))
        append(&data, IPPTag.integer, "marker-levels", int32(12))
        append(&data, IPPTag.integer, "", int32(-1))
        append(&data, IPPTag.boolean, "color-supported", Data([1]))
        // a collection is skipped without breaking the following attributes
        append(&data, IPPTag.beginCollection, "media-col-default", Data())
        append(&data, IPPTag.memberAttrName, "", Data("media-size".utf8))
        append(&data, IPPTag.beginCollection, "", Data())
        append(&data, IPPTag.endCollection, "", Data())
        append(&data, IPPTag.endCollection, "", Data())
        append(&data, IPPTag.mimeMediaType, "document-format-supported", Data("application/pdf".utf8))
        append(&data, IPPTag.mimeMediaType, "", Data("image/urf".utf8))
        data.append(IPPTag.end)

        let response = try IPPCodec.decode(data)
        XCTAssertTrue(response.isSuccess)
        XCTAssertEqual(response.requestId, 1)
        let status = PrinterStatus(response.printer)
        XCTAssertEqual(status.state, 3)
        XCTAssertEqual(status.stateLabel, "Ready")
        XCTAssertEqual(status.makeAndModel, "HP LaserJet Pro")
        XCTAssertEqual(status.supplies.map(\.name), ["Black Cartridge", "Cyan Cartridge"])
        XCTAssertEqual(status.supplies.map(\.level), [12, nil])
        XCTAssertEqual(status.colorSupported, true)
        XCTAssertEqual(status.formats, ["application/pdf", "image/urf"])
        XCTAssertEqual(status.problems, ["toner low (warning)"])
        XCTAssertEqual(response.printer["media-col-default"], [.collection])
    }

    func testRejectsTruncatedResponse() {
        XCTAssertThrowsError(try IPPCodec.decode(Data([0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x04, 0x21, 0x00, 0x05])))
    }

    private func append(_ data: inout Data, _ tag: UInt8, _ name: String, _ value: Data) {
        data.append(tag)
        data.append(uint16: UInt16(name.utf8.count))
        data.append(Data(name.utf8))
        data.append(uint16: UInt16(value.count))
        data.append(value)
    }

    private func int32(_ value: Int32) -> Data {
        var d = Data()
        d.append(uint32: UInt32(bitPattern: value))
        return d
    }
}
