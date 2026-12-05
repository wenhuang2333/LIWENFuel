///|
fn sample_contract() -> String {
  "{\n" +
  "  \"schema_version\": \"contract-description-v1\",\n" +
  "  \"canonicalization\": \"wit-canonical-v1\",\n" +
  "  \"package\": {\"namespace\": \"acme\", \"name\": \"demo\", \"version\": \"1.0.0\"},\n" +
  "  \"types\": [\n" +
  "    {\"name\": \"point\", \"definition\": \"record { x: u32, y: u32 }\"},\n" +
  "    {\"name\": \"color\", \"definition\": \"enum { red, green, blue }\"}\n" +
  "  ],\n" +
  "  \"dependencies\": [\n" +
  "    {\"name\": \"dep:a\", \"contract_sha256\": \"" +
  "1111111111111111111111111111111111111111111111111111111111111111\"},\n" +
  "    {\"name\": \"dep:b\", \"contract_sha256\": \"" +
  "2222222222222222222222222222222222222222222222222222222222222222\"}\n" +
  "  ],\n" +
  "  \"worlds\": [\n" +
  "    {\n" +
  "      \"name\": \"demo\",\n" +
  "      \"imports\": [{\"name\": \"log\", \"signature\": \"(string) -> ()\"}],\n" +
  "      \"exports\": [\n" +
  "        {\"name\": \"run\", \"signature\": \"(u32) -> u32\"},\n" +
  "        {\"name\": \"reset\", \"signature\": \"() -> ()\"}\n" +
  "      ]\n" +
  "    },\n" +
  "    {\n" +
  "      \"name\": \"admin\",\n" +
  "      \"imports\": [],\n" +
  "      \"exports\": [{\"name\": \"status\", \"signature\": \"() -> u32\"}]\n" +
  "    }\n" +
  "  ]\n" +
  "}\n"
}

///|
fn reordered_contract() -> String {
  // 数组顺序、键顺序和空白都不同；规范化后身份必须相同。
  "{\"worlds\":[{\"exports\":[{\"signature\":\"() -> u32\",\"name\":\"status\"}]," +
  "\"imports\":[],\"name\":\"admin\"}," +
  "{\"exports\":[{\"signature\":\"() -> ()\",\"name\":\"reset\"}," +
  "{\"name\":\"run\",\"signature\":\"(u32) -> u32\"}]," +
  "\"imports\":[{\"signature\":\"(string) -> ()\",\"name\":\"log\"}],\"name\":\"demo\"}]," +
  "\"dependencies\":[" +
  "{\"contract_sha256\":\"" +
  "2222222222222222222222222222222222222222222222222222222222222222\"," +
  "\"name\":\"dep:b\"}," +
  "{\"name\":\"dep:a\",\"contract_sha256\":\"" +
  "1111111111111111111111111111111111111111111111111111111111111111\"}]," +
  "\"types\":[{\"definition\":\"enum { red, green, blue }\",\"name\":\"color\"}," +
  "{\"name\":\"point\",\"definition\":\"record { x: u32, y: u32 }\"}]," +
  "\"package\":{\"version\":\"1.0.0\",\"name\":\"demo\",\"namespace\":\"acme\"}," +
  "\"canonicalization\":\"wit-canonical-v1\"," +
  "\"schema_version\":\"contract-description-v1\"}"
}

///|
fn contract_error(text : String) -> @contract.ContractError {
  try @contract.parse_contract(text) catch {
    e => e
  } noraise {
    _ => abort("expected parse_contract to reject the input")
  }
}

///|
test "contract identity is stable under input order and whitespace" {
  let a = @contract.parse_contract(sample_contract())
  let b = @contract.parse_contract(reordered_contract())
  assert_eq(a.identity(), b.identity())
  assert_eq(a.identity().length(), 64)
  assert_eq(a.canonical_body(), b.canonical_body())
  assert_true(a.canonical_body().has_prefix("lf-contract-v1\n"))
}

///|
test "contract identity changes with an export signature" {
  let a = @contract.parse_contract(sample_contract())
  let changed = sample_contract().replace(
    old="\"(u32) -> u32\"",
    new="\"(u64) -> u64\"",
  )
  let b = @contract.parse_contract(changed)
  assert_true(a.identity() != b.identity())
}

///|
test "contract identity changes with a dependency identity" {
  let a = @contract.parse_contract(sample_contract())
  let changed = sample_contract().replace(
    old="1111111111111111111111111111111111111111111111111111111111111111",
    new="3333333333333333333333333333333333333333333333333333333333333333",
  )
  let b = @contract.parse_contract(changed)
  assert_true(a.identity() != b.identity())
}

///|
test "contract parser rejects duplicate export names" {
  let text = sample_contract().replace(
    old="{\"name\": \"reset\", \"signature\": \"() -> ()\"}",
    new="{\"name\": \"run\", \"signature\": \"() -> ()\"}",
  )
  match contract_error(text) {
    ContractMalformed(message) => assert_true(message.contains("duplicate world item"))
    _ => abort("expected ContractMalformed")
  }
}

///|
test "contract parser rejects unknown fields" {
  let text = sample_contract().replace(
    old="\"schema_version\": \"contract-description-v1\",",
    new="\"schema_version\": \"contract-description-v1\", \"extra\": true,",
  )
  match contract_error(text) {
    ContractMalformed(_) => ()
    _ => abort("expected ContractMalformed")
  }
}

///|
test "contract parser rejects an unknown canonicalization" {
  let text = sample_contract().replace(
    old="wit-canonical-v1",
    new="wit-canonical-v2",
  )
  match contract_error(text) {
    ContractUnsupported(_) => ()
    _ => abort("expected ContractUnsupported")
  }
}

///|
test "contract parser rejects control characters" {
  let text = sample_contract().replace(
    old="\"run\"",
    new="\"ru\\u0000n\"",
  )
  match contract_error(text) {
    ContractMalformed(message) => assert_true(message.contains("control character"))
    _ => abort("expected ContractMalformed")
  }
}
