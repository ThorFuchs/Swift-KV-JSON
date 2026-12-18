// SPDX-License-Identifier: Apache-2.0
import JSON
import KV
import Testing

// Independent upstream witnesses: do not call KVJSON here.
@Test func exactUnicodeAndNumberAuthority() throws {
    let parser = JSONParser()
    let x = try parser.parse(#"{"é":9007199254740993123456789,"e\u0301":null}"#)
    guard case .object(let object) = x else { Issue.record("expected object"); return }
    #expect(object.count == 2)
    #expect(object["é"] == JSON.number(try JSONNumber(parsing: "9007199254740993123456789")))
    #expect(object["e\u{301}"] == JSON.null)
    #expect(object["missing"] == nil)
    #expect(try KVKey("é") != KVKey("e\u{301}"))
}

@Test func exactWriterSemanticAndByteDeterminism() throws {
    let parser = JSONParser()
    let a = try parser.parse(#"{"z":9007199254740993123456789,"a":[0.1000,-0,1e50],"é":"é","e\u0301":"e\u0301"}"#)
    let b = try parser.parse(#"{"e\u0301":"e\u0301","é":"é","a":[1e-1,0,10e49],"z":9007199254740993123456789.0}"#)
    #expect(a == b)
    let writer = JSONWriter(options: .init(keyOrder: .scalar, numberStyle: .normalized))
    let lhs = try writer.write(a)
    let rhs = try writer.write(b)
    #expect(lhs == rhs)
    #expect(try parser.parse(Array(lhs)) == a)
}

@Test func strictParserFailureKinds() throws {
    let parser = JSONParser()
    let bad: [[UInt8]] = [
        Array(#"{"a":1,"\u0061":2}"#.utf8),
        Array(#"["\uD800"]"#.utf8),
        [0x22, 0xC0, 0xAF, 0x22],
        Array("null true".utf8),
        [0xEF, 0xBB, 0xBF, 0x6E, 0x75, 0x6C, 0x6C]
    ]
    for bytes in bad {
        #expect(throws: JSONFailure.self) { try parser.parse(bytes) }
    }
}

@Test func finiteParserAndWriterBudgets() throws {
    var limits = JSONLimits.balanced
    limits[.inputBytes] = 4
    #expect(try JSONParser(options: .init(limits: limits)).parse("null") == .null)
    #expect(throws: JSONFailure.self) { try JSONParser(options: .init(limits: limits)).parse("false") }
    limits[.outputBytes] = 3
    #expect(throws: JSONFailure.self) { try JSONWriter(options: .init(limits: limits)).write(.null) }
}
