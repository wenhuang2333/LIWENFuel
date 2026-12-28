///|
/// 构造一个模块：一个 `() -> ()` 函数，函数体由给定字节定义，导出 `run`。
fn module_with_body(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
fn contract_json() -> String {
  "{\"schema_version\":\"contract-description-v1\"," +
  "\"canonicalization\":\"wit-canonical-v1\"," +
  "\"package\":{\"namespace\":\"test\",\"name\":\"abi\",\"version\":\"0.1.0\"}," +
  "\"types\":[],\"dependencies\":[]," +
  "\"worlds\":[{\"name\":\"w\",\"imports\":[]," +
  "\"exports\":[{\"name\":\"run\",\"signature\":\"func()\"}]}]}"
}

///|
fn map_json(
  contract_sha : String,
  module_sha : String,
  functions : Array[String],
) -> String {
  let b = StringBuilder()
  b.write_string("{\"schema_version\":\"canonical-abi-map-v1\",")
  b.write_string("\"canonicalization\":\"canonical-abi-map-v1\",")
  b.write_string("\"contract_sha256\":\"" + contract_sha + "\",")
  b.write_string("\"abi_version\":\"canonical-abi-v1\",")
  b.write_string("\"module_sha256\":\"" + module_sha + "\",")
  b.write_string("\"functions\":[")
  let mut i = 0
  for entry in functions {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(entry)
    i = i + 1
  }
  b.write_string("]}")
  b.to_string()
}

///|
fn fixture() -> (Bytes, Bytes, String, String) raise {
  let original = module_with_body(b"\x41\x01\x1a\x0b")
  let result = @instrument.instrument(original, @instrument.Config::default())
  let contract = contract_json()
  let contract_sha = @contract.parse_contract(contract).identity()
  let map = map_json(contract_sha, @cert.sha256_hex(original), [
    "{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}",
  ])
  (original, result.bytes, contract, map)
}

///|
test "parses a canonical ABI map and its roles" {
  let text = map_json(
    "0000000000000000000000000000000000000000000000000000000000000000",
    "1111111111111111111111111111111111111111111111111111111111111111",
    [
      "{\"index\":0,\"role\":\"guest-lower\",\"label\":\"lower\"}", "{\"index\":1,\"role\":\"guest-alloc\",\"label\":\"realloc\"}",
    ],
  )
  let map = @abi.parse_abi_map(text)
  assert_eq(map.functions.length(), 2)
  assert_eq(map.functions[0].role.name(), "guest-lower")
  assert_eq(map.functions[1].role.name(), "guest-alloc")
  assert_eq(map.abi_version, "canonical-abi-v1")
}

///|
test "rejects duplicate function labels" {
  let text = map_json(
    "0000000000000000000000000000000000000000000000000000000000000000",
    "1111111111111111111111111111111111111111111111111111111111111111",
    [
      "{\"index\":0,\"role\":\"guest-business\",\"label\":\"a\"}", "{\"index\":0,\"role\":\"guest-lower\",\"label\":\"b\"}",
    ],
  )
  let err = try @abi.parse_abi_map(text) catch {
    e => e
  } noraise {
    _ => @abi.AbiError::AbiMalformed("")
  }
  assert_true(
    match err {
      @abi.AbiError::AbiMalformed(msg) => msg.contains("more than once")
      _ => false
    },
  )
}

///|
test "rejects unknown roles and fields" {
  let text = map_json(
    "0000000000000000000000000000000000000000000000000000000000000000",
    "1111111111111111111111111111111111111111111111111111111111111111",
    ["{\"index\":0,\"role\":\"host\",\"label\":\"run\"}"],
  )
  let err = try @abi.parse_abi_map(text) catch {
    e => e
  } noraise {
    _ => @abi.AbiError::AbiMalformed("")
  }
  assert_true(
    match err {
      @abi.AbiError::AbiUnsupported(msg) => msg.contains("role")
      _ => false
    },
  )
}

///|
test "rejects unknown schema and malformed digests" {
  let text = "{\"schema_version\":\"canonical-abi-map-v2\"," +
    "\"canonicalization\":\"canonical-abi-map-v1\"," +
    "\"contract_sha256\":\"0000000000000000000000000000000000000000000000000000000000000000\"," +
    "\"abi_version\":\"canonical-abi-v1\"," +
    "\"module_sha256\":\"1111111111111111111111111111111111111111111111111111111111111111\"," +
    "\"functions\":[]}"
  let err = try @abi.parse_abi_map(text) catch {
    e => e
  } noraise {
    _ => @abi.AbiError::AbiMalformed("")
  }
  assert_true(
    match err {
      @abi.AbiError::AbiUnsupported(msg) => msg.contains("schema")
      _ => false
    },
  )
}

///|
test "attributes every defined function to one ledger" {
  let (original, metered, contract, map) = fixture()
  let report = @abi.analyse(original, metered, contract, map)
  assert_eq(report.result, "complete")
  assert_eq(report.totals.functions, 1)
  assert_eq(report.totals.attributed_functions, 1)
  assert_eq(report.totals.unattributed_functions, 0)
  assert_eq(report.ledgers.length(), 1)
  assert_eq(report.ledgers[0].role, "guest-business")
  assert_eq(report.ledgers[0].functions[0], 0)
  assert_eq(report.ledgers[0].charge_points, report.totals.charge_points)
  assert_eq(report.ledgers[0].precharged_fuel, report.totals.precharged_fuel)
  assert_eq(report.artifact.verification_level, "original-bound")
}

///|
test "leaves unlabeled functions outside the attributed ledgers" {
  let (original, metered, contract, _) = fixture()
  let map = map_json(
    @contract.parse_contract(contract).identity(),
    @cert.sha256_hex(original),
    [],
  )
  let report = @abi.analyse(original, metered, contract, map)
  assert_eq(report.result, "incomplete")
  assert_eq(report.totals.unattributed_functions, 1)
  assert_eq(report.unattributed[0].index, 0)
  assert_eq(report.ledgers.length(), 0)
  assert_eq(
    report.unattributed[0].precharged_fuel,
    report.totals.precharged_fuel,
  )
}

///|
test "rejects a module digest mismatch" {
  let (original, metered, contract, _) = fixture()
  let map = map_json(
    @contract.parse_contract(contract).identity(),
    "2222222222222222222222222222222222222222222222222222222222222222",
    ["{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}"],
  )
  let report = @abi.analyse(original, metered, contract, map)
  assert_eq(report.result, "rejected")
  assert_true(filter_failed(report.checks, "AB-101"))
}

///|
test "rejects a contract digest mismatch" {
  let (original, metered, contract, _) = fixture()
  let map = map_json(
    "3333333333333333333333333333333333333333333333333333333333333333",
    @cert.sha256_hex(original),
    ["{\"index\":0,\"role\":\"guest-business\",\"label\":\"run\"}"],
  )
  let report = @abi.analyse(original, metered, contract, map)
  assert_eq(report.result, "rejected")
  assert_true(filter_failed(report.checks, "AB-102"))
}

///|
test "rejects host-work on a defined guest function" {
  let (original, metered, contract, _) = fixture()
  let map = map_json(
    @contract.parse_contract(contract).identity(),
    @cert.sha256_hex(original),
    ["{\"index\":0,\"role\":\"host-work\",\"label\":\"run\"}"],
  )
  let err = try @abi.analyse(original, metered, contract, map) catch {
    e => e
  } noraise {
    _ => @abi.AbiError::AbiMalformed("")
  }
  assert_true(
    match err {
      @abi.AbiError::AbiMalformed(msg) => msg.contains("host-work")
      _ => false
    },
  )
}

///|
test "rejects a swapped metered module" {
  let (original, _, contract, map) = fixture()
  let report = @abi.analyse(original, original, contract, map)
  assert_eq(report.result, "rejected")
  assert_true(filter_failed(report.checks, "AB-104"))
}

///|
test "report digest covers the canonical body" {
  let (original, metered, contract, map) = fixture()
  let report = @abi.analyse(original, metered, contract, map)
  let body = report.canonical_body()
  assert_eq(@cert.sha256_hex(@utf8.encode(body)), report.report_sha256)
  assert_true(report.to_json().contains("\"report_sha256\""))
}

///|
fn filter_failed(checks : Array[@abi.AbiCheck], id : String) -> Bool {
  for check in checks {
    if check.id == id && check.status == "fail" {
      return true
    }
  }
  false
}

///|
fn append_custom_section(wasm : Bytes, name : String, payload : Bytes) -> Bytes {
  let out : Array[Byte] = wasm.to_array()
  let sec_body : Array[Byte] = []
  let nb = @utf8.encode(name)
  for b in @wasm.encode_uleb32(nb.length().reinterpret_as_uint()).to_array() {
    sec_body.push(b)
  }
  for b in nb.to_array() {
    sec_body.push(b)
  }
  for b in payload.to_array() {
    sec_body.push(b)
  }
  out.push(b'\x00')
  for
    b in @wasm.encode_uleb32(sec_body.length().reinterpret_as_uint()).to_array() {
    out.push(b)
  }
  for b in sec_body {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
test "rejects duplicate liwenfuel.cert custom section (MS-21)" {
  let (original, metered, contract, map) = fixture()
  let m = @wasm.decode_module(metered)
  let mut payload = b""
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      payload = c.payload
    }
  }
  let duplicated = append_custom_section(
    metered,
    @cert.CERT_SECTION_NAME,
    payload,
  )
  let report = @abi.analyse(original, duplicated, contract, map)
  assert_eq(report.result, "rejected")
  assert_true(filter_failed(report.checks, "AB-105"))
}
