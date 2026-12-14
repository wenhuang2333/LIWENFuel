// Lossless JSON parser for LIWENFuel reports.
//
// JSON.parse turns integers above 2^53 into rounded doubles. LIWENFuel reports
// carry Int64 values (bounds, start fuel) and the plan requires that points be
// displayed without rounding: a rounded value must never be shown as "budget
// passed". This parser returns BigInt for integer literals outside the safe
// range and Number for everything else.
//
// Objects are created with a null prototype so keys such as __proto__ cannot
// modify Object.prototype. Reports are untrusted input.

export class JsonSyntaxError extends Error {
  constructor(message, position, text) {
    const near = Math.max(0, position - 24);
    const snippet = text.slice(near, Math.min(text.length, position + 24));
    super(`${message} at character ${position} near ${JSON.stringify(snippet)}`);
    this.name = "JsonSyntaxError";
    this.position = position;
  }
}

const MAX_SAFE = 9007199254740991n;

export function parseJson(text) {
  if (typeof text !== "string") {
    throw new JsonSyntaxError("input is not a string", 0, String(text));
  }
  let pos = 0;
  const len = text.length;

  function fail(message) {
    throw new JsonSyntaxError(message, pos, text);
  }

  function skipWs() {
    while (pos < len) {
      const c = text.charCodeAt(pos);
      if (c === 0x20 || c === 0x09 || c === 0x0a || c === 0x0d) pos++;
      else break;
    }
  }

  function parseValue() {
    skipWs();
    if (pos >= len) fail("unexpected end of input");
    const c = text[pos];
    if (c === "{") return parseObject();
    if (c === "[") return parseArray();
    if (c === '"') return parseString();
    if (c === "t") return literal("true", true);
    if (c === "f") return literal("false", false);
    if (c === "n") return literal("null", null);
    if (c === "-" || (c >= "0" && c <= "9")) return parseNumber();
    fail(`unexpected character ${JSON.stringify(c)}`);
  }

  function literal(word, value) {
    if (text.slice(pos, pos + word.length) !== word) fail(`expected ${word}`);
    pos += word.length;
    return value;
  }

  function parseObject() {
    pos++; // {
    const obj = Object.create(null);
    skipWs();
    if (text[pos] === "}") {
      pos++;
      return obj;
    }
    for (;;) {
      skipWs();
      if (text[pos] !== '"') fail("expected a string key");
      const key = parseString();
      if (Object.hasOwn(obj, key)) fail(`duplicate key ${JSON.stringify(key)}`);
      skipWs();
      if (text[pos] !== ":") fail("expected ':'");
      pos++;
      obj[key] = parseValue();
      skipWs();
      const c = text[pos];
      if (c === ",") {
        pos++;
        continue;
      }
      if (c === "}") {
        pos++;
        return obj;
      }
      fail("expected ',' or '}'");
    }
  }

  function parseArray() {
    pos++; // [
    const arr = [];
    skipWs();
    if (text[pos] === "]") {
      pos++;
      return arr;
    }
    for (;;) {
      arr.push(parseValue());
      skipWs();
      const c = text[pos];
      if (c === ",") {
        pos++;
        continue;
      }
      if (c === "]") {
        pos++;
        return arr;
      }
      fail("expected ',' or ']'");
    }
  }

  function parseString() {
    pos++; // "
    let out = "";
    for (;;) {
      if (pos >= len) fail("unterminated string");
      const c = text[pos];
      if (c === '"') {
        pos++;
        return out;
      }
      if (c === "\\") {
        pos++;
        const e = text[pos];
        switch (e) {
          case '"': out += '"'; pos++; break;
          case "\\": out += "\\"; pos++; break;
          case "/": out += "/"; pos++; break;
          case "b": out += "\b"; pos++; break;
          case "f": out += "\f"; pos++; break;
          case "n": out += "\n"; pos++; break;
          case "r": out += "\r"; pos++; break;
          case "t": out += "\t"; pos++; break;
          case "u": {
            const hex = text.slice(pos + 1, pos + 5);
            if (!/^[0-9a-fA-F]{4}$/.test(hex)) fail("invalid \\u escape");
            out += String.fromCharCode(Number.parseInt(hex, 16));
            pos += 5;
            break;
          }
          default:
            fail("invalid escape");
        }
        continue;
      }
      const code = c.charCodeAt(0);
      if (code < 0x20) fail("unescaped control character in string");
      out += c;
      pos++;
    }
  }

  function parseNumber() {
    const start = pos;
    if (text[pos] === "-") pos++;
    if (text[pos] === "0") {
      pos++;
    } else if (text[pos] >= "1" && text[pos] <= "9") {
      while (text[pos] >= "0" && text[pos] <= "9") pos++;
    } else {
      fail("invalid number");
    }
    let isInteger = true;
    if (text[pos] === ".") {
      isInteger = false;
      pos++;
      if (!(text[pos] >= "0" && text[pos] <= "9")) fail("invalid number");
      while (text[pos] >= "0" && text[pos] <= "9") pos++;
    }
    if (text[pos] === "e" || text[pos] === "E") {
      isInteger = false;
      pos++;
      if (text[pos] === "+" || text[pos] === "-") pos++;
      if (!(text[pos] >= "0" && text[pos] <= "9")) fail("invalid number");
      while (text[pos] >= "0" && text[pos] <= "9") pos++;
    }
    const raw = text.slice(start, pos);
    if (isInteger) {
      const big = BigInt(raw);
      if (big > MAX_SAFE || big < -MAX_SAFE) return big;
      return Number(raw);
    }
    const num = Number(raw);
    if (!Number.isFinite(num)) fail("number is not finite");
    return num;
  }

  const value = parseValue();
  skipWs();
  if (pos !== len) fail("unexpected trailing content");
  return value;
}

// True when a JSON value is an integer literal kept as BigInt.
export function isBigInt(value) {
  return typeof value === "bigint";
}

// Exact decimal string for a report integer (Number or BigInt).
export function intText(value) {
  if (typeof value === "bigint") return value.toString();
  if (typeof value === "number" && Number.isInteger(value)) {
    if (!Number.isSafeInteger(value)) return BigInt(value).toString();
    return value.toString();
  }
  return String(value);
}
