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
_M0DTPC15error5Error60moonbitlang_2fcore_2fbuiltin_2eSnapshotError_2eSnapshotError.prototype.$tag = 10;
function _M0DTPC15error5Error58moonbitlang_2fcore_2fbuiltin_2eInspectError_2eInspectError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error58moonbitlang_2fcore_2fbuiltin_2eInspectError_2eInspectError.prototype.$tag = 9;
function _M0DTPC15error5Error122zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error122zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError.prototype.$tag = 8;
function _M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest.prototype.$tag = 7;
function _M0DTPC15error5Error48moonbitlang_2fcore_2fbuiltin_2eFailure_2eFailure(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error48moonbitlang_2fcore_2fbuiltin_2eFailure_2eFailure.prototype.$tag = 6;
function _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eMalformed.prototype.$tag = 5;
function _M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error60zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eUnsupported.prototype.$tag = 4;
function _M0DTPC15error5Error64zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eExportCollision(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error64zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eExportCollision.prototype.$tag = 3;
function _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel.prototype.$tag = 2;
function _M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded(param0) {
  this._0 = param0;
}
_M0DTPC15error5Error62zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eLimitExceeded.prototype.$tag = 1;
function _M0DTPC15error5Error57zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eInternal(param0, param1) {
  this._0 = param0;
  this._1 = param1;
}
_M0DTPC15error5Error57zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eInternal.prototype.$tag = 0;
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
function _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo(param0, param1, param2, param3, param4) {
  this.name = param0;
  this.opcode = param1;
  this.imm = param2;
  this.feature = param3;
  this.class = param4;
}
function _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok.prototype.$tag = 1;
function _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(param0, param1, param2) {
  this.static_costs = param0;
  this.import_call_cost = param1;
  this.name = param2;
}
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE3Err.prototype.$tag = 0;
function _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(param0) {
  this._0 = param0;
}
_M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok.prototype.$tag = 1;
const _M0MP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBitTestDriverInternalTestEntry8filename = (entry) => entry[0];
const _M0MP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBitTestDriverInternalTestEntry5index = (entry) => entry[1];
const _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test42moonbit__test__driver__internal__js__catch = (f, on_err) => {
   try {
     f()
   } catch (err) {
     const msg = err.stack.toString()
     on_err(msg)
   }
 };
const _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test38moonbit__test__driver__js__parse__args = () => {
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
    case 9: {
      return "moonbitlang/core/builtin.InspectError.InspectError";
    }
    case 1: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.LimitExceeded";
    }
    case 8: {
      return "zhanshishan/liwenfuel/src/cost_blackbox_test.MoonBitTestDriverInternalJsError.MoonBitTestDriverInternalJsError";
    }
    case 3: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.ExportCollision";
    }
    case 6: {
      return _M0IP016_24default__implPB4Show10to__stringGRPB7FailureE(_e);
    }
    case 5: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Malformed";
    }
    case 10: {
      return "moonbitlang/core/builtin.SnapshotError.SnapshotError";
    }
    case 0: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Internal";
    }
    case 4: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.Unsupported";
    }
    case 2: {
      return "zhanshishan/liwenfuel/src/wasm.LfError.CostModel";
    }
    default: {
      return "zhanshishan/liwenfuel/src/cost_blackbox_test.MoonBitTestDriverInternalSkipTest.MoonBitTestDriverInternalSkipTest";
    }
  }
}
const _M0MPB4Iter4nextN6constrS166GsE = 0;
const _M0MPB4Iter4nextN6constrS167GsE = 0;
const _M0MPB4Iter3newN6constrS194GsE = 0;
const _M0FPC15float25f2s__pow5__inv__split__hi = [2305843009213693952n, 1844674407370955161n, 1475739525896764129n, 1180591620717411303n, 1888946593147858085n, 1511157274518286468n, 1208925819614629174n, 1934281311383406679n, 1547425049106725343n, 1237940039285380274n, 1980704062856608439n, 1584563250285286751n, 1267650600228229401n, 2028240960365167042n, 1622592768292133633n, 1298074214633706907n, 2076918743413931051n, 1661534994731144841n, 1329227995784915872n, 2126764793255865396n, 1701411834604692317n, 1361129467683753853n, 2177807148294006166n, 1742245718635204932n, 1393796574908163946n, 2230074519853062314n, 1784059615882449851n, 1427247692705959881n, 2283596308329535809n, 1826877046663628647n, 1461501637330902918n];
const _M0FPC15float20f2s__pow5__split__hi = [1152921504606846976n, 1441151880758558720n, 1801439850948198400n, 2251799813685248000n, 1407374883553280000n, 1759218604441600000n, 2199023255552000000n, 1374389534720000000n, 1717986918400000000n, 2147483648000000000n, 1342177280000000000n, 1677721600000000000n, 2097152000000000000n, 1310720000000000000n, 1638400000000000000n, 2048000000000000000n, 1280000000000000000n, 1600000000000000000n, 2000000000000000000n, 1250000000000000000n, 1562500000000000000n, 1953125000000000000n, 1220703125000000000n, 1525878906250000000n, 1907348632812500000n, 1192092895507812500n, 1490116119384765625n, 1862645149230957031n, 1164153218269348144n, 1455191522836685180n, 1818989403545856475n, 2273736754432320594n, 1421085471520200371n, 1776356839400250464n, 2220446049250313080n, 1387778780781445675n, 1734723475976807094n, 2168404344971008868n, 1355252715606880542n, 1694065894508600678n, 2117582368135750847n, 1323488980084844279n, 1654361225106055349n, 2067951531382569187n, 1292469707114105741n, 1615587133892632177n, 2019483917365790221n, 1262177448353618888n];
(() => {
})();
const _M0FPB4seed = _M0FPB12random__seed();
const _M0FPC15debug14print__contentN6recordS1183 = new _M0TPC16string10StringView("\n", 0, 1);
const _M0MPC16string6String4trimN6recordS416 = new _M0TPC16string10StringView("\t\n\r ", 0, 4);
const _M0FPC15debug15compact__middleN6recordS1062 = new _M0TPC16string10StringView("", 0, 0);
const _M0FPC15debug15compact__middleN6recordS1063 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug15compact__middleN6recordS1064 = new _M0TPC16string10StringView(",", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1075 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1076 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1077 = new _M0TPC16string10StringView("", 0, 0);
const _M0FPC15debug14compact__linesN6recordS1078 = new _M0TPC16string10StringView("(", 0, 1);
const _M0FPC15debug14compact__linesN6recordS1079 = new _M0TPC16string10StringView(" ", 0, 1);
const _M0FPC15debug19bracket__seq__linesN6recordS1105 = new _M0TPC16string10StringView("", 0, 0);
const _M0IPC15float5FloatPB4Show10to__stringN6constrS970 = 1;
const _M0FPC15debug28pretty__print__delta_2einnerN6constrS1440 = 16;
const _M0FPC15debug6renderN6constrS1294 = 16;
const _M0FPC15debug10assert__eqN6constrS1469GlE = false;
const _M0FPC15debug10assert__eqN6constrS1480GsE = false;
const _M0FPC15debug10assert__eqN6constrS1458GiE = false;
const _bind = [{ _0: 0, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__0, _1: ["FR-03 default model is complete and valid"] } }, { _0: 1, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__1, _1: ["FR-03 cost-v1 sample weights"] } }, { _0: 2, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__2, _1: ["FR-07 dynamic cost: grow is 200 + 8192*delta"] } }, { _0: 3, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__3, _1: ["FR-07 dynamic cost: bulk is 10 + ceil(n/8)"] } }, { _0: 4, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__4, _1: ["FR-07 dynamic cost: table fixed weight is 100"] } }, { _0: 5, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__5, _1: ["FR-03 rule_id is deterministic and 16 hex chars"] } }, { _0: 6, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__6, _1: ["FR-03 CT-3 dynamic formula stays within i64"] } }, { _0: 7, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__7, _1: ["FR-03 CT-2 rejects cost above 2^20"] } }, { _0: 8, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__8, _1: ["FR-03 CT-2 rejects negative cost"] } }, { _0: 9, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__9, _1: ["FR-03 CT-1 rejects zero-cost br"] } }, { _0: 10, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__10, _1: ["FR-03 CT-1 rejects zero-cost call and call_indirect"] } }, { _0: 11, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__11, _1: ["FR-03 rule_id changes when a weight changes"] } }, { _0: 12, _1: { _0: _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__12, _1: ["FR-03 rule_id changes when import weight changes"] } }];
const _bind$2 = [{ _0: "cost_test.mbt", _1: _M0MPB3Map3MapGiUWEuQRPC15error5ErrorNsEE(new _M0TPB9ArrayViewGUiUWEuQRPC15error5ErrorNsEEE(_bind, 0, 13), undefined) }];
const _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test48moonbit__test__driver__internal__no__args__tests = _M0MPB3Map3MapGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(new _M0TPB9ArrayViewGUsRPB3MapGiUWEuQRPC15error5ErrorNsEEEE(_bind$2, 0, 1), undefined);
function _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE(msg) {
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
function _M0MPC15array10FixedArray12unsafe__blitGRPB17UnsafeMaybeUninitGsEE(dst, dst_offset, src, src_offset, len) {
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
function _M0MPC14byte4Byte7to__hexN14to__hex__digitS90(i) {
  return i < 10 ? _M0MPC14byte4Byte8to__char(_M0IPC14byte4BytePB3Add3add(i, 48)) : _M0MPC14byte4Byte8to__char(_M0IPC14byte4BytePB3Sub3sub(_M0IPC14byte4BytePB3Add3add(i, 97), 10));
}
function _M0MPC14byte4Byte7to__hex(b) {
  const _self = _M0MPB13StringBuilder21StringBuilder_2einner(0);
  _M0IPB13StringBuilderPB6Logger11write__char(_self, _M0MPC14byte4Byte7to__hexN14to__hex__digitS90(_M0IPC14byte4BytePB3Div3div(b, 16)));
  _M0IPB13StringBuilderPB6Logger11write__char(_self, _M0MPC14byte4Byte7to__hexN14to__hex__digitS90(_M0IPC14byte4BytePB3Mod3mod(b, 16)));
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
function _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i) {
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
  let _tmp = 0;
  let _tmp$2 = 0;
  _L: while (true) {
    const i = _tmp;
    const seg = _tmp$2;
    if (i >= len) {
      _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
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
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\n");
          _tmp = i + 1 | 0;
          _tmp$2 = i + 1 | 0;
          continue _L;
        }
        case 13: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\r");
          _tmp = i + 1 | 0;
          _tmp$2 = i + 1 | 0;
          continue _L;
        }
        case 8: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\b");
          _tmp = i + 1 | 0;
          _tmp$2 = i + 1 | 0;
          continue _L;
        }
        case 9: {
          _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
          logger.method_table.method_0(logger.self, "\\t");
          _tmp = i + 1 | 0;
          _tmp$2 = i + 1 | 0;
          continue _L;
        }
        default: {
          if (code < 32) {
            _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
            logger.method_table.method_0(logger.self, "\\u{");
            logger.method_table.method_0(logger.self, _M0MPC14byte4Byte7to__hex(code & 255));
            logger.method_table.method_0(logger.self, "}");
            _tmp = i + 1 | 0;
            _tmp$2 = i + 1 | 0;
            continue _L;
          } else {
            _tmp = i + 1 | 0;
            continue _L;
          }
        }
      }
    }
    _M0MPC16string10StringView18escape__to_2einnerN14flush__segmentS104(_env, seg, i);
    logger.method_table.method_3(logger.self, 92);
    logger.method_table.method_3(logger.self, _M0MPC16uint166UInt1616unsafe__to__char(c));
    _tmp = i + 1 | 0;
    _tmp$2 = i + 1 | 0;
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
  return start_offset >= 0 && (start_offset <= end_offset$2 && end_offset$2 <= (self.end - self.start | 0)) ? new _M0TPC16string10StringView(self.str, self.start + start_offset | 0, self.start + end_offset$2 | 0) : _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("Invalid index for View");
}
function _M0MPC16uint646UInt648to__byte(self) {
  return (Number(BigInt.asIntN(32, self)) | 0) & 255;
}
function _M0IPC16uint166UInt16PB2Eq5equal(self, that) {
  return self === that;
}
function _M0MPC16uint166UInt168to__uint(self) {
  return self;
}
function _M0IP016_24default__implPB2Eq10not__equalGsE(x, y) {
  return !(x === y);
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
  const _bind$3 = self.size_hint;
  if (result === undefined) {
    self.size_hint = _M0MPB4Iter4nextN6constrS167GsE;
  } else {
    if (_bind$3 === undefined) {
    } else {
      const _Some = _bind$3;
      const _n = _Some;
      self.size_hint = _n > 0 ? _n - 1 | 0 : _M0MPB4Iter4nextN6constrS166GsE;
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
function _M0MPB4Iter3newGsE(f, size_hint) {
  let size_hint$2;
  if (size_hint === undefined) {
    size_hint$2 = undefined;
  } else {
    const _Some = size_hint;
    const _n = _Some;
    size_hint$2 = _n > 0 ? _n : _M0MPB4Iter3newN6constrS194GsE;
  }
  return new _M0TPB4IterGsE(f, size_hint$2);
}
function _M0MPC16string10StringView9to__owned(self) {
  return self.str.substring(self.start, self.end);
}
function _M0IPC16string10StringViewPB4Show6output(self, logger) {
  logger.method_table.method_2(logger.self, self);
}
function _M0MPC16string10StringView3all(self, f) {
  const _bind$3 = self.str;
  const _bind$4 = self.start;
  const _bind$5 = self.end;
  let _tmp = _bind$4;
  while (true) {
    const _string_index = _tmp;
    if (_string_index < _bind$5) {
      let _decoded_next_string_index;
      let _decoded_char;
      _L: {
        const _bind$6 = _bind$3.charCodeAt(_string_index);
        if (_bind$6 >= 55296 && _bind$6 <= 56319 && (_string_index + 1 | 0) < _bind$5) {
          const _bind$7 = _bind$3.charCodeAt(_string_index + 1 | 0);
          if (_bind$7 >= 56320 && _bind$7 <= 57343) {
            _decoded_next_string_index = _string_index + 2 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char((((Math.imul(_bind$6 - 55296 | 0, 1024) | 0) + _bind$7 | 0) - 56320 | 0) + 65536 | 0);
            break _L;
          } else {
            _decoded_next_string_index = _string_index + 1 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$6);
            break _L;
          }
        } else {
          _decoded_next_string_index = _string_index + 1 | 0;
          _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$6);
          break _L;
        }
      }
      if (!f(_decoded_char)) {
        return false;
      }
      _tmp = _decoded_next_string_index;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC16string6String20unsafe__range__equal(self, self_off, other, other_off, len) {
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < len) {
      if (_M0IPC16uint166UInt16PB2Eq5equal(self.charCodeAt(self_off + i | 0), other.charCodeAt(other_off + i | 0))) {
      } else {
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
function _M0MPC16string6String31offset__of__nth__char__backward(self, n, start_offset, end_offset) {
  let _tmp = end_offset;
  let _tmp$2 = 0;
  while (true) {
    const utf16_offset = _tmp;
    const char_count = _tmp$2;
    if ((utf16_offset - 1 | 0) >= start_offset && char_count < n) {
      const c = self.charCodeAt(utf16_offset - 1 | 0);
      if (_M0MPC16uint166UInt1623is__trailing__surrogate(c)) {
        _tmp = utf16_offset - 2 | 0;
        _tmp$2 = char_count + 1 | 0;
        continue;
      } else {
        _tmp = utf16_offset - 1 | 0;
        _tmp$2 = char_count + 1 | 0;
        continue;
      }
    } else {
      return char_count < n || utf16_offset < start_offset ? undefined : utf16_offset;
    }
  }
}
function _M0MPC16string6String30offset__of__nth__char__forward(self, n, start_offset, end_offset) {
  if (start_offset >= 0 && start_offset <= end_offset) {
    let _tmp = start_offset;
    let _tmp$2 = 0;
    while (true) {
      const utf16_offset = _tmp;
      const char_count = _tmp$2;
      if (utf16_offset < end_offset && char_count < n) {
        const c = self.charCodeAt(utf16_offset);
        if (_M0MPC16uint166UInt1622is__leading__surrogate(c)) {
          _tmp = utf16_offset + 2 | 0;
          _tmp$2 = char_count + 1 | 0;
          continue;
        } else {
          _tmp = utf16_offset + 1 | 0;
          _tmp$2 = char_count + 1 | 0;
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
    return _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("negative repeat count");
  } else {
    if (n === 0) {
      return "";
    } else {
      if (n === 1) {
        return self;
      } else {
        const len = self.length;
        const total = Math.imul(len, n) | 0;
        let _tmp;
        if (len === 0) {
          _tmp = true;
        } else {
          if (n === 0) {
            $panic();
          }
          _tmp = (total / n | 0) === len;
        }
        if (_tmp) {
          const buf = _M0MPB13StringBuilder21StringBuilder_2einner(total);
          const str = _M0IPC16string6StringPB4Show10to__string(self);
          let _tmp$2 = 0;
          while (true) {
            const _ = _tmp$2;
            if (_ < n) {
              _M0IPB13StringBuilderPB6Logger13write__string(buf, str);
              _tmp$2 = _ + 1 | 0;
              continue;
            } else {
              break;
            }
          }
          return _M0MPB13StringBuilder10to__string(buf);
        } else {
          return _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("repeat result too large");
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
function _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0MPC15array5Array4pushGyE(self, value) {
  _M0MPB7JSArray4push(self, value);
}
function _M0FPB36string__contains__code__unit__scalar(str, start, end, code) {
  let _tmp = start;
  while (true) {
    const i = _tmp;
    if (i < end) {
      if (_M0IPC16uint166UInt16PB2Eq5equal(str.charCodeAt(i), code)) {
        return true;
      }
      _tmp = i + 1 | 0;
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
  const _bind$3 = chars.str;
  const _bind$4 = chars.start;
  const _bind$5 = chars.end;
  let _tmp = _bind$4;
  while (true) {
    const _string_index = _tmp;
    if (_string_index < _bind$5) {
      let _decoded_next_string_index;
      let _decoded_char;
      _L: {
        const _bind$6 = _bind$3.charCodeAt(_string_index);
        if (_bind$6 >= 55296 && _bind$6 <= 56319 && (_string_index + 1 | 0) < _bind$5) {
          const _bind$7 = _bind$3.charCodeAt(_string_index + 1 | 0);
          if (_bind$7 >= 56320 && _bind$7 <= 57343) {
            _decoded_next_string_index = _string_index + 2 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char((((Math.imul(_bind$6 - 55296 | 0, 1024) | 0) + _bind$7 | 0) - 56320 | 0) + 65536 | 0);
            break _L;
          } else {
            _decoded_next_string_index = _string_index + 1 | 0;
            _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$6);
            break _L;
          }
        } else {
          _decoded_next_string_index = _string_index + 1 | 0;
          _decoded_char = _M0MPC13int3Int16unsafe__to__char(_bind$6);
          break _L;
        }
      }
      const code = _M0MPC14char4Char8to__uint(_decoded_char);
      if (code >>> 0 < 128 >>> 0) {
        const bit = 1 << (code & 31);
        const _bind$6 = code >>> 5 | 0;
        switch (_bind$6) {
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
      _tmp = _decoded_next_string_index;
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
    const _bind$3 = code >>> 5 | 0;
    switch (_bind$3) {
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
  let _tmp = start;
  while (true) {
    const pos = _tmp;
    if (pos < end && _M0FPB26ascii__char__set__contains(bits0, bits1, bits2, bits3, _M0MPC16uint166UInt168to__uint(str.charCodeAt(pos)))) {
      _tmp = pos + 1 | 0;
      continue;
    } else {
      return pos;
    }
  }
}
function _M0FPB32string__trim__end__ascii__scalar(str, start, end, bits0, bits1, bits2, bits3) {
  let _tmp = end;
  while (true) {
    const pos = _tmp;
    if (pos > start && _M0FPB26ascii__char__set__contains(bits0, bits1, bits2, bits3, _M0MPC16uint166UInt168to__uint(str.charCodeAt(pos - 1 | 0)))) {
      _tmp = pos - 1 | 0;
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
            let _tmp = 0;
            while (true) {
              const i = _tmp;
              if (i < (len - 1 | 0)) {
                if (_M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start + i | 0), high$2)) {
                  if (_M0IPC16uint166UInt16PB2Eq5equal(self.str.charCodeAt(self.start + (i + 1 | 0) | 0), low)) {
                    return true;
                  }
                  _tmp = i + 2 | 0;
                  continue;
                }
                _tmp = i + 1 | 0;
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
  let _tmp = self;
  while (true) {
    const x = _tmp;
    if ((x.end - x.start | 0) === 0) {
      return x;
    } else {
      const _c = _M0MPC16string6String16unsafe__char__at(x.str, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, 0, x.start, x.end));
      const _tmp$2 = x.str;
      const _bind$3 = _M0MPC16string6String29offset__of__nth__char_2einner(x.str, 1, x.start, x.end);
      let _tmp$3;
      if (_bind$3 === undefined) {
        _tmp$3 = x.end;
      } else {
        const _Some = _bind$3;
        _tmp$3 = _Some;
      }
      const _x = new _M0TPC16string10StringView(_tmp$2, _tmp$3, x.end);
      if (_M0MPC16string10StringView14contains__char(chars, _c)) {
        _tmp = _x;
        continue;
      } else {
        return x;
      }
    }
  }
}
function _M0MPC16string10StringView22trim__end__with__chars(self, chars) {
  let _tmp = self;
  while (true) {
    const x = _tmp;
    if ((x.end - x.start | 0) === 0) {
      return x;
    } else {
      const _c = _M0MPC16string6String16unsafe__char__at(x.str, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, -1, x.start, x.end));
      const _x = new _M0TPC16string10StringView(x.str, x.start, _M0MPC16string6String29offset__of__nth__char_2einner(x.str, -1, x.start, x.end));
      if (_M0MPC16string10StringView14contains__char(chars, _c)) {
        _tmp = _x;
        continue;
      } else {
        return x;
      }
    }
  }
}
function _M0MPC16string10StringView12trim_2einner(self, chars) {
  const _bind$3 = _M0FPB23build__ascii__char__set(chars);
  if (_bind$3 === undefined) {
    return _M0MPC16string10StringView22trim__end__with__chars(_M0MPC16string10StringView24trim__start__with__chars(self, chars), chars);
  } else {
    const _Some = _bind$3;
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
    chars = _M0MPC16string6String4trimN6recordS416;
  } else {
    const _Some = chars$46$opt;
    chars = _Some;
  }
  return _M0MPC16string6String12trim_2einner(self, chars);
}
function _M0MPB4Iter3mapGssE(self, f) {
  return new _M0TPB4IterGsE(() => {
    const _bind$3 = _M0MPB4Iter4nextGsE(self);
    if (_bind$3 === undefined) {
      return undefined;
    } else {
      const _Some = _bind$3;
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
    const _bind$3 = _x_end - _x_start | 0;
    let size_hint;
    let _tmp = 0;
    let _tmp$2 = hd.end - hd.start | 0;
    while (true) {
      const _ = _tmp;
      const size_hint$2 = _tmp$2;
      if (_ < _bind$3) {
        const s = _x_buf[_x_start + _ | 0];
        _tmp = _ + 1 | 0;
        const _bind$4 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
        _tmp$2 = (size_hint$2 + (_bind$4.end - _bind$4.start | 0) | 0) + (separator.end - separator.start | 0) | 0;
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
      const _bind$4 = _x_end - _x_start | 0;
      let _tmp$3 = 0;
      while (true) {
        const _ = _tmp$3;
        if (_ < _bind$4) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$3 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    } else {
      const _bind$4 = _x_end - _x_start | 0;
      let _tmp$3 = 0;
      while (true) {
        const _ = _tmp$3;
        if (_ < _bind$4) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string6StringPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, separator);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$3 = _ + 1 | 0;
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
    const _bind$3 = _x_end - _x_start | 0;
    let size_hint;
    let _tmp = 0;
    let _tmp$2 = hd.end - hd.start | 0;
    while (true) {
      const _ = _tmp;
      const size_hint$2 = _tmp$2;
      if (_ < _bind$3) {
        const s = _x_buf[_x_start + _ | 0];
        _tmp = _ + 1 | 0;
        const _bind$4 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
        _tmp$2 = (size_hint$2 + (_bind$4.end - _bind$4.start | 0) | 0) + (separator.end - separator.start | 0) | 0;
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
      const _bind$4 = _x_end - _x_start | 0;
      let _tmp$3 = 0;
      while (true) {
        const _ = _tmp$3;
        if (_ < _bind$4) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$3 = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
    } else {
      const _bind$4 = _x_end - _x_start | 0;
      let _tmp$3 = 0;
      while (true) {
        const _ = _tmp$3;
        if (_ < _bind$4) {
          const s = _x_buf[_x_start + _ | 0];
          const s$2 = _M0IPC16string10StringViewPB12ToStringView16to__string__view(s);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, separator);
          _M0IPB13StringBuilderPB6Logger11write__view(buf, s$2);
          _tmp$3 = _ + 1 | 0;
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
function _M0MPC16option6Option10unwrap__orGRPC16string10StringViewE(self, default_) {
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
function _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(self) {
  return self.length === 0;
}
function _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug7ContentE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug7ContentE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug7ContentRPC15debug13ContentParensE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGRPC15debug13ContentParensRPB5ArrayGsEE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array3mapGssE(self, f) {
  const arr = new Array(self.length);
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const i = _tmp;
    if (i < _bind$3) {
      const v = self[i];
      arr[i] = f(v);
      _tmp = i + 1 | 0;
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
  const _bind$3 = self;
  return new _M0TPB9ArrayViewGRPC15debug4ReprE(_bind$3, lo, lo + count | 0);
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
function _M0MPC15array5Array2atGOiE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGcE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGRPC15debug4ReprE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGiE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
}
function _M0MPC15array5Array2atGyE(self, index) {
  const len = self.length;
  return index >= 0 && index < len ? self[index] : $panic();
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
function _M0MPC15array5Array3setGsE(self, index, value) {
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
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const v = self[_];
      if (!f(v)) {
        return false;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC15array5Array3allGsE(self, f) {
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const v = self[_];
      if (!f(v)) {
        return false;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return true;
}
function _M0MPC15array5Array6filterGsE(self, f) {
  const arr = [];
  const _bind$3 = self.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const v = self[_];
      if (f(v)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(arr, v);
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return arr;
}
function _M0MPC15array5Array10push__iterGsE(self, iter) {
  const _bind$3 = _M0MPB4Iter10size__hintGsE(iter);
  if (_bind$3 === undefined) {
  } else {
    const _Some = _bind$3;
    const _n = _Some;
    _M0MPC15array5Array17reserve__capacityGsE(self, self.length + _n | 0);
  }
  while (true) {
    const _bind$4 = _M0MPB4Iter4nextGsE(iter);
    if (_bind$4 === undefined) {
      return;
    } else {
      const _Some = _bind$4;
      const _x = _Some;
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(self, _x);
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
    let _tmp;
    if (q !== 0) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$2 = (((vp >>> 0) - (1 >>> 0) | 0) >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      _tmp = _tmp$2 >>> 0 <= ((vm >>> 0) / (10 >>> 0) | 0) >>> 0;
    } else {
      _tmp = false;
    }
    if (_tmp) {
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
    let _tmp;
    if (q !== 0) {
      if (10 === 0) {
        $panic();
      }
      const _tmp$2 = (((vp >>> 0) - (1 >>> 0) | 0) >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      _tmp = _tmp$2 >>> 0 <= ((vm >>> 0) / (10 >>> 0) | 0) >>> 0;
    } else {
      _tmp = false;
    }
    if (_tmp) {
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
      const _tmp = (vp >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      if (_tmp >>> 0 > ((vm >>> 0) / (10 >>> 0) | 0) >>> 0) {
        let _tmp$2;
        if (vm_is_trailing_zeros) {
          const _tmp$3 = vm;
          if (10 === 0) {
            $panic();
          }
          _tmp$2 = ((_tmp$3 >>> 0) - ((Math.imul((vm >>> 0) / (10 >>> 0) | 0, 10) | 0) >>> 0) | 0) === 0;
        } else {
          _tmp$2 = false;
        }
        vm_is_trailing_zeros = _tmp$2;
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
    let _tmp;
    if (vr_is_trailing_zeros) {
      let _tmp$2;
      if (last_removed_digit === 5) {
        if (2 === 0) {
          $panic();
        }
        _tmp$2 = ((vr >>> 0) % (2 >>> 0) | 0) === 0;
      } else {
        _tmp$2 = false;
      }
      _tmp = _tmp$2;
    } else {
      _tmp = false;
    }
    if (_tmp) {
      last_removed_digit = 4;
    }
    output = vr === vm && (!even || !vm_is_trailing_zeros) || last_removed_digit >>> 0 >= 5 >>> 0 ? (vr >>> 0) + (1 >>> 0) | 0 : vr;
  } else {
    while (true) {
      if (10 === 0) {
        $panic();
      }
      const _tmp = (vp >>> 0) / (10 >>> 0) | 0;
      if (10 === 0) {
        $panic();
      }
      if (_tmp >>> 0 > ((vm >>> 0) / (10 >>> 0) | 0) >>> 0) {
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
    _M0IPB13StringBuilderPB6Logger11write__view(builder, _M0MPC16string6String21clamped__view_2einner(digits, 0, _M0IPC15float5FloatPB4Show10to__stringN6constrS970));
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
      const _bind$3 = (-exp | 0) - 1 | 0;
      let _tmp = 0;
      while (true) {
        const _ = _tmp;
        if (_ < _bind$3) {
          _M0IPB13StringBuilderPB6Logger11write__char(builder, 48);
          _tmp = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0IPB13StringBuilderPB6Logger13write__string(builder, digits);
    } else {
      if ((exp + 1 | 0) >= length) {
        _M0IPB13StringBuilderPB6Logger13write__string(builder, digits);
        const _bind$3 = (exp + 1 | 0) - length | 0;
        let _tmp = 0;
        while (true) {
          const _ = _tmp;
          if (_ < _bind$3) {
            _M0IPB13StringBuilderPB6Logger11write__char(builder, 48);
            _tmp = _ + 1 | 0;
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
function _M0MPC15debug4Repr4ReprGiE(value) {
  return _M0IPC13int3IntPC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGlE(value) {
  return _M0IPC15int645Int64PC15debug5Debug8to__repr(value);
}
function _M0MPC15debug4Repr4ReprGsE(value) {
  return _M0IPC16string6StringPC15debug5Debug8to__repr(value);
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
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, `${start}${_first}`);
      _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x));
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, `${_last}${finish}`);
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
  const _bind$3 = middle.end - middle.start | 0;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$3) {
      const m = middle.buf[middle.start + _ | 0];
      const t = _M0MPC16string6String4trim(m, undefined);
      if (_M0IP016_24default__implPB2Eq10not__equalGRPC16string10StringViewE(t, _M0FPC15debug15compact__middleN6recordS1062)) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(parts, t);
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  const joined0 = _M0MPC15array5Array4joinGRPC16string10StringViewE(parts, _M0FPC15debug15compact__middleN6recordS1063);
  const _bind$4 = _M0MPC16string6String13strip__suffix(joined0, _M0FPC15debug15compact__middleN6recordS1064);
  if (_bind$4 === undefined) {
    return new _M0TPC16string10StringView(joined0, 0, joined0.length);
  } else {
    const _Some = _bind$4;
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
      const _bind$3 = lines.length - 1 | 0;
      const _x = new _M0TPB9ArrayViewGsE(lines, 1, _bind$3);
      if (_first === "[" && _last === "]" || _first === "{" && _last === "}") {
        const joined = _M0FPC15debug15compact__middle(_x);
        if (_first === "{") {
          const s1 = _M0MPC16option6Option10unwrap__orGRPC16string10StringViewE(_M0MPC16string10StringView13strip__prefix(joined, _M0FPC15debug14compact__linesN6recordS1075), joined);
          const inner = _M0MPC16option6Option10unwrap__orGRPC16string10StringViewE(_M0MPC16string10StringView13strip__suffix(s1, _M0FPC15debug14compact__linesN6recordS1076), s1);
          if (_M0IPC16string10StringViewPB2Eq5equal(inner, _M0FPC15debug14compact__linesN6recordS1077)) {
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
        if (_M0MPC16string6String11has__suffix(_first, _M0FPC15debug14compact__linesN6recordS1078) && _last === ")") {
          const joined = _M0FPC15debug15compact__middle(_x);
          const _string_builder = _M0MPB13StringBuilder21StringBuilder_2einner(0);
          _M0MPB13StringBuilder13write__objectGsE(_string_builder, _first);
          _M0MPB13StringBuilder13write__objectGRPC16string10StringViewE(_string_builder, joined);
          _M0MPB13StringBuilder13write__objectGsE(_string_builder, _last);
          return [_M0MPB13StringBuilder10to__string(_string_builder)];
        } else {
          const parts = [new _M0TPC16string10StringView(_first, 0, _first.length)];
          const _bind$4 = _bind$3 - 1 | 0;
          let _tmp = 0;
          while (true) {
            const _ = _tmp;
            if (_ < _bind$4) {
              const m = lines[1 + _ | 0];
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(parts, _M0MPC16string6String4trim(m, undefined));
              _tmp = _ + 1 | 0;
              continue;
            } else {
              break;
            }
          }
          _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(parts, _M0MPC16string6String4trim(_last, undefined));
          return [_M0MPC15array5Array4joinGRPC16string10StringViewE(parts, _M0FPC15debug14compact__linesN6recordS1079)];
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
          _M0MPC15array5Array3setGsE(lines, last_i, `${_M0MPC15array5Array2atGRPC15debug4ReprE(lines, last_i)},`);
        }
        const _self = [];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, open);
        _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(lines));
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, close);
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
              if (_M0IPC16string10StringViewPB2Eq5equal(inner$2, _M0FPC15debug19bracket__seq__linesN6recordS1105)) {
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
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, open);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array5Array4iterGsE(_M0FPC15debug14indent__spaces(indent_by, new _M0TPC15debug13ContentParens(0, _item)).lines));
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, close);
            return _self;
          }
        }
      }
    } else {
      const out = [open];
      const _bind$3 = contents.length;
      let _tmp = 0;
      while (true) {
        const _ = _tmp;
        if (_ < _bind$3) {
          const item = contents[_];
          const item_lines = _M0MPC15array5Array6filterGsE(item, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
          if (item_lines.length === 0) {
          } else {
            if (item_lines.length === 1) {
              const _x = item_lines[0];
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_x},`);
            } else {
              const _first = item_lines[0];
              const _last = item_lines[item_lines.length - 1 | 0];
              const _x_end = item_lines.length - 1 | 0;
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_first}`);
              const _bind$4 = _x_end - 1 | 0;
              let _tmp$2 = 0;
              while (true) {
                const _$2 = _tmp$2;
                if (_$2 < _bind$4) {
                  const mid = item_lines[1 + _$2 | 0];
                  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${mid}`);
                  _tmp$2 = _$2 + 1 | 0;
                  continue;
                } else {
                  break;
                }
              }
              _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", indent_by)}${_last},`);
            }
          }
          _tmp = _ + 1 | 0;
          continue;
        } else {
          break;
        }
      }
      _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, close);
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
            const _bind$3 = _x_end - 1 | 0;
            let _tmp = 0;
            while (true) {
              const _ = _tmp;
              if (_ < _bind$3) {
                const item = contents[1 + _ | 0];
                const _bind$4 = _M0FPC15debug15surround__lines(space, ",", item);
                _M0MPC15array5Array6appendGsE(middle_lines, new _M0TPB9ArrayViewGsE(_bind$4, 0, _bind$4.length));
                _tmp = _ + 1 | 0;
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
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, begin);
                _M0MPC15array5Array10push__iterGsE(_self, _M0MPB4Iter4iterGsE(_M0MPB4Iter3mapGssE(_M0MPC15array9ArrayView4iterGsE(_x), (line) => `${_M0MPC16string6String6repeat(" ", 2)}${line}`)));
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, `${_M0MPC16string6String6repeat(" ", 2)}${_last_line},`);
                _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, end);
                return _self;
              }
            }
          } else {
            const out = [begin];
            const _bind$3 = contents.length;
            let _tmp = 0;
            while (true) {
              const _ = _tmp;
              if (_ < _bind$3) {
                const item = contents[_];
                const item_lines = _M0MPC15array5Array6filterGsE(item, (line) => _M0IP016_24default__implPB2Eq10not__equalGsE(line, ""));
                if (item_lines.length === 0) {
                } else {
                  if (item_lines.length === 1) {
                    const _x = item_lines[0];
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_x},`);
                  } else {
                    const _first = item_lines[0];
                    const _last = item_lines[item_lines.length - 1 | 0];
                    const _x_end = item_lines.length - 1 | 0;
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_first}`);
                    const _bind$4 = _x_end - 1 | 0;
                    let _tmp$2 = 0;
                    while (true) {
                      const _$2 = _tmp$2;
                      if (_$2 < _bind$4) {
                        const mid = item_lines[1 + _$2 | 0];
                        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", 2)}${mid}`);
                        _tmp$2 = _$2 + 1 | 0;
                        continue;
                      } else {
                        break;
                      }
                    }
                    _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, `${_M0MPC16string6String6repeat(" ", 2)}${_last},`);
                  }
                }
                _tmp = _ + 1 | 0;
                continue;
              } else {
                break;
              }
            }
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(out, end);
            return out;
          }
        }
      }
    }
  }
}
function _M0FPC15debug10comma__seq(begin, end, contents) {
  const _bind$3 = contents.length;
  let _tmp = 0;
  let _tmp$2 = 0;
  while (true) {
    const _ = _tmp;
    const size = _tmp$2;
    if (_ < _bind$3) {
      const c = contents[_];
      _tmp = _ + 1 | 0;
      _tmp$2 = size + c.size | 0;
      continue;
    } else {
      return new _M0TPC15debug7Content(size, _M0FPC15debug17comma__seq__lines(begin, end, _M0MPC15array5Array3mapGRPC15debug13ContentParensRPB5ArrayGsEE(contents, (c) => c.lines)), false);
    }
  }
}
function _M0FPC15debug14print__content(r) {
  return _M0MPC15array5Array4joinGsE(r.lines, _M0FPC15debug14print__contentN6recordS1183);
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
  let _tmp;
  switch (info.$tag) {
    case 12: {
      _tmp = true;
      break;
    }
    case 13: {
      _tmp = true;
      break;
    }
    case 16: {
      _tmp = true;
      break;
    }
    default: {
      _tmp = false;
    }
  }
  return !_tmp;
}
function _M0MPC15debug4Repr19prune__info_2einnerN2goS1191(replacement, d, node) {
  const children = _M0MPC15debug4Repr8children(node);
  if (d <= 0) {
    return _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children) ? node : !_M0MPC15debug4Repr17info__adds__depth(node) ? _M0MPC15debug4Repr14with__children(node, _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(children, (child) => _M0MPC15debug4Repr19prune__info_2einnerN2goS1191(replacement, d, child))) : replacement;
  } else {
    if (_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children)) {
      return node;
    } else {
      const next_depth = _M0MPC15debug4Repr17info__adds__depth(node) ? d - 1 | 0 : d;
      return _M0MPC15debug4Repr14with__children(node, _M0MPC15array5Array3mapGRPC15debug4ReprRPC15debug4ReprE(children, (child) => _M0MPC15debug4Repr19prune__info_2einnerN2goS1191(replacement, next_depth, child)));
    }
  }
}
function _M0MPC15debug4Repr19prune__info_2einner(self, replacement, max_depth) {
  if (max_depth === undefined) {
    return self;
  } else {
    const _Some = max_depth;
    const _depth = _Some;
    return _M0MPC15debug4Repr19prune__info_2einnerN2goS1191(replacement, _M0MPC13int3Int3max(1, _depth), self);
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
      let _tmp;
      if (_s.length >= 1) {
        const _x = _s.charCodeAt(0);
        if (_x === 45) {
          _tmp = 1;
        } else {
          _tmp = 0;
        }
      } else {
        _tmp = 0;
      }
      return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp, [_s]));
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
        const _bind$3 = v.lines;
        if (_bind$3.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$3.length === 1) {
            const _one = _bind$3[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens((1 + k.size | 0) + v.size | 0, [`${_M0FPC15debug14print__content(_M0FPC15debug8surround("", ": ", k))}${_one}`]));
          } else {
            const _first = _bind$3[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$3, 1, _bind$3.length);
            const head = `${_M0FPC15debug14print__content(_M0FPC15debug8surround("", ": ", k))}${_first}`;
            const _tmp$2 = (1 + k.size | 0) + v.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, head);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$2, _self));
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
        const _bind$3 = _val.lines;
        if (_bind$3.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$3.length === 1) {
            const _first = _bind$3[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(1 + _val.size | 0, [`${_name$3}=${_first}`]));
          } else {
            const _first = _bind$3[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$3, 1, _bind$3.length);
            const _tmp$2 = 1 + _val.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, `${_name$3}=${_first}`);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$2, _self));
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
        const _bind$3 = v.lines;
        if (_bind$3.length === 0) {
          return _M0FPC15debug14empty__content();
        } else {
          if (_bind$3.length === 1) {
            const _one = _bind$3[0];
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(1 + v.size | 0, [`${label}: ${_one}`]));
          } else {
            const _first = _bind$3[0];
            const _x$6 = new _M0TPB9ArrayViewGsE(_bind$3, 1, _bind$3.length);
            const _tmp$2 = 1 + v.size | 0;
            const _self = [];
            _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(_self, `${label}: ${_first}`);
            _M0MPC15array5Array10push__iterGsE(_self, _M0MPC15array9ArrayView4iterGsE(_x$6));
            return _M0FPC15debug10no__parens(_M0FPC15debug15content__parens(_tmp$2, _self));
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
  const max_depth$2 = max_depth === undefined ? _M0FPC15debug6renderN6constrS1294 : max_depth;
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
function _M0FPC15debug16diff__info__withN2goS1353(max_relative_error, left_node, right_node) {
  if (_M0FPC15debug16info__approx__eq(max_relative_error, left_node, right_node)) {
    const xs = _M0MPC15debug4Repr8children(left_node);
    const ys = _M0MPC15debug4Repr8children(right_node);
    const xlen = xs.length;
    const ylen = ys.length;
    const min_len = xlen < ylen ? xlen : ylen;
    const children = [];
    let _tmp = 0;
    while (true) {
      const i = _tmp;
      if (i < min_len) {
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(children, _M0FPC15debug16diff__info__withN2goS1353(max_relative_error, _M0MPC15array5Array2atGRPC15debug4ReprE(xs, i), _M0MPC15array5Array2atGRPC15debug4ReprE(ys, i)));
        _tmp = i + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    const _bind$3 = _M0MPC15array5Array21clamped__view_2einnerGRPC15debug4ReprE(xs, min_len, undefined);
    const _bind$4 = _bind$3.end - _bind$3.start | 0;
    let _tmp$2 = 0;
    while (true) {
      const _ = _tmp$2;
      if (_ < _bind$4) {
        const t = _bind$3.buf[_bind$3.start + _ | 0];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(children, new _M0DTPC15debug9ReprDelta6Extra1(t));
        _tmp$2 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    const _bind$5 = _M0MPC15array5Array21clamped__view_2einnerGRPC15debug4ReprE(ys, min_len, undefined);
    const _bind$6 = _bind$5.end - _bind$5.start | 0;
    let _tmp$3 = 0;
    while (true) {
      const _ = _tmp$3;
      if (_ < _bind$6) {
        const t = _bind$5.buf[_bind$5.start + _ | 0];
        _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(children, new _M0DTPC15debug9ReprDelta6Extra2(t));
        _tmp$3 = _ + 1 | 0;
        continue;
      } else {
        break;
      }
    }
    return _M0FPC15debug21info__is__unimportant(left_node) && (!_M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(children) && _M0MPC15array5Array3allGRPC15debug9ReprDeltaE(children, (d) => {
      let _tmp$4;
      if (d.$tag === 0) {
        _tmp$4 = true;
      } else {
        _tmp$4 = false;
      }
      return !_tmp$4;
    })) ? new _M0DTPC15debug9ReprDelta9Different(left_node, right_node) : new _M0DTPC15debug9ReprDelta4Same(_M0MPC15debug4Repr7shallow(left_node), children);
  } else {
    return new _M0DTPC15debug9ReprDelta9Different(left_node, right_node);
  }
}
function _M0FPC15debug16diff__info__with(left, right, max_relative_error) {
  return _M0FPC15debug16diff__info__withN2goS1353(max_relative_error, left, right);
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
function _M0FPC15debug12prune__deltaN2goS1387(d, node) {
  if (d <= 0) {
    _L: {
      switch (node.$tag) {
        case 0: {
          const _Same = node;
          const _label = _Same._0;
          const _children = _Same._1;
          return _M0MPC15array5Array9is__emptyGRPC15debug9ReprDeltaE(_children) ? node : !_M0MPC15debug4Repr17info__adds__depth(_label) ? new _M0DTPC15debug9ReprDelta4Same(_label, _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(_children, (child) => _M0FPC15debug12prune__deltaN2goS1387(d, child))) : new _M0DTPC15debug9ReprDelta4Same(_M0MPC15debug4Repr7omitted(), []);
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
        return new _M0DTPC15debug9ReprDelta4Same(_label, _M0MPC15array5Array3mapGRPC15debug9ReprDeltaRPC15debug9ReprDeltaE(_children, (child) => _M0FPC15debug12prune__deltaN2goS1387(next_depth, child)));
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
    return _M0FPC15debug12prune__deltaN2goS1387(_M0MPC13int3Int3max(1, _depth), delta);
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
      let _tmp;
      if (children$2.length === 2) {
        const _left$2 = children$2[0];
        const _right$2 = children$2[1];
        _tmp = _M0FPC15debug10no__parens(_M0IPC15debug13ContentParensPB3Add3add(_M0FPC15debug13mark__removed(use_ansi, _M0MPC15debug7Content8no__wrap(_left$2)), _M0FPC15debug11mark__added(use_ansi, _M0MPC15debug7Content8no__wrap(_right$2))));
      } else {
        _tmp = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp);
    }
    case 2: {
      const _Extra1 = delta;
      const _x = _Extra1._0;
      const children$3 = [_M0MPC15debug4Repr12render__repr(_x, threshold)];
      let _tmp$2;
      if (children$3.length === 1) {
        const _x$2 = children$3[0];
        _tmp$2 = _M0FPC15debug10no__parens(_M0FPC15debug13mark__removed(use_ansi, _M0MPC15debug7Content8no__wrap(_x$2)));
      } else {
        _tmp$2 = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp$2);
    }
    default: {
      const _Extra2 = delta;
      const _x$2 = _Extra2._0;
      const children$4 = [_M0MPC15debug4Repr12render__repr(_x$2, threshold)];
      let _tmp$3;
      if (children$4.length === 1) {
        const _x$3 = children$4[0];
        _tmp$3 = _M0FPC15debug10no__parens(_M0FPC15debug11mark__added(use_ansi, _M0MPC15debug7Content8no__wrap(_x$3)));
      } else {
        _tmp$3 = _M0FPC15debug14empty__content();
      }
      return _M0FPC15debug14with__resizing(0, threshold, _tmp$3);
    }
  }
}
function _M0FPC15debug28pretty__print__delta_2einner(d, max_depth, compact_threshold, use_ansi) {
  const max_depth$2 = max_depth === undefined ? _M0FPC15debug28pretty__print__delta_2einnerN6constrS1440 : max_depth;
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
function _M0IPC16string6StringPC15debug5Debug8to__repr(self) {
  return _M0MPC15debug4Repr6string(self);
}
function _M0FPC15debug10assert__eqGiE(a, b, msg, loc) {
  if (a !== b) {
    let fail_msg;
    if (msg === undefined) {
      const repr_a = _M0MPC15debug4Repr4ReprGiE(a);
      const repr_b = _M0MPC15debug4Repr4ReprGiE(b);
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1458GiE);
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
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1469GlE);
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
      const diff = _M0FPC15debug20pretty__print__delta(_M0FPC15debug10diff__repr(repr_a, repr_b, _M0DTPC16option6OptionGdE4None__), undefined, undefined, _M0FPC15debug10assert__eqN6constrS1480GsE);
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
function _M0FP411zhanshishan9liwenfuel3src4wasm9op__table() {
  const t = [];
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("unreachable", 0, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("nop", 1, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("block", 2, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("loop", 3, 1, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("if", 4, 1, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("else", 5, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("end", 11, 0, 0, 0));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br", 12, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_if", 13, 2, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("br_table", 14, 4, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return", 15, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call", 16, 2, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("call_indirect", 17, 15, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call", 18, 2, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("return_call_indirect", 19, 15, 5, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("drop", 26, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("select", 27, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.get", 32, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.set", 33, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("local.tee", 34, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.get", 35, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("global.set", 36, 2, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.get", 37, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.set", 38, 2, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load", 40, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load", 41, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.load", 42, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.load", 43, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_s", 44, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load8_u", 45, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_s", 46, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.load16_u", 47, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_s", 48, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load8_u", 49, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_s", 50, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load16_u", 51, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_s", 52, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.load32_u", 53, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store", 54, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store", 55, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.store", 56, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.store", 57, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store8", 58, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.store16", 59, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store8", 60, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store16", 61, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.store32", 62, 9, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.size", 63, 10, 0, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.grow", 64, 10, 0, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.const", 65, 5, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.const", 66, 6, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.const", 67, 7, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.const", 68, 8, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eqz", 69, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.eq", 70, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ne", 71, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_s", 72, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.lt_u", 73, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_s", 74, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.gt_u", 75, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_s", 76, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.le_u", 77, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_s", 78, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ge_u", 79, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eqz", 80, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.eq", 81, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ne", 82, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_s", 83, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.lt_u", 84, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_s", 85, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.gt_u", 86, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_s", 87, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.le_u", 88, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_s", 89, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ge_u", 90, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.eq", 91, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ne", 92, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.lt", 93, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.gt", 94, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.le", 95, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ge", 96, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.eq", 97, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ne", 98, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.lt", 99, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.gt", 100, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.le", 101, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ge", 102, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.clz", 103, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.ctz", 104, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.popcnt", 105, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.add", 106, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.sub", 107, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.mul", 108, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_s", 109, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.div_u", 110, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_s", 111, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rem_u", 112, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.and", 113, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.or", 114, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.xor", 115, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shl", 116, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_s", 117, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.shr_u", 118, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotl", 119, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.rotr", 120, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.clz", 121, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.ctz", 122, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.popcnt", 123, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.add", 124, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.sub", 125, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.mul", 126, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_s", 127, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.div_u", 128, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_s", 129, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rem_u", 130, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.and", 131, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.or", 132, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.xor", 133, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shl", 134, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_s", 135, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.shr_u", 136, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotl", 137, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.rotr", 138, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.abs", 139, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.neg", 140, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.ceil", 141, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.floor", 142, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.trunc", 143, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.nearest", 144, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sqrt", 145, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.add", 146, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.sub", 147, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.mul", 148, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.div", 149, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.min", 150, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.max", 151, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.copysign", 152, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.abs", 153, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.neg", 154, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.ceil", 155, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.floor", 156, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.trunc", 157, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.nearest", 158, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sqrt", 159, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.add", 160, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.sub", 161, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.mul", 162, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.div", 163, 0, 0, 5));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.min", 164, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.max", 165, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.copysign", 166, 0, 0, 2));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.wrap_i64", 167, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_s", 168, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f32_u", 169, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_s", 170, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_f64_u", 171, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_s", 172, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend_i32_u", 173, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_s", 174, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f32_u", 175, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_s", 176, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_f64_u", 177, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_s", 178, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i32_u", 179, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_s", 180, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.convert_i64_u", 181, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.demote_f64", 182, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_s", 183, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i32_u", 184, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_s", 185, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.convert_i64_u", 186, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.promote_f32", 187, 0, 0, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.reinterpret_f32", 188, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.reinterpret_f64", 189, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f32.reinterpret_i32", 190, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("f64.reinterpret_i64", 191, 0, 0, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend8_s", 192, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.extend16_s", 193, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend8_s", 194, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend16_s", 195, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.extend32_s", 196, 0, 1, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.null", 208, 15, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.is_null", 209, 0, 4, 1));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("ref.func", 210, 2, 4, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_s", 64512, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f32_u", 64513, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_s", 64514, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i32.trunc_sat_f64_u", 64515, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_s", 64516, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f32_u", 64517, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_s", 64518, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("i64.trunc_sat_f64_u", 64519, 0, 2, 3));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.init", 64520, 12, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("data.drop", 64521, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.copy", 64522, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("memory.fill", 64523, 11, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.init", 64524, 14, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("elem.drop", 64525, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.copy", 64526, 13, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.grow", 64527, 2, 3, 6));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.size", 64528, 2, 3, 4));
  _M0MPC15array5Array4pushGRP411zhanshishan9liwenfuel3src4wasm6OpInfoE(t, new _M0TP411zhanshishan9liwenfuel3src4wasm6OpInfo("table.fill", 64529, 2, 3, 6));
  return t;
}
function _M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(self) {
  switch (self.$tag) {
    case 5: {
      return "LF-E001";
    }
    case 4: {
      return "LF-E002";
    }
    case 3: {
      return "LF-E003";
    }
    case 2: {
      return "LF-E004";
    }
    case 1: {
      return "LF-E005";
    }
    default: {
      return "LF-E900";
    }
  }
}
function _M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(opcode, n) {
  _L: {
    _L$2: {
      _L$3: {
        switch (opcode) {
          case 64: {
            return BigInt.asUintN(64, _M0MPC15int645Int649from__int(200) + BigInt.asUintN(64, n * _M0MPC15int645Int649from__int(8192)));
          }
          case 64522: {
            break _L$3;
          }
          case 64523: {
            break _L$3;
          }
          case 64520: {
            break _L$2;
          }
          case 64524: {
            break _L$2;
          }
          case 64526: {
            return BigInt.asUintN(64, _M0MPC15int645Int649from__int(10) + n);
          }
          case 64527: {
            break _L;
          }
          case 64529: {
            break _L;
          }
          default: {
            return _M0MPC15int645Int649from__int(0);
          }
        }
      }
      return BigInt.asUintN(64, _M0MPC15int645Int649from__int(10) + BigInt.asUintN(64, BigInt.asIntN(64, BigInt.asUintN(64, n + 7n)) >> BigInt(3 & 63)));
    }
    return BigInt.asUintN(64, _M0MPC15int645Int649from__int(10) + n);
  }
  return _M0MPC15int645Int649from__int(100);
}
function _M0FP411zhanshishan9liwenfuel3src4cost15is__ct1__opcode(opcode) {
  switch (opcode) {
    case 12: {
      return true;
    }
    case 13: {
      return true;
    }
    case 14: {
      return true;
    }
    case 16: {
      return true;
    }
    case 17: {
      return true;
    }
    case 18: {
      return true;
    }
    case 19: {
      return true;
    }
    default: {
      return false;
    }
  }
}
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(self, opcode) {
  return opcode < 0 || opcode >= 65536 ? undefined : _M0MPC15array5Array2atGOiE(self.static_costs, opcode);
}
function _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(m) {
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$4 = _bind$3.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$4) {
      const info = _bind$3[_];
      let c;
      _L: {
        const _bind$5 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(m, info.opcode);
        if (_bind$5 === undefined) {
          return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel(`missing cost for ${info.name}`));
        } else {
          const _Some = _bind$5;
          const _c = _Some;
          c = _c;
          break _L;
        }
      }
      if (c < 0 || c > 1048576) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel(`cost out of range for ${info.name}`));
      }
      if (_M0FP411zhanshishan9liwenfuel3src4cost15is__ct1__opcode(info.opcode) && c < 1) {
        return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel(`CT-1 violated for ${info.name}`));
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  if (m.import_call_cost < 0 || m.import_call_cost > 1048576) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel("import call cost out of range"));
  }
  if (m.import_call_cost < 1) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel("CT-1 violated for import call"));
  }
  const max_delta = 4294967295n;
  const grow_cost = _M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64, max_delta);
  if (BigInt.asIntN(64, grow_cost) < BigInt.asIntN(64, 0n)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel("CT-3 violated for memory.grow"));
  }
  const bulk_cost = _M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, max_delta);
  if (BigInt.asIntN(64, bulk_cost) < BigInt.asIntN(64, 0n)) {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE3Err(new _M0DTPC15error5Error58zhanshishan_2fliwenfuel_2fsrc_2fwasm_2eLfError_2eCostModel("CT-3 violated for memory.fill"));
  } else {
    return new _M0DTPC16result6ResultGuRP411zhanshishan9liwenfuel3src4wasm7LfErrorE2Ok(undefined);
  }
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
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(self, opcode, cost) {
  const table = _M0MPC15array5Array4makeGOiE(65536, undefined);
  const i = new _M0TPB8MutLocalGiE(0);
  while (true) {
    if (i.val < 65536) {
      _M0MPC15array5Array3setGOiE(table, i.val, _M0MPC15array5Array2atGOiE(self.static_costs, i.val));
      i.val = i.val + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0MPC15array5Array3setGOiE(table, opcode, cost);
  return new _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(table, self.import_call_cost, self.name);
}
function _M0MP411zhanshishan9liwenfuel3src4cost9CostModel24with__import__call__cost(self, cost) {
  return new _M0TP411zhanshishan9liwenfuel3src4cost9CostModel(self.static_costs, cost, self.name);
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__0() {
  const m = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(m);
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4wasm9op__table();
  const _bind$5 = _bind$4.length;
  let _tmp = 0;
  while (true) {
    const _ = _tmp;
    if (_ < _bind$5) {
      const info = _bind$4[_];
      const _bind$6 = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel12static__cost(m, info.opcode);
      const _bind$7 = _M0FPB12assert__true(!(_bind$6 === undefined), undefined, "src/cost/cost_test.mbt:7:5-7:55@zhanshishan/liwenfuel");
      if (_bind$7.$tag === 1) {
        const _ok = _bind$7;
        _ok._0;
      } else {
        return _bind$7;
      }
      _tmp = _ + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  return new _M0DTPC16result6ResultGuRPC15error5ErrorE2Ok(undefined);
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__1() {
  const m = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const _bind$3 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 1), 0, undefined, "src/cost/cost_test.mbt:14:3-14:32@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 65), 1, undefined, "src/cost/cost_test.mbt:15:3-15:32@zhanshishan/liwenfuel");
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    _ok._0;
  } else {
    return _bind$4;
  }
  const _bind$5 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 106), 1, undefined, "src/cost/cost_test.mbt:16:3-16:32@zhanshishan/liwenfuel");
  if (_bind$5.$tag === 1) {
    const _ok = _bind$5;
    _ok._0;
  } else {
    return _bind$5;
  }
  const _bind$6 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 4), 2, undefined, "src/cost/cost_test.mbt:17:3-17:32@zhanshishan/liwenfuel");
  if (_bind$6.$tag === 1) {
    const _ok = _bind$6;
    _ok._0;
  } else {
    return _bind$6;
  }
  const _bind$7 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 12), 2, undefined, "src/cost/cost_test.mbt:18:3-18:32@zhanshishan/liwenfuel");
  if (_bind$7.$tag === 1) {
    const _ok = _bind$7;
    _ok._0;
  } else {
    return _bind$7;
  }
  const _bind$8 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 108), 2, undefined, "src/cost/cost_test.mbt:19:3-19:32@zhanshishan/liwenfuel");
  if (_bind$8.$tag === 1) {
    const _ok = _bind$8;
    _ok._0;
  } else {
    return _bind$8;
  }
  const _bind$9 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 40), 3, undefined, "src/cost/cost_test.mbt:20:3-20:32@zhanshishan/liwenfuel");
  if (_bind$9.$tag === 1) {
    const _ok = _bind$9;
    _ok._0;
  } else {
    return _bind$9;
  }
  const _bind$10 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 14), 3, undefined, "src/cost/cost_test.mbt:21:3-21:32@zhanshishan/liwenfuel");
  if (_bind$10.$tag === 1) {
    const _ok = _bind$10;
    _ok._0;
  } else {
    return _bind$10;
  }
  const _bind$11 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 16), 5, undefined, "src/cost/cost_test.mbt:22:3-22:32@zhanshishan/liwenfuel");
  if (_bind$11.$tag === 1) {
    const _ok = _bind$11;
    _ok._0;
  } else {
    return _bind$11;
  }
  const _bind$12 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 63), 2, undefined, "src/cost/cost_test.mbt:23:3-23:32@zhanshishan/liwenfuel");
  if (_bind$12.$tag === 1) {
    const _ok = _bind$12;
    _ok._0;
  } else {
    return _bind$12;
  }
  const _bind$13 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 17), 8, undefined, "src/cost/cost_test.mbt:24:3-24:32@zhanshishan/liwenfuel");
  if (_bind$13.$tag === 1) {
    const _ok = _bind$13;
    _ok._0;
  } else {
    return _bind$13;
  }
  const _bind$14 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 109), 6, undefined, "src/cost/cost_test.mbt:25:3-25:32@zhanshishan/liwenfuel");
  if (_bind$14.$tag === 1) {
    const _ok = _bind$14;
    _ok._0;
  } else {
    return _bind$14;
  }
  const _bind$15 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 145), 8, undefined, "src/cost/cost_test.mbt:26:3-26:32@zhanshishan/liwenfuel");
  if (_bind$15.$tag === 1) {
    const _ok = _bind$15;
    _ok._0;
  } else {
    return _bind$15;
  }
  const _bind$16 = _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 18), 5, undefined, "src/cost/cost_test.mbt:27:3-27:32@zhanshishan/liwenfuel");
  if (_bind$16.$tag === 1) {
    const _ok = _bind$16;
    _ok._0;
  } else {
    return _bind$16;
  }
  return _M0FPC15debug10assert__eqGiE(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel8cost__of(m, 19), 8, undefined, "src/cost/cost_test.mbt:28:3-28:32@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__2() {
  const _bind$3 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64, 0n), 200n, undefined, "src/cost/cost_test.mbt:33:3-33:48@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64, 1n), 8392n, undefined, "src/cost/cost_test.mbt:34:3-34:49@zhanshishan/liwenfuel");
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    _ok._0;
  } else {
    return _bind$4;
  }
  return _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64, 3n), 24776n, undefined, "src/cost/cost_test.mbt:35:3-35:50@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__3() {
  const _bind$3 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, 0n), 10n, undefined, "src/cost/cost_test.mbt:40:3-40:49@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  const _bind$4 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, 1n), 11n, undefined, "src/cost/cost_test.mbt:41:3-41:49@zhanshishan/liwenfuel");
  if (_bind$4.$tag === 1) {
    const _ok = _bind$4;
    _ok._0;
  } else {
    return _bind$4;
  }
  const _bind$5 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, 8n), 11n, undefined, "src/cost/cost_test.mbt:42:3-42:49@zhanshishan/liwenfuel");
  if (_bind$5.$tag === 1) {
    const _ok = _bind$5;
    _ok._0;
  } else {
    return _bind$5;
  }
  const _bind$6 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, 9n), 12n, undefined, "src/cost/cost_test.mbt:43:3-43:49@zhanshishan/liwenfuel");
  if (_bind$6.$tag === 1) {
    const _ok = _bind$6;
    _ok._0;
  } else {
    return _bind$6;
  }
  return _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64522, 16n), 12n, undefined, "src/cost/cost_test.mbt:44:3-44:50@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__4() {
  const _bind$3 = _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64527, 1000n), 100n, undefined, "src/cost/cost_test.mbt:49:3-49:53@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  return _M0FPC15debug10assert__eqGlE(_M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64529, 5n), 100n, undefined, "src/cost/cost_test.mbt:50:3-50:50@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__5() {
  const m1 = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const m2 = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const _bind$3 = _M0FPC15debug10assert__eqGsE(_M0FP411zhanshishan9liwenfuel3src4cost8rule__id(m1), _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(m2), undefined, "src/cost/cost_test.mbt:57:3-57:50@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  return _M0FPC15debug10assert__eqGiE(_M0FP411zhanshishan9liwenfuel3src4cost8rule__id(m1).length, 16, undefined, "src/cost/cost_test.mbt:58:3-58:44@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__6() {
  const _bind$3 = _M0FPB12assert__true(BigInt.asIntN(64, _M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64, 4294967295n)) > BigInt.asIntN(64, 0n), undefined, "src/cost/cost_test.mbt:63:3-63:58@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  return _M0FPB12assert__true(BigInt.asIntN(64, _M0FP411zhanshishan9liwenfuel3src4cost13dynamic__cost(64523, 4294967295n)) > BigInt.asIntN(64, 0n), undefined, "src/cost/cost_test.mbt:64:3-64:60@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__7() {
  const m = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(_M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), 1, 1048577);
  let e;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(m);
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L$2;
      }
      e = _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("expected");
      break _L;
    }
    e = _try_err;
  }
  return _M0FPC15debug10assert__eqGsE(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(e), "LF-E004", undefined, "src/cost/cost_test.mbt:71:3-71:33@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__8() {
  const m = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(_M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), 1, -1);
  let e;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(m);
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L$2;
      }
      e = _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("expected");
      break _L;
    }
    e = _try_err;
  }
  return _M0FPC15debug10assert__eqGsE(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(e), "LF-E004", undefined, "src/cost/cost_test.mbt:78:3-78:33@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test39____test__636f73745f746573742e6d6274__9() {
  const m = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(_M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), 12, 0);
  let e;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(m);
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L$2;
      }
      e = _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("expected");
      break _L;
    }
    e = _try_err;
  }
  return _M0FPC15debug10assert__eqGsE(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(e), "LF-E004", undefined, "src/cost/cost_test.mbt:85:3-85:33@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__10() {
  let e1;
  let _try_err;
  _L: {
    _L$2: {
      const _bind$3 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(_M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), 16, 0));
      if (_bind$3.$tag === 1) {
        const _ok = _bind$3;
        _ok._0;
      } else {
        const _err = _bind$3;
        _try_err = _err._0;
        break _L$2;
      }
      e1 = _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("expected");
      break _L;
    }
    e1 = _try_err;
  }
  const _bind$3 = _M0FPC15debug10assert__eqGsE(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(e1), "LF-E004", undefined, "src/cost/cost_test.mbt:91:3-91:34@zhanshishan/liwenfuel");
  if (_bind$3.$tag === 1) {
    const _ok = _bind$3;
    _ok._0;
  } else {
    return _bind$3;
  }
  let e2;
  let _try_err$2;
  _L$2: {
    _L$3: {
      const _bind$4 = _M0FP411zhanshishan9liwenfuel3src4cost21validate__cost__model(_M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(_M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model(), 17, 0));
      if (_bind$4.$tag === 1) {
        const _ok = _bind$4;
        _ok._0;
      } else {
        const _err = _bind$4;
        _try_err$2 = _err._0;
        break _L$3;
      }
      e2 = _M0FPC15abort5abortGRP411zhanshishan9liwenfuel3src4wasm7LfErrorE("expected");
      break _L$2;
    }
    e2 = _try_err$2;
  }
  return _M0FPC15debug10assert__eqGsE(_M0MP411zhanshishan9liwenfuel3src4wasm7LfError4code(e2), "LF-E004", undefined, "src/cost/cost_test.mbt:93:3-93:34@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__11() {
  const base = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const changed = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel10with__cost(base, 106, 77);
  return _M0FPB12assert__true(_M0IP016_24default__implPB2Eq10not__equalGsE(_M0FP411zhanshishan9liwenfuel3src4cost8rule__id(base), _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(changed)), undefined, "src/cost/cost_test.mbt:100:3-100:61@zhanshishan/liwenfuel");
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40____test__636f73745f746573742e6d6274__12() {
  const base = _M0FP411zhanshishan9liwenfuel3src4cost20default__cost__model();
  const changed = _M0MP411zhanshishan9liwenfuel3src4cost9CostModel24with__import__call__cost(base, 21);
  return _M0FPB12assert__true(_M0IP016_24default__implPB2Eq10not__equalGsE(_M0FP411zhanshishan9liwenfuel3src4cost8rule__id(base), _M0FP411zhanshishan9liwenfuel3src4cost8rule__id(changed)), undefined, "src/cost/cost_test.mbt:107:3-107:61@zhanshishan/liwenfuel");
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBit__Async__Test__Driver__ImplE(_discard_) {}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(_discard_, _discard_$2, _discard_$3, _discard_$4, _discard_$5, _discard_$6) {
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__escape__json(value) {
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
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__catch__error(f, on_ok, on_err) {
  _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test42moonbit__test__driver__internal__js__catch(() => {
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
    on_err(new _M0DTPC15error5Error122zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalJsError_2eMoonBitTestDriverInternalJsError(err_str));
  });
}
function _M0IP411zhanshishan9liwenfuel3src20cost__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__test(_discard_, filename, index, handle_start, handle_result, error_to_string) {
  let index_map;
  _L: {
    const _bind$3 = _M0MPB3Map3getGsRPB3MapGiUWEuQRPC15error5ErrorNsEEE(_M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test48moonbit__test__driver__internal__no__args__tests, filename);
    if (_bind$3 === undefined) {
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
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
      return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(false);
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
  _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__catch__error(f, () => {
    handle_result(name, "", false);
  }, (err) => {
    handle_result(name, error_to_string(err), false);
  });
  return new _M0DTPC16result6ResultGbRP411zhanshishan9liwenfuel3src20cost__blackbox__test33MoonBitTestDriverInternalSkipTestE2Ok(true);
}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test29moonbit__test__driver__finish() {}
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, filename, index) {
  const handle_start = () => {
    const file_name = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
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
    const file_name = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__escape__json(filename);
    const message$2 = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test45moonbit__test__driver__internal__escape__json(message);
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
        case 6: {
          const _Failure = err;
          const _e = _Failure._0;
          return _e;
        }
        case 9: {
          const _InspectError = err;
          const _e$2 = _InspectError._0;
          return _e$2;
        }
        case 10: {
          const _SnapshotError = err;
          const _e$3 = _SnapshotError._0;
          return _e$3;
        }
        case 8: {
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
    const _bind$3 = _M0IP411zhanshishan9liwenfuel3src20cost__blackbox__test41MoonBit__Test__Driver__Internal__No__ArgsP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__test(async_tests, filename, index, handle_start, handle_result, error_to_string);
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
      const _bind$4 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test43MoonBit__Test__Driver__Internal__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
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
        const _bind$5 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test48MoonBit__Test__Driver__Internal__Async__No__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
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
          const _bind$6 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test50MoonBit__Test__Driver__Internal__Async__With__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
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
            const _bind$7 = _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test21MoonBit__Test__Driver9run__testGRP411zhanshishan9liwenfuel3src20cost__blackbox__test50MoonBit__Test__Driver__Internal__With__Bench__ArgsE(async_tests, filename, index, handle_start, handle_result, error_to_string);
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
      _try_err = new _M0DTPC15error5Error124zhanshishan_2fliwenfuel_2fsrc_2fcost__blackbox__test_2eMoonBitTestDriverInternalSkipTest_2eMoonBitTestDriverInternalSkipTest("");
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
function _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40moonbit__test__driver__internal__execute(tests) {
  const async_tests = [];
  const _bind$3 = 0;
  const _bind$4 = tests.length;
  let _tmp = _bind$3;
  while (true) {
    const i = _tmp;
    if (i < _bind$4) {
      const entry = i >>> 0 < tests.length ? tests[i] : $oob();
      _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test44moonbit__test__driver__internal__do__execute(async_tests, _M0MP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBitTestDriverInternalTestEntry8filename(entry), _M0MP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBitTestDriverInternalTestEntry5index(entry));
      _tmp = i + 1 | 0;
      continue;
    } else {
      break;
    }
  }
  _M0IP016_24default__implP411zhanshishan9liwenfuel3src20cost__blackbox__test28MoonBit__Async__Test__Driver17run__async__testsGRP411zhanshishan9liwenfuel3src20cost__blackbox__test34MoonBit__Async__Test__Driver__ImplE(async_tests);
}
(() => {
  const test_params = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test38moonbit__test__driver__js__parse__args();
  _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40moonbit__test__driver__internal__execute(test_params);
  _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test29moonbit__test__driver__finish();
})();
exports.moonbit_test_driver_finish = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test29moonbit__test__driver__finish;
exports.moonbit_test_driver_internal_execute = _M0FP411zhanshishan9liwenfuel3src20cost__blackbox__test40moonbit__test__driver__internal__execute;
//# sourceMappingURL=cost.blackbox_test.js.map
