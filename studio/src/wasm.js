// Structural WebAssembly decoder for LIWENFuel Studio.
//
// Scope: decode module structure, function bodies and instruction streams so
// the UI can show sections, functions, offsets, opcodes, control-flow targets
// and call edges. It does NOT compute Fuel, cost classes from the cost model,
// or verification results. Those always come from LIWENFuel reports.
//
// Supported instruction set follows the core's optable.mbt (generated into
// opcode-table.js). SIMD, threads/atomics, GC and exception-handling prefixes
// are rejected per function with a diagnostic instead of being guessed.

import { opcodeInfo } from "./opcode-table.js";

export class WasmDecodeError extends Error {
  constructor(message, offset) {
    super(offset === undefined ? message : `${message} at byte offset ${offset}`);
    this.name = "WasmDecodeError";
    this.offset = offset ?? -1;
  }
}

const SECTION_NAMES = {
  0: "custom",
  1: "type",
  2: "import",
  3: "function",
  4: "table",
  5: "memory",
  6: "global",
  7: "export",
  8: "start",
  9: "element",
  10: "code",
  11: "data",
  12: "datacount",
};

const KIND_NAMES = { 0: "func", 1: "table", 2: "memory", 3: "global" };

const VALTYPE_NAMES = {
  0x7f: "i32",
  0x7e: "i64",
  0x7d: "f32",
  0x7c: "f64",
  0x7b: "v128",
  0x70: "funcref",
  0x6f: "externref",
};

export const FEATURE_LABELS = {
  Mvp: "WebAssembly 1.0",
  TailCall: "Tail calls",
  TypedFuncRef: "Typed function references",
  SignExt: "Sign-extension operators",
  RefTypes: "Reference types",
  RefTypesExt: "Extended reference types",
  SatConv: "Saturating float-to-int",
  BulkMem: "Bulk memory",
};

class Reader {
  constructor(bytes, pos = 0, end = bytes.length) {
    this.bytes = bytes;
    this.pos = pos;
    this.end = end;
  }

  get remaining() {
    return this.end - this.pos;
  }

  readU8() {
    if (this.pos >= this.end) throw new WasmDecodeError("unexpected end of input", this.pos);
    return this.bytes[this.pos++];
  }

  readBytes(n) {
    if (n < 0 || this.pos + n > this.end) {
      throw new WasmDecodeError(`byte range out of bounds (need ${n}, have ${this.end - this.pos})`, this.pos);
    }
    const out = this.bytes.subarray(this.pos, this.pos + n);
    this.pos += n;
    return out;
  }

  skip(n) {
    if (n < 0 || this.pos + n > this.end) {
      throw new WasmDecodeError(`cannot skip ${n} bytes`, this.pos);
    }
    this.pos += n;
  }

  readU32() {
    let result = 0;
    let shift = 0;
    for (let i = 0; i < 5; i++) {
      const b = this.readU8();
      result += (b & 0x7f) * 2 ** shift;
      if ((b & 0x80) === 0) {
        if (result > 0xffffffff) throw new WasmDecodeError("u32 LEB128 overflow", this.pos);
        return result;
      }
      shift += 7;
    }
    throw new WasmDecodeError("u32 LEB128 too long", this.pos);
  }

  readSleb(bits) {
    let result = 0n;
    let shift = 0n;
    let last = 0;
    for (;;) {
      last = this.readU8();
      result |= BigInt(last & 0x7f) << shift;
      shift += 7n;
      if ((last & 0x80) === 0) break;
      if (shift > BigInt(bits) + 7n) throw new WasmDecodeError("signed LEB128 too long", this.pos);
    }
    if (shift < BigInt(bits) && (last & 0x40) !== 0) {
      result |= -(1n << shift);
    }
    const mod = 1n << BigInt(bits);
    result &= mod - 1n;
    if (result >= 1n << BigInt(bits - 1)) result -= mod;
    return result;
  }

  readF32Bits() {
    const b = this.readBytes(4);
    return (b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24)) >>> 0;
  }

  readF64Bits() {
    const b = this.readBytes(8);
    let out = 0n;
    for (let i = 7; i >= 0; i--) out = (out << 8n) | BigInt(b[i]);
    return out;
  }

  readName() {
    const len = this.readU32();
    const raw = this.readBytes(len);
    return new TextDecoder("utf-8", { fatal: false }).decode(raw);
  }
}

function valtypeName(b) {
  return VALTYPE_NAMES[b] ?? `0x${b.toString(16).padStart(2, "0")}`;
}

function describeLimits(flags, min, max) {
  const parts = [`min=${min}`];
  if (max !== null) parts.push(`max=${max}`);
  if (flags & 0x02) parts.push("shared");
  if (flags & 0x04) parts.push("64-bit");
  return parts.join(" ");
}

function readLimits(r) {
  const flags = r.readU32();
  const min = r.readU32();
  const max = flags & 0x01 ? r.readU32() : null;
  return { flags, min, max };
}

function readTableType(r) {
  const elemType = r.readU8();
  const limits = readLimits(r);
  return { elemType, elemTypeName: valtypeName(elemType), ...limits };
}

function readGlobalType(r) {
  const valType = r.readU8();
  const mutable = r.readU8() === 1;
  return { valType, valTypeName: valtypeName(valType), mutable };
}

function readBlockType(r) {
  const b = r.readU8();
  if (b === 0x40) return { kind: "empty", text: "" };
  if (VALTYPE_NAMES[b] !== undefined) return { kind: "valtype", value: b, text: valtypeName(b) };
  // Type index: a signed LEB33. At most 5 bytes; a negative single byte such
  // as 0x75 is not a type index and must be rejected, not read as #117.
  const bytes = [b];
  while (bytes[bytes.length - 1] & 0x80) {
    if (bytes.length >= 5) throw new WasmDecodeError("block type LEB is longer than 5 bytes", r.pos);
    bytes.push(r.readU8());
  }
  let value = 0n;
  let shift = 0n;
  for (const byte of bytes) {
    value |= BigInt(byte & 0x7f) << shift;
    shift += 7n;
  }
  // Sign-extend from bit 6 of the final byte in s33.
  if (bytes[bytes.length - 1] & 0x40) value -= 1n << BigInt(bytes.length * 7);
  if (value < 0n || value > 0xffffffffn) throw new WasmDecodeError("invalid block type", r.pos);
  return { kind: "typeidx", value: Number(value), text: `type #${value}` };
}

function readVecValtypes(r) {
  const n = r.readU32();
  const out = [];
  for (let i = 0; i < n; i++) {
    const b = r.readU8();
    out.push({ byte: b, name: valtypeName(b) });
  }
  return out;
}

// Parse the immediate operand for one instruction. Returns { imm, text }.
function parseImmediate(r, code, immKind) {
  switch (immKind) {
    case "None":
      return { imm: null, text: "" };
    case "Idx": {
      const value = r.readU32();
      return { imm: { kind: "idx", value }, text: `#${value}` };
    }
    case "BlockType": {
      const bt = readBlockType(r);
      return {
        imm: { kind: "blocktype", blockKind: bt.kind, value: bt.value ?? null, text: bt.text },
        text: bt.text,
      };
    }
    case "BrTable": {
      const n = r.readU32();
      const labels = [];
      for (let i = 0; i < n; i++) labels.push(r.readU32());
      const fallback = r.readU32();
      return {
        imm: { kind: "br_table", labels, fallback },
        text: `${labels.map((x) => `#${x}`).join(", ")} default #${fallback}`,
      };
    }
    case "SelectT": {
      const types = readVecValtypes(r);
      return {
        imm: { kind: "select_t", types },
        text: `[${types.map((t) => t.name).join(", ")}]`,
      };
    }
    case "MemArg": {
      const align = r.readU32();
      const offset = r.readU32();
      return {
        imm: { kind: "memarg", align, offset },
        text: `offset=${offset} align=${1 << Math.min(align, 30)}`,
      };
    }
    case "MemIdx": {
      const value = r.readU32();
      return { imm: { kind: "memidx", value }, text: `memory #${value}` };
    }
    case "I32": {
      const value = Number(r.readSleb(32));
      return { imm: { kind: "i32", value }, text: String(value) };
    }
    case "I64": {
      const value = r.readSleb(64);
      return { imm: { kind: "i64", value }, text: value.toString() };
    }
    case "F32": {
      const bits = r.readF32Bits();
      return { imm: { kind: "f32", bits }, text: `0x${bits.toString(16).padStart(8, "0")}` };
    }
    case "F64": {
      const bits = r.readF64Bits();
      return { imm: { kind: "f64", bits }, text: `0x${bits.toString(16).padStart(16, "0")}` };
    }
    case "DataIdx": {
      const data = r.readU32();
      const mem = r.readU32();
      return { imm: { kind: "dataidx", data, mem }, text: `data #${data}, memory #${mem}` };
    }
    case "Mem2": {
      const dst = r.readU32();
      const src = r.readU32();
      return { imm: { kind: "mem2", dst, src }, text: `memory #${dst} <- memory #${src}` };
    }
    case "MemFill": {
      const mem = r.readU32();
      return { imm: { kind: "memfill", mem }, text: `memory #${mem}` };
    }
    case "ElemIdx": {
      const elem = r.readU32();
      const table = r.readU32();
      return { imm: { kind: "elemidx", elem, table }, text: `elem #${elem}, table #${table}` };
    }
    case "Table2": {
      const dst = r.readU32();
      const src = r.readU32();
      return { imm: { kind: "table2", dst, src }, text: `table #${dst} <- table #${src}` };
    }
    case "Special": {
      if (code === 0x11 || code === 0x13) {
        const type = r.readU32();
        const table = r.readU32();
        return {
          imm: { kind: "call_indirect", type, table },
          text: `type #${type}, table #${table}`,
        };
      }
      if (code === 0xd0) {
        const heapType = r.readU8();
        return {
          imm: { kind: "ref_null", heapType },
          text: valtypeName(heapType),
        };
      }
      return { imm: null, text: "" };
    }
    default:
      throw new WasmDecodeError(`unsupported immediate kind ${String(immKind)}`, r.pos);
  }
}

function readConstExpr(r) {
  // Const expressions contain const/global.get/ref.null/ref.func and end.
  // Parse with the normal immediate decoder; stop at end.
  for (;;) {
    const op = r.readU8();
    if (op === 0x0b) return;
    const info = opcodeInfo(op);
    if (!info) throw new WasmDecodeError(`unsupported opcode 0x${op.toString(16)} in const expression`, r.pos - 1);
    parseImmediate(r, op, info.imm);
  }
}

function decodeInstructions(bytes, bodyStart, bodyEnd) {
  const r = new Reader(bytes, bodyStart, bodyEnd);
  const localsCount = r.readU32();
  const locals = [];
  let localCount = 0;
  for (let i = 0; i < localsCount; i++) {
    const count = r.readU32();
    const vt = r.readU8();
    localCount += count;
    locals.push({ count, valtype: vt, valtypeName: valtypeName(vt) });
  }
  const instrs = [];
  let depth = 0;
  let index = 0;
  for (;;) {
    if (r.pos >= bodyEnd) throw new WasmDecodeError("function body ended without final end", r.pos);
    const offset = r.pos;
    const opcodeByte = r.readU8();
    if (opcodeByte === 0xfd || opcodeByte === 0xfe || opcodeByte === 0xfb) {
      throw new WasmDecodeError(
        `unsupported prefix 0x${opcodeByte.toString(16)} (SIMD/atomics/GC are fail-closed)`,
        offset,
      );
    }
    let code = opcodeByte;
    let subopcode = null;
    if (opcodeByte === 0xfc) {
      subopcode = r.readU32();
      if (subopcode > 0xff) {
        throw new WasmDecodeError(
          `unsupported 0xfc subopcode 0x${subopcode.toString(16)}`,
          offset,
        );
      }
      code = 0xfc00 + subopcode;
    }
    const info = opcodeInfo(code);
    if (!info) {
      throw new WasmDecodeError(`unsupported opcode 0x${code.toString(16)}`, offset);
    }
    const { imm, text } = parseImmediate(r, code, info.imm);
    const instr = {
      index,
      offset,
      bodyOffset: offset - bodyStart,
      opcode: opcodeByte,
      subopcode,
      code,
      name: info.name,
      imm,
      immText: text,
      feature: info.feature,
      klass: info.klass,
    };
    instrs.push(instr);
    index++;
    if (opcodeByte === 0x02 || opcodeByte === 0x03 || opcodeByte === 0x04) depth++;
    else if (opcodeByte === 0x0b) {
      if (depth === 0) break;
      depth--;
    }
  }
  return { locals, localCount, instrs, bodyStart, bodyEnd, size: bodyEnd - bodyStart };
}

function decodeCodeBodies(bytes, start, end, declaredFunctions, diagnostics) {
  const r = new Reader(bytes, start, end);
  const count = r.readU32();
  const out = [];
  for (let i = 0; i < count; i++) {
    const bodySize = r.readU32();
    const bodyStart = r.pos;
    const bodyEnd = bodyStart + bodySize;
    if (bodyEnd > end) throw new WasmDecodeError("function body exceeds code section", bodyStart);
    let body;
    try {
      body = decodeInstructions(bytes, bodyStart, bodyEnd);
    } catch (err) {
      if (!(err instanceof WasmDecodeError)) throw err;
      diagnostics.push({
        severity: "warning",
        code: "decode/function",
        message: `function ${i}: ${err.message}`,
        func: i,
        offset: err.offset,
      });
      body = { locals: [], localCount: 0, instrs: [], bodyStart, bodyEnd, size: bodySize, decodeError: err.message };
    }
    // Advance to the declared body end even if decoding stopped early.
    r.pos = bodyEnd;
    out.push(body);
  }
  if (count !== declaredFunctions) {
    diagnostics.push({
      severity: "warning",
      code: "decode/code-count",
      message: `code section has ${count} bodies but function section declares ${declaredFunctions}`,
      offset: start,
    });
  }
  return out;
}

function buildControlTree(instrs) {
  const root = {
    id: "f-root",
    type: "func",
    startIndex: 0,
    endIndex: Math.max(0, instrs.length - 1),
    elseIndex: -1,
    children: [],
    elseChildren: [],
    instr: null,
  };
  const stack = [root];
  const current = () => stack[stack.length - 1];
  const add = (node) => {
    const top = current();
    if (top.type === "if" && top.elseIndex >= 0) top.elseChildren.push(node);
    else top.children.push(node);
  };

  for (const instr of instrs) {
    switch (instr.opcode) {
      case 0x02:
      case 0x03:
      case 0x04: {
        const node = {
          id: `b${instr.index}`,
          type: instr.opcode === 0x02 ? "block" : instr.opcode === 0x03 ? "loop" : "if",
          startIndex: instr.index,
          endIndex: -1,
          elseIndex: -1,
          children: [],
          elseChildren: [],
          instr,
        };
        add(node);
        stack.push(node);
        break;
      }
      case 0x05: {
        const top = current();
        if (top.type !== "if" || top.elseIndex >= 0) {
          // Tolerate malformed input; the decoder is not a validator.
          add({ id: `x${instr.index}`, type: "instr", instr });
        } else {
          top.elseIndex = instr.index;
        }
        break;
      }
      case 0x0b: {
        if (stack.length > 1) {
          const node = stack.pop();
          node.endIndex = instr.index;
        }
        break;
      }
      default:
        add({ id: `i${instr.index}`, type: "instr", instr });
    }
  }
  return root;
}

function resolveBranches(root, diagnostics, funcIndex) {
  const stack = [];
  const walk = (node) => {
    if (node.type === "func" || node.type === "block" || node.type === "loop" || node.type === "if") {
      stack.push(node);
      const lists = [node.children, node.elseChildren];
      for (const list of lists) {
        for (const child of list) {
          if (child.type === "instr") resolveInstr(child.instr);
          else walk(child);
        }
      }
      stack.pop();
    }
  };

  const resolve = (depth) => {
    const target = stack[stack.length - 1 - depth];
    if (!target) {
      diagnostics.push({
        severity: "warning",
        code: "decode/branch-depth",
        message: `function ${funcIndex}: branch depth ${depth} exceeds the enclosing labels`,
        func: funcIndex,
        offset: -1,
      });
      return null;
    }
    return {
      id: target.id,
      type: target.type,
      label: `${target.type}#${target.startIndex}`,
      startIndex: target.startIndex,
      endIndex: target.endIndex,
    };
  };

  const resolveInstr = (instr) => {
    switch (instr.opcode) {
      case 0x0c:
      case 0x0d:
      case 0xd5:
      case 0xd6: {
        const depth = instr.imm?.kind === "idx" ? instr.imm.value : null;
        if (depth !== null) instr.targets = [resolve(depth)];
        break;
      }
      case 0x0e: {
        const imm = instr.imm;
        if (imm?.kind === "br_table") {
          instr.targets = [...imm.labels, imm.fallback].map((d) => resolve(d));
        }
        break;
      }
      default:
        break;
    }
  };

  walk(root);
}

function callTargets(instr, functionIndexSpace) {
  const targets = [];
  if (instr.opcode === 0x10 || instr.opcode === 0x12) {
    if (instr.imm?.kind === "idx") targets.push({ index: instr.imm.value, kind: "direct" });
  } else if (instr.opcode === 0x11 || instr.opcode === 0x13) {
    targets.push({ index: null, kind: "indirect" });
  }
  return targets;
}

function addFeature(features, key, evidence) {
  if (!features.has(key)) features.set(key, { key, evidence: [] });
  const item = features.get(key);
  if (item.evidence.length < 8) item.evidence.push(evidence);
}

function detectFeatures(module, diagnostics) {
  const features = new Map();
  for (const type of module.types) {
    if (type.results.length > 1) addFeature(features, "Mvp", "multi-value function type");
  }
  if (module.start !== null) addFeature(features, "Mvp", "start section");
  const opcodeCounts = new Map();
  for (const func of module.definedFunctions) {
    if (!func.body) continue;
    for (const instr of func.body.instrs) {
      opcodeCounts.set(instr.code, (opcodeCounts.get(instr.code) ?? 0) + 1);
      if (instr.feature && instr.feature !== "Mvp") {
        addFeature(features, instr.feature, `${instr.name} at func ${func.index} offset ${instr.offset}`);
      }
      if (instr.imm?.kind === "blocktype" && instr.imm.blockKind === "typeidx") {
        addFeature(features, "Mvp", `type-index block type at func ${func.index}`);
      }
    }
  }
  return { features, opcodeCounts };
}

export function decodeModule(input) {
  const bytes = input instanceof Uint8Array ? input : new Uint8Array(input);
  const diagnostics = [];
  if (bytes.length < 8) throw new WasmDecodeError("module is shorter than the 8-byte header", 0);
  if (bytes[0] !== 0x00 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d) {
    throw new WasmDecodeError("bad magic number (expected \\0asm)", 0);
  }
  const version =
    bytes[4] | (bytes[5] << 8) | (bytes[6] << 16) | (bytes[7] << 24);
  if (version !== 1) throw new WasmDecodeError(`unsupported binary version ${version}`, 4);

  const module = {
    bytes,
    version,
    sections: [],
    types: [],
    imports: [],
    funcTypeIndices: [],
    tables: [],
    memories: [],
    globals: [],
    exports: [],
    start: null,
    codes: [],
    customs: [],
    dataSegments: 0,
    elementSegments: 0,
    importedFunctions: [],
    definedFunctions: [],
    functions: [],
    diagnostics,
  };

  const r = new Reader(bytes, 8);
  while (r.pos < r.end) {
    const sectionOffset = r.pos;
    const id = r.readU8();
    const size = r.readU32();
    const payloadStart = r.pos;
    const payloadEnd = payloadStart + size;
    if (payloadEnd > bytes.length) {
      throw new WasmDecodeError(`section ${id} exceeds the module size`, sectionOffset);
    }
    const section = {
      id,
      name: SECTION_NAMES[id] ?? `unknown(${id})`,
      offset: sectionOffset,
      payloadOffset: payloadStart,
      size,
      count: null,
    };
    const sr = new Reader(bytes, payloadStart, payloadEnd);
    switch (id) {
      case 0: {
        const name = sr.readName();
        module.customs.push({ name, offset: sectionOffset, size });
        section.customName = name;
        break;
      }
      case 1: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) {
          const form = sr.readU8();
          if (form !== 0x60) throw new WasmDecodeError(`unsupported type form 0x${form.toString(16)}`, sr.pos - 1);
          const params = readVecValtypes(sr);
          const results = readVecValtypes(sr);
          module.types.push({ params, results });
        }
        break;
      }
      case 2: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) {
          const moduleName = sr.readName();
          const fieldName = sr.readName();
          const kind = sr.readU8();
          const descOffset = sr.pos;
          let desc = null;
          if (kind === 0x00) {
            desc = { typeIndex: sr.readU32() };
          } else if (kind === 0x01) {
            desc = readTableType(sr);
          } else if (kind === 0x02) {
            desc = readLimits(sr);
          } else if (kind === 0x03) {
            desc = readGlobalType(sr);
          } else {
            throw new WasmDecodeError(`unsupported import kind 0x${kind.toString(16)}`, sr.pos - 1);
          }
          module.imports.push({
            index: i,
            module: moduleName,
            field: fieldName,
            kind,
            kindName: KIND_NAMES[kind] ?? `kind(${kind})`,
            desc,
            offset: descOffset,
          });
        }
        break;
      }
      case 3: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) module.funcTypeIndices.push(sr.readU32());
        break;
      }
      case 4: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) module.tables.push(readTableType(sr));
        break;
      }
      case 5: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) module.memories.push(readLimits(sr));
        break;
      }
      case 6: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) {
          const global = readGlobalType(sr);
          const initStart = sr.pos;
          readConstExpr(sr);
          module.globals.push({ ...global, initOffset: initStart, initSize: sr.pos - initStart });
        }
        break;
      }
      case 7: {
        const n = sr.readU32();
        section.count = n;
        for (let i = 0; i < n; i++) {
          const name = sr.readName();
          const kind = sr.readU8();
          const index = sr.readU32();
          module.exports.push({
            name,
            kind,
            kindName: KIND_NAMES[kind] ?? `kind(${kind})`,
            index,
          });
        }
        break;
      }
      case 8: {
        module.start = sr.readU32();
        section.count = 1;
        break;
      }
      case 9: {
        const n = sr.readU32();
        module.elementSegments = n;
        section.count = n;
        break; // payload is not decoded; the count is enough for the inspector
      }
      case 10: {
        module.codes = decodeCodeBodies(bytes, payloadStart, payloadEnd, module.funcTypeIndices.length, diagnostics);
        section.count = module.codes.length;
        break;
      }
      case 11: {
        const n = sr.readU32();
        module.dataSegments = n;
        section.count = n;
        for (let i = 0; i < n; i++) {
          const flags = sr.readU32();
          if (flags === 0) {
            readConstExpr(sr);
            const len = sr.readU32();
            sr.skip(len);
          } else if (flags === 1) {
            const len = sr.readU32();
            sr.skip(len);
          } else if (flags === 2) {
            sr.readU32(); // memory index
            readConstExpr(sr);
            const len = sr.readU32();
            sr.skip(len);
          } else {
            throw new WasmDecodeError(`unsupported data segment flags ${flags}`, sr.pos);
          }
        }
        break;
      }
      case 12: {
        section.count = sr.readU32();
        break;
      }
      default: {
        diagnostics.push({
          severity: "warning",
          code: "decode/section",
          message: `unknown section id ${id}; payload skipped`,
          offset: sectionOffset,
        });
      }
    }
    // Keep the reader aligned even if a decoder consumed less than declared.
    sr.pos = payloadEnd;
    r.pos = payloadEnd;
    const previousSectionId = module.sections.at(-1)?.id ?? 0;
    if (id !== 0 && previousSectionId !== 0 && id < previousSectionId) {
      diagnostics.push({
        severity: "warning",
        code: "decode/section-order",
        message: `section ${id} appears after a higher-numbered section`,
        offset: sectionOffset,
      });
    }
    module.sections.push(section);
  }

  // Function space: imports first, then defined functions.
  const importedFuncs = module.imports.filter((imp) => imp.kind === 0x00);
  module.importedFunctions = importedFuncs.map((imp, i) => ({
    index: i,
    imported: true,
    typeIndex: imp.desc?.typeIndex ?? null,
    module: imp.module,
    field: imp.field,
    exportNames: [],
  }));
  const base = importedFuncs.length;
  module.definedFunctions = module.funcTypeIndices.map((typeIndex, i) => ({
    index: base + i,
    codeIndex: i,
    imported: false,
    typeIndex,
    body: module.codes[i] ?? null,
    exportNames: [],
  }));
  module.functions = [...module.importedFunctions, ...module.definedFunctions];

  for (const exp of module.exports) {
    if (exp.kind === 0x00) {
      const fn = module.functions[exp.index];
      if (fn) fn.exportNames.push(exp.name);
      else {
        diagnostics.push({
          severity: "warning",
          code: "decode/export-index",
          message: `export ${exp.name} references missing function ${exp.index}`,
          offset: -1,
        });
      }
    }
  }

  // Resolve control edges per defined function.
  for (const fn of module.definedFunctions) {
    if (!fn.body) continue;
    fn.tree = buildControlTree(fn.body.instrs);
    resolveBranches(fn.tree, diagnostics, fn.index);
    fn.calls = [];
    for (const instr of fn.body.instrs) {
      for (const target of callTargets(instr, module.functions)) {
        fn.calls.push({
          instr: instr.index,
          offset: instr.offset,
          opcode: instr.name,
          target: target.index,
          kind: target.kind,
          targetName:
            target.kind === "direct"
              ? symbolName(module, target.index)
              : "indirect (table)",
        });
      }
    }
  }

  const { features, opcodeCounts } = detectFeatures(module, diagnostics);
  module.features = features;
  module.opcodeCounts = opcodeCounts;
  module.stats = {
    bytes: bytes.length,
    sections: module.sections.length,
    types: module.types.length,
    imports: module.imports.length,
    importedFunctions: module.importedFunctions.length,
    definedFunctions: module.definedFunctions.length,
    functions: module.functions.length,
    tables: module.tables.length,
    memories: module.memories.length,
    globals: module.globals.length,
    exports: module.exports.length,
    dataSegments: module.dataSegments,
    elementSegments: module.elementSegments,
    customSections: module.customs.length,
    instructions: module.definedFunctions.reduce((n, f) => n + (f.body?.instrs.length ?? 0), 0),
  };
  return module;
}

export function symbolName(module, index) {
  const fn = module.functions[index];
  if (!fn) return `func #${index} (missing)`;
  if (fn.exportNames.length > 0) return fn.exportNames.join(", ");
  if (fn.imported) return `${fn.module}.${fn.field}`;
  return `func ${index} (unexported)`;
}

export function functionLabel(module, index) {
  const fn = module.functions[index];
  if (!fn) return `func #${index}`;
  const type = module.types[fn.typeIndex];
  const sig = type ? formatSignature(type) : "";
  return `func ${index}${sig ? ` ${sig}` : ""}`;
}

export function formatSignature(type) {
  if (!type) return "";
  const map = (list) => list.map((t) => t.name ?? valtypeName(t.byte)).join(", ");
  return `(${map(type.params)}) -> (${map(type.results)})`;
}

export function validateModuleShape(module) {
  const issues = [];
  for (const fn of module.functions) {
    if (fn.typeIndex !== null && fn.typeIndex >= module.types.length) {
      issues.push({ severity: "warning", message: `function ${fn.index} references missing type ${fn.typeIndex}` });
    }
  }
  for (const exp of module.exports) {
    const limit =
      exp.kind === 0
        ? module.functions.length
        : exp.kind === 1
          ? module.tables.length
          : exp.kind === 2
            ? module.memories.length
            : module.globals.length;
    if (exp.index >= limit) {
      issues.push({ severity: "warning", message: `export ${exp.name} index ${exp.index} is out of range` });
    }
  }
  return issues;
}
