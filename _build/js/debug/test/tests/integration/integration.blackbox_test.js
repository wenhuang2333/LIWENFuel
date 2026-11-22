function _M0TPC16string10StringView(param0, param1, param2) {
  this.str = param0;
  this.start = param1;
  this.end = param2;
}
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
class $PanicError extends Error {}
function $panic() {
  throw new $PanicError();
}
function $oob() {
  throw new Error("Index out of bounds");
}
function _M0TPB13StringBuilder(param0) {
  this.val = param0;
}
function $bytes_equal(a, b) {
    if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) return false;
  }
  return true;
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
const _M0FPB19int__to__string__js = (x, radix) => {
  return x.toString(radix);
};
const _M0FPB20uint__to__string__js = (x, radix) => {
  return (x >>> 0).toString(radix);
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
function _M0DTPC15error5Error131zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error131zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError.prototype.$tag = 9;
function _M0DTPC15error5Error133zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error133zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest.prototype.$tag = 8;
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
function _M0DTPC16result6ResultGuRPC15error5ErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPC15error5ErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRPC15error5ErrorE2Ok.prototype.$tag = 1;
function _M0TPB4IterGsE(param0, param1) {
  this.f = param0;
  this.size_hint = param1;
}
function $makebytes(a, b) {
  const arr = new Uint8Array(a);
  if (b !== 0) {
    arr.fill(b);
  }
  return arr;
}
const _M0MPB7JSArray4push = (arr, val) => { arr.push(val); };
function _M0TPB8MutLocalGiE(param0) {
  this.val = param0;
}
function _M0TPB9ArrayViewGsE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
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
const _M0MPB7JSArray4copy = (arr) => arr.slice(0);
function _M0TPC15bytes9BytesView(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
const $bytes_literal$0 = new Uint8Array();
function _M0TPB9ArrayViewGRPC15debug4ReprE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
const _M0MPB7JSArray12append__view = (dst, src, src_offset, len) => {
   for (let i = 0; i < len; i++) {
     dst.push(src[src_offset + i]);
   }
 };
function _M0TPB9ArrayViewGRPC16string10StringViewE(param0, param1, param2) {
  this.buf = param0;
  this.start = param1;
  this.end = param2;
}
function _M0TPC15float17FloatingDecimal32(param0, param1) {
  this.mantissa = param0;
  this.exponent = param1;
}
const $reinterpret_view = new DataView(new ArrayBuffer(8));
function $i32_reinterpret_f32(a) {
  $reinterpret_view.setFloat32(0, a, true);
  return $reinterpret_view.getInt32(0, true);
}
function _M0DTPC15debug4Repr7UnitLit() {}
_M0DTPC15debug4Repr7UnitLit.prototype.$tag = 0;
function _M0DTPC15debug4Repr7Integer(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr7Integer.prototype.$tag = 1;
function _M0DTPC15debug4Repr9DoubleLit(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr9DoubleLit.prototype.$tag = 2;
function _M0DTPC15debug4Repr8FloatLit(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr8FloatLit.prototype.$tag = 3;
function _M0DTPC15debug4Repr7BoolLit(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr7BoolLit.prototype.$tag = 4;
function _M0DTPC15debug4Repr7CharLit(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr7CharLit.prototype.$tag = 5;
function _M0DTPC15debug4Repr9StringLit(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr9StringLit.prototype.$tag = 6;
function _M0DTPC15debug4Repr5Tuple(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr5Tuple.prototype.$tag = 7;
function _M0DTPC15debug4Repr5Array(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr5Array.prototype.$tag = 8;
function _M0DTPC15debug4Repr6Record(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr6Record.prototype.$tag = 9;
function _M0DTPC15debug4Repr4Enum(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug4Repr4Enum.prototype.$tag = 10;
function _M0DTPC15debug4Repr3Map(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr3Map.prototype.$tag = 11;
function _M0DTPC15debug4Repr11RecordField(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug4Repr11RecordField.prototype.$tag = 12;
function _M0DTPC15debug4Repr14EnumLabeledArg(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug4Repr14EnumLabeledArg.prototype.$tag = 13;
function _M0DTPC15debug4Repr6Opaque(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug4Repr6Opaque.prototype.$tag = 14;
function _M0DTPC15debug4Repr7Literal(param0) {
  this._0 = param0;
}
_M0DTPC15debug4Repr7Literal.prototype.$tag = 15;
function _M0DTPC15debug4Repr8MapEntry(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug4Repr8MapEntry.prototype.$tag = 16;
function _M0DTPC15debug4Repr7Omitted() {}
_M0DTPC15debug4Repr7Omitted.prototype.$tag = 17;
const _M0DTPC15debug4Repr7Omitted__ = new _M0DTPC15debug4Repr7Omitted();
function _M0TPC15debug13ContentParens(param0, param1) {
  this.size = param0;
  this.lines = param1;
}
function _M0TPC15debug7Content(param0, param1, param2) {
  this.size = param0;
  this.lines = param1;
  this.needs_parens = param2;
}
function _M0DTPC15debug9ReprDelta4Same(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug9ReprDelta4Same.prototype.$tag = 0;
function _M0DTPC15debug9ReprDelta9Different(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15debug9ReprDelta9Different.prototype.$tag = 1;
function _M0DTPC15debug9ReprDelta6Extra1(param0) {
  this._0 = param0;
}
_M0DTPC15debug9ReprDelta6Extra1.prototype.$tag = 2;
function _M0DTPC15debug9ReprDelta6Extra2(param0) {
  this._0 = param0;
}
_M0DTPC15debug9ReprDelta6Extra2.prototype.$tag = 3;
function _M0DTPC16option6OptionGdE4None() {}
_M0DTPC16option6OptionGdE4None.prototype.$tag = 0;
const _M0DTPC16option6OptionGdE4None__ = new _M0DTPC16option6OptionGdE4None();
function _M0DTPC16option6OptionGdE4Some(param0) {
  this._0 = param0;
}
_M0DTPC16option6OptionGdE4Some.prototype.$tag = 1;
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
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Plain(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Plain.prototype.$tag = 0;
function _M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Block(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Block.prototype.$tag = 1;
function _M0DTP411zhanshishan9liwenfuel3src4plan4Tree2If(param0, param1, param2) {
  this._0 = param0;
  this._1 = param1;
  this._2 = param2;
}
_M0DTP411zhanshishan9liwenfuel3src4plan4Tree2If.prototype.$tag = 2;
function _M0DTP411zhanshishan9liwenfuel3src4plan4Tree3End(param0) {
  this._0 = param0;
}
_M0DTP411zhanshishan9liwenfuel3src4plan4Tree3End.prototype.$tag = 3;
function _M0TP411zhanshishan9liwenfuel3src4plan5Built(param0, param1, param2) {
  this.items = param0;
  this.pos = param1;
  this.saw_end = param2;
}
function _M0DTPC16result6ResultGRPB5ArrayGRP411zhanshishan9liwenfuel3src4plan4TreeERP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRPB5ArrayGRP411zhanshishan9liwenfuel3src4plan4TreeERP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRPB5ArrayGRP411zhanshishan9liwenfuel3src4plan4TreeERP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRPB5ArrayGRP411zhanshishan9liwenfuel3src4plan4TreeERP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4plan7Planner(param0, param1) {
  this.cost = param0;
  this.imported_funcs = param1;
}
function _M0TP411zhanshishan9liwenfuel3src4plan7Segment(param0, param1, param2, param3, param4, param5) {
  this.start_index = param0;
  this.length = param1;
  this.cost = param2;
  this.offset = param3;
  this.is_loop_head = param4;
  this.is_entry = param5;
}
function _M0TP411zhanshishan9liwenfuel3src4plan8SegState(param0, param1, param2, param3, param4, param5, param6) {
  this.start_index = param0;
  this.length = param1;
  this.cost = param2;
  this.offset = param3;
  this.is_loop_head = param4;
  this.is_entry = param5;
  this.closed = param6;
}
function _M0TPB8MutLocalGRP411zhanshishan9liwenfuel3src4plan8SegStateE(param0) {
  this.val = param0;
}
function _M0TP411zhanshishan9liwenfuel3src4plan8FuncPlan(param0, param1, param2, param3) {
  this.func_index = param0;
  this.segments = param1;
  this.max_segment_cost = param2;
  this.dynamic_sites = param3;
}
function _M0TP411zhanshishan9liwenfuel3src4plan7PlanCtx(param0, param1, param2, param3, param4) {
  this.cost = param0;
  this.imported_funcs = param1;
  this.segments = param2;
  this.dynamic_sites = param3;
  this.max_segment_cost = param4;
}
function _M0TP411zhanshishan9liwenfuel3src10instrument6Config(param0, param1, param2, param3, param4, param5, param6) {
  this.policy = param0;
  this.emit = param1;
  this.start_fuel = param2;
  this.prefix = param3;
  this.dynamic = param4;
  this.keep_debug = param5;
  this.cert = param6;
}
const $bytes_literal$1 = new Uint8Array([96,0,0]);
const $bytes_literal$2 = new Uint8Array([96,0,1,126]);
const $bytes_literal$3 = new Uint8Array([96,1,126,0]);
const $bytes_literal$4 = new Uint8Array([96,0,1,127]);
const $bytes_literal$5 = new Uint8Array([96,1,127,1,127]);
const $bytes_literal$6 = new Uint8Array([96,3,127,127,127,3,127,127,127]);
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src10instrument7Indices(param0, param1, param2, param3, param4, param5, param6, param7, param8) {
  this.fuel_global = param0;
  this.status_global = param1;
  this.exhaust_func = param2;
  this.dyn_grow = param3;
  this.dyn_bulk8 = param4;
  this.dyn_bulk1 = param5;
  this.fuel_get = param6;
  this.fuel_set = param7;
  this.status_fget = param8;
}
function _M0TP411zhanshishan9liwenfuel3src10instrument16InstrumentResult(param0, param1, param2, param3, param4, param5, param6, param7, param8, param9) {
  this.bytes = param0;
  this.charge_points = param1;
  this.max_segment_cost = param2;
  this.dyn_grow = param3;
  this.dyn_bulk8 = param4;
  this.dyn_bulk1 = param5;
  this.flat_table_ops = param6;
  this.warnings = param7;
  this.input_functions = param8;
  this.output_bytes = param9;
}
function _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(param0, param1, param2, param3) {
  this.exact = param0;
  this.cost = param1;
  this.prefix = param2;
  this.check_lazy = param3;
}
function _M0TP411zhanshishan9liwenfuel3src6verify9Violation(param0, param1, param2, param3) {
  this.code = param0;
  this.func = param1;
  this.offset = param2;
  this.message = param3;
}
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
const $bytes_literal$7 = new Uint8Array([0,97,115,109,1,0,0,0]);
const $bytes_literal$8 = new Uint8Array([1,4,1,96,0,0]);
const $bytes_literal$9 = new Uint8Array([3,2,1,0]);
const $bytes_literal$10 = new Uint8Array([5,3,1,0,1]);
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src6verify12VerifyReportRPC15error5ErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src6verify12VerifyReportRPC15error5ErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src6verify12VerifyReportRPC15error5ErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src6verify12VerifyReportRPC15error5ErrorE2Ok.prototype.$tag = 1;
const $bytes_literal$11 = new Uint8Array([65,1,65,2,106,11]);
const $bytes_literal$12 = new Uint8Array([3,64,65,1,12,0,11,11]);
const $bytes_literal$13 = new Uint8Array([65,1,4,64,65,2,5,65,3,11,11]);
const $bytes_literal$14 = new Uint8Array([16,0,11]);
const $bytes_literal$15 = new Uint8Array([65,1,64,0,26,11]);
const $bytes_literal$16 = new Uint8Array([2,64,65,1,13,0,65,2,11,11]);
const $bytes_literal$17 = new Uint8Array([65,1,11]);
const $bytes_literal$18 = new Uint8Array([2,64,3,64,32,0,65,1,106,33,0,32,0,65,5,72,13,1,11,11,32,0,26,11]);
function _M0DTPC16result6ResultGzRPC15error5ErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGzRPC15error5ErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGzRPC15error5ErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGzRPC15error5ErrorE2Ok.prototype.$tag = 1;
const $bytes_literal$19 = new Uint8Array([65,1,13,0,65,2,11]);
const $bytes_literal$20 = new Uint8Array([65,1,12,0,65,2,11]);
const $bytes_literal$21 = new Uint8Array([2,64,3,64,65,1,65,2,106,26,12,0,11,11,65,7,11]);
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok.prototype.$tag = 1;
const _M0MP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBitTestDriverInternalTestEntry8filename = (entry) => entry[0];
const _M0MP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBitTestDriverInternalTestEntry5index = (entry) => entry[1];
const _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test42moonbit__test__driver__internal__js__catch = (f, on_err) => {
   try {
     f()
   } catch (err) {
     const msg = err.stack.toString()
     on_err(msg)
   }
 };
const _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test38moonbit__test__driver__js__parse__args = () => {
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
    case 8: {
      return "zhanshishan/liwenfuel/tests/integration_blackbox_test.MoonBitTestDriverInternalSkipTest.MoonBitTestDriverInternalSkipTest";
    }
    case 10: {
      return "moonbitlang/core/builtin.InspectError.InspectError";
    }
    case 3: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.LimitExceeded";
    }
    case 9: {
      return "zhanshishan/liwenfuel/tests/integration_blackbox_test.MoonBitTestDriverInternalJsError.MoonBitTestDriverInternalJsError";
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
    default: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.CostModel";
    }
  }
}
const _M0MPB4Iter4nextN6constrS181GsE = 0;
const _M0MPB4Iter4nextN6constrS182GsE = 0;
const _M0MPB4Iter3newN6constrS209GsE = 0;
const _M0FPC15float25f2s__pow5__inv__split__hi = [2305843009213693952n, 1844674407370955161n, 1475739525896764129n, 1180591620717411303n, 1888946593147858085n, 1511157274518286468n, 1208925819614629174n, 1934281311383406679n, 1547425049106725343n, 1237940039285380274n, 1980704062856608439n, 1584563250285286751n, 1267650600228229401n, 2028240960365167042n, 1622592768292133633n, 1298074214633706907n, 2076918743413931051n, 1661534994731144841n, 1329227995784915872n, 2126764793255865396n, 1701411834604692317n, 1361129467683753853n, 2177807148294006166n, 1742245718635204932n, 1393796574908163946n, 2230074519853062314n, 1784059615882449851n, 1427247692705959881n, 2283596308329535809n, 1826877046663628647n, 1461501637330902918n];
const _M0FPC15float20f2s__pow5__split__hi = [1152921504606846976n, 1441151880758558720n, 1801439850948198400n, 2251799813685248000n, 1407374883553280000n, 1759218604441600000n, 2199023255552000000n, 1374389534720000000n, 1717986918400000000n, 2147483648000000000n, 1342177280000000000n, 1677721600000000000n, 2097152000000000000n, 1310720000000000000n, 1638400000000000000n, 2048000000000000000n, 1280000000000000000n, 1600000000000000000n, 2000000000000000000n, 1250000000000000000n, 1562500000000000000n, 1953125000000000000n, 1220703125000000000n, 1525878906250000000n, 1907348632812500000n, 1192092895507812500n, 1490116119384765625n, 1862645149230957031n, 1164153218269348144n, 1455191522836685180n, 1818989403545856475n, 2273736754432320594n, 1421085471520200371n, 1776356839400250464n, 2220446049250313080n, 1387778780781445675n, 1734723475976807094n, 2168404344971008868n, 1355252715606880542n, 1694065894508600678n, 2117582368135750847n, 1323488980084844279n, 1654361225106055349n, 2067951531382569187n, 1292469707114105741n, 1615587133892632177n, 2019483917365790221n, 1262177448353618888n];
(() => {
})();
const _M0FPB4seed = _M0FPB12random__seed();
const _M0FPC15debug14print__contentN6recordS1384 = new _M0TPC16string10StringView("\n", 0, 1);
const _M0MPC16string6String4trimN6recordS487 = new _M0TPC16string10StringView("\t\n\r ", 0, 4);
const _M0FPC15debug15compact__middleN6recordS1263 = new _M0TPC16string10StringView("", 0, 0);
const _M0FPC15debug15compact__middleN6recordS1264 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug15compact__middleN6recordS1265 = new _M0TPC16string10StringView(",", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1276 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1277 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1278 = new _M0TPC16string10StringView("", 0, 0);
const _M0FPC15debug14compact__linesN6recordS1279 = new _M0TPC16string10StringView("(", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1280 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug19bracket__seq__linesN6recordS1306 = new _M0TPC16string10StringView("", 0, 0);
const _M0IPC15float5FloatPB4Show10to__stringN6constrS1165 = 1;
const _M0FPC15debug28pretty__print__delta_2einnerN6constrS1641 = 16;
const _M0FPC15debug6renderN6constrS1495 = 16;
const _M0FPC15debug10assert__eqN6constrS1695GlE = false;
const _M0FPC15debug10assert__eqN6constrS1684GsE = false;
const _M0FPC15debug10assert__eqN6constrS1662GiE = false;
const _M0FPC15debug10assert__eqN6constrS1673GzE = false;
const _bind = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__0, _1: ["T4 zero false positive: straight-line module"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__1, _1: ["T4 zero false positive: loop module"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__2, _1: ["T4 zero false positive: if/else module"] } }, { _0: 3, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__3, _1: ["T4 zero false positive: call module"] } }, { _0: 4, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__4, _1: ["T4 zero false positive: memory.grow module"] } }, { _0: 5, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__5, _1: ["T4 zero false positive: block and br_if"] } }, { _0: 6, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__6, _1: ["T4 mutant M01: delete entry charge point → VF-201"] } }, { _0: 7, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__7, _1: ["T4 mutant M03: reduce charge by 1 → VF-202"] } }, { _0: 8, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__8, _1: ["T4 mutant M09: F_EXHAUST loses unreachable → VF-102"] } }, { _0: 9, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__9, _1: ["T4 mutant M12: modify original instruction → VF-301"] } }, { _0: 10, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44____test__7665726966795f746573742e6d6274__10, _1: ["T4 mutant M14: remove ABI export → VF-101"] } }, { _0: 11, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44____test__7665726966795f746573742e6d6274__11, _1: ["T4 regression: br_if inside block/loop aligns plan and verify"] } }];
const _tmp = { _0: "verify_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind, 0, 12), undefined) };
const _bind$2 = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__0, _1: ["NFR-07 truncated inputs never panic"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__1, _1: ["NFR-07 single-byte mutations never panic"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__2, _1: ["NFR-07 deep control nesting returns LF-E005"] } }, { _0: 3, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__3, _1: ["NFR-02 determinism: same input twice gives identical bytes"] } }];
const _tmp$2 = { _0: "robustness_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind$2, 0, 4), undefined) };
const _bind$3 = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__0, _1: ["T4 M01/M02: deleting any charge point is rejected (VF-201 or VF-203)"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__1, _1: ["T4 M03: reducing a charge by 1 is rejected (VF-202)"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__2, _1: ["T4 M04: in default mode, +1 charge is accepted (equivalent mutant)"] } }, { _0: 3, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__3, _1: ["T4 M09: F_EXHAUST without unreachable is rejected (VF-102)"] } }, { _0: 4, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__4, _1: ["T4 M12: modifying an original instruction is rejected (VF-301)"] } }, { _0: 5, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__5, _1: ["T4 M13: original code reading G_FUEL is rejected (VF-302)"] } }, { _0: 6, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__6, _1: ["T4 M14: removing an ABI export is rejected (VF-101)"] } }, { _0: 7, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__7, _1: ["T4 M16: stray fragment in a dead zone is rejected (VF-203)"] } }];
const _tmp$3 = { _0: "mutation_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind$3, 0, 8), undefined) };
const _bind$4 = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__0, _1: ["FR-16 lazy: loop module verifies"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__1, _1: ["FR-16 lazy: straight-line module verifies"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__2, _1: ["FR-16 VF-204: lazy loop with head checks verifies in strict mode"] } }, { _0: 3, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__3, _1: ["FR-16 VF-204: deleting the loop-head check is caught"] } }];
const _tmp$4 = { _0: "lazy_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind$4, 0, 4), undefined) };
const _bind$5 = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test53____test__64657465726d696e69736d5f746573742e6d6274__0, _1: ["NFR-02 golden digest is stable across backends"] } }];
const _tmp$5 = { _0: "determinism_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind$5, 0, 1), undefined) };
const _bind$6 = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__0, _1: ["FR-14 certificate is emitted and self-consistent"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__1, _1: ["FR-14 tampered certificate is rejected (VF-401)"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__2, _1: ["FR-14 cert off means no certificate section"] } }];
const _bind$7 = [_tmp, _tmp$2, _tmp$3, _tmp$4, _tmp$5, { _0: "cert_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind$6, 0, 3), undefined) }];
const _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test48moonbit__test__driver__internal__no__args__tests = _M0MPB3Map3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(new _M0TPB9ArrayViewGUsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$7, 0, 6), undefined);
function _M0FPC15abort5abortGuE(msg) {
  $panic();
}
function _M0FPC15abort5abortGsE(msg) {
  return $panic();
}
function _M0FPC15abort5abortGOiE(msg) {
  return $panic();
}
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
function _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGyEE(dst, dst_offset, src, src_offset, len) {
  if (dst === src && dst_offset < src_offset) {
    let _tmp$6 = 0;
    while (true) {
      const i = _tmp$6;
      if (i < len) {
        const _tmp$7 = dst_offset + i | 0;
        const _tmp$8 = src_offset + i | 0;
        if (_tmp$7 >>> 0 < dst.length) {
          dst[_tmp$7] = _tmp$8 >>> 0 < src.length ? src[_tmp$8] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i + 1 | 0;
        continue;
      } else {
        return;
      }
    }
  } else {
    let _tmp$6 = len - 1 | 0;
    let _tmp$7 = len > 0;
    while (true) {
      const i = _tmp$6;
      const _more = _tmp$7;
      if (_more) {
        const _tmp$8 = dst_offset + i | 0;
        const _tmp$9 = src_offset + i | 0;
        if (_tmp$8 >>> 0 < dst.length) {
          dst[_tmp$8] = _tmp$9 >>> 0 < src.length ? src[_tmp$9] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i - 1 | 0;
        _tmp$7 = i > 0;
        continue;
      } else {
        return;
      }
    }
  }
}
function _M0MPC15array10FixedArray12unsafe__blitGyE(dst, dst_offset, src, src_offset, len) {
  if (dst === src && dst_offset < src_offset) {
    let _tmp$6 = 0;
    while (true) {
      const i = _tmp$6;
      if (i < len) {
        const _tmp$7 = dst_offset + i | 0;
        const _tmp$8 = src_offset + i | 0;
        if (_tmp$7 >>> 0 < dst.length) {
          dst[_tmp$7] = _tmp$8 >>> 0 < src.length ? src[_tmp$8] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i + 1 | 0;
        continue;
      } else {
        return;
      }
    }
  } else {
    let _tmp$6 = len - 1 | 0;
    let _tmp$7 = len > 0;
    while (true) {
      const i = _tmp$6;
      const _more = _tmp$7;
      if (_more) {
        const _tmp$8 = dst_offset + i | 0;
        const _tmp$9 = src_offset + i | 0;
        if (_tmp$8 >>> 0 < dst.length) {
          dst[_tmp$8] = _tmp$9 >>> 0 < src.length ? src[_tmp$9] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i - 1 | 0;
        _tmp$7 = i > 0;
        continue;
      } else {
        return;
      }
    }
  }
}
function _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGsEE(dst, dst_offset, src, src_offset, len) {
  if (dst === src && dst_offset < src_offset) {
    let _tmp$6 = 0;
    while (true) {
      const i = _tmp$6;
      if (i < len) {
        const _tmp$7 = dst_offset + i | 0;
        const _tmp$8 = src_offset + i | 0;
        if (_tmp$7 >>> 0 < dst.length) {
          dst[_tmp$7] = _tmp$8 >>> 0 < src.length ? src[_tmp$8] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i + 1 | 0;
        continue;
      } else {
        return;
      }
    }
  } else {
    let _tmp$6 = len - 1 | 0;
    let _tmp$7 = len > 0;
    while (true) {
      const i = _tmp$6;
      const _more = _tmp$7;
      if (_more) {
        const _tmp$8 = dst_offset + i | 0;
        const _tmp$9 = src_offset + i | 0;
        if (_tmp$8 >>> 0 < dst.length) {
          dst[_tmp$8] = _tmp$9 >>> 0 < src.length ? src[_tmp$9] : $oob();
        } else {
          $oob();
        }
        _tmp$6 = i - 1 | 0;
        _tmp$7 = i > 0;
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
function _M0MPB18UninitializedArray12unsafe__blitGsE(dst, dst_offset, src, src_offset, len) {
  _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGsEE(dst, dst_offset, src, src_offset, len);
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
function _M0MPC13int3Int16unsafe__to__char(self) {
  return self;
}
function _M0MPC14byte4Byte8to__char(self) {
  return self;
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
function _M0FPB32code__point__of__surrogate__pair(leading, trailing) {
  return (((Math.imul(leading - 55296 | 0, 1024) | 0) + trailing | 0) - 56320 | 0) + 65536 | 0;
}
function _M0MPC16uint166UInt1616unsafe__to__char(self) {
  return self;
}
function _M0MPC16string6String16unsafe__char__at(self, index) {
  const c1 = self.charCodeAt(index);
  if (_M0MPC16uint166UInt1622is__leading__surrogate(c1)) {
    const c2 = self.charCodeAt(index + 1 | 0);
    return _M0FPB32code__point__of__surrogate__pair(c1, c2);
  } else {
    return _M0MPC16uint166UInt1616unsafe__to__char(c1);
  }
}
function _M0IPC14byte4BytePB3Add3add(self, that) {
  return (self + that | 0) & 255;
}
function _M0IPC14byte4BytePB3Div3div(self, that) {
  if (that === 0) {
    $panic();
  }
  return (self / that | 0) & 255;
}
function _M0IPC14byte4BytePB3Mod3mod(self, that) {
  if (that === 0) {
    $panic();
  }
  return (self % that | 0) & 255;
}
function _M0IPC14byte4BytePB3Sub3sub(self, that) {
  return (self - that | 0) & 255;
}
function _M0MPC14byte4Byte7to__hexN14to__hex__digitS100(i) {
  return i < 10 ? _M0MPC14byte4Byte8to__char(_M0IPC14byte4BytePB3Add3add(i, 48)) : _M0MPC14byte4Byte8to__char(_M0IPC14byte4BytePB3Sub3sub(_M0IPC14byte4BytePB3Add3add(i, 97), 10));
}
function _M0MPC14byte4Byte7to__hex(b) {
  const _self = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0IPB13StringBuilderPB6Logger11write__char(_self, _M0MPC14byte4Byte7to__hexN14to__hex__digitS100(_M0IPC14byte4BytePB3Div3div(b, 16)));
  _M0IPB13StringBuilderPB6Logger11write__char(_self, _M0MPC14byte4Byte7to__hexN14to__hex__digitS100(_M0IPC14byte4BytePB3Mod3mod(b, 16)));
  return _M0MPB13StringBuilder10to__string(_self);
}
function _M0MPC16string10StringView21clamped__view_2einner(self, start, end) {
  const len = self.end - self.start | 0;
  let lo = start < 0 ? 0 : start > len ? len : start;
  let hi;
  if (end === undefined) {
    hi = len;
  } else {
    const _Some = end;
    const _e = _Some;
    hi = _e < 0 ? 0 : _e > len ? len : _e;
  }
  const str = self.str;
  const base = self.start;
  if (lo > 0 && (lo < len && (_M0MPC16uint166UInt1623is__trailing__surrogate(str.charCodeAt(base + lo | 0)) && _M0MPC16uint166UInt1622is__leading__surrogate(str.charCodeAt((base + lo | 0) - 1 | 0))))) {
    lo = lo + 1 | 0;
  }
  if (hi > 0 && (hi < len && (_M0MPC16uint166UInt1623is__trailing__surrogate(str.charCodeAt(base + hi | 0)) && _M0MPC16uint166UInt1622is__leading__surrogate(str.charCodeAt((base + hi | 0) - 1 | 0))))) {
    hi = hi - 1 | 0;
  }
  return lo >= hi ? new _M0TPC16string10StringView(str, base + lo | 0, base + lo | 0) : new _M0TPC16string10StringView(str, base + lo | 0, base + hi | 0);
}
function _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i) {
  const logger = _env._1;
  const self = _env._0;
  if (i > seg) {
    logger.method_table.method_2(logger.self, _M0MPC16string10StringView21clamped__view_2einner(self, seg, i));
    return;
  } else {
    return;
  }
}
function _M0MPC16string10StringView18escape__to_2einner(self, logger, quote) {
  if (quote) {
    logger.method_table.method_3(logger.self, 34);
  }
  const len = self.end - self.start | 0;
  const _env = { _0: self, _1: logger };
  let _tmp$6 = 0;
  let _tmp$7 = 0;
  _L: while (true) {
    const i = _tmp$6;
    const seg = _tmp$7;
    if (i >= len) {
      _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
      break;
    }
    const code = self.str.charCodeAt(self.start + i | 0);
    let c;
    _L$2: {
      switch (code) {
        case 34: {
          c = code;
          break _L$2;
        }
        case 92: {
          c = code;
          break _L$2;
        }
        case 10: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\n");
          _tmp$6 = i + 1 | 0;
          _tmp$7 = i + 1 | 0;
          continue _L;
        }
        case 13: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\r");
          _tmp$6 = i + 1 | 0;
          _tmp$7 = i + 1 | 0;
          continue _L;
        }
        case 8: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\b");
          _tmp$6 = i + 1 | 0;
          _tmp$7 = i + 1 | 0;
          continue _L;
        }
        case 9: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\t");
          _tmp$6 = i + 1 | 0;
          _tmp$7 = i + 1 | 0;
          continue _L;
        }
        default: {
          if (code < 32) {
            _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
            logger.method_table.method_0(logger.self, "\\u{");
            logger.method_table.method_0(logger.self, _M0MPC14byte4Byte7to__hex(code & 255));
            logger.method_table.method_0(logger.self, "}");
            _tmp$6 = i + 1 | 0;
            _tmp$7 = i + 1 | 0;
            continue _L;
          } else {
            _tmp$6 = i + 1 | 0;
            continue _L;
          }
        }
      }
    }
    _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS114(_env, seg, i);
    logger.method_table.method_3(logger.self, 92);
    logger.method_table.method_3(logger.self, _M0MPC16uint166UInt1616unsafe__to__char(c));
    _tmp$6 = i + 1 | 0;
    _tmp$7 = i + 1 | 0;
    continue;
  }
  if (quote) {
    logger.method_table.method_3(logger.self, 34);
    return;
  } else {
    return;
  }
}
function _M0MPC16string6String14escape_2einner(self, quote) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0MPC16string10StringView18escape__to_2einner(new _M0TPC16string10StringView(self, 0, self.length), { self: buf, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger }, quote);
  return _M0MPB13StringBuilder10to__string(buf);
}
function _M0MPC16string10StringView12view_2einner(self, start_offset, end_offset) {
  let end_offset$2;
  if (end_offset === undefined) {
    end_offset$2 = self.end - self.start | 0;
  } else {
    const _Some = end_offset;
    end_offset$2 = _Some;
  }
  return start_offset >= 0 && (start_offset <= end_offset$2 && end_offset$2 <= (self.end - self.start | 0)) ? new _M0TPC16string10StringView(self.str, self.start + start_offset | 0, self.start + end_offset$2 | 0) : _M0FPC15abort5abortGsE("Invalid index for View");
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
function _M0MPC16uint166UInt168to__uint(self) {
  return self;
}
function _M0MPC14uint4UInt10to__uint64(self) {
  return BigInt.asUintN(64, BigInt(self >>> 0));
}
function _M0IP016_24default__implPB2Eq10not__equalGsE(x, y) {
  return !(x === y);
}
function _M0IP016_24default__implPB2Eq10not__equalGzE(x, y) {
  return !$bytes_equal(x, y);
}
function _M0IP016_24default__implPB2Eq10not__equalGRPC16string10StringViewE(x, y) {
  return !_M0IPC16string10StringViewPB2Eq5equal(x, y);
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
function _M0MPB4Iter4nextGsE(self) {
  const _func = self.f;
  const result = _func();
  const _bind$8 = self.size_hint;
  if (result === undefined) {
    self.size_hint = _M0MPB4Iter4nextN6constrS182GsE;
  } else {
    if (_bind$8 === undefined) {
    } else {
      const _Some = _bind$8;
      const _n = _Some;
      self.size_hint = _n > 0 ? _n - 1 | 0 : _M0MPB4Iter4nextN6constrS181GsE;
    }
  }
  return result;
}
function _M0MPC13int3Int18to__string_2einner(self, radix) {
  return _M0FPB19int__to__string__js(self, radix);
}
function _M0MPC14uint4UInt18to__string_2einner(self, radix) {
  return _M0FPB20uint__to__string__js(self, radix);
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
function _M0FPB12assert__true(x, msg, loc) {
  if (!x) {
    let fail_msg;
    if (msg === undefined) {
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(14);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGbE(_string_builder, x);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "` is not true");
      const _bind$8 = _M0MPB13StringBuilder10to__string(_string_builder);
      const msg$2 = new _M0TPC16string10StringView(_bind$8, 0, _bind$8.length);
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
function _M0MPB4Iter3newGsE(f, size_hint) {
  let size_hint$2;
  if (size_hint === undefined) {
    size_hint$2 = undefined;
  } else {
    const _Some = size_hint;
    const _n = _Some;
    size_hint$2 = _n > 0 ? _n : _M0MPB4Iter3newN6constrS209GsE;
  }
  return new _M0TPB4IterGsE(f, size_hint$2);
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
function _M0MPC16string10StringView3all(self, f) {
  const _bind$8 = self.str;
  const _bind$9 = self.start;
  const _bind$10 = self.end;
  let _tmp$6 = _bind$9;
  while (true) {
    const _string_index = _tmp$6;
    if (_string_index < _bind$10) {
      let _decoded_next_string_index;
      let _decoded_char;
      _L: {
        const _bind$11 = _bind$8.charCodeAt(_string_index);
        if (_bind$11 >= 55296 && _bind$11 <= 56319 && (_string_index + 1 | 0) < _bind$10) {
          const _bind$12 = _bind$8.charCodeAt(_string_index + 1 | 0);
          if (_bind$12 >= 56320 && _bind$12 <= 57343) {
            _decoded_next_string_index = _string_index + 2 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char((((Math.imul(_bind$11 - 55296 | 0, 1024) | 0) + _bind$12 | 0) - 56320 | 0) + 65536 | 0);
            break _L;
          } else {
            _decoded_next_string_index = _string_index + 1 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$11);
            break _L;
          }
        } else {
          _decoded_next_string_index = _string_index + 1 | 0;
          _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$11);
          break _L;
        }
      }
      if (!f(_decoded_char)) {
        return false;
      }
      _tmp$6 = _decoded_next_string_index;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC16string6String20unsafe__range__equal(self, self_off, other, other_off, len) {
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      if (_M0IPC16uint166UInt16PB2Eq5equal(self.charCodeAt(self_off + i | 0), other.charCodeAt(other_off + i | 0))) {
      } else {
        return false;
      }
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0IPC16string10StringViewPB2Eq5equal(self, other) {
  const len = self.end - self.start | 0;
  if (len === (other.end - other.start | 0)) {
    if (self.str === other.str && self.start === other.start) {
      return true;
    }
    return _M0MPC16string6String20unsafe__range__equal(self.str, self.start, other.str, other.start, len);
  } else {
    return false;
  }
}
function _M0MPC16string6String11from__array(chars) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner(Math.imul(chars.end - chars.start | 0, 4) | 0);
  const _bind$8 = chars.end - chars.start | 0;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const c = chars.buf[chars.start + _ | 0];
      _M0IPB13StringBuilderPB6Logger11write__char(buf, c);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPB13StringBuilder10to__string(buf);
}
function _M0MPC16string6String31offset__of__nth__char__backward(self, n, start_offset, end_offset) {
  let _tmp$6 = end_offset;
  let _tmp$7 = 0;
  while (true) {
    const utf16_offset = _tmp$6;
    const char_count = _tmp$7;
    if ((utf16_offset - 1 | 0) >= start_offset && char_count < n) {
      const c = self.charCodeAt(utf16_offset - 1 | 0);
      if (_M0MPC16uint166UInt1623is__trailing__surrogate(c)) {
        _tmp$6 = utf16_offset - 2 | 0;
        _tmp$7 = char_count + 1 | 0;
        continue;
      } else {
        _tmp$6 = utf16_offset - 1 | 0;
        _tmp$7 = char_count + 1 | 0;
        continue;
      }
    } else {
      return char_count < n || utf16_offset < start_offset ? undefined : utf16_offset;
    }
  }
}
function _M0MPC16string6String30offset__of__nth__char__forward(self, n, start_offset, end_offset) {
  if (start_offset >= 0 && start_offset <= end_offset) {
    let _tmp$6 = start_offset;
    let _tmp$7 = 0;
    while (true) {
      const utf16_offset = _tmp$6;
      const char_count = _tmp$7;
      if (utf16_offset < end_offset && char_count < n) {
        const c = self.charCodeAt(utf16_offset);
        if (_M0MPC16uint166UInt1622is__leading__surrogate(c)) {
          _tmp$6 = utf16_offset + 2 | 0;
          _tmp$7 = char_count + 1 | 0;
          continue;
        } else {
          _tmp$6 = utf16_offset + 1 | 0;
          _tmp$7 = char_count + 1 | 0;
          continue;
        }
      } else {
        return char_count < n || utf16_offset >= end_offset ? undefined : utf16_offset;
      }
    }
  } else {
    return _M0FPC15abort5abortGOiE("Invalid start index");
  }
}
function _M0MPC16string6String29offset__of__nth__char_2einner(self, i, start_offset, end_offset) {
  let end_offset$2;
  if (end_offset === undefined) {
    end_offset$2 = self.length;
  } else {
    const _Some = end_offset;
    end_offset$2 = _Some;
  }
  return i >= 0 ? _M0MPC16string6String30offset__of__nth__char__forward(self, i, start_offset, end_offset$2) : _M0MPC16string6String31offset__of__nth__char__backward(self, -i | 0, start_offset, end_offset$2);
}
function _M0IPB13StringBuilderPB6Logger11write__view(self, str) {
  self.val = `${self.val}${_M0MPC16string10StringView9to__owned(str)}`;
}
function _M0IPC16string6StringPB4Show10to__string(self) {
  return self;
}
function _M0MPC16string6String6repeat(self, n) {
  if (n < 0) {
    return _M0FPC15abort5abortGsE("negative repeat count");
  } else {
    if (n === 0) {
      return "";
    } else {
      if (n === 1) {
        return self;
      } else {
        const len = self.length;
        const total = Math.imul(len, n) | 0;
        let _tmp$6;
        if (len === 0) {
          _tmp$6 = true;
        } else {
          if (n === 0) {
            $panic();
          }
          _tmp$6 = (total / n | 0) === len;
        }
        if (_tmp$6) {
          const buf = _M0MPB13StringBuilder21StringBuilder_2einner(total);
          const str = _M0IPC16string6StringPB4Show10to__string(self);
          let _tmp$7 = 0;
          while (true) {
            const _ = _tmp$7;
            if (_ < n) {
              _M0IPB13StringBuilderPB6Logger13write__string(buf, str);
              _tmp$7 = _ + 1 | 0;
              continue;
            } else {
              break;
            }
          }
          return _M0MPB13StringBuilder10to__string(buf);
        } else {
          return _M0FPC15abort5abortGsE("repeat result too large");
        }
      }
    }
  }
}
function _M0MPC16string10StringView11has__suffix(self, str) {
  const self_len = self.end - self.start | 0;
  const str_len = str.end - str.start | 0;
  if (str_len <= self_len) {
    const start = self_len - str_len | 0;
    return str_len === 0 || _M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start + start | 0), str.str.charCodeAt(str.start)) ? _M0MPC16string6String20unsafe__range__equal(self.str, self.start + start | 0, str.str, str.start, str_len) : false;
  } else {
    return false;
  }
}
function _M0MPC16string6String11has__suffix(self, str) {
  return _M0MPC16string10StringView11has__suffix(new _M0TPC16string10StringView(self, 0, self.length), str);
}
function _M0MPC16string10StringView11has__prefix(self, str) {
  const str_len = str.end - str.start | 0;
  return str_len <= (self.end - self.start | 0) ? (str_len === 0 || _M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start), str.str.charCodeAt(str.start)) ? _M0MPC16string6String20unsafe__range__equal(self.str, self.start, str.str, str.start, str_len) : false) : false;
}
function _M0MPC16string6String11has__prefix(self, str) {
  return _M0MPC16string10StringView11has__prefix(new _M0TPC16string10StringView(self, 0, self.length), str);
}
function _M0FPB13assert__false(x, msg, loc) {
  if (x) {
    let fail_msg;
    if (msg === undefined) {
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(15);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGbE(_string_builder, x);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "` is not false");
      const _bind$8 = _M0MPB13StringBuilder10to__string(_string_builder);
      const msg$2 = new _M0TPC16string10StringView(_bind$8, 0, _bind$8.length);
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
function _M0MPC16string10StringView13strip__suffix(self, suffix) {
  const self_len = self.end - self.start | 0;
  const suffix_len = suffix.end - suffix.start | 0;
  return self_len >= suffix_len && _M0IPC16string10StringViewPB2Eq5equal(_M0MPC16string10StringView12view_2einner(self, self_len - suffix_len | 0, undefined), suffix) ? _M0MPC16string10StringView12view_2einner(self, 0, self_len - suffix_len | 0) : undefined;
}
function _M0MPC16string6String13strip__suffix(self, suffix) {
  return _M0MPC16string10StringView13strip__suffix(new _M0TPC16string10StringView(self, 0, self.length), suffix);
}
function _M0MPC16string10StringView13strip__prefix(self, prefix) {
  const prefix_len = prefix.end - prefix.start | 0;
  return (self.end - self.start | 0) >= prefix_len && _M0IPC16string10StringViewPB2Eq5equal(_M0MPC16string10StringView12view_2einner(self, 0, prefix_len), prefix) ? _M0MPC16string10StringView12view_2einner(self, prefix_len, undefined) : undefined;
}
function _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGyE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGiE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGcE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0FPB36string__contains__code__unit__scalar(str, start, end, code) {
  let _tmp$6 = start;
  while (true) {
    const i = _tmp$6;
    if (i < end) {
      if (_M0IPC16uint166UInt16PB2Eq5equal(str.charCodeAt(i), code)) {
        return true;
      }
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return false;
}
function _M0FPB28string__contains__code__unit(str, start, end, code) {
  return _M0FPB36string__contains__code__unit__scalar(str, start, end, code);
}
function _M0MPC16string10StringView20contains__code__unit(self, code) {
  return _M0FPB28string__contains__code__unit(self.str, self.start, self.end, code);
}
function _M0MPC14char4Char8to__uint(self) {
  return self;
}
function _M0FPB23build__ascii__char__set(chars) {
  let bits0 = 0;
  let bits1 = 0;
  let bits2 = 0;
  let bits3 = 0;
  const _bind$8 = chars.str;
  const _bind$9 = chars.start;
  const _bind$10 = chars.end;
  let _tmp$6 = _bind$9;
  while (true) {
    const _string_index = _tmp$6;
    if (_string_index < _bind$10) {
      let _decoded_next_string_index;
      let _decoded_char;
      _L: {
        const _bind$11 = _bind$8.charCodeAt(_string_index);
        if (_bind$11 >= 55296 && _bind$11 <= 56319 && (_string_index + 1 | 0) < _bind$10) {
          const _bind$12 = _bind$8.charCodeAt(_string_index + 1 | 0);
          if (_bind$12 >= 56320 && _bind$12 <= 57343) {
            _decoded_next_string_index = _string_index + 2 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char((((Math.imul(_bind$11 - 55296 | 0, 1024) | 0) + _bind$12 | 0) - 56320 | 0) + 65536 | 0);
            break _L;
          } else {
            _decoded_next_string_index = _string_index + 1 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$11);
            break _L;
          }
        } else {
          _decoded_next_string_index = _string_index + 1 | 0;
          _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$11);
          break _L;
        }
      }
      const code = _M0MPC14char4Char8to__uint(_decoded_char);
      if (code >>> 0 < 128 >>> 0) {
        const bit = 1 << (code & 31);
        const _bind$11 = code >>> 5 | 0;
        switch (_bind$11) {
          case 0: {
            bits0 = bits0 | bit;
            break;
          }
          case 1: {
            bits1 = bits1 | bit;
            break;
          }
          case 2: {
            bits2 = bits2 | bit;
            break;
          }
          default: {
            bits3 = bits3 | bit;
          }
        }
      } else {
        return undefined;
      }
      _tmp$6 = _decoded_next_string_index;
      continue;
    } else {
      break;
    }
  }
  return { _0: bits0, _1: bits1, _2: bits2, _3: bits3 };
}
function _M0FPB26ascii__char__set__contains(bits0, bits1, bits2, bits3, code) {
  if (code >>> 0 < 128 >>> 0) {
    const bit = 1 << (code & 31);
    const _bind$8 = code >>> 5 | 0;
    switch (_bind$8) {
      case 0: {
        return (bits0 & bit) !== 0;
      }
      case 1: {
        return (bits1 & bit) !== 0;
      }
      case 2: {
        return (bits2 & bit) !== 0;
      }
      default: {
        return (bits3 & bit) !== 0;
      }
    }
  } else {
    return false;
  }
}
function _M0FPB34string__trim__start__ascii__scalar(str, start, end, bits0, bits1, bits2, bits3) {
  let _tmp$6 = start;
  while (true) {
    const pos = _tmp$6;
    if (pos < end && _M0FPB26ascii__char__set__contains(bits0, bits1, bits2, bits3, _M0MPC16uint166UInt168to__uint(str.charCodeAt(pos)))) {
      _tmp$6 = pos + 1 | 0;
      continue;
    } else {
      return pos;
    }
  }
}
function _M0FPB32string__trim__end__ascii__scalar(str, start, end, bits0, bits1, bits2, bits3) {
  let _tmp$6 = end;
  while (true) {
    const pos = _tmp$6;
    if (pos > start && _M0FPB26ascii__char__set__contains(bits0, bits1, bits2, bits3, _M0MPC16uint166UInt168to__uint(str.charCodeAt(pos - 1 | 0)))) {
      _tmp$6 = pos - 1 | 0;
      continue;
    } else {
      return pos;
    }
  }
}
function _M0FPB26string__trim__start__ascii(str, start, end, _chars, bits0, bits1, bits2, bits3) {
  return _M0FPB34string__trim__start__ascii__scalar(str, start, end, bits0, bits1, bits2, bits3);
}
function _M0FPB24string__trim__end__ascii(str, start, end, _chars, bits0, bits1, bits2, bits3) {
  return _M0FPB32string__trim__end__ascii__scalar(str, start, end, bits0, bits1, bits2, bits3);
}
function _M0MPC16string10StringView14contains__char(self, c) {
  const len = self.end - self.start | 0;
  if (len > 0) {
    const c$2 = c;
    if (c$2 >= 0 && c$2 <= 65535) {
      return _M0MPC16string10StringView20contains__code__unit(self, c$2 & 65535);
    } else {
      if (c$2 < 0) {
        return false;
      } else {
        if (len >= 2) {
          const adj = c$2 - 65536 | 0;
          const high = 55296 + (adj >> 10) | 0;
          if (high <= 65535) {
            const high$2 = high & 65535;
            const low = (56320 + (adj & 1023) | 0) & 65535;
            let _tmp$6 = 0;
            while (true) {
              const i = _tmp$6;
              if (i < (len - 1 | 0)) {
                if (_M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start + i | 0), high$2)) {
                  if (_M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start + (i + 1 | 0) | 0), low)) {
                    return true;
                  }
                  _tmp$6 = i + 2 | 0;
                  continue;
                }
                _tmp$6 = i + 1 | 0;
                continue;
              } else {
                break;
              }
            }
          } else {
            return false;
          }
        } else {
          return false;
        }
      }
    }
    return false;
  } else {
    return false;
  }
}
function _M0MPC16string10StringView24trim__start__with__chars(self, chars) {
  let _tmp$6 = self;
  while (true) {
    const x = _tmp$6;
    if ((x.end - x.start | 0) === 0) {
      return x;
    } else {
      const _c = _M0MPC16string6String16unsafe__char__at(x.str, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, 0, x.start, x.end));
      const _tmp$7 = x.str;
      const _bind$8 = _M0MPC16string6String29offset__of__nth__char_2einner(x.str, 1, x.start, x.end);
      let _tmp$8;
      if (_bind$8 === undefined) {
        _tmp$8 = x.end;
      } else {
        const _Some = _bind$8;
        _tmp$8 = _Some;
      }
      const _x = new _M0TPC16string10StringView(_tmp$7, _tmp$8, x.end);
      if (_M0MPC16string10StringView14contains__char(chars, _c)) {
        _tmp$6 = _x;
        continue;
      } else {
        return x;
      }
    }
  }
}
function _M0MPC16string10StringView22trim__end__with__chars(self, chars) {
  let _tmp$6 = self;
  while (true) {
    const x = _tmp$6;
    if ((x.end - x.start | 0) === 0) {
      return x;
    } else {
      const _c = _M0MPC16string6String16unsafe__char__at(x.str, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, -1, x.start, x.end));
      const _x = new _M0TPC16string10StringView(x.str, x.start, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, -1, x.start, x.end));
      if (_M0MPC16string10StringView14contains__char(chars, _c)) {
        _tmp$6 = _x;
        continue;
      } else {
        return x;
      }
    }
  }
}
function _M0MPC16string10StringView12trim_2einner(self, chars) {
  const _bind$8 = _M0FPB23build__ascii__char__set(chars);
  if (_bind$8 === undefined) {
    return _M0MPC16string10StringView22trim__end__with__chars(_M0MPC16string10StringView24trim__start__with__chars(self, chars), chars);
  } else {
    const _Some = _bind$8;
    const _x = _Some;
    const _bits0 = _x._0;
    const _bits1 = _x._1;
    const _bits2 = _x._2;
    const _bits3 = _x._3;
    const start = _M0FPB26string__trim__start__ascii(self.str, self.start, self.end, chars, _bits0, _bits1, _bits2, _bits3);
    const end = _M0FPB24string__trim__end__ascii(self.str, start, self.end, chars, _bits0, _bits1, _bits2, _bits3);
    return new _M0TPC16string10StringView(self.str, start, end);
  }
}
function _M0MPC16string6String12trim_2einner(self, chars) {
  return _M0MPC16string10StringView12trim_2einner(new _M0TPC16string10StringView(self, 0, self.length), chars);
}
function _M0MPC16string6String4trim(self, chars$46$opt) {
  let chars;
  if (chars$46$opt === undefined) {
    chars = _M0MPC16string6String4trimN6recordS487;
  } else {
    const _Some = chars$46$opt;
    chars = _Some;
  }
  return _M0MPC16string6String12trim_2einner(self, chars);
}
function _M0MPB4Iter3mapGssE(self, f) {
  return new _M0TPB4IterGsE(() => {
    const _bind$8 = _M0MPB4Iter4nextGsE(self);
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
      const _x = _Some;
      return f(_x);
    }
  }, self.size_hint);
}
function _M0IPC16string6StringPB12ToStringView16to__string__view(self) {
  return new _M0TPC16string10StringView(self, 0, self.length);
}
function _M0IPC16string10StringViewPB12ToStringView16to__string__view(self) {
  return self;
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
function _M0MPC15array9ArrayView4iterGsE(self) {
  const i = new _M0TPB8MutLocalGiE(0);
  const len = self.end - self.start | 0;
  return _M0MPB4Iter3newGsE(() => {
    if (i.val < len) {
      const elem = self.buf[self.start + i.val | 0];
      i.val = i.val + 1 | 0;
      return elem;
    } else {
      return undefined;
    }
  }, len);
}
function _M0MPC15array5Array4iterGsE(self) {
  return _M0MPC15array9ArrayView4iterGsE(new _M0TPB9ArrayViewGsE(self, 0, self.length));
}
function _M0MPC15array13ReadOnlyArray2atGmE(self, index) {
  return index >>> 0 < self.length ? self[index] : $oob();
}
function _M0MPC15array9ArrayView4joinGsE(self, separator) {
  if ((self.end - self.start | 0) === 0) {
    return "";
  } else {
    const _hd = self.buf[self.start];
    const _x_buf = self.buf;
    const _x_start = 1 + self.start | 0;
    const _x_end = self.end;
    const hd = _M0IPC16string6StringPB12ToStringView16to__string__view(_hd);
    const _bind$8 = _x_end - _x_start | 0;
    let size_hint;
    let _tmp$6 = 0;
    let _tmp$7 = hd.end - hd.start | 0;
    while (true) {
      const _ = _tmp$6;
      const size_hint$2 = _tmp$7;
      if (_ < _bind$8) {
        const s = _x_buf[_x_start + _ | 0];
        _tmp$6 = _ + 1 | 0;
        const _bind$9 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
        _tmp$7 = (size_hint$2 + (_bind$9.end - _bind$9.start | 0) | 0) + (separator.end - separator.start | 0) | 0;
        continue;
      } else {
        size_hint = size_hint$2;
        break;
      }
    }
    const size_hint$2 = size_hint << 1;
    const buf = _M0MPB13StringBuilder21StringBuilder_2einner(size_hint$2);
    _M0IPB13StringBuilderPB6Logger11write__view(buf, hd);
    if ((separator.end - separator.start | 0) === 0) {
      const _bind$9 = _x_end - _x_start | 0;
      let _tmp$8 = 0;
      while (true) {
        const _ = _tmp$8;
        if (_ < _bind$9) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$8 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    } else {
      const _bind$9 = _x_end - _x_start | 0;
      let _tmp$8 = 0;
      while (true) {
        const _ = _tmp$8;
        if (_ < _bind$9) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, separator);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$8 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    }
    return _M0MPB13StringBuilder10to__string(buf);
  }
}
function _M0MPC15array9ArrayView4joinGRPC16string10StringViewE(self, separator) {
  if ((self.end - self.start | 0) === 0) {
    return "";
  } else {
    const _hd = self.buf[self.start];
    const _x_buf = self.buf;
    const _x_start = 1 + self.start | 0;
    const _x_end = self.end;
    const hd = _M0IPC16string10StringViewPB12ToStringView16to__string__view(_hd);
    const _bind$8 = _x_end - _x_start | 0;
    let size_hint;
    let _tmp$6 = 0;
    let _tmp$7 = hd.end - hd.start | 0;
    while (true) {
      const _ = _tmp$6;
      const size_hint$2 = _tmp$7;
      if (_ < _bind$8) {
        const s = _x_buf[_x_start + _ | 0];
        _tmp$6 = _ + 1 | 0;
        const _bind$9 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
        _tmp$7 = (size_hint$2 + (_bind$9.end - _bind$9.start | 0) | 0) + (separator.end - separator.start | 0) | 0;
        continue;
      } else {
        size_hint = size_hint$2;
        break;
      }
    }
    const size_hint$2 = size_hint << 1;
    const buf = _M0MPB13StringBuilder21StringBuilder_2einner(size_hint$2);
    _M0IPB13StringBuilderPB6Logger11write__view(buf, hd);
    if ((separator.end - separator.start | 0) === 0) {
      const _bind$9 = _x_end - _x_start | 0;
      let _tmp$8 = 0;
      while (true) {
        const _ = _tmp$8;
        if (_ < _bind$9) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$8 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    } else {
      const _bind$9 = _x_end - _x_start | 0;
      let _tmp$8 = 0;
      while (true) {
        const _ = _tmp$8;
        if (_ < _bind$9) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, separator);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$8 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    }
    return _M0MPB13StringBuilder10to__string(buf);
  }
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
function _M0MPC15array5Array31unsafe__make__and__blit_2einnerGsE(src, allocate_len, len, src_offset, dst_offset) {
  const dst = new Array(allocate_len);
  _M0MPB18UninitializedArray12unsafe__blitGsE(dst, dst_offset, src, src_offset, len);
  return dst;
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
  const _bind$8 = capacity$2 - 1 | 0;
  const _bind$9 = _M0FPB21calc__grow__threshold(capacity$2);
  const _bind$10 = $make_array_len_and_init(capacity$2, undefined);
  const _bind$11 = undefined;
  return new _M0TPB3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$10, 0, capacity$2, _bind$8, _bind$9, _bind$11, -1);
}
function _M0FPB8new__mapGiUWEuQRPC15error5ErrorNsEE(capacity) {
  const capacity$2 = _M0MPC13int3Int20next__power__of__two(capacity);
  const _bind$8 = capacity$2 - 1 | 0;
  const _bind$9 = _M0FPB21calc__grow__threshold(capacity$2);
  const _bind$10 = $make_array_len_and_init(capacity$2, undefined);
  const _bind$11 = undefined;
  return new _M0TPB3MapGiUWEuQRPC15error5ErrorNsEE(_bind$10, 0, capacity$2, _bind$8, _bind$9, _bind$11, -1);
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
  const _bind$8 = self.tail;
  if (_bind$8 === -1) {
    self.head = entry;
  } else {
    const _tmp$6 = self.entries;
    _M0MPC16option6Option6unwrapGRPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$8 >>> 0 < _tmp$6.length ? _tmp$6[_bind$8] : $oob()).next = entry;
  }
  self.tail = idx;
  self.entries[idx] = entry;
  self.size = self.size + 1 | 0;
}
function _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry) {
  const _bind$8 = self.tail;
  if (_bind$8 === -1) {
    self.head = entry;
  } else {
    const _tmp$6 = self.entries;
    _M0MPC16option6Option6unwrapGRPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$8 >>> 0 < _tmp$6.length ? _tmp$6[_bind$8] : $oob()).next = entry;
  }
  self.tail = idx;
  self.entries[idx] = entry;
  self.size = self.size + 1 | 0;
}
function _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry, new_idx) {
  const _bind$8 = entry.next;
  if (_bind$8 === undefined) {
    self.tail = new_idx;
  } else {
    const _Some = _bind$8;
    const _next = _Some;
    _next.prev = new_idx;
  }
  self.entries[new_idx] = entry;
}
function _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry, new_idx) {
  const _bind$8 = entry.next;
  if (_bind$8 === undefined) {
    self.tail = new_idx;
  } else {
    const _Some = _bind$8;
    const _next = _Some;
    _next.prev = new_idx;
  }
  self.entries[new_idx] = entry;
}
function _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry) {
  let _tmp$6 = entry.psl + 1 | 0;
  let _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
  let _tmp$8 = entry;
  while (true) {
    const psl = _tmp$6;
    const idx$2 = _tmp$7;
    const entry$2 = _tmp$8;
    const _bind$8 = self.entries[idx$2];
    if (_bind$8 === undefined) {
      entry$2.psl = psl;
      _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry$2, idx$2);
      return;
    } else {
      const _Some = _bind$8;
      const _curr_entry = _Some;
      if (psl > _curr_entry.psl) {
        entry$2.psl = psl;
        _M0MPB3Map10set__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, entry$2, idx$2);
        _tmp$6 = _curr_entry.psl + 1 | 0;
        _tmp$7 = (idx$2 + 1 | 0) & self.capacity_mask;
        _tmp$8 = _curr_entry;
        continue;
      } else {
        _tmp$6 = psl + 1 | 0;
        _tmp$7 = (idx$2 + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, entry) {
  let _tmp$6 = entry.psl + 1 | 0;
  let _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
  let _tmp$8 = entry;
  while (true) {
    const psl = _tmp$6;
    const idx$2 = _tmp$7;
    const entry$2 = _tmp$8;
    const _bind$8 = self.entries[idx$2];
    if (_bind$8 === undefined) {
      entry$2.psl = psl;
      _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry$2, idx$2);
      return;
    } else {
      const _Some = _bind$8;
      const _curr_entry = _Some;
      if (psl > _curr_entry.psl) {
        entry$2.psl = psl;
        _M0MPB3Map10set__entryGiUWEuQRPC15error5ErrorNsEE(self, entry$2, idx$2);
        _tmp$6 = _curr_entry.psl + 1 | 0;
        _tmp$7 = (idx$2 + 1 | 0) & self.capacity_mask;
        _tmp$8 = _curr_entry;
        continue;
      } else {
        _tmp$6 = psl + 1 | 0;
        _tmp$7 = (idx$2 + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map20rehash__place__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, outer) {
  const hash = outer.hash;
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      outer.psl = psl;
      outer.prev = self.tail;
      _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, outer);
      return undefined;
    } else {
      const _Some = _bind$8;
      const _curr = _Some;
      if (psl > _curr.psl) {
        _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, _curr);
        outer.psl = psl;
        outer.prev = self.tail;
        _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, outer);
        return undefined;
      } else {
        _tmp$6 = psl + 1 | 0;
        _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
        continue;
      }
    }
  }
}
function _M0MPB3Map20rehash__place__entryGiUWEuQRPC15error5ErrorNsEE(self, outer) {
  const hash = outer.hash;
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      outer.psl = psl;
      outer.prev = self.tail;
      _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, outer);
      return undefined;
    } else {
      const _Some = _bind$8;
      const _curr = _Some;
      if (psl > _curr.psl) {
        _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, _curr);
        outer.psl = psl;
        outer.prev = self.tail;
        _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, outer);
        return undefined;
      } else {
        _tmp$6 = psl + 1 | 0;
        _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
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
  let _tmp$6 = old_head;
  while (true) {
    const x = _tmp$6;
    if (x === undefined) {
      return;
    } else {
      const _Some = x;
      const _e = _Some;
      const next_in_chain = _e.next;
      _e.next = undefined;
      _M0MPB3Map20rehash__place__entryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, _e);
      _tmp$6 = next_in_chain;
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
  let _tmp$6 = old_head;
  while (true) {
    const x = _tmp$6;
    if (x === undefined) {
      return;
    } else {
      const _Some = x;
      const _e = _Some;
      const next_in_chain = _e.next;
      _e.next = undefined;
      _M0MPB3Map20rehash__place__entryGiUWEuQRPC15error5ErrorNsEE(self, _e);
      _tmp$6 = next_in_chain;
      continue;
    }
  }
}
function _M0MPB3Map15set__with__hashGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key, value, hash) {
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      if (self.size >= self.grow_at) {
        _M0MPB3Map4growGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self);
        _tmp$6 = 0;
        _tmp$7 = hash & self.capacity_mask;
        continue;
      }
      const _bind$9 = self.tail;
      const _bind$10 = undefined;
      const entry = new _M0TPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$9, _bind$10, psl, hash, key, value);
      _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry);
      return undefined;
    } else {
      const _Some = _bind$8;
      const _curr_entry = _Some;
      if (_curr_entry.hash === hash && _curr_entry.key === key) {
        _curr_entry.value = value;
        return undefined;
      }
      if (psl > _curr_entry.psl) {
        if (self.size >= self.grow_at) {
          _M0MPB3Map4growGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self);
          _tmp$6 = 0;
          _tmp$7 = hash & self.capacity_mask;
          continue;
        }
        _M0MPB3Map10push__awayGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, _curr_entry);
        const _bind$9 = self.tail;
        const _bind$10 = undefined;
        const entry = new _M0TPB5EntryGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_bind$9, _bind$10, psl, hash, key, value);
        _M0MPB3Map20add__entry__to__tailGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, idx, entry);
        return undefined;
      }
      _tmp$6 = psl + 1 | 0;
      _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPB3Map15set__with__hashGiUWEuQRPC15error5ErrorNsEE(self, key, value, hash) {
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const psl = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      if (self.size >= self.grow_at) {
        _M0MPB3Map4growGiUWEuQRPC15error5ErrorNsEE(self);
        _tmp$6 = 0;
        _tmp$7 = hash & self.capacity_mask;
        continue;
      }
      const _bind$9 = self.tail;
      const _bind$10 = undefined;
      const entry = new _M0TPB5EntryGiUWEuQRPC15error5ErrorNsEE(_bind$9, _bind$10, psl, hash, key, value);
      _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry);
      return undefined;
    } else {
      const _Some = _bind$8;
      const _curr_entry = _Some;
      if (_curr_entry.hash === hash && _curr_entry.key === key) {
        _curr_entry.value = value;
        return undefined;
      }
      if (psl > _curr_entry.psl) {
        if (self.size >= self.grow_at) {
          _M0MPB3Map4growGiUWEuQRPC15error5ErrorNsEE(self);
          _tmp$6 = 0;
          _tmp$7 = hash & self.capacity_mask;
          continue;
        }
        _M0MPB3Map10push__awayGiUWEuQRPC15error5ErrorNsEE(self, idx, _curr_entry);
        const _bind$9 = self.tail;
        const _bind$10 = undefined;
        const entry = new _M0TPB5EntryGiUWEuQRPC15error5ErrorNsEE(_bind$9, _bind$10, psl, hash, key, value);
        _M0MPB3Map20add__entry__to__tailGiUWEuQRPC15error5ErrorNsEE(self, idx, entry);
        return undefined;
      }
      _tmp$6 = psl + 1 | 0;
      _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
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
  const _bind$8 = arr.end - arr.start | 0;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const e = arr.buf[arr.start + _ | 0];
      _M0MPB3Map3setGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(m, e._0, e._1);
      _tmp$6 = _ + 1 | 0;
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
  const _bind$8 = arr.end - arr.start | 0;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const e = arr.buf[arr.start + _ | 0];
      _M0MPB3Map3setGiUWEuQRPC15error5ErrorNsEE(m, e._0, e._1);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return m;
}
function _M0MPB3Map3getGiUWEuQRPC15error5ErrorNsEE(self, key) {
  const hash = _M0IPC13int3IntPB4Hash4hash(key);
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const i = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
      const _entry = _Some;
      if (_entry.hash === hash && _entry.key === key) {
        return _entry.value;
      }
      if (i > _entry.psl) {
        return undefined;
      }
      _tmp$6 = i + 1 | 0;
      _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPB3Map3getGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(self, key) {
  const hash = _M0IPC16string6StringPB4Hash4hash(key);
  let _tmp$6 = 0;
  let _tmp$7 = hash & self.capacity_mask;
  while (true) {
    const i = _tmp$6;
    const idx = _tmp$7;
    const _bind$8 = self.entries[idx];
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
      const _entry = _Some;
      if (_entry.hash === hash && _entry.key === key) {
        return _entry.value;
      }
      if (i > _entry.psl) {
        return undefined;
      }
      _tmp$6 = i + 1 | 0;
      _tmp$7 = (idx + 1 | 0) & self.capacity_mask;
      continue;
    }
  }
}
function _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(self) {
  return self.length === 0;
}
function _M0IPC14byte4BytePB2Eq5equal(self, that) {
  return self === that;
}
function _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug7ContentE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGyRPC15debug4ReprE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug7ContentE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug13ContentParensRPB5ArrayGsEE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGssE(self, f) {
  const arr = new Array(self.length);
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      const v = self[i];
      arr[i] = f(v);
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPB4Iter10size__hintGsE(self) {
  return self.size_hint;
}
function _M0MPB4Iter4iterGsE(self) {
  return self;
}
function _M0MPC15float5Float5Float(self) {
  return self;
}
function _M0MPC15int645Int649from__int(i) {
  return BigInt.asUintN(64, BigInt(i));
}
function _M0MPC13int3Int13is__surrogate(self) {
  return 55296 <= self && self <= 57343;
}
function _M0IPC16string6StringPB4Hash4hash(self) {
  let acc = (_M0FPB4seed >>> 0) + (374761393 >>> 0) | 0;
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$8) {
      acc = (acc >>> 0) + (4 >>> 0) | 0;
      const v = self.charCodeAt(i);
      acc = _M0FPB13consume4__acc(acc, v);
      _tmp$6 = i + 1 | 0;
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
  let _tmp$6 = len - 1 | 0;
  let _tmp$7 = len > 0;
  while (true) {
    const i = _tmp$6;
    const _more = _tmp$7;
    if (_more) {
      const _tmp$8 = dst_offset + i | 0;
      const _tmp$9 = src_offset + i | 0;
      if (_tmp$8 >>> 0 < dst.length) {
        dst[_tmp$8] = _tmp$9 >>> 0 < src.length ? src[_tmp$9] : $oob();
      } else {
        $oob();
      }
      _tmp$6 = i - 1 | 0;
      _tmp$7 = i > 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FPB7printlnGsE(input) {
  console.log(_M0IPC16string6StringPB4Show10to__string(input));
}
function _M0MPC14char4Char7to__hex(char) {
  const code = char;
  return code >= 0 && code <= 255 ? _M0MPC14byte4Byte7to__hex(code & 255) : code <= 65535 ? `${_M0MPC14byte4Byte7to__hex(code >> 8 & 255)}${_M0MPC14byte4Byte7to__hex(code & 255)}` : `${_M0MPC14byte4Byte7to__hex(code >> 16 & 255)}${_M0MPC14byte4Byte7to__hex(code >> 8 & 255)}${_M0MPC14byte4Byte7to__hex(code & 255)}`;
}
function _M0MPC14char4Char11is__control(self) {
  return self >= 0 && self <= 31 ? true : self >= 127 && self <= 159;
}
function _M0MPC14char4Char13is__printable(self) {
  if (_M0MPC14char4Char11is__control(self)) {
    return false;
  }
  const self$2 = self;
  _L: {
    _L$2: {
      if (self$2 >= 57344 && self$2 <= 63743) {
        break _L$2;
      } else {
        if (self$2 >= 983040 && self$2 <= 1048573) {
          break _L$2;
        } else {
          if (self$2 >= 1048576 && self$2 <= 1114109) {
            break _L$2;
          }
        }
      }
      break _L;
    }
    return false;
  }
  _L$2: {
    _L$3: {
      if (self$2 === 173) {
        break _L$3;
      } else {
        if (self$2 >= 1536 && self$2 <= 1541) {
          break _L$3;
        } else {
          if (self$2 === 1564) {
            break _L$3;
          } else {
            if (self$2 === 1757) {
              break _L$3;
            } else {
              if (self$2 === 1807) {
                break _L$3;
              } else {
                if (self$2 >= 2192 && self$2 <= 2193) {
                  break _L$3;
                } else {
                  if (self$2 === 2274) {
                    break _L$3;
                  } else {
                    if (self$2 === 6158) {
                      break _L$3;
                    } else {
                      if (self$2 >= 8203 && self$2 <= 8207) {
                        break _L$3;
                      } else {
                        if (self$2 >= 8234 && self$2 <= 8238) {
                          break _L$3;
                        } else {
                          if (self$2 >= 8288 && self$2 <= 8292) {
                            break _L$3;
                          } else {
                            if (self$2 >= 8294 && self$2 <= 8303) {
                              break _L$3;
                            } else {
                              if (self$2 === 65279) {
                                break _L$3;
                              } else {
                                if (self$2 >= 65529 && self$2 <= 65531) {
                                  break _L$3;
                                } else {
                                  if (self$2 === 69821) {
                                    break _L$3;
                                  } else {
                                    if (self$2 === 69837) {
                                      break _L$3;
                                    } else {
                                      if (self$2 >= 78896 && self$2 <= 78911) {
                                        break _L$3;
                                      } else {
                                        if (self$2 >= 113824 && self$2 <= 113827) {
                                          break _L$3;
                                        } else {
                                          if (self$2 >= 119155 && self$2 <= 119162) {
                                            break _L$3;
                                          } else {
                                            if (self$2 === 917505) {
                                              break _L$3;
                                            } else {
                                              if (self$2 >= 917536 && self$2 <= 917631) {
                                                break _L$3;
                                              }
                                            }
                                          }
                                        }
                                      }
                                    }
                                  }
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
      break _L$2;
    }
    return false;
  }
  if (_M0MPC13int3Int13is__surrogate(self$2)) {
    return false;
  }
  if (self$2 === 8232 || self$2 === 8233) {
    return false;
  }
  _L$3: {
    _L$4: {
      if (self$2 >= 64976 && self$2 <= 65007) {
        break _L$4;
      } else {
        if (self$2 >= 65534 && self$2 <= 65535) {
          break _L$4;
        } else {
          if (self$2 >= 131070 && self$2 <= 131071) {
            break _L$4;
          } else {
            if (self$2 >= 196606 && self$2 <= 196607) {
              break _L$4;
            } else {
              if (self$2 >= 262142 && self$2 <= 262143) {
                break _L$4;
              } else {
                if (self$2 >= 327678 && self$2 <= 327679) {
                  break _L$4;
                } else {
                  if (self$2 >= 393214 && self$2 <= 393215) {
                    break _L$4;
                  } else {
                    if (self$2 >= 458750 && self$2 <= 458751) {
                      break _L$4;
                    } else {
                      if (self$2 >= 524286 && self$2 <= 524287) {
                        break _L$4;
                      } else {
                        if (self$2 >= 589822 && self$2 <= 589823) {
                          break _L$4;
                        } else {
                          if (self$2 >= 655358 && self$2 <= 655359) {
                            break _L$4;
                          } else {
                            if (self$2 >= 720894 && self$2 <= 720895) {
                              break _L$4;
                            } else {
                              if (self$2 >= 786430 && self$2 <= 786431) {
                                break _L$4;
                              } else {
                                if (self$2 >= 851966 && self$2 <= 851967) {
                                  break _L$4;
                                } else {
                                  if (self$2 >= 917502 && self$2 <= 917503) {
                                    break _L$4;
                                  } else {
                                    if (self$2 >= 983038 && self$2 <= 983039) {
                                      break _L$4;
                                    } else {
                                      if (self$2 >= 1048574 && self$2 <= 1048575) {
                                        break _L$4;
                                      } else {
                                        if (self$2 >= 1114110 && self$2 <= 1114111) {
                                          break _L$4;
                                        }
                                      }
                                    }
                                  }
                                }
                              }
                            }
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
      break _L$3;
    }
    return false;
  }
  return true;
}
function _M0MPC14char4Char18escape__to_2einner(self, logger, quote) {
  if (quote) {
    logger.method_table.method_3(logger.self, 39);
  }
  _L: {
    _L$2: {
      if (self === 39) {
        break _L$2;
      } else {
        if (self === 92) {
          break _L$2;
        } else {
          if (self === 10) {
            logger.method_table.method_0(logger.self, "\\n");
          } else {
            if (self === 13) {
              logger.method_table.method_0(logger.self, "\\r");
            } else {
              if (self === 8) {
                logger.method_table.method_0(logger.self, "\\b");
              } else {
                if (self === 9) {
                  logger.method_table.method_0(logger.self, "\\t");
                } else {
                  if (self >= 32 && self <= 126) {
                    logger.method_table.method_3(logger.self, self);
                  } else {
                    if (!_M0MPC14char4Char13is__printable(self)) {
                      logger.method_table.method_0(logger.self, "\\u{");
                      logger.method_table.method_0(logger.self, _M0MPC14char4Char7to__hex(self));
                      logger.method_table.method_0(logger.self, "}");
                    } else {
                      logger.method_table.method_3(logger.self, self);
                    }
                  }
                }
              }
            }
          }
        }
      }
      break _L;
    }
    logger.method_table.method_3(logger.self, 92);
    logger.method_table.method_3(logger.self, self);
  }
  if (quote) {
    logger.method_table.method_3(logger.self, 39);
    return;
  } else {
    return;
  }
}
function _M0MPC14char4Char14escape_2einner(self, quote) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0MPC14char4Char18escape__to_2einner(self, { self: buf, method_table: _M0FP092moonbitlang_2fcore_2fbuiltin_2fStringBuilder_24as_24_40moonbitlang_2fcore_2fbuiltin_2eLogger }, quote);
  return _M0MPB13StringBuilder10to__string(buf);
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
  const _bind$8 = self.buf;
  const _bind$9 = self.start + lo | 0;
  return new _M0TPC15bytes9BytesView(_bind$8, _bind$9, _bind$9 + count | 0);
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
function _M0MPC15array5Array21clamped__view_2einnerGRPC15debug4ReprE(self, start, end) {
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
  const _bind$8 = self;
  return new _M0TPB9ArrayViewGRPC15debug4ReprE(_bind$8, lo, lo + count | 0);
}
function _M0MPC15array5Array17reserve__capacityGsE(self, capacity) {}
function _M0MPC15array5Array6appendGsE(self, other) {
  const old_len = self.length;
  const append_len = other.end - other.start | 0;
  if ((old_len + append_len | 0) >= old_len) {
    _M0MPB7JSArray12append__view(self, other.buf, other.start, append_len);
    return;
  } else {
    $panic();
    return;
  }
}
function _M0MPC15array5Array4copyGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(self) {
  return _M0MPB7JSArray4copy(self);
}
function _M0MPC15array5Array4copyGyE(self) {
  return _M0MPB7JSArray4copy(self);
}
function _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGyE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGbE(self, index) {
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
function _M0MPC15array5Array3setGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(self, index, value) {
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
function _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(self, index, value) {
  const len = self.length;
  if (index >= 0 && index < len) {
    self[index] = value;
    return;
  } else {
    $panic();
    return;
  }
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
function _M0MPC15array5Array4makeGOiE(len, elem) {
  const arr = new Array(len);
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      arr[i] = elem;
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(len, elem) {
  const arr = new Array(len);
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      arr[i] = elem;
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGbE(len, elem) {
  const arr = new Array(len);
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      arr[i] = elem;
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGyE(len, elem) {
  const arr = new Array(len);
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      arr[i] = elem;
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array4makeGiE(len, elem) {
  const arr = new Array(len);
  let _tmp$6 = 0;
  while (true) {
    const i = _tmp$6;
    if (i < len) {
      arr[i] = elem;
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0IPC15array5ArrayPB3Add3addGsE(self, other) {
  const len_self = self.length;
  const len_other = other.length;
  if (len_self === 0) {
    return _M0MPC15array5Array31unsafe__make__and__blit_2einnerGsE(other, len_other, len_other, 0, 0);
  } else {
    const result = _M0MPC15array5Array31unsafe__make__and__blit_2einnerGsE(self, len_self + len_other | 0, len_self, 0, 0);
    _M0MPB18UninitializedArray12unsafe__blitGsE(result, len_self, other, 0, len_other);
    return result;
  }
}
function _M0MPC15array5Array3allGRPC15debug9ReprDeltaE(self, f) {
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const v = self[_];
      if (!f(v)) {
        return false;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC15array5Array3allGsE(self, f) {
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const v = self[_];
      if (!f(v)) {
        return false;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC15array5Array6filterGsE(self, f) {
  const arr = [];
  const _bind$8 = self.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const v = self[_];
      if (f(v)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(arr, v);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array10push__iterGsE(self, iter) {
  const _bind$8 = _M0MPB4Iter10size__hintGsE(iter);
  if (_bind$8 === undefined) {
  } else {
    const _Some = _bind$8;
    const _n = _Some;
    _M0MPC15array5Array17reserve__capacityGsE(self, self.length + _n | 0);
  }
  while (true) {
    const _bind$9 = _M0MPB4Iter4nextGsE(iter);
    if (_bind$9 === undefined) {
      return;
    } else {
      const _Some = _bind$9;
      const _x = _Some;
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(self, _x);
      continue;
    }
  }
}
function _M0MPC15array5Array4joinGsE(self, separator) {
  return _M0MPC15array9ArrayView4joinGsE(new _M0TPB9ArrayViewGsE(self, 0, self.length), separator);
}
function _M0MPC15array5Array4joinGRPC16string10StringViewE(self, separator) {
  return _M0MPC15array9ArrayView4joinGRPC16string10StringViewE(new _M0TPB9ArrayViewGRPC16string10StringViewE(self, 0, self.length), separator);
}
function _M0FPC15float13f2s__pow5bits(e) {
  return ((Math.imul(e, 1217359) | 0) >> 19) + 1 | 0;
}
function _M0FPC15float16f2s__log10__pow2(e) {
  return (Math.imul(e, 78913) | 0) >> 18;
}
function _M0FPC15float16f2s__log10__pow5(e) {
  return (Math.imul(e, 732923) | 0) >> 20;
}
function _M0FPC15float35f2s__multiple__of__power__of__5__32(value, p) {
  let value$2 = value;
  let count = 0;
  while (true) {
    if (5 === 0) {
      $panic();
    }
    if (((value$2 >>> 0) % (5 >>> 0) | 0) === 0) {
      if (5 === 0) {
        $panic();
      }
      value$2 = (value$2 >>> 0) / (5 >>> 0) | 0;
      count = count + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return count >= p;
}
function _M0FPC15float35f2s__multiple__of__power__of__2__32(value, p) {
  return (value & ((1 << p >>> 0) - (1 >>> 0) | 0)) === 0;
}
function _M0FPC15float19f2s__mul__shift__32(m, factor, shift) {
  const factor_lo = BigInt.asUintN(64, factor & 4294967295n);
  const factor_hi = BigInt.asUintN(64, BigInt.asUintN(64, factor) >> BigInt(32 & 63));
  const m$2 = BigInt.asUintN(64, BigInt(m >>> 0));
  const bits0 = BigInt.asUintN(64, m$2 * factor_lo);
  const bits1 = BigInt.asUintN(64, m$2 * factor_hi);
  const sum = BigInt.asUintN(64, BigInt.asUintN(64, BigInt.asUintN(64, bits0) >> BigInt(32 & 63)) + bits1);
  return Number(BigInt.asUintN(32, BigInt.asUintN(64, BigInt.asUintN(64, sum) >> BigInt((shift - 32 | 0) & 63)))) | 0;
}
function _M0FPC15float30f2s__mul__pow5__inv__div__pow2(m, q, j) {
  return _M0FPC15float19f2s__mul__shift__32(m, BigInt.asUintN(64, _M0MPC15array13ReadOnlyArray2atGmE(_M0FPC15float25f2s__pow5__inv__split__hi, q) + 1n), j);
}
function _M0FPC15float25f2s__mul__pow5__div__pow2(m, i, j) {
  return _M0FPC15float19f2s__mul__shift__32(m, _M0MPC15array13ReadOnlyArray2atGmE(_M0FPC15float20f2s__pow5__split__hi, i), j);
}
function _M0FPC15float3f2d(ieee_mantissa, ieee_exponent) {
  const e2 = ieee_exponent === 0 ? -151 : ((ieee_exponent - 127 | 0) - 23 | 0) - 2 | 0;
  const m2 = ieee_exponent === 0 ? ieee_mantissa : 8388608 | ieee_mantissa;
  const even = (m2 & 1) === 0;
  const mv = Math.imul(4, m2) | 0;
  const mp = ((Math.imul(4, m2) | 0) >>> 0) + (2 >>> 0) | 0;
  const mm_shift = ieee_mantissa !== 0 || ieee_exponent >>> 0 <= 1 >>> 0 ? 1 : 0;
  const mm = ((((Math.imul(4, m2) | 0) >>> 0) - (1 >>> 0) | 0) >>> 0) - (mm_shift >>> 0) | 0;
  let vr = 0;
  let vp = 0;
  let vm = 0;
  let e10 = 0;
  let vm_is_trailing_zeros = false;
  let vr_is_trailing_zeros = false;
  let last_removed_digit = 0;
  if (e2 >= 0) {
    const q = _M0FPC15float16f2s__log10__pow2(e2);
    e10 = q;
    const k = (61 + _M0FPC15float13f2s__pow5bits(q) | 0) - 1 | 0;
    const i = ((-e2 | 0) + q | 0) + k | 0;
    vr = _M0FPC15float30f2s__mul__pow5__inv__div__pow2(mv, q, i);
    vp = _M0FPC15float30f2s__mul__pow5__inv__div__pow2(mp, q, i);
    vm = _M0FPC15float30f2s__mul__pow5__inv__div__pow2(mm, q, i);
    let _tmp$6;
    if (q !== 0) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$7 = (((vp >>> 0) - (1 >>> 0) | 0) >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      _tmp$6 = _tmp$7 >>> 0 <= ((vm >>> 0) / (10 >>> 0) | 0) >>> 0;
    } else {
      _tmp$6 = false;
    }
    if (_tmp$6) {
      const l = (61 + _M0FPC15float13f2s__pow5bits(q - 1 | 0) | 0) - 1 | 0;
      if (10 === 0) {
        $panic();
      }
      last_removed_digit = (_M0FPC15float30f2s__mul__pow5__inv__div__pow2(mv, q - 1 | 0, (((-e2 | 0) + q | 0) - 1 | 0) + l | 0) >>> 0) % (10 >>> 0) | 0;
    }
    if (q <= 9) {
      if (5 === 0) {
        $panic();
      }
      if (((mv >>> 0) % (5 >>> 0) | 0) === 0) {
        vr_is_trailing_zeros = _M0FPC15float35f2s__multiple__of__power__of__5__32(mv, q);
      } else {
        if (even) {
          vm_is_trailing_zeros = _M0FPC15float35f2s__multiple__of__power__of__5__32(mm, q);
        } else {
          if (_M0FPC15float35f2s__multiple__of__power__of__5__32(mp, q)) {
            vp = (vp >>> 0) - (1 >>> 0) | 0;
          }
        }
      }
    }
  } else {
    const q = _M0FPC15float16f2s__log10__pow5(-e2 | 0);
    e10 = q + e2 | 0;
    const i = (-e2 | 0) - q | 0;
    const k = _M0FPC15float13f2s__pow5bits(i) - 61 | 0;
    let j = q - k | 0;
    vr = _M0FPC15float25f2s__mul__pow5__div__pow2(mv, i, j);
    vp = _M0FPC15float25f2s__mul__pow5__div__pow2(mp, i, j);
    vm = _M0FPC15float25f2s__mul__pow5__div__pow2(mm, i, j);
    let _tmp$6;
    if (q !== 0) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$7 = (((vp >>> 0) - (1 >>> 0) | 0) >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      _tmp$6 = _tmp$7 >>> 0 <= ((vm >>> 0) / (10 >>> 0) | 0) >>> 0;
    } else {
      _tmp$6 = false;
    }
    if (_tmp$6) {
      j = (q - 1 | 0) - (_M0FPC15float13f2s__pow5bits(i + 1 | 0) - 61 | 0) | 0;
      if (10 === 0) {
        $panic();
      }
      last_removed_digit = (_M0FPC15float25f2s__mul__pow5__div__pow2(mv, i + 1 | 0, j) >>> 0) % (10 >>> 0) | 0;
    }
    if (q <= 1) {
      vr_is_trailing_zeros = true;
      if (even) {
        vm_is_trailing_zeros = mm_shift === 1;
      } else {
        vp = (vp >>> 0) - (1 >>> 0) | 0;
      }
    } else {
      if (q < 31) {
        vr_is_trailing_zeros = _M0FPC15float35f2s__multiple__of__power__of__2__32(mv, q - 1 | 0);
      }
    }
  }
  let removed = 0;
  let output;
  if (vm_is_trailing_zeros || vr_is_trailing_zeros) {
    while (true) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$6 = (vp >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      if (_tmp$6 >>> 0 > ((vm >>> 0) / (10 >>> 0) | 0) >>> 0) {
        let _tmp$7;
        if (vm_is_trailing_zeros) {
          const _tmp$8 = vm;
          if (10 === 0) {
            $panic();
          }
          _tmp$7 = ((_tmp$8 >>> 0) - ((Math.imul((vm >>> 0) / (10 >>> 0) | 0, 10) | 0) >>> 0) | 0) === 0;
        } else {
          _tmp$7 = false;
        }
        vm_is_trailing_zeros = _tmp$7;
        vr_is_trailing_zeros = vr_is_trailing_zeros && last_removed_digit === 0;
        if (10 === 0) {
          $panic();
        }
        last_removed_digit = (vr >>> 0) % (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vr = (vr >>> 0) / (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vp = (vp >>> 0) / (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vm = (vm >>> 0) / (10 >>> 0) | 0;
        removed = removed + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    if (vm_is_trailing_zeros) {
      while (true) {
        if (10 === 0) {
          $panic();
        }
        if (((vm >>> 0) % (10 >>> 0) | 0) === 0) {
          vr_is_trailing_zeros = vr_is_trailing_zeros && last_removed_digit === 0;
          if (10 === 0) {
            $panic();
          }
          last_removed_digit = (vr >>> 0) % (10 >>> 0) | 0;
          if (10 === 0) {
            $panic();
          }
          vr = (vr >>> 0) / (10 >>> 0) | 0;
          if (10 === 0) {
            $panic();
          }
          vm = (vm >>> 0) / (10 >>> 0) | 0;
          removed = removed + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    }
    let _tmp$6;
    if (vr_is_trailing_zeros) {
      let _tmp$7;
      if (last_removed_digit === 5) {
        if (2 === 0) {
          $panic();
        }
        _tmp$7 = ((vr >>> 0) % (2 >>> 0) | 0) === 0;
      } else {
        _tmp$7 = false;
      }
      _tmp$6 = _tmp$7;
    } else {
      _tmp$6 = false;
    }
    if (_tmp$6) {
      last_removed_digit = 4;
    }
    output = vr === vm && (!even || !vm_is_trailing_zeros) || last_removed_digit >>> 0 >= 5 >>> 0 ? (vr >>> 0) + (1 >>> 0) | 0 : vr;
  } else {
    while (true) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$6 = (vp >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      if (_tmp$6 >>> 0 > ((vm >>> 0) / (10 >>> 0) | 0) >>> 0) {
        if (10 === 0) {
          $panic();
        }
        last_removed_digit = (vr >>> 0) % (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vr = (vr >>> 0) / (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vp = (vp >>> 0) / (10 >>> 0) | 0;
        if (10 === 0) {
          $panic();
        }
        vm = (vm >>> 0) / (10 >>> 0) | 0;
        removed = removed + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    output = vr === vm || last_removed_digit >>> 0 >= 5 >>> 0 ? (vr >>> 0) + (1 >>> 0) | 0 : vr;
  }
  return new _M0TPC15float17FloatingDecimal32(output, e10 + removed | 0);
}
function _M0IPC15float5FloatPB4Show10to__string(self) {
  const bits = $i32_reinterpret_f32(self);
  const ieee_mantissa = bits & 8388607;
  const ieee_exponent = (bits >>> 23 | 0) & 255;
  if (ieee_exponent === 255 || ieee_exponent === 0 && ieee_mantissa === 0) {
    return String(self);
  }
  const decimal = _M0FPC15float3f2d(ieee_mantissa, ieee_exponent);
  let mantissa = decimal.mantissa;
  let exponent = decimal.exponent;
  while (true) {
    if (10 === 0) {
      $panic();
    }
    if (((mantissa >>> 0) % (10 >>> 0) | 0) === 0) {
      if (10 === 0) {
        $panic();
      }
      mantissa = (mantissa >>> 0) / (10 >>> 0) | 0;
      exponent = exponent + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const digits = _M0MPC14uint4UInt18to__string_2einner(mantissa, 10);
  const length = digits.length;
  const exp = (exponent + length | 0) - 1 | 0;
  const builder = _M0MPB13StringBuilder21StringBuilder_2einner(16);
  if ((bits >>> 31 | 0) !== 0) {
    _M0IPB13StringBuilderPB6Logger11write__char(builder, 45);
  }
  if (!(exp >= -6 && exp < 21)) {
    _M0IPB13StringBuilderPB6Logger11write__view(builder, _M0MPC16string6String21clamped__view_2einner(digits, 0, _M0IPC15float5FloatPB4Show10to__stringN6constrS1165));
    if (length > 1) {
      _M0IPB13StringBuilderPB6Logger11write__char(builder, 46);
      _M0IPB13StringBuilderPB6Logger11write__view(builder, _M0MPC16string6String21clamped__view_2einner(digits, 1, undefined));
    }
    _M0IPB13StringBuilderPB6Logger11write__char(builder, 101);
    _M0IPB13StringBuilderPB6Logger11write__char(builder, exp < 0 ? 45 : 43);
    _M0IPB13StringBuilderPB6Logger13write__string(builder, _M0MPC13int3Int18to__string_2einner(exp < 0 ? -exp | 0 : exp, 10));
  } else {
    if (exp < 0) {
      _M0IPB13StringBuilderPB6Logger13write__string(builder, "0.");
      const _bind$8 = (-exp | 0) - 1 | 0;
      let _tmp$6 = 0;
      while (true) {
        const _ = _tmp$6;
        if (_ < _bind$8) {
          _M0IPB13StringBuilderPB6Logger11write__char(builder, 48);
          _tmp$6 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0IPB13StringBuilderPB6Logger13write__string(builder, digits);
    } else {
      if ((exp + 1 | 0) >= length) {
        _M0IPB13StringBuilderPB6Logger13write__string(builder, digits);
        const _bind$8 = (exp + 1 | 0) - length | 0;
        let _tmp$6 = 0;
        while (true) {
          const _ = _tmp$6;
          if (_ < _bind$8) {
            _M0IPB13StringBuilderPB6Logger11write__char(builder, 48);
            _tmp$6 = _ + 1 | 0;
            continue;
          } else {
            break;
          }
        }
      } else {
        _M0IPB13StringBuilderPB6Logger11write__view(builder, _M0MPC16string6String21clamped__view_2einner(digits, 0, exp + 1 | 0));
        _M0IPB13StringBuilderPB6Logger11write__char(builder, 46);
        _M0IPB13StringBuilderPB6Logger11write__view(builder, _M0MPC16string6String21clamped__view_2einner(digits, exp + 1 | 0, undefined));
      }
    }
  }
  return _M0MPB13StringBuilder10to__string(builder);
}
function _M0MPC15debug4Repr7literal(value) {
  return new _M0DTPC15debug4Repr7Literal(value);
}
function _M0MPC15debug4Repr8opaque__(name, children) {
  return new _M0DTPC15debug4Repr6Opaque(name, children);
}
function _M0MPC15debug4Repr4ReprGiE(value) {
  return _M0IPC13int3IntPC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGzE(value) {
  return _M0IPC15bytes5BytesPC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGsE(value) {
  return _M0IPC16string6StringPC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGlE(value) {
  return _M0IPC15int645Int64PC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGyE(value) {
  return _M0IPC14byte4BytePC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr8children(self) {
  let value;
  _L: {
    _L$2: {
      switch (self.$tag) {
        case 0: {
          break _L$2;
        }
        case 1: {
          break _L$2;
        }
        case 2: {
          break _L$2;
        }
        case 3: {
          break _L$2;
        }
        case 4: {
          break _L$2;
        }
        case 5: {
          break _L$2;
        }
        case 6: {
          break _L$2;
        }
        case 15: {
          break _L$2;
        }
        case 17: {
          break _L$2;
        }
        case 7: {
          const _Tuple = self;
          const _xs = _Tuple._0;
          return _xs;
        }
        case 8: {
          const _Array = self;
          const _xs$2 = _Array._0;
          return _xs$2;
        }
        case 9: {
          const _Record = self;
          const _xs$3 = _Record._0;
          return _xs$3;
        }
        case 10: {
          const _Enum = self;
          const _xs$4 = _Enum._1;
          return _xs$4;
        }
        case 11: {
          const _Map = self;
          const _xs$5 = _Map._0;
          return _xs$5;
        }
        case 14: {
          const _Opaque = self;
          const _value = _Opaque._1;
          value = _value;
          break _L;
        }
        case 12: {
          const _RecordField = self;
          const _value$2 = _RecordField._1;
          value = _value$2;
          break _L;
        }
        case 13: {
          const _EnumLabeledArg = self;
          const _value$3 = _EnumLabeledArg._1;
          value = _value$3;
          break _L;
        }
        default: {
          const _MapEntry = self;
          const _key = _MapEntry._0;
          const _value$4 = _MapEntry._1;
          return [_key, _value$4];
        }
      }
    }
    return [];
  }
  return [value];
}
function _M0MPC15debug4Repr14with__children(self, children) {
  _L: {
    switch (self.$tag) {
      case 0: {
        break _L;
      }
      case 1: {
        break _L;
      }
      case 2: {
        break _L;
      }
      case 3: {
        break _L;
      }
      case 4: {
        break _L;
      }
      case 5: {
        break _L;
      }
      case 6: {
        break _L;
      }
      case 15: {
        break _L;
      }
      case 17: {
        break _L;
      }
      case 7: {
        return new _M0DTPC15debug4Repr5Tuple(children);
      }
      case 8: {
        return new _M0DTPC15debug4Repr5Array(children);
      }
      case 9: {
        return new _M0DTPC15debug4Repr6Record(children);
      }
      case 10: {
        const _Enum = self;
        const _name = _Enum._0;
        return new _M0DTPC15debug4Repr4Enum(_name, children);
      }
      case 11: {
        return new _M0DTPC15debug4Repr3Map(children);
      }
      case 12: {
        const _RecordField = self;
        const _name$2 = _RecordField._0;
        if (children.length === 1) {
          const _value = children[0];
          return new _M0DTPC15debug4Repr11RecordField(_name$2, _value);
        } else {
          return new _M0DTPC15debug4Repr11RecordField(_name$2, _M0DTPC15debug4Repr7Omitted__);
        }
      }
      case 13: {
        const _EnumLabeledArg = self;
        const _label = _EnumLabeledArg._0;
        if (children.length === 1) {
          const _value = children[0];
          return new _M0DTPC15debug4Repr14EnumLabeledArg(_label, _value);
        } else {
          return new _M0DTPC15debug4Repr14EnumLabeledArg(_label, _M0DTPC15debug4Repr7Omitted__);
        }
      }
      case 16: {
        if (children.length === 2) {
          const _key = children[0];
          const _value = children[1];
          return new _M0DTPC15debug4Repr8MapEntry(_key, _value);
        } else {
          return new _M0DTPC15debug4Repr8MapEntry(_M0DTPC15debug4Repr7Omitted__, _M0DTPC15debug4Repr7Omitted__);
        }
      }
      default: {
        const _Opaque = self;
        const _name$3 = _Opaque._0;
        if (children.length === 1) {
          const _value = children[0];
          return new _M0DTPC15debug4Repr6Opaque(_name$3, _value);
        } else {
          return new _M0DTPC15debug4Repr6Opaque(_name$3, _M0DTPC15debug4Repr7Omitted__);
        }
      }
    }
  }
  return self;
}
function _M0MPC15debug4Repr7integer(x) {
  return new _M0DTPC15debug4Repr7Integer(x);
}
function _M0MPC15debug4Repr6string(x) {
  return new _M0DTPC15debug4Repr9StringLit(x);
}
function _M0MPC15debug4Repr5array(children) {
  return new _M0DTPC15debug4Repr5Array(children);
}
function _M0MPC15debug4Repr7omitted() {
  return _M0DTPC15debug4Repr7Omitted__;
}
function _M0MPC15debug4Repr7shallow(self) {
  return _M0MPC15debug4Repr14with__children(self, []);
}
function _M0IPC15debug13ContentParensPB3Add3add(self, other) {
  return new _M0TPC15debug13ContentParens(self.size + other.size | 0, _M0IPC15array5ArrayPB3Add3addGsE(self.lines, other.lines));
}
function _M0FPC15debug14empty__content() {
  return new _M0TPC15debug7Content(0, [], false);
}
function _M0FPC15debug8verbatim(x) {
  return new _M0TPC15debug13ContentParens(1, [x]);
}
function _M0FPC15debug15content__parens(size, lines) {
  return new _M0TPC15debug13ContentParens(size, lines);
}
function _M0FPC15debug12leaf_2einner(x, needs_parens) {
  return new _M0TPC15debug7Content(1, [x], needs_parens);
}
function _M0FPC15debug11with__lines(r, f) {
  return new _M0TPC15debug13ContentParens(r.size, f(r.lines));
}
function _M0MPC15debug7Content20with__lines__content(r, f) {
  return new _M0TPC15debug7Content(r.size, f(r.lines), r.needs_parens);
}
function _M0FPC15debug15surround__lines(start, finish, lines) {
  if (lines.length === 0) {
    return [`${start}${finish}`];
  } else {
    if (lines.length === 1) {
      const _item = lines[0];
      return [`${start}${_item}${finish}`];
    } else {
      const _first = lines[0];
      const _last = lines[lines.length - 1 | 0];
      const _x = new _M0TPB9ArrayViewGsE(lines, 1, lines.length - 1 | 0);
      const _self = [];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, `${start}${_first}`);
      _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x));
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, `${_last}${finish}`);
      return _self;
    }
  }
}
function _M0FPC15debug8surround(start, finish, r) {
  return _M0FPC15debug11with__lines(r, (lines) => _M0FPC15debug15surround__lines(start, finish, lines));
}
function _M0MPC15debug7Content8no__wrap(c) {
  return new _M0TPC15debug13ContentParens(c.size, c.lines);
}
function _M0FPC15debug6parens(r) {
  return new _M0TPC15debug7Content(r.size, r.lines, true);
}
function _M0FPC15debug10no__parens(r) {
  return new _M0TPC15debug7Content(r.size, r.lines, false);
}
function _M0FPC15debug15compact__middle(middle) {
  const parts = [];
  const _bind$8 = middle.end - middle.start | 0;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const m = middle.buf[middle.start + _ | 0];
      const t = _M0MPC16string6String4trim(m, undefined);
      if (_M0IP016_24default__implPB2Eq10not__equalGRPC16string10StringViewE(t, _M0FPC15debug15compact__middleN6recordS1263)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(parts, t);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const joined0 = _M0MPC15array5Array4joinGRPC16string10StringViewE(parts, _M0FPC15debug15compact__middleN6recordS1264);
  const _bind$9 = _M0MPC16string6String13strip__suffix(joined0, _M0FPC15debug15compact__middleN6recordS1265);
  if (_bind$9 === undefined) {
    return new _M0TPC16string10StringView(joined0, 0, joined0.length);
  } else {
    const _Some = _bind$9;
    return _Some;
  }
}
function _M0FPC15debug14compact__lines(lines) {
  if (lines.length === 0) {
    return [];
  } else {
    if (lines.length === 1) {
      const _x = lines[0];
      return [_x];
    } else {
      const _first = lines[0];
      const _last = lines[lines.length - 1 | 0];
      const _bind$8 = lines.length - 1 | 0;
      const _x = new _M0TPB9ArrayViewGsE(lines, 1, _bind$8);
      if (_first === "[" && _last === "]" || _first === "{" && _last === "}") {
        const joined = _M0FPC15debug15compact__middle(_x);
        if (_first === "{") {
          const s1 = _M0MPC16option6Option10unwrap__orGsE(_M0MPC16string10StringView13strip__prefix(joined, _M0FPC15debug14compact__linesN6recordS1276), joined);
          const inner = _M0MPC16option6Option10unwrap__orGsE(_M0MPC16string10StringView13strip__suffix(s1, _M0FPC15debug14compact__linesN6recordS1277), s1);
          if (_M0IPC16string10StringViewPB2Eq5equal(inner, _M0FPC15debug14compact__linesN6recordS1278)) {
            return ["{}"];
          } else {
            const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(4);
            _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "{ ");
            _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, inner);
            _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " }");
            return [_M0MPB13StringBuilder10to__string(_string_builder)];
          }
        } else {
          const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(2);
          _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "[");
          _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, joined);
          _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "]");
          return [_M0MPB13StringBuilder10to__string(_string_builder)];
        }
      } else {
        if (_M0MPC16string6String11has__suffix(_first, _M0FPC15debug14compact__linesN6recordS1279) && _last === ")") {
          const joined = _M0FPC15debug15compact__middle(_x);
          const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(0);
          _M0MPB13StringBuilder13write__objectGsE(_string_builder, _first);
          _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, joined);
          _M0MPB13StringBuilder13write__objectGsE(_string_builder, _last);
          return [_M0MPB13StringBuilder10to__string(_string_builder)];
        } else {
          const parts = [new _M0TPC16string10StringView(_first, 0, _first.length)];
          const _bind$9 = _bind$8 - 1 | 0;
          let _tmp$6 = 0;
          while (true) {
            const _ = _tmp$6;
            if (_ < _bind$9) {
              const m = lines[1 + _ | 0];
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(parts, _M0MPC16string6String4trim(m, undefined));
              _tmp$6 = _ + 1 | 0;
              continue;
            } else {
              break;
            }
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(parts, _M0MPC16string6String4trim(_last, undefined));
          return [_M0MPC15array5Array4joinGRPC16string10StringViewE(parts, _M0FPC15debug14compact__linesN6recordS1280)];
        }
      }
    }
  }
}
function _M0MPC15debug7Content7compact(r) {
  return _M0MPC15debug7Content20with__lines__content(r, _M0FPC15debug14compact__lines);
}
function _M0FPC15debug6indent(prefix, r) {
  return _M0FPC15debug11with__lines(r, (lines) => _M0MPC15array5Array3mapGssE(lines, (line) => `${prefix}${line}`));
}
function _M0FPC15debug14indent__spaces(n, r) {
  return _M0FPC15debug6indent(_M0MPC16string6String6repeat(" ", n), r);
}
function _M0FPC15debug19bracket__seq__lines(open, close, indent_by, contents) {
  if (contents.length === 0) {
    return [`${open}${close}`];
  } else {
    if (contents.length === 1) {
      const _item = contents[0];
      if (_item.length > 1) {
        const lines = _M0FPC15debug14indent__spaces(indent_by, new _M0TPC15debug13ContentParens(0, _item)).lines;
        if (!_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(lines)) {
          const last_i = lines.length - 1 | 0;
          _M0MPC15array5Array3setGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(lines, last_i, `${_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(lines, last_i)},`);
        }
        const _self = [];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, open);
        _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(lines));
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, close);
        return _self;
      } else {
        const inner = _M0FPC15debug14compact__lines(_item);
        if (inner.length === 0) {
          return [`${open}${close}`];
        } else {
          if (inner.length === 1) {
            const _x = inner[0];
            if (open === "{" && close === "}") {
              const inner$2 = _M0MPC16string6String4trim(_x, undefined);
              if (_M0IPC16string10StringViewPB2Eq5equal(inner$2, _M0FPC15debug19bracket__seq__linesN6recordS1306)) {
                return ["{}"];
              } else {
                const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(4);
                _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "{ ");
                _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, inner$2);
                _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " }");
                return [_M0MPB13StringBuilder10to__string(_string_builder)];
              }
            } else {
              return [`${open}${_x}${close}`];
            }
          } else {
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, open);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(_M0FPC15debug14indent__spaces(indent_by, new _M0TPC15debug13ContentParens(0, _item)).lines));
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, close);
            return _self;
          }
        }
      }
    } else {
      const out = [open];
      const _bind$8 = contents.length;
      let _tmp$6 = 0;
      while (true) {
        const _ = _tmp$6;
        if (_ < _bind$8) {
          const item = contents[_];
          const item_lines = _M0MPC15array5Array6filterGsE(item, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
          if (item_lines.length === 0) {
          } else {
            if (item_lines.length === 1) {
              const _x = item_lines[0];
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_x},`);
            } else {
              const _first = item_lines[0];
              const _last = item_lines[item_lines.length - 1 | 0];
              const _x_end = item_lines.length - 1 | 0;
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_first}`);
              const _bind$9 = _x_end - 1 | 0;
              let _tmp$7 = 0;
              while (true) {
                const _$2 = _tmp$7;
                if (_$2 < _bind$9) {
                  const mid = item_lines[1 + _$2 | 0];
                  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${mid}`);
                  _tmp$7 = _$2 + 1 | 0;
                  continue;
                } else {
                  break;
                }
              }
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_last},`);
            }
          }
          _tmp$6 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, close);
      return out;
    }
  }
}
function _M0FPC15debug17comma__seq__lines(begin, end, contents) {
  if (begin === "[" && end === "]") {
    return _M0FPC15debug19bracket__seq__lines("[", "]", 2, contents);
  } else {
    if (begin === "{" && end === "}") {
      return _M0FPC15debug19bracket__seq__lines("{", "}", 2, contents);
    } else {
      if (begin === "" && end === "") {
        let lines;
        if (contents.length === 0) {
          lines = [`${begin}${end}`];
        } else {
          if (contents.length === 1) {
            const _item = contents[0];
            lines = _M0FPC15debug15surround__lines(begin, end, _item);
          } else {
            const _first = contents[0];
            const _last = contents[contents.length - 1 | 0];
            const _x_end = contents.length - 1 | 0;
            const space = _M0MPC16string6String6repeat(" ", begin.length);
            const middle_lines = [];
            const _bind$8 = _x_end - 1 | 0;
            let _tmp$6 = 0;
            while (true) {
              const _ = _tmp$6;
              if (_ < _bind$8) {
                const item = contents[1 + _ | 0];
                const _bind$9 = _M0FPC15debug15surround__lines(space, ",", item);
                _M0MPC15array5Array6appendGsE(middle_lines, new _M0TPB9ArrayViewGsE(_bind$9, 0, _bind$9.length));
                _tmp$6 = _ + 1 | 0;
                continue;
              } else {
                break;
              }
            }
            const _self = [];
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(_M0FPC15debug15surround__lines(begin, ",", _first)));
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(middle_lines));
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(_M0FPC15debug15surround__lines(space, end, _last)));
            lines = _self;
          }
        }
        return _M0MPC15array5Array6filterGsE(lines, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
      } else {
        if (contents.length === 0) {
          return [`${begin}${end}`];
        } else {
          if (contents.length === 1) {
            const _item = contents[0];
            const item_lines = _M0MPC15array5Array6filterGsE(_item, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
            if (item_lines.length === 0) {
              return [`${begin}${end}`];
            } else {
              if (item_lines.length === 1) {
                const _x = item_lines[0];
                return [`${begin}${_x}${end}`];
              } else {
                const _last_line = item_lines[item_lines.length - 1 | 0];
                const _x = new _M0TPB9ArrayViewGsE(item_lines, 0, item_lines.length - 1 | 0);
                const _self = [];
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, begin);
                _M0MPC15array5Array10push__iterGsE(_self, _M0MPB4Iter4iterGsE(_M0MPB4Iter3mapGssE(_M0MPC15array9ArrayView4iterGsE(_x), (line) => `${_M0MPC16string6String6repeat(" ", 2)}${line}`)));
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, `${_M0MPC16string6String6repeat(" ", 2)}${_last_line},`);
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, end);
                return _self;
              }
            }
          } else {
            const out = [begin];
            const _bind$8 = contents.length;
            let _tmp$6 = 0;
            while (true) {
              const _ = _tmp$6;
              if (_ < _bind$8) {
                const item = contents[_];
                const item_lines = _M0MPC15array5Array6filterGsE(item, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
                if (item_lines.length === 0) {
                } else {
                  if (item_lines.length === 1) {
                    const _x = item_lines[0];
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_x},`);
                  } else {
                    const _first = item_lines[0];
                    const _last = item_lines[item_lines.length - 1 | 0];
                    const _x_end = item_lines.length - 1 | 0;
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_first}`);
                    const _bind$9 = _x_end - 1 | 0;
                    let _tmp$7 = 0;
                    while (true) {
                      const _$2 = _tmp$7;
                      if (_$2 < _bind$9) {
                        const mid = item_lines[1 + _$2 | 0];
                        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", 2)}${mid}`);
                        _tmp$7 = _$2 + 1 | 0;
                        continue;
                      } else {
                        break;
                      }
                    }
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_last},`);
                  }
                }
                _tmp$6 = _ + 1 | 0;
                continue;
              } else {
                break;
              }
            }
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, end);
            return out;
          }
        }
      }
    }
  }
}
function _M0FPC15debug10comma__seq(begin, end, contents) {
  const _bind$8 = contents.length;
  let _tmp$6 = 0;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$6;
    const size = _tmp$7;
    if (_ < _bind$8) {
      const c = contents[_];
      _tmp$6 = _ + 1 | 0;
      _tmp$7 = size + c.size | 0;
      continue;
    } else {
      return new _M0TPC15debug7Content(size, _M0FPC15debug17comma__seq__lines(begin, end, _M0MPC15array5Array3mapGRPC15debug13ContentParensRPB5ArrayGsEE(contents, (c) => c.lines)), false);
    }
  }
}
function _M0FPC15debug14print__content(r) {
  return _M0MPC15array5Array4joinGsE(r.lines, _M0FPC15debug14print__contentN6recordS1384);
}
function _M0FPC15debug14with__resizing(_root_size, threshold, rendered_children) {
  if (threshold <= 0) {
    return rendered_children;
  } else {
    const compacted = _M0MPC15debug7Content7compact(rendered_children);
    return _M0MPC15array5Array3allGsE(compacted.lines, (line) => line.length <= threshold) ? compacted : rendered_children;
  }
}
function _M0MPC15debug4Repr17info__adds__depth(info) {
  let _tmp$6;
  switch (info.$tag) {
    case 12: {
      _tmp$6 = true;
      break;
    }
    case 13: {
      _tmp$6 = true;
      break;
    }
    case 16: {
      _tmp$6 = true;
      break;
    }
    default: {
      _tmp$6 = false;
    }
  }
  return !_tmp$6;
}
function _M0MPC15debug4Repr19prune__info_2einnerN2goS1392(replacement, d, node) {
  const children = _M0MPC15debug4Repr8children(node);
  if (d <= 0) {
    return _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children) ? node : !_M0MPC15debug4Repr17info__adds__depth(node) ? _M0MPC15debug4Repr14with__children(node, _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(children, (child) => _M0MPC15debug4Repr19prune__info_2einnerN2goS1392(replacement, d, child))) : replacement;
  } else {
    if (_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children)) {
      return node;
    } else {
      const next_depth = _M0MPC15debug4Repr17info__adds__depth(node) ? d - 1 | 0 : d;
      return _M0MPC15debug4Repr14with__children(node, _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(children, (child) => _M0MPC15debug4Repr19prune__info_2einnerN2goS1392(replacement, next_depth, child)));
    }
  }
}
function _M0MPC15debug4Repr19prune__info_2einner(self, replacement, max_depth) {
  if (max_depth === undefined) {
    return self;
  } else {
    const _Some = max_depth;
    const _depth = _Some;
    return _M0MPC15debug4Repr19prune__info_2einnerN2goS1392(replacement, _M0MPC13int3Int3max(1, _depth), self);
  }
}
function _M0MPC15debug4Repr11prune__info(self, replacement$46$opt, max_depth) {
  let replacement;
  if (replacement$46$opt === undefined) {
    replacement = _M0MPC15debug4Repr7omitted();
  } else {
    const _Some = replacement$46$opt;
    replacement = _Some;
  }
  return _M0MPC15debug4Repr19prune__info_2einner(self, replacement, max_depth);
}
function _M0FPC15debug10info__size(info) {
  switch (info.$tag) {
    case 0: {
      return 1;
    }
    case 1: {
      return 1;
    }
    case 2: {
      return 1;
    }
    case 3: {
      return 1;
    }
    case 4: {
      return 1;
    }
    case 5: {
      return 1;
    }
    case 6: {
      const _StringLit = info;
      const _s = _StringLit._0;
      return _s.length <= 15 ? 1 : 2;
    }
    case 7: {
      return 1;
    }
    case 8: {
      return 1;
    }
    case 9: {
      return 2;
    }
    case 12: {
      const _RecordField = info;
      const _name = _RecordField._0;
      return _name.length <= 15 ? 0 : 1;
    }
    case 13: {
      const _EnumLabeledArg = info;
      const _name$2 = _EnumLabeledArg._0;
      return _name$2.length <= 15 ? 0 : 1;
    }
    case 10: {
      const _Enum = info;
      const _name$3 = _Enum._0;
      return _name$3.length <= 15 ? 1 : 2;
    }
    case 14: {
      const _Opaque = info;
      const _name$4 = _Opaque._0;
      return _name$4.length <= 15 ? 1 : 2;
    }
    case 15: {
      const _Literal = info;
      const _s$2 = _Literal._0;
      return _s$2.length <= 15 ? 1 : 2;
    }
    case 11: {
      return 2;
    }
    case 16: {
      return 0;
    }
    default: {
      return 0;
    }
  }
}
function _M0FPC15debug17is__unquoted__key(key) {
  let rest;
  _L: {
    if (key.length >= 1) {
      const _x = key.charCodeAt(0);
      if (_x >= 97 && _x <= 122) {
        const _x$2 = new _M0TPC16string10StringView(key, 1, key.length);
        rest = _x$2;
        break _L;
      } else {
        if (_x === 95) {
          const _x$2 = new _M0TPC16string10StringView(key, 1, key.length);
          rest = _x$2;
          break _L;
        } else {
          return false;
        }
      }
    } else {
      return false;
    }
  }
  return _M0MPC16string10StringView3all(rest, (c) => c >= 97 && c <= 122 ? true : c >= 65 && c <= 90 ? true : c >= 48 && c <= 57 ? true : c === 95);
}
function _M0FPC15debug20pretty__print__label(name) {
  return _M0FPC15debug17is__unquoted__key(name) ? name : _M0MPC16string6String14escape_2einner(name, true);
}
function _M0MPC15debug4Repr13pretty__print(self, children) {
  switch (self.$tag) {
    case 0: {
      return _M0FPC15debug10comma__seq("(", ")", []);
    }
    case 1: {
      const _Integer = self;
      const _s = _Integer._0;
      let _tmp$6;
      if (_s.length >= 1) {
        const _x = _s.charCodeAt(0);
        if (_x === 45) {
          _tmp$6 = 1;
        } else {
          _tmp$6 = 0;
        }
      } else {
        _tmp$6 = 0;
      }
      return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$6, [_s]));
    }
    case 2: {
      const _DoubleLit = self;
      const _x = _DoubleLit._0;
      const needs_parens = 1 / _x < 0;
      return _M0FPC15debug12leaf_2einner(String(_x), needs_parens);
    }
    case 3: {
      const _FloatLit = self;
      const _x$2 = _FloatLit._0;
      const needs_parens$2 = Math.fround(_M0MPC15float5Float5Float(Math.fround(1)) / _x$2) < _M0MPC15float5Float5Float(Math.fround(0));
      return _M0FPC15debug12leaf_2einner(_M0IPC15float5FloatPB4Show10to__string(_x$2), needs_parens$2);
    }
    case 4: {
      const _BoolLit = self;
      const _x$3 = _BoolLit._0;
      return _M0FPC15debug12leaf_2einner(_M0IPC14bool4BoolPB4Show10to__string(_x$3), false);
    }
    case 5: {
      const _CharLit = self;
      const _x$4 = _CharLit._0;
      return _M0FPC15debug12leaf_2einner(_M0MPC14char4Char14escape_2einner(_x$4, true), false);
    }
    case 6: {
      const _StringLit = self;
      const _x$5 = _StringLit._0;
      return _M0FPC15debug10no__parens(_M0FPC15debug8verbatim(_M0MPC16string6String14escape_2einner(_x$5, true)));
    }
    case 7: {
      return _M0FPC15debug10comma__seq("(", ")", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x)));
    }
    case 10: {
      const _Enum = self;
      const _name = _Enum._0;
      return children.length === 0 ? _M0FPC15debug10no__parens(_M0FPC15debug8verbatim(_name)) : _name === "Tuple" ? _M0FPC15debug10comma__seq("(", ")", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x))) : _M0FPC15debug10comma__seq(`${_name}(`, ")", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x)));
    }
    case 8: {
      return _M0FPC15debug10comma__seq("[", "]", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x)));
    }
    case 9: {
      return _M0FPC15debug10comma__seq("{", "}", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x)));
    }
    case 14: {
      const _Opaque = self;
      const _name$2 = _Opaque._0;
      if (_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children)) {
        return _M0FPC15debug10no__parens(_M0FPC15debug8surround("<", ">", _M0FPC15debug8verbatim(_name$2)));
      } else {
        const body = _M0IPC15debug13ContentParensPB3Add3add(_M0FPC15debug8verbatim(`${_name$2}:`), _M0FPC15debug6indent("  ", _M0MPC15debug7Content8no__wrap(_M0FPC15debug10comma__seq("", "", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x))))));
        return _M0FPC15debug10no__parens(_M0FPC15debug8surround("<", ">", body));
      }
    }
    case 15: {
      const _Literal = self;
      const _str = _Literal._0;
      return _M0FPC15debug10no__parens(_M0FPC15debug8verbatim(_str));
    }
    case 11: {
      return _M0FPC15debug10comma__seq("{", "}", _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(children, (x) => _M0MPC15debug7Content8no__wrap(x)));
    }
    case 16: {
      if (children.length === 2) {
        const _key = children[0];
        const _val = children[1];
        const k = _M0MPC15debug7Content8no__wrap(_key);
        const v = _M0MPC15debug7Content8no__wrap(_val);
        const _bind$8 = v.lines;
        if (_bind$8.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$8.length === 1) {
            const _one = _bind$8[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens((1 + k.size | 0) + v.size | 0, [`${_M0FPC15debug14print__content(_M0FPC15debug8surround("", ": ", k))}${_one}`]));
          } else {
            const _first = _bind$8[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$8, 1, _bind$8.length);
            const head = `${_M0FPC15debug14print__content(_M0FPC15debug8surround("", ": ", k))}${_first}`;
            const _tmp$7 = (1 + k.size | 0) + v.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, head);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$7, _self));
          }
        }
      } else {
        return _M0FPC15debug14empty__content();
      }
    }
    case 13: {
      const _EnumLabeledArg = self;
      const _name$3 = _EnumLabeledArg._0;
      if (children.length === 1) {
        const _val = children[0];
        const _bind$8 = _val.lines;
        if (_bind$8.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$8.length === 1) {
            const _first = _bind$8[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(1 + _val.size | 0, [`${_name$3}=${_first}`]));
          } else {
            const _first = _bind$8[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$8, 1, _bind$8.length);
            const _tmp$7 = 1 + _val.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, `${_name$3}=${_first}`);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$7, _self));
          }
        }
      } else {
        return _M0FPC15debug14empty__content();
      }
    }
    case 12: {
      const _RecordField = self;
      const _name$4 = _RecordField._0;
      if (children.length === 1) {
        const _val = children[0];
        const label = _M0FPC15debug20pretty__print__label(_name$4);
        const v = _M0MPC15debug7Content8no__wrap(_val);
        const _bind$8 = v.lines;
        if (_bind$8.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$8.length === 1) {
            const _one = _bind$8[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(1 + v.size | 0, [`${label}: ${_one}`]));
          } else {
            const _first = _bind$8[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$8, 1, _bind$8.length);
            const _tmp$7 = 1 + v.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(_self, `${label}: ${_first}`);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$7, _self));
          }
        }
      } else {
        return _M0FPC15debug14empty__content();
      }
    }
    default: {
      return _M0FPC15debug6parens(_M0FPC15debug8verbatim("..."));
    }
  }
}
function _M0MPC15debug4Repr12render__repr(self, threshold) {
  const label = _M0MPC15debug4Repr7shallow(self);
  const children = _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug7ContentE(_M0MPC15debug4Repr8children(self), (child) => _M0MPC15debug4Repr12render__repr(child, threshold));
  return _M0FPC15debug14with__resizing(_M0FPC15debug10info__size(label), threshold, _M0MPC15debug4Repr13pretty__print(label, children));
}
function _M0FPC15debug6render(r, max_depth) {
  const max_depth$2 = max_depth === undefined ? _M0FPC15debug6renderN6constrS1495 : max_depth;
  const info = _M0MPC15debug4Repr11prune__info(r, undefined, max_depth$2);
  return _M0FPC15debug14print__content(_M0MPC15debug7Content8no__wrap(_M0MPC15debug4Repr12render__repr(info, 70)));
}
function _M0FPC15debug11double__abs(x) {
  return x < 0 ? -x : x;
}
function _M0FPC15debug11double__max(x, y) {
  return x > y ? x : y;
}
function _M0FPC15debug15relative__error(x, y) {
  if (x === y) {
    return 0;
  } else {
    const denom = _M0FPC15debug11double__max(_M0FPC15debug11double__abs(x), _M0FPC15debug11double__abs(y));
    return denom === 0 ? _M0FPC15debug11double__abs(x - y) : _M0FPC15debug11double__abs(x - y) / denom;
  }
}
function _M0FPC15debug16info__approx__eq(max_relative_error, x, y) {
  switch (x.$tag) {
    case 0: {
      if (y.$tag === 0) {
        return true;
      } else {
        return false;
      }
    }
    case 1: {
      const _Integer = x;
      const _x1 = _Integer._0;
      if (y.$tag === 1) {
        const _Integer$2 = y;
        const _y1 = _Integer$2._0;
        return _x1 === _y1;
      } else {
        return false;
      }
    }
    case 2: {
      const _DoubleLit = x;
      const _x1$2 = _DoubleLit._0;
      if (y.$tag === 2) {
        const _DoubleLit$2 = y;
        const _y1 = _DoubleLit$2._0;
        return _M0FPC15debug15relative__error(_x1$2, _y1) <= max_relative_error;
      } else {
        return false;
      }
    }
    case 3: {
      const _FloatLit = x;
      const _x1$3 = _FloatLit._0;
      if (y.$tag === 3) {
        const _FloatLit$2 = y;
        const _y1 = _FloatLit$2._0;
        return _x1$3 === _y1;
      } else {
        return false;
      }
    }
    case 4: {
      const _BoolLit = x;
      const _x1$4 = _BoolLit._0;
      if (y.$tag === 4) {
        const _BoolLit$2 = y;
        const _y1 = _BoolLit$2._0;
        return _x1$4 === _y1;
      } else {
        return false;
      }
    }
    case 5: {
      const _CharLit = x;
      const _x1$5 = _CharLit._0;
      if (y.$tag === 5) {
        const _CharLit$2 = y;
        const _y1 = _CharLit$2._0;
        return _x1$5 === _y1;
      } else {
        return false;
      }
    }
    case 6: {
      const _StringLit = x;
      const _x1$6 = _StringLit._0;
      if (y.$tag === 6) {
        const _StringLit$2 = y;
        const _y1 = _StringLit$2._0;
        return _x1$6 === _y1;
      } else {
        return false;
      }
    }
    case 7: {
      if (y.$tag === 7) {
        return true;
      } else {
        return false;
      }
    }
    case 8: {
      if (y.$tag === 8) {
        return true;
      } else {
        return false;
      }
    }
    case 9: {
      if (y.$tag === 9) {
        return true;
      } else {
        return false;
      }
    }
    case 10: {
      const _Enum = x;
      const _n1 = _Enum._0;
      if (y.$tag === 10) {
        const _Enum$2 = y;
        const _n2 = _Enum$2._0;
        return _n1 === _n2;
      } else {
        return false;
      }
    }
    case 11: {
      if (y.$tag === 11) {
        return true;
      } else {
        return false;
      }
    }
    case 12: {
      const _RecordField = x;
      const _n1$2 = _RecordField._0;
      if (y.$tag === 12) {
        const _RecordField$2 = y;
        const _n2 = _RecordField$2._0;
        return _n1$2 === _n2;
      } else {
        return false;
      }
    }
    case 13: {
      const _EnumLabeledArg = x;
      const _n1$3 = _EnumLabeledArg._0;
      if (y.$tag === 13) {
        const _EnumLabeledArg$2 = y;
        const _n2 = _EnumLabeledArg$2._0;
        return _n1$3 === _n2;
      } else {
        return false;
      }
    }
    case 14: {
      const _Opaque = x;
      const _n1$4 = _Opaque._0;
      if (y.$tag === 14) {
        const _Opaque$2 = y;
        const _n2 = _Opaque$2._0;
        return _n1$4 === _n2;
      } else {
        return false;
      }
    }
    case 15: {
      const _Literal = x;
      const _x1$7 = _Literal._0;
      if (y.$tag === 15) {
        const _Literal$2 = y;
        const _y1 = _Literal$2._0;
        return _x1$7 === _y1;
      } else {
        return false;
      }
    }
    case 16: {
      if (y.$tag === 16) {
        return true;
      } else {
        return false;
      }
    }
    default: {
      if (y.$tag === 17) {
        return true;
      } else {
        return false;
      }
    }
  }
}
function _M0FPC15debug21info__is__unimportant(info) {
  switch (info.$tag) {
    case 16: {
      return true;
    }
    case 7: {
      return true;
    }
    case 8: {
      return true;
    }
    case 9: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0FPC15debug16diff__info__withN2goS1554(max_relative_error, left_node, right_node) {
  if (_M0FPC15debug16info__approx__eq(max_relative_error, left_node, right_node)) {
    const xs = _M0MPC15debug4Repr8children(left_node);
    const ys = _M0MPC15debug4Repr8children(right_node);
    const xlen = xs.length;
    const ylen = ys.length;
    const min_len = xlen < ylen ? xlen : ylen;
    const children = [];
    let _tmp$6 = 0;
    while (true) {
      const i = _tmp$6;
      if (i < min_len) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(children, _M0FPC15debug16diff__info__withN2goS1554(max_relative_error, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(xs, i), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ys, i)));
        _tmp$6 = i + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    const _bind$8 = _M0MPC15array5Array21clamped__view_2einnerGRPC15debug4ReprE(xs, min_len, undefined);
    const _bind$9 = _bind$8.end - _bind$8.start | 0;
    let _tmp$7 = 0;
    while (true) {
      const _ = _tmp$7;
      if (_ < _bind$9) {
        const t = _bind$8.buf[_bind$8.start + _ | 0];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(children, new _M0DTPC15debug9ReprDelta6Extra1(t));
        _tmp$7 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    const _bind$10 = _M0MPC15array5Array21clamped__view_2einnerGRPC15debug4ReprE(ys, min_len, undefined);
    const _bind$11 = _bind$10.end - _bind$10.start | 0;
    let _tmp$8 = 0;
    while (true) {
      const _ = _tmp$8;
      if (_ < _bind$11) {
        const t = _bind$10.buf[_bind$10.start + _ | 0];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(children, new _M0DTPC15debug9ReprDelta6Extra2(t));
        _tmp$8 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    return _M0FPC15debug21info__is__unimportant(left_node) && (!_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children) && _M0MPC15array5Array3allGRPC15debug9ReprDeltaE(children, (d) => {
      let _tmp$9;
      if (d.$tag === 0) {
        _tmp$9 = true;
      } else {
        _tmp$9 = false;
      }
      return !_tmp$9;
    })) ? new _M0DTPC15debug9ReprDelta9Different(left_node, right_node) : new _M0DTPC15debug9ReprDelta4Same(_M0MPC15debug4Repr7shallow(left_node), children);
  } else {
    return new _M0DTPC15debug9ReprDelta9Different(left_node, right_node);
  }
}
function _M0FPC15debug16diff__info__with(left, right, max_relative_error) {
  return _M0FPC15debug16diff__info__withN2goS1554(max_relative_error, left, right);
}
function _M0FPC15debug18diff__repr_2einner(x, y, max_relative_error) {
  return _M0FPC15debug16diff__info__with(x, y, max_relative_error);
}
function _M0FPC15debug10diff__repr(x, y, max_relative_error$46$opt) {
  let max_relative_error;
  if (max_relative_error$46$opt.$tag === 1) {
    const _Some = max_relative_error$46$opt;
    max_relative_error = _Some._0;
  } else {
    max_relative_error = 1e-12;
  }
  return _M0FPC15debug18diff__repr_2einner(x, y, max_relative_error);
}
function _M0FPC15debug12prune__deltaN2goS1588(d, node) {
  if (d <= 0) {
    _L: {
      switch (node.$tag) {
        case 0: {
          const _Same = node;
          const _label = _Same._0;
          const _children = _Same._1;
          return _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(_children) ? node : !_M0MPC15debug4Repr17info__adds__depth(_label) ? new _M0DTPC15debug9ReprDelta4Same(_label, _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(_children, (child) => _M0FPC15debug12prune__deltaN2goS1588(d, child))) : new _M0DTPC15debug9ReprDelta4Same(_M0MPC15debug4Repr7omitted(), []);
        }
        case 1: {
          break _L;
        }
        case 2: {
          break _L;
        }
        default: {
          break _L;
        }
      }
    }
    return new _M0DTPC15debug9ReprDelta4Same(_M0MPC15debug4Repr7omitted(), []);
  } else {
    switch (node.$tag) {
      case 0: {
        const _Same = node;
        const _label = _Same._0;
        const _children = _Same._1;
        const next_depth = _M0MPC15debug4Repr17info__adds__depth(_label) ? d - 1 | 0 : d;
        return new _M0DTPC15debug9ReprDelta4Same(_label, _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(_children, (child) => _M0FPC15debug12prune__deltaN2goS1588(next_depth, child)));
      }
      case 1: {
        const _Different = node;
        const _left = _Different._0;
        const _right = _Different._1;
        return new _M0DTPC15debug9ReprDelta9Different(_M0MPC15debug4Repr11prune__info(_left, undefined, d), _M0MPC15debug4Repr11prune__info(_right, undefined, d));
      }
      case 2: {
        const _Extra1 = node;
        const _x = _Extra1._0;
        return new _M0DTPC15debug9ReprDelta6Extra1(_M0MPC15debug4Repr11prune__info(_x, undefined, d));
      }
      default: {
        const _Extra2 = node;
        const _x$2 = _Extra2._0;
        return new _M0DTPC15debug9ReprDelta6Extra2(_M0MPC15debug4Repr11prune__info(_x$2, undefined, d));
      }
    }
  }
}
function _M0FPC15debug12prune__delta(max_depth, delta) {
  if (max_depth === undefined) {
    return delta;
  } else {
    const _Some = max_depth;
    const _depth = _Some;
    return _M0FPC15debug12prune__deltaN2goS1588(_M0MPC13int3Int3max(1, _depth), delta);
  }
}
function _M0FPC15debug17delta__root__size(delta) {
  if (delta.$tag === 0) {
    const _Same = delta;
    const _label = _Same._0;
    return _M0FPC15debug10info__size(_label);
  } else {
    return 0;
  }
}
function _M0FPC15debug11mark__added(use_ansi, x) {
  return use_ansi ? _M0FPC15debug8surround("\u001b[32m+", "\u001b[0m", x) : _M0FPC15debug8surround("+", "", x);
}
function _M0FPC15debug13mark__removed(use_ansi, x) {
  return use_ansi ? _M0FPC15debug8surround("\u001b[31m-", "\u001b[0m", x) : _M0FPC15debug8surround("-", "", x);
}
function _M0FPC15debug13render__delta(threshold, use_ansi, delta) {
  switch (delta.$tag) {
    case 0: {
      const _Same = delta;
      const _label = _Same._0;
      const _children_delta = _Same._1;
      const children = _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug7ContentE(_children_delta, (child) => _M0FPC15debug13render__delta(threshold, use_ansi, child));
      return _M0FPC15debug14with__resizing(_M0FPC15debug17delta__root__size(delta), threshold, _M0MPC15debug4Repr13pretty__print(_label, children));
    }
    case 1: {
      const _Different = delta;
      const _left = _Different._0;
      const _right = _Different._1;
      const children$2 = [_M0MPC15debug4Repr12render__repr(_left, threshold), _M0MPC15debug4Repr12render__repr(_right, threshold)];
      let _tmp$6;
      if (children$2.length === 2) {
        const _left$2 = children$2[0];
        const _right$2 = children$2[1];
        _tmp$6 = _M0FPC15debug10no__parens(_M0IPC15debug13ContentParensPB3Add3add(_M0FPC15debug13mark__removed(use_ansi, _M0MPC15debug7Content8no__wrap(_left$2)), _M0FPC15debug11mark__added(use_ansi, _M0MPC15debug7Content8no__wrap(_right$2))));
      } else {
        _tmp$6 = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp$6);
    }
    case 2: {
      const _Extra1 = delta;
      const _x = _Extra1._0;
      const children$3 = [_M0MPC15debug4Repr12render__repr(_x, threshold)];
      let _tmp$7;
      if (children$3.length === 1) {
        const _x$2 = children$3[0];
        _tmp$7 = _M0FPC15debug10no__parens(_M0FPC15debug13mark__removed(use_ansi, _M0MPC15debug7Content8no__wrap(_x$2)));
      } else {
        _tmp$7 = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp$7);
    }
    default: {
      const _Extra2 = delta;
      const _x$2 = _Extra2._0;
      const children$4 = [_M0MPC15debug4Repr12render__repr(_x$2, threshold)];
      let _tmp$8;
      if (children$4.length === 1) {
        const _x$3 = children$4[0];
        _tmp$8 = _M0FPC15debug10no__parens(_M0FPC15debug11mark__added(use_ansi, _M0MPC15debug7Content8no__wrap(_x$3)));
      } else {
        _tmp$8 = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp$8);
    }
  }
}
function _M0FPC15debug28pretty__print__delta_2einner(d, max_depth, compact_threshold, use_ansi) {
  const max_depth$2 = max_depth === undefined ? _M0FPC15debug28pretty__print__delta_2einnerN6constrS1641 : max_depth;
  const delta = _M0FPC15debug12prune__delta(max_depth$2, d);
  return _M0FPC15debug14print__content(_M0MPC15debug7Content8no__wrap(_M0FPC15debug13render__delta(compact_threshold, use_ansi, delta)));
}
function _M0FPC15debug20pretty__print__delta(d, max_depth, compact_threshold$46$opt, use_ansi$46$opt) {
  let compact_threshold;
  if (compact_threshold$46$opt === undefined) {
    compact_threshold = 70;
  } else {
    const _Some = compact_threshold$46$opt;
    compact_threshold = _Some;
  }
  const use_ansi = use_ansi$46$opt === -1 ? true : use_ansi$46$opt;
  return _M0FPC15debug28pretty__print__delta_2einner(d, max_depth, compact_threshold, use_ansi);
}
function _M0IPC13int3IntPC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr7integer(_M0MPC13int3Int18to__string_2einner(self, 10));
}
function _M0IPC15int645Int64PC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr7integer(_M0MPC15int645Int6418to__string_2einner(self, 10));
}
function _M0IPC14byte4BytePC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr7literal(`0x${_M0MPC14byte4Byte7to__hex(self)}`);
}
function _M0IPC16string6StringPC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr6string(self);
}
function _M0IPC15bytes5BytesPC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr8opaque__("Bytes", _M0MPC15debug4Repr5array(_M0MPC15array5Array3mapGyRPC15debug4ReprE(_M0MPC15bytes5Bytes9to__array(self), (x) => _M0MPC15debug4Repr4ReprGyE(x))));
}
function _M0FPC15debug10assert__eqGiE(a, b, msg, loc) {
  if (a !== b) {
    let fail_msg;
    if (msg === undefined) {
      const repr_a = _M0MPC15debug4Repr4ReprGiE(a);
      const repr_b = _M0MPC15debug4Repr4ReprGiE(b);
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1662GiE);
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(13);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_a, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " != ");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_b, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`\ndiff:\n");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, diff);
      fail_msg = _M0MPB13StringBuilder10to__string(_string_builder);
    } else {
      const _Some = msg;
      fail_msg = _Some;
    }
    return _M0FPB4failGuE(new _M0TPC16string10StringView(fail_msg, 0, fail_msg.length), loc);
  } else {
    return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
  }
}
function _M0FPC15debug10assert__eqGzE(a, b, msg, loc) {
  if (_M0IP016_24default__implPB2Eq10not__equalGzE(a, b)) {
    let fail_msg;
    if (msg === undefined) {
      const repr_a = _M0MPC15debug4Repr4ReprGzE(a);
      const repr_b = _M0MPC15debug4Repr4ReprGzE(b);
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1673GzE);
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(13);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_a, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " != ");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_b, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`\ndiff:\n");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, diff);
      fail_msg = _M0MPB13StringBuilder10to__string(_string_builder);
    } else {
      const _Some = msg;
      fail_msg = _Some;
    }
    return _M0FPB4failGuE(new _M0TPC16string10StringView(fail_msg, 0, fail_msg.length), loc);
  } else {
    return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
  }
}
function _M0FPC15debug10assert__eqGsE(a, b, msg, loc) {
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(a, b)) {
    let fail_msg;
    if (msg === undefined) {
      const repr_a = _M0MPC15debug4Repr4ReprGsE(a);
      const repr_b = _M0MPC15debug4Repr4ReprGsE(b);
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1684GsE);
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(13);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_a, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " != ");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_b, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`\ndiff:\n");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, diff);
      fail_msg = _M0MPB13StringBuilder10to__string(_string_builder);
    } else {
      const _Some = msg;
      fail_msg = _Some;
    }
    return _M0FPB4failGuE(new _M0TPC16string10StringView(fail_msg, 0, fail_msg.length), loc);
  } else {
    return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
  }
}
function _M0FPC15debug10assert__eqGlE(a, b, msg, loc) {
  if (BigInt.asUintN(64, a) !== BigInt.asUintN(64, b)) {
    let fail_msg;
    if (msg === undefined) {
      const repr_a = _M0MPC15debug4Repr4ReprGlE(a);
      const repr_b = _M0MPC15debug4Repr4ReprGlE(b);
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1695GlE);
      const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(13);
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_a, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, " != ");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, _M0FPC15debug6render(repr_b, undefined));
      _M0IPB13StringBuilderPB6Logger13write__string(_string_builder, "`\ndiff:\n");
      _M0MPB13StringBuilder13write__objectGsE(_string_builder, diff);
      fail_msg = _M0MPB13StringBuilder10to__string(_string_builder);
    } else {
      const _Some = msg;
      fail_msg = _Some;
    }
    return _M0FPB4failGuE(new _M0TPC16string10StringView(fail_msg, 0, fail_msg.length), loc);
  } else {
    return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
  }
}
function _M0FPC28encoding4utf814encode_2einner(str, bom) {
  return _M0FPC28encoding4utf816encode__utf8__js(_M0MPC16string10StringView4data(str), _M0MPC16string10StringView13start__offset(str), str.end - str.start | 0, bom);
}
function _M0FPC28encoding4utf821utf8__find__malformed(src, src_offset, src_length) {
  const view = _M0MPC15bytes5Bytes21clamped__view_2einner(src, src_offset, src_offset + src_length | 0);
  let _tmp$6 = view;
  while (true) {
    const bytes = _tmp$6;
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
                                  _tmp$6 = _x$9;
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
            _tmp$6 = rest$4;
            continue;
          }
          _tmp$6 = rest$3;
          continue;
        }
        _tmp$6 = rest$2;
        continue;
      }
      _tmp$6 = rest;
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
      const _tmp$6 = self.buffer;
      const _tmp$7 = self.buffered;
      const _tmp$8 = i.val;
      _M0MPC15array5Array3setGyE(_tmp$6, _tmp$7, _tmp$8 >>> 0 < data.length ? data[_tmp$8] : $oob());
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
  const _bind$8 = _M0MPC15bytes5Bytes9to__array(data);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      const v = b;
      if (16 === 0) {
        $panic();
      }
      _M0IPB13StringBuilderPB6Logger11write__char(out, _M0MPC15array5Array2atGcE(chars, v / 16 | 0));
      if (16 === 0) {
        $panic();
      }
      _M0IPB13StringBuilderPB6Logger11write__char(out, _M0MPC15array5Array2atGcE(chars, v % 16 | 0));
      _tmp$6 = _ + 1 | 0;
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
function _M0MP411zhanshishan9liwenfuel3src4cert11Certificate9to__bytes(self) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "{\"emit\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.emit);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"erased_sha256\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.erased_sha256);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"max_segment_cost\":");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, _M0MPC15int645Int6418to__string_2einner(self.max_segment_cost, 10));
  _M0IPB13StringBuilderPB6Logger13write__string(buf, ",\"orig_sha256\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.orig_sha256);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"policy\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.policy);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"rule_id\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.rule_id);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"spec\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.spec);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\",\"start_fuel\":");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, _M0MPC15int645Int6418to__string_2einner(self.start_fuel, 10));
  _M0IPB13StringBuilderPB6Logger13write__string(buf, ",\"tool\":\"");
  _M0IPB13StringBuilderPB6Logger13write__string(buf, self.tool);
  _M0IPB13StringBuilderPB6Logger13write__string(buf, "\"}");
  const _bind$8 = _M0MPB13StringBuilder10to__string(buf);
  return _M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView(_bind$8, 0, _bind$8.length), false);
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
          const _tmp$6 = i.val + k.val | 0;
          const _tmp$7 = _tmp$6 >>> 0 < s.length ? s.charCodeAt(_tmp$6) : $oob();
          const _tmp$8 = k.val;
          if (_M0IPC16uint166UInt16PB2Eq10not__equal(_tmp$7, _tmp$8 >>> 0 < needle.length ? needle.charCodeAt(_tmp$8) : $oob())) {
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
    const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4cert9find__sub(s, needle);
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
      const _start = _Some;
      start = _start;
      break _L;
    }
  }
  const from = new _M0TPB8MutLocalGiE(start + needle.length | 0);
  const v = new _M0TPB8MutLocalGlE(0n);
  const neg = new _M0TPB8MutLocalGbE(false);
  let _tmp$6;
  if (from.val < s.length) {
    const _tmp$7 = from.val;
    _tmp$6 = (_tmp$7 >>> 0 < s.length ? s.charCodeAt(_tmp$7) : $oob()) === 45;
  } else {
    _tmp$6 = false;
  }
  if (_tmp$6) {
    neg.val = true;
    from.val = from.val + 1 | 0;
  }
  const any = new _M0TPB8MutLocalGbE(false);
  while (true) {
    if (from.val < s.length) {
      const _tmp$7 = from.val;
      const c = _tmp$7 >>> 0 < s.length ? s.charCodeAt(_tmp$7) : $oob();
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
      const _tmp$6 = i.val;
      if (_M0IPC16uint166UInt16PB2Eq5equal(_tmp$6 >>> 0 < s.length ? s.charCodeAt(_tmp$6) : $oob(), want)) {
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
    const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4cert9find__sub(s, needle);
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
      const _start = _Some;
      start = _start;
      break _L;
    }
  }
  const from = start + needle.length | 0;
  let end;
  _L$2: {
    const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4cert10find__char(s, from, 34);
    if (_bind$8 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$8;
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
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("unreachable", 0, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("nop", 1, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("block", 2, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("loop", 3, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("if", 4, 1, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("else", 5, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("end", 11, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br", 12, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_if", 13, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_table", 14, 4, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return", 15, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call", 16, 2, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call_indirect", 17, 15, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call", 18, 2, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call_indirect", 19, 15, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("drop", 26, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("select", 27, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.get", 32, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.set", 33, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.tee", 34, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.get", 35, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.set", 36, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.get", 37, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.set", 38, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load", 40, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load", 41, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.load", 42, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.load", 43, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_s", 44, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_u", 45, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_s", 46, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_u", 47, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_s", 48, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_u", 49, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_s", 50, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_u", 51, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_s", 52, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_u", 53, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store", 54, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store", 55, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.store", 56, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.store", 57, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store8", 58, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store16", 59, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store8", 60, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store16", 61, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store32", 62, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.size", 63, 10, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.grow", 64, 10, 0, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.const", 65, 5, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.const", 66, 6, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.const", 67, 7, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.const", 68, 8, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eqz", 69, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eq", 70, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ne", 71, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_s", 72, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_u", 73, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_s", 74, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_u", 75, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_s", 76, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_u", 77, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_s", 78, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_u", 79, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eqz", 80, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eq", 81, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ne", 82, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_s", 83, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_u", 84, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_s", 85, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_u", 86, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_s", 87, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_u", 88, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_s", 89, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_u", 90, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.eq", 91, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ne", 92, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.lt", 93, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.gt", 94, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.le", 95, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ge", 96, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.eq", 97, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ne", 98, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.lt", 99, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.gt", 100, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.le", 101, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ge", 102, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.clz", 103, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ctz", 104, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.popcnt", 105, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.add", 106, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.sub", 107, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.mul", 108, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_s", 109, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_u", 110, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_s", 111, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_u", 112, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.and", 113, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.or", 114, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.xor", 115, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shl", 116, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_s", 117, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_u", 118, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotl", 119, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotr", 120, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.clz", 121, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ctz", 122, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.popcnt", 123, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.add", 124, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.sub", 125, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.mul", 126, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_s", 127, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_u", 128, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_s", 129, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_u", 130, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.and", 131, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.or", 132, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.xor", 133, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shl", 134, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_s", 135, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_u", 136, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotl", 137, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotr", 138, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.abs", 139, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.neg", 140, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ceil", 141, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.floor", 142, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.trunc", 143, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.nearest", 144, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sqrt", 145, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.add", 146, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sub", 147, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.mul", 148, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.div", 149, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.min", 150, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.max", 151, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.copysign", 152, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.abs", 153, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.neg", 154, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ceil", 155, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.floor", 156, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.trunc", 157, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.nearest", 158, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sqrt", 159, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.add", 160, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sub", 161, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.mul", 162, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.div", 163, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.min", 164, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.max", 165, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.copysign", 166, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.wrap_i64", 167, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_s", 168, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_u", 169, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_s", 170, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_u", 171, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_s", 172, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_u", 173, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_s", 174, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_u", 175, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_s", 176, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_u", 177, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_s", 178, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_u", 179, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_s", 180, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_u", 181, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.demote_f64", 182, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_s", 183, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_u", 184, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_s", 185, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_u", 186, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.promote_f32", 187, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.reinterpret_f32", 188, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.reinterpret_f64", 189, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.reinterpret_i32", 190, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.reinterpret_i64", 191, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend8_s", 192, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend16_s", 193, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend8_s", 194, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend16_s", 195, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend32_s", 196, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.null", 208, 15, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.is_null", 209, 0, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.func", 210, 2, 4, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_s", 64512, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_u", 64513, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_s", 64514, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_u", 64515, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_s", 64516, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_u", 64517, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_s", 64518, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_u", 64519, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.init", 64520, 12, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("data.drop", 64521, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.copy", 64522, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.fill", 64523, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.init", 64524, 14, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("elem.drop", 64525, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.copy", 64526, 13, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.grow", 64527, 2, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.size", 64528, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.fill", 64529, 2, 3, 6));
  return t;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3new() {
  const t = _M0MPC15array5Array4makeGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(65536, undefined);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const info = _bind$8[_];
      _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(t, info.opcode, info);
      _tmp$6 = _ + 1 | 0;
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
function _M0MP411zhanshishan9liwenfuel3src4wasm6OpInfo9dyn__kind(self) {
  const _bind$8 = self.opcode;
  switch (_bind$8) {
    case 64: {
      return 0;
    }
    case 64522: {
      return 1;
    }
    case 64523: {
      return 1;
    }
    case 64520: {
      return 2;
    }
    case 64524: {
      return 2;
    }
    case 64526: {
      return 3;
    }
    case 64527: {
      return 3;
    }
    case 64529: {
      return 3;
    }
    default: {
      return undefined;
    }
  }
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(self) {
  return self.pos;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(self) {
  if (self.pos >= self.data.length) {
    return new _M0DTPC16result6ResultGyRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("unexpected end of input", self.pos));
  }
  const _tmp$6 = self.data;
  const _tmp$7 = self.pos;
  const b = _tmp$7 >>> 0 < _tmp$6.length ? _tmp$6[_tmp$7] : $oob();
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
    const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$8.$tag === 1) {
      const _ok = _bind$8;
      b = _ok._0;
    } else {
      return _bind$8;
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
    const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$8.$tag === 1) {
      const _ok = _bind$8;
      b = _ok._0;
    } else {
      return _bind$8;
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
    const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
    let b;
    if (_bind$8.$tag === 1) {
      const _ok = _bind$8;
      b = _ok._0;
    } else {
      return _bind$8;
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
  const _bind$8 = self.imports;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const imp = _bind$8[_];
      if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 0)) {
        n.val = n.val + 1 | 0;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return n.val;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(self) {
  const n = new _M0TPB8MutLocalGiE(0);
  const _bind$8 = self.imports;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const imp = _bind$8[_];
      if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 3)) {
        n.val = n.val + 1 | 0;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return n.val;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Module11func__count(self) {
  return self.funcs.length;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Module13global__count(self) {
  return self.globals.length;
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
  const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(v));
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp$6 = _ + 1 | 0;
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
    const _bind$8 = _M0MPC15bytes5Bytes9to__array(sub_bytes);
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const b = _bind$8[_];
        _M0MPC15array5Array4pushGyE(out, b);
        _tmp$6 = _ + 1 | 0;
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
                                                  const _bind$8 = instr.imm;
                                                  switch (_bind$8.$tag) {
                                                    case 0: {
                                                      break;
                                                    }
                                                    case 1: {
                                                      const _U32 = _bind$8;
                                                      const _v = _U32._0;
                                                      v$5 = _v;
                                                      break _L$24;
                                                    }
                                                    case 10: {
                                                      const _BlockType = _bind$8;
                                                      const _b = _BlockType._0;
                                                      b$3 = _b;
                                                      break _L$22;
                                                    }
                                                    case 2: {
                                                      const _Idx = _bind$8;
                                                      const _i = _Idx._0;
                                                      i = _i;
                                                      break _L$20;
                                                    }
                                                    case 3: {
                                                      const _Idx2 = _bind$8;
                                                      const _a = _Idx2._0;
                                                      const _b$2 = _Idx2._1;
                                                      a = _a;
                                                      b$2 = _b$2;
                                                      break _L$18;
                                                    }
                                                    case 4: {
                                                      const _BrTable = _bind$8;
                                                      const _targets = _BrTable._0;
                                                      const _default = _BrTable._1;
                                                      targets = _targets;
                                                      default_ = _default;
                                                      break _L$16;
                                                    }
                                                    case 5: {
                                                      const _I32 = _bind$8;
                                                      const _v$2 = _I32._0;
                                                      v$4 = _v$2;
                                                      break _L$14;
                                                    }
                                                    case 6: {
                                                      const _I64 = _bind$8;
                                                      const _v$3 = _I64._0;
                                                      v$3 = _v$3;
                                                      break _L$12;
                                                    }
                                                    case 7: {
                                                      const _F32Bits = _bind$8;
                                                      const _v$4 = _F32Bits._0;
                                                      v$2 = _v$4;
                                                      break _L$10;
                                                    }
                                                    case 8: {
                                                      const _F64Bits = _bind$8;
                                                      const _v$5 = _F64Bits._0;
                                                      v = _v$5;
                                                      break _L$8;
                                                    }
                                                    case 9: {
                                                      const _MemArg = _bind$8;
                                                      const _align = _MemArg._0;
                                                      const _offset = _MemArg._1;
                                                      align = _align;
                                                      offset = _offset;
                                                      break _L$6;
                                                    }
                                                    case 11: {
                                                      const _CallIndirect = _bind$8;
                                                      const _ty = _CallIndirect._0;
                                                      const _table = _CallIndirect._1;
                                                      ty = _ty;
                                                      table = _table;
                                                      break _L$4;
                                                    }
                                                    default: {
                                                      const _RefType = _bind$8;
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
                                const _bind$8 = targets.length;
                                let _tmp$6 = 0;
                                while (true) {
                                  const _ = _tmp$6;
                                  if (_ < _bind$8) {
                                    const t = targets[_];
                                    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, t);
                                    _tmp$6 = _ + 1 | 0;
                                    continue;
                                  } else {
                                    break;
                                  }
                                }
                                _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, default_);
                              }
                              break _L$13;
                            }
                            const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb32(v$4));
                            const _bind$9 = _bind$8.length;
                            let _tmp$6 = 0;
                            while (true) {
                              const _ = _tmp$6;
                              if (_ < _bind$9) {
                                const b$2 = _bind$8[_];
                                _M0MPC15array5Array4pushGyE(out, b$2);
                                _tmp$6 = _ + 1 | 0;
                                continue;
                              } else {
                                break;
                              }
                            }
                          }
                          break _L$11;
                        }
                        const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb64(v$3));
                        const _bind$9 = _bind$8.length;
                        let _tmp$6 = 0;
                        while (true) {
                          const _ = _tmp$6;
                          if (_ < _bind$9) {
                            const b$2 = _bind$8[_];
                            _M0MPC15array5Array4pushGyE(out, b$2);
                            _tmp$6 = _ + 1 | 0;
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
  const _bind$8 = body.locals;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const l = _bind$8[_];
      _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, l.count);
      _M0MPC15array5Array4pushGyE(out, l.valtype);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = body.instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const instr = _bind$10[_];
      const _bind$12 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm13encode__instr(instr));
      const _bind$13 = _bind$12.length;
      let _tmp$8 = 0;
      while (true) {
        const _$2 = _tmp$8;
        if (_$2 < _bind$13) {
          const b = _bind$12[_$2];
          _M0MPC15array5Array4pushGyE(out, b);
          _tmp$8 = _$2 + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _tmp$7 = _ + 1 | 0;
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
  const _bind$8 = _M0MPC15bytes5Bytes9to__array(bytes);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, id, payload) {
  _M0MPC15array5Array4pushGyE(out, id & 255);
  _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(out, payload.length);
  const _bind$8 = _M0MPC15bytes5Bytes9to__array(payload);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp$6 = _ + 1 | 0;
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
    const _bind$8 = m.types;
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const t = _bind$8[_];
        const _bind$10 = _M0MPC15bytes5Bytes9to__array(t);
        const _bind$11 = _bind$10.length;
        let _tmp$7 = 0;
        while (true) {
          const _$2 = _tmp$7;
          if (_$2 < _bind$11) {
            const b = _bind$10[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$7 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp$6 = _ + 1 | 0;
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
    const _bind$8 = m.imports;
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const imp = _bind$8[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, imp.module_name);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, imp.field_name);
        _M0MPC15array5Array4pushGyE(payload, imp.kind);
        _L: {
          _L$2: {
            const _bind$10 = imp.kind;
            switch (_bind$10) {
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
        _tmp$6 = _ + 1 | 0;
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
    const _bind$8 = m.funcs;
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const t = _bind$8[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, t);
        _tmp$6 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 3, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  const _bind$8 = m.passthrough;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const _foreach_element = _bind$8[_];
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
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (m.globals.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.globals.length);
    const _bind$10 = m.globals;
    const _bind$11 = _bind$10.length;
    let _tmp$7 = 0;
    while (true) {
      const _ = _tmp$7;
      if (_ < _bind$11) {
        const g = _bind$10[_];
        const _bind$12 = _M0MPC15bytes5Bytes9to__array(g);
        const _bind$13 = _bind$12.length;
        let _tmp$8 = 0;
        while (true) {
          const _$2 = _tmp$8;
          if (_$2 < _bind$13) {
            const b = _bind$12[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$8 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp$7 = _ + 1 | 0;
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
    const _bind$10 = m.exports;
    const _bind$11 = _bind$10.length;
    let _tmp$7 = 0;
    while (true) {
      const _ = _tmp$7;
      if (_ < _bind$11) {
        const e = _bind$10[_];
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, e.name);
        _M0MPC15array5Array4pushGyE(payload, e.kind);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, e.index);
        _tmp$7 = _ + 1 | 0;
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
      const _bind$10 = m.start;
      if (_bind$10 === undefined) {
      } else {
        const _Some = _bind$10;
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
  const _bind$10 = m.passthrough;
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const _foreach_element = _bind$10[_];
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
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (m.codes.length > 0) {
    const payload = [];
    _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, m.codes.length);
    const _bind$12 = m.codes;
    const _bind$13 = _bind$12.length;
    let _tmp$8 = 0;
    while (true) {
      const _ = _tmp$8;
      if (_ < _bind$13) {
        const body = _bind$12[_];
        const body_bytes = _M0FP411zhanshishan9liwenfuel3src4wasm18encode__func__body(body);
        _M0FP411zhanshishan9liwenfuel3src4wasm10push__uleb(payload, body_bytes.length);
        const _bind$14 = _M0MPC15bytes5Bytes9to__array(body_bytes);
        const _bind$15 = _bind$14.length;
        let _tmp$9 = 0;
        while (true) {
          const _$2 = _tmp$9;
          if (_$2 < _bind$15) {
            const b = _bind$14[_$2];
            _M0MPC15array5Array4pushGyE(payload, b);
            _tmp$9 = _$2 + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _tmp$8 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 10, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
  }
  const _bind$12 = m.passthrough;
  const _bind$13 = _bind$12.length;
  let _tmp$8 = 0;
  while (true) {
    const _ = _tmp$8;
    if (_ < _bind$13) {
      const _foreach_element = _bind$12[_];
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
      _tmp$8 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$14 = m.passthrough;
  const _bind$15 = _bind$14.length;
  let _tmp$9 = 0;
  while (true) {
    const _ = _tmp$9;
    if (_ < _bind$15) {
      const _foreach_element = _bind$14[_];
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
      _tmp$9 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$16 = m.customs;
  const _bind$17 = _bind$16.length;
  let _tmp$10 = 0;
  while (true) {
    const _ = _tmp$10;
    if (_ < _bind$17) {
      const c = _bind$16[_];
      const payload = [];
      _M0FP411zhanshishan9liwenfuel3src4wasm10push__name(payload, c.name);
      const _bind$18 = _M0MPC15bytes5Bytes9to__array(c.payload);
      const _bind$19 = _bind$18.length;
      let _tmp$11 = 0;
      while (true) {
        const _$2 = _tmp$11;
        if (_$2 < _bind$19) {
          const b = _bind$18[_$2];
          _M0MPC15array5Array4pushGyE(payload, b);
          _tmp$11 = _$2 + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0FP411zhanshishan9liwenfuel3src4wasm13push__section(out, 0, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(payload, 0, payload.length)));
      _tmp$10 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let b;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    b = _ok._0;
  } else {
    return _bind$8;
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
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(self, 8);
  let b;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    b = _ok._0;
  } else {
    return _bind$8;
  }
  const v = new _M0TPB8MutLocalGmE(0n);
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < 8) {
      const _tmp$6 = v.val;
      const _tmp$7 = i.val;
      v.val = BigInt.asUintN(64, _tmp$6 | BigInt.asUintN(64, _M0MPC14byte4Byte10to__uint64(_tmp$7 >>> 0 < b.length ? b[_tmp$7] : $oob()) << BigInt((Math.imul(i.val, 8) | 0) & 63)));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(v.val);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__i64__le(self) {
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u64__le(self);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  return new _M0DTPC16result6ResultGlRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp$6);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(self) {
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(self, 4);
  let b;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    b = _ok._0;
  } else {
    return _bind$8;
  }
  return new _M0DTPC16result6ResultGjRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_M0MPC14byte4Byte8to__uint(0 >>> 0 < b.length ? b[0] : $oob()) | _M0MPC14byte4Byte8to__uint(1 >>> 0 < b.length ? b[1] : $oob()) << 8 | _M0MPC14byte4Byte8to__uint(2 >>> 0 < b.length ? b[2] : $oob()) << 16 | _M0MPC14byte4Byte8to__uint(3 >>> 0 < b.length ? b[3] : $oob()) << 24);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r) {
  const _bind$8 = info.imm;
  let _tmp$6;
  switch (_bind$8) {
    case 0: {
      _tmp$6 = _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__;
      break;
    }
    case 1: {
      const _bind$9 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let _tmp$7;
      if (_bind$9.$tag === 1) {
        const _ok = _bind$9;
        _tmp$7 = _ok._0;
      } else {
        return _bind$9;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(_tmp$7);
      break;
    }
    case 2: {
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$8;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        _tmp$8 = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$8);
      let _tmp$9;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _tmp$9 = _ok._0;
      } else {
        return _bind$11;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(_tmp$9);
      break;
    }
    case 3: {
      const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$10;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        _tmp$10 = _ok._0;
      } else {
        return _bind$12;
      }
      const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$10);
      let a;
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        a = _ok._0;
      } else {
        return _bind$13;
      }
      const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$11;
      if (_bind$14.$tag === 1) {
        const _ok = _bind$14;
        _tmp$11 = _ok._0;
      } else {
        return _bind$14;
      }
      const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$11);
      let b;
      if (_bind$15.$tag === 1) {
        const _ok = _bind$15;
        b = _ok._0;
      } else {
        return _bind$15;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a, b);
      break;
    }
    case 4: {
      const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$12;
      if (_bind$16.$tag === 1) {
        const _ok = _bind$16;
        _tmp$12 = _ok._0;
      } else {
        return _bind$16;
      }
      const _bind$17 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$12);
      let n;
      if (_bind$17.$tag === 1) {
        const _ok = _bind$17;
        n = _ok._0;
      } else {
        return _bind$17;
      }
      const targets = [];
      const i = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (i.val < n) {
          const _bind$18 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$13;
          if (_bind$18.$tag === 1) {
            const _ok = _bind$18;
            _tmp$13 = _ok._0;
          } else {
            return _bind$18;
          }
          const _bind$19 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$13);
          let _tmp$14;
          if (_bind$19.$tag === 1) {
            const _ok = _bind$19;
            _tmp$14 = _ok._0;
          } else {
            return _bind$19;
          }
          _M0MPC15array5Array4pushGiE(targets, _tmp$14);
          i.val = i.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$18 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$13;
      if (_bind$18.$tag === 1) {
        const _ok = _bind$18;
        _tmp$13 = _ok._0;
      } else {
        return _bind$18;
      }
      const _bind$19 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$13);
      let default_;
      if (_bind$19.$tag === 1) {
        const _ok = _bind$19;
        default_ = _ok._0;
      } else {
        return _bind$19;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7BrTable(targets, default_);
      break;
    }
    case 5: {
      const _bind$20 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb32(r);
      let _tmp$14;
      if (_bind$20.$tag === 1) {
        const _ok = _bind$20;
        _tmp$14 = _ok._0;
      } else {
        return _bind$20;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32(_tmp$14);
      break;
    }
    case 6: {
      const _bind$21 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb64(r);
      let _tmp$15;
      if (_bind$21.$tag === 1) {
        const _ok = _bind$21;
        _tmp$15 = _ok._0;
      } else {
        return _bind$21;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_tmp$15);
      break;
    }
    case 7: {
      const _bind$22 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(r);
      let raw;
      if (_bind$22.$tag === 1) {
        const _ok = _bind$22;
        raw = _ok._0;
      } else {
        return _bind$22;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F32Bits(raw);
      break;
    }
    case 8: {
      const _bind$23 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__i64__le(r);
      let _tmp$16;
      if (_bind$23.$tag === 1) {
        const _ok = _bind$23;
        _tmp$16 = _ok._0;
      } else {
        return _bind$23;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7F64Bits(_tmp$16);
      break;
    }
    case 9: {
      const _bind$24 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$17;
      if (_bind$24.$tag === 1) {
        const _ok = _bind$24;
        _tmp$17 = _ok._0;
      } else {
        return _bind$24;
      }
      const _bind$25 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$17);
      let align;
      if (_bind$25.$tag === 1) {
        const _ok = _bind$25;
        align = _ok._0;
      } else {
        return _bind$25;
      }
      const _bind$26 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$18;
      if (_bind$26.$tag === 1) {
        const _ok = _bind$26;
        _tmp$18 = _ok._0;
      } else {
        return _bind$26;
      }
      const _bind$27 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$18);
      let offset;
      if (_bind$27.$tag === 1) {
        const _ok = _bind$27;
        offset = _ok._0;
      } else {
        return _bind$27;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm6MemArg(align, offset);
      break;
    }
    case 10: {
      const _bind$28 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$19;
      if (_bind$28.$tag === 1) {
        const _ok = _bind$28;
        _tmp$19 = _ok._0;
      } else {
        return _bind$28;
      }
      const _bind$29 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$19);
      let idx;
      if (_bind$29.$tag === 1) {
        const _ok = _bind$29;
        idx = _ok._0;
      } else {
        return _bind$29;
      }
      if (idx !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3U32(idx);
      break;
    }
    case 11: {
      const _bind$30 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$20;
      if (_bind$30.$tag === 1) {
        const _ok = _bind$30;
        _tmp$20 = _ok._0;
      } else {
        return _bind$30;
      }
      const _bind$31 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$20);
      let a$2;
      if (_bind$31.$tag === 1) {
        const _ok = _bind$31;
        a$2 = _ok._0;
      } else {
        return _bind$31;
      }
      const _bind$32 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$21;
      if (_bind$32.$tag === 1) {
        const _ok = _bind$32;
        _tmp$21 = _ok._0;
      } else {
        return _bind$32;
      }
      const _bind$33 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$21);
      let b$2;
      if (_bind$33.$tag === 1) {
        const _ok = _bind$33;
        b$2 = _ok._0;
      } else {
        return _bind$33;
      }
      if (a$2 !== 0 || b$2 !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a$2, b$2);
      break;
    }
    case 12: {
      const _bind$34 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$22;
      if (_bind$34.$tag === 1) {
        const _ok = _bind$34;
        _tmp$22 = _ok._0;
      } else {
        return _bind$34;
      }
      const _bind$35 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$22);
      let data;
      if (_bind$35.$tag === 1) {
        const _ok = _bind$35;
        data = _ok._0;
      } else {
        return _bind$35;
      }
      const _bind$36 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$23;
      if (_bind$36.$tag === 1) {
        const _ok = _bind$36;
        _tmp$23 = _ok._0;
      } else {
        return _bind$36;
      }
      const _bind$37 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$23);
      let mem;
      if (_bind$37.$tag === 1) {
        const _ok = _bind$37;
        mem = _ok._0;
      } else {
        return _bind$37;
      }
      if (mem !== 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("multi-memory", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(data, mem);
      break;
    }
    case 13: {
      const _bind$38 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$24;
      if (_bind$38.$tag === 1) {
        const _ok = _bind$38;
        _tmp$24 = _ok._0;
      } else {
        return _bind$38;
      }
      const _bind$39 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$24);
      let a$3;
      if (_bind$39.$tag === 1) {
        const _ok = _bind$39;
        a$3 = _ok._0;
      } else {
        return _bind$39;
      }
      const _bind$40 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$25;
      if (_bind$40.$tag === 1) {
        const _ok = _bind$40;
        _tmp$25 = _ok._0;
      } else {
        return _bind$40;
      }
      const _bind$41 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$25);
      let b$3;
      if (_bind$41.$tag === 1) {
        const _ok = _bind$41;
        b$3 = _ok._0;
      } else {
        return _bind$41;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(a$3, b$3);
      break;
    }
    case 14: {
      const _bind$42 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$26;
      if (_bind$42.$tag === 1) {
        const _ok = _bind$42;
        _tmp$26 = _ok._0;
      } else {
        return _bind$42;
      }
      const _bind$43 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$26);
      let elem;
      if (_bind$43.$tag === 1) {
        const _ok = _bind$43;
        elem = _ok._0;
      } else {
        return _bind$43;
      }
      const _bind$44 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$27;
      if (_bind$44.$tag === 1) {
        const _ok = _bind$44;
        _tmp$27 = _ok._0;
      } else {
        return _bind$44;
      }
      const _bind$45 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$27);
      let table;
      if (_bind$45.$tag === 1) {
        const _ok = _bind$45;
        table = _ok._0;
      } else {
        return _bind$45;
      }
      _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4Idx2(elem, table);
      break;
    }
    default: {
      const _bind$46 = info.opcode;
      switch (_bind$46) {
        case 17: {
          const _bind$47 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$28;
          if (_bind$47.$tag === 1) {
            const _ok = _bind$47;
            _tmp$28 = _ok._0;
          } else {
            return _bind$47;
          }
          const _bind$48 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$28);
          let ty;
          if (_bind$48.$tag === 1) {
            const _ok = _bind$48;
            ty = _ok._0;
          } else {
            return _bind$48;
          }
          const _bind$49 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$29;
          if (_bind$49.$tag === 1) {
            const _ok = _bind$49;
            _tmp$29 = _ok._0;
          } else {
            return _bind$49;
          }
          const _bind$50 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$29);
          let table$2;
          if (_bind$50.$tag === 1) {
            const _ok = _bind$50;
            table$2 = _ok._0;
          } else {
            return _bind$50;
          }
          _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect(ty, table$2);
          break;
        }
        case 19: {
          const _bind$51 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$30;
          if (_bind$51.$tag === 1) {
            const _ok = _bind$51;
            _tmp$30 = _ok._0;
          } else {
            return _bind$51;
          }
          const _bind$52 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$30);
          let ty$2;
          if (_bind$52.$tag === 1) {
            const _ok = _bind$52;
            ty$2 = _ok._0;
          } else {
            return _bind$52;
          }
          const _bind$53 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$31;
          if (_bind$53.$tag === 1) {
            const _ok = _bind$53;
            _tmp$31 = _ok._0;
          } else {
            return _bind$53;
          }
          const _bind$54 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$31);
          let table$3;
          if (_bind$54.$tag === 1) {
            const _ok = _bind$54;
            table$3 = _ok._0;
          } else {
            return _bind$54;
          }
          _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm12CallIndirect(ty$2, table$3);
          break;
        }
        case 208: {
          const _bind$55 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
          let _tmp$32;
          if (_bind$55.$tag === 1) {
            const _ok = _bind$55;
            _tmp$32 = _ok._0;
          } else {
            return _bind$55;
          }
          _tmp$6 = new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm7RefType(_tmp$32);
          break;
        }
        default: {
          _tmp$6 = _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__;
        }
      }
    }
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm3ImmRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp$6);
}
function _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder13decode__instr(self, r, depth) {
  if (depth > 1000) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("control nesting depth"));
  }
  const offset = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let b;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    b = _ok._0;
  } else {
    return _bind$8;
  }
  const code = b;
  let feature;
  _L: {
    _L$2: {
      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm16classify__prefix(b);
      if (_bind$9 === undefined) {
      } else {
        const _Some = _bind$9;
        const _feature = _Some;
        feature = _feature;
        break _L$2;
      }
      break _L;
    }
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(feature, offset));
  }
  if (code === 252) {
    const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
    let _tmp$6;
    if (_bind$9.$tag === 1) {
      const _ok = _bind$9;
      _tmp$6 = _ok._0;
    } else {
      return _bind$9;
    }
    const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
    let sub;
    if (_bind$10.$tag === 1) {
      const _ok = _bind$10;
      sub = _ok._0;
    } else {
      return _bind$10;
    }
    const opcode = 64512 + sub | 0;
    let info;
    const _bind$11 = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(self.index, opcode);
    if (_bind$11 === undefined) {
      return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`unknown opcode 0xfc ${_M0MPC13int3Int18to__string_2einner(sub, 10)}`, offset));
    } else {
      const _Some = _bind$11;
      const _i = _Some;
      info = _i;
    }
    const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r);
    let imm;
    if (_bind$12.$tag === 1) {
      const _ok = _bind$12;
      imm = _ok._0;
    } else {
      return _bind$12;
    }
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(opcode, info.name, imm, offset));
  }
  let info;
  const _bind$9 = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(self.index, code);
  if (_bind$9 === undefined) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm5InstrRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`unknown opcode 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(code)}`, offset));
  } else {
    const _Some = _bind$9;
    const _i = _Some;
    info = _i;
  }
  const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm11decode__imm(info, r);
  let imm;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    imm = _ok._0;
  } else {
    return _bind$10;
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const decoder = _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder3new();
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$7;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        _tmp$7 = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
      let size;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        size = _ok._0;
      } else {
        return _bind$11;
      }
      if (size > 8388608) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("function body size"));
      }
      const _bind$12 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, size);
      let body;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        body = _ok._0;
      } else {
        return _bind$12;
      }
      const br = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(body);
      const locals = [];
      const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(br);
      let _tmp$8;
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        _tmp$8 = _ok._0;
      } else {
        return _bind$13;
      }
      const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$8);
      let nl;
      if (_bind$14.$tag === 1) {
        const _ok = _bind$14;
        nl = _ok._0;
      } else {
        return _bind$14;
      }
      const j = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (j.val < nl) {
          const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(br);
          let _tmp$9;
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            _tmp$9 = _ok._0;
          } else {
            return _bind$15;
          }
          const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$9);
          let count;
          if (_bind$16.$tag === 1) {
            const _ok = _bind$16;
            count = _ok._0;
          } else {
            return _bind$16;
          }
          const _bind$17 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(br);
          let ty;
          if (_bind$17.$tag === 1) {
            const _ok = _bind$17;
            ty = _ok._0;
          } else {
            return _bind$17;
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(locals, new _M0TP411zhanshishan9liwenfuel3src4wasm9LocalDecl(count, ty));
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
          const _bind$15 = _M0MP411zhanshishan9liwenfuel3src4wasm12InstrDecoder13decode__instr(decoder, br, depth.val);
          let instr;
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            instr = _ok._0;
          } else {
            return _bind$15;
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
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(instrs, instr);
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(locals, instrs));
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const _bind$10 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, n);
  let bytes;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    bytes = _ok._0;
  } else {
    return _bind$10;
  }
  let _try_err;
  _L: {
    const _bind$11 = _M0FPC28encoding4utf814decode_2einner(new _M0TPC15bytes9BytesView(bytes, 0, bytes.length), false);
    let _tmp$7;
    if (_bind$11.$tag === 1) {
      const _ok = _bind$11;
      _tmp$7 = _ok._0;
    } else {
      const _err = _bind$11;
      _try_err = _err._0;
      break _L;
    }
    return new _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_tmp$7);
  }
  return new _M0DTPC16result6ResultGsRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("invalid UTF-8 name", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm14decode__custom(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
  let name;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    name = _ok._0;
  } else {
    return _bind$8;
  }
  const rest = _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r), undefined));
  return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(_M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Custom(name, rest)));
}
function _M0FP411zhanshishan9liwenfuel3src4wasm15decode__exports(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let name;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        name = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let kind;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        kind = _ok._0;
      } else {
        return _bind$11;
      }
      const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$7;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        _tmp$7 = _ok._0;
      } else {
        return _bind$12;
      }
      const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
      let index;
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        index = _ok._0;
      } else {
        return _bind$13;
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Export(name, kind, index));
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$7;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        _tmp$7 = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
      let _tmp$8;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _tmp$8 = _ok._0;
      } else {
        return _bind$11;
      }
      _M0MPC15array5Array4pushGiE(out, _tmp$8);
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
  let ty;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    ty = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let mutability;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    mutability = _ok._0;
  } else {
    return _bind$9;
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
      const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let b;
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        b = _ok._0;
      } else {
        return _bind$8;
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
                      const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb32(r);
                      if (_bind$9.$tag === 1) {
                        const _ok = _bind$9;
                        _ok._0;
                      } else {
                        return _bind$9;
                      }
                      break;
                    }
                    case 66: {
                      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__sleb64(r);
                      if (_bind$10.$tag === 1) {
                        const _ok = _bind$10;
                        _ok._0;
                      } else {
                        return _bind$10;
                      }
                      break;
                    }
                    case 67: {
                      const _bind$11 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 4);
                      if (_bind$11.$tag === 1) {
                        const _ok = _bind$11;
                        _ok._0;
                      } else {
                        return _bind$11;
                      }
                      break;
                    }
                    case 68: {
                      const _bind$12 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 8);
                      if (_bind$12.$tag === 1) {
                        const _ok = _bind$12;
                        _ok._0;
                      } else {
                        return _bind$12;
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
                      const _bind$13 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
                      if (_bind$13.$tag === 1) {
                        const _ok = _bind$13;
                        _ok._0;
                      } else {
                        return _bind$13;
                      }
                      break;
                    }
                    case 210: {
                      const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
                      if (_bind$14.$tag === 1) {
                        const _ok = _bind$14;
                        _ok._0;
                      } else {
                        return _bind$14;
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
                const _bind$9 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
                if (_bind$9.$tag === 1) {
                  const _ok = _bind$9;
                  _ok._0;
                } else {
                  return _bind$9;
                }
              }
              break _L$3;
            }
            const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
            if (_bind$9.$tag === 1) {
              const _ok = _bind$9;
              _ok._0;
            } else {
              return _bind$9;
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm16read__globaltype(r);
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm17skip__const__expr(r);
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _ok._0;
      } else {
        return _bind$11;
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, start, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r))));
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let flags;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    flags = _ok._0;
  } else {
    return _bind$9;
  }
  if ((flags & 4) !== 0) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("memory64/table64", off));
  }
  if ((flags & 2) !== 0) {
    const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
    let _tmp$7;
    if (_bind$10.$tag === 1) {
      const _ok = _bind$10;
      _tmp$7 = _ok._0;
    } else {
      return _bind$10;
    }
    const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
    if (_bind$11.$tag === 1) {
      const _ok = _bind$11;
      _ok._0;
    } else {
      return _bind$11;
    }
  }
  const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$7;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _tmp$7 = _ok._0;
  } else {
    return _bind$10;
  }
  const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
  if (_bind$11.$tag === 1) {
    const _ok = _bind$11;
    _ok._0;
  } else {
    return _bind$11;
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm18read__memory__desc(r) {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__limits(r);
  let flags;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    flags = _ok._0;
  } else {
    return _bind$8;
  }
  if ((flags & 4) !== 0) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("memory64", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm17read__table__desc(r) {
  const off = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
  let elem_type;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    elem_type = _ok._0;
  } else {
    return _bind$8;
  }
  if (elem_type !== 112 && elem_type !== 111) {
    return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(`table element type 0x${_M0FP411zhanshishan9liwenfuel3src4wasm7hex__of(elem_type)}`, off));
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__limits(r);
  let flags;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    flags = _ok._0;
  } else {
    return _bind$9;
  }
  return new _M0DTPC16result6ResultGiRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(flags);
}
function _M0FP411zhanshishan9liwenfuel3src4wasm15decode__imports(payload, out) {
  const r = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let mod_name;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        mod_name = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm10read__name(r);
      let field_name;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        field_name = _ok._0;
      } else {
        return _bind$11;
      }
      const _bind$12 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let kind;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        kind = _ok._0;
      } else {
        return _bind$12;
      }
      const _bind$13 = kind;
      let desc;
      switch (_bind$13) {
        case 0: {
          const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
          let _tmp$7;
          if (_bind$14.$tag === 1) {
            const _ok = _bind$14;
            _tmp$7 = _ok._0;
          } else {
            return _bind$14;
          }
          const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            desc = _ok._0;
          } else {
            return _bind$15;
          }
          break;
        }
        case 1: {
          const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm17read__table__desc(r);
          if (_bind$16.$tag === 1) {
            const _ok = _bind$16;
            desc = _ok._0;
          } else {
            return _bind$16;
          }
          break;
        }
        case 2: {
          const _bind$17 = _M0FP411zhanshishan9liwenfuel3src4wasm18read__memory__desc(r);
          if (_bind$17.$tag === 1) {
            const _ok = _bind$17;
            desc = _ok._0;
          } else {
            return _bind$17;
          }
          break;
        }
        case 3: {
          const _bind$18 = _M0FP411zhanshishan9liwenfuel3src4wasm16read__globaltype(r);
          if (_bind$18.$tag === 1) {
            const _ok = _bind$18;
            desc = _ok._0;
          } else {
            return _bind$18;
          }
          break;
        }
        default: {
          return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("bad import kind", _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r)));
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm6Import(mod_name, field_name, kind, desc));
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
  let _tmp$6;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _tmp$6 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
  let n;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    n = _ok._0;
  } else {
    return _bind$9;
  }
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      const start = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r);
      const _bind$10 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let tag;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        tag = _ok._0;
      } else {
        return _bind$10;
      }
      if (tag !== 96) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("type form must be 0x60", start));
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$7;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _tmp$7 = _ok._0;
      } else {
        return _bind$11;
      }
      const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
      let np;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        np = _ok._0;
      } else {
        return _bind$12;
      }
      const j = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (j.val < np) {
          const _bind$13 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
          if (_bind$13.$tag === 1) {
            const _ok = _bind$13;
            _ok._0;
          } else {
            return _bind$13;
          }
          j.val = j.val + 1 | 0;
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
      let nr;
      if (_bind$14.$tag === 1) {
        const _ok = _bind$14;
        nr = _ok._0;
      } else {
        return _bind$14;
      }
      const k = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (k.val < nr) {
          const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm13read__valtype(r);
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            _ok._0;
          } else {
            return _bind$15;
          }
          k.val = k.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, _M0MPC15bytes9BytesView9to__owned(_M0MPC15bytes5Bytes21clamped__view_2einner(payload, start, _M0MP411zhanshishan9liwenfuel3src4wasm6Reader6offset(r))));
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
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, 4);
  let magic;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    magic = _ok._0;
  } else {
    return _bind$8;
  }
  if ((0 >>> 0 < magic.length ? magic[0] : $oob()) !== 0 || ((1 >>> 0 < magic.length ? magic[1] : $oob()) !== 97 || ((2 >>> 0 < magic.length ? magic[2] : $oob()) !== 115 || (3 >>> 0 < magic.length ? magic[3] : $oob()) !== 109))) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4wasm6ModuleRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed("bad magic", 0));
  }
  const _bind$9 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader13read__u32__le(r);
  let version;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    version = _ok._0;
  } else {
    return _bind$9;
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
      const _bind$10 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader10read__byte(r);
      let id;
      if (_bind$10.$tag === 1) {
        const _ok = _bind$10;
        id = _ok._0;
      } else {
        return _bind$10;
      }
      const _bind$11 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(r);
      let _tmp$6;
      if (_bind$11.$tag === 1) {
        const _ok = _bind$11;
        _tmp$6 = _ok._0;
      } else {
        return _bind$11;
      }
      const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$6);
      let size;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        size = _ok._0;
      } else {
        return _bind$12;
      }
      const _bind$13 = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader11read__bytes(r, size);
      let payload;
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        payload = _ok._0;
      } else {
        return _bind$13;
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
          const _bind$14 = _M0FP411zhanshishan9liwenfuel3src4wasm13decode__types(payload, types);
          if (_bind$14.$tag === 1) {
            const _ok = _bind$14;
            _ok._0;
          } else {
            return _bind$14;
          }
          break;
        }
        case 2: {
          const _bind$15 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__imports(payload, imports);
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            _ok._0;
          } else {
            return _bind$15;
          }
          break;
        }
        case 3: {
          const _bind$16 = _M0FP411zhanshishan9liwenfuel3src4wasm16decode__function(payload, funcs);
          if (_bind$16.$tag === 1) {
            const _ok = _bind$16;
            _ok._0;
          } else {
            return _bind$16;
          }
          break;
        }
        case 6: {
          const _bind$17 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__globals(payload, globals);
          if (_bind$17.$tag === 1) {
            const _ok = _bind$17;
            _ok._0;
          } else {
            return _bind$17;
          }
          break;
        }
        case 7: {
          const _bind$18 = _M0FP411zhanshishan9liwenfuel3src4wasm15decode__exports(payload, exports);
          if (_bind$18.$tag === 1) {
            const _ok = _bind$18;
            _ok._0;
          } else {
            return _bind$18;
          }
          break;
        }
        case 8: {
          const sr = _M0MP411zhanshishan9liwenfuel3src4wasm6Reader3new(payload);
          const _bind$19 = _M0FP411zhanshishan9liwenfuel3src4wasm12read__uleb32(sr);
          let _tmp$7;
          if (_bind$19.$tag === 1) {
            const _ok = _bind$19;
            _tmp$7 = _ok._0;
          } else {
            return _bind$19;
          }
          const _bind$20 = _M0FP411zhanshishan9liwenfuel3src4wasm10u32__index(_tmp$7);
          let _tmp$8;
          if (_bind$20.$tag === 1) {
            const _ok = _bind$20;
            _tmp$8 = _ok._0;
          } else {
            return _bind$20;
          }
          start.val = _tmp$8;
          break;
        }
        case 10: {
          const _bind$21 = _M0FP411zhanshishan9liwenfuel3src4wasm13decode__codes(payload, codes);
          if (_bind$21.$tag === 1) {
            const _ok = _bind$21;
            _ok._0;
          } else {
            return _bind$21;
          }
          break;
        }
        case 0: {
          const _bind$22 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__custom(payload, customs);
          if (_bind$22.$tag === 1) {
            const _ok = _bind$22;
            _ok._0;
          } else {
            return _bind$22;
          }
          break;
        }
        default: {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(passthrough, { _0: id, _1: payload });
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
          const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(m, opcode.val);
          if (_bind$8 === undefined) {
          } else {
            const _Some = _bind$8;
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
  const _bind$8 = m.name;
  const _bind$9 = _M0MPC15bytes5Bytes9to__array(_M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView(_bind$8, 0, _bind$8.length), false));
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const b = _bind$9[_];
      _M0MPC15array5Array4pushGyE(out, b);
      _tmp$6 = _ + 1 | 0;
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
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const info = _bind$8[_];
      const _bind$10 = info.class;
      let c;
      switch (_bind$10) {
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
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(table, 20, "cost-v1");
}
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(self, opcode) {
  const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(self, opcode);
  if (_bind$8 === undefined) {
    return 0;
  } else {
    const _Some = _bind$8;
    const _c = _Some;
    return _c;
  }
}
function _M0FP411zhanshishan9liwenfuel3src4plan10build__seq(instrs, start_pos, depth, stop_at_end) {
  if (depth > 1000) {
    return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded("control nesting depth"));
  }
  const out = [];
  const pos = new _M0TPB8MutLocalGiE(start_pos);
  while (true) {
    if (pos.val < instrs.length) {
      const instr = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, pos.val);
      if (stop_at_end && instr.opcode === 5) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Plain(instr));
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4plan5Built(out, pos.val + 1 | 0, false));
      } else {
        if (instr.opcode === 11) {
          if (stop_at_end) {
            return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4plan5Built(out, pos.val + 1 | 0, true));
          } else {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0DTP411zhanshishan9liwenfuel3src4plan4Tree3End(instr));
            pos.val = pos.val + 1 | 0;
          }
        } else {
          if (instr.opcode === 2 || instr.opcode === 3) {
            pos.val = pos.val + 1 | 0;
            const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4plan10build__seq(instrs, pos.val, depth + 1 | 0, true);
            let body;
            if (_bind$8.$tag === 1) {
              const _ok = _bind$8;
              body = _ok._0;
            } else {
              return _bind$8;
            }
            pos.val = body.pos;
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Block(instr, body.items));
          } else {
            if (instr.opcode === 4) {
              pos.val = pos.val + 1 | 0;
              const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4plan10build__seq(instrs, pos.val, depth + 1 | 0, true);
              let then_built;
              if (_bind$8.$tag === 1) {
                const _ok = _bind$8;
                then_built = _ok._0;
              } else {
                return _bind$8;
              }
              pos.val = then_built.pos;
              const then_items = then_built.items;
              const else_body = [];
              const has_else = new _M0TPB8MutLocalGbE(false);
              if (then_items.length > 0) {
                let e;
                _L: {
                  _L$2: {
                    const _bind$9 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(then_items, then_items.length - 1 | 0);
                    if (_bind$9.$tag === 0) {
                      const _Plain = _bind$9;
                      const _e = _Plain._0;
                      e = _e;
                      break _L$2;
                    }
                    break _L;
                  }
                  if (e.opcode === 5) {
                    has_else.val = true;
                  }
                }
              }
              const then_final = [];
              if (has_else.val) {
                const _bind$9 = then_items.length;
                let _tmp$6 = 0;
                while (true) {
                  const _ = _tmp$6;
                  if (_ < _bind$9) {
                    const x = then_items[_];
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(then_final, x);
                    _tmp$6 = _ + 1 | 0;
                    continue;
                  } else {
                    break;
                  }
                }
                const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4plan10build__seq(instrs, pos.val, depth + 1 | 0, true);
                let eb;
                if (_bind$10.$tag === 1) {
                  const _ok = _bind$10;
                  eb = _ok._0;
                } else {
                  return _bind$10;
                }
                pos.val = eb.pos;
                const _bind$11 = eb.items;
                const _bind$12 = _bind$11.length;
                let _tmp$7 = 0;
                while (true) {
                  const _ = _tmp$7;
                  if (_ < _bind$12) {
                    const x = _bind$11[_];
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(else_body, x);
                    _tmp$7 = _ + 1 | 0;
                    continue;
                  } else {
                    break;
                  }
                }
              } else {
                const _bind$9 = then_items.length;
                let _tmp$6 = 0;
                while (true) {
                  const _ = _tmp$6;
                  if (_ < _bind$9) {
                    const x = then_items[_];
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(then_final, x);
                    _tmp$6 = _ + 1 | 0;
                    continue;
                  } else {
                    break;
                  }
                }
              }
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0DTP411zhanshishan9liwenfuel3src4plan4Tree2If(instr, then_final, else_body));
            } else {
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0DTP411zhanshishan9liwenfuel3src4plan4Tree5Plain(instr));
              pos.val = pos.val + 1 | 0;
            }
          }
        }
      }
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src4plan5BuiltRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src4plan5Built(out, pos.val, false));
}
function _M0FP411zhanshishan9liwenfuel3src4plan11build__tree(instrs) {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4plan10build__seq(instrs, 0, 0, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return new _M0DTPC16result6ResultGRPB5ArrayGRP411zhanshishan9liwenfuel3src4plan4TreeERP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(r.items);
}
function _M0MP411zhanshishan9liwenfuel3src4plan7Planner3new(cost, imported_funcs) {
  return new _M0TP411zhanshishan9liwenfuel3src4plan7Planner(cost, imported_funcs);
}
function _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(items) {
  const n = new _M0TPB8MutLocalGiE(0);
  const _bind$8 = items.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const it = items[_];
      let then_body;
      let else_body;
      _L: {
        _L$2: {
          let body;
          _L$3: {
            _L$4: {
              switch (it.$tag) {
                case 0: {
                  n.val = n.val + 1 | 0;
                  break;
                }
                case 3: {
                  n.val = n.val + 1 | 0;
                  break;
                }
                case 1: {
                  const _Block = it;
                  const _body = _Block._1;
                  body = _body;
                  break _L$4;
                }
                default: {
                  const _If = it;
                  const _then_body = _If._1;
                  const _else_body = _If._2;
                  then_body = _then_body;
                  else_body = _else_body;
                  break _L$2;
                }
              }
              break _L$3;
            }
            n.val = (n.val + 2 | 0) + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(body) | 0;
          }
          break _L;
        }
        n.val = ((n.val + 2 | 0) + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(then_body) | 0) + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(else_body) | 0;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return n.val;
}
function _M0FP411zhanshishan9liwenfuel3src4plan18is__dynamic__instr(instr) {
  const _bind$8 = instr.opcode;
  switch (_bind$8) {
    case 64: {
      return true;
    }
    case 64520: {
      return true;
    }
    case 64522: {
      return true;
    }
    case 64523: {
      return true;
    }
    case 64524: {
      return true;
    }
    case 64526: {
      return true;
    }
    case 64527: {
      return true;
    }
    case 64529: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4plan14is__terminator(instr) {
  const _bind$8 = instr.opcode;
  switch (_bind$8) {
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
    case 4: {
      return true;
    }
    case 5: {
      return true;
    }
    case 11: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4plan17is__unconditional(instr) {
  const _bind$8 = instr.opcode;
  switch (_bind$8) {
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
function _M0FP411zhanshishan9liwenfuel3src4plan11instr__cost(ctx, instr) {
  if (instr.opcode === 16) {
    let idx;
    _L: {
      const _bind$8 = instr.imm;
      if (_bind$8.$tag === 2) {
        const _Idx = _bind$8;
        const _idx = _Idx._0;
        idx = _idx;
        break _L;
      } else {
        return _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(ctx.cost, 16);
      }
    }
    return idx < ctx.imported_funcs ? ctx.cost.import_call_cost : _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(ctx.cost, 16);
  } else {
    return _M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(ctx.cost, instr.opcode);
  }
}
function _M0MP411zhanshishan9liwenfuel3src4plan8SegState3add(self, ctx, instr) {
  if (self.length === 0) {
    self.offset = instr.offset;
  }
  self.length = self.length + 1 | 0;
  self.cost = self.cost + _M0FP411zhanshishan9liwenfuel3src4plan11instr__cost(ctx, instr) | 0;
}
function _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(self, ctx) {
  if (self.closed) {
    return undefined;
  }
  self.closed = true;
  if (self.cost > 0) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(ctx.segments, new _M0TP411zhanshishan9liwenfuel3src4plan7Segment(self.start_index, self.length, self.cost, self.offset, self.is_loop_head, self.is_entry));
    if (self.cost > ctx.max_segment_cost) {
      ctx.max_segment_cost = self.cost;
      return;
    } else {
      return;
    }
  } else {
    return;
  }
}
function _M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(start_index, is_entry) {
  return new _M0TP411zhanshishan9liwenfuel3src4plan8SegState(start_index, 0, 0, -1, false, is_entry, false);
}
function _M0FP411zhanshishan9liwenfuel3src4plan9plan__seq(ctx, items, base_index, is_entry) {
  const seg = new _M0TPB8MutLocalGRP411zhanshishan9liwenfuel3src4plan8SegStateE(_M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(base_index, is_entry));
  const idx = new _M0TPB8MutLocalGiE(base_index);
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < items.length) {
      let instr;
      _L: {
        _L$2: {
          let then_body;
          let instr$2;
          let else_body;
          _L$3: {
            _L$4: {
              let instr$3;
              let body;
              _L$5: {
                _L$6: {
                  let instr$4;
                  _L$7: {
                    const _bind$8 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(items, i.val);
                    switch (_bind$8.$tag) {
                      case 0: {
                        const _Plain = _bind$8;
                        const _instr = _Plain._0;
                        instr$4 = _instr;
                        break _L$7;
                      }
                      case 1: {
                        const _Block = _bind$8;
                        const _instr$2 = _Block._0;
                        const _body = _Block._1;
                        instr$3 = _instr$2;
                        body = _body;
                        break _L$6;
                      }
                      case 2: {
                        const _If = _bind$8;
                        const _instr$3 = _If._0;
                        const _then_body = _If._1;
                        const _else_body = _If._2;
                        then_body = _then_body;
                        instr$2 = _instr$3;
                        else_body = _else_body;
                        break _L$4;
                      }
                      default: {
                        const _End = _bind$8;
                        const _instr$4 = _End._0;
                        instr = _instr$4;
                        break _L$2;
                      }
                    }
                  }
                  if (_M0FP411zhanshishan9liwenfuel3src4plan18is__dynamic__instr(instr$4)) {
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(ctx.dynamic_sites, { _0: idx.val, _1: instr$4.opcode });
                  }
                  _M0MP411zhanshishan9liwenfuel3src4plan8SegState3add(seg.val, ctx, instr$4);
                  idx.val = idx.val + 1 | 0;
                  if (_M0FP411zhanshishan9liwenfuel3src4plan14is__terminator(instr$4)) {
                    _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(seg.val, ctx);
                    seg.val = _M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(idx.val, false);
                  }
                  if (_M0FP411zhanshishan9liwenfuel3src4plan17is__unconditional(instr$4)) {
                    i.val = items.length;
                    continue;
                  }
                  break _L$5;
                }
                _M0MP411zhanshishan9liwenfuel3src4plan8SegState3add(seg.val, ctx, instr$3);
                idx.val = idx.val + 1 | 0;
                _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(seg.val, ctx);
                const head = instr$3.opcode === 3;
                _M0FP411zhanshishan9liwenfuel3src4plan17plan__seq__marked(ctx, body, idx.val, false, head);
                idx.val = (idx.val + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(body) | 0) + 1 | 0;
                seg.val = _M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(idx.val, false);
              }
              break _L$3;
            }
            _M0MP411zhanshishan9liwenfuel3src4plan8SegState3add(seg.val, ctx, instr$2);
            idx.val = idx.val + 1 | 0;
            _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(seg.val, ctx);
            _M0FP411zhanshishan9liwenfuel3src4plan9plan__seq(ctx, then_body, idx.val, false);
            idx.val = idx.val + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(then_body) | 0;
            if (else_body.length > 0) {
              _M0FP411zhanshishan9liwenfuel3src4plan9plan__seq(ctx, else_body, idx.val, false);
              idx.val = idx.val + _M0FP411zhanshishan9liwenfuel3src4plan13count__instrs(else_body) | 0;
            }
            idx.val = idx.val + 1 | 0;
            seg.val = _M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(idx.val, false);
          }
          break _L;
        }
        _M0MP411zhanshishan9liwenfuel3src4plan8SegState3add(seg.val, ctx, instr);
        idx.val = idx.val + 1 | 0;
        _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(seg.val, ctx);
        seg.val = _M0MP411zhanshishan9liwenfuel3src4plan8SegState3new(idx.val, false);
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MP411zhanshishan9liwenfuel3src4plan8SegState5close(seg.val, ctx);
}
function _M0FP411zhanshishan9liwenfuel3src4plan17plan__seq__marked(ctx, items, base_index, is_entry, mark_head) {
  const before = ctx.segments.length;
  _M0FP411zhanshishan9liwenfuel3src4plan9plan__seq(ctx, items, base_index, is_entry);
  if (mark_head && ctx.segments.length > before) {
    _M0MPC15array5Array3setGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before, new _M0TP411zhanshishan9liwenfuel3src4plan7Segment(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before).start_index, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before).length, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before).cost, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before).offset, true, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(ctx.segments, before).is_entry));
    return;
  } else {
    return;
  }
}
function _M0MP411zhanshishan9liwenfuel3src4plan7Planner10plan__func(self, func_index, body) {
  let tree;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4plan11build__tree(body.instrs);
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        tree = _ok._0;
      } else {
        const _err = _bind$8;
        _try_err = _err._0;
        break _L$2;
      }
      break _L;
    }
    return new _M0TP411zhanshishan9liwenfuel3src4plan8FuncPlan(func_index, [], 0, []);
  }
  const ctx = new _M0TP411zhanshishan9liwenfuel3src4plan7PlanCtx(self.cost, self.imported_funcs, [], [], 0);
  _M0FP411zhanshishan9liwenfuel3src4plan9plan__seq(ctx, tree, 0, true);
  const dyn_sites = [];
  const _bind$8 = ctx.dynamic_sites;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const s = _bind$8[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(dyn_sites, s);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4plan8FuncPlan(func_index, ctx.segments, ctx.max_segment_cost, dyn_sites);
}
function _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default() {
  return new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(0, 0, 100000000n, "__lf_", 0, false, true);
}
function _M0FP411zhanshishan9liwenfuel3src10instrument12bulk__locals(n) {
  const out = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < n) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src4wasm9LocalDecl(1, 127));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return out;
}
function _M0FP411zhanshishan9liwenfuel3src10instrument2mk(opcode, imm, offset) {
  let name;
  let info;
  _L: {
    _L$2: {
      const _bind$8 = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(_M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3new(), opcode);
      if (_bind$8 === undefined) {
        name = "?";
      } else {
        const _Some = _bind$8;
        const _info = _Some;
        info = _info;
        break _L$2;
      }
      break _L;
    }
    name = info.name;
  }
  return new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(opcode, name, imm, offset);
}
function _M0FP411zhanshishan9liwenfuel3src10instrument2op(code) {
  return _M0FP411zhanshishan9liwenfuel3src10instrument2mk(code, _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__, -1);
}
function _M0FP411zhanshishan9liwenfuel3src10instrument16dyn__bulk1__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(10)), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(2), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(173), _M0FP411zhanshishan9liwenfuel3src10instrument2op(124), _M0FP411zhanshishan9liwenfuel3src10instrument2op(125), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(83), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(4, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(64), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.exhaust_func), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(1), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(2), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument16dyn__bulk8__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(10)), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(2), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(173), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(7n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(124), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(3n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(136), _M0FP411zhanshishan9liwenfuel3src10instrument2op(124), _M0FP411zhanshishan9liwenfuel3src10instrument2op(125), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(83), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(4, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(64), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.exhaust_func), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(1), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(2), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument15dyn__grow__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(200)), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(173), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(8192)), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(126), _M0FP411zhanshishan9liwenfuel3src10instrument2op(124), _M0FP411zhanshishan9liwenfuel3src10instrument2op(125), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(83), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(4, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(64), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.exhaust_func), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument13exhaust__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(65, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32(1), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.status_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(0), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument15fuel__get__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument15fuel__set__body(idx) {
  const fuel_max = 4611686018427387903n;
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(fuel_max), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(fuel_max), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(85), _M0FP411zhanshishan9liwenfuel3src10instrument2op(27), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(32, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(83), _M0FP411zhanshishan9liwenfuel3src10instrument2op(27), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(65, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I32(0), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.status_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument13global__entry(valtype, mutable, init) {
  const out = [];
  _M0MPC15array5Array4pushGyE(out, valtype);
  _M0MPC15array5Array4pushGyE(out, mutable ? 1 : 0);
  if (valtype === 126) {
    _M0MPC15array5Array4pushGyE(out, 66);
    const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb64(init));
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const b = _bind$8[_];
        _M0MPC15array5Array4pushGyE(out, b);
        _tmp$6 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  } else {
    _M0MPC15array5Array4pushGyE(out, 65);
    const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__sleb32(Number(BigInt.asIntN(32, init)) | 0));
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const b = _bind$8[_];
        _M0MPC15array5Array4pushGyE(out, b);
        _tmp$6 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  }
  _M0MPC15array5Array4pushGyE(out, 11);
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(out, 0, out.length));
}
function _M0FP411zhanshishan9liwenfuel3src10instrument18is__debug__section(name) {
  return _M0MPC16string6String11has__prefix(name, new _M0TPC16string10StringView(".debug_", 0, 7));
}
function _M0FP411zhanshishan9liwenfuel3src10instrument12status__body(idx) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.status_global), -1), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument11append__abi(m, idx, cfg, new_codes) {
  const types = [];
  const _bind$8 = m.types;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const t = _bind$8[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, t);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const t_base = m.types.length;
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$1);
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$2);
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$3);
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$4);
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$5);
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(types, $bytes_literal$6);
  const t_exhaust = t_base;
  const t_fuel_get = t_exhaust + 1 | 0;
  const t_fuel_set = t_exhaust + 2 | 0;
  const t_status = t_exhaust + 3 | 0;
  const t_dyn_grow = t_exhaust + 4 | 0;
  const t_dyn_bulk = t_exhaust + 5 | 0;
  const funcs = [];
  const _bind$10 = m.funcs;
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const t = _bind$10[_];
      _M0MPC15array5Array4pushGiE(funcs, t);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGiE(funcs, t_exhaust);
  _M0MPC15array5Array4pushGiE(funcs, t_fuel_get);
  _M0MPC15array5Array4pushGiE(funcs, t_fuel_set);
  _M0MPC15array5Array4pushGiE(funcs, t_status);
  _M0MPC15array5Array4pushGiE(funcs, t_dyn_grow);
  _M0MPC15array5Array4pushGiE(funcs, t_dyn_bulk);
  _M0MPC15array5Array4pushGiE(funcs, t_dyn_bulk);
  const globals = [];
  const _bind$12 = m.globals;
  const _bind$13 = _bind$12.length;
  let _tmp$8 = 0;
  while (true) {
    const _ = _tmp$8;
    if (_ < _bind$13) {
      const g = _bind$12[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(globals, g);
      _tmp$8 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(globals, _M0FP411zhanshishan9liwenfuel3src10instrument13global__entry(126, true, cfg.start_fuel));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(globals, _M0FP411zhanshishan9liwenfuel3src10instrument13global__entry(127, true, 0n));
  const codes = [];
  const _bind$14 = new_codes.length;
  let _tmp$9 = 0;
  while (true) {
    const _ = _tmp$9;
    if (_ < _bind$14) {
      const c = new_codes[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, c);
      _tmp$9 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody([], _M0FP411zhanshishan9liwenfuel3src10instrument13exhaust__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody([], _M0FP411zhanshishan9liwenfuel3src10instrument15fuel__get__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0FP411zhanshishan9liwenfuel3src10instrument12bulk__locals(1), _M0FP411zhanshishan9liwenfuel3src10instrument15fuel__set__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody([], _M0FP411zhanshishan9liwenfuel3src10instrument12status__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0FP411zhanshishan9liwenfuel3src10instrument12bulk__locals(1), _M0FP411zhanshishan9liwenfuel3src10instrument15dyn__grow__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0FP411zhanshishan9liwenfuel3src10instrument12bulk__locals(3), _M0FP411zhanshishan9liwenfuel3src10instrument16dyn__bulk8__body(idx)));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0FP411zhanshishan9liwenfuel3src10instrument12bulk__locals(3), _M0FP411zhanshishan9liwenfuel3src10instrument16dyn__bulk1__body(idx)));
  const exports = [];
  const _bind$15 = m.exports;
  const _bind$16 = _bind$15.length;
  let _tmp$10 = 0;
  while (true) {
    const _ = _tmp$10;
    if (_ < _bind$16) {
      const e = _bind$15[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, e);
      _tmp$10 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, new _M0TP411zhanshishan9liwenfuel3src4wasm6Export(`${cfg.prefix}fuel_get`, 0, idx.fuel_get));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, new _M0TP411zhanshishan9liwenfuel3src4wasm6Export(`${cfg.prefix}fuel_set`, 0, idx.fuel_set));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, new _M0TP411zhanshishan9liwenfuel3src4wasm6Export(`${cfg.prefix}status`, 0, idx.status_fget));
  const customs = [];
  const _bind$17 = m.customs;
  const _bind$18 = _bind$17.length;
  let _tmp$11 = 0;
  while (true) {
    const _ = _tmp$11;
    if (_ < _bind$18) {
      const c = _bind$17[_];
      if (_M0FP411zhanshishan9liwenfuel3src10instrument18is__debug__section(c.name)) {
        if (cfg.keep_debug) {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
        }
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
      }
      _tmp$11 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(types, m.imports, funcs, globals, exports, m.start, codes, m.passthrough, customs);
}
function _M0FP411zhanshishan9liwenfuel3src10instrument10emit__name(e) {
  if (e === 0) {
    return "inline";
  } else {
    return "call";
  }
}
function _M0FP411zhanshishan9liwenfuel3src10instrument20encode__erased__view(orig, instrumented) {
  const codes = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrumented.codes.length) {
      if (i.val < orig.codes.length) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.codes, i.val));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.codes, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const customs = [];
  const _bind$8 = instrumented.customs;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const c = _bind$8[_];
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(c.name, "liwenfuel.cert")) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(instrumented.types, instrumented.imports, instrumented.funcs, instrumented.globals, instrumented.exports, instrumented.start, codes, instrumented.passthrough, customs));
}
function _M0FP411zhanshishan9liwenfuel3src10instrument12policy__name(p) {
  if (p === 0) {
    return "eager";
  } else {
    return "lazy";
  }
}
function _M0FP411zhanshishan9liwenfuel3src10instrument15body__has__call(body) {
  const _bind$8 = body.instrs;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const instr = _bind$8[_];
      if (instr.opcode === 16 || instr.opcode === 18) {
        return true;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return false;
}
function _M0FP411zhanshishan9liwenfuel3src10instrument22charge__only__fragment(idx, cost, offset) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(cost)), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2op(125), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), offset)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument9dyn__call(kind, idx, offset) {
  switch (kind) {
    case 0: {
      return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.dyn_grow), offset)];
    }
    case 1: {
      return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.dyn_bulk8), offset)];
    }
    case 2: {
      return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.dyn_bulk1), offset)];
    }
    default: {
      return [];
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src10instrument15eager__fragment(idx, cost, offset) {
  return [_M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(_M0MPC15int645Int649from__int(cost)), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2op(125), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(36, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(35, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.fuel_global), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(66, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(0n), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2op(83), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(4, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm9BlockType(64), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2mk(16, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(idx.exhaust_func), offset), _M0FP411zhanshishan9liwenfuel3src10instrument2op(11)];
}
function _M0FP411zhanshishan9liwenfuel3src10instrument13rewrite__func(body, fp, idx, cfg) {
  const charge_at = _M0MPC15array5Array4makeGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(body.instrs.length, []);
  const _bind$8 = cfg.policy;
  let is_lazy;
  if (_bind$8 === 1) {
    is_lazy = true;
  } else {
    is_lazy = false;
  }
  const _bind$9 = fp.segments;
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const seg = _bind$9[_];
      if (seg.start_index < body.instrs.length) {
        const off = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(body.instrs, seg.start_index).offset;
        if (is_lazy) {
          const need_check = seg.is_loop_head || (seg.is_entry || _M0FP411zhanshishan9liwenfuel3src10instrument15body__has__call(body));
          if (need_check) {
            _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(charge_at, seg.start_index, _M0FP411zhanshishan9liwenfuel3src10instrument15eager__fragment(idx, seg.cost, off));
          } else {
            _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(charge_at, seg.start_index, _M0FP411zhanshishan9liwenfuel3src10instrument22charge__only__fragment(idx, seg.cost, off));
          }
        } else {
          _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(charge_at, seg.start_index, _M0FP411zhanshishan9liwenfuel3src10instrument15eager__fragment(idx, seg.cost, off));
        }
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const dyn_at = _M0MPC15array5Array4makeGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(body.instrs.length, []);
  const _bind$11 = fp.dynamic_sites;
  const _bind$12 = _bind$11.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$12) {
      const _foreach_element = _bind$11[_];
      let site;
      let opcode;
      _L: {
        const _site = _foreach_element._0;
        const _opcode = _foreach_element._1;
        site = _site;
        opcode = _opcode;
        break _L;
      }
      if (site < body.instrs.length) {
        const info = _M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3get(_M0MP411zhanshishan9liwenfuel3src4wasm7OpIndex3new(), opcode);
        let i;
        _L$2: {
          _L$3: {
            if (info === undefined) {
            } else {
              const _Some = info;
              const _i = _Some;
              i = _i;
              break _L$3;
            }
            break _L$2;
          }
          let kind;
          _L$4: {
            _L$5: {
              const _bind$13 = _M0MP411zhanshishan9liwenfuel3src4wasm6OpInfo9dyn__kind(i);
              if (_bind$13 === undefined) {
              } else {
                const _Some = _bind$13;
                const _kind = _Some;
                kind = _kind;
                break _L$5;
              }
              break _L$4;
            }
            _M0MPC15array5Array3setGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(dyn_at, site, _M0FP411zhanshishan9liwenfuel3src10instrument9dyn__call(kind, idx, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(body.instrs, site).offset));
          }
        }
      }
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < body.instrs.length) {
      const _bind$13 = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(dyn_at, i.val);
      const _bind$14 = _bind$13.length;
      let _tmp$8 = 0;
      while (true) {
        const _ = _tmp$8;
        if (_ < _bind$14) {
          const f = _bind$13[_];
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, f);
          _tmp$8 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$15 = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(charge_at, i.val);
      const _bind$16 = _bind$15.length;
      let _tmp$9 = 0;
      while (true) {
        const _ = _tmp$9;
        if (_ < _bind$16) {
          const f = _bind$15[_];
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, f);
          _tmp$9 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(body.instrs, i.val));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(body.locals, new_instrs);
}
function _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg) {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(input);
  let m;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    m = _ok._0;
  } else {
    return _bind$8;
  }
  const reserved = [`${cfg.prefix}fuel_get`, `${cfg.prefix}fuel_set`, `${cfg.prefix}status`];
  const _bind$9 = reserved.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const name = reserved[_];
      const _bind$10 = m.exports;
      const _bind$11 = _bind$10.length;
      let _tmp$7 = 0;
      while (true) {
        const _$2 = _tmp$7;
        if (_$2 < _bind$11) {
          const e = _bind$10[_$2];
          if (e.name === name) {
            return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error64zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eExportCollision(name));
          }
          _tmp$7 = _$2 + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const n_imp_f = _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m);
  const n_f = _M0MP411zhanshishan9liwenfuel3src4wasm6Module11func__count(m);
  const n_imp_g = _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m);
  const n_g = _M0MP411zhanshishan9liwenfuel3src4wasm6Module13global__count(m);
  const g_fuel = n_imp_g + n_g | 0;
  const g_status = g_fuel + 1 | 0;
  const f_base = n_imp_f + n_f | 0;
  const f_exhaust = f_base;
  const f_fuel_get = f_base + 1 | 0;
  const f_fuel_set = f_base + 2 | 0;
  const f_status = f_base + 3 | 0;
  const f_dyn_grow = f_base + 4 | 0;
  const f_dyn_bulk8 = f_base + 5 | 0;
  const f_dyn_bulk1 = f_base + 6 | 0;
  const idx = new _M0TP411zhanshishan9liwenfuel3src10instrument7Indices(g_fuel, g_status, f_exhaust, f_dyn_grow, f_dyn_bulk8, f_dyn_bulk1, f_fuel_get, f_fuel_set, f_status);
  const cm = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const planner = _M0MP411zhanshishan9liwenfuel3src4plan7Planner3new(cm, n_imp_f);
  const total_charge = new _M0TPB8MutLocalGiE(0);
  const max_seg = new _M0TPB8MutLocalGiE(0);
  const dyn_grow_n = new _M0TPB8MutLocalGiE(0);
  const dyn_bulk8_n = new _M0TPB8MutLocalGiE(0);
  const dyn_bulk1_n = new _M0TPB8MutLocalGiE(0);
  const flat_table = new _M0TPB8MutLocalGiE(0);
  const warnings = [];
  const new_codes = [];
  const fi = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (fi.val < m.codes.length) {
      const body = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, fi.val);
      const fp = _M0MP411zhanshishan9liwenfuel3src4plan7Planner10plan__func(planner, fi.val, body);
      const _bind$10 = fp.dynamic_sites;
      const _bind$11 = _bind$10.length;
      let _tmp$7 = 0;
      while (true) {
        const _ = _tmp$7;
        if (_ < _bind$11) {
          const _foreach_element = _bind$10[_];
          let opcode;
          _L: {
            const _opcode = _foreach_element._1;
            opcode = _opcode;
            break _L;
          }
          _L$2: {
            _L$3: {
              switch (opcode) {
                case 64: {
                  dyn_grow_n.val = dyn_grow_n.val + 1 | 0;
                  break;
                }
                case 64522: {
                  break _L$3;
                }
                case 64523: {
                  break _L$3;
                }
                case 64520: {
                  break _L$3;
                }
                case 64524: {
                  dyn_bulk1_n.val = dyn_bulk1_n.val + 1 | 0;
                  break;
                }
                default: {
                  flat_table.val = flat_table.val + 1 | 0;
                }
              }
              break _L$2;
            }
            dyn_bulk8_n.val = dyn_bulk8_n.val + 1 | 0;
          }
          _tmp$7 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$12 = cfg.dynamic;
      let is_reject;
      if (_bind$12 === 1) {
        is_reject = true;
      } else {
        is_reject = false;
      }
      if (is_reject && fp.dynamic_sites.length > 0) {
        return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported("dynamic-cost instruction with --dynamic reject", 0));
      }
      const rewritten = _M0FP411zhanshishan9liwenfuel3src10instrument13rewrite__func(body, fp, idx, cfg);
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(rewritten.locals, rewritten.instrs));
      total_charge.val = total_charge.val + fp.segments.length | 0;
      if (fp.max_segment_cost > max_seg.val) {
        max_seg.val = fp.max_segment_cost;
      }
      fi.val = fi.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (flat_table.val > 0) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(warnings, "table.grow/fill 按固定权重计费，未随 n 增长（LIM-3）");
  }
  const dropped_debug = new _M0TPB8MutLocalGiE(0);
  const _bind$10 = m.customs;
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const c = _bind$10[_];
      if (_M0FP411zhanshishan9liwenfuel3src10instrument18is__debug__section(c.name)) {
        dropped_debug.val = dropped_debug.val + 1 | 0;
      }
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (dropped_debug.val > 0) {
    if (cfg.keep_debug) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(warnings, `保留了 ${_M0MPC13int3Int18to__string_2einner(dropped_debug.val, 10)} 个调试节；插桩后其字节偏移已失效`);
    } else {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(warnings, `丢弃了 ${_M0MPC13int3Int18to__string_2einner(dropped_debug.val, 10)} 个 .debug_* 自定义节（--keep-debug 可保留）`);
    }
  }
  const out = _M0FP411zhanshishan9liwenfuel3src10instrument11append__abi(m, idx, cfg, new_codes);
  const base_bytes = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(out);
  const orig_sha = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(input);
  const erased_sha = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(_M0FP411zhanshishan9liwenfuel3src10instrument20encode__erased__view(m, out));
  const _bind$12 = cfg.cert;
  let with_cert;
  if (_bind$12 === true) {
    const cert = new _M0TP411zhanshishan9liwenfuel3src4cert11Certificate("LFS-1", _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(cm), _M0FP411zhanshishan9liwenfuel3src10instrument12policy__name(cfg.policy), _M0FP411zhanshishan9liwenfuel3src10instrument10emit__name(cfg.emit), cfg.start_fuel, _M0MPC15int645Int649from__int(max_seg.val), orig_sha, erased_sha, "liwenfuel@0.1.0");
    const customs = [];
    const _bind$13 = out.customs;
    const _bind$14 = _bind$13.length;
    let _tmp$8 = 0;
    while (true) {
      const _ = _tmp$8;
      if (_ < _bind$14) {
        const c = _bind$13[_];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
        _tmp$8 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, new _M0TP411zhanshishan9liwenfuel3src4wasm6Custom("liwenfuel.cert", _M0MP411zhanshishan9liwenfuel3src4cert11Certificate9to__bytes(cert)));
    with_cert = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(out.types, out.imports, out.funcs, out.globals, out.exports, out.start, out.codes, out.passthrough, customs));
  } else {
    with_cert = base_bytes;
  }
  const bytes = with_cert;
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src10instrument16InstrumentResultRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(new _M0TP411zhanshishan9liwenfuel3src10instrument16InstrumentResult(bytes, total_charge.val, max_seg.val, dyn_grow_n.val, dyn_bulk8_n.val, dyn_bulk1_n.val, flat_table.val, warnings, m.funcs.length, bytes.length));
}
function _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default() {
  return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(false, _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), "__lf_", false);
}
function _M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, func_index, want) {
  const n_imp_f = _M0MP411zhanshishan9liwenfuel3src4wasm6Module21imported__func__count(m);
  if (func_index < n_imp_f) {
    const k = new _M0TPB8MutLocalGiE(0);
    const _bind$8 = m.imports;
    const _bind$9 = _bind$8.length;
    let _tmp$6 = 0;
    while (true) {
      const _ = _tmp$6;
      if (_ < _bind$9) {
        const imp = _bind$8[_];
        if (_M0IPC14byte4BytePB2Eq5equal(imp.kind, 0)) {
          if (k.val === func_index) {
            if (imp.desc >= 0 && imp.desc < m.types.length) {
              return $bytes_equal(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.types, imp.desc), want);
            }
          }
          k.val = k.val + 1 | 0;
        }
        _tmp$6 = _ + 1 | 0;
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
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, 0, "ABI export missing"));
    return undefined;
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.fuel_get, $bytes_literal$2)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.fuel_get, -1, "fuel_get signature mismatch"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.fuel_set, $bytes_literal$3)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.fuel_set, -1, "fuel_set signature mismatch"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify21export__signature__ok(m, abi.status, $bytes_literal$4)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", abi.status, -1, "status signature mismatch"));
  }
  if (abi.fuel_global < 0 || abi.status_global < 0) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "ABI globals missing"));
    return undefined;
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify10global__ok(m, abi.fuel_global, 126)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "G_FUEL type or mutability wrong"));
  }
  if (!_M0FP411zhanshishan9liwenfuel3src6verify10global__ok(m, abi.status_global, 127)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-101", -1, -1, "G_STATUS type or mutability wrong"));
  }
  if (!abi.exhaust_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.exhaust_func, -1, "F_EXHAUST body mismatch"));
  }
  if (!abi.fuel_get_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.fuel_get, -1, "fuel_get body mismatch"));
  }
  if (!abi.fuel_set_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.fuel_set, -1, "fuel_set body mismatch"));
  }
  if (!abi.status_body_ok) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-102", abi.status, -1, "status body mismatch"));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v2(scan, func_index, cfg, violations) {
  const used = _M0MPC15array5Array4makeGbE(scan.charges.length, false);
  const _bind$8 = scan.segments;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const seg = _bind$8[_];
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
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-201", func_index, seg.start, "missing charge point at segment start"));
      } else {
        _M0MPC15array5Array3setGbE(used, found.val, true);
        if (cfg.check_lazy && ((seg.is_loop_head || seg.is_entry) && !_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, found.val).has_check)) {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-204", func_index, seg.start, "missing check at loop head or function entry"));
        }
        const amount = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, found.val).amount;
        if (cfg.exact) {
          if (BigInt.asUintN(64, amount) !== BigInt.asUintN(64, BigInt.asUintN(64, BigInt(seg.cost)))) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-202", func_index, seg.start, `charge amount ${_M0MPC15int645Int6418to__string_2einner(amount, 10)} != segment cost ${_M0MPC13int3Int18to__string_2einner(seg.cost, 10)}`));
          }
        } else {
          if (BigInt.asIntN(64, amount) < BigInt.asIntN(64, BigInt.asUintN(64, BigInt(seg.cost)))) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-202", func_index, seg.start, `charge amount ${_M0MPC15int645Int6418to__string_2einner(amount, 10)} < segment cost ${_M0MPC13int3Int18to__string_2einner(seg.cost, 10)}`));
          }
        }
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const c = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (c.val < scan.charges.length) {
      if (!_M0MPC15array5Array2atGbE(used, c.val)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-203", func_index, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(scan.charges, c.val).pos, "stray charge fragment"));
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
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", -1, -1, "function count mismatch after erase"));
    return undefined;
  }
  const fi = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (fi.val < n) {
      const a = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.codes, fi.val).instrs;
      const b = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, fi.val);
      if (a.length !== b.length) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, -1, `instruction count mismatch after erase: ${_M0MPC13int3Int18to__string_2einner(a.length, 10)} vs ${_M0MPC13int3Int18to__string_2einner(b.length, 10)}`));
      } else {
        const i = new _M0TPB8MutLocalGiE(0);
        while (true) {
          if (i.val < a.length) {
            if (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).opcode !== _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i.val).opcode || !_M0FP411zhanshishan9liwenfuel3src6verify10imm__equal(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).imm, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i.val).imm)) {
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i.val).offset, `instruction mismatch at index ${_M0MPC13int3Int18to__string_2einner(i.val, 10)}`));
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
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", fi.val, -1, "locals mismatch"));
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
      const _bind$8 = _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, g.val);
      const _bind$9 = _bind$8.length;
      let _tmp$6 = 0;
      while (true) {
        const _ = _tmp$6;
        if (_ < _bind$9) {
          const instr = _bind$8[_];
          if (instr.opcode === 35 || instr.opcode === 36) {
            let i;
            _L: {
              _L$2: {
                const _bind$10 = instr.imm;
                if (_bind$10.$tag === 2) {
                  const _Idx = _bind$10;
                  const _i = _Idx._0;
                  i = _i;
                  break _L$2;
                }
                break _L;
              }
              if (i === abi.fuel_global || i === abi.status_global) {
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-302", g.val, instr.offset, "original code accesses ABI global"));
              }
            }
          }
          _tmp$6 = _ + 1 | 0;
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
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original exports removed"));
  } else {
    const e = new _M0TPB8MutLocalGiE(0);
    while (true) {
      if (e.val < n_exp) {
        if (_M0IP016_24default__implPB2Eq10not__equalGsE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.exports, e.val).name, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).name) || _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrumented.exports, e.val).index !== _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).index) {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, `export prefix changed: ${_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(orig.exports, e.val).name}`));
        }
        e.val = e.val + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  }
  if (instrumented.funcs.length < orig.funcs.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original functions removed"));
  }
  if (instrumented.globals.length < orig.globals.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original globals removed"));
  }
  if (instrumented.types.length < orig.types.length) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-303", -1, -1, "original types removed"));
    return;
  } else {
    return;
  }
}
function _M0FP411zhanshishan9liwenfuel3src6verify9check__v4(instrumented, original, rule_id, erased_sha256, violations) {
  const cert_payload = new _M0TPB8MutLocalGOzE(undefined);
  const _bind$8 = instrumented.customs;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const c = _bind$8[_];
      if (c.name === "liwenfuel.cert") {
        cert_payload.val = c.payload;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  let payload;
  _L: {
    const _bind$10 = cert_payload.val;
    if (_bind$10 === undefined) {
      return;
    } else {
      const _Some = _bind$10;
      const _payload = _Some;
      payload = _payload;
      break _L;
    }
  }
  let cert;
  _L$2: {
    const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4cert18parse__certificate(payload);
    if (_bind$10 === undefined) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate is malformed"));
      return;
    } else {
      const _Some = _bind$10;
      const _cert = _Some;
      cert = _cert;
      break _L$2;
    }
  }
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(cert.rule_id, rule_id)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, `certificate rule_id mismatch: ${cert.rule_id} vs ${rule_id}`));
  }
  if (_M0IP016_24default__implPB2Eq10not__equalGsE(cert.erased_sha256, erased_sha256)) {
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate erased_sha256 mismatch"));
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
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-401", -1, -1, "certificate orig_sha256 mismatch"));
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
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, i.val).locals, _M0MPC15array5Array2atGRPB5ArrayGRP411zhanshishan9liwenfuel3src4wasm5InstrEE(erased_bodies, i.val)));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const customs = [];
  const _bind$8 = m.customs;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const c = _bind$8[_];
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(c.name, "liwenfuel.cert")) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
      }
      _tmp$6 = _ + 1 | 0;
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
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, _M0FP411zhanshishan9liwenfuel3src6verify10instr__sig(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).imm));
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
  const _bind$8 = 0;
  const _bind$9 = a.length;
  let _tmp$6 = _bind$8;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$9) {
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(a, i), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(b, i))) {
        return false;
      }
      _tmp$6 = i + 1 | 0;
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
  const _bind$8 = m.exports;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const e = _bind$8[_];
      if (e.name === name && _M0IPC14byte4BytePB2Eq5equal(e.kind, 0)) {
        return e.index;
      }
      _tmp$6 = _ + 1 | 0;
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
    const _tmp$6 = a.val;
    a.val = new _M0TP411zhanshishan9liwenfuel3src6verify3Abi(_tmp$6.constants_ok, _tmp$6.fuel_global, _tmp$6.status_global, _tmp$6.exhaust_func, _tmp$6.dyn_grow, _tmp$6.dyn_bulk8, _tmp$6.dyn_bulk1, _tmp$6.fuel_get, _tmp$6.fuel_set, _tmp$6.status, _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base), _M0FP411zhanshishan9liwenfuel3src6verify15expect__exhaust()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 1 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__get()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 2 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__fuel__set()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 3 | 0), _M0FP411zhanshishan9liwenfuel3src6verify14expect__status()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 4 | 0), _M0FP411zhanshishan9liwenfuel3src6verify17expect__dyn__grow()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 5 | 0), _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk8()), _M0FP411zhanshishan9liwenfuel3src6verify13body__matches(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base + 6 | 0), _M0FP411zhanshishan9liwenfuel3src6verify18expect__dyn__bulk1()));
  }
  return a.val;
}
function _M0FP411zhanshishan9liwenfuel3src6verify13contains__int(xs, v) {
  const _bind$8 = xs.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const x = xs[_];
      if (x === v) {
        return true;
      }
      _tmp$6 = _ + 1 | 0;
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
    const _bind$8 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
    if (_bind$8.$tag === 6) {
      const _I64 = _bind$8;
      const _v = _I64._0;
      amount = _v;
    } else {
      amount = 0n;
    }
    let zero;
    let v;
    _L: {
      _L$2: {
        const _bind$9 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 5 | 0).imm;
        if (_bind$9.$tag === 6) {
          const _I64 = _bind$9;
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
    const _bind$8 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
    if (_bind$8.$tag === 6) {
      const _I64 = _bind$8;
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
        const _bind$8 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i + 1 | 0).imm;
        if (_bind$8.$tag === 6) {
          const _I64 = _bind$8;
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
        const _bind$8 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i).imm;
        if (_bind$8.$tag === 2) {
          const _Idx = _bind$8;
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
      const _bind$8 = instr.imm;
      if (_bind$8.$tag === 2) {
        const _Idx = _bind$8;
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
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(out, new _M0TP411zhanshishan9liwenfuel3src6verify6SegReq(start, cost, is_loop, is_entry));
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
          const _bind$8 = _M0FP411zhanshishan9liwenfuel3src6verify15match__fragment(instrs, i.val, fuel_global, status_global, exhaust_func, dyn_funcs);
          if (_bind$8 === undefined) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(erased, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
            i.val = i.val + 1 | 0;
          } else {
            const _Some = _bind$8;
            const _frag = _Some;
            frag = _frag;
            break _L$2;
          }
          break _L;
        }
        if (frag.kind === "dyn") {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(dyn_calls, { _0: erased.length, _1: frag.target });
        } else {
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(charges, new _M0TP411zhanshishan9liwenfuel3src6verify6Charge(erased.length, frag.amount, frag.kind === "eager" || frag.kind === "check"));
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
  const _bind$8 = segments.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$8) {
      const s = segments[_];
      if (s.cost > max_seg_mut.val) {
        max_seg_mut.val = s.cost;
      }
      _tmp$6 = _ + 1 | 0;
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
      const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(instrumented);
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        m = _ok._0;
      } else {
        const _err = _bind$8;
        _try_err = _err._0;
        break _L$2;
      }
      break _L;
    }
    const err = _try_err;
    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(err), -1, _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(err), _M0MP411zhanshishan9liwenfuel3src4wasm7LfError8describe(err)));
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
        const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(orig_bytes);
        if (_bind$8.$tag === 1) {
          const _ok = _bind$8;
          orig = _ok._0;
        } else {
          const _err = _bind$8;
          _try_err$2 = _err._0;
          break _L$5;
        }
        break _L$4;
      }
      const err = _try_err$2;
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(violations, new _M0TP411zhanshishan9liwenfuel3src6verify9Violation("VF-301", -1, _M0MP411zhanshishan9liwenfuel3src4wasm7LfError6offset(err), `original undecodable: ${_M0MP411zhanshishan9liwenfuel3src4wasm7LfError8describe(err)}`));
      return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(false, violations, n_orig_funcs, total_charges.val, max_seg.val, true, "");
    }
    _M0FP411zhanshishan9liwenfuel3src6verify9check__v3(orig, m, erased_bodies, abi, violations);
    erased_sha.val = _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(_M0FP411zhanshishan9liwenfuel3src6verify14encode__erased(m, erased_bodies));
  }
  _M0FP411zhanshishan9liwenfuel3src6verify9check__v4(m, original, _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(cfg.cost), erased_sha.val, violations);
  return new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyReport(violations.length === 0, violations, n_orig_funcs, total_charges.val, max_seg.val, !(original === undefined), erased_sha.val);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, id, payload) {
  _M0MPC15array5Array4pushGyE(res, id);
  const _bind$8 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(payload.length));
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = payload.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$10) {
      const b = payload[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      return;
    }
  }
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module(body, with_memory, with_start, export_name) {
  const res = [];
  const _bind$8 = _M0MPC15bytes5Bytes9to__array($bytes_literal$7);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = _M0MPC15bytes5Bytes9to__array($bytes_literal$8);
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const b = _bind$10[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0MPC15bytes5Bytes9to__array($bytes_literal$9);
  const _bind$13 = _bind$12.length;
  let _tmp$8 = 0;
  while (true) {
    const _ = _tmp$8;
    if (_ < _bind$13) {
      const b = _bind$12[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$8 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (with_memory) {
    const _bind$14 = _M0MPC15bytes5Bytes9to__array($bytes_literal$10);
    const _bind$15 = _bind$14.length;
    let _tmp$9 = 0;
    while (true) {
      const _ = _tmp$9;
      if (_ < _bind$15) {
        const b = _bind$14[_];
        _M0MPC15array5Array4pushGyE(res, b);
        _tmp$9 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
  }
  const name_bytes = _M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView(export_name, 0, export_name.length), false);
  const payload = [];
  _M0MPC15array5Array4pushGyE(payload, 1);
  const _bind$14 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(name_bytes.length));
  const _bind$15 = _bind$14.length;
  let _tmp$9 = 0;
  while (true) {
    const _ = _tmp$9;
    if (_ < _bind$15) {
      const b = _bind$14[_];
      _M0MPC15array5Array4pushGyE(payload, b);
      _tmp$9 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$16 = _M0MPC15bytes5Bytes9to__array(name_bytes);
  const _bind$17 = _bind$16.length;
  let _tmp$10 = 0;
  while (true) {
    const _ = _tmp$10;
    if (_ < _bind$17) {
      const b = _bind$16[_];
      _M0MPC15array5Array4pushGyE(payload, b);
      _tmp$10 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGyE(payload, 0);
  _M0MPC15array5Array4pushGyE(payload, 0);
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 7, payload);
  if (with_start) {
    _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 8, [0]);
  }
  const fb = [];
  _M0MPC15array5Array4pushGyE(fb, 0);
  const _bind$18 = _M0MPC15bytes5Bytes9to__array(body);
  const _bind$19 = _bind$18.length;
  let _tmp$11 = 0;
  while (true) {
    const _ = _tmp$11;
    if (_ < _bind$19) {
      const b = _bind$18[_];
      _M0MPC15array5Array4pushGyE(fb, b);
      _tmp$11 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const code_payload = [];
  _M0MPC15array5Array4pushGyE(code_payload, 1);
  const _bind$20 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(fb.length));
  const _bind$21 = _bind$20.length;
  let _tmp$12 = 0;
  while (true) {
    const _ = _tmp$12;
    if (_ < _bind$21) {
      const b = _bind$20[_];
      _M0MPC15array5Array4pushGyE(code_payload, b);
      _tmp$12 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$22 = fb.length;
  let _tmp$13 = 0;
  while (true) {
    const _ = _tmp$13;
    if (_ < _bind$22) {
      const b = fb[_];
      _M0MPC15array5Array4pushGyE(code_payload, b);
      _tmp$13 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 10, code_payload);
  return _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(res, 0, res.length));
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify(body, with_memory) {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module(body, with_memory, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  return new _M0DTPC16result6ResultGRP411zhanshishan9liwenfuel3src6verify12VerifyReportRPC15error5ErrorE2Ok(_M0FP411zhanshishan9liwenfuel3src6verify6verify(out.bytes, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default()));
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__0() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$11, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:4:3-4:20@zhanshishan/liwenfuel");
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    _ok._0;
  } else {
    return _bind$9;
  }
  const _bind$10 = _M0FPC15debug10assert__eqGiE(r.violations.length, 0, undefined, "tests/integration/verify_test.mbt:5:3-5:38@zhanshishan/liwenfuel");
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _ok._0;
  } else {
    return _bind$10;
  }
  return _M0FPC15debug10assert__eqGiE(r.charge_points, 1, undefined, "tests/integration/verify_test.mbt:6:3-6:32@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__1() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$12, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:13:3-13:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__2() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$13, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:19:3-19:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__3() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$14, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:25:3-25:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__4() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$15, true);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:31:3-31:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__5() {
  const _bind$8 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test23instrument__and__verify($bytes_literal$16, false);
  let r;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r = _ok._0;
  } else {
    return _bind$8;
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:37:3-37:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, code) {
  const _bind$8 = r.violations;
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const v = _bind$8[_];
      if (v.code === code) {
        return true;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return false;
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__6() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(10);
  while (true) {
    if (i.val < _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs, i.val));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const codes = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).locals, new_instrs));
  const k = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (k.val < m.codes.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, k.val));
      k.val = k.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$10 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/verify_test.mbt:71:3-71:21@zhanshishan/liwenfuel");
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _ok._0;
  } else {
    return _bind$10;
  }
  const _bind$11 = _M0FPB12assert__true(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-201"), undefined, "tests/integration/verify_test.mbt:73:3-73:42@zhanshishan/liwenfuel");
  if (_bind$11.$tag === 1) {
    const _ok = _bind$11;
    _ok._0;
  } else {
    return _bind$11;
  }
  return _M0FPB12assert__true(!_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-301"), undefined, "tests/integration/verify_test.mbt:75:3-75:43@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__7() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const instrs = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrs.length) {
      if (i.val === 1) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).name, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(2n), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).offset));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const codes = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).locals, new_instrs));
  const k = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (k.val < m.codes.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, k.val));
      k.val = k.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$10 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/verify_test.mbt:107:3-107:21@zhanshishan/liwenfuel");
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _ok._0;
  } else {
    return _bind$10;
  }
  return _M0FPB12assert__true(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-202"), undefined, "tests/integration/verify_test.mbt:108:3-108:42@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__8() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const base = m.funcs.length - 7 | 0;
  const body = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base);
  const new_instrs = [];
  const _bind$10 = body.instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      if (x.opcode !== 0) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const codes = _M0MPC15array5Array4copyGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes);
  _M0MPC15array5Array3setGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(codes, base, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(body.locals, new_instrs));
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$12 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/verify_test.mbt:132:3-132:21@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  return _M0FPB12assert__true(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-102"), undefined, "tests/integration/verify_test.mbt:133:3-133:42@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test43____test__7665726966795f746573742e6d6274__9() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const new_instrs = [];
  const _bind$10 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      if (x.opcode === 106) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(107, "i32.sub", _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__, x.offset));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const codes = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).locals, new_instrs));
  const k = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (k.val < m.codes.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, k.val));
      k.val = k.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$12 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/verify_test.mbt:162:3-162:21@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  return _M0FPB12assert__true(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-301"), undefined, "tests/integration/verify_test.mbt:163:3-163:42@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44____test__7665726966795f746573742e6d6274__10() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const exports = [];
  const _bind$10 = m.exports;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const e = _bind$10[_];
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(e.name, "__lf_status")) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, e);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, exports, m.start, m.codes, m.passthrough, m.customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, undefined, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$12 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/verify_test.mbt:183:3-183:21@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  return _M0FPB12assert__true(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14has__violation(r, "VF-101"), undefined, "tests/integration/verify_test.mbt:184:3-184:42@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44____test__7665726966795f746573742e6d6274__11() {
  const res = [];
  const _bind$8 = _M0MPC15bytes5Bytes9to__array($bytes_literal$7);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = _M0MPC15bytes5Bytes9to__array($bytes_literal$8);
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const b = _bind$10[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0MPC15bytes5Bytes9to__array($bytes_literal$9);
  const _bind$13 = _bind$12.length;
  let _tmp$8 = 0;
  while (true) {
    const _ = _tmp$8;
    if (_ < _bind$13) {
      const b = _bind$12[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$8 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const nm = _M0FPC28encoding4utf814encode_2einner(new _M0TPC16string10StringView("run", 0, 3), false);
  const ep = [1];
  const _bind$14 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(nm.length));
  const _bind$15 = _bind$14.length;
  let _tmp$9 = 0;
  while (true) {
    const _ = _tmp$9;
    if (_ < _bind$15) {
      const b = _bind$14[_];
      _M0MPC15array5Array4pushGyE(ep, b);
      _tmp$9 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$16 = _M0MPC15bytes5Bytes9to__array(nm);
  const _bind$17 = _bind$16.length;
  let _tmp$10 = 0;
  while (true) {
    const _ = _tmp$10;
    if (_ < _bind$17) {
      const b = _bind$16[_];
      _M0MPC15array5Array4pushGyE(ep, b);
      _tmp$10 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array4pushGyE(ep, 0);
  _M0MPC15array5Array4pushGyE(ep, 0);
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 7, ep);
  const fb = [1, 1, 127];
  const _bind$18 = _M0MPC15bytes5Bytes9to__array($bytes_literal$18);
  const _bind$19 = _bind$18.length;
  let _tmp$11 = 0;
  while (true) {
    const _ = _tmp$11;
    if (_ < _bind$19) {
      const b = _bind$18[_];
      _M0MPC15array5Array4pushGyE(fb, b);
      _tmp$11 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const cp = [1];
  const _bind$20 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(fb.length));
  const _bind$21 = _bind$20.length;
  let _tmp$12 = 0;
  while (true) {
    const _ = _tmp$12;
    if (_ < _bind$21) {
      const b = _bind$20[_];
      _M0MPC15array5Array4pushGyE(cp, b);
      _tmp$12 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$22 = fb.length;
  let _tmp$13 = 0;
  while (true) {
    const _ = _tmp$13;
    if (_ < _bind$22) {
      const b = fb[_];
      _M0MPC15array5Array4pushGyE(cp, b);
      _tmp$13 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 10, cp);
  const input = _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(res, 0, res.length));
  const _bind$23 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$23.$tag === 1) {
    const _ok = _bind$23;
    out = _ok._0;
  } else {
    return _bind$23;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(out.bytes, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/verify_test.mbt:225:3-225:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__0() {
  const seed = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const bytes = _M0MPC15bytes5Bytes9to__array(seed);
  const n = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (n.val <= bytes.length) {
      const prefix = [];
      const i = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (i.val < n.val) {
          _M0MPC15array5Array4pushGyE(prefix, _M0MPC15array5Array2atGyE(bytes, i.val));
          i.val = i.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      let _r;
      let _try_err;
      _L: {
        _L$2: {
          const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(_M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(prefix, 0, prefix.length)));
          let _bind$9;
          if (_bind$8.$tag === 1) {
            const _ok = _bind$8;
            _bind$9 = _ok._0;
          } else {
            const _err = _bind$8;
            _try_err = _err._0;
            break _L$2;
          }
          _r = 1;
          break _L;
        }
        _r = 0;
      }
      n.val = n.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(true, undefined, "tests/integration/robustness_test.mbt:23:3-23:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__1() {
  const seed = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const bytes = _M0MPC15bytes5Bytes9to__array(seed);
  const pos = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (pos.val < bytes.length) {
      const mutated = _M0MPC15array5Array4copyGyE(bytes);
      _M0MPC15array5Array3setGyE(mutated, pos.val, (_M0MPC15array5Array2atGyE(mutated, pos.val) ^ 255) & 255);
      let _r;
      let _try_err;
      _L: {
        _L$2: {
          const _bind$8 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(_M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(mutated, 0, mutated.length)));
          let _bind$9;
          if (_bind$8.$tag === 1) {
            const _ok = _bind$8;
            _bind$9 = _ok._0;
          } else {
            const _err = _bind$8;
            _try_err = _err._0;
            break _L$2;
          }
          let _s;
          let _try_err$2;
          _L$3: {
            _L$4: {
              const _bind$10 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(_M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(mutated, 0, mutated.length)), _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
              let _bind$11;
              if (_bind$10.$tag === 1) {
                const _ok = _bind$10;
                _bind$11 = _ok._0;
              } else {
                const _err = _bind$10;
                _try_err$2 = _err._0;
                break _L$4;
              }
              _s = 1;
              break _L$3;
            }
            _s = 0;
          }
          _r = 1;
          break _L;
        }
        _r = 0;
      }
      pos.val = pos.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(true, undefined, "tests/integration/robustness_test.mbt:48:3-48:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__2() {
  const depth = 1500;
  const body = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < depth) {
      _M0MPC15array5Array4pushGyE(body, 2);
      _M0MPC15array5Array4pushGyE(body, 64);
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  i.val = 0;
  while (true) {
    if (i.val < depth) {
      _M0MPC15array5Array4pushGyE(body, 11);
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const res = [];
  const _bind$8 = _M0MPC15bytes5Bytes9to__array($bytes_literal$7);
  const _bind$9 = _bind$8.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$9) {
      const b = _bind$8[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = _M0MPC15bytes5Bytes9to__array($bytes_literal$8);
  const _bind$11 = _bind$10.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$11) {
      const b = _bind$10[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0MPC15bytes5Bytes9to__array($bytes_literal$9);
  const _bind$13 = _bind$12.length;
  let _tmp$8 = 0;
  while (true) {
    const _ = _tmp$8;
    if (_ < _bind$13) {
      const b = _bind$12[_];
      _M0MPC15array5Array4pushGyE(res, b);
      _tmp$8 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const fb = [0];
  const _bind$14 = body.length;
  let _tmp$9 = 0;
  while (true) {
    const _ = _tmp$9;
    if (_ < _bind$14) {
      const b = body[_];
      _M0MPC15array5Array4pushGyE(fb, b);
      _tmp$9 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const cp = [1];
  const _bind$15 = _M0MPC15bytes5Bytes9to__array(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__uleb32(fb.length));
  const _bind$16 = _bind$15.length;
  let _tmp$10 = 0;
  while (true) {
    const _ = _tmp$10;
    if (_ < _bind$16) {
      const b = _bind$15[_];
      _M0MPC15array5Array4pushGyE(cp, b);
      _tmp$10 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$17 = fb.length;
  let _tmp$11 = 0;
  while (true) {
    const _ = _tmp$11;
    if (_ < _bind$17) {
      const b = fb[_];
      _M0MPC15array5Array4pushGyE(cp, b);
      _tmp$11 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13push__section(res, 10, cp);
  const input = _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(res, 0, res.length));
  let code;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$18 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(input);
      if (_bind$18.$tag === 1) {
        const _ok = _bind$18;
        _ok._0;
      } else {
        const _err = _bind$18;
        _try_err = _err._0;
        break _L$2;
      }
      code = "ok";
      break _L;
    }
    const err = _try_err;
    code = _M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(err);
  }
  return _M0FPB12assert__true(code === "ok" || code === "LF-E005", undefined, "tests/integration/robustness_test.mbt:84:3-84:49@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test51____test__726f627573746e6573735f746573742e6d6274__3() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$13, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let r1;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    r1 = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let r2;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    r2 = _ok._0;
  } else {
    return _bind$9;
  }
  return _M0FPC15debug10assert__eqGzE(r1.bytes, r2.bytes, undefined, "tests/integration/robustness_test.mbt:92:3-92:32@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, instrs) {
  const codes = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).locals, instrs));
  const k = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (k.val < m.codes.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, k.val));
      k.val = k.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGzRPC15error5ErrorE2Ok(_M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs)));
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test16assert__rejected(instrumented, original, want) {
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(instrumented, original, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$8 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/mutation_test.mbt:30:3-30:21@zhanshishan/liwenfuel");
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _ok._0;
  } else {
    return _bind$8;
  }
  const hit = new _M0TPB8MutLocalGbE(false);
  const _bind$9 = r.violations;
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const v = _bind$9[_];
      if (v.code === want) {
        hit.val = true;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(hit.val, undefined, "tests/integration/mutation_test.mbt:37:3-37:19@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test19find__eager__starts(instrs) {
  const out = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if ((i.val + 9 | 0) < instrs.length) {
      if (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode === 35 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 2 | 0).opcode === 125 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 6 | 0).opcode === 83 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 7 | 0).opcode === 4 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 8 | 0).opcode === 16 && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 9 | 0).opcode === 11))))) {
        _M0MPC15array5Array4pushGiE(out, i.val);
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return out;
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__0() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$19, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const starts = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test19find__eager__starts(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs);
  const _bind$10 = _M0FPB12assert__true(starts.length >= 2, undefined, "tests/integration/mutation_test.mbt:63:3-63:36@zhanshishan/liwenfuel");
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _ok._0;
  } else {
    return _bind$10;
  }
  const _bind$11 = starts.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const start = starts[_];
      const kept = [];
      const i = new _M0TPB8MutLocalGiE(0);
      while (true) {
        if (i.val < _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs.length) {
          if (i.val >= start && i.val < (start + 10 | 0)) {
            i.val = i.val + 1 | 0;
            continue;
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(kept, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs, i.val));
          i.val = i.val + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      const _bind$12 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, kept);
      let mutated;
      if (_bind$12.$tag === 1) {
        const _ok = _bind$12;
        mutated = _ok._0;
      } else {
        return _bind$12;
      }
      const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
      const _bind$13 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/mutation_test.mbt:78:5-78:23@zhanshishan/liwenfuel");
      if (_bind$13.$tag === 1) {
        const _ok = _bind$13;
        _ok._0;
      } else {
        return _bind$13;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__1() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const instrs = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrs.length) {
      if (i.val === 1) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).name, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(2n), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).offset));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, new_instrs);
  let _tmp$6;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _tmp$6 = _ok._0;
  } else {
    return _bind$10;
  }
  return _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test16assert__rejected(_tmp$6, input, "VF-202");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__2() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const instrs = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < instrs.length) {
      if (i.val === 1) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).name, new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(4n), _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).offset));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
      }
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$10 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, new_instrs);
  let mutated;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    mutated = _ok._0;
  } else {
    return _bind$10;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$11 = _M0FPB12assert__true(r.ok, undefined, "tests/integration/mutation_test.mbt:121:3-121:20@zhanshishan/liwenfuel");
  if (_bind$11.$tag === 1) {
    const _ok = _bind$11;
    _ok._0;
  } else {
    return _bind$11;
  }
  const cfg = new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(true, _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), "__lf_", false);
  const r2 = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, cfg);
  return _M0FPB13assert__false(r2.ok, undefined, "tests/integration/mutation_test.mbt:130:3-130:22@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__3() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const base = m.funcs.length - 7 | 0;
  const body = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, base);
  const new_instrs = [];
  const _bind$10 = body.instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      if (x.opcode !== 0) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const codes = _M0MPC15array5Array4copyGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes);
  _M0MPC15array5Array3setGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(codes, base, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(body.locals, new_instrs));
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  return _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test16assert__rejected(mutated, input, "VF-102");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__4() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const new_instrs = [];
  const _bind$10 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      if (x.opcode === 106) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(107, "i32.sub", _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__, x.offset));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, new_instrs);
  let _tmp$7;
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _tmp$7 = _ok._0;
  } else {
    return _bind$12;
  }
  return _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test16assert__rejected(_tmp$7, input, "VF-301");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__5() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const fuel_global = (m.globals.length - 2 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m) | 0;
  const new_instrs = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(35, "global.get", new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(fuel_global), 0));
  const _bind$10 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, new_instrs);
  let mutated;
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    mutated = _ok._0;
  } else {
    return _bind$12;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  return _M0FPB13assert__false(r.ok, undefined, "tests/integration/mutation_test.mbt:187:3-187:21@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__6() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const exports = [];
  const _bind$10 = m.exports;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const e = _bind$10[_];
      if (_M0IP016_24default__implPB2Eq10not__equalGsE(e.name, "__lf_status")) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(exports, e);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, exports, m.start, m.codes, m.passthrough, m.customs));
  return _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test16assert__rejected(mutated, input, "VF-101");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test47____test__6d75746174696f6e5f746573742e6d6274__7() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$20, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const new_instrs = [];
  const _bind$10 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const x = _bind$10[_];
      if (x.opcode === 65) {
        const fg = (m.globals.length - 2 | 0) + _M0MP411zhanshishan9liwenfuel3src4wasm6Module23imported__global__count(m) | 0;
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(35, "global.get", new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(fg), 0));
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(66, "i64.const", new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3I64(1n), 0));
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(125, "i64.sub", _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm4None__, 0));
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, new _M0TP411zhanshishan9liwenfuel3src4wasm5Instr(36, "global.set", new _M0DTP411zhanshishan9liwenfuel3src4wasm3Imm3Idx(fg), 0));
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, x);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test14replace__func0(m, new_instrs);
  let mutated;
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    mutated = _ok._0;
  } else {
    return _bind$12;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$13 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/mutation_test.mbt:230:3-230:21@zhanshishan/liwenfuel");
  if (_bind$13.$tag === 1) {
    const _ok = _bind$13;
    _ok._0;
  } else {
    return _bind$13;
  }
  const stray = new _M0TPB8MutLocalGbE(false);
  const _bind$14 = r.violations;
  const _bind$15 = _bind$14.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$15) {
      const v = _bind$14[_];
      if (v.code === "VF-203") {
        stray.val = true;
      }
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(stray.val, undefined, "tests/integration/mutation_test.mbt:237:3-237:21@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__0() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$12, false, false, "run");
  const cfg = new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(1, 0, 100000000n, "__lf_", 0, false, true);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg);
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(out.bytes, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$9 = r.violations;
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const v = _bind$9[_];
      _M0FPB7printlnGsE(`${v.code} ${v.message}`);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/lazy_test.mbt:19:3-19:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__1() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const cfg = new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(1, 0, 100000000n, "__lf_", 0, false, true);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg);
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(out.bytes, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$9 = r.violations;
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const v = _bind$9[_];
      _M0FPB7printlnGsE(`${v.code} ${v.message}`);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/lazy_test.mbt:39:3-39:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test12verify__lazy(instrumented, original) {
  const cfg = new _M0TP411zhanshishan9liwenfuel3src6verify12VerifyConfig(false, _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), "__lf_", true);
  return _M0FP411zhanshishan9liwenfuel3src6verify6verify(instrumented, original, cfg);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__2() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$12, false, false, "run");
  const cfg = new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(1, 0, 100000000n, "__lf_", 0, false, false);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg);
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const r = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test12verify__lazy(out.bytes, input);
  const _bind$9 = r.violations;
  const _bind$10 = _bind$9.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$10) {
      const v = _bind$9[_];
      _M0FPB7printlnGsE(`${v.code} ${v.message}`);
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/lazy_test.mbt:72:3-72:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__6c617a795f746573742e6d6274__3() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$12, false, false, "run");
  const cfg = new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(1, 0, 100000000n, "__lf_", 0, false, false);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg);
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const instrs = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).instrs;
  const new_instrs = [];
  const i = new _M0TPB8MutLocalGiE(0);
  const removed_check = new _M0TPB8MutLocalGbE(false);
  while (true) {
    if (i.val < instrs.length) {
      if (!removed_check.val && ((i.val + 9 | 0) < instrs.length && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val).opcode === 35 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 2 | 0).opcode === 125 && (_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 6 | 0).opcode === 83 && _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + 7 | 0).opcode === 4))))) {
        const k = new _M0TPB8MutLocalGiE(0);
        while (true) {
          if (k.val < 4) {
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val + k.val | 0));
            k.val = k.val + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        i.val = i.val + 10 | 0;
        removed_check.val = true;
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(new_instrs, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(instrs, i.val));
        i.val = i.val + 1 | 0;
      }
      continue;
    } else {
      break;
    }
  }
  const codes = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, new _M0TP411zhanshishan9liwenfuel3src4wasm8FuncBody(_M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, 0).locals, new_instrs));
  const j = new _M0TPB8MutLocalGiE(1);
  while (true) {
    if (j.val < m.codes.length) {
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(codes, _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(m.codes, j.val));
      j.val = j.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, codes, m.passthrough, m.customs));
  const _bind$10 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(mutated);
  let mm;
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    mm = _ok._0;
  } else {
    return _bind$10;
  }
  const s2 = new _M0TPB8MutLocalGsE("");
  const kk = new _M0TPB8MutLocalGiE(0);
  const _bind$11 = _M0MPC15array5Array2atGRP411zhanshishan9liwenfuel3src4wasm8FuncBodyE(mm.codes, 0).instrs;
  const _bind$12 = _bind$11.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$12) {
      const i$2 = _bind$11[_];
      s2.val = `${s2.val}${_M0MPC13int3Int18to__string_2einner(kk.val, 10)}:${i$2.name} `;
      kk.val = kk.val + 1 | 0;
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0FPB7printlnGsE(`MUT: ${s2.val}`);
  const r = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test12verify__lazy(mutated, input);
  const _bind$13 = r.violations;
  const _bind$14 = _bind$13.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$14) {
      const v = _bind$13[_];
      _M0FPB7printlnGsE(`VIOL ${v.code} ${v.message}`);
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB13assert__false(r.ok, undefined, "tests/integration/lazy_test.mbt:137:3-137:21@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test53____test__64657465726d696e69736d5f746573742e6d6274__0() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$21, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  _M0FPB7printlnGsE(`GOLDEN_SHA256=${_M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(out.bytes)}`);
  _M0FPB7printlnGsE(`GOLDEN_BYTES=${_M0MPC13int3Int18to__string_2einner(out.bytes.length, 10)}`);
  return _M0FPB12assert__true(out.bytes.length > 0, undefined, "tests/integration/determinism_test.mbt:17:3-17:38@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__0() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const found = new _M0TPB8MutLocalGbE(false);
  const _bind$10 = m.customs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const c = _bind$10[_];
      if (c.name === "liwenfuel.cert") {
        found.val = true;
        let cert;
        _L: {
          _L$2: {
            const _bind$12 = _M0FP411zhanshishan9liwenfuel3src4cert18parse__certificate(c.payload);
            if (_bind$12 === undefined) {
              _M0FPC15abort5abortGuE("certificate should parse");
            } else {
              const _Some = _bind$12;
              const _cert = _Some;
              cert = _cert;
              break _L$2;
            }
            break _L;
          }
          const _bind$12 = _M0FPC15debug10assert__eqGsE(cert.spec, "LFS-1", undefined, "tests/integration/cert_test.mbt:12:11-12:40@zhanshishan/liwenfuel");
          if (_bind$12.$tag === 1) {
            const _ok = _bind$12;
            _ok._0;
          } else {
            return _bind$12;
          }
          const _bind$13 = _M0FPC15debug10assert__eqGsE(cert.policy, "eager", undefined, "tests/integration/cert_test.mbt:13:11-13:42@zhanshishan/liwenfuel");
          if (_bind$13.$tag === 1) {
            const _ok = _bind$13;
            _ok._0;
          } else {
            return _bind$13;
          }
          const _bind$14 = _M0FPC15debug10assert__eqGsE(cert.emit, "inline", undefined, "tests/integration/cert_test.mbt:14:11-14:41@zhanshishan/liwenfuel");
          if (_bind$14.$tag === 1) {
            const _ok = _bind$14;
            _ok._0;
          } else {
            return _bind$14;
          }
          const _bind$15 = _M0FPC15debug10assert__eqGlE(cert.start_fuel, 100000000n, undefined, "tests/integration/cert_test.mbt:15:11-15:49@zhanshishan/liwenfuel");
          if (_bind$15.$tag === 1) {
            const _ok = _bind$15;
            _ok._0;
          } else {
            return _bind$15;
          }
          const _bind$16 = _M0FPC15debug10assert__eqGsE(cert.orig_sha256, _M0FP411zhanshishan9liwenfuel3src4cert11sha256__hex(input), undefined, "tests/integration/cert_test.mbt:16:11-16:63@zhanshishan/liwenfuel");
          if (_bind$16.$tag === 1) {
            const _ok = _bind$16;
            _ok._0;
          } else {
            return _bind$16;
          }
        }
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const _bind$12 = _M0FPB12assert__true(found.val, undefined, "tests/integration/cert_test.mbt:22:3-22:21@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(out.bytes, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  return _M0FPB12assert__true(r.ok, undefined, "tests/integration/cert_test.mbt:25:3-25:20@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__1() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$11, false, false, "run");
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, _M0MP411zhanshishan9liwenfuel3src10instrument6Config7default());
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const customs = [];
  const _bind$10 = m.customs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const c = _bind$10[_];
      if (c.name === "liwenfuel.cert") {
        const arr = _M0MPC15bytes5Bytes9to__array(c.payload);
        const k = new _M0TPB8MutLocalGiE(0);
        while (true) {
          if (k.val < arr.length) {
            if (_M0IPC14byte4BytePB2Eq5equal(_M0MPC15array5Array2atGyE(arr, k.val), 101)) {
              _M0MPC15array5Array3setGyE(arr, k.val, 120);
              break;
            }
            k.val = k.val + 1 | 0;
            continue;
          } else {
            break;
          }
        }
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, new _M0TP411zhanshishan9liwenfuel3src4wasm6Custom(c.name, _M0MPC15bytes5Bytes11from__array(new _M0TPB9ArrayViewGyE(arr, 0, arr.length))));
      } else {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm5InstrE(customs, c);
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const mutated = _M0FP411zhanshishan9liwenfuel3src4wasm14encode__module(new _M0TP411zhanshishan9liwenfuel3src4wasm6Module(m.types, m.imports, m.funcs, m.globals, m.exports, m.start, m.codes, m.passthrough, customs));
  const r = _M0FP411zhanshishan9liwenfuel3src6verify6verify(mutated, input, _M0MP411zhanshishan9liwenfuel3src6verify12VerifyConfig7default());
  const _bind$12 = _M0FPB13assert__false(r.ok, undefined, "tests/integration/cert_test.mbt:58:3-58:21@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  const has_401 = new _M0TPB8MutLocalGbE(false);
  const _bind$13 = r.violations;
  const _bind$14 = _bind$13.length;
  let _tmp$7 = 0;
  while (true) {
    const _ = _tmp$7;
    if (_ < _bind$14) {
      const v = _bind$13[_];
      if (v.code === "VF-401") {
        has_401.val = true;
      }
      _tmp$7 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB12assert__true(has_401.val, undefined, "tests/integration/cert_test.mbt:65:3-65:23@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test39____test__636572745f746573742e6d6274__2() {
  const input = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test13build__module($bytes_literal$17, false, false, "run");
  const cfg = new _M0TP411zhanshishan9liwenfuel3src10instrument6Config(0, 0, 100000000n, "__lf_", 0, false, false);
  const _bind$8 = _M0FP411zhanshishan9liwenfuel3src10instrument10instrument(input, cfg);
  let out;
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    out = _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FP411zhanshishan9liwenfuel3src4wasm14decode__module(out.bytes);
  let m;
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    m = _ok._0;
  } else {
    return _bind$9;
  }
  const has_cert = new _M0TPB8MutLocalGbE(false);
  const _bind$10 = m.customs;
  const _bind$11 = _bind$10.length;
  let _tmp$6 = 0;
  while (true) {
    const _ = _tmp$6;
    if (_ < _bind$11) {
      const c = _bind$10[_];
      if (c.name === "liwenfuel.cert") {
        has_cert.val = true;
      }
      _tmp$6 = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return _M0FPB13assert__false(has_cert.val, undefined, "tests/integration/cert_test.mbt:88:3-88:25@zhanshishan/liwenfuel");
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBit__Async__Test__Driver__ImplE(_discard_) {}
function _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__escape__json(value) {
  const buf = _M0MPB13StringBuilder21StringBuilder_2einner((Math.imul(value.length, 2) | 0) + 4 | 0);
  _M0IPB13StringBuilderPB6Logger11write__char(buf, 34);
  const start = new _M0TPB8MutLocalGiE(0);
  const _bind$8 = 0;
  const _bind$9 = value.length;
  let _tmp$6 = _bind$8;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$9) {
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
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0IP016_24default__implPB6Logger16write__substringGRPB13StringBuilderE(buf, value, start.val, value.length - start.val | 0);
  _M0IPB13StringBuilderPB6Logger11write__char(buf, 34);
  return _M0MPB13StringBuilder10to__string(buf);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__catch__error(f, on_ok, on_err) {
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test42moonbit__test__driver__internal__js__catch(() => {
    let _try_err;
    _L: {
      const _bind$8 = f();
      if (_bind$8.$tag === 1) {
        const _ok = _bind$8;
        _ok._0;
      } else {
        const _err = _bind$8;
        _try_err = _err._0;
        break _L;
      }
      on_ok();
      return;
    }
    const err = _try_err;
    on_err(err);
  }, (err_str) => {
    on_err(new _M0DTPC15error5Error131zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(err_str));
  });
}
function _M0IP411zhanshishan9liwenfuel5tests27integration__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__test(_discard_, filename, index, handle_start, handle_result, error_to_string) {
  let index_map;
  _L: {
    const _bind$8 = _M0MPB3Map3getGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test48moonbit__test__driver__internal__no__args__tests, filename);
    if (_bind$8 === undefined) {
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
    } else {
      const _Some = _bind$8;
      const _index_map = _Some;
      index_map = _index_map;
      break _L;
    }
  }
  let f;
  let attrs;
  _L$2: {
    const _bind$8 = _M0MPB3Map3getGiUWEuQRPC15error5ErrorNsEE(index_map, index);
    if (_bind$8 === undefined) {
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
    } else {
      const _Some = _bind$8;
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
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__catch__error(f, () => {
    handle_result(name, "", false);
  }, (err) => {
    handle_result(name, error_to_string(err), false);
  });
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel5tests27integration__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(true);
}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test29moonbit__test__driver__finish() {}
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, filename, index) {
  const handle_start = () => {
    const file_name = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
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
    const file_name = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
    const message$2 = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test45moonbit__test__driver__internal__escape__json(message);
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
    let _tmp$6;
    const _bind$8 = _M0IP411zhanshishan9liwenfuel5tests27integration__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__test(async_tests, filename, index, handle_start, handle_result, error_to_string);
    let _tmp$7;
    if (_bind$8.$tag === 1) {
      const _ok = _bind$8;
      _tmp$7 = _ok._0;
    } else {
      const _err = _bind$8;
      _try_err = _err._0;
      break _L;
    }
    if (_tmp$7) {
      _tmp$6 = true;
    } else {
      let _tmp$8;
      const _bind$9 = _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
      let _tmp$9;
      if (_bind$9.$tag === 1) {
        const _ok = _bind$9;
        _tmp$9 = _ok._0;
      } else {
        const _err = _bind$9;
        _try_err = _err._0;
        break _L;
      }
      if (_tmp$9) {
        _tmp$8 = true;
      } else {
        let _tmp$10;
        const _bind$10 = _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
        let _tmp$11;
        if (_bind$10.$tag === 1) {
          const _ok = _bind$10;
          _tmp$11 = _ok._0;
        } else {
          const _err = _bind$10;
          _try_err = _err._0;
          break _L;
        }
        if (_tmp$11) {
          _tmp$10 = true;
        } else {
          let _tmp$12;
          const _bind$11 = _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
          let _tmp$13;
          if (_bind$11.$tag === 1) {
            const _ok = _bind$11;
            _tmp$13 = _ok._0;
          } else {
            const _err = _bind$11;
            _try_err = _err._0;
            break _L;
          }
          if (_tmp$13) {
            _tmp$12 = true;
          } else {
            const _bind$12 = _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
            let _tmp$14;
            if (_bind$12.$tag === 1) {
              const _ok = _bind$12;
              _tmp$14 = _ok._0;
            } else {
              const _err = _bind$12;
              _try_err = _err._0;
              break _L;
            }
            _tmp$12 = _tmp$14;
          }
          _tmp$10 = _tmp$12;
        }
        _tmp$8 = _tmp$10;
      }
      _tmp$6 = _tmp$8;
    }
    if (!_tmp$6) {
      _try_err = new _M0DTPC15error5Error133zhanshishan_2fliwenfuel_2ftests_2fintegration__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest("");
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
function _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test40moonbit__test__driver__internal__execute(tests) {
  const async_tests = [];
  const _bind$8 = 0;
  const _bind$9 = tests.length;
  let _tmp$6 = _bind$8;
  while (true) {
    const i = _tmp$6;
    if (i < _bind$9) {
      const entry = i >>> 0 < tests.length ? tests[i] : $oob();
      _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, _M0MP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBitTestDriverInternalTestEntry8filename(entry), _M0MP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBitTestDriverInternalTestEntry5index(entry));
      _tmp$6 = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0IP016_24default__implP411zhanshishan9liwenfuel5tests27integration__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel5tests27integration__blackbox__test34MoonBit__Async__Test__Driver__ImplE(async_tests);
}
(() => {
  const test_params = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test38moonbit__test__driver__js__parse__args();
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test40moonbit__test__driver__internal__execute(test_params);
  _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test29moonbit__test__driver__finish();
})();
exports.moonbit_test_driver_finish = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test29moonbit__test__driver__finish;
exports.moonbit_test_driver_internal_execute = _M0FP411zhanshishan9liwenfuel5tests27integration__blackbox__test40moonbit__test__driver__internal__execute;
//# sourceMappingURL=integration.blackbox_test.js.map
