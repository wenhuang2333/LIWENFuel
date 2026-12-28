///|
/// `cert-v2` 与 `OptWitness` 共用的极小 JSON 编解码（Doc 06 §1、Doc 04 §3）。
///
/// 只支持规范凭证需要的子集：对象、数组、字符串、整数、布尔与 null。
/// 浮点、指数、注释一律拒绝——凭证字段只有整数与字符串，拒绝其余形态
/// 可以避免“同一语义多种写法”的歧义。
///
/// 解析器保留对象键的原始顺序；严格解析入口在重建结构后会重新序列化并
/// 与输入逐字节比较，因此键序、空白、前导零、多余转义都无从通过。

///|
/// JSON 值的极小表示。
priv enum JVal {
  JNull
  JBool(Bool)
  JNum(Int64)
  JStr(String)
  JArr(Array[JVal])
  JObj(Array[(String, JVal)])
}

///|
/// 字符串游标。
priv struct JParser {
  s : String
  mut pos : Int32
  mut depth : Int32
}

///|
/// 语法错误：统一归入 `CertBadField("json", 原因)`。
fn json_syntax(reason : String) -> CertError {
  CertError::CertBadField("json", reason)
}

///|
/// 跳过 JSON 空白。
fn JParser::skip_ws(self : JParser) -> Unit {
  while self.pos < self.s.length() {
    match self.s[self.pos].to_int() {
      0x20 | 0x09 | 0x0A | 0x0D => self.pos = self.pos + 1
      _ => break
    }
  }
}

///|
/// 当前字符的码点；到末尾返回 `None`。
fn JParser::peek_code(self : JParser) -> Int32? {
  if self.pos >= self.s.length() {
    None
  } else {
    Some(self.s[self.pos].to_int())
  }
}

///|
/// 期望一个字符并前进。
fn JParser::expect(self : JParser, code : Int32) -> Unit raise CertError {
  match self.peek_code() {
    Some(c) =>
      if c == code {
        self.pos = self.pos + 1
      } else {
        raise json_syntax("expected 0x" + code.to_string())
      }
    None => raise json_syntax("unexpected end of input")
  }
}

///|
/// 解析一个 JSON 值。
fn JParser::parse_value(self : JParser) -> JVal raise CertError {
  if self.depth >= 64 {
    raise json_syntax("JSON nesting depth exceeds 64")
  }
  self.skip_ws()
  match self.peek_code() {
    Some(c) =>
      if c == 0x7B {
        self.depth = self.depth + 1
        let v = self.parse_object()
        self.depth = self.depth - 1
        v
      } else if c == 0x5B {
        self.depth = self.depth + 1
        let v = self.parse_array()
        self.depth = self.depth - 1
        v
      } else if c == 0x22 {
        JVal::JStr(self.parse_string())
      } else if c == 0x74 {
        self.parse_literal("true")
        JVal::JBool(true)
      } else if c == 0x66 {
        self.parse_literal("false")
        JVal::JBool(false)
      } else if c == 0x6E {
        self.parse_literal("null")
        JVal::JNull
      } else if c == 0x2D || (c >= 0x30 && c <= 0x39) {
        JVal::JNum(self.parse_number())
      } else {
        raise json_syntax("unexpected character")
      }
    None => raise json_syntax("unexpected end of input")
  }
}

///|
/// 解析固定字面量。
fn JParser::parse_literal(self : JParser, lit : String) -> Unit raise CertError {
  let mut i = 0
  while i < lit.length() {
    match self.peek_code() {
      Some(c) => {
        if c != lit[i].to_int() {
          raise json_syntax("bad literal")
        }
        self.pos = self.pos + 1
      }
      None => raise json_syntax("unexpected end of input")
    }
    i = i + 1
  }
}

///|
/// 解析一个 JSON 字符串，返回解码后的内容。
fn JParser::parse_string(self : JParser) -> String raise CertError {
  self.expect(0x22)
  let b = StringBuilder()
  while true {
    match self.peek_code() {
      Some(c) =>
        if c == 0x22 {
          self.pos = self.pos + 1
          return b.to_string()
        } else if c == 0x5C {
          self.pos = self.pos + 1
          match self.peek_code() {
            Some(e) => {
              self.pos = self.pos + 1
              if e == 0x22 {
                b.write_char('"')
              } else if e == 0x5C {
                b.write_char('\\')
              } else if e == 0x2F {
                b.write_char('/')
              } else if e == 0x62 {
                b.write_char(char_of(0x08))
              } else if e == 0x66 {
                b.write_char(char_of(0x0C))
              } else if e == 0x6E {
                b.write_char('\n')
              } else if e == 0x72 {
                b.write_char('\r')
              } else if e == 0x74 {
                b.write_char('\t')
              } else if e == 0x75 {
                let code = self.parse_hex4()
                if code >= 0xD800 && code <= 0xDBFF {
                  // Must be followed by \uXXXX low surrogate.
                  match self.peek_code() {
                    Some(0x5C) => self.pos = self.pos + 1
                    _ => raise json_syntax("lone high surrogate in \\u escape")
                  }
                  match self.peek_code() {
                    Some(0x75) => self.pos = self.pos + 1
                    _ => raise json_syntax("lone high surrogate in \\u escape")
                  }
                  let low = self.parse_hex4()
                  if low < 0xDC00 || low > 0xDFFF {
                    raise json_syntax("invalid low surrogate in \\u escape")
                  }
                  let cp = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                  b.write_char(cp.unsafe_to_char())
                } else if code >= 0xDC00 && code <= 0xDFFF {
                  raise json_syntax("lone low surrogate in \\u escape")
                } else {
                  b.write_char(code.unsafe_to_char())
                }
              } else {
                raise json_syntax("bad escape")
              }
            }
            None => raise json_syntax("unexpected end of input")
          }
        } else if c < 0x20 {
          raise json_syntax("raw control character in string")
        } else if c >= 0xD800 && c <= 0xDBFF {
          self.pos = self.pos + 1
          match self.peek_code() {
            Some(low) =>
              if low >= 0xDC00 && low <= 0xDFFF {
                self.pos = self.pos + 1
                let cp = 0x10000 + ((c - 0xD800) << 10) + (low - 0xDC00)
                b.write_char(cp.unsafe_to_char())
              } else {
                raise json_syntax("lone high surrogate in string")
              }
            None => raise json_syntax("lone high surrogate in string")
          }
        } else if c >= 0xDC00 && c <= 0xDFFF {
          raise json_syntax("lone low surrogate in string")
        } else {
          b.write_char(c.unsafe_to_char())
          self.pos = self.pos + 1
        }
      None => raise json_syntax("unexpected end of input")
    }
  }
  b.to_string()
}

///|
/// 解析 `\u` 后的 4 位十六进制码元。
fn JParser::parse_hex4(self : JParser) -> Int32 raise CertError {
  let mut code = 0
  let mut k = 0
  while k < 4 {
    match self.peek_code() {
      Some(h) => {
        let d = hex_digit(h)
        if d < 0 {
          raise json_syntax("bad \\u escape")
        }
        code = (code << 4) | d
        self.pos = self.pos + 1
      }
      None => raise json_syntax("unexpected end of input")
    }
    k = k + 1
  }
  code
}

///|
/// 把码点转成字符。
fn char_of(code : Int32) -> Char {
  code.unsafe_to_char()
}

///|
/// 十六进制字符转数值；非法返回 -1。
fn hex_digit(code : Int32) -> Int32 {
  if code >= 0x30 && code <= 0x39 {
    code - 0x30
  } else if code >= 0x61 && code <= 0x66 {
    code - 0x61 + 10
  } else if code >= 0x41 && code <= 0x46 {
    code - 0x41 + 10
  } else {
    -1
  }
}

///|
/// 解析一个十进制整数（可选负号，无小数点/指数）。
fn JParser::parse_number(self : JParser) -> Int64 raise CertError {
  let mut neg = false
  match self.peek_code() {
    Some(c) =>
      if c == 0x2D {
        neg = true
        self.pos = self.pos + 1
      }
    None => raise json_syntax("unexpected end of input")
  }
  let mut v : Int64 = 0L
  let mut any = false
  while true {
    match self.peek_code() {
      Some(c) =>
        if c >= 0x30 && c <= 0x39 {
          let d = c - 0x30
          if v > (9223372036854775807L - d.to_int64()) / 10L {
            raise json_syntax("integer overflow")
          }
          v = v * 10L + d.to_int64()
          self.pos = self.pos + 1
          any = true
        } else {
          break
        }
      None => break
    }
  }
  if !any {
    raise json_syntax("expected an integer")
  }
  // 小数点、指数与非数字延续都不属于凭证子集。
  match self.peek_code() {
    Some(c) =>
      if c == 0x2E || c == 0x65 || c == 0x45 {
        raise json_syntax("floating point is not allowed")
      }
    None => ()
  }
  if neg {
    -v
  } else {
    v
  }
}

///|
/// 解析一个数组。
fn JParser::parse_array(self : JParser) -> JVal raise CertError {
  self.expect(0x5B)
  let out : Array[JVal] = []
  self.skip_ws()
  match self.peek_code() {
    Some(c) =>
      if c == 0x5D {
        self.pos = self.pos + 1
        return JVal::JArr(out)
      }
    None => raise json_syntax("unexpected end of input")
  }
  while true {
    out.push(self.parse_value())
    self.skip_ws()
    match self.peek_code() {
      Some(c) =>
        if c == 0x2C {
          self.pos = self.pos + 1
        } else if c == 0x5D {
          self.pos = self.pos + 1
          return JVal::JArr(out)
        } else {
          raise json_syntax("expected ',' or ']'")
        }
      None => raise json_syntax("unexpected end of input")
    }
  }
  JVal::JArr(out)
}

///|
/// 解析一个对象；重复键直接拒绝。
fn JParser::parse_object(self : JParser) -> JVal raise CertError {
  self.expect(0x7B)
  let out : Array[(String, JVal)] = []
  self.skip_ws()
  match self.peek_code() {
    Some(c) =>
      if c == 0x7D {
        self.pos = self.pos + 1
        return JVal::JObj(out)
      }
    None => raise json_syntax("unexpected end of input")
  }
  while true {
    self.skip_ws()
    let key = self.parse_string()
    for (k, _) in out {
      if k == key {
        raise CertError::CertNotCanonical("duplicate key: " + key)
      }
    }
    self.skip_ws()
    self.expect(0x3A)
    let value = self.parse_value()
    out.push((key, value))
    self.skip_ws()
    match self.peek_code() {
      Some(c) =>
        if c == 0x2C {
          self.pos = self.pos + 1
        } else if c == 0x7D {
          self.pos = self.pos + 1
          return JVal::JObj(out)
        } else {
          raise json_syntax("expected ',' or '}'")
        }
      None => raise json_syntax("unexpected end of input")
    }
  }
  JVal::JObj(out)
}

///|
/// 严格解析一个 JSON 文本：顶层值之后只允许空白。
fn parse_json_strict(text : String) -> JVal raise CertError {
  if text.length() > 1048576 {
    raise CertError::CertTooLarge
  }
  let p : JParser = { s: text, pos: 0, depth: 0, }
  let v = p.parse_value()
  p.skip_ws()
  if p.pos != text.length() {
    raise CertError::CertNotCanonical("trailing bytes after JSON value")
  }
  v
}

///|
/// 规范 JSON 序列化：对象保持字段顺序、数组保持元素顺序。
fn encode_jval(v : JVal) -> String {
  let b = StringBuilder()
  encode_jval_into(b, v)
  b.to_string()
}

///|
/// 递归写出 JSON。
fn encode_jval_into(b : StringBuilder, v : JVal) -> Unit {
  match v {
    JVal::JNull => b.write_string("null")
    JVal::JBool(x) => b.write_string(if x { "true" } else { "false" })
    JVal::JNum(n) => b.write_string(n.to_string())
    JVal::JStr(s) => {
      b.write_char('"')
      b.write_string(json_escape(s))
      b.write_char('"')
    }
    JVal::JArr(items) => {
      b.write_char('[')
      let mut i = 0
      for item in items {
        if i > 0 {
          b.write_char(',')
        }
        encode_jval_into(b, item)
        i = i + 1
      }
      b.write_char(']')
    }
    JVal::JObj(fields) => {
      b.write_char('{')
      let mut i = 0
      for (k, value) in fields {
        if i > 0 {
          b.write_char(',')
        }
        b.write_char('"')
        b.write_string(json_escape(k))
        b.write_char('"')
        b.write_char(':')
        encode_jval_into(b, value)
        i = i + 1
      }
      b.write_char('}')
    }
  }
}

///|
/// 从对象中按键取值。
fn jobj_get(obj : Array[(String, JVal)], key : String) -> JVal? {
  for (k, v) in obj {
    if k == key {
      return Some(v)
    }
  }
  None
}

///|
/// 校验对象键全部属于允许集合（重复键已由解析器拒绝）。
fn jobj_check_keys(
  obj : Array[(String, JVal)],
  allowed : Array[String],
  context : String,
) -> Unit raise CertError {
  for (k, _) in obj {
    if !allowed.contains(k) {
      raise CertError::CertNotCanonical("unknown " + context + " key: " + k)
    }
  }
}

///|
/// 取必填字符串字段。
fn jobj_str(
  obj : Array[(String, JVal)],
  key : String,
) -> String raise CertError {
  match jobj_get(obj, key) {
    Some(JVal::JStr(s)) => s
    Some(_) => raise CertError::CertBadField(key, "expected a string")
    None => raise CertError::CertMissingField(key)
  }
}

///|
/// 取必填整数字段。
fn jobj_int(obj : Array[(String, JVal)], key : String) -> Int64 raise CertError {
  match jobj_get(obj, key) {
    Some(JVal::JNum(n)) => n
    Some(_) => raise CertError::CertBadField(key, "expected an integer")
    None => raise CertError::CertMissingField(key)
  }
}

///|
/// 取必填布尔字段。
fn jobj_bool(obj : Array[(String, JVal)], key : String) -> Bool raise CertError {
  match jobj_get(obj, key) {
    Some(JVal::JBool(x)) => x
    Some(_) => raise CertError::CertBadField(key, "expected a boolean")
    None => raise CertError::CertMissingField(key)
  }
}

///|
/// 取必填数组字段。
fn jobj_arr(
  obj : Array[(String, JVal)],
  key : String,
) -> Array[JVal] raise CertError {
  match jobj_get(obj, key) {
    Some(JVal::JArr(items)) => items
    Some(_) => raise CertError::CertBadField(key, "expected an array")
    None => raise CertError::CertMissingField(key)
  }
}

///|
/// 取必填对象数组字段。
fn jobj_obj_arr(
  obj : Array[(String, JVal)],
  key : String,
) -> Array[Array[(String, JVal)]] raise CertError {
  let items = jobj_arr(obj, key)
  let out : Array[Array[(String, JVal)]] = []
  let mut i = 0
  for item in items {
    match item {
      JVal::JObj(fields) => out.push(fields)
      _ =>
        raise CertError::CertBadField(
          key + "[" + i.to_string() + "]",
          "expected an object",
        )
    }
    i = i + 1
  }
  out
}

///|
/// 取字符串数组字段，元素必须是非空字符串。
fn jobj_str_arr(
  obj : Array[(String, JVal)],
  key : String,
) -> Array[String] raise CertError {
  let items = jobj_arr(obj, key)
  let out : Array[String] = []
  let mut i = 0
  for item in items {
    match item {
      JVal::JStr(s) => {
        if s == "" {
          raise CertError::CertBadField(key, "empty string element")
        }
        out.push(s)
      }
      _ =>
        raise CertError::CertBadField(
          key + "[" + i.to_string() + "]",
          "expected a string",
        )
    }
    i = i + 1
  }
  out
}

///|
/// 要求整数字段非负并可表示为 `Int`。
fn jobj_nonneg_int(
  obj : Array[(String, JVal)],
  key : String,
) -> Int32 raise CertError {
  let n = jobj_int(obj, key)
  if n < 0L || n > 2147483647L {
    raise CertError::CertBadField(key, "out of range")
  }
  n.to_int()
}

///|
/// 要求整数字段非负的 `Int64`。
fn jobj_nonneg_i64(
  obj : Array[(String, JVal)],
  key : String,
) -> Int64 raise CertError {
  let n = jobj_int(obj, key)
  if n < 0L {
    raise CertError::CertBadField(key, "negative value")
  }
  n
}

///|
/// 要求 64 字符小写十六进制摘要字段。
fn jobj_hex64(
  obj : Array[(String, JVal)],
  key : String,
) -> String raise CertError {
  let v = jobj_str(obj, key)
  if v.length() != 64 || !is_lower_hex(v) {
    raise CertError::CertBadField(
      key, "expected a 64-character lowercase hex digest",
    )
  }
  v
}
