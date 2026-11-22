function _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
function _M0TPB9ArrayViewGUsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
function $oob() {
  throw new Error("Index out of bounds");
}
function _M0TPB13StringBuilder(param0) {
  this.val = param0;
}
const _M0FPB12random__seed = () => {
  if (globalThis.crypto?.getRandomValues) {
    const array = new Uint32Array(1);
    globalThis.crypto.getRandomValues(array);
    return array[0] | 0; // Convert to signed 32
  } else {
    return Math.floor(Math.random() * 0x100000000) | 0; // Fallback to Math.random
  }
};
function _M0TPC16string10StringView(param0, param1, param2) {
  this.str = param0;
  this.start = param1;
  this.end = param2;
}
const _M0FPB19int__to__string__js = (x, radix) => {
  return x.toString(radix);
};
const _M0FPB21int64__to__string__js = (num, radix) => BigInt.asIntN(64, num).toString(radix);
function _M0DTPC16result6ResultGuRPB7FailureE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPB7FailureE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGuRPB7FailureE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPB7FailureE2Ok.prototype.$tag = 1;
function _M0DTPC15error5Error60moonbitlang_2fcore_2fbuiltin_2eSnapshotError_2eSnapshotError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error60moonbitlang_2fcore_2fbuiltin_2eSnapshotError_2eSnapshotError.prototype.$tag = 11;
function _M0DTPC15error5Error58moonbitlang_2fcore_2fbuiltin_2eInspectError_2eInspectError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error58moonbitlang_2fcore_2fbuiltin_2eInspectError_2eInspectError.prototype.$tag = 10;
function _M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError.prototype.$tag = 9;
function _M0DTPC15error5Error126zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error126zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest.prototype.$tag = 8;
function _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed.prototype.$tag = 7;
function _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported.prototype.$tag = 6;
function _M0DTPC15error5Error64zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eExportCollision(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error64zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eExportCollision.prototype.$tag = 5;
function _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel.prototype.$tag = 4;
function _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded.prototype.$tag = 3;
function _M0DTPC15error5Error57zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eInternal(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error57zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eInternal.prototype.$tag = 2;
function _M0DTPC15error5Error60moonbitlang_2fcore_2fencoding_2futf8_2eMalformed_2eMalformed(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error60moonbitlang_2fcore_2fencoding_2futf8_2eMalformed_2eMalformed.prototype.$tag = 1;
function _M0DTPC15error5Error48moonbitlang_2fcore_2fbuiltin_2eFailure_2eFailure(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error48moonbitlang_2fcore_2fbuiltin_2eFailure_2eFailure.prototype.$tag = 0;
class $PanicError extends Error {}
function $panic() {
  throw new $PanicError();
}
function $makebytes(a, b) {
  const arr = new Uint8Array(a);
  if (b !== 0) {
    arr.fill(b);
  }
  return arr;
}
function _M0DTPC16result6ResultGuRPC15error5ErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPC15error5ErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPC15error5ErrorE2Ok.prototype.$tag = 1;
const _M0MPB7JSArray4push = (arr, val) => { arr.push(val); };
function $make_array_len_and_init(a, b) {
  const arr = new Array(a);
  arr.fill(b);
  return arr;
}
function _M0TPB3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(param0, param1, param2, param3, param4, param5, param6) {
  this.entries = param0;
  this.size = param1;
  this.capacity = param2;
  this.capacity_mask = param3;
  this.grow_at = param4;
  this.head = param5;
  this.tail = param6;
}
function _M0TPB3MapGiUWEuQRPC15error5ErrorNsEE(param0, param1, param2, param3, param4, param5, param6) {
  this.entries = param0;
  this.size = param1;
  this.capacity = param2;
  this.capacity_mask = param3;
  this.grow_at = param4;
  this.head = param5;
  this.tail = param6;
}
function _M0TPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(param0, param1, param2, param3, param4, param5) {
  this.prev = param0;
  this.next = param1;
  this.psl = param2;
  this.hash = param3;
  this.key = param4;
  this.value = param5;
}
function _M0TPB5EntryGiUWEuQRPC15error5ErrorNsEE(param0, param1, param2, param3, param4, param5) {
  this.prev = param0;
  this.next = param1;
  this.psl = param2;
  this.hash = param3;
  this.key = param4;
  this.value = param5;
}
function _M0TPC15bytes9BytesView(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
const $bytes_literal$0 = new Uint8Array();
const _M0FPC28encoding4utf816encode__utf8__js = (() => {
   const encoder = new TextEncoder();
   return function(src, start, len, bom) {
     const end = start + len;
     const encoded = encoder.encode(src.slice(start, end));
     if (!bom) {
       return encoded;
     }
     const result = new Uint8Array(encoded.length + 3);
     result[0] = 0xEF;
     result[1] = 0xBB;
     result[2] = 0xBF;
     result.set(encoded, 3);
     return result;
   };
 })();
const _M0FPC28encoding4utf816decode__utf8__js = ((preserveBOMDecoder, dropBOMDecoder) => function(bytes, start, len, preserveBOM) {
   try {
     const end = start + len;
     const slice = bytes.subarray(start, end);
     const decoder = preserveBOM ? preserveBOMDecoder : dropBOMDecoder;
     return [decoder.decode(slice)];
   } catch (_) {
     return [];
   }
 })(
   new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }),
   new TextDecoder("utf-8", { fatal: true, ignoreBOM: false }),
 );
const _M0FPC28encoding4utf823decode__utf8__lossy__js = ((preserveBOMDecoder, dropBOMDecoder) => function(bytes, start, len, preserveBOM) {
   const end = start + len;
   const slice = bytes.subarray(start, end);
   const decoder = preserveBOM ? preserveBOMDecoder : dropBOMDecoder;
   return decoder.decode(slice);
 })(
   new TextDecoder("utf-8", { ignoreBOM: true }),
   new TextDecoder("utf-8", { ignoreBOM: false }),
 );
function _M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4cert6Sha256(param0, param1, param2, param3) {
  this.h = param0;
  this.buffer = param1;
  this.buffered = param2;
  this.total_len = param3;
}
function _M0TPB8MutLocalGiE(param0) {
  this.val = param0;
}
function _M0TPB9ArrayViewGyE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
function _M0TPB8MutLocalGbE(param0) {
  this.val = param0;
}
function _M0TPB8MutLocalGlE(param0) {
  this.val = param0;
}
function _M0TP411zhanshishan9liwenfuel3src4cert11Certificate(param0, param1, param2, param3, param4, param5, param6, param7, param8) {
  this.spec = param0;
  this.rule_id = param1;
  this.policy = param2;
  this.emit = param3;
  this.start_fuel = param4;
  this.max_segment_cost = param5;
  this.orig_sha256 = param6;
  this.erased_sha256 = param7;
  this.tool = param8;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo(param0, param1, param2, param3, param4) {
  this.name = param0;
  this.opcode = param1;
  this.imm = param2;
  this.feature = param3;
  this.class = param4;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm7OpIndex(param0) {
  this.table = param0;
}
function _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TPB8MutLocalGjE(param0) {
  this.val = param0;
}
function _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TPB8MutLocalGmE(param0) {
  this.val = param0;
}
function _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TPB9ArrayViewGcE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
function _M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None() {}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None.prototype.$tag = 0;
const _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__ = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None();
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3U32(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3U32.prototype.$tag = 1;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx.prototype.$tag = 2;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2.prototype.$tag = 3;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7BrTable(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7BrTable.prototype.$tag = 4;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32.prototype.$tag = 5;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64.prototype.$tag = 6;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F32Bits(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F32Bits.prototype.$tag = 7;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F64Bits(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F64Bits.prototype.$tag = 8;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm6MemArg(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm6MemArg.prototype.$tag = 9;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType.prototype.$tag = 10;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect.prototype.$tag = 11;
function _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7RefType(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7RefType.prototype.$tag = 12;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(param0, param1, param2, param3) {
  this.opcode = param0;
  this.name = param1;
  this.imm = param2;
  this.offset = param3;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm12InstrDecoder(param0) {
  this.index = param0;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm6Reader(param0, param1) {
  this.data = param0;
  this.pos = param1;
}
function _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4wasm9LocalDecl(param0, param1) {
  this.count = param0;
  this.valtype = param1;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(param0, param1) {
  this.locals = param0;
  this.instrs = param1;
}
function _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4wasm6Custom(param0, param1) {
  this.name = param0;
  this.payload = param1;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm6Export(param0, param1, param2) {
  this.name = param0;
  this.kind = param1;
  this.index = param2;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm6Import(param0, param1, param2, param3) {
  this.module_name = param0;
  this.field_name = param1;
  this.kind = param2;
  this.desc = param3;
}
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TPB8MutLocalGOiE(param0) {
  this.val = param0;
}
function _M0TP411zhanshishan9liwenfuel3src4wasm6Module(param0, param1, param2, param3, param4, param5, param6, param7, param8) {
  this.types = param0;
  this.imports = param1;
  this.funcs = param2;
  this.globals = param3;
  this.exports = param4;
  this.start = param5;
  this.codes = param6;
  this.passthrough = param7;
  this.customs = param8;
}
function _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(param0, param1, param2) {
  this.static_costs = param0;
  this.import_call_cost = param1;
  this.name = param2;
}
function _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(param0, param1, param2, param3) {
  this.exact = param0;
  this.cost = param1;
  this.prefix = param2;
  this.check_lazy = param3;
}
function $bytes_equal(a, b) {
    if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) return false;
  }
  return true;
}
function _M0TP411zhanshishan9liwenfuel3src6verify9Violation(param0, param1, param2, param3) {
  this.code = param0;
  this.func = param1;
  this.offset = param2;
  this.message = param3;
}
const $bytes_literal$1 = new Uint8Array([96,0,1,126]);
const $bytes_literal$2 = new Uint8Array([96,1,126,0]);
const $bytes_literal$3 = new Uint8Array([96,0,1,127]);
function _M0TPB8MutLocalGOzE(param0) {
  this.val = param0;
}
function _M0TP411zhanshishan9liwenfuel3src6verify3Abi(param0, param1, param2, param3, param4, param5, param6, param7, param8, param9, param10, param11, param12, param13, param14, param15, param16) {
  this.constants_ok = param0;
  this.fuel_global = param1;
  this.status_global = param2;
  this.exhaust_func = param3;
  this.dyn_grow = param4;
  this.dyn_bulk8 = param5;
  this.dyn_bulk1 = param6;
  this.fuel_get = param7;
  this.fuel_set = param8;
  this.status = param9;
  this.exhaust_body_ok = param10;
  this.fuel_get_body_ok = param11;
  this.fuel_set_body_ok = param12;
  this.status_body_ok = param13;
  this.dyn_grow_body_ok = param14;
  this.dyn_bulk8_body_ok = param15;
  this.dyn_bulk1_body_ok = param16;
}
function _M0TPB8MutLocalGRP411zhanshishan9liwenfuel3src6verify3AbiE(param0) {
  this.val = param0;
}
function _M0TP411zhanshishan9liwenfuel3src6verify9FragMatch(param0, param1, param2, param3) {
  this.kind = param0;
  this.amount = param1;
  this.target = param2;
  this.len = param3;
}
function _M0TP411zhanshishan9liwenfuel3src6verify6SegReq(param0, param1, param2, param3) {
  this.start = param0;
  this.cost = param1;
  this.is_loop_head = param2;
  this.is_entry = param3;
}
function _M0TP411zhanshishan9liwenfuel3src6verify6Charge(param0, param1, param2) {
  this.pos = param0;
  this.amount = param1;
  this.has_check = param2;
}
function _M0TP411zhanshishan9liwenfuel3src6verify10ScanResult(param0, param1, param2, param3, param4, param5) {
  this.erased = param0;
  this.charges = param1;
  this.segments = param2;
  this.max_segment_cost = param3;
  this.stray = param4;
  this.dyn_calls = param5;
}
function _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(param0, param1, param2, param3, param4, param5, param6) {
  this.ok = param0;
  this.violations = param1;
  this.functions_checked = param2;
  this.charge_points = param3;
  this.max_segment_cost = param4;
  this.has_original = param5;
  this.erased_sha256 = param6;
}
function _M0TPB8MutLocalGsE(param0) {
  this.val = param0;
}
const $bytes_literal$4 = new Uint8Array([0,97,115,109,1,0,0,0]);
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok.prototype.$tag = 1;
const _M0MP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBitTestDriverInternalTestEntry8filename = (entry) => entry[0];
const _M0MP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBitTestDriverInternalTestEntry5index = (entry) => entry[1];
const _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test42moonbit__test__driver__internal__js__catch = (f, on_err) => {
   try {
     f()
   } catch (err) {
     const msg = err.stack.toString()
     on_err(msg)
   }
 };
const _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test38moonbit__test__driver__js__parse__args = () => {
  try {
    let testParams = []
    // check if there is command line argument
    if (process.argv.length > 2) {
      const testArgs = JSON.parse(process.argv[2])
      testParams = testArgs.file_and_index.flatMap(([file, ranges]) => {
        let arr = []
        for (let range of ranges) {
          for (let i = range.start; i < range.end; i++) {
            arr.push([file, i])
          }
        }
        return arr
      })
      return testParams
    }
  } catch (error) {
    console.error('failed to parse args: ', error.message)
    process.exit(1)
  }
};
const _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger = { method_0: _M0IPB13StringBuilderPB6Logger13write__string, method_1: _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE, method_2: _M0IPB13StringBuilderPB6Logger11write__view, method_3: _M0IPB13StringBuilderPB6Logger11write__char, method_4: _M0IP016_24default__implPB6Logger28write__string__interpolationGRPB13StringBuilderE, method_5: _M0IP016_24default__implPB6Logger5writeGRPB13StringBuilderE };
function _M0FP15Error10to__string(_e) {
  switch (_e.$tag) {
    case 10: {
      return "moonbitlang/core/builtin.InspectError.InspectError";
    }
    case 3: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.LimitExceeded";
    }
    case 1: {
      return "moonbitlang/core/encoding/utf8.Malformed.Malformed";
    }
    case 5: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.ExportCollision";
    }
    case 0: {
      return _M0IP016_24default__implPB4Show10to__stringGRPB7FailureE(_e);
    }
    case 8: {
      return "zhanshishan/liwenfuel/src/verify_blackbox_test.MoonBitTestDriverInternalSkipTest.MoonBitTestDriverInternalSkipTest";
    }
    case 7: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Malformed";
    }
    case 11: {
      return "moonbitlang/core/builtin.SnapshotError.SnapshotError";
    }
    case 2: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Internal";
    }
    case 6: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Unsupported";
    }
    case 9: {
      return "zhanshishan/liwenfuel/src/verify_blackbox_test.MoonBitTestDriverInternalJsError.MoonBitTestDriverInternalJsError";
    }
    default: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.CostModel";
    }
  }
}
(() => {
})();
const _M0FPB4seed = _M0FPB12random__seed();
const _bind = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test43____test__7665726966795f746573742e6d6274__0, _1: ["T4 verify: minimal valid module passes"] } }];
const _bind$2 = [{ _0: "verify_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind, 0, 1), undefined) }];
const _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test48moonbit__test__driver__internal__no__args__tests = _M0MPB3Map3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(new _M0TPB9ArrayViewGUsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$2, 0, 1), undefined);
function _M0MPB6Logger13write__objectGsE(self, obj) {
  _M0IP016_24default__implPB4Show6outputGsE(obj, self);
}
function _M0IPB7FailurePB4Show6output(_x_5675, _x_5676) {
  const _Failure = _x_5675;
  const _$42$arg_5677 = _Failure._0;
  _x_5676.method_table.method_0(_x_5676.self, "Failure(");
  _M0MPB6Logger13write__objectGsE(_x_5676, _$42$arg_5677);
  _x_5676.method_table.method_0(_x_5676.self, ")");
}
function _M0FPB4rotl(x, r) {
  return x << r | (x >>> (32 - r | 0) | 0);
}
function _M0FPB13consume4__acc(acc, input) {
  return Math.imul(_M0FPB4rotl((acc >>> 0) + ((Math.imul(input, -1028477379) | 0) >>> 0) | 0, 17), 668265263) | 0;
}
function _M0FPB13clamp__offset(offset, len) {
  return offset < 0 ? 0 : offset > len ? len : offset;
}
function _M0MPC15array10FixedArray12unsafe__blitGyE(dst, dst_offset, src, src_offset, len) {
  if (dst === src && dst_offset < src_offset) {
    let _tmp = 0;
    while (true) {
      const i = _tmp;
      if (i < len) {
        const _tmp$2 = dst_offset + i | 0;
        const _tmp$3 = src_offset + i | 0;
        if (_tmp$2 >>> 0 < dst.length) {
          dst[_tmp$2] = _tmp$3 >>> 0 < src.length ? src[_tmp$3] : $oob();
        } else {
          $oob();
        }
        _tmp = i + 1 | 0;
        continue;
      } else {
        return;
      }
    }
  } else {
    let _tmp = len - 1 | 0;
    let _tmp$2 = len > 0;
    while (true) {
      const i = _tmp;
      const _more = _tmp$2;
      if (_more) {
        const _tmp$3 = dst_offset + i | 0;
        const _tmp$4 = src_offset + i | 0;
        if (_tmp$3 >>> 0 < dst.length) {
          dst[_tmp$3] = _tmp$4 >>> 0 < src.length ? src[_tmp$4] : $oob();
        } else {
          $oob();
        }
        _tmp = i - 1 | 0;
        _tmp$2 = i > 0;
        continue;
      } else {
        return;
      }
    }
  }
}
function _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGyEE(dst, dst_offset, src, src_offset, len) {
  if (dst === src && dst_offset < src_offset) {
    let _tmp = 0;
    while (true) {
      const i = _tmp;
      if (i < len) {
        const _tmp$2 = dst_offset + i | 0;
        const _tmp$3 = src_offset + i | 0;
        if (_tmp$2 >>> 0 < dst.length) {
          dst[_tmp$2] = _tmp$3 >>> 0 < src.length ? src[_tmp$3] : $oob();
        } else {
          $oob();
        }
        _tmp = i + 1 | 0;
        continue;
      } else {
        return;
      }
    }
  } else {
    let _tmp = len - 1 | 0;
    let _tmp$2 = len > 0;
    while (true) {
      const i = _tmp;
      const _more = _tmp$2;
      if (_more) {
        const _tmp$3 = dst_offset + i | 0;
        const _tmp$4 = src_offset + i | 0;
        if (_tmp$3 >>> 0 < dst.length) {
          dst[_tmp$3] = _tmp$4 >>> 0 < src.length ? src[_tmp$4] : $oob();
        } else {
          $oob();
        }
        _tmp = i - 1 | 0;
        _tmp$2 = i > 0;
        continue;
      } else {
        return;
      }
    }
  }
}
function _M0MPB18UninitializedArray12unsafe__blitGyE(dst, dst_offset, src, src_offset, len) {
  _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGyEE(dst, dst_offset, src, src_offset, len);
}
function _M0MPB18UninitializedArray23unsafe__make__and__blitGyE(src, allocate_len, src_offset, dst_offset, blit_len) {
  const dst = new Uint8Array(allocate_len);
  _M0MPB18UninitializedArray12unsafe__blitGyE(dst, dst_offset, src, src_offset, blit_len);
  return dst;
}
function _M0MPB13StringBuilder13write__objectGsE(self, obj) {
  _M0IP016_24default__implPB4Show6outputGsE(obj, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPB13StringBuilder13write__objectGiE(self, obj) {
  _M0IP016_24default__implPB4Show6outputGiE(obj, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPB13StringBuilder13write__objectGbE(self, obj) {
  _M0IP016_24default__implPB4Show6outputGbE(obj, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPB13StringBuilder13write__objectGRPB9SourceLocE(self, obj) {
  _M0IPB9SourceLocPB4Show6output(obj, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(self, obj) {
  _M0IPC16string10StringViewPB4Show6output(obj, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPB13StringBuilder21StringBuilder_2einner(size_hint) {
  return new _M0TPB13StringBuilder("");
}
function _M0MPB13StringBuilder10to__string(self) {
  return self.val;
}
function _M0IPB13StringBuilderPB6Logger11write__char(self, ch) {
  self.val = `${self.val}${String.fromCodePoint(ch)}`;
}
function _M0IPB13StringBuilderPB6Logger13write__string(self, str) {
  self.val = `${self.val}${str}`;
}
function _M0MPC16uint166UInt1622is__leading__surrogate(self) {
  return self >= 55296 && self <= 56319;
}
function _M0MPC16uint166UInt1623is__trailing__surrogate(self) {
  return self >= 56320 && self <= 57343;
}
function _M0MPC16uint646UInt648to__byte(self) {
  return (Number(BigInt.asIntN(32, self)) | 0) & 255;
}
function _M0IPC16uint166UInt16PB2Eq5equal(self, that) {
  return self === that;
}
function _M0IPC16uint166UInt16PB2Eq10not__equal(self, that) {
  return self !== that;
}
function _M0MPC14uint4UInt10to__uint64(self) {
  return BigInt.asUintN(64, BigInt(self >>> 0));
}
function _M0IP016_24default__implPB2Eq10not__equalGsE(x, y) {
  return !(x === y);
}
function _M0FPB14avalanche__acc(acc) {
  let acc$2 = acc;
  acc$2 = acc$2 ^ (acc$2 >>> 15 | 0);
  acc$2 = Math.imul(acc$2, -2048144777) | 0;
  acc$2 = acc$2 ^ (acc$2 >>> 13 | 0);
  acc$2 = Math.imul(acc$2, -1028477379) | 0;
  acc$2 = acc$2 ^ (acc$2 >>> 16 | 0);
  return acc$2;
}
function _M0FPB13finalize__acc(acc) {
  return _M0FPB14avalanche__acc(acc);
}
function _M0IP016_24default__implPB6Logger28write__string__interpolationGRPB13StringBuilderE(self, show) {
  show.method_table.method_0(show.self, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0IP016_24default__implPB6Logger5writeGRPB13StringBuilderE(self, show) {
  show.method_table.method_0(show.self, { self: self, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
}
function _M0MPC16string6String21clamped__view_2einner(self, start, end) {
  const len = self.length;
  let lo = start < 0 ? 0 : start > len ? len : start;
  let hi;
  if (end === undefined) {
    hi = len;
  } else {
    const _Some = end;
    const _e = _Some;
    hi = _e < 0 ? 0 : _e > len ? len : _e;
  }
  if (lo > 0 && (lo < len && (_M0MPC16uint166UInt1623is__trailing__surrogate(self.charCodeAt(lo)) && _M0MPC16uint166UInt1622is__leading__surrogate(self.charCodeAt(lo - 1 | 0))))) {
    lo = lo + 1 | 0;
  }
  if (hi > 0 && (hi < len && (_M0MPC16uint166UInt1623is__trailing__surrogate(self.charCodeAt(hi)) && _M0MPC16uint166UInt1622is__leading__surrogate(self.charCodeAt(hi - 1 | 0))))) {
    hi = hi - 1 | 0;
  }
  return lo >= hi ? new _M0TPC16string10StringView(self, lo, lo) : new _M0TPC16string10StringView(self, lo, hi);
}
function _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE(self, value, start, len) {
  _M0IPB13StringBuilderPB6Logger11write__view(self, _M0MPC16string6String21clamped__view_2einner(value, start, start + len | 0));
}
function _M0MPC16string10StringView4data(self) {
  return self.str;
}
function _M0MPC16string10StringView13start__offset(self) {
  return self.start;
}
function _M0IP016_24default__implPB4Show6outputGsE(self, logger) {
  logger.method_table.method_0(logger.self, _M0IPC16string6StringPB4Show10to__string(self));
}
function _M0IP016_24default__implPB4Show6outputGiE(self, logger) {
  logger.method_table.method_0(logger.self, _M0IPC13int3IntPB4Show10to__string(self));
}
function _M0IP016_24default__implPB4Show6outputGbE(self, logger) {
  logger.method_table.method_0(logger.self, _M0IPC14bool4BoolPB4Show10to__string(self));
}
function _M0IP016_24default__implPB4Show10to__stringGRPB7FailureE(self) {
  const logger = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0IPB7FailurePB4Show6output(self, { self: logger, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger });
  return _M0MPB13StringBuilder10to__string(logger);
}
function _M0MPC13int3Int18to__string_2einner(self, radix) {
  return _M0FPB19int__to__string__js(self, radix);
}
function _M0MPC15int645Int6418to__string_2einner(self, radix) {
  return _M0FPB21int64__to__string__js(self, radix);
}
function _M0FPB4failGuE(msg, loc) {
  const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(9);
  _M0MPB13StringBuilder13write__objectGRPB9SourceLocE(_string_builder, loc);
  _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " FAILED: ");
  _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, msg);
  return new _M0DTPC16result6ResultGuRPB7FailureE3Err(new _M0DTPC15error5Error48moonbitlang_2fcore_2fbuiltin_2eFailure_2eFailure(_M0MPB13StringBuilder10to__string(_string_builder)));
}
function _M0MPC14uint4UInt8to__byte(self) {
  return self & 255;
}
function _M0MPC16string10StringView9to__owned(self) {
  return self.str.substring(self.start, self.end);
}
function _M0IPC16string10StringViewPB4Show6output(self, logger) {
  logger.method_table.method_2(logger.self, self);
}
function _M0MPC16string6String11from__array(chars) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner(Math.imul(chars.end - chars.start | 0, 4) | 0);
  const _bind$3 = chars.end - chars.start | 0;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const c = chars.buf[chars.start + _ | 0];
      _M0IPB13StringBuilderPB6Logger11write__char(buf, c);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPB13StringBuilder10to__string(buf);
}
function _M0IPB13StringBuilderPB6Logger11write__view(self, str) {
  self.val = `${self.val}${_M0MPC16string10StringView9to__owned(str)}`;
}
function _M0IPC16string6StringPB4Show10to__string(self) {
  return self;
}
function _M0FPB13assert__false(x, msg, loc) {
  if (x) {
    let fail_msg;
    if (msg === undefined) {
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(15);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGbE(_string_builder, x);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "` is not false");
      const _bind$3 = _M0MPB13StringBuilder10to__string(_string_builder);
      const msg$2 = new _M0TPC16string10StringView(_bind$3, 0, _bind$3.length);
      fail_msg = msg$2;
    } else {
      const _Some = msg;
      const _msg = _Some;
      fail_msg = _msg;
    }
    return _M0FPB4failGuE(fail_msg, loc);
  } else {
    return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
  }
}
function _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGcE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGiE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGyE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC14byte4Byte8to__uint(self) {
  return self;
}
function _M0MPC14byte4Byte10to__uint64(self) {
  return _M0MPC14uint4UInt10to__uint64(_M0MPC14byte4Byte8to__uint(self));
}
function _M0IPC14bool4BoolPB4Show10to__string(self) {
  return self ? "true" : "false";
}
function _M0IPC13int3IntPB4Show10to__string(self) {
  return _M0MPC13int3Int18to__string_2einner(self, 10);
}
function _M0MPC16option6Option6unwrapGRPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(self) {
  if (self === undefined) {
    return $panic();
  } else {
    const _Some = self;
    return _Some;
  }
}
function _M0MPC16option6Option10unwrap__orGsE(self, default_) {
  if (self === undefined) {
    return default_;
  } else {
    const _Some = self;
    const _t = _Some;
    return _t;
  }
}
function _M0FPB21calc__grow__threshold(capacity) {
  if (16 === 0) {
    $panic();
  }
  return (Math.imul(capacity, 13) | 0) / 16 | 0;
}
function _M0MPC13int3Int20next__power__of__two(self) {
  if (self >= 0) {
    if (self <= 1) {
      return 1;
    }
    if (self > 1073741824) {
      return 1073741824;
    }
    return (2147483647 >> (Math.clz32(self - 1 | 0) - 1 | 0)) + 1 | 0;
  } else {
    return $panic();
  }
}
function _M0FPB8new__mapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(capacity) {
  const capacity$2 = _M0MPC13int3Int20next__power__of__two(capacity);
  const _bind$3 = capacity$2 - 1 | 0;
  const _bind$4 = _M0FPB21calc__grow__threshold(capacity$2);
  const _bind$5 = $make_array_len_and_init(capacity$2, undefined);
  const _bind$6 = undefined;
  return new _M0TPB3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$5, 0, capacity$2, _bind$3, _bind$4, _bind$6, -1);
}
function _M0FPB8new__mapGiUWEuQRPC15error5ErrorNsEE(capacity) {
  const capacity$2 = _M0MPC13int3Int20next__power__of__two(capacity);
  const _bind$3 = capacity$2 - 1 | 0;
  const _bind$4 = _M0FPB21calc__grow__threshold(capacity$2);
  const _bind$5 = $make_array_len_and_init(capacity$2, undefined);
  const _bind$6 = undefined;
  return new _M0TPB3MapGiUWEuQRPC15error5ErrorNsEE(_bind$5, 0, capacity$2, _bind$3, _bind$4, _bind$6, -1);
}
function _M0FPB21capacity__for__length(length) {
  let capacity = _M0MPC13int3Int20next__power__of__two(length);
  if (length > _M0FPB21calc__grow__threshold(capacity)) {
    capacity = Math.imul(capacity, 2) | 0;
  }
  return capacity;
}
function _M0MPC13int3Int3max(self, other) {
  return self > other ? self : other;
}
function _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry) {
  const _bind$3 = self.tail;
  if (_bind$3 === -1) {
    self.head = entry;
  } else {
    const _tmp = self.entries;
    _M0MPC16option6Option6unwrapGRPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$3 >>> 0 < _tmp.length ? _tmp[_bind$3] : $oob()).next = entry;
  }
  self.tail = idx;
  self.entries[idx] = entry;
  self.size = self.size + 1 | 0;
}
function _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry) {
  const _bind$3 = self.tail;
  if (_bind$3 === -1) {
    self.head = entry;
  } else {
    const _tmp = self.entries;
    _M0MPC16option6Option6unwrapGRPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$3 >>> 0 < _tmp.length ? _tmp[_bind$3] : $oob()).next = entry;
  }
  self.tail = idx;
  self.entries[idx] = entry;
  self.size = self.size + 1 | 0;
}
function _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry, new_idx) {
  const _bind$3 = entry.next;
  if (_bind$3 === undefined) {
    self.tail = new_idx;
  } else {
    const _Some = _bind$3;
    const _next = _Some;
    _next.prev = new_idx;
  }
  self.entries[new_idx] = entry;
}
function _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry, new_idx) {
  const _bind$3 = entry.next;
  if (_bind$3 === undefined) {
    self.tail = new_idx;
  } else {
    const _Some = _bind$3;
    const _next = _Some;
    _next.prev = new_idx;
  }
  self.entries[new_idx] = entry;
}
function _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry) {
  let _tmp = entry.psl + 1 | 0;
  let _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
  let _tmp$3 = entry;
  while (true) {
    const psl = _tmp;
    const idx$2 = _tmp$2;
    const entry$2 = _tmp$3;
    const _bind$3 = self.entries[idx$2];
    if (_bind$3 === undefined) {
      entry$2.psl = psl;
      _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry$2, idx$2);
      return;
    } else {
      const _Some = _bind$3;
      const _curr_entry = _Some;
      if (psl > _curr_entry.psl) {
        entry$2.psl = psl;
        _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry$2, idx$2);
        _tmp = _curr_entry.psl + 1 | 0;
        _tmp$2 = (idx$2 + 1 | 0) & self.capacity_mask;
        _tmp$3 = _curr_entry;
        continue;
      } else {
        _tmp = psl + 1 | 0;
        _tmp$2 = (idx$2 + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, entry) {
  let _tmp = entry.psl + 1 | 0;
  let _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
  let _tmp$3 = entry;
  while (true) {
    const psl = _tmp;
    const idx$2 = _tmp$2;
    const entry$2 = _tmp$3;
    const _bind$3 = self.entries[idx$2];
    if (_bind$3 === undefined) {
      entry$2.psl = psl;
      _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry$2, idx$2);
      return;
    } else {
      const _Some = _bind$3;
      const _curr_entry = _Some;
      if (psl > _curr_entry.psl) {
        entry$2.psl = psl;
        _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry$2, idx$2);
        _tmp = _curr_entry.psl + 1 | 0;
        _tmp$2 = (idx$2 + 1 | 0) & self.capacity_mask;
        _tmp$3 = _curr_entry;
        continue;
      } else {
        _tmp = psl + 1 | 0;
        _tmp$2 = (idx$2 + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map20rehash__place__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, outer) {
  const hash = outer.hash;
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      outer.psl = psl;
      outer.prev = self.tail;
      _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, outer);
      return undefined;
    } else {
      const _Some = _bind$3;
      const _curr = _Some;
      if (psl > _curr.psl) {
        _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, _curr);
        outer.psl = psl;
        outer.prev = self.tail;
        _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, outer);
        return undefined;
      } else {
        _tmp = psl + 1 | 0;
        _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map20rehash__place__entryGiUWEuQRPC15error5ErrorNsEE(self, outer) {
  const hash = outer.hash;
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      outer.psl = psl;
      outer.prev = self.tail;
      _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, outer);
      return undefined;
    } else {
      const _Some = _bind$3;
      const _curr = _Some;
      if (psl > _curr.psl) {
        _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, _curr);
        outer.psl = psl;
        outer.prev = self.tail;
        _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, outer);
        return undefined;
      } else {
        _tmp = psl + 1 | 0;
        _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map4growGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self) {
  const old_head = self.head;
  const new_capacity = self.capacity << 1;
  self.entries = $make_array_len_and_init(new_capacity, undefined);
  self.capacity = new_capacity;
  self.capacity_mask = new_capacity - 1 | 0;
  self.grow_at = _M0FPB21calc__grow__threshold(self.capacity);
  self.size = 0;
  self.head = undefined;
  self.tail = -1;
  let _tmp = old_head;
  while (true) {
    const x = _tmp;
    if (x === undefined) {
      return;
    } else {
      const _Some = x;
      const _e = _Some;
      const next_in_chain = _e.next;
      _e.next = undefined;
      _M0MPB3Map20rehash__place__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, _e);
      _tmp = next_in_chain;
      continue;
    }
  }
}
function _M0MPB3Map4growGiUWEuQRPC15error5ErrorNsEE(self) {
  const old_head = self.head;
  const new_capacity = self.capacity << 1;
  self.entries = $make_array_len_and_init(new_capacity, undefined);
  self.capacity = new_capacity;
  self.capacity_mask = new_capacity - 1 | 0;
  self.grow_at = _M0FPB21calc__grow__threshold(self.capacity);
  self.size = 0;
  self.head = undefined;
  self.tail = -1;
  let _tmp = old_head;
  while (true) {
    const x = _tmp;
    if (x === undefined) {
      return;
    } else {
      const _Some = x;
      const _e = _Some;
      const next_in_chain = _e.next;
      _e.next = undefined;
      _M0MPB3Map20rehash__place__entryGiUWEuQRPC15error5ErrorNsEE(self, _e);
      _tmp = next_in_chain;
      continue;
    }
  }
}
function _M0MPB3Map15set__with__hashGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key, value, hash) {
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      if (self.size >= self.grow_at) {
        _M0MPB3Map4growGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self);
        _tmp = 0;
        _tmp$2 = hash & self.capacity_mask;
        continue;
      }
      const _bind$4 = self.tail;
      const _bind$5 = undefined;
      const entry = new _M0TPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$4, _bind$5, psl, hash, key, value);
      _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry);
      return undefined;
    } else {
      const _Some = _bind$3;
      const _curr_entry = _Some;
      if (_curr_entry.hash === hash && _curr_entry.key === key) {
        _curr_entry.value = value;
        return undefined;
      }
      if (psl > _curr_entry.psl) {
        if (self.size >= self.grow_at) {
          _M0MPB3Map4growGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self);
          _tmp = 0;
          _tmp$2 = hash & self.capacity_mask;
          continue;
        }
        _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, _curr_entry);
        const _bind$4 = self.tail;
        const _bind$5 = undefined;
        const entry = new _M0TPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$4, _bind$5, psl, hash, key, value);
        _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry);
        return undefined;
      }
      _tmp = psl + 1 | 0;
      _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPB3Map15set__with__hashGiUWEuQRPC15error5ErrorNsEE(self, key, value, hash) {
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      if (self.size >= self.grow_at) {
        _M0MPB3Map4growGiUWEuQRPC15error5ErrorNsEE(self);
        _tmp = 0;
        _tmp$2 = hash & self.capacity_mask;
        continue;
      }
      const _bind$4 = self.tail;
      const _bind$5 = undefined;
      const entry = new _M0TPB5EntryGiUWEuQRPC15error5ErrorNsEE(_bind$4, _bind$5, psl, hash, key, value);
      _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry);
      return undefined;
    } else {
      const _Some = _bind$3;
      const _curr_entry = _Some;
      if (_curr_entry.hash === hash && _curr_entry.key === key) {
        _curr_entry.value = value;
        return undefined;
      }
      if (psl > _curr_entry.psl) {
        if (self.size >= self.grow_at) {
          _M0MPB3Map4growGiUWEuQRPC15error5ErrorNsEE(self);
          _tmp = 0;
          _tmp$2 = hash & self.capacity_mask;
          continue;
        }
        _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, _curr_entry);
        const _bind$4 = self.tail;
        const _bind$5 = undefined;
        const entry = new _M0TPB5EntryGiUWEuQRPC15error5ErrorNsEE(_bind$4, _bind$5, psl, hash, key, value);
        _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry);
        return undefined;
      }
      _tmp = psl + 1 | 0;
      _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPB3Map3setGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key, value) {
  _M0MPB3Map15set__with__hashGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key, value, _M0IPC16string6StringPB4Hash4hash(key));
}
function _M0MPB3Map3setGiUWEuQRPC15error5ErrorNsEE(self, key, value) {
  _M0MPB3Map15set__with__hashGiUWEuQRPC15error5ErrorNsEE(self, key, value, _M0IPC13int3IntPB4Hash4hash(key));
}
function _M0MPB3Map3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(arr, capacity) {
  const length = arr.end - arr.start | 0;
  let capacity$2;
  if (capacity === undefined) {
    capacity$2 = length === 0 ? 8 : _M0FPB21capacity__for__length(length);
  } else {
    const _Some = capacity;
    const _capacity = _Some;
    capacity$2 = _M0MPC13int3Int3max(_capacity, _M0FPB21capacity__for__length(length));
  }
  const m = _M0FPB8new__mapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(capacity$2);
  const _bind$3 = arr.end - arr.start | 0;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const e = arr.buf[arr.start + _ | 0];
      _M0MPB3Map3setGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(m, e._0, e._1);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return m;
}
function _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(arr, capacity) {
  const length = arr.end - arr.start | 0;
  let capacity$2;
  if (capacity === undefined) {
    capacity$2 = length === 0 ? 8 : _M0FPB21capacity__for__length(length);
  } else {
    const _Some = capacity;
    const _capacity = _Some;
    capacity$2 = _M0MPC13int3Int3max(_capacity, _M0FPB21capacity__for__length(length));
  }
  const m = _M0FPB8new__mapGiUWEuQRPC15error5ErrorNsEE(capacity$2);
  const _bind$3 = arr.end - arr.start | 0;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const e = arr.buf[arr.start + _ | 0];
      _M0MPB3Map3setGiUWEuQRPC15error5ErrorNsEE(m, e._0, e._1);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return m;
}
function _M0MPB3Map3getGiUWEuQRPC15error5ErrorNsEE(self, key) {
  const hash = _M0IPC13int3IntPB4Hash4hash(key);
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const i = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
      const _entry = _Some;
      if (_entry.hash === hash && _entry.key === key) {
        return _entry.value;
      }
      if (i > _entry.psl) {
        return undefined;
      }
      _tmp = i + 1 | 0;
      _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPB3Map3getGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key) {
  const hash = _M0IPC16string6StringPB4Hash4hash(key);
  let _tmp = 0;
  let _tmp$2 = hash & self.capacity_mask;
  while (true) {
    const i = _tmp;
    const idx = _tmp$2;
    const _bind$3 = self.entries[idx];
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
      const _entry = _Some;
      if (_entry.hash === hash && _entry.key === key) {
        return _entry.value;
      }
      if (i > _entry.psl) {
        return undefined;
      }
      _tmp = i + 1 | 0;
      _tmp$2 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0IPC14byte4BytePB2Eq5equal(self, that) {
  return self === that;
}
function _M0MPC15int645Int649from__int(i) {
  return BigInt.asUintN(64, BigInt(i));
}
function _M0IPC16string6StringPB4Hash4hash(self) {
  let acc = (_M0FPB4seed >>> 0) + (374761393 >>> 0) | 0;
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      acc = (acc >>> 0) + (4 >>> 0) | 0;
      const v = self.charCodeAt(i);
      acc = _M0FPB13consume4__acc(acc, v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB13finalize__acc(acc);
}
function _M0IPC13int3IntPB4Hash4hash(self) {
  const acc = (((_M0FPB4seed >>> 0) + (374761393 >>> 0) | 0) >>> 0) + (4 >>> 0) | 0;
  return _M0FPB13finalize__acc(_M0FPB13consume4__acc(acc, self));
}
function _M0MPB18UninitializedArray19unsafe__blit__fixedGyE(dst, dst_offset, src, src_offset, len) {
  let _tmp = len - 1 | 0;
  let _tmp$2 = len > 0;
  while (true) {
    const i = _tmp;
    const _more = _tmp$2;
    if (_more) {
      const _tmp$3 = dst_offset + i | 0;
      const _tmp$4 = src_offset + i | 0;
      if (_tmp$3 >>> 0 < dst.length) {
        dst[_tmp$3] = _tmp$4 >>> 0 < src.length ? src[_tmp$4] : $oob();
      } else {
        $oob();
      }
      _tmp = i - 1 | 0;
      _tmp$2 = i > 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FPB7printlnGsE(input) {
  console.log(_M0IPC16string6StringPB4Show10to__string(input));
}
function _M0MPC15bytes5Bytes21clamped__view_2einner(self, start, end) {
  const len = self.length;
  const lo = _M0FPB13clamp__offset(start, len);
  let hi;
  if (end === undefined) {
    hi = len;
  } else {
    const _Some = end;
    const _end = _Some;
    hi = _M0FPB13clamp__offset(_end, len);
  }
  const count = hi > lo ? hi - lo | 0 : 0;
  return new _M0TPC15bytes9BytesView(self, lo, lo + count | 0);
}
function _M0MPC15bytes9BytesView21clamped__view_2einner(self, start, end) {
  const len = self.end - self.start | 0;
  const lo = _M0FPB13clamp__offset(start, len);
  let hi;
  if (end === undefined) {
    hi = len;
  } else {
    const _Some = end;
    const _end = _Some;
    hi = _M0FPB13clamp__offset(_end, len);
  }
  const count = hi > lo ? hi - lo | 0 : 0;
  const _bind$3 = self.buf;
  const _bind$4 = self.start + lo | 0;
  return new _M0TPC15bytes9BytesView(_bind$3, _bind$4, _bind$4 + count | 0);
}
function _M0MPC15bytes9BytesView4data(self) {
  return self.buf;
}
function _M0MPC15bytes9BytesView13start__offset(self) {
  return self.start;
}
function _M0MPC15array10FixedArray17blit__from__bytes(self, bytes_offset, src, src_offset, length) {
  const len1 = self.length;
  const len2 = src.length;
  if (length >= 0 && (bytes_offset >= 0 && (bytes_offset <= len1 && (length <= (len1 - bytes_offset | 0) && (src_offset >= 0 && (src_offset <= len2 && length <= (len2 - src_offset | 0))))))) {
    _M0MPC15array10FixedArray12unsafe__blitGyE(self, bytes_offset, src, src_offset, length);
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15bytes9BytesView9to__owned(self) {
  if ((self.end - self.start | 0) === self.buf.length) {
    return self.buf;
  }
  const bytes = $makebytes(self.end - self.start | 0, 0);
  _M0MPC15array10FixedArray17blit__from__bytes(bytes, 0, self.buf, _M0MPC15bytes9BytesView13start__offset(self), self.end - self.start | 0);
  return bytes;
}
function _M0MPC15bytes5Bytes11from__array(arr) {
  const len = arr.end - arr.start | 0;
  if (len === 0) {
    return $bytes_literal$0;
  }
  const result = _M0MPB18UninitializedArray23unsafe__make__and__blitGyE(arr.buf, len, arr.start, 0, len);
  return result;
}
function _M0MPC15array5Array44unsafe__make__and__blit__from__fixed_2einnerGyE(src, allocate_len, len, src_offset, dst_offset) {
  const dst = new Array(allocate_len);
  _M0MPB18UninitializedArray19unsafe__blit__fixedGyE(dst, dst_offset, src, src_offset, len);
  return dst;
}
function _M0MPC15bytes5Bytes9to__array(self) {
  const len = self.length;
  return _M0MPC15array5Array44unsafe__make__and__blit__from__fixed_2einnerGyE(self, len, len, 0, 0);
}
function _M0IPB9SourceLocPB4Show6output(self, logger) {
  logger.method_table.method_0(logger.self, self);
}
function _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGbE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGcE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGiE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGOiE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGyE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array3setGbE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array3setGOiE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array3setGyE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array3setGORP411zhanshishan9liwenfuel3src4wasm6OpInfoE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array3setGiE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array4makeGbE(len, elem) {
  const arr = new Array(len);
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      arr[i] = elem;
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGOiE(len, elem) {
  const arr = new Array(len);
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      arr[i] = elem;
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGyE(len, elem) {
  const arr = new Array(len);
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      arr[i] = elem;
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGORP411zhanshishan9liwenfuel3src4wasm6OpInfoE(len, elem) {
  const arr = new Array(len);
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      arr[i] = elem;
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGiE(len, elem) {
  const arr = new Array(len);
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      arr[i] = elem;
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0FPC28encoding4utf814encode_2einner(str, bom) {
  return _M0FPC28encoding4utf816encode__utf8__js(_M0MPC16string10StringView4data(str), _M0MPC16string10StringView13start__offset(str), str.end - str.start | 0, bom);
}
function _M0FPC28encoding4utf821utf8__find__malformed(src, src_offset, src_length) {
  const view = _M0MPC15bytes5Bytes21clamped__view_2einner(src, src_offset, src_offset + src_length | 0);
  let _tmp = view;
  while (true) {
    const bytes = _tmp;
    let malformed;
    _L: {
      let rest;
      _L$2: {
        let rest$2;
        _L$3: {
          let rest$3;
          _L$4: {
            let rest$4;
            _L$5: {
              if ((bytes.end - bytes.start | 0) === 0) {
                return -1;
              } else {
                if ((bytes.end - bytes.start | 0) >= 8) {
                  const _x = bytes.buf[bytes.start];
                  if (_x <= 127) {
                    const _x$2 = bytes.buf[bytes.start + 1 | 0];
                    if (_x$2 <= 127) {
                      const _x$3 = bytes.buf[bytes.start + 2 | 0];
                      if (_x$3 <= 127) {
                        const _x$4 = bytes.buf[bytes.start + 3 | 0];
                        if (_x$4 <= 127) {
                          const _x$5 = bytes.buf[bytes.start + 4 | 0];
                          if (_x$5 <= 127) {
                            const _x$6 = bytes.buf[bytes.start + 5 | 0];
                            if (_x$6 <= 127) {
                              const _x$7 = bytes.buf[bytes.start + 6 | 0];
                              if (_x$7 <= 127) {
                                const _x$8 = bytes.buf[bytes.start + 7 | 0];
                                if (_x$8 <= 127) {
                                  const _x$9 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 8 | 0, bytes.end);
                                  _tmp = _x$9;
                                  continue;
                                } else {
                                  const _x$9 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                                  rest$4 = _x$9;
                                  break _L$5;
                                }
                              } else {
                                const _x$8 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                                rest$4 = _x$8;
                                break _L$5;
                              }
                            } else {
                              const _x$7 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                              rest$4 = _x$7;
                              break _L$5;
                            }
                          } else {
                            const _x$6 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                            rest$4 = _x$6;
                            break _L$5;
                          }
                        } else {
                          const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                          rest$4 = _x$5;
                          break _L$5;
                        }
                      } else {
                        const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                        rest$4 = _x$4;
                        break _L$5;
                      }
                    } else {
                      const _x$3 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                      rest$4 = _x$3;
                      break _L$5;
                    }
                  } else {
                    if (_x >= 194 && _x <= 223) {
                      const _x$2 = bytes.buf[bytes.start + 1 | 0];
                      if (_x$2 >= 128 && _x$2 <= 191) {
                        const _x$3 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 2 | 0, bytes.end);
                        rest$3 = _x$3;
                        break _L$4;
                      } else {
                        malformed = bytes;
                        break _L;
                      }
                    } else {
                      if (_x === 224) {
                        const _x$2 = bytes.buf[bytes.start + 1 | 0];
                        if (_x$2 >= 160 && _x$2 <= 191) {
                          const _x$3 = bytes.buf[bytes.start + 2 | 0];
                          if (_x$3 >= 128 && _x$3 <= 191) {
                            const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                            rest$2 = _x$4;
                            break _L$3;
                          } else {
                            malformed = bytes;
                            break _L;
                          }
                        } else {
                          malformed = bytes;
                          break _L;
                        }
                      } else {
                        if (_x >= 225 && _x <= 236) {
                          const _x$2 = bytes.buf[bytes.start + 1 | 0];
                          if (_x$2 >= 128 && _x$2 <= 191) {
                            const _x$3 = bytes.buf[bytes.start + 2 | 0];
                            if (_x$3 >= 128 && _x$3 <= 191) {
                              const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                              rest$2 = _x$4;
                              break _L$3;
                            } else {
                              malformed = bytes;
                              break _L;
                            }
                          } else {
                            malformed = bytes;
                            break _L;
                          }
                        } else {
                          if (_x === 237) {
                            const _x$2 = bytes.buf[bytes.start + 1 | 0];
                            if (_x$2 >= 128 && _x$2 <= 159) {
                              const _x$3 = bytes.buf[bytes.start + 2 | 0];
                              if (_x$3 >= 128 && _x$3 <= 191) {
                                const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                rest$2 = _x$4;
                                break _L$3;
                              } else {
                                malformed = bytes;
                                break _L;
                              }
                            } else {
                              malformed = bytes;
                              break _L;
                            }
                          } else {
                            if (_x >= 238 && _x <= 239) {
                              const _x$2 = bytes.buf[bytes.start + 1 | 0];
                              if (_x$2 >= 128 && _x$2 <= 191) {
                                const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                if (_x$3 >= 128 && _x$3 <= 191) {
                                  const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                  rest$2 = _x$4;
                                  break _L$3;
                                } else {
                                  malformed = bytes;
                                  break _L;
                                }
                              } else {
                                malformed = bytes;
                                break _L;
                              }
                            } else {
                              if (_x === 240) {
                                const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                if (_x$2 >= 144 && _x$2 <= 191) {
                                  const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                  if (_x$3 >= 128 && _x$3 <= 191) {
                                    const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                    if (_x$4 >= 128 && _x$4 <= 191) {
                                      const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                      rest = _x$5;
                                      break _L$2;
                                    } else {
                                      malformed = bytes;
                                      break _L;
                                    }
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                } else {
                                  malformed = bytes;
                                  break _L;
                                }
                              } else {
                                if (_x >= 241 && _x <= 243) {
                                  const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                  if (_x$2 >= 128 && _x$2 <= 191) {
                                    const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                    if (_x$3 >= 128 && _x$3 <= 191) {
                                      const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                      if (_x$4 >= 128 && _x$4 <= 191) {
                                        const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                        rest = _x$5;
                                        break _L$2;
                                      } else {
                                        malformed = bytes;
                                        break _L;
                                      }
                                    } else {
                                      malformed = bytes;
                                      break _L;
                                    }
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                } else {
                                  if (_x === 244) {
                                    const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                    if (_x$2 >= 128 && _x$2 <= 143) {
                                      const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                      if (_x$3 >= 128 && _x$3 <= 191) {
                                        const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                        if (_x$4 >= 128 && _x$4 <= 191) {
                                          const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                          rest = _x$5;
                                          break _L$2;
                                        } else {
                                          malformed = bytes;
                                          break _L;
                                        }
                                      } else {
                                        malformed = bytes;
                                        break _L;
                                      }
                                    } else {
                                      malformed = bytes;
                                      break _L;
                                    }
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                } else {
                  const _x = bytes.buf[bytes.start];
                  if (_x >= 0 && _x <= 127) {
                    const _x$2 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 1 | 0, bytes.end);
                    rest$4 = _x$2;
                    break _L$5;
                  } else {
                    if ((bytes.end - bytes.start | 0) >= 2) {
                      if (_x >= 194 && _x <= 223) {
                        const _x$2 = bytes.buf[bytes.start + 1 | 0];
                        if (_x$2 >= 128 && _x$2 <= 191) {
                          const _x$3 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 2 | 0, bytes.end);
                          rest$3 = _x$3;
                          break _L$4;
                        } else {
                          (bytes.end - bytes.start | 0) >= 3;
                          malformed = bytes;
                          break _L;
                        }
                      } else {
                        if ((bytes.end - bytes.start | 0) >= 3) {
                          if (_x === 224) {
                            const _x$2 = bytes.buf[bytes.start + 1 | 0];
                            if (_x$2 >= 160 && _x$2 <= 191) {
                              const _x$3 = bytes.buf[bytes.start + 2 | 0];
                              if (_x$3 >= 128 && _x$3 <= 191) {
                                const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                rest$2 = _x$4;
                                break _L$3;
                              } else {
                                malformed = bytes;
                                break _L;
                              }
                            } else {
                              malformed = bytes;
                              break _L;
                            }
                          } else {
                            if (_x >= 225 && _x <= 236) {
                              const _x$2 = bytes.buf[bytes.start + 1 | 0];
                              if (_x$2 >= 128 && _x$2 <= 191) {
                                const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                if (_x$3 >= 128 && _x$3 <= 191) {
                                  const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                  rest$2 = _x$4;
                                  break _L$3;
                                } else {
                                  malformed = bytes;
                                  break _L;
                                }
                              } else {
                                malformed = bytes;
                                break _L;
                              }
                            } else {
                              if (_x === 237) {
                                const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                if (_x$2 >= 128 && _x$2 <= 159) {
                                  const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                  if (_x$3 >= 128 && _x$3 <= 191) {
                                    const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                    rest$2 = _x$4;
                                    break _L$3;
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                } else {
                                  malformed = bytes;
                                  break _L;
                                }
                              } else {
                                if (_x >= 238 && _x <= 239) {
                                  const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                  if (_x$2 >= 128 && _x$2 <= 191) {
                                    const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                    if (_x$3 >= 128 && _x$3 <= 191) {
                                      const _x$4 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
                                      rest$2 = _x$4;
                                      break _L$3;
                                    } else {
                                      malformed = bytes;
                                      break _L;
                                    }
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                } else {
                                  if ((bytes.end - bytes.start | 0) >= 4) {
                                    if (_x === 240) {
                                      const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                      if (_x$2 >= 144 && _x$2 <= 191) {
                                        const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                        if (_x$3 >= 128 && _x$3 <= 191) {
                                          const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                          if (_x$4 >= 128 && _x$4 <= 191) {
                                            const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                            rest = _x$5;
                                            break _L$2;
                                          } else {
                                            malformed = bytes;
                                            break _L;
                                          }
                                        } else {
                                          malformed = bytes;
                                          break _L;
                                        }
                                      } else {
                                        malformed = bytes;
                                        break _L;
                                      }
                                    } else {
                                      if (_x >= 241 && _x <= 243) {
                                        const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                        if (_x$2 >= 128 && _x$2 <= 191) {
                                          const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                          if (_x$3 >= 128 && _x$3 <= 191) {
                                            const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                            if (_x$4 >= 128 && _x$4 <= 191) {
                                              const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                              rest = _x$5;
                                              break _L$2;
                                            } else {
                                              malformed = bytes;
                                              break _L;
                                            }
                                          } else {
                                            malformed = bytes;
                                            break _L;
                                          }
                                        } else {
                                          malformed = bytes;
                                          break _L;
                                        }
                                      } else {
                                        if (_x === 244) {
                                          const _x$2 = bytes.buf[bytes.start + 1 | 0];
                                          if (_x$2 >= 128 && _x$2 <= 143) {
                                            const _x$3 = bytes.buf[bytes.start + 2 | 0];
                                            if (_x$3 >= 128 && _x$3 <= 191) {
                                              const _x$4 = bytes.buf[bytes.start + 3 | 0];
                                              if (_x$4 >= 128 && _x$4 <= 191) {
                                                const _x$5 = new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 4 | 0, bytes.end);
                                                rest = _x$5;
                                                break _L$2;
                                              } else {
                                                malformed = bytes;
                                                break _L;
                                              }
                                            } else {
                                              malformed = bytes;
                                              break _L;
                                            }
                                          } else {
                                            malformed = bytes;
                                            break _L;
                                          }
                                        } else {
                                          malformed = bytes;
                                          break _L;
                                        }
                                      }
                                    }
                                  } else {
                                    malformed = bytes;
                                    break _L;
                                  }
                                }
                              }
                            }
                          }
                        } else {
                          malformed = bytes;
                          break _L;
                        }
                      }
                    } else {
                      malformed = bytes;
                      break _L;
                    }
                  }
                }
              }
            }
            _tmp = rest$4;
            continue;
          }
          _tmp = rest$3;
          continue;
        }
        _tmp = rest$2;
        continue;
      }
      _tmp = rest;
      continue;
    }
    return _M0MPC15bytes9BytesView13start__offset(malformed) - src_offset | 0;
  }
}
function _M0FPC28encoding4utf825strict__malformed__suffix(bytes) {
  const input = _M0MPC15bytes9BytesView4data(bytes);
  const src_offset = _M0MPC15bytes9BytesView13start__offset(bytes);
  const src_length = bytes.end - bytes.start | 0;
  const malformed_offset = _M0FPC28encoding4utf821utf8__find__malformed(input, src_offset, src_length);
  return _M0MPC15bytes9BytesView21clamped__view_2einner(bytes, malformed_offset, undefined);
}
function _M0FPC28encoding4utf815drop__utf8__bom(bytes, ignore_bom) {
  _L: {
    if (ignore_bom) {
      _L$2: {
        if ((bytes.end - bytes.start | 0) >= 3) {
          const _x = bytes.buf[bytes.start];
          if (_x === 239) {
            const _x$2 = bytes.buf[bytes.start + 1 | 0];
            if (_x$2 === 187) {
              const _x$3 = bytes.buf[bytes.start + 2 | 0];
              if (_x$3 === 191) {
                return new _M0TPC15bytes9BytesView(bytes.buf, bytes.start + 3 | 0, bytes.end);
              } else {
                break _L$2;
              }
            } else {
              break _L$2;
            }
          } else {
            break _L$2;
          }
        } else {
          break _L$2;
        }
      }
      break _L;
    } else {
      break _L;
    }
  }
  return bytes;
}
function _M0FPC28encoding4utf814decode_2einner(bytes, ignore_bom) {
  const result = _M0FPC28encoding4utf816decode__utf8__js(_M0MPC15bytes9BytesView4data(bytes), _M0MPC15bytes9BytesView13start__offset(bytes), bytes.end - bytes.start | 0, !ignore_bom);
  if (result.length === 1) {
    return new _M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE2Ok(0 >>> 0 < result.length ? result[0] : $oob());
  } else {
    const bytes$2 = _M0FPC28encoding4utf815drop__utf8__bom(bytes, ignore_bom);
    return new _M0DTPC16result6ResultGsRPC28encoding4utf89MalformedE3Err(new _M0DTPC15error5Error60moonbitlang_2fcore_2fencoding_2futf8_2eMalformed_2eMalformed(_M0FPC28encoding4utf825strict__malformed__suffix(bytes$2)));
  }
}
function _M0FPC28encoding4utf821decode__lossy_2einner(bytes, ignore_bom) {
  return _M0FPC28encoding4utf823decode__utf8__lossy__js(_M0MPC15bytes9BytesView4data(bytes), _M0MPC15bytes9BytesView13start__offset(bytes), bytes.end - bytes.start | 0, !ignore_bom);
}
function _M0FP411zhanshishan9liwenfuel3src4cert8k__table() {
  return [1116352408, 1899447441, -1245643825, -373957723, 961987163, 1508970993, -1841331548, -1424204075, -670586216, 310598401, 607225278, 1426881987, 1925078388, -2132889090, -1680079193, -1046744716, -459576895, -272742522, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, -1740746414, -1473132947, -1341970488, -1084653625, -958395405, -710438585, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, -2117940946, -1838011259, -1564481375, -1474664885, -1035236496, -949202525, -778901479, -694614492, -200395387, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, -2067236844, -1933114872, -1866530822, -1538233109, -1090935817, -965641998];
}
function _M0MP411zhanshishan9liwenfuel3src4cert6Sha2563new() {
  return new _M0TP411zhanshishan9liwenfuel3src4cert6Sha256([1779033703, -1150833019, 1013904242, -1521486534, 1359893119, -1694144372, 528734635, 1541459225], _M0MPC15array5Array4makeGyE(64, 0), 0, 0n);
}
function _M0FP411zhanshishan9liwenfuel3src4cert4rotr(x, n) {
  return x >>> n | 0 | x << (32 - n | 0);
}
function _M0FP411zhanshishan9liwenfuel3src4cert3shr(x, n) {
  return x >>> n | 0;
}
function _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568compress(self) {
  const w = _M0MPC15array5Array4makeGiE(64, 0);
  const t = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (t.val < 16) {
      _M0MPC15array5Array3setGiE(w, t.val, _M0MPC15array5Array2atGyE(self.buffer, Math.imul(t.val, 4) | 0) << 24 | _M0MPC15array5Array2atGyE(self.buffer, (Math.imul(t.val, 4) | 0) + 1 | 0) << 16 | _M0MPC15array5Array2atGyE(self.buffer, (Math.imul(t.val, 4) | 0) + 2 | 0) << 8 | _M0MPC15array5Array2atGyE(self.buffer, (Math.imul(t.val, 4) | 0) + 3 | 0));
      t.val = t.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const t$2 = new _M0TPB8MutLocalGiE(16);
  while (true) {
    if (t$2.val < 64) {
      const s0 = _M0FP411zhanshishan9liwenfuel3src4cert4rotr(_M0MPC15array5Array2atGiE(w, t$2.val - 15 | 0), 7) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(_M0MPC15array5Array2atGiE(w, t$2.val - 15 | 0), 18) ^ _M0FP411zhanshishan9liwenfuel3src4cert3shr(_M0MPC15array5Array2atGiE(w, t$2.val - 15 | 0), 3);
      const s1 = _M0FP411zhanshishan9liwenfuel3src4cert4rotr(_M0MPC15array5Array2atGiE(w, t$2.val - 2 | 0), 17) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(_M0MPC15array5Array2atGiE(w, t$2.val - 2 | 0), 19) ^ _M0FP411zhanshishan9liwenfuel3src4cert3shr(_M0MPC15array5Array2atGiE(w, t$2.val - 2 | 0), 10);
      _M0MPC15array5Array3setGiE(w, t$2.val, ((_M0MPC15array5Array2atGiE(w, t$2.val - 16 | 0) + s0 | 0) + _M0MPC15array5Array2atGiE(w, t$2.val - 7 | 0) | 0) + s1 | 0);
      t$2.val = t$2.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const k = _M0FP411zhanshishan9liwenfuel3src4cert8k__table();
  const a = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 0));
  const b = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 1));
  const c = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 2));
  const d = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 3));
  const e = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 4));
  const f = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 5));
  const g = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 6));
  const hh = new _M0TPB8MutLocalGiE(_M0MPC15array5Array2atGiE(self.h, 7));
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < 64) {
      const s1 = _M0FP411zhanshishan9liwenfuel3src4cert4rotr(e.val, 6) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(e.val, 11) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(e.val, 25);
      const ch = e.val & f.val ^ ~e.val & g.val;
      const temp1 = (((hh.val + s1 | 0) + ch | 0) + _M0MPC15array5Array2atGiE(k, i.val) | 0) + _M0MPC15array5Array2atGiE(w, i.val) | 0;
      const s0 = _M0FP411zhanshishan9liwenfuel3src4cert4rotr(a.val, 2) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(a.val, 13) ^ _M0FP411zhanshishan9liwenfuel3src4cert4rotr(a.val, 22);
      const maj = a.val & b.val ^ a.val & c.val ^ b.val & c.val;
      const temp2 = s0 + maj | 0;
      hh.val = g.val;
      g.val = f.val;
      f.val = e.val;
      e.val = d.val + temp1 | 0;
      d.val = c.val;
      c.val = b.val;
      b.val = a.val;
      a.val = temp1 + temp2 | 0;
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array3setGiE(self.h, 0, _M0MPC15array5Array2atGiE(self.h, 0) + a.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 1, _M0MPC15array5Array2atGiE(self.h, 1) + b.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 2, _M0MPC15array5Array2atGiE(self.h, 2) + c.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 3, _M0MPC15array5Array2atGiE(self.h, 3) + d.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 4, _M0MPC15array5Array2atGiE(self.h, 4) + e.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 5, _M0MPC15array5Array2atGiE(self.h, 5) + f.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 6, _M0MPC15array5Array2atGiE(self.h, 6) + g.val | 0);
  _M0MPC15array5Array3setGiE(self.h, 7, _M0MPC15array5Array2atGiE(self.h, 7) + hh.val | 0);
}
function _M0MP411zhanshishan9liwenfuel3src4cert6Sha2566update(self, data) {
  self.total_len = BigInt.asUintN(64, self.total_len + _M0MPC15int645Int649from__int(data.length));
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < data.length) {
      const _tmp = self.buffer;
      const _tmp$2 = self.buffered;
      const _tmp$3 = i.val;
      _M0MPC15array5Array3setGyE(_tmp, _tmp$2, _tmp$3 >>> 0 < data.length ? data[_tmp$3] : $oob());
      self.buffered = self.buffered + 1 | 0;
      if (self.buffered === 64) {
        _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568compress(self);
        self.buffered = 0;
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568finalize(self) {
  const bit_len = BigInt.asUintN(64, self.total_len * 8n);
  _M0MPC15array5Array3setGyE(self.buffer, self.buffered, 128);
  self.buffered = self.buffered + 1 | 0;
  if (self.buffered > 56) {
    while (true) {
      if (self.buffered < 64) {
        _M0MPC15array5Array3setGyE(self.buffer, self.buffered, 0);
        self.buffered = self.buffered + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568compress(self);
    self.buffered = 0;
  }
  while (true) {
    if (self.buffered < 56) {
      _M0MPC15array5Array3setGyE(self.buffer, self.buffered, 0);
      self.buffered = self.buffered + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const bl = bit_len;
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < 8) {
      _M0MPC15array5Array3setGyE(self.buffer, 56 + i.val | 0, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, bl) >> BigInt((56 - (Math.imul(i.val, 8) | 0) | 0) & 63)) & 255n)));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568compress(self);
  const out = [];
  const j = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (j.val < 8) {
      const v = _M0MPC15array5Array2atGiE(self.h, j.val);
      _M0MPC15array5Array4pushGyE(out, _M0FP411zhanshishan9liwenfuel3src4cert3shr(v, 24) & 255);
      _M0MPC15array5Array4pushGyE(out, _M0FP411zhanshishan9liwenfuel3src4cert3shr(v, 16) & 255);
      _M0MPC15array5Array4pushGyE(out, _M0FP411zhanshishan9liwenfuel3src4cert3shr(v, 8) & 255);
      _M0MPC15array5Array4pushGyE(out, v & 255);
      j.val = j.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4cert6sha256(data) {
  const ctx = _M0MP411zhanshishan9liwenfuel3src4cert6Sha2563new();
  _M0MP411zhanshishan9liwenfuel3src4cert6Sha2566update(ctx, data);
  return _M0MP411zhanshishan9liwenfuel3src4cert6Sha2568finalize(ctx);
}
function _M0FP411zhanshishan9liwenfuel3src4cert7to__hex(data) {
  const chars = [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 97, 98, 99, 100, 101, 102];
  const out = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  const _bind$3 = _M0MPC15bytes5Bytes9to__array(data);
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const b = _bind$3[_];
      const v = b;
      if (16 === 0) {
        $panic();
      }
      _M0IPB13StringBuilderPB6Logger11write__char(out, _M0MPC15array5Array2atGcE(chars, v / 16 | 0));
      if (16 === 0) {
        $panic();
      }
      _M0IPB13StringBuilderPB6Logger11write__char(out, _M0MPC15array5Array2atGcE(chars, v % 16 | 0));
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPB13StringBuilder10to__string(out);
}
function _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(data) {
  return _M0FP411zhanshishan9liwenfuel3src4cert7to__hex(_M0FP411zhanshishan9liwenfuel3src4cert6sha256(data));
}
function _M0FP411zhanshishan9liwenfuel3src4cert9find__sub(s, needle) {
  if (needle.length === 0) {
    return 0;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  const limit = s.length - needle.length | 0;
  while (true) {
    if (i.val <= limit) {
      const k = new _M0TPB8MutLocalGiE(0);
      const ok = new _M0TPB8MutLocalGbE(true);
      while (true) {
        if (k.val < needle.length) {
          const _tmp = i.val + k.val | 0;
          const _tmp$2 = _tmp >>> 0 < s.length ? s.charCodeAt(_tmp) : $oob();
          const _tmp$3 = k.val;
          if (_M0IPC16uint166UInt16PB2Eq10not__equal(_tmp$2, _tmp$3 >>> 0 < needle.length ? needle.charCodeAt(_tmp$3) : $oob())) {
            ok.val = false;
            break;
          }
          k.val = k.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      if (ok.val) {
        return i.val;
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return undefined;
}
function _M0FP411zhanshishan9liwenfuel3src4cert19extract__int__field(s, key) {
  const needle = `\"${key}\":`;
  let start;
  _L: {
    const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cert9find__sub(s, needle);
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
      const _start = _Some;
      start = _start;
      break _L;
    }
  }
  const from = new _M0TPB8MutLocalGiE(start + needle.length | 0);
  const v = new _M0TPB8MutLocalGlE(0n);
  const neg = new _M0TPB8MutLocalGbE(false);
  let _tmp;
  if (from.val < s.length) {
    const _tmp$2 = from.val;
    _tmp = (_tmp$2 >>> 0 < s.length ? s.charCodeAt(_tmp$2) : $oob()) === 45;
  } else {
    _tmp = false;
  }
  if (_tmp) {
    neg.val = true;
    from.val = from.val + 1 | 0;
  }
  const any = new _M0TPB8MutLocalGbE(false);
  while (true) {
    if (from.val < s.length) {
      const _tmp$2 = from.val;
      const c = _tmp$2 >>> 0 < s.length ? s.charCodeAt(_tmp$2) : $oob();
      if (c < 48 || c > 57) {
        break;
      }
      v.val = BigInt.asUintN(64, BigInt.asUintN(64, v.val * 10n) + _M0MPC15int645Int649from__int(c - 48 | 0));
      from.val = from.val + 1 | 0;
      any.val = true;
      continue;
    } else {
      break;
    }
  }
  return any.val ? (neg.val ? BigInt.asUintN(64, -v.val) : v.val) : undefined;
}
function _M0FP411zhanshishan9liwenfuel3src4cert10find__char(s, from, ch) {
  const want = ch & 65535;
  const i = new _M0TPB8MutLocalGiE(from);
  while (true) {
    if (i.val < s.length) {
      const _tmp = i.val;
      if (_M0IPC16uint166UInt16PB2Eq5equal(_tmp >>> 0 < s.length ? s.charCodeAt(_tmp) : $oob(), want)) {
        return i.val;
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return undefined;
}
function _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, key) {
  const needle = `\"${key}\":\"`;
  let start;
  _L: {
    const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cert9find__sub(s, needle);
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
      const _start = _Some;
      start = _start;
      break _L;
    }
  }
  const from = start + needle.length | 0;
  let end;
  _L$2: {
    const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cert10find__char(s, from, 34);
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
      const _end = _Some;
      end = _end;
      break _L$2;
    }
  }
  return _M0MPC16string10StringView9to__owned(_M0MPC16string6String21clamped__view_2einner(s, from, end));
}
function _M0FP411zhanshishan9liwenfuel3src4cert18parse__certificate(bytes) {
  const s = _M0FPC28encoding4utf821decode__lossy_2einner(new _M0TPC15bytes9BytesView(bytes, 0, bytes.length), false);
  const rule_id = _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "rule_id");
  const orig = _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "orig_sha256");
  const erased = _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "erased_sha256");
  const policy = _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "policy");
  const emit = _M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "emit");
  const start_fuel = _M0FP411zhanshishan9liwenfuel3src4cert19extract__int__field(s, "start_fuel");
  const max_seg = _M0FP411zhanshishan9liwenfuel3src4cert19extract__int__field(s, "max_segment_cost");
  _L: {
    let sf;
    let p;
    let o;
    let r;
    let e;
    let m;
    let ms;
    _L$2: {
      if (rule_id === undefined) {
        break _L;
      } else {
        const _Some = rule_id;
        const _r = _Some;
        if (orig === undefined) {
          break _L;
        } else {
          const _Some$2 = orig;
          const _o = _Some$2;
          if (erased === undefined) {
            break _L;
          } else {
            const _Some$3 = erased;
            const _e = _Some$3;
            if (policy === undefined) {
              break _L;
            } else {
              const _Some$4 = policy;
              const _p = _Some$4;
              if (emit === undefined) {
                break _L;
              } else {
                const _Some$5 = emit;
                const _m = _Some$5;
                if (start_fuel === undefined) {
                  break _L;
                } else {
                  const _Some$6 = start_fuel;
                  const _sf = _Some$6;
                  if (max_seg === undefined) {
                    break _L;
                  } else {
                    const _Some$7 = max_seg;
                    const _ms = _Some$7;
                    sf = _sf;
                    p = _p;
                    o = _o;
                    r = _r;
                    e = _e;
                    m = _m;
                    ms = _ms;
                    break _L$2;
                  }
                }
              }
            }
          }
        }
      }
    }
    return new _M0TP411zhanshishan9liwenfuel3src4cert11Certificate("LFS-1", r, p, m, sf, ms, o, e, _M0MPC16option6Option10unwrap__orGsE(_M0FP411zhanshishan9liwenfuel3src4cert22extract__string__field(s, "tool"), ""));
  }
  return undefined;
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13section__name(id) {
  switch (id) {
    case 0: {
      return "custom";
    }
    case 1: {
      return "type";
    }
    case 2: {
      return "import";
    }
    case 3: {
      return "function";
    }
    case 4: {
      return "table";
    }
    case 5: {
      return "memory";
    }
    case 6: {
      return "global";
    }
    case 7: {
      return "export";
    }
    case 8: {
      return "start";
    }
    case 9: {
      return "element";
    }
    case 10: {
      return "code";
    }
    case 11: {
      return "data";
    }
    case 12: {
      return "datacount";
    }
    default: {
      return "unknown";
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm9op__table() {
  const t = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("unreachable", 0, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("nop", 1, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("block", 2, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("loop", 3, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("if", 4, 1, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("else", 5, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("end", 11, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br", 12, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_if", 13, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_table", 14, 4, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return", 15, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call", 16, 2, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call_indirect", 17, 15, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call", 18, 2, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call_indirect", 19, 15, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("drop", 26, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("select", 27, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.get", 32, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.set", 33, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.tee", 34, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.get", 35, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.set", 36, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.get", 37, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.set", 38, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load", 40, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load", 41, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.load", 42, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.load", 43, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_s", 44, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_u", 45, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_s", 46, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_u", 47, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_s", 48, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_u", 49, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_s", 50, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_u", 51, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_s", 52, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_u", 53, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store", 54, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store", 55, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.store", 56, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.store", 57, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store8", 58, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store16", 59, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store8", 60, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store16", 61, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store32", 62, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.size", 63, 10, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.grow", 64, 10, 0, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.const", 65, 5, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.const", 66, 6, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.const", 67, 7, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.const", 68, 8, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eqz", 69, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eq", 70, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ne", 71, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_s", 72, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_u", 73, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_s", 74, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_u", 75, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_s", 76, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_u", 77, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_s", 78, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_u", 79, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eqz", 80, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eq", 81, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ne", 82, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_s", 83, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_u", 84, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_s", 85, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_u", 86, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_s", 87, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_u", 88, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_s", 89, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_u", 90, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.eq", 91, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ne", 92, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.lt", 93, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.gt", 94, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.le", 95, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ge", 96, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.eq", 97, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ne", 98, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.lt", 99, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.gt", 100, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.le", 101, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ge", 102, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.clz", 103, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ctz", 104, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.popcnt", 105, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.add", 106, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.sub", 107, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.mul", 108, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_s", 109, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_u", 110, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_s", 111, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_u", 112, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.and", 113, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.or", 114, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.xor", 115, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shl", 116, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_s", 117, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_u", 118, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotl", 119, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotr", 120, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.clz", 121, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ctz", 122, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.popcnt", 123, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.add", 124, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.sub", 125, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.mul", 126, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_s", 127, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_u", 128, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_s", 129, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_u", 130, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.and", 131, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.or", 132, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.xor", 133, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shl", 134, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_s", 135, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_u", 136, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotl", 137, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotr", 138, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.abs", 139, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.neg", 140, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ceil", 141, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.floor", 142, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.trunc", 143, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.nearest", 144, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sqrt", 145, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.add", 146, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sub", 147, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.mul", 148, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.div", 149, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.min", 150, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.max", 151, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.copysign", 152, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.abs", 153, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.neg", 154, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ceil", 155, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.floor", 156, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.trunc", 157, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.nearest", 158, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sqrt", 159, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.add", 160, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sub", 161, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.mul", 162, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.div", 163, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.min", 164, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.max", 165, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.copysign", 166, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.wrap_i64", 167, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_s", 168, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_u", 169, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_s", 170, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_u", 171, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_s", 172, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_u", 173, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_s", 174, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_u", 175, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_s", 176, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_u", 177, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_s", 178, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_u", 179, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_s", 180, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_u", 181, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.demote_f64", 182, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_s", 183, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_u", 184, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_s", 185, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_u", 186, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.promote_f32", 187, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.reinterpret_f32", 188, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.reinterpret_f64", 189, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.reinterpret_i32", 190, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.reinterpret_i64", 191, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend8_s", 192, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend16_s", 193, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend8_s", 194, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend16_s", 195, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend32_s", 196, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.null", 208, 15, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.is_null", 209, 0, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.func", 210, 2, 4, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_s", 64512, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_u", 64513, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_s", 64514, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_u", 64515, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_s", 64516, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_u", 64517, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_s", 64518, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_u", 64519, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.init", 64520, 12, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("data.drop", 64521, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.copy", 64522, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.fill", 64523, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.init", 64524, 14, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("elem.drop", 64525, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.copy", 64526, 13, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.grow", 64527, 2, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.size", 64528, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.fill", 64529, 2, 3, 6));
  return t;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3new() {
  const t = _M0MPC15array5Array4makeGORP411zhanshishan9liwenfuel3src4wasm6OpInfoE(65536, undefined);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const info = _bind$3[_];
      _M0MPC15array5Array3setGORP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, info.opcode, info);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4wasm7OpIndex(t);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(self, opcode) {
  return opcode < 0 || opcode >= 65536 ? undefined : _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self.table, opcode);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm17rejected__feature(opcode) {
  return opcode === 253 ? "SIMD" : opcode === 254 ? "atomics" : opcode === 251 ? "GC" : opcode === 6 || (opcode === 7 || (opcode === 8 || (opcode === 9 || opcode === 10))) ? "exception handling" : undefined;
}
function _M0FP411zhanshishan9liwenfuel3src4wasm16classify__prefix(b) {
  return _M0FP411zhanshishan9liwenfuel3src4wasm17rejected__feature(b);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(self) {
  return self.pos;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(self) {
  if (self.pos >= self.data.length) {
    return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("unexpected end of input", self.pos));
  }
  const _tmp = self.data;
  const _tmp$2 = self.pos;
  const b = _tmp$2 >>> 0 < _tmp.length ? _tmp[_tmp$2] : $oob();
  self.pos = self.pos + 1 | 0;
  return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(b);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r) {
  const acc = new _M0TPB8MutLocalGjE(0);
  const shift = new _M0TPB8MutLocalGiE(0);
  const count = new _M0TPB8MutLocalGiE(0);
  const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  while (true) {
    if (count.val >= 5) {
      return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("u32 LEB128 too long", start));
    }
    const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$3.$tag === 1) {
      const _ok = _bind$3;
      b = _ok._0;
    } else {
      return _bind$3;
    }
    count.val = count.val + 1 | 0;
    const payload = b & 127;
    if (count.val === 5 && payload > 15) {
      return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("u32 LEB128 overflow", start));
    }
    acc.val = acc.val | payload << shift.val;
    shift.val = shift.val + 7 | 0;
    if ((b & 128) === 0) {
      if (count.val > 1 && payload === 0) {
        return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("non-canonical u32 LEB128", start));
      }
      break;
    }
    continue;
  }
  return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(acc.val);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb32(r) {
  const acc = new _M0TPB8MutLocalGjE(0);
  const shift = new _M0TPB8MutLocalGiE(0);
  const count = new _M0TPB8MutLocalGiE(0);
  const prev_payload = new _M0TPB8MutLocalGiE(-1);
  const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  while (true) {
    if (count.val >= 5) {
      return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("i32 LEB128 too long", start));
    }
    const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$3.$tag === 1) {
      const _ok = _bind$3;
      b = _ok._0;
    } else {
      return _bind$3;
    }
    count.val = count.val + 1 | 0;
    const payload = b & 127;
    if (count.val === 5) {
      if ((payload & 120) !== 0 && (payload & 120) !== 120) {
        return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("i32 LEB128 overflow", start));
      }
      acc.val = acc.val | (payload & 15) << 28;
    } else {
      acc.val = acc.val | payload << shift.val;
    }
    shift.val = shift.val + 7 | 0;
    if ((b & 128) === 0) {
      if (count.val < 5) {
        if ((b & 64) !== 0) {
          acc.val = acc.val | -1 << shift.val;
        }
        if (count.val > 1) {
          const prev_sign = (prev_payload.val & 64) !== 0;
          if (payload === 0 && !prev_sign) {
            return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("non-canonical i32 LEB128", start));
          }
          if (payload === 127 && prev_sign) {
            return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("non-canonical i32 LEB128", start));
          }
        }
      }
      break;
    }
    prev_payload.val = payload;
    continue;
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(acc.val);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(value) {
  const out = [];
  const v = new _M0TPB8MutLocalGjE(value);
  while (true) {
    const b = v.val & 127;
    v.val = v.val >>> 7 | 0;
    if (v.val === 0) {
      _M0MPC15array5Array4pushGyE(out, b & 255);
      break;
    } else {
      _M0MPC15array5Array4pushGyE(out, (b | 128) & 255);
    }
    continue;
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb32(value) {
  const out = [];
  const v = new _M0TPB8MutLocalGiE(value);
  while (true) {
    const b = v.val & 127;
    v.val = v.val >> 7;
    const sign_bit_set = (b & 64) !== 0;
    if (v.val === 0 && !sign_bit_set || v.val === -1 && sign_bit_set) {
      _M0MPC15array5Array4pushGyE(out, b & 255);
      break;
    } else {
      _M0MPC15array5Array4pushGyE(out, (b | 128) & 255);
    }
    continue;
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb64(r) {
  const acc = new _M0TPB8MutLocalGmE(0n);
  const shift = new _M0TPB8MutLocalGiE(0);
  const count = new _M0TPB8MutLocalGiE(0);
  const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  while (true) {
    if (count.val >= 10) {
      return new _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("i64 LEB128 too long", start));
    }
    const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$3.$tag === 1) {
      const _ok = _bind$3;
      b = _ok._0;
    } else {
      return _bind$3;
    }
    count.val = count.val + 1 | 0;
    const payload = b & 127;
    if (count.val === 10) {
      if (payload !== 0 && (payload !== 1 && payload !== 127)) {
        return new _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("i64 LEB128 overflow", start));
      }
      if (payload === 127) {
        acc.val = BigInt.asUintN(64, acc.val | 9223372036854775808n);
      } else {
        acc.val = BigInt.asUintN(64, acc.val | BigInt.asUintN(64, BigInt.asUintN(64, BigInt(payload >>> 0)) << BigInt(63 & 63)));
      }
    } else {
      acc.val = BigInt.asUintN(64, acc.val | BigInt.asUintN(64, BigInt.asUintN(64, _M0MPC14byte4Byte10to__uint64(b) & 127n) << BigInt(shift.val & 63)));
    }
    shift.val = shift.val + 7 | 0;
    if ((b & 128) === 0) {
      if (count.val < 10 && (b & 64) !== 0) {
        acc.val = BigInt.asUintN(64, acc.val | BigInt.asUintN(64, 18446744073709551615n << BigInt(shift.val & 63)));
      }
      break;
    }
    continue;
  }
  return new _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(acc.val);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb64(value) {
  const out = [];
  const v = new _M0TPB8MutLocalGlE(value);
  while (true) {
    const b = Number(BigInt.asIntN(32, BigInt.asUintN(64, v.val & 127n))) | 0;
    v.val = BigInt.asUintN(64, BigInt.asIntN(64, v.val) >> BigInt(7 & 63));
    const sign_bit_set = (b & 64) !== 0;
    if (BigInt.asUintN(64, v.val) === BigInt.asUintN(64, 0n) && !sign_bit_set || BigInt.asUintN(64, v.val) === BigInt.asUintN(64, 18446744073709551615n) && sign_bit_set) {
      _M0MPC15array5Array4pushGyE(out, b & 255);
      break;
    } else {
      _M0MPC15array5Array4pushGyE(out, (b | 128) & 255);
    }
    continue;
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(v) {
  if (v >>> 0 > 2147483647 >>> 0) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("u32 value exceeds addressable range", -1));
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(v);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(self) {
  const n = new _M0TPB8MutLocalGiE(0);
  const _bind$3 = self.imports;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const imp = _bind$3[_];
      if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 0)) {
        n.val = n.val + 1 | 0;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return n.val;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(self) {
  const n = new _M0TPB8MutLocalGiE(0);
  const _bind$3 = self.imports;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const imp = _bind$3[_];
      if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 3)) {
        n.val = n.val + 1 | 0;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return n.val;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(self) {
  switch (self.$tag) {
    case 7: {
      return "LF-E001";
    }
    case 6: {
      return "LF-E002";
    }
    case 5: {
      return "LF-E003";
    }
    case 4: {
      return "LF-E004";
    }
    case 3: {
      return "LF-E005";
    }
    default: {
      return "LF-E900";
    }
  }
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6reason(self) {
  switch (self.$tag) {
    case 7: {
      const _Malformed = self;
      const _r = _Malformed._0;
      return _r;
    }
    case 6: {
      const _Unsupported = self;
      const _r$2 = _Unsupported._0;
      return _r$2;
    }
    case 5: {
      const _ExportCollision = self;
      const _r$3 = _ExportCollision._0;
      return _r$3;
    }
    case 4: {
      const _CostModel = self;
      const _r$4 = _CostModel._0;
      return _r$4;
    }
    case 3: {
      const _LimitExceeded = self;
      const _r$5 = _LimitExceeded._0;
      return _r$5;
    }
    default: {
      const _Internal = self;
      const _r$6 = _Internal._1;
      return _r$6;
    }
  }
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(self) {
  switch (self.$tag) {
    case 7: {
      const _Malformed = self;
      const _off = _Malformed._1;
      return _off;
    }
    case 6: {
      const _Unsupported = self;
      const _off$2 = _Unsupported._1;
      return _off$2;
    }
    case 5: {
      return -1;
    }
    case 4: {
      return -1;
    }
    case 3: {
      return -1;
    }
    default: {
      return -1;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(v) {
  const chars = [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 97, 98, 99, 100, 101, 102];
  if (v === 0) {
    return "0";
  }
  const tmp = [];
  const n = new _M0TPB8MutLocalGiE(v);
  while (true) {
    if (n.val > 0) {
      if (16 === 0) {
        $panic();
      }
      _M0MPC15array5Array4pushGcE(tmp, _M0MPC15array5Array2atGcE(chars, n.val % 16 | 0));
      if (16 === 0) {
        $panic();
      }
      n.val = n.val / 16 | 0;
      continue;
    } else {
      break;
    }
  }
  const rev = [];
  const i = new _M0TPB8MutLocalGiE(tmp.length - 1 | 0);
  while (true) {
    if (i.val >= 0) {
      _M0MPC15array5Array4pushGcE(rev, _M0MPC15array5Array2atGcE(tmp, i.val));
      i.val = i.val - 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC16string6String11from__array(new _M0TPB9ArrayViewGcE(rev, 0, rev.length));
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7LfError8describe(self) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(self);
  return off < 0 ? `${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(self)} ${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError6reason(self)}` : `${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(self)} ${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError6reason(self)} (at byte 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(off)})`;
}
function _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, v) {
  const _bind$3 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(v));
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const b = _bind$3[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13encode__instr(instr) {
  const out = [];
  if (instr.opcode >= 64512) {
    _M0MPC15array5Array4pushGyE(out, 252);
    const sub = instr.opcode - 64512 | 0;
    const sub_bytes = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(sub);
    const _bind$3 = _M0MPC15bytes5Bytes9to__array(sub_bytes);
    const _bind$4 = _bind$3.length;
    let _tmp = 0;
    while (true) {
      const _ = _tmp;
      if (_ < _bind$4) {
        const b = _bind$3[_];
        _M0MPC15array5Array4pushGyE(out, b);
        _tmp = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  } else {
    _M0MPC15array5Array4pushGyE(out, instr.opcode & 255);
  }
  let b;
  _L: {
    _L$2: {
      let ty;
      let table;
      _L$3: {
        _L$4: {
          let align;
          let offset;
          _L$5: {
            _L$6: {
              let v;
              _L$7: {
                _L$8: {
                  let v$2;
                  _L$9: {
                    _L$10: {
                      let v$3;
                      _L$11: {
                        _L$12: {
                          let v$4;
                          _L$13: {
                            _L$14: {
                              let targets;
                              let default_;
                              _L$15: {
                                _L$16: {
                                  let a;
                                  let b$2;
                                  _L$17: {
                                    _L$18: {
                                      let i;
                                      _L$19: {
                                        _L$20: {
                                          let b$3;
                                          _L$21: {
                                            _L$22: {
                                              let v$5;
                                              _L$23: {
                                                _L$24: {
                                                  const _bind$3 = instr.imm;
                                                  switch (_bind$3.$tag) {
                                                    case 0: {
                                                      break;
                                                    }
                                                    case 1: {
                                                      const _U32 = _bind$3;
                                                      const _v = _U32._0;
                                                      v$5 = _v;
                                                      break _L$24;
                                                    }
                                                    case 10: {
                                                      const _BlockType = _bind$3;
                                                      const _b = _BlockType._0;
                                                      b$3 = _b;
                                                      break _L$22;
                                                    }
                                                    case 2: {
                                                      const _Idx = _bind$3;
                                                      const _i = _Idx._0;
                                                      i = _i;
                                                      break _L$20;
                                                    }
                                                    case 3: {
                                                      const _Idx2 = _bind$3;
                                                      const _a = _Idx2._0;
                                                      const _b$2 = _Idx2._1;
                                                      a = _a;
                                                      b$2 = _b$2;
                                                      break _L$18;
                                                    }
                                                    case 4: {
                                                      const _BrTable = _bind$3;
                                                      const _targets = _BrTable._0;
                                                      const _default = _BrTable._1;
                                                      targets = _targets;
                                                      default_ = _default;
                                                      break _L$16;
                                                    }
                                                    case 5: {
                                                      const _I32 = _bind$3;
                                                      const _v$2 = _I32._0;
                                                      v$4 = _v$2;
                                                      break _L$14;
                                                    }
                                                    case 6: {
                                                      const _I64 = _bind$3;
                                                      const _v$3 = _I64._0;
                                                      v$3 = _v$3;
                                                      break _L$12;
                                                    }
                                                    case 7: {
                                                      const _F32Bits = _bind$3;
                                                      const _v$4 = _F32Bits._0;
                                                      v$2 = _v$4;
                                                      break _L$10;
                                                    }
                                                    case 8: {
                                                      const _F64Bits = _bind$3;
                                                      const _v$5 = _F64Bits._0;
                                                      v = _v$5;
                                                      break _L$8;
                                                    }
                                                    case 9: {
                                                      const _MemArg = _bind$3;
                                                      const _align = _MemArg._0;
                                                      const _offset = _MemArg._1;
                                                      align = _align;
                                                      offset = _offset;
                                                      break _L$6;
                                                    }
                                                    case 11: {
                                                      const _CallIndirect = _bind$3;
                                                      const _ty = _CallIndirect._0;
                                                      const _table = _CallIndirect._1;
                                                      ty = _ty;
                                                      table = _table;
                                                      break _L$4;
                                                    }
                                                    default: {
                                                      const _RefType = _bind$3;
                                                      const _b$3 = _RefType._0;
                                                      b = _b$3;
                                                      break _L$2;
                                                    }
                                                  }
                                                  break _L$23;
                                                }
                                                _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, v$5);
                                              }
                                              break _L$21;
                                            }
                                            _M0MPC15array5Array4pushGyE(out, b$3);
                                          }
                                          break _L$19;
                                        }
                                        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, i);
                                      }
                                      break _L$17;
                                    }
                                    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, a);
                                    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, b$2);
                                  }
                                  break _L$15;
                                }
                                _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, targets.length);
                                const _bind$3 = targets.length;
                                let _tmp = 0;
                                while (true) {
                                  const _ = _tmp;
                                  if (_ < _bind$3) {
                                    const t = targets[_];
                                    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, t);
                                    _tmp = _ + 1 | 0;
                                    continue;
                                  } else {
                                    break;
                                  }
                                }
                                _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, default_);
                              }
                              break _L$13;
                            }
                            const _bind$3 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb32(v$4));
                            const _bind$4 = _bind$3.length;
                            let _tmp = 0;
                            while (true) {
                              const _ = _tmp;
                              if (_ < _bind$4) {
                                const b$2 = _bind$3[_];
                                _M0MPC15array5Array4pushGyE(out, b$2);
                                _tmp = _ + 1 | 0;
                                continue;
                              } else {
                                break;
                              }
                            }
                          }
                          break _L$11;
                        }
                        const _bind$3 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb64(v$3));
                        const _bind$4 = _bind$3.length;
                        let _tmp = 0;
                        while (true) {
                          const _ = _tmp;
                          if (_ < _bind$4) {
                            const b$2 = _bind$3[_];
                            _M0MPC15array5Array4pushGyE(out, b$2);
                            _tmp = _ + 1 | 0;
                            continue;
                          } else {
                            break;
                          }
                        }
                      }
                      break _L$9;
                    }
                    const u = v$2;
                    _M0MPC15array5Array4pushGyE(out, _M0MPC14uint4UInt8to__byte(u & 255));
                    _M0MPC15array5Array4pushGyE(out, _M0MPC14uint4UInt8to__byte((u >>> 8 | 0) & 255));
                    _M0MPC15array5Array4pushGyE(out, _M0MPC14uint4UInt8to__byte((u >>> 16 | 0) & 255));
                    _M0MPC15array5Array4pushGyE(out, _M0MPC14uint4UInt8to__byte((u >>> 24 | 0) & 255));
                  }
                  break _L$7;
                }
                const u = v;
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, u & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(8 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(16 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(24 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(32 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(40 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(48 & 63)) & 255n)));
                _M0MPC15array5Array4pushGyE(out, _M0MPC16uint646UInt648to__byte(BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, u) >> BigInt(56 & 63)) & 255n)));
              }
              break _L$5;
            }
            _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, align);
            _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, offset);
          }
          break _L$3;
        }
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, ty);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, table);
      }
      break _L;
    }
    _M0MPC15array5Array4pushGyE(out, b);
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm18encode__func__body(body) {
  const out = [];
  _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, body.locals.length);
  const _bind$3 = body.locals;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const l = _bind$3[_];
      _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, l.count);
      _M0MPC15array5Array4pushGyE(out, l.valtype);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$5 = body.instrs;
  const _bind$6 = _bind$5.length;
  let _tmp$2 = 0;
  while (true) {
    const _ = _tmp$2;
    if (_ < _bind$6) {
      const instr = _bind$5[_];
      const _bind$7 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm13encode__instr(instr));
      const _bind$8 = _bind$7.length;
      let _tmp$3 = 0;
      while (true) {
        const _$2 = _tmp$3;
        if (_$2 < _bind$8) {
          const b = _bind$7[_$2];
          _M0MPC15array5Array4pushGyE(out, b);
          _tmp$3 = _$2 + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _tmp$2 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(out, name) {
  const bytes = _M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView(name, 0, name.length), false);
  _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, bytes.length);
  const _bind$3 = _M0MPC15bytes5Bytes9to__array(bytes);
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const b = _bind$3[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload) {
  _M0MPC15array5Array4pushGyE(out, id & 255);
  _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, payload.length);
  const _bind$3 = _M0MPC15bytes5Bytes9to__array(payload);
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const b = _bind$3[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(m) {
  const out = [];
  _M0MPC15array5Array4pushGyE(out, 0);
  _M0MPC15array5Array4pushGyE(out, 97);
  _M0MPC15array5Array4pushGyE(out, 115);
  _M0MPC15array5Array4pushGyE(out, 109);
  _M0MPC15array5Array4pushGyE(out, 1);
  _M0MPC15array5Array4pushGyE(out, 0);
  _M0MPC15array5Array4pushGyE(out, 0);
  _M0MPC15array5Array4pushGyE(out, 0);
  if (m.types.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.types.length);
    const _bind$3 = m.types;
    const _bind$4 = _bind$3.length;
    let _tmp = 0;
    while (true) {
      const _ = _tmp;
      if (_ < _bind$4) {
        const t = _bind$3[_];
        const _bind$5 = _M0MPC15bytes5Bytes9to__array(t);
        const _bind$6 = _bind$5.length;
        let _tmp$2 = 0;
        while (true) {
          const _$2 = _tmp$2;
          if (_$2 < _bind$6) {
            const b = _bind$5[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$2 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 1, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  if (m.imports.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.imports.length);
    const _bind$3 = m.imports;
    const _bind$4 = _bind$3.length;
    let _tmp = 0;
    while (true) {
      const _ = _tmp;
      if (_ < _bind$4) {
        const imp = _bind$3[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, imp.module_name);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, imp.field_name);
        _M0MPC15array5Array4pushGyE(payload, imp.kind);
        _L: {
          _L$2: {
            const _bind$5 = imp.kind;
            switch (_bind$5) {
              case 0: {
                _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, imp.desc);
                break;
              }
              case 1: {
                break _L$2;
              }
              case 2: {
                break _L$2;
              }
              default: {
                _M0MPC15array5Array4pushGyE(payload, imp.desc & 255);
                _M0MPC15array5Array4pushGyE(payload, 0);
              }
            }
            break _L;
          }
          _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, imp.desc);
          _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, 0);
        }
        _tmp = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 2, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  if (m.funcs.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.funcs.length);
    const _bind$3 = m.funcs;
    const _bind$4 = _bind$3.length;
    let _tmp = 0;
    while (true) {
      const _ = _tmp;
      if (_ < _bind$4) {
        const t = _bind$3[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, t);
        _tmp = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 3, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  const _bind$3 = m.passthrough;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const _foreach_element = _bind$3[_];
      let id;
      let payload;
      _L: {
        const _id = _foreach_element._0;
        const _payload = _foreach_element._1;
        id = _id;
        payload = _payload;
        break _L;
      }
      if (id === 4 || id === 5) {
        _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload);
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (m.globals.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.globals.length);
    const _bind$5 = m.globals;
    const _bind$6 = _bind$5.length;
    let _tmp$2 = 0;
    while (true) {
      const _ = _tmp$2;
      if (_ < _bind$6) {
        const g = _bind$5[_];
        const _bind$7 = _M0MPC15bytes5Bytes9to__array(g);
        const _bind$8 = _bind$7.length;
        let _tmp$3 = 0;
        while (true) {
          const _$2 = _tmp$3;
          if (_$2 < _bind$8) {
            const b = _bind$7[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$3 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp$2 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 6, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  if (m.exports.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.exports.length);
    const _bind$5 = m.exports;
    const _bind$6 = _bind$5.length;
    let _tmp$2 = 0;
    while (true) {
      const _ = _tmp$2;
      if (_ < _bind$6) {
        const e = _bind$5[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, e.name);
        _M0MPC15array5Array4pushGyE(payload, e.kind);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, e.index);
        _tmp$2 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 7, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  let idx;
  _L: {
    _L$2: {
      const _bind$5 = m.start;
      if (_bind$5 === undefined) {
      } else {
        const _Some = _bind$5;
        const _idx = _Some;
        idx = _idx;
        break _L$2;
      }
      break _L;
    }
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, idx);
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 8, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  const _bind$5 = m.passthrough;
  const _bind$6 = _bind$5.length;
  let _tmp$2 = 0;
  while (true) {
    const _ = _tmp$2;
    if (_ < _bind$6) {
      const _foreach_element = _bind$5[_];
      let id;
      let payload;
      _L$2: {
        const _id = _foreach_element._0;
        const _payload = _foreach_element._1;
        id = _id;
        payload = _payload;
        break _L$2;
      }
      if (id === 9) {
        _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload);
      }
      _tmp$2 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (m.codes.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.codes.length);
    const _bind$7 = m.codes;
    const _bind$8 = _bind$7.length;
    let _tmp$3 = 0;
    while (true) {
      const _ = _tmp$3;
      if (_ < _bind$8) {
        const body = _bind$7[_];
        const body_bytes = _M0FP411zhanshishan9liwenfuel3src4wasm18encode__func__body(body);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, body_bytes.length);
        const _bind$9 = _M0MPC15bytes5Bytes9to__array(body_bytes);
        const _bind$10 = _bind$9.length;
        let _tmp$4 = 0;
        while (true) {
          const _$2 = _tmp$4;
          if (_$2 < _bind$10) {
            const b = _bind$9[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$4 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp$3 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 10, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  const _bind$7 = m.passthrough;
  const _bind$8 = _bind$7.length;
  let _tmp$3 = 0;
  while (true) {
    const _ = _tmp$3;
    if (_ < _bind$8) {
      const _foreach_element = _bind$7[_];
      let id;
      let payload;
      _L$2: {
        const _id = _foreach_element._0;
        const _payload = _foreach_element._1;
        id = _id;
        payload = _payload;
        break _L$2;
      }
      if (id === 11) {
        _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload);
      }
      _tmp$3 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$9 = m.passthrough;
  const _bind$10 = _bind$9.length;
  let _tmp$4 = 0;
  while (true) {
    const _ = _tmp$4;
    if (_ < _bind$10) {
      const _foreach_element = _bind$9[_];
      let id;
      let payload;
      _L$2: {
        const _id = _foreach_element._0;
        const _payload = _foreach_element._1;
        id = _id;
        payload = _payload;
        break _L$2;
      }
      if (id === 12) {
        _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload);
      }
      _tmp$4 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$11 = m.customs;
  const _bind$12 = _bind$11.length;
  let _tmp$5 = 0;
  while (true) {
    const _ = _tmp$5;
    if (_ < _bind$12) {
      const c = _bind$11[_];
      const payload = [];
      _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, c.name);
      const _bind$13 = _M0MPC15bytes5Bytes9to__array(c.payload);
      const _bind$14 = _bind$13.length;
      let _tmp$6 = 0;
      while (true) {
        const _$2 = _tmp$6;
        if (_$2 < _bind$14) {
          const b = _bind$13[_$2];
          _M0MPC15array5Array4pushGyE(payload, b);
          _tmp$6 = _$2 + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 0, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
      _tmp$5 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let b;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    b = _ok._0;
  } else {
    return _bind$3;
  }
  const v = b;
  if (v === 123) {
    return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("SIMD v128 value type", off));
  }
  if (v === 127 || (v === 126 || (v === 125 || (v === 124 || (v === 112 || v === 111))))) {
    return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(b);
  } else {
    return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`value type 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(v)}`, off));
  }
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(self, n) {
  if (n < 0) {
    return new _M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("negative length", self.pos));
  }
  if ((self.pos + n | 0) > self.data.length) {
    return new _M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("unexpected end of input", self.pos));
  }
  const out = _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(self.data, self.pos, self.pos + n | 0));
  self.pos = self.pos + n | 0;
  return new _M0DTPC16result6ResultGzRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(out);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u64__le(self) {
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(self, 8);
  let b;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    b = _ok._0;
  } else {
    return _bind$3;
  }
  const v = new _M0TPB8MutLocalGmE(0n);
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < 8) {
      const _tmp = v.val;
      const _tmp$2 = i.val;
      v.val = BigInt.asUintN(64, _tmp | BigInt.asUintN(64, _M0MPC14byte4Byte10to__uint64(_tmp$2 >>> 0 < b.length ? b[_tmp$2] : $oob()) << BigInt((Math.imul(i.val, 8) | 0) & 63)));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(v.val);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__i64__le(self) {
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u64__le(self);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  return new _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(self) {
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(self, 4);
  let b;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    b = _ok._0;
  } else {
    return _bind$3;
  }
  return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_M0MPC14byte4Byte8to__uint(0 >>> 0 < b.length ? b[0] : $oob()) | _M0MPC14byte4Byte8to__uint(1 >>> 0 < b.length ? b[1] : $oob()) << 8 | _M0MPC14byte4Byte8to__uint(2 >>> 0 < b.length ? b[2] : $oob()) << 16 | _M0MPC14byte4Byte8to__uint(3 >>> 0 < b.length ? b[3] : $oob()) << 24);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r) {
  const _bind$3 = info.imm;
  let _tmp;
  switch (_bind$3) {
    case 0: {
      _tmp = _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__;
      break;
    }
    case 1: {
      const _bind$4 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let _tmp$2;
      if (_bind$4.$tag === 1) {
        const _ok = _bind$4;
        _tmp$2 = _ok._0;
      } else {
        return _bind$4;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(_tmp$2);
      break;
    }
    case 2: {
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$3;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        _tmp$3 = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$3);
      let _tmp$4;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        _tmp$4 = _ok._0;
      } else {
        return _bind$6;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(_tmp$4);
      break;
    }
    case 3: {
      const _bind$7 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$5;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        _tmp$5 = _ok._0;
      } else {
        return _bind$7;
      }
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$5);
      let a;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        a = _ok._0;
      } else {
        return _bind$8;
      }
      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$6;
      if (_bind$9.$tag === 1) {
        const _ok = _bind$9;
        _tmp$6 = _ok._0;
      } else {
        return _bind$9;
      }
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
      let b;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        b = _ok._0;
      } else {
        return _bind$10;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a, b);
      break;
    }
    case 4: {
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$7;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _tmp$7 = _ok._0;
      } else {
        return _bind$11;
      }
      const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
      let n;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        n = _ok._0;
      } else {
        return _bind$12;
      }
      const targets = [];
      const i = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (i.val < n) {
          const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$8;
          if (_bind$13.$tag === 1) {
            const _ok = _bind$13;
            _tmp$8 = _ok._0;
          } else {
            return _bind$13;
          }
          const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$8);
          let _tmp$9;
          if (_bind$14.$tag === 1) {
            const _ok = _bind$14;
            _tmp$9 = _ok._0;
          } else {
            return _bind$14;
          }
          _M0MPC15array5Array4pushGiE(targets, _tmp$9);
          i.val = i.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$8;
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        _tmp$8 = _ok._0;
      } else {
        return _bind$13;
      }
      const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$8);
      let default_;
      if (_bind$14.$tag === 1) {
        const _ok = _bind$14;
        default_ = _ok._0;
      } else {
        return _bind$14;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7BrTable(targets, default_);
      break;
    }
    case 5: {
      const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb32(r);
      let _tmp$9;
      if (_bind$15.$tag === 1) {
        const _ok = _bind$15;
        _tmp$9 = _ok._0;
      } else {
        return _bind$15;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32(_tmp$9);
      break;
    }
    case 6: {
      const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb64(r);
      let _tmp$10;
      if (_bind$16.$tag === 1) {
        const _ok = _bind$16;
        _tmp$10 = _ok._0;
      } else {
        return _bind$16;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_tmp$10);
      break;
    }
    case 7: {
      const _bind$17 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(r);
      let raw;
      if (_bind$17.$tag === 1) {
        const _ok = _bind$17;
        raw = _ok._0;
      } else {
        return _bind$17;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F32Bits(raw);
      break;
    }
    case 8: {
      const _bind$18 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__i64__le(r);
      let _tmp$11;
      if (_bind$18.$tag === 1) {
        const _ok = _bind$18;
        _tmp$11 = _ok._0;
      } else {
        return _bind$18;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F64Bits(_tmp$11);
      break;
    }
    case 9: {
      const _bind$19 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$12;
      if (_bind$19.$tag === 1) {
        const _ok = _bind$19;
        _tmp$12 = _ok._0;
      } else {
        return _bind$19;
      }
      const _bind$20 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$12);
      let align;
      if (_bind$20.$tag === 1) {
        const _ok = _bind$20;
        align = _ok._0;
      } else {
        return _bind$20;
      }
      const _bind$21 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$13;
      if (_bind$21.$tag === 1) {
        const _ok = _bind$21;
        _tmp$13 = _ok._0;
      } else {
        return _bind$21;
      }
      const _bind$22 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$13);
      let offset;
      if (_bind$22.$tag === 1) {
        const _ok = _bind$22;
        offset = _ok._0;
      } else {
        return _bind$22;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm6MemArg(align, offset);
      break;
    }
    case 10: {
      const _bind$23 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$14;
      if (_bind$23.$tag === 1) {
        const _ok = _bind$23;
        _tmp$14 = _ok._0;
      } else {
        return _bind$23;
      }
      const _bind$24 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$14);
      let idx;
      if (_bind$24.$tag === 1) {
        const _ok = _bind$24;
        idx = _ok._0;
      } else {
        return _bind$24;
      }
      if (idx !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3U32(idx);
      break;
    }
    case 11: {
      const _bind$25 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$15;
      if (_bind$25.$tag === 1) {
        const _ok = _bind$25;
        _tmp$15 = _ok._0;
      } else {
        return _bind$25;
      }
      const _bind$26 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$15);
      let a$2;
      if (_bind$26.$tag === 1) {
        const _ok = _bind$26;
        a$2 = _ok._0;
      } else {
        return _bind$26;
      }
      const _bind$27 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$16;
      if (_bind$27.$tag === 1) {
        const _ok = _bind$27;
        _tmp$16 = _ok._0;
      } else {
        return _bind$27;
      }
      const _bind$28 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$16);
      let b$2;
      if (_bind$28.$tag === 1) {
        const _ok = _bind$28;
        b$2 = _ok._0;
      } else {
        return _bind$28;
      }
      if (a$2 !== 0 || b$2 !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a$2, b$2);
      break;
    }
    case 12: {
      const _bind$29 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$17;
      if (_bind$29.$tag === 1) {
        const _ok = _bind$29;
        _tmp$17 = _ok._0;
      } else {
        return _bind$29;
      }
      const _bind$30 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$17);
      let data;
      if (_bind$30.$tag === 1) {
        const _ok = _bind$30;
        data = _ok._0;
      } else {
        return _bind$30;
      }
      const _bind$31 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$18;
      if (_bind$31.$tag === 1) {
        const _ok = _bind$31;
        _tmp$18 = _ok._0;
      } else {
        return _bind$31;
      }
      const _bind$32 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$18);
      let mem;
      if (_bind$32.$tag === 1) {
        const _ok = _bind$32;
        mem = _ok._0;
      } else {
        return _bind$32;
      }
      if (mem !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(data, mem);
      break;
    }
    case 13: {
      const _bind$33 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$19;
      if (_bind$33.$tag === 1) {
        const _ok = _bind$33;
        _tmp$19 = _ok._0;
      } else {
        return _bind$33;
      }
      const _bind$34 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$19);
      let a$3;
      if (_bind$34.$tag === 1) {
        const _ok = _bind$34;
        a$3 = _ok._0;
      } else {
        return _bind$34;
      }
      const _bind$35 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$20;
      if (_bind$35.$tag === 1) {
        const _ok = _bind$35;
        _tmp$20 = _ok._0;
      } else {
        return _bind$35;
      }
      const _bind$36 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$20);
      let b$3;
      if (_bind$36.$tag === 1) {
        const _ok = _bind$36;
        b$3 = _ok._0;
      } else {
        return _bind$36;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a$3, b$3);
      break;
    }
    case 14: {
      const _bind$37 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$21;
      if (_bind$37.$tag === 1) {
        const _ok = _bind$37;
        _tmp$21 = _ok._0;
      } else {
        return _bind$37;
      }
      const _bind$38 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$21);
      let elem;
      if (_bind$38.$tag === 1) {
        const _ok = _bind$38;
        elem = _ok._0;
      } else {
        return _bind$38;
      }
      const _bind$39 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$22;
      if (_bind$39.$tag === 1) {
        const _ok = _bind$39;
        _tmp$22 = _ok._0;
      } else {
        return _bind$39;
      }
      const _bind$40 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$22);
      let table;
      if (_bind$40.$tag === 1) {
        const _ok = _bind$40;
        table = _ok._0;
      } else {
        return _bind$40;
      }
      _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(elem, table);
      break;
    }
    default: {
      const _bind$41 = info.opcode;
      switch (_bind$41) {
        case 17: {
          const _bind$42 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$23;
          if (_bind$42.$tag === 1) {
            const _ok = _bind$42;
            _tmp$23 = _ok._0;
          } else {
            return _bind$42;
          }
          const _bind$43 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$23);
          let ty;
          if (_bind$43.$tag === 1) {
            const _ok = _bind$43;
            ty = _ok._0;
          } else {
            return _bind$43;
          }
          const _bind$44 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$24;
          if (_bind$44.$tag === 1) {
            const _ok = _bind$44;
            _tmp$24 = _ok._0;
          } else {
            return _bind$44;
          }
          const _bind$45 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$24);
          let table$2;
          if (_bind$45.$tag === 1) {
            const _ok = _bind$45;
            table$2 = _ok._0;
          } else {
            return _bind$45;
          }
          _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect(ty, table$2);
          break;
        }
        case 19: {
          const _bind$46 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$25;
          if (_bind$46.$tag === 1) {
            const _ok = _bind$46;
            _tmp$25 = _ok._0;
          } else {
            return _bind$46;
          }
          const _bind$47 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$25);
          let ty$2;
          if (_bind$47.$tag === 1) {
            const _ok = _bind$47;
            ty$2 = _ok._0;
          } else {
            return _bind$47;
          }
          const _bind$48 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$26;
          if (_bind$48.$tag === 1) {
            const _ok = _bind$48;
            _tmp$26 = _ok._0;
          } else {
            return _bind$48;
          }
          const _bind$49 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$26);
          let table$3;
          if (_bind$49.$tag === 1) {
            const _ok = _bind$49;
            table$3 = _ok._0;
          } else {
            return _bind$49;
          }
          _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect(ty$2, table$3);
          break;
        }
        case 208: {
          const _bind$50 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
          let _tmp$27;
          if (_bind$50.$tag === 1) {
            const _ok = _bind$50;
            _tmp$27 = _ok._0;
          } else {
            return _bind$50;
          }
          _tmp = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7RefType(_tmp$27);
          break;
        }
        default: {
          _tmp = _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__;
        }
      }
    }
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder13decode__instr(self, r, depth) {
  if (depth > 1000) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("control nesting depth"));
  }
  const offset = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let b;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    b = _ok._0;
  } else {
    return _bind$3;
  }
  const code = b;
  let feature;
  _L: {
    _L$2: {
      const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm16classify__prefix(b);
      if (_bind$4 === undefined) {
      } else {
        const _Some = _bind$4;
        const _feature = _Some;
        feature = _feature;
        break _L$2;
      }
      break _L;
    }
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(feature, offset));
  }
  if (code === 252) {
    const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
    let _tmp;
    if (_bind$4.$tag === 1) {
      const _ok = _bind$4;
      _tmp = _ok._0;
    } else {
      return _bind$4;
    }
    const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
    let sub;
    if (_bind$5.$tag === 1) {
      const _ok = _bind$5;
      sub = _ok._0;
    } else {
      return _bind$5;
    }
    const opcode = 64512 + sub | 0;
    let info;
    const _bind$6 = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(self.index, opcode);
    if (_bind$6 === undefined) {
      return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`unknown opcode 0xfc ${_M0MPC13int3Int18to__string_2einner(sub, 10)}`, offset));
    } else {
      const _Some = _bind$6;
      const _i = _Some;
      info = _i;
    }
    const _bind$7 = _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r);
    let imm;
    if (_bind$7.$tag === 1) {
      const _ok = _bind$7;
      imm = _ok._0;
    } else {
      return _bind$7;
    }
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(opcode, info.name, imm, offset));
  }
  let info;
  const _bind$4 = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(self.index, code);
  if (_bind$4 === undefined) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`unknown opcode 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(code)}`, offset));
  } else {
    const _Some = _bind$4;
    const _i = _Some;
    info = _i;
  }
  const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r);
  let imm;
  if (_bind$5.$tag === 1) {
    const _ok = _bind$5;
    imm = _ok._0;
  } else {
    return _bind$5;
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(code, info.name, imm, offset));
}
function _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder3new() {
  return new _M0TP411zhanshishan9liwenfuel3src4wasm12InstrDecoder(_M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3new());
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(self) {
  return self.pos >= self.data.length;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(data) {
  return new _M0TP411zhanshishan9liwenfuel3src4wasm6Reader(data, 0);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13decode__codes(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const decoder = _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder3new();
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$2;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        _tmp$2 = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
      let size;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        size = _ok._0;
      } else {
        return _bind$6;
      }
      if (size > 8388608) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("function body size"));
      }
      const _bind$7 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, size);
      let body;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        body = _ok._0;
      } else {
        return _bind$7;
      }
      const br = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(body);
      const locals = [];
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(br);
      let _tmp$3;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        _tmp$3 = _ok._0;
      } else {
        return _bind$8;
      }
      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$3);
      let nl;
      if (_bind$9.$tag === 1) {
        const _ok = _bind$9;
        nl = _ok._0;
      } else {
        return _bind$9;
      }
      const j = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (j.val < nl) {
          const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(br);
          let _tmp$4;
          if (_bind$10.$tag === 1) {
            const _ok = _bind$10;
            _tmp$4 = _ok._0;
          } else {
            return _bind$10;
          }
          const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$4);
          let count;
          if (_bind$11.$tag === 1) {
            const _ok = _bind$11;
            count = _ok._0;
          } else {
            return _bind$11;
          }
          const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(br);
          let ty;
          if (_bind$12.$tag === 1) {
            const _ok = _bind$12;
            ty = _ok._0;
          } else {
            return _bind$12;
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(locals, new _M0TP411zhanshishan9liwenfuel3src4wasm9LocalDecl(count, ty));
          j.val = j.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const instrs = [];
      const depth = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(br)) {
          const _bind$10 = _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder13decode__instr(decoder, br, depth.val);
          let instr;
          if (_bind$10.$tag === 1) {
            const _ok = _bind$10;
            instr = _ok._0;
          } else {
            return _bind$10;
          }
          if (instr.opcode === 2 || (instr.opcode === 3 || instr.opcode === 4)) {
            depth.val = depth.val + 1 | 0;
          } else {
            if (instr.opcode === 11) {
              if (depth.val > 0) {
                depth.val = depth.val - 1 | 0;
              }
            }
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(instrs, instr);
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(locals, instrs));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in code section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r) {
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const _bind$5 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, n);
  let bytes;
  if (_bind$5.$tag === 1) {
    const _ok = _bind$5;
    bytes = _ok._0;
  } else {
    return _bind$5;
  }
  let _try_err;
  _L: {
    const _bind$6 = _M0FPC28encoding4utf814decode_2einner(new _M0TPC15bytes9BytesView(bytes, 0, bytes.length), false);
    let _tmp$2;
    if (_bind$6.$tag === 1) {
      const _ok = _bind$6;
      _tmp$2 = _ok._0;
    } else {
      const _err = _bind$6;
      _try_err = _err._0;
      break _L;
    }
    return new _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp$2);
  }
  return new _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("invalid UTF-8 name", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14decode__custom(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
  let name;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    name = _ok._0;
  } else {
    return _bind$3;
  }
  const rest = _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r), undefined));
  return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Custom(name, rest)));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm15decode__exports(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let name;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        name = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let kind;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        kind = _ok._0;
      } else {
        return _bind$6;
      }
      const _bind$7 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$2;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        _tmp$2 = _ok._0;
      } else {
        return _bind$7;
      }
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
      let index;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        index = _ok._0;
      } else {
        return _bind$8;
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Export(name, kind, index));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in export section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm16decode__function(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$2;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        _tmp$2 = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
      let _tmp$3;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        _tmp$3 = _ok._0;
      } else {
        return _bind$6;
      }
      _M0MPC15array5Array4pushGiE(out, _tmp$3);
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in function section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm16read__globaltype(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
  let ty;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    ty = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let mutability;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    mutability = _ok._0;
  } else {
    return _bind$4;
  }
  if (mutability > 1) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("bad global mutability", off));
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(ty);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm17skip__const__expr(r) {
  const depth = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (depth.val > 0) {
      const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let b;
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        b = _ok._0;
      } else {
        return _bind$3;
      }
      const code = b;
      _L: {
        _L$2: {
          _L$3: {
            _L$4: {
              _L$5: {
                _L$6: {
                  switch (code) {
                    case 11: {
                      depth.val = depth.val - 1 | 0;
                      break;
                    }
                    case 2: {
                      break _L$6;
                    }
                    case 3: {
                      break _L$6;
                    }
                    case 4: {
                      break _L$6;
                    }
                    case 65: {
                      const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb32(r);
                      if (_bind$4.$tag === 1) {
                        const _ok = _bind$4;
                        _ok._0;
                      } else {
                        return _bind$4;
                      }
                      break;
                    }
                    case 66: {
                      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb64(r);
                      if (_bind$5.$tag === 1) {
                        const _ok = _bind$5;
                        _ok._0;
                      } else {
                        return _bind$5;
                      }
                      break;
                    }
                    case 67: {
                      const _bind$6 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 4);
                      if (_bind$6.$tag === 1) {
                        const _ok = _bind$6;
                        _ok._0;
                      } else {
                        return _bind$6;
                      }
                      break;
                    }
                    case 68: {
                      const _bind$7 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 8);
                      if (_bind$7.$tag === 1) {
                        const _ok = _bind$7;
                        _ok._0;
                      } else {
                        return _bind$7;
                      }
                      break;
                    }
                    case 35: {
                      break _L$4;
                    }
                    case 204: {
                      break _L$4;
                    }
                    case 208: {
                      const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
                      if (_bind$8.$tag === 1) {
                        const _ok = _bind$8;
                        _ok._0;
                      } else {
                        return _bind$8;
                      }
                      break;
                    }
                    case 210: {
                      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
                      if (_bind$9.$tag === 1) {
                        const _ok = _bind$9;
                        _ok._0;
                      } else {
                        return _bind$9;
                      }
                      break;
                    }
                    case 106: {
                      break _L$2;
                    }
                    case 107: {
                      break _L$2;
                    }
                    case 108: {
                      break _L$2;
                    }
                    case 124: {
                      break _L$2;
                    }
                    case 125: {
                      break _L$2;
                    }
                    case 126: {
                      break _L$2;
                    }
                    case 12: {
                      break _L$2;
                    }
                    default: {
                      return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`constant expression opcode 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(code)}`, off));
                    }
                  }
                  break _L$5;
                }
                depth.val = depth.val + 1 | 0;
                const _bind$4 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
                if (_bind$4.$tag === 1) {
                  const _ok = _bind$4;
                  _ok._0;
                } else {
                  return _bind$4;
                }
              }
              break _L$3;
            }
            const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
            if (_bind$4.$tag === 1) {
              const _ok = _bind$4;
              _ok._0;
            } else {
              return _bind$4;
            }
          }
          break _L;
        }
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("extended constant expression", off));
      }
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm15decode__globals(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm16read__globaltype(r);
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm17skip__const__expr(r);
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        _ok._0;
      } else {
        return _bind$6;
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, start, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r))));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in global section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm12read__limits(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let flags;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    flags = _ok._0;
  } else {
    return _bind$4;
  }
  if ((flags & 4) !== 0) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("memory64/table64", off));
  }
  if ((flags & 2) !== 0) {
    const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
    let _tmp$2;
    if (_bind$5.$tag === 1) {
      const _ok = _bind$5;
      _tmp$2 = _ok._0;
    } else {
      return _bind$5;
    }
    const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
    if (_bind$6.$tag === 1) {
      const _ok = _bind$6;
      _ok._0;
    } else {
      return _bind$6;
    }
  }
  const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$2;
  if (_bind$5.$tag === 1) {
    const _ok = _bind$5;
    _tmp$2 = _ok._0;
  } else {
    return _bind$5;
  }
  const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
  if (_bind$6.$tag === 1) {
    const _ok = _bind$6;
    _ok._0;
  } else {
    return _bind$6;
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm18read__memory__desc(r) {
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__limits(r);
  let flags;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    flags = _ok._0;
  } else {
    return _bind$3;
  }
  if ((flags & 4) !== 0) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("memory64", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm17read__table__desc(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let elem_type;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    elem_type = _ok._0;
  } else {
    return _bind$3;
  }
  if (elem_type !== 112 && elem_type !== 111) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`table element type 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(elem_type)}`, off));
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__limits(r);
  let flags;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    flags = _ok._0;
  } else {
    return _bind$4;
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm15decode__imports(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let mod_name;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        mod_name = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let field_name;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        field_name = _ok._0;
      } else {
        return _bind$6;
      }
      const _bind$7 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let kind;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        kind = _ok._0;
      } else {
        return _bind$7;
      }
      const _bind$8 = kind;
      let desc;
      switch (_bind$8) {
        case 0: {
          const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$2;
          if (_bind$9.$tag === 1) {
            const _ok = _bind$9;
            _tmp$2 = _ok._0;
          } else {
            return _bind$9;
          }
          const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
          if (_bind$10.$tag === 1) {
            const _ok = _bind$10;
            desc = _ok._0;
          } else {
            return _bind$10;
          }
          break;
        }
        case 1: {
          const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm17read__table__desc(r);
          if (_bind$11.$tag === 1) {
            const _ok = _bind$11;
            desc = _ok._0;
          } else {
            return _bind$11;
          }
          break;
        }
        case 2: {
          const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm18read__memory__desc(r);
          if (_bind$12.$tag === 1) {
            const _ok = _bind$12;
            desc = _ok._0;
          } else {
            return _bind$12;
          }
          break;
        }
        case 3: {
          const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm16read__globaltype(r);
          if (_bind$13.$tag === 1) {
            const _ok = _bind$13;
            desc = _ok._0;
          } else {
            return _bind$13;
          }
          break;
        }
        default: {
          return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("bad import kind", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Import(mod_name, field_name, kind, desc));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in import section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13decode__types(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _tmp = _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
  let n;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    n = _ok._0;
  } else {
    return _bind$4;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$5 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let tag;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        tag = _ok._0;
      } else {
        return _bind$5;
      }
      if (tag !== 96) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("type form must be 0x60", start));
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$2;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        _tmp$2 = _ok._0;
      } else {
        return _bind$6;
      }
      const _bind$7 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
      let np;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        np = _ok._0;
      } else {
        return _bind$7;
      }
      const j = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (j.val < np) {
          const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
          if (_bind$8.$tag === 1) {
            const _ok = _bind$8;
            _ok._0;
          } else {
            return _bind$8;
          }
          j.val = j.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$3;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        _tmp$3 = _ok._0;
      } else {
        return _bind$8;
      }
      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$3);
      let nr;
      if (_bind$9.$tag === 1) {
        const _ok = _bind$9;
        nr = _ok._0;
      } else {
        return _bind$9;
      }
      const k = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (k.val < nr) {
          const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
          if (_bind$10.$tag === 1) {
            const _ok = _bind$10;
            _ok._0;
          } else {
            return _bind$10;
          }
          k.val = k.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, start, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r))));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("trailing bytes in type section", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(bytes) {
  if (bytes.length > 67108864) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("module size"));
  }
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(bytes);
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 4);
  let magic;
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    magic = _ok._0;
  } else {
    return _bind$3;
  }
  if ((0 >>> 0 < magic.length ? magic[0] : $oob()) !== 0 || ((1 >>> 0 < magic.length ? magic[1] : $oob()) !== 97 || ((2 >>> 0 < magic.length ? magic[2] : $oob()) !== 115 || (3 >>> 0 < magic.length ? magic[3] : $oob()) !== 109))) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("bad magic", 0));
  }
  const _bind$4 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(r);
  let version;
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    version = _ok._0;
  } else {
    return _bind$4;
  }
  if (version !== 1) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("unsupported version", 4));
  }
  const types = [];
  const imports = [];
  const funcs = [];
  const globals = [];
  const exports = [];
  const start = new _M0TPB8MutLocalGOiE(undefined);
  const codes = [];
  const passthrough = [];
  const customs = [];
  const last_section = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (!_M0MP411zhanshishan9liwenfuel3src4wasm6Reader7at__end(r)) {
      const section_start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$5 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let id;
      if (_bind$5.$tag === 1) {
        const _ok = _bind$5;
        id = _ok._0;
      } else {
        return _bind$5;
      }
      const _bind$6 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp;
      if (_bind$6.$tag === 1) {
        const _ok = _bind$6;
        _tmp = _ok._0;
      } else {
        return _bind$6;
      }
      const _bind$7 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp);
      let size;
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        size = _ok._0;
      } else {
        return _bind$7;
      }
      const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, size);
      let payload;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        payload = _ok._0;
      } else {
        return _bind$8;
      }
      if (id !== 0) {
        if (id < 1 || id > 12) {
          return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed(`unknown section id ${_M0MPC13int3Int18to__string_2einner(id, 10)}`, section_start));
        }
        if (id <= last_section.val) {
          return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed(`section out of order: ${_M0FP411zhanshishan9liwenfuel3src4wasm13section__name(id)}`, section_start));
        }
        last_section.val = id;
      }
      switch (id) {
        case 1: {
          const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm13decode__types(payload, types);
          if (_bind$9.$tag === 1) {
            const _ok = _bind$9;
            _ok._0;
          } else {
            return _bind$9;
          }
          break;
        }
        case 2: {
          const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__imports(payload, imports);
          if (_bind$10.$tag === 1) {
            const _ok = _bind$10;
            _ok._0;
          } else {
            return _bind$10;
          }
          break;
        }
        case 3: {
          const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm16decode__function(payload, funcs);
          if (_bind$11.$tag === 1) {
            const _ok = _bind$11;
            _ok._0;
          } else {
            return _bind$11;
          }
          break;
        }
        case 6: {
          const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__globals(payload, globals);
          if (_bind$12.$tag === 1) {
            const _ok = _bind$12;
            _ok._0;
          } else {
            return _bind$12;
          }
          break;
        }
        case 7: {
          const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__exports(payload, exports);
          if (_bind$13.$tag === 1) {
            const _ok = _bind$13;
            _ok._0;
          } else {
            return _bind$13;
          }
          break;
        }
        case 8: {
          const sr = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
          const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(sr);
          let _tmp$2;
          if (_bind$14.$tag === 1) {
            const _ok = _bind$14;
            _tmp$2 = _ok._0;
          } else {
            return _bind$14;
          }
          const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$2);
          let _tmp$3;
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            _tmp$3 = _ok._0;
          } else {
            return _bind$15;
          }
          start.val = _tmp$3;
          break;
        }
        case 10: {
          const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm13decode__codes(payload, codes);
          if (_bind$16.$tag === 1) {
            const _ok = _bind$16;
            _ok._0;
          } else {
            return _bind$16;
          }
          break;
        }
        case 0: {
          const _bind$17 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__custom(payload, customs);
          if (_bind$17.$tag === 1) {
            const _ok = _bind$17;
            _ok._0;
          } else {
            return _bind$17;
          }
          break;
        }
        default: {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(passthrough, { _0: id, _1: payload });
        }
      }
      continue;
    } else {
      break;
    }
  }
  if (funcs.length !== codes.length) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("function and code section length mismatch", 0));
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(types, imports, funcs, globals, exports, start.val, codes, passthrough, customs));
}
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(self, opcode) {
  return opcode < 0 || opcode >= 65536 ? undefined : _M0MPC15array5Array2atGOiE(self.static_costs, opcode);
}
function _M0FP411zhanshishan9liwenfuel3src4cost19canonical__encoding(m) {
  const out = [];
  const opcode = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (opcode.val < 65536) {
      let c;
      _L: {
        _L$2: {
          const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(m, opcode.val);
          if (_bind$3 === undefined) {
          } else {
            const _Some = _bind$3;
            const _c = _Some;
            c = _c;
            break _L$2;
          }
          break _L;
        }
        _M0MPC15array5Array4pushGyE(out, opcode.val >> 24 & 255);
        _M0MPC15array5Array4pushGyE(out, opcode.val >> 16 & 255);
        _M0MPC15array5Array4pushGyE(out, opcode.val >> 8 & 255);
        _M0MPC15array5Array4pushGyE(out, opcode.val & 255);
        _M0MPC15array5Array4pushGyE(out, c >> 24 & 255);
        _M0MPC15array5Array4pushGyE(out, c >> 16 & 255);
        _M0MPC15array5Array4pushGyE(out, c >> 8 & 255);
        _M0MPC15array5Array4pushGyE(out, c & 255);
      }
      opcode.val = opcode.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const ic = m.import_call_cost;
  _M0MPC15array5Array4pushGyE(out, ic >> 24 & 255);
  _M0MPC15array5Array4pushGyE(out, ic >> 16 & 255);
  _M0MPC15array5Array4pushGyE(out, ic >> 8 & 255);
  _M0MPC15array5Array4pushGyE(out, ic & 255);
  const _bind$3 = m.name;
  const _bind$4 = _M0MPC15bytes5Bytes9to__array(_M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView(_bind$3, 0, _bind$3.length), false));
  const _bind$5 = _bind$4.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$5) {
      const b = _bind$4[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(m) {
  const hex = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(_M0FP411zhanshishan9liwenfuel3src4cost19canonical__encoding(m));
  return _M0MPC16string10StringView9to__owned(_M0MPC16string6String21clamped__view_2einner(hex, 0, 16));
}
function _M0FP411zhanshishan9liwenfuel3src4cost8k5__cost(opcode) {
  switch (opcode) {
    case 17: {
      return 8;
    }
    case 19: {
      return 8;
    }
    case 109: {
      return 6;
    }
    case 110: {
      return 6;
    }
    case 111: {
      return 6;
    }
    case 112: {
      return 6;
    }
    case 127: {
      return 6;
    }
    case 128: {
      return 6;
    }
    case 129: {
      return 6;
    }
    case 130: {
      return 6;
    }
    case 149: {
      return 6;
    }
    case 163: {
      return 6;
    }
    case 145: {
      return 8;
    }
    case 159: {
      return 8;
    }
    default: {
      return 5;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4cost8k4__cost(opcode) {
  switch (opcode) {
    case 63: {
      return 2;
    }
    case 64: {
      return 0;
    }
    case 64521: {
      return 2;
    }
    case 64525: {
      return 2;
    }
    case 64528: {
      return 2;
    }
    default: {
      return 5;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model() {
  const table = _M0MPC15array5Array4makeGOiE(65536, undefined);
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const info = _bind$3[_];
      const _bind$5 = info.class;
      let c;
      switch (_bind$5) {
        case 0: {
          c = 0;
          break;
        }
        case 1: {
          c = 1;
          break;
        }
        case 2: {
          c = 2;
          break;
        }
        case 3: {
          c = 3;
          break;
        }
        case 4: {
          c = _M0FP411zhanshishan9liwenfuel3src4cost8k4__cost(info.opcode);
          break;
        }
        case 5: {
          c = _M0FP411zhanshishan9liwenfuel3src4cost8k5__cost(info.opcode);
          break;
        }
        default: {
          c = 0;
        }
      }
      _M0MPC15array5Array3setGOiE(table, info.opcode, c);
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(table, 20, "cost-v1");
}
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(self, opcode) {
  const _bind$3 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(self, opcode);
  if (_bind$3 === undefined) {
    return 0;
  } else {
    const _Some = _bind$3;
    const _c = _Some;
    return _c;
  }
}
function _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default() {
  return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(false, _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), "__lf_", false);
}
function _M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, func_index, want) {
  const n_imp_f = _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m);
  if (func_index < n_imp_f) {
    const k = new _M0TPB8MutLocalGiE(0);
    const _bind$3 = m.imports;
    const _bind$4 = _bind$3.length;
    let _tmp = 0;
    while (true) {
      const _ = _tmp;
      if (_ < _bind$4) {
        const imp = _bind$3[_];
        if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 0)) {
          if (k.val === func_index) {
            if (imp.desc >= 0 && imp.desc < m.types.length) {
              return $bytes_equal(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.types, imp.desc), want);
            }
          }
          k.val = k.val + 1 | 0;
        }
        _tmp = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    return false;
  } else {
    const local_idx = func_index - n_imp_f | 0;
    if (local_idx < 0 || local_idx >= m.funcs.length) {
      return false;
    }
    const t = _M0MPC15array5Array2atGiE(m.funcs, local_idx);
    return t >= 0 && t < m.types.length ? $bytes_equal(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.types, t), want) : false;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify10global__ok(m, global_index, want_type) {
  const n_imp_g = _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m);
  if (global_index < n_imp_g) {
    return false;
  }
  const local_idx = global_index - n_imp_g | 0;
  if (local_idx < 0 || local_idx >= m.globals.length) {
    return false;
  }
  const g = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.globals, local_idx);
  if (g.length < 2) {
    return false;
  }
  return _M0IPC14byte4BytePB2Eq5equal(0 >>> 0 < g.length ? g[0] : $oob(), want_type) && _M0IPC14byte4BytePB2Eq5equal(1 >>> 0 < g.length ? g[1] : $oob(), 1);
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v1(m, abi, violations) {
  if (abi.fuel_get < 0 || (abi.fuel_set < 0 || abi.status < 0)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, 0, "ABI export missing"));
    return undefined;
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.fuel_get, $bytes_literal$1)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.fuel_get, -1, "fuel_get signature mismatch"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.fuel_set, $bytes_literal$2)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.fuel_set, -1, "fuel_set signature mismatch"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.status, $bytes_literal$3)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.status, -1, "status signature mismatch"));
  }
  if (abi.fuel_global < 0 || abi.status_global < 0) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "ABI globals missing"));
    return undefined;
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify10global__ok(m, abi.fuel_global, 126)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "G_FUEL type or mutability wrong"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify10global__ok(m, abi.status_global, 127)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "G_STATUS type or mutability wrong"));
  }
  if (!abi.exhaust_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.exhaust_func, -1, "F_EXHAUST body mismatch"));
  }
  if (!abi.fuel_get_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.fuel_get, -1, "fuel_get body mismatch"));
  }
  if (!abi.fuel_set_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.fuel_set, -1, "fuel_set body mismatch"));
  }
  if (!abi.status_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.status, -1, "status body mismatch"));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v2(scan, func_index, cfg, violations) {
  const used = _M0MPC15array5Array4makeGbE(scan.charges.length, false);
  const _bind$3 = scan.segments;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const seg = _bind$3[_];
      const found = new _M0TPB8MutLocalGiE(-1);
      const k = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (k.val < scan.charges.length) {
          if (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, k.val).pos === seg.start) {
            found.val = k.val;
            break;
          }
          k.val = k.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      if (found.val < 0) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-201", func_index, seg.start, "missing charge point at segment start"));
      } else {
        _M0MPC15array5Array3setGbE(used, found.val, true);
        if (cfg.check_lazy && ((seg.is_loop_head || seg.is_entry) && !_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, found.val).has_check)) {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-204", func_index, seg.start, "missing check at loop head or function entry"));
        }
        const amount = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, found.val).amount;
        if (cfg.exact) {
          if (BigInt.asUintN(64, amount) !== BigInt.asUintN(64, BigInt.asUintN(64, BigInt(seg.cost)))) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-202", func_index, seg.start, `charge amount ${_M0MPC15int645Int6418to__string_2einner(amount, 10)} != segment cost ${_M0MPC13int3Int18to__string_2einner(seg.cost, 10)}`));
          }
        } else {
          if (BigInt.asIntN(64, amount) < BigInt.asIntN(64, BigInt.asUintN(64, BigInt(seg.cost)))) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-202", func_index, seg.start, `charge amount ${_M0MPC15int645Int6418to__string_2einner(amount, 10)} < segment cost ${_M0MPC13int3Int18to__string_2einner(seg.cost, 10)}`));
          }
        }
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const c = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (c.val < scan.charges.length) {
      if (!_M0MPC15array5Array2atGbE(used, c.val)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-203", func_index, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, c.val).pos, "stray charge fragment"));
      }
      c.val = c.val + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify10imm__equal(a, b) {
  let x;
  let y;
  _L: {
    let x2;
    let x1;
    let y1;
    let y2;
    _L$2: {
      let x$2;
      let y$2;
      _L$3: {
        let a2;
        let a1;
        let b1;
        let b2;
        _L$4: {
          let x$3;
          let y$3;
          _L$5: {
            let x$4;
            let y$4;
            _L$6: {
              let x$5;
              let y$5;
              _L$7: {
                let x$6;
                let y$6;
                _L$8: {
                  let x2$2;
                  let x1$2;
                  let y1$2;
                  let y2$2;
                  _L$9: {
                    let x$7;
                    let y$7;
                    _L$10: {
                      let x$8;
                      let y$8;
                      _L$11: {
                        switch (a.$tag) {
                          case 0: {
                            if (b.$tag === 0) {
                              return true;
                            } else {
                              return false;
                            }
                          }
                          case 1: {
                            const _U32 = a;
                            const _x = _U32._0;
                            if (b.$tag === 1) {
                              const _U32$2 = b;
                              const _y = _U32$2._0;
                              x$8 = _x;
                              y$8 = _y;
                              break _L$11;
                            } else {
                              return false;
                            }
                          }
                          case 2: {
                            const _Idx = a;
                            const _x$2 = _Idx._0;
                            if (b.$tag === 2) {
                              const _Idx$2 = b;
                              const _y = _Idx$2._0;
                              x$7 = _x$2;
                              y$7 = _y;
                              break _L$10;
                            } else {
                              return false;
                            }
                          }
                          case 3: {
                            const _Idx2 = a;
                            const _x1 = _Idx2._0;
                            const _x2 = _Idx2._1;
                            if (b.$tag === 3) {
                              const _Idx2$2 = b;
                              const _y1 = _Idx2$2._0;
                              const _y2 = _Idx2$2._1;
                              x2$2 = _x2;
                              x1$2 = _x1;
                              y1$2 = _y1;
                              y2$2 = _y2;
                              break _L$9;
                            } else {
                              return false;
                            }
                          }
                          case 5: {
                            const _I32 = a;
                            const _x$3 = _I32._0;
                            if (b.$tag === 5) {
                              const _I32$2 = b;
                              const _y = _I32$2._0;
                              x$6 = _x$3;
                              y$6 = _y;
                              break _L$8;
                            } else {
                              return false;
                            }
                          }
                          case 6: {
                            const _I64 = a;
                            const _x$4 = _I64._0;
                            if (b.$tag === 6) {
                              const _I64$2 = b;
                              const _y = _I64$2._0;
                              x$5 = _x$4;
                              y$5 = _y;
                              break _L$7;
                            } else {
                              return false;
                            }
                          }
                          case 7: {
                            const _F32Bits = a;
                            const _x$5 = _F32Bits._0;
                            if (b.$tag === 7) {
                              const _F32Bits$2 = b;
                              const _y = _F32Bits$2._0;
                              x$4 = _x$5;
                              y$4 = _y;
                              break _L$6;
                            } else {
                              return false;
                            }
                          }
                          case 8: {
                            const _F64Bits = a;
                            const _x$6 = _F64Bits._0;
                            if (b.$tag === 8) {
                              const _F64Bits$2 = b;
                              const _y = _F64Bits$2._0;
                              x$3 = _x$6;
                              y$3 = _y;
                              break _L$5;
                            } else {
                              return false;
                            }
                          }
                          case 9: {
                            const _MemArg = a;
                            const _a1 = _MemArg._0;
                            const _a2 = _MemArg._1;
                            if (b.$tag === 9) {
                              const _MemArg$2 = b;
                              const _b1 = _MemArg$2._0;
                              const _b2 = _MemArg$2._1;
                              a2 = _a2;
                              a1 = _a1;
                              b1 = _b1;
                              b2 = _b2;
                              break _L$4;
                            } else {
                              return false;
                            }
                          }
                          case 10: {
                            const _BlockType = a;
                            const _x$7 = _BlockType._0;
                            if (b.$tag === 10) {
                              const _BlockType$2 = b;
                              const _y = _BlockType$2._0;
                              x$2 = _x$7;
                              y$2 = _y;
                              break _L$3;
                            } else {
                              return false;
                            }
                          }
                          case 11: {
                            const _CallIndirect = a;
                            const _x1$2 = _CallIndirect._0;
                            const _x2$2 = _CallIndirect._1;
                            if (b.$tag === 11) {
                              const _CallIndirect$2 = b;
                              const _y1 = _CallIndirect$2._0;
                              const _y2 = _CallIndirect$2._1;
                              x2 = _x2$2;
                              x1 = _x1$2;
                              y1 = _y1;
                              y2 = _y2;
                              break _L$2;
                            } else {
                              return false;
                            }
                          }
                          case 12: {
                            const _RefType = a;
                            const _x$8 = _RefType._0;
                            if (b.$tag === 12) {
                              const _RefType$2 = b;
                              const _y = _RefType$2._0;
                              x = _x$8;
                              y = _y;
                              break _L;
                            } else {
                              return false;
                            }
                          }
                          default: {
                            return false;
                          }
                        }
                      }
                      return x$8 === y$8;
                    }
                    return x$7 === y$7;
                  }
                  return x1$2 === y1$2 && x2$2 === y2$2;
                }
                return x$6 === y$6;
              }
              return BigInt.asUintN(64, x$5) === BigInt.asUintN(64, y$5);
            }
            return x$4 === y$4;
          }
          return BigInt.asUintN(64, x$3) === BigInt.asUintN(64, y$3);
        }
        return a1 === b1 && a2 === b2;
      }
      return _M0IPC14byte4BytePB2Eq5equal(x$2, y$2);
    }
    return x1 === y1 && x2 === y2;
  }
  return _M0IPC14byte4BytePB2Eq5equal(x, y);
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v3(orig, instrumented, erased_bodies, abi, violations) {
  const n = orig.codes.length;
  if (n !== erased_bodies.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", -1, -1, "function count mismatch after erase"));
    return undefined;
  }
  const fi = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (fi.val < n) {
      const a = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.codes, fi.val).instrs;
      const b = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, fi.val);
      if (a.length !== b.length) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, -1, `instruction count mismatch after erase: ${_M0MPC13int3Int18to__string_2einner(a.length, 10)} vs ${_M0MPC13int3Int18to__string_2einner(b.length, 10)}`));
      } else {
        const i = new _M0TPB8MutLocalGiE(0);
        while (true) {
          if (i.val < a.length) {
            if (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).opcode !== _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i.val).opcode || !_M0FP411zhanshishan9liwenfuel3src6verify10imm__equal(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).imm, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i.val).imm)) {
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).offset, `instruction mismatch at index ${_M0MPC13int3Int18to__string_2einner(i.val, 10)}`));
              break;
            }
            i.val = i.val + 1 | 0;
            continue;
          } else {
            break;
          }
        }
      }
      if (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.codes, fi.val).locals.length !== _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.codes, fi.val).locals.length) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, -1, "locals mismatch"));
      }
      fi.val = fi.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const g = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (g.val < erased_bodies.length) {
      const _bind$3 = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, g.val);
      const _bind$4 = _bind$3.length;
      let _tmp = 0;
      while (true) {
        const _ = _tmp;
        if (_ < _bind$4) {
          const instr = _bind$3[_];
          if (instr.opcode === 35 || instr.opcode === 36) {
            let i;
            _L: {
              _L$2: {
                const _bind$5 = instr.imm;
                if (_bind$5.$tag === 2) {
                  const _Idx = _bind$5;
                  const _i = _Idx._0;
                  i = _i;
                  break _L$2;
                }
                break _L;
              }
              if (i === abi.fuel_global || i === abi.status_global) {
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-302", g.val, instr.offset, "original code accesses ABI global"));
              }
            }
          }
          _tmp = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      g.val = g.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const n_exp = orig.exports.length;
  if (instrumented.exports.length < n_exp) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original exports removed"));
  } else {
    const e = new _M0TPB8MutLocalGiE(0);
    while (true) {
      if (e.val < n_exp) {
        if (_M0IP016_24default__implPB2Eq10not__equalGsE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.exports, e.val).name, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).name) || _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.exports, e.val).index !== _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).index) {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, `export prefix changed: ${_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).name}`));
        }
        e.val = e.val + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  }
  if (instrumented.funcs.length < orig.funcs.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original functions removed"));
  }
  if (instrumented.globals.length < orig.globals.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original globals removed"));
  }
  if (instrumented.types.length < orig.types.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original types removed"));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v4(instrumented, original, rule_id, erased_sha256, violations) {
  const cert_payload = new _M0TPB8MutLocalGOzE(undefined);
  const _bind$3 = instrumented.customs;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const c = _bind$3[_];
      if (c.name === "liwenfuel.cert") {
        cert_payload.val = c.payload;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  let payload;
  _L: {
    const _bind$5 = cert_payload.val;
    if (_bind$5 === undefined) {
      return;
    } else {
      const _Some = _bind$5;
      const _payload = _Some;
      payload = _payload;
      break _L;
    }
  }
  let cert;
  _L$2: {
    const _bind$5 = _M0FP411zhanshishan9liwenfuel3src4cert18parse__certificate(payload);
    if (_bind$5 === undefined) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate is malformed"));
      return;
    } else {
      const _Some = _bind$5;
      const _cert = _Some;
      cert = _cert;
      break _L$2;
    }
  }
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(cert.rule_id, rule_id)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, `certificate rule_id mismatch: ${cert.rule_id} vs ${rule_id}`));
  }
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(cert.erased_sha256, erased_sha256)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate erased_sha256 mismatch"));
  }
  let orig;
  _L$3: {
    if (original === undefined) {
      return;
    } else {
      const _Some = original;
      const _orig = _Some;
      orig = _orig;
      break _L$3;
    }
  }
  const want = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(orig);
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(cert.orig_sha256, want)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate orig_sha256 mismatch"));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify14encode__erased(m, erased_bodies) {
  const codes = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < m.codes.length) {
      if (i.val < erased_bodies.length) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, i.val).locals, _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, i.val)));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const customs = [];
  const _bind$3 = m.customs;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const c = _bind$3[_];
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(c.name, "liwenfuel.cert")) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(customs, c);
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, customs));
}
function _M0FP411zhanshishan9liwenfuel3src6verify10instr__sig(opcode, imm) {
  let imm_sig;
  switch (imm.$tag) {
    case 0: {
      imm_sig = "n";
      break;
    }
    case 2: {
      imm_sig = "idx";
      break;
    }
    case 3: {
      imm_sig = "idx2";
      break;
    }
    case 5: {
      imm_sig = "i32";
      break;
    }
    case 6: {
      imm_sig = "i64";
      break;
    }
    case 10: {
      imm_sig = "bt";
      break;
    }
    case 9: {
      imm_sig = "memarg";
      break;
    }
    default: {
      imm_sig = "other";
    }
  }
  return `${_M0MPC13int3Int18to__string_2einner(opcode, 10)}:${imm_sig}`;
}
function _M0FP411zhanshishan9liwenfuel3src6verify4sigs(instrs) {
  const out = [];
  const i = new _M0TPB8MutLocalGiE(0);
  const n = instrs.length > 0 && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, instrs.length - 1 | 0).opcode === 11 ? instrs.length - 1 | 0 : instrs.length;
  while (true) {
    if (i.val < n) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, _M0FP411zhanshishan9liwenfuel3src6verify10instr__sig(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).imm));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return out;
}
function _M0FP411zhanshishan9liwenfuel3src6verify11sigs__equal(a, b) {
  if (a.length !== b.length) {
    return false;
  }
  const _bind$3 = 0;
  const _bind$4 = a.length;
  let _tmp = _bind$3;
  while (true) {
    const i = _tmp;
    if (i < _bind$4) {
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i))) {
        return false;
      }
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(body, expected) {
  return _M0FP411zhanshishan9liwenfuel3src6verify11sigs__equal(_M0FP411zhanshishan9liwenfuel3src6verify4sigs(body.instrs), expected);
}
function _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk1() {
  return ["35:idx", "66:i64", "32:idx", "173:n", "124:n", "125:n", "36:idx", "35:idx", "66:i64", "83:n", "4:bt", "16:idx", "11:n", "32:idx", "32:idx", "32:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk8() {
  return ["35:idx", "66:i64", "32:idx", "173:n", "66:i64", "124:n", "66:i64", "136:n", "124:n", "125:n", "36:idx", "35:idx", "66:i64", "83:n", "4:bt", "16:idx", "11:n", "32:idx", "32:idx", "32:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify17expect__dyn__grow() {
  return ["35:idx", "66:i64", "32:idx", "173:n", "66:i64", "126:n", "124:n", "125:n", "36:idx", "35:idx", "66:i64", "83:n", "4:bt", "16:idx", "11:n", "32:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify15expect__exhaust() {
  return ["65:i32", "36:idx", "0:n"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__get() {
  return ["35:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__set() {
  return ["66:i64", "66:i64", "32:idx", "32:idx", "66:i64", "85:n", "27:n", "32:idx", "66:i64", "83:n", "27:n", "36:idx", "65:i32", "36:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify14expect__status() {
  return ["35:idx"];
}
function _M0FP411zhanshishan9liwenfuel3src6verify18find__export__func(m, name) {
  const _bind$3 = m.exports;
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const e = _bind$3[_];
      if (e.name === name && _M0IPC14byte4BytePB2Eq5equal(e.kind, 0)) {
        return e.index;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return -1;
}
function _M0FP411zhanshishan9liwenfuel3src6verify13identify__abi(m, prefix) {
  const fuel_get = _M0FP411zhanshishan9liwenfuel3src6verify18find__export__func(m, `${prefix}fuel_get`);
  const fuel_set = _M0FP411zhanshishan9liwenfuel3src6verify18find__export__func(m, `${prefix}fuel_set`);
  const status = _M0FP411zhanshishan9liwenfuel3src6verify18find__export__func(m, `${prefix}status`);
  const n_f = m.funcs.length;
  const has_abi_funcs = n_f >= 7;
  const exhaust_func = has_abi_funcs ? (n_f - 7 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m) | 0 : -1;
  const dyn_grow = has_abi_funcs ? (n_f - 3 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m) | 0 : -1;
  const dyn_bulk8 = has_abi_funcs ? (n_f - 2 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m) | 0 : -1;
  const dyn_bulk1 = has_abi_funcs ? (n_f - 1 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m) | 0 : -1;
  const n_g = m.globals.length;
  const fuel_global = n_g >= 2 ? (n_g - 2 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m) | 0 : -1;
  const status_global = n_g >= 2 ? (n_g - 1 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m) | 0 : -1;
  const idx = new _M0TP411zhanshishan9liwenfuel3src6verify3Abi(true, fuel_global, status_global, exhaust_func, dyn_grow, dyn_bulk8, dyn_bulk1, fuel_get, fuel_set, status, false, false, false, false, false, false, false);
  const a = new _M0TPB8MutLocalGRP411zhanshishan9liwenfuel3src6verify3AbiE(idx);
  if (has_abi_funcs) {
    const base = m.funcs.length - 7 | 0;
    const _tmp = a.val;
    a.val = new _M0TP411zhanshishan9liwenfuel3src6verify3Abi(_tmp.constants_ok, _tmp.fuel_global, _tmp.status_global, _tmp.exhaust_func, _tmp.dyn_grow, _tmp.dyn_bulk8, _tmp.dyn_bulk1, _tmp.fuel_get, _tmp.fuel_set, _tmp.status, _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base), _M0FP411zhanshishan9liwenfuel3src6verify15expect__exhaust()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 1 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__get()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 2 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__set()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 3 | 0), _M0FP411zhanshishan9liwenfuel3src6verify14expect__status()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 4 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__dyn__grow()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 5 | 0), _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk8()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 6 | 0), _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk1()));
  }
  return a.val;
}
function _M0FP411zhanshishan9liwenfuel3src6verify13contains__int(xs, v) {
  const _bind$3 = xs.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const x = xs[_];
      if (x === v) {
        return true;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return false;
}
function _M0FP411zhanshishan9liwenfuel3src6verify7idx__is(imm, want) {
  let i;
  _L: {
    if (imm.$tag === 2) {
      const _Idx = imm;
      const _i = _Idx._0;
      i = _i;
      break _L;
    } else {
      return false;
    }
  }
  return i === want;
}
function _M0FP411zhanshishan9liwenfuel3src6verify15match__fragment(instrs, i, fuel_global, _status_global, exhaust_func, dyn_funcs) {
  const n = instrs.length;
  if ((i + 9 | 0) < n && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).opcode === 35 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).imm, fuel_global) && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).opcode === 66 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 2 | 0).opcode === 125 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 3 | 0).opcode === 36 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 3 | 0).imm, fuel_global) && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 4 | 0).opcode === 35 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 4 | 0).imm, fuel_global) && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 5 | 0).opcode === 66 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 6 | 0).opcode === 83 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 7 | 0).opcode === 4 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 8 | 0).opcode === 16 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 8 | 0).imm, exhaust_func) && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 9 | 0).opcode === 11)))))))))))))) {
    let amount;
    const _bind$3 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
    if (_bind$3.$tag === 6) {
      const _I64 = _bind$3;
      const _v = _I64._0;
      amount = _v;
    } else {
      amount = 0n;
    }
    let zero;
    let v;
    _L: {
      _L$2: {
        const _bind$4 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 5 | 0).imm;
        if (_bind$4.$tag === 6) {
          const _I64 = _bind$4;
          const _v = _I64._0;
          v = _v;
          break _L$2;
        } else {
          zero = false;
        }
        break _L;
      }
      zero = BigInt.asUintN(64, v) === BigInt.asUintN(64, 0n);
    }
    if (!zero) {
      return undefined;
    }
    return new _M0TP411zhanshishan9liwenfuel3src6verify9FragMatch("eager", amount, -1, 10);
  }
  if ((i + 3 | 0) < n && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).opcode === 35 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).imm, fuel_global) && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).opcode === 66 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 2 | 0).opcode === 125 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 3 | 0).opcode === 36 && _M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 3 | 0).imm, fuel_global))))))) {
    let amount;
    const _bind$3 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
    if (_bind$3.$tag === 6) {
      const _I64 = _bind$3;
      const _v = _I64._0;
      amount = _v;
    } else {
      amount = 0n;
    }
    return new _M0TP411zhanshishan9liwenfuel3src6verify9FragMatch("charge", amount, -1, 4);
  }
  if ((i + 5 | 0) < n && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).opcode === 35 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).imm, fuel_global) && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).opcode === 66 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 2 | 0).opcode === 83 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 3 | 0).opcode === 4 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 4 | 0).opcode === 16 && (_M0FP411zhanshishan9liwenfuel3src6verify7idx__is(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 4 | 0).imm, exhaust_func) && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 5 | 0).opcode === 11)))))))) {
    let zero;
    let v;
    _L: {
      _L$2: {
        const _bind$3 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
        if (_bind$3.$tag === 6) {
          const _I64 = _bind$3;
          const _v = _I64._0;
          v = _v;
          break _L$2;
        } else {
          zero = false;
        }
        break _L;
      }
      zero = BigInt.asUintN(64, v) === BigInt.asUintN(64, 0n);
    }
    if (!zero) {
      return undefined;
    }
    return new _M0TP411zhanshishan9liwenfuel3src6verify9FragMatch("check", 0n, -1, 6);
  }
  if (i < n && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).opcode === 16) {
    let t;
    _L: {
      _L$2: {
        const _bind$3 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).imm;
        if (_bind$3.$tag === 2) {
          const _Idx = _bind$3;
          const _t = _Idx._0;
          t = _t;
          break _L$2;
        }
        break _L;
      }
      if (_M0FP411zhanshishan9liwenfuel3src6verify13contains__int(dyn_funcs, t)) {
        return new _M0TP411zhanshishan9liwenfuel3src6verify9FragMatch("dyn", 0n, t, 1);
      }
    }
  }
  return undefined;
}
function _M0FP411zhanshishan9liwenfuel3src6verify8cost__of(cm, imported_funcs, instr) {
  if (instr.opcode === 16) {
    let idx;
    _L: {
      const _bind$3 = instr.imm;
      if (_bind$3.$tag === 2) {
        const _Idx = _bind$3;
        const _idx = _Idx._0;
        idx = _idx;
        break _L;
      } else {
        return _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(cm, 16);
      }
    }
    return idx < imported_funcs ? cm.import_call_cost : _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(cm, 16);
  } else {
    return _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(cm, instr.opcode);
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, start, cost, is_loop, entry_hint) {
  if (cost > 0) {
    const is_entry = entry_hint || start === 0;
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(out, new _M0TP411zhanshishan9liwenfuel3src6verify6SegReq(start, cost, is_loop, is_entry));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify14is__terminator(code) {
  switch (code) {
    case 12: {
      return true;
    }
    case 13: {
      return true;
    }
    case 14: {
      return true;
    }
    case 15: {
      return true;
    }
    case 18: {
      return true;
    }
    case 19: {
      return true;
    }
    case 0: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify17is__unconditional(code) {
  switch (code) {
    case 12: {
      return true;
    }
    case 14: {
      return true;
    }
    case 15: {
      return true;
    }
    case 18: {
      return true;
    }
    case 19: {
      return true;
    }
    case 0: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify6rescan(instrs, cm, imported_funcs) {
  const out = [];
  const seg_start = new _M0TPB8MutLocalGiE(0);
  const seg_cost = new _M0TPB8MutLocalGiE(0);
  const seg_is_loop = new _M0TPB8MutLocalGbE(false);
  const seen_instr_in_seg = new _M0TPB8MutLocalGbE(false);
  const next_is_loop_head = new _M0TPB8MutLocalGbE(false);
  const dead = new _M0TPB8MutLocalGbE(false);
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrs.length) {
      const instr = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val);
      const code = instr.opcode;
      if (code === 2 || (code === 3 || code === 4)) {
        if (!dead.val) {
          if (!seen_instr_in_seg.val) {
            seg_start.val = i.val;
          }
          seg_cost.val = seg_cost.val + _M0FP411zhanshishan9liwenfuel3src6verify8cost__of(cm, imported_funcs, instr) | 0;
          seen_instr_in_seg.val = true;
        }
        _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, seg_start.val, seg_cost.val, seg_is_loop.val, i.val === 0);
        seg_cost.val = 0;
        seg_is_loop.val = false;
        seen_instr_in_seg.val = false;
        dead.val = false;
        if (code === 3) {
          next_is_loop_head.val = true;
        }
        i.val = i.val + 1 | 0;
      } else {
        if (code === 5) {
          if (!dead.val) {
            if (!seen_instr_in_seg.val) {
              seg_start.val = i.val;
            }
            seg_cost.val = seg_cost.val + _M0FP411zhanshishan9liwenfuel3src6verify8cost__of(cm, imported_funcs, instr) | 0;
            seen_instr_in_seg.val = true;
          }
          _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, seg_start.val, seg_cost.val, seg_is_loop.val, i.val === 0);
          seg_cost.val = 0;
          seg_is_loop.val = false;
          seen_instr_in_seg.val = false;
          dead.val = false;
          i.val = i.val + 1 | 0;
        } else {
          if (code === 11) {
            _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, seg_start.val, seg_cost.val, seg_is_loop.val, i.val === 0);
            seg_cost.val = 0;
            seg_is_loop.val = false;
            seen_instr_in_seg.val = false;
            dead.val = false;
            i.val = i.val + 1 | 0;
          } else {
            if (_M0FP411zhanshishan9liwenfuel3src6verify14is__terminator(code)) {
              if (!dead.val) {
                if (!seen_instr_in_seg.val) {
                  seg_start.val = i.val;
                  if (next_is_loop_head.val) {
                    seg_is_loop.val = true;
                    next_is_loop_head.val = false;
                  }
                }
                seg_cost.val = seg_cost.val + _M0FP411zhanshishan9liwenfuel3src6verify8cost__of(cm, imported_funcs, instr) | 0;
                seen_instr_in_seg.val = true;
              }
              _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, seg_start.val, seg_cost.val, seg_is_loop.val, i.val === 0);
              seg_cost.val = 0;
              seg_is_loop.val = false;
              seen_instr_in_seg.val = false;
              if (_M0FP411zhanshishan9liwenfuel3src6verify17is__unconditional(code)) {
                dead.val = true;
              }
              i.val = i.val + 1 | 0;
            } else {
              if (!dead.val) {
                if (!seen_instr_in_seg.val) {
                  seg_start.val = i.val;
                  if (next_is_loop_head.val) {
                    seg_is_loop.val = true;
                    next_is_loop_head.val = false;
                  }
                }
                seg_cost.val = seg_cost.val + _M0FP411zhanshishan9liwenfuel3src6verify8cost__of(cm, imported_funcs, instr) | 0;
                seen_instr_in_seg.val = true;
              }
              i.val = i.val + 1 | 0;
            }
          }
        }
      }
      continue;
    } else {
      break;
    }
  }
  _M0FP411zhanshishan9liwenfuel3src6verify10flush__seg(out, seg_start.val, seg_cost.val, seg_is_loop.val, false);
  return out;
}
function _M0FP411zhanshishan9liwenfuel3src6verify14scan__function(instrs, cm, imported_funcs, fuel_global, status_global, exhaust_func, dyn_funcs) {
  const erased = [];
  const charges = [];
  const dyn_calls = [];
  const stray = 0;
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrs.length) {
      let frag;
      _L: {
        _L$2: {
          const _bind$3 = _M0FP411zhanshishan9liwenfuel3src6verify15match__fragment(instrs, i.val, fuel_global, status_global, exhaust_func, dyn_funcs);
          if (_bind$3 === undefined) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(erased, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
            i.val = i.val + 1 | 0;
          } else {
            const _Some = _bind$3;
            const _frag = _Some;
            frag = _frag;
            break _L$2;
          }
          break _L;
        }
        if (frag.kind === "dyn") {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(dyn_calls, { _0: erased.length, _1: frag.target });
        } else {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(charges, new _M0TP411zhanshishan9liwenfuel3src6verify6Charge(erased.length, frag.amount, frag.kind === "eager" || frag.kind === "check"));
        }
        i.val = i.val + frag.len | 0;
      }
      continue;
    } else {
      break;
    }
  }
  const segments = _M0FP411zhanshishan9liwenfuel3src6verify6rescan(erased, cm, imported_funcs);
  const max_seg = 0;
  const max_seg_mut = new _M0TPB8MutLocalGiE(max_seg);
  const _bind$3 = segments.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const s = segments[_];
      if (s.cost > max_seg_mut.val) {
        max_seg_mut.val = s.cost;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src6verify10ScanResult(erased, charges, segments, max_seg_mut.val, stray, dyn_calls);
}
function _M0FP411zhanshishan9liwenfuel3src6verify6verify(instrumented, original, cfg) {
  const violations = [];
  let m;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(instrumented);
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        m = _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L$2;
      }
      break _L;
    }
    const err = _try_err;
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(err), -1, _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(err), _M0MP411zhanshishan9liwenfuel3src4wasm7LfError8describe(err)));
    return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(false, violations, 0, 0, 0, !(original === undefined), "");
  }
  const abi = _M0FP411zhanshishan9liwenfuel3src6verify13identify__abi(m, cfg.prefix);
  _M0FP411zhanshishan9liwenfuel3src6verify9check__v1(m, abi, violations);
  const fuel_global = abi.fuel_global;
  const dyn_funcs = [abi.dyn_grow, abi.dyn_bulk8, abi.dyn_bulk1];
  const total_charges = new _M0TPB8MutLocalGiE(0);
  const max_seg = new _M0TPB8MutLocalGiE(0);
  const erased_bodies = [];
  const n_orig_funcs = m.funcs.length - 7 | 0;
  const n_imp_f = _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m);
  const fi = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (fi.val < n_orig_funcs) {
      const body = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, fi.val);
      const scan = _M0FP411zhanshishan9liwenfuel3src6verify14scan__function(body.instrs, cfg.cost, n_imp_f, fuel_global, abi.status_global, abi.exhaust_func, dyn_funcs);
      _M0FP411zhanshishan9liwenfuel3src6verify9check__v2(scan, fi.val, cfg, violations);
      total_charges.val = total_charges.val + scan.charges.length | 0;
      if (scan.max_segment_cost > max_seg.val) {
        max_seg.val = scan.max_segment_cost;
      }
      _M0MPC15array5Array4pushGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, scan.erased);
      fi.val = fi.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const erased_sha = new _M0TPB8MutLocalGsE("");
  let orig_bytes;
  _L$2: {
    _L$3: {
      if (original === undefined) {
        erased_sha.val = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(_M0FP411zhanshishan9liwenfuel3src6verify14encode__erased(m, erased_bodies));
      } else {
        const _Some = original;
        const _orig_bytes = _Some;
        orig_bytes = _orig_bytes;
        break _L$3;
      }
      break _L$2;
    }
    let orig;
    let _try_err$2;
    _L$4: {
      _L$5: {
        const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(orig_bytes);
        if (_bind$3.$tag === 1) {
          const _ok = _bind$3;
          orig = _ok._0;
        } else {
          const _err = _bind$3;
          _try_err$2 = _err._0;
          break _L$5;
        }
        break _L$4;
      }
      const err = _try_err$2;
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src6verify9ViolationE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", -1, _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(err), `original undecodable: ${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError8describe(err)}`));
      return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(false, violations, n_orig_funcs, total_charges.val, max_seg.val, true, "");
    }
    _M0FP411zhanshishan9liwenfuel3src6verify9check__v3(orig, m, erased_bodies, abi, violations);
    erased_sha.val = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(_M0FP411zhanshishan9liwenfuel3src6verify14encode__erased(m, erased_bodies));
  }
  _M0FP411zhanshishan9liwenfuel3src6verify9check__v4(m, original, _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(cfg.cost), erased_sha.val, violations);
  return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(violations.length === 0, violations, n_orig_funcs, total_charges.val, max_seg.val, !(original === undefined), erased_sha.val);
}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test43____test__7665726966795f746573742e6d6274__0() {
  const m = $bytes_literal$4;
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(m, undefined, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  return _M0FPB13assert__false(r.ok, undefined, "src/verify/verify_test.mbt:7:3-7:21@zhanshishan/liwenfuel");
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBit__Async__Test__Driver__ImplE(_discard_) {}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__escape__json(value) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner((Math.imul(value.length, 2) | 0) + 4 | 0);
  _M0IPB13StringBuilderPB6Logger11write__char(buf, 34);
  const start = new _M0TPB8MutLocalGiE(0);
  const _bind$3 = 0;
  const _bind$4 = value.length;
  let _tmp = _bind$3;
  while (true) {
    const i = _tmp;
    if (i < _bind$4) {
      const code = i >>> 0 < value.length ? value.charCodeAt(i) : $oob();
      if (_M0IPC16uint166UInt16PB2Eq5equal(code, 34) || (_M0IPC16uint166UInt16PB2Eq5equal(code, 92) || code < 32)) {
        _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE(buf, value, start.val, i - start.val | 0);
        switch (code) {
          case 34: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\\"");
            break;
          }
          case 92: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\\\");
            break;
          }
          case 8: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\b");
            break;
          }
          case 9: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\t");
            break;
          }
          case 10: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\n");
            break;
          }
          case 12: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\f");
            break;
          }
          case 13: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\r");
            break;
          }
          default: {
            _M0IPB13StringBuilderPB6Logger13write__string(buf, "\\u00");
            _M0IPB13StringBuilderPB6Logger11write__char(buf, code < 16 ? 48 : 49);
            _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE(buf, "0123456789abcdef", code & 15, 1);
          }
        }
        start.val = i + 1 | 0;
      }
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE(buf, value, start.val, value.length - start.val | 0);
  _M0IPB13StringBuilderPB6Logger11write__char(buf, 34);
  return _M0MPB13StringBuilder10to__string(buf);
}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__catch__error(f, on_ok, on_err) {
  _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test42moonbit__test__driver__internal__js__catch(() => {
    let _try_err;
    _L: {
      const _bind$3 = f();
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L;
      }
      on_ok();
      return;
    }
    const err = _try_err;
    on_err(err);
  }, (err_str) => {
    on_err(new _M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(err_str));
  });
}
function _M0IP411zhanshishan9liwenfuel3src22verify__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__test(_discard_, filename, index, handle_start, handle_result, error_to_string) {
  let index_map;
  _L: {
    const _bind$3 = _M0MPB3Map3getGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test48moonbit__test__driver__internal__no__args__tests, filename);
    if (_bind$3 === undefined) {
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
    } else {
      const _Some = _bind$3;
      const _index_map = _Some;
      index_map = _index_map;
      break _L;
    }
  }
  let f;
  let attrs;
  _L$2: {
    const _bind$3 = _M0MPB3Map3getGiUWEuQRPC15error5ErrorNsEE(index_map, index);
    if (_bind$3 === undefined) {
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
    } else {
      const _Some = _bind$3;
      const _x = _Some;
      const _f = _x._0;
      const _attrs = _x._1;
      f = _f;
      attrs = _attrs;
      break _L$2;
    }
  }
  let name;
  if (attrs.length >= 1) {
    const _name = attrs[0];
    name = _name;
  } else {
    name = "";
  }
  handle_start();
  _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__catch__error(f, () => {
    handle_result(name, "", false);
  }, (err) => {
    handle_result(name, error_to_string(err), false);
  });
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src22verify__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(true);
}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test29moonbit__test__driver__finish() {}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, filename, index) {
  const handle_start = () => {
    const file_name = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
    _M0FPB7printlnGsE("----- BEGIN MOON TEST RESULT -----");
    const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(33);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "{\"type\":\"start\",\"file\":");
    _M0MPB13StringBuilder13write__objectGsE(_string_builder, file_name);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, ",\"index\":");
    _M0MPB13StringBuilder13write__objectGiE(_string_builder, index);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "}");
    _M0FPB7printlnGsE(_M0MPB13StringBuilder10to__string(_string_builder));
    _M0FPB7printlnGsE("----- END MOON TEST RESULT -----");
  };
  const handle_result = (_testname, message, skipped) => {
    if (!skipped && false) {
    }
    const file_name = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
    const message$2 = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test45moonbit__test__driver__internal__escape__json(message);
    _M0FPB7printlnGsE("----- BEGIN MOON TEST RESULT -----");
    const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(45);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "{\"type\":\"result\",\"file\":");
    _M0MPB13StringBuilder13write__objectGsE(_string_builder, file_name);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, ",\"index\":");
    _M0MPB13StringBuilder13write__objectGiE(_string_builder, index);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, ",\"message\":");
    _M0MPB13StringBuilder13write__objectGsE(_string_builder, message$2);
    _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "}");
    _M0FPB7printlnGsE(_M0MPB13StringBuilder10to__string(_string_builder));
    _M0FPB7printlnGsE("----- END MOON TEST RESULT -----");
  };
  const error_to_string = (err) => {
    let e;
    _L: {
      switch (err.$tag) {
        case 0: {
          const _Failure = err;
          const _e = _Failure._0;
          return _e;
        }
        case 10: {
          const _InspectError = err;
          const _e$2 = _InspectError._0;
          return _e$2;
        }
        case 11: {
          const _SnapshotError = err;
          const _e$3 = _SnapshotError._0;
          return _e$3;
        }
        case 9: {
          const _MoonBitTestDriverInternalJsError = err;
          const _e$4 = _MoonBitTestDriverInternalJsError._0;
          return _e$4;
        }
        default: {
          e = err;
          break _L;
        }
      }
    }
    return _M0FP15Error10to__string(e);
  };
  let _try_err;
  _L: {
    let _tmp;
    const _bind$3 = _M0IP411zhanshishan9liwenfuel3src22verify__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__test(async_tests, filename, index, handle_start, handle_result, error_to_string);
    let _tmp$2;
    if (_bind$3.$tag === 1) {
      const _ok = _bind$3;
      _tmp$2 = _ok._0;
    } else {
      const _err = _bind$3;
      _try_err = _err._0;
      break _L;
    }
    if (_tmp$2) {
      _tmp = true;
    } else {
      let _tmp$3;
      const _bind$4 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
      let _tmp$4;
      if (_bind$4.$tag === 1) {
        const _ok = _bind$4;
        _tmp$4 = _ok._0;
      } else {
        const _err = _bind$4;
        _try_err = _err._0;
        break _L;
      }
      if (_tmp$4) {
        _tmp$3 = true;
      } else {
        let _tmp$5;
        const _bind$5 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
        let _tmp$6;
        if (_bind$5.$tag === 1) {
          const _ok = _bind$5;
          _tmp$6 = _ok._0;
        } else {
          const _err = _bind$5;
          _try_err = _err._0;
          break _L;
        }
        if (_tmp$6) {
          _tmp$5 = true;
        } else {
          let _tmp$7;
          const _bind$6 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
          let _tmp$8;
          if (_bind$6.$tag === 1) {
            const _ok = _bind$6;
            _tmp$8 = _ok._0;
          } else {
            const _err = _bind$6;
            _try_err = _err._0;
            break _L;
          }
          if (_tmp$8) {
            _tmp$7 = true;
          } else {
            const _bind$7 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src22verify__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
            let _tmp$9;
            if (_bind$7.$tag === 1) {
              const _ok = _bind$7;
              _tmp$9 = _ok._0;
            } else {
              const _err = _bind$7;
              _try_err = _err._0;
              break _L;
            }
            _tmp$7 = _tmp$9;
          }
          _tmp$5 = _tmp$7;
        }
        _tmp$3 = _tmp$5;
      }
      _tmp = _tmp$3;
    }
    if (!_tmp) {
      _try_err = new _M0DTPC15error5Error126zhanshishan_2fliwenfuel_2fsrc_2fverify__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest("");
      break _L;
    } else {
      return;
    }
  }
  const err = _try_err;
  let name;
  _L$2: {
    const _MoonBitTestDriverInternalSkipTest = err;
    const _name = _MoonBitTestDriverInternalSkipTest._0;
    name = _name;
    break _L$2;
  }
  handle_result(name, "skipped test", true);
}
function _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test40moonbit__test__driver__internal__execute(tests) {
  const async_tests = [];
  const _bind$3 = 0;
  const _bind$4 = tests.length;
  let _tmp = _bind$3;
  while (true) {
    const i = _tmp;
    if (i < _bind$4) {
      const entry = i >>> 0 < tests.length ? tests[i] : $oob();
      _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, _M0MP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBitTestDriverInternalTestEntry8filename(entry), _M0MP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBitTestDriverInternalTestEntry5index(entry));
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0IP016_24default__implP411zhanshishan9liwenfuel3src22verify__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel3src22verify__blackbox__test34MoonBit__Async__Test__Driver__ImplE(async_tests);
}
(() => {
  const test_params = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test38moonbit__test__driver__js__parse__args();
  _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test40moonbit__test__driver__internal__execute(test_params);
  _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test29moonbit__test__driver__finish();
})();
exports.moonbit_test_driver_finish = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test29moonbit__test__driver__finish;
exports.moonbit_test_driver_internal_execute = _M0FP411zhanshishan9liwenfuel3src22verify__blackbox__test40moonbit__test__driver__internal__execute;
//# sourceMappingURL=verify.blackbox_test.js.map
