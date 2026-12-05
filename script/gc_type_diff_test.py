#!/usr/bin/env python3
"""Differentially check GC type integrity against an external validator.

The long-term plan's input-change acceptance table requires that a type
reference change is rejected by an independent scan or artifact binding,
and that an external validator checks type validity. This script builds a
set of type-only modules, runs `gc-type-check` and `wasm-tools validate`,
and pins three properties:

- every module our check rejects is also rejected by the external validator;
- modules accepted by both are pinned as agreed;
- field and function signature subtyping are checked on our side, so the
  cases that previously measured an exclusion now agree with the external
  validator;
- GC instruction type operands (type indices, field indices and heap types)
  and Core instruction type operands (block types, call_indirect indices and
  concrete heap types) are checked in the code section and agree with the
  external validator.

Exit: 0 all checks passed; 1 mismatch; 77 wasm-tools is unavailable.
"""

import argparse
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHECKS = 0


def check(condition, label):
    global CHECKS
    if not condition:
        raise AssertionError(label)
    CHECKS += 1


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(index, payload):
    return bytes([index]) + uleb(len(payload)) + payload


def type_module(payload_hex):
    payload = bytes.fromhex(payload_hex)
    return b"\0asm\x01\0\0\0" + section(1, payload)


def code_module(
    type_payload_hex, body_hex, table_hex=None,
    elem_hex=None, datacount_hex=None, data_hex=None,
    memory_hex=None, global_hex=None, start_hex=None, import_hex=None,
    export_hex=None, func_count=1, code_count=1, omit_func_section=False,
):
    """A module with one function whose body carries GC or Core instructions."""
    type_payload = bytes.fromhex(type_payload_hex)
    body = bytes.fromhex(body_hex)
    func_payload = uleb(func_count) + b"\x00" * func_count
    body_payload = uleb(code_count)
    for _ in range(code_count):
        body_payload += uleb(len(body)) + body
    parts = b"\0asm\x01\0\0\0" + section(1, type_payload)
    if import_hex is not None:
        parts += section(2, bytes.fromhex(import_hex))
    if not omit_func_section:
        parts += section(3, func_payload)
    if table_hex is not None:
        parts += section(4, bytes.fromhex(table_hex))
    if memory_hex is not None:
        parts += section(5, bytes.fromhex(memory_hex))
    if global_hex is not None:
        parts += section(6, bytes.fromhex(global_hex))
    if export_hex is not None:
        parts += section(7, bytes.fromhex(export_hex))
    if start_hex is not None:
        parts += section(8, bytes.fromhex(start_hex))
    if elem_hex is not None:
        parts += section(9, bytes.fromhex(elem_hex))
    if datacount_hex is not None:
        parts += section(12, bytes.fromhex(datacount_hex))
    parts += section(10, body_payload)
    if data_hex is not None:
        parts += section(11, bytes.fromhex(data_hex))
    return parts


def ref_func_module(
    body_hex, export_func=None, elem_payload_hex=None,
    import_funcs=0, globals_payload_hex=None,
):
    """One module with one defined function and optional declarations."""
    body = bytes.fromhex(body_hex)
    parts = (
        b"\0asm\x01\0\0\0"
        + section(1, b"\x01\x60\x00\x00")
    )
    if import_funcs:
        parts += section(2, b"\x01\x01m\x01f\x00\x00")
    parts += section(3, b"\x01\x00")
    if globals_payload_hex is not None:
        parts += section(6, bytes.fromhex(globals_payload_hex))
    if export_func is not None:
        parts += section(7, b"\x01\x01e\x00" + uleb(export_func))
    if elem_payload_hex is not None:
        parts += section(9, bytes.fromhex(elem_payload_hex))
    parts += section(10, b"\x01" + uleb(len(body)) + body)
    return parts


def table_op_module(
    body_hex, table_payload_hex=None, elem_payload_hex=None,
    type_payload_hex="01600000",
):
    """One module with one defined function and optional tables/segments."""
    body = bytes.fromhex(body_hex)
    parts = (
        b"\0asm\x01\0\0\0"
        + section(1, bytes.fromhex(type_payload_hex))
        + section(3, b"\x01\x00")
    )
    if table_payload_hex is not None:
        parts += section(4, bytes.fromhex(table_payload_hex))
    if elem_payload_hex is not None:
        parts += section(9, bytes.fromhex(elem_payload_hex))
    parts += section(10, b"\x01" + uleb(len(body)) + body)
    return parts


def call_ref_module(type_payload_hex, call_type_index):
    """Two functions; the second calls the first through call_ref."""
    type_payload = bytes.fromhex(type_payload_hex)
    func_payload = b"\x02\x00\x00"
    export_payload = b"\x01\x01f\x00\x00"
    callee = bytes.fromhex("00 0B")
    caller = (
        bytes.fromhex("00 D2 00 14")
        + uleb(call_type_index)
        + b"\x0B"
    )
    body_payload = (
        b"\x02"
        + uleb(len(callee)) + callee
        + uleb(len(caller)) + caller
    )
    return (
        b"\0asm\x01\0\0\0"
        + section(1, type_payload)
        + section(3, func_payload)
        + section(7, export_payload)
        + section(10, body_payload)
    )


CASES = [
    # name, type-section payload, our status, external result, exclusion
    ("core", "01600000", "valid", "accept", None),
    ("nonfinal-sub", "0250005F017F005001005F017F00", "valid", "accept", None),
    ("mutual-rec", "014E025F016301005F01630000", "valid", "accept", None),
    ("final-super", "025F017F005001005F017F00", "invalid", "reject", None),
    ("kind-mismatch", "0250005F017F00500100600000", "invalid", "reject", None),
    ("multi-super", "0350005F017F0050005F017F00500200015F017F00", "invalid", "reject", None),
    ("ref-oob", "015F01630500", "invalid", "reject", None),
    ("forward-field-reference", "025F016301005F00", "invalid", "reject", None),
    ("forward-func-param", "0260016301005F00", "invalid", "reject", None),
    ("forward-to-rec", "025F016301004E015F00", "invalid", "reject", None),
    ("group-member-later-type", "024E015F016301005F00", "invalid", "reject", None),
    ("self-reference", "015F01630000", "valid", "accept", None),
    ("backward-reference", "025F005F01630000", "valid", "accept", None),
    ("forward-super", "014E025001015F017F0050005F017F00", "error", "reject", None),
    # Field and function signature subtyping are now part of our checks.
    ("field-mutability", "0250005F017F015001005F017E01", "invalid", "reject", None),
    ("function-signature", "02500060017F0050010060017E00", "invalid", "reject", None),
    ("array-mutability", "0250005E7F015001005E7E01", "invalid", "reject", None),
    ("field-covariance", "0250005F016B005001005F017100", "valid", "accept", None),
    ("func-result-covariance", "0250006000016B50010060000171", "valid", "accept", None),
    ("func-param-contravariance", "0250006001710050010060016E00", "valid", "accept", None),
    # Struct subtyping is prefix extension: extra fields may follow the
    # supertype's field list; dropping or reordering a prefix field may not.
    ("field-prefix-extension", "0250005F017F005001005F027F007E00", "valid", "accept", None),
    ("field-prefix-extension-ref", "0250005F027F007E005001005F037F007E00647000",
     "valid", "accept", None),
    ("field-prefix-mutable", "0250005F017F015001005F027F016F00", "valid", "accept", None),
    ("field-prefix-short", "0250005F027F007E005001005F017F00", "invalid", "reject", None),
    ("field-prefix-mismatch", "0250005F017F005001005F027E007F00", "invalid", "reject", None),
]

CODE_CASES = [
    # name, type-section payload, body, our status, external result
    ("code-struct-new", "026000005F017F00", "004107FB00011A0B", "valid", "accept"),
    ("code-field-oob", "026000005F017F00", "00FB0101FB0201011A0B", "invalid", "reject"),
    ("code-kind-mismatch", "01600000", "0041074100FB06001A0B", "invalid", "reject"),
    ("code-type-oob", "01600000", "0041074100FB06051A0B", "invalid", "reject"),
    ("code-heaptype-oob", "01600000", "00D06EFB14051A0B", "invalid", "reject"),
    ("code-array-new", "026000005E7F00", "0041074100FB06011A0B", "valid", "accept"),
    ("code-struct-new-default-nullable", "026000005F01637000",
     "00FB01011A0B", "valid", "accept"),
    ("code-struct-new-default-nondefaultable", "026000005F01647000",
     "00FB01011A0B", "invalid", "reject"),
    ("code-array-new-default-nullable", "026000005E637000",
     "004100FB07011A0B", "valid", "accept"),
    ("code-array-new-default-nondefaultable", "026000005E647000",
     "004100FB07011A0B", "invalid", "reject"),
    ("code-struct-get-unpacked", "026000005F017F00",
     "0000FB0201001A0B", "valid", "accept"),
    ("code-struct-get-packed", "026000005F017800",
     "0000FB0201001A0B", "invalid", "reject"),
    ("code-struct-get-s-packed", "026000005F017800",
     "0000FB0301001A0B", "valid", "accept"),
    ("code-struct-get-s-unpacked", "026000005F017F00",
     "0000FB0301001A0B", "invalid", "reject"),
    ("code-struct-set-mutable", "026000005F017F01",
     "0000FB0501001A0B", "valid", "accept"),
    ("code-struct-set-immutable", "026000005F017F00",
     "0000FB0501001A0B", "invalid", "reject"),
    ("code-array-get-unpacked", "026000005E7F00",
     "0000FB0B011A0B", "valid", "accept"),
    ("code-array-get-packed", "026000005E7800",
     "0000FB0B011A0B", "invalid", "reject"),
    ("code-array-get-u-packed", "026000005E7800",
     "0000FB0D011A0B", "valid", "accept"),
    ("code-array-get-u-unpacked", "026000005E7F00",
     "0000FB0D011A0B", "invalid", "reject"),
    ("code-array-set-mutable", "026000005E7F01",
     "0000FB0E011A0B", "valid", "accept"),
    ("code-array-set-immutable", "026000005E7F00",
     "0000FB0E011A0B", "invalid", "reject"),
    ("code-array-fill-mutable", "026000005E7F01",
     "0000FB10011A0B", "valid", "accept"),
    ("code-array-fill-immutable", "026000005E7F00",
     "0000FB10011A0B", "invalid", "reject"),
    ("code-array-copy-valid", "036000005E7F015E7F00",
     "0000FB1101021A0B", "valid", "accept"),
    ("code-array-copy-immutable-destination", "036000005E7F005E7F01",
     "0000FB1101021A0B", "invalid", "reject"),
    ("code-array-copy-same-type", "026000005E7F01",
     "0000FB1101011A0B", "valid", "accept"),
    ("code-brcast-valid", "01600000",
     "00027000FB18000070700B1A0B", "valid", "accept"),
    ("code-brcast-fail-flags-1", "01600000",
     "00027000FB19010070700B1A0B", "valid", "accept"),
    ("code-brcast-flags-malformed", "01600000",
     "00027000FB18040070700B1A0B", "error", "reject"),
    ("code-brcast-abstract-downcast", "01600000",
     "00026E00FB1803006E6B0B1A0B", "valid", "accept"),
    ("code-brcast-abstract-upcast", "01600000",
     "00026B00FB1803006B6E0B1A0B", "invalid", "reject"),
    ("code-brcast-nonnull-target", "01600000",
     "00027000FB18010070700B1A0B", "valid", "accept"),
    ("code-brcast-nullable-target", "01600000",
     "0002647000FB18020070700B1A0B", "invalid", "reject"),
    ("code-brcast-struct-identical",
     "036000005F017F005F017F00",
     "00026B0000FB18030001020B1A0B", "valid", "accept"),
    ("code-brcast-unrelated-structs",
     "036000005F017F005F017E00",
     "00026B0000FB18030001020B1A0B", "invalid", "reject"),
    ("code-brcast-declared-subtype",
     "0360000050005F017F005001015F017F00",
     "00026B0000FB18030001020B1A0B", "valid", "accept"),
    ("code-brcast-declared-supertype",
     "0360000050005F017F005001015F017F00",
     "00026B0000FB18030002010B1A0B", "invalid", "reject"),
    ("code-brcast-sibling-subtypes",
     "0460000050005F017F005001015F017F005001015F017F00",
     "00026B0000FB18030002030B1A0B", "valid", "accept"),
    ("code-brcast-finality-mismatch",
     "036000005F017F0050005F017F00",
     "00026B0000FB18030001020B1A0B", "invalid", "reject"),
    ("code-brcast-rec-group-plain",
     "036000004E025F017F005F005F017F00",
     "00026B0000FB18030001030B1A0B", "invalid", "reject"),
    ("code-brcast-rec-group-aligned",
     "036000004E025F017F005F004E025F017F005F00",
     "00026B0000FB18030001030B1A0B", "valid", "accept"),
    ("code-brcast-rec-group-swapped",
     "036000004E025F017F005F017F004E025F017F005F017F00",
     "00026B0000FB18030001040B1A0B", "invalid", "reject"),
    ("code-brcast-rec-group-sibling-differs",
     "036000004E025F017F005F004E025F017F005F017E00",
     "00026B0000FB18030001030B1A0B", "invalid", "reject"),
    ("code-brcast-rec-group-member-position",
     "026000004E025F017F005F017F00",
     "00026B0000FB18030001020B1A0B", "invalid", "reject"),
    ("code-brcast-rec-group-singleton-plain",
     "036000005F017F004E015F017F00",
     "00026B0000FB18030001020B1A0B", "valid", "accept"),
    ("code-brcast-rec-group-recursive",
     "036000004E015F016301004E015F01630200",
     "00026B0000FB18030001020B1A0B", "valid", "accept"),
    ("code-brcast-rec-group-mutual",
     "036000004E025F016302005F016301004E025F016304005F01630300",
     "00026B0000FB18030001030B1A0B", "valid", "accept"),
    ("code-brcast-fail-abstract-upcast", "01600000",
     "00026B00FB1903006B6E0B1A0B", "invalid", "reject"),
    ("code-control-label-oob", "01600000",
     "000C010B", "error", "reject"),
    ("code-control-brtable-oob", "01600000",
     "0002400E00020B0B", "error", "reject"),
    ("code-control-brcast-label-oob", "01600000",
     "00024000FB1803026E6B0B0B", "error", "reject"),
    ("code-control-brnull-label-oob", "01600000",
     "00024000D5020B0B", "error", "reject"),
    ("code-control-else-outside-if", "01600000",
     "000240050B0B", "error", "reject"),
    ("code-control-missing-end", "01600000",
     "0002400B", "error", "reject"),
    ("code-control-extra-end", "01600000",
     "000B0B", "error", "reject"),
    ("code-select-zero-arity", "01600000",
     "001C000B", "error", "reject"),
    ("code-select-two-arity", "01600000",
     "001C027F7F0B", "error", "reject"),
    ("code-array-copy-struct-identical",
     "056000005F017F005F017F005E6301015E630201",
     "0000FB1103040B", "valid", "accept"),
    ("code-array-copy-declared-subtype",
     "0560000050005F017F005001015F017F005E6301015E630201",
     "0000FB1103040B", "valid", "accept"),
    ("code-array-copy-unrelated-structs",
     "056000005F017F005F017E005E6301015E630201",
     "0000FB1103040B", "invalid", "reject"),
    ("code-array-copy-abstract-direction",
     "046000005F017F005E636B015E636E01",
     "0000FB1103020B", "valid", "accept"),
    ("code-array-copy-abstract-reverse",
     "046000005F017F005E636B015E636E01",
     "0000FB1102030B", "invalid", "reject"),
    ("code-array-copy-nullability",
     "046000005F017F005E646B015E636B01",
     "0000FB1103020B", "valid", "accept"),
    ("code-array-copy-nullability-reverse",
     "046000005F017F005E646B015E636B01",
     "0000FB1102030B", "invalid", "reject"),
    ("code-array-copy-numeric-mismatch",
     "036000005E7F015E7E01",
     "0000FB1102010B", "invalid", "reject"),
]

SEGMENT_CASES = [
    # name, type-section payload, body, element, datacount, data, ours, external
    ("code-array-new-data-valid", "026000005E7F01",
     "0041004100FB0901001A0B", None, "01", "010100", "valid", "accept"),
    ("code-array-new-data-oob", "026000005E7F01",
     "0041004100FB0901001A0B", None, "00", None, "invalid", "reject"),
    ("code-array-new-data-no-datacount", "026000005E7F01",
     "0041004100FB0901001A0B", None, None, "010100", "invalid", "reject"),
    ("code-array-new-data-reference-storage", "026000005E637001",
     "0041004100FB0901001A0B", None, "01", "010100", "invalid", "reject"),
    ("code-array-new-elem-valid", "026000005E637000",
     "0041004100FB0A01001A0B", "01010000", None, None, "valid", "accept"),
    ("code-array-new-elem-oob", "026000005E637000",
     "0041004100FB0A01001A0B", None, None, None, "invalid", "reject"),
    ("code-array-new-elem-numeric-storage", "026000005E7F01",
     "0041004100FB0A01001A0B", "01010000", None, None, "invalid", "reject"),
    ("code-array-new-elem-type-mismatch", "026000005E636E01",
     "0041004100FB0A01001A0B", "0101000100", None, None, "invalid", "reject"),
    ("code-array-new-elem-type-match", "026000005E636B01",
     "0041004100FB0A01001A0B", "0105636B01D06B0B", None, None, "valid", "accept"),
    ("code-array-new-elem-nonnull-target", "026000005E647000",
     "0041004100FB0A01001A0B", "0101000100", None, None, "valid", "accept"),
    ("code-array-init-elem-type-mismatch", "026000005E636E01",
     "0041004100FB1301001A0B", "0101000100", None, None, "invalid", "reject"),
]

def nm(text):
    raw = text.encode()
    return uleb(len(raw)) + raw


def shape_module(parts):
    return b"\0asm\x01\0\0\0" + b"".join(
        section(index, payload) for index, payload in parts
    )


FUNC_STRUCT = bytes.fromhex("026000005F017F00")
FUNC_ONLY = bytes.fromhex("01600000")
SHAPE_CASES = [
    # name, sections, our status, external result
    ("shape-func-struct", [(1, FUNC_STRUCT), (3, b"\x01\x01"),
                           (10, b"\x01\x02\x00\x0B")], "invalid", "reject"),
    ("shape-func-oob", [(1, FUNC_ONLY), (3, b"\x01\x05"),
                        (10, b"\x01\x02\x00\x0B")], "invalid", "reject"),
    ("shape-local-oob", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                         (10, b"\x01\x05\x01\x01\x63\x05\x0B")], "invalid", "reject"),
    ("shape-table-oob", [(1, FUNC_ONLY), (4, b"\x01\x63\x05\x00\x00")],
     "invalid", "reject"),
    ("shape-table-struct", [(1, FUNC_STRUCT), (4, b"\x01\x63\x01\x00\x00")],
     "valid", "accept"),
    ("shape-global-oob", [(1, FUNC_ONLY),
                          (6, b"\x01\x63\x05\x00\xD0\x00\x0B")],
     "invalid", "reject"),
    ("shape-elem-oob", [(1, FUNC_ONLY), (9, b"\x01\x05\x63\x05\x00")],
     "invalid", "reject"),
    ("shape-elem-expr-oob", [(1, FUNC_ONLY),
                             (9, b"\x01\x05\x70\x01\xD0\x05\x0B")],
     "invalid", "reject"),
    ("shape-import-func-struct",
     [(1, FUNC_STRUCT), (2, b"\x01" + nm("m") + nm("f") + b"\x00\x01")],
     "invalid", "reject"),
    ("shape-local-valid", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                           (10, b"\x01\x05\x01\x01\x63\x00\x0B")],
     "valid", "accept"),
    # Active element segments must target an existing table whose element
    # type admits the segment's declared type (index segments are non-null
    # (ref func), expression segment flags 4 are nullable funcref).
    ("shape-elem-table-match", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                (4, b"\x01\x70\x00\x01"),
                                (9, b"\x01\x00\x41\x00\x0B\x01\x00"),
                                (10, b"\x01\x02\x00\x0B")],
     "valid", "accept"),
    ("shape-elem-table-extern", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (4, b"\x01\x6F\x00\x01"),
                                 (9, b"\x01\x00\x41\x00\x0B\x01\x00"),
                                 (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    ("shape-elem-table-explicit-extern", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                          (4, b"\x01\x70\x00\x01"),
                                          (9, b"\x01\x06\x00\x41\x00\x0B\x6F\x01\xD0\x6F\x0B"),
                                          (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    ("shape-elem-table-concrete", [(1, FUNC_STRUCT), (3, b"\x01\x00"),
                                   (4, b"\x02\x70\x00\x01\x63\x00\x00\x01"),
                                   (9, b"\x01\x02\x01\x41\x00\x0B\x00\x01\x00"),
                                   (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    ("shape-elem-table-oob", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                              (4, b"\x01\x70\x00\x01"),
                              (9, b"\x01\x02\x05\x41\x00\x0B\x00\x01\x00"),
                              (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    ("shape-elem-passive-extern", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                  (4, b"\x01\x70\x00\x01"),
                                  (9, b"\x01\x05\x6F\x01\xD0\x6F\x0B"),
                                  (10, b"\x01\x02\x00\x0B")],
     "valid", "accept"),
    ("shape-elem-nonnull-index", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                  (4, b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B"),
                                  (9, b"\x01\x00\x41\x00\x0B\x01\x00"),
                                  (10, b"\x01\x02\x00\x0B")],
     "valid", "accept"),
    ("shape-elem-nonnull-expr", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (4, b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B"),
                                 (9, b"\x01\x04\x41\x00\x0B\x01\xD2\x00\x0B"),
                                 (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
]

# 内存页上限：32 位内存的 min/max 不得超过 65536 页（4 GiB）。
# 表上限没有这条页规则，65537 页的表仍是合法模块。
PAGE_CASES = [
    ("memory-min-65537", [(5, b"\x01\x00\x81\x80\x04")],
     "invalid", "reject"),
    ("memory-max-65537", [(5, b"\x01\x01\x01\x81\x80\x04")],
     "invalid", "reject"),
    ("memory-both-65537", [(5, b"\x01\x01\x81\x80\x04\x81\x80\x04")],
     "invalid", "reject"),
    ("import-memory-min-65537",
     [(2, b"\x01\x01m\x01t\x02\x00\x81\x80\x04")],
     "invalid", "reject"),
    ("memory-min-65536", [(5, b"\x01\x00\x80\x80\x04")],
     "valid", "accept"),
    ("memory-min-eq-max-65536",
     [(5, b"\x01\x01\x80\x80\x04\x80\x80\x04")],
     "valid", "accept"),
    ("table-min-65537", [(4, b"\x01\x70\x00\x81\x80\x04")],
     "valid", "accept"),
]

# limits 的 min/max 是任意 u32：大于 2^31-1 的取值按无符号语义比较与
# 渲染，外部校验器接受合法的大值。
WIDE_LIMIT_CASES = [
    ("table-min-above-2p31-valid",
     [(4, b"\x01\x70\x00\xFF\xFF\xFF\xFF\x0F")], "valid", "accept"),
    ("table-max-above-2p31-valid",
     [(4, b"\x01\x70\x01\x01\xFF\xFF\xFF\xFF\x0F")], "valid", "accept"),
    ("table-unsigned-min-greater-than-max",
     [(4, b"\x01\x70\x01\xFF\xFF\xFF\xFF\x0F\x01")], "invalid", "reject"),
    ("memory-max-above-ceiling",
     [(5, b"\x01\x01\x01\xFF\xFF\xFF\xFF\x0F")], "invalid", "reject"),
    ("import-table-min-above-2p31-valid",
     [(2, b"\x01\x01m\x01t\x01\x70\x00\xFF\xFF\xFF\xFF\x0F")],
     "valid", "accept"),
]

# limits flags 是单字节字面量，不是 u32 LEB 字段；填充编码 `80 00` 不是
# 合法的 flags 0，外部校验器按无效 flags 拒绝。
PADDED_FLAGS_CASES = [
    ("table-flags-padded",
     [(4, b"\x01\x70\x80\x00\x01")], "unsupported", "reject"),
    ("import-table-flags-padded",
     [(2, b"\x01\x01m\x01t\x01\x70\x80\x00\x01")],
     "unsupported", "reject"),
    ("import-memory-flags-padded",
     [(2, b"\x01\x01m\x01m\x02\x80\x00\x01")],
     "unsupported", "reject"),
]

# threads 的 shared 表标记（flags 2/3）与 64 位表（flags 4）都属于未支持
# 提案；外部校验器同样拒绝，分析命令按 LF-E002 拒绝。
SHARED_TABLE_CASES = [
    ("table-shared-with-max",
     [(4, b"\x01\x70\x03\x01\x02")], "unsupported", "reject"),
    ("table-shared-no-max",
     [(4, b"\x01\x70\x02\x01")], "unsupported", "reject"),
    ("import-table-shared-with-max",
     [(2, b"\x01\x01m\x01t\x01\x70\x03\x01\x02")],
     "unsupported", "reject"),
    # table64 是 wasm-tools 已启用的提案特性；本项目按未支持特性拒绝，
    # 属于声明内的 fail-closed 差异，不是差分漏检。
    ("table64-limits",
     [(4, b"\x01\x70\x04\x01")], "unsupported", "accept"),
]

# shared-everything-threads 的 import groups：外部校验器接受，本项目
# 按未支持提案拒绝（LF-E002），不是差分漏检。
IMPORT_GROUP_CASES = [
    ("import-groups-shared-everything",
     [(2, b"\x02\x00\x00\x7f\x02\x01\x33\x03\x7f\x01\x01\x27\x03\x7b\x00"
           b"\x00\x01\x36\x02\x01\xc4\x68\xfe\xcc\x01")],
     "unsupported", "accept"),
]

# 自定义节名称必须落在载荷内且是合法 UTF-8；名称之后的内容不解释。
CUSTOM_CASES = [
    ("custom-name-truncated",
     [(0, b"\x80\x70\x01")], "error", "reject"),
    ("custom-name-invalid-utf8",
     [(0, b"\x01\xFF")], "error", "reject"),
    ("custom-name-valid",
     [(0, b"\x01a\x00")], "valid", "accept"),
]

# ref.func 的声明来源：函数导出、元素段、全局初始化与表初始化表达式都
# 声明被引用的函数；start 节的函数索引不声明。
REF_DECL_CASES = [
    ("ref-func-global-init-declares",
     [(1, FUNC_ONLY), (3, b"\x01\x00"),
      (6, b"\x01\x70\x00\xD2\x00\x0B"),
      (10, b"\x01\x05\x00\xD2\x00\x1A\x0B")], "valid", "accept"),
    ("ref-func-table-init-declares",
     [(1, FUNC_ONLY), (3, b"\x01\x00"),
      (4, b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B"),
      (10, b"\x01\x05\x00\xD2\x00\x1A\x0B")], "valid", "accept"),
    ("ref-func-global-cross-function",
     [(1, FUNC_ONLY), (3, b"\x02\x00\x00"),
      (6, b"\x01\x70\x00\xD2\x00\x0B"),
      (10, b"\x02\x02\x00\x0B\x05\x00\xD2\x00\x1A\x0B")],
     "valid", "accept"),
    ("ref-func-start-undeclared",
     [(1, FUNC_ONLY), (3, b"\x02\x00\x00"), (8, b"\x00"),
      (10, b"\x02\x02\x00\x0B\x05\x00\xD2\x00\x1A\x0B")],
     "invalid", "reject"),
]

STRUCTURE_CASES = [
    # 节序与重复节：两个扫描器与四条分析命令都必须独立 fail-closed。
    ("order-valid", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                     (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("order-datacount-correct", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (9, b"\x01\x01\x00\x00"), (12, b"\x01"),
                                 (10, b"\x01\x02\x00\x0B"),
                                 (11, b"\x01\x01\x00")], "valid", "accept"),
    ("order-func-before-type", [(3, b"\x01\x00"), (1, FUNC_ONLY),
                                (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-code-before-func", [(1, FUNC_ONLY), (10, b"\x01\x02\x00\x0B"),
                                (3, b"\x01\x00")], "error", "reject"),
    ("order-memory-before-func", [(1, FUNC_ONLY), (5, b"\x01\x00\x01"),
                                  (3, b"\x01\x00"),
                                  (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-global-before-func", [(1, FUNC_ONLY),
                                  (6, b"\x01\x7F\x00\x41\x00\x0B"),
                                  (3, b"\x01\x00"),
                                  (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-export-before-global", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                    (7, b"\x01\x01f\x00\x00"),
                                    (6, b"\x01\x7F\x00\x41\x00\x0B"),
                                    (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-start-after-code", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                (10, b"\x01\x02\x00\x0B"), (8, b"\x00")],
     "error", "reject"),
    ("order-elem-after-code", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                               (10, b"\x01\x02\x00\x0B"),
                               (9, b"\x01\x01\x00\x00")], "error", "reject"),
    ("order-data-before-code", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                (11, b"\x01\x01\x00"),
                                (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-datacount-after-code", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                    (10, b"\x01\x02\x00\x0B"), (12, b"\x01")],
     "error", "reject"),
    ("order-datacount-before-elem", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                     (12, b"\x01"), (9, b"\x01\x01\x00\x00"),
                                     (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-type", [(1, FUNC_ONLY), (1, FUNC_ONLY), (3, b"\x01\x00"),
                        (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-import", [(1, FUNC_ONLY), (2, b"\x01\x01m\x01f\x00\x00"),
                          (2, b"\x01\x01m\x01f\x00\x00"), (3, b"\x01\x00"),
                          (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-function", [(1, FUNC_ONLY), (3, b"\x01\x00"), (3, b"\x00"),
                            (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-table", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                         (4, b"\x01\x70\x00\x01"), (4, b"\x01\x70\x00\x01"),
                         (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-memory", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (5, b"\x01\x00\x01"), (5, b"\x01\x00\x01"),
                          (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-global", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (6, b"\x01\x7F\x00\x41\x00\x0B"),
                          (6, b"\x01\x7F\x00\x41\x00\x0B"),
                          (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-export", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (7, b"\x01\x01f\x00\x00"), (7, b"\x01\x01f\x00\x00"),
                          (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-start", [(1, FUNC_ONLY), (3, b"\x01\x00"), (8, b"\x00"),
                         (8, b"\x00"), (10, b"\x01\x02\x00\x0B")],
     "error", "reject"),
    ("order-dup-element", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                           (9, b"\x01\x01\x00\x00"), (9, b"\x01\x01\x00\x00"),
                           (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("order-dup-code", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                        (10, b"\x01\x02\x00\x0B"), (10, b"\x01\x02\x00\x0B")],
     "error", "reject"),
    ("order-dup-datacount", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x01"),
                             (12, b"\x01"), (10, b"\x01\x02\x00\x0B")],
     "error", "reject"),
    ("datacount-1-data-1", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x01"),
                            (10, b"\x01\x02\x00\x0B"),
                            (11, b"\x01\x01\x00")], "valid", "accept"),
    ("datacount-0-no-data", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x00"),
                             (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("datacount-absent-data-1", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (10, b"\x01\x02\x00\x0B"),
                                 (11, b"\x01\x01\x00")], "valid", "accept"),
    ("datacount-2-data-1", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x02"),
                            (10, b"\x01\x02\x00\x0B"),
                            (11, b"\x01\x01\x00")], "error", "reject"),
    ("datacount-1-no-data", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x01"),
                             (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("datacount-0-data-1", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x00"),
                            (10, b"\x01\x02\x00\x0B"),
                            (11, b"\x01\x01\x00")], "error", "reject"),
    ("datacount-1-data-2", [(1, FUNC_ONLY), (3, b"\x01\x00"), (12, b"\x01"),
                            (10, b"\x01\x02\x00\x0B"),
                            (11, b"\x02\x01\x00\x01\x00")], "error", "reject"),
    ("datacount-empty-payload", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (12, b""),
                                 (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("datacount-trailing-byte", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                                 (12, b"\x01\x00"),
                                 (10, b"\x01\x02\x00\x0B"),
                                 (11, b"\x01\x01\x00")], "error", "reject"),
    # 导入节与内存节的结构校验：名称 UTF-8、kind、limits。
    ("import-valid", [(1, FUNC_ONLY), (2, b"\x01\x01m\x01f\x00\x00"),
                      (3, b"\x01\x00"),
                      (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("import-memory-valid", [(1, FUNC_ONLY), (2, b"\x01\x01m\x01f\x00\x00"),
                             (3, b"\x01\x00"), (5, b"\x01\x00\x00"),
                             (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("import-bad-module-utf8", [(1, FUNC_ONLY),
                                (2, b"\x01\x01\xFF\x01f\x00\x00"),
                                (3, b"\x01\x00"),
                                (10, b"\x01\x02\x00\x0B")],
     "error", "reject"),
    ("import-bad-field-utf8", [(1, FUNC_ONLY),
                               (2, b"\x01\x01m\x01\xFF\x00\x00"),
                               (3, b"\x01\x00"),
                               (10, b"\x01\x02\x00\x0B")],
     "error", "reject"),
    ("import-bad-kind", [(1, FUNC_ONLY), (2, b"\x01\x01m\x01f\x05\x00"),
                         (3, b"\x01\x00"),
                         (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("memory-bad-limits", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                           (5, b"\x01\x03\x01"),
                           (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("memory-shared-no-max", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                              (5, b"\x01\x02\x01"),
                              (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("memory-shared-valid", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                             (5, b"\x01\x03\x01\x02"),
                             (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    # limits 的最小值与最大值顺序：导入项与定义项在同一规则下检查。
    ("table-min-gt-max", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (4, b"\x01\x70\x01\x02\x01"),
                          (10, b"\x01\x02\x00\x0B")], "invalid", "reject"),
    ("memory-min-gt-max", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                           (5, b"\x01\x01\x02\x01"),
                           (10, b"\x01\x02\x00\x0B")], "invalid", "reject"),
    ("table-min-eq-max", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (4, b"\x01\x70\x01\x01\x01"),
                          (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("memory-min-eq-max", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                           (5, b"\x01\x01\x01\x01"),
                           (10, b"\x01\x02\x00\x0B")], "valid", "accept"),
    ("import-table-min-gt-max", [(1, FUNC_ONLY),
                                 (2, b"\x01\x01m\x01f\x01\x70\x01\x02\x01"),
                                 (3, b"\x01\x00"),
                                 (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    ("import-memory-min-gt-max", [(1, FUNC_ONLY),
                                  (2, b"\x01\x01m\x01f\x02\x01\x02\x01"),
                                  (3, b"\x01\x00"),
                                  (10, b"\x01\x02\x00\x0B")],
     "invalid", "reject"),
    # 其余节载荷的结构校验：表/全局/导出/start/元素/函数/代码。
    ("global-bad-valtype", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                            (6, b"\x01\x7A\x00\x0B"),
                            (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("global-trailing", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                         (6, b"\x01\x7F\x00\x41\x00\x0B\x00"),
                         (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("export-bad-utf8", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                         (7, b"\x01\x01\xFF\x00\x00"),
                         (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("export-bad-kind", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                         (7, b"\x01\x01f\x05\x00"),
                         (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("start-trailing", [(1, FUNC_ONLY), (3, b"\x01\x00"), (8, b"\x00\x00"),
                        (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("element-bad-flags", [(1, FUNC_ONLY), (3, b"\x01\x00"), (9, b"\x01\x08"),
                           (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("func-truncated-typeidx", [(1, FUNC_ONLY), (3, b"\x01\x80"),
                                (10, b"\x01\x02\x00\x0B")], "error", "reject"),
    ("code-missing-end", [(1, FUNC_ONLY), (3, b"\x01\x00"),
                          (10, b"\x01\x02\x00\x41")], "error", "reject"),
]

REF_FUNC_CASES = [
    # name, body, export func, element payload, imported funcs,
    # global payload, our status, external result
    ("ref-code-undeclared", "00D2001A0B", None, None, 0, None, "invalid", "reject"),
    ("ref-code-exported", "00D2001A0B", 0, None, 0, None, "valid", "accept"),
    ("ref-code-elem-passive", "00D2001A0B", None, "0101000100", 0, None,
     "valid", "accept"),
    ("ref-code-elem-declarative", "00D2001A0B", None, "0103000100", 0, None,
     "valid", "accept"),
    ("ref-code-oob", "00D2051A0B", None, None, 0, None, "invalid", "reject"),
    ("ref-import-undeclared", "00D2001A0B", None, None, 1, None,
     "invalid", "reject"),
    ("ref-import-exported", "00D2001A0B", 0, None, 1, None, "valid", "accept"),
    ("ref-global-valid", "000B", None, None, 0, "017000D2000B",
     "valid", "accept"),
    ("ref-global-oob", "000B", None, None, 0, "017000D2050B",
     "invalid", "reject"),
    ("ref-elem-expr-valid", "000B", None, "01057001D2000B", 0, None,
     "valid", "accept"),
    ("ref-elem-expr-oob", "000B", None, "01057001D2050B", 0, None,
     "invalid", "reject"),
]

TABLE_OP_CASES = [
    # name, body, tables, elements, our status, external result
    ("table-get-oob", "00410025011A0B", "01700001", None, "invalid", "reject"),
    ("table-set-oob", "004100D07026010B", "01700001", None, "invalid", "reject"),
    ("table-size-oob", "00FC10011A0B", "01700001", None, "invalid", "reject"),
    ("table-grow-oob", "00D0704101FC0F011A0B", "01700001", None,
     "invalid", "reject"),
    ("table-fill-oob", "004100D0704100FC11010B", "01700001", None,
     "invalid", "reject"),
    ("table-init-table-oob", "00410041004100FC0C00010B", "01700001",
     "0101000100", "invalid", "reject"),
    ("table-init-elem-oob", "00410041004100FC0C01000B", "01700001",
     "0101000100", "invalid", "reject"),
    ("table-init-mismatch", "00410041004100FC0C00000B", "01700001",
     "01056F01D06F0B", "invalid", "reject"),
    ("table-init-valid", "00410041004100FC0C00000B", "01700001",
     "010441000B01D0700B", "valid", "accept"),
    ("table-copy-mismatch", "00410041004100FC0E00010B", "027000016F0001",
     None, "invalid", "reject"),
    ("table-copy-oob", "00410041004100FC0E00010B", "01700001", None,
     "invalid", "reject"),
    ("table-copy-valid", "00410041004100FC0E00010B", "02700001700001",
     None, "valid", "accept"),
    ("elem-drop-oob", "00FC0D010B", "01700001", "0101000100",
     "invalid", "reject"),
    ("elem-drop-valid", "00FC0D000B", "01700001", "0101000100",
     "valid", "accept"),
]

INDEX_CASES = [
    # name, type payload, body, extras, our status, external result
    ("call-valid", "01600000", "0010000B", {}, "valid", "accept"),
    ("call-oob", "01600000", "0010050B", {}, "invalid", "reject"),
    ("return-call-oob", "01600000", "0012050B", {}, "invalid", "reject"),
    ("global-get-valid", "01600000", "0023001A0B",
     {"global_hex": "017F0141000B"}, "valid", "accept"),
    ("global-get-oob", "01600000", "0023011A0B",
     {"global_hex": "017F0141000B"}, "invalid", "reject"),
    ("global-set-oob", "01600000", "00410024010B",
     {"global_hex": "017F0141000B"}, "invalid", "reject"),
    ("memory-init-valid", "01600000",
     "00410041004100FC0800000B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010041000B00"}, "valid", "accept"),
    ("memory-init-oob", "01600000",
     "00410041004100FC0801000B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010041000B00"}, "invalid", "reject"),
    ("data-drop-valid", "01600000", "00FC09000B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010041000B00"}, "valid", "accept"),
    ("data-drop-oob", "01600000", "00FC09010B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010041000B00"}, "invalid", "reject"),
    ("start-valid", "01600000", "000B", {"start_hex": "00"},
     "valid", "accept"),
    ("start-oob", "01600000", "000B", {"start_hex": "05"},
     "invalid", "reject"),
    ("start-signature", "0160017F00", "000B", {"start_hex": "00"},
     "invalid", "reject"),
    ("element-passive-func-oob", "01600000", "000B",
     {"elem_hex": "0101000105"}, "invalid", "reject"),
    ("element-decl-func-oob", "01600000", "000B",
     {"elem_hex": "0103000105"}, "invalid", "reject"),
    ("element-active-func-oob", "01600000", "000B",
     {"table_hex": "01700001", "elem_hex": "010041000B0105"},
     "invalid", "reject"),
    ("element-passive-func-valid", "01600000", "000B",
     {"elem_hex": "0101000100"}, "valid", "accept"),
    ("const-global-oob", "01600000", "000B",
     {"global_hex": "017F0023050B"}, "invalid", "reject"),
    ("const-global-self", "01600000", "000B",
     {"global_hex": "017F0023000B"}, "invalid", "reject"),
    ("const-global-forward", "01600000", "000B",
     {"global_hex": "027F0023010B7F0041000B"}, "invalid", "reject"),
    ("const-global-backward-valid", "01600000", "000B",
     {"global_hex": "027F0041000B7F0023000B"}, "valid", "accept"),
    ("const-global-mutable", "01600000", "000B",
     {"global_hex": "027F0141000B7F0023000B"}, "invalid", "reject"),
    ("table-global-import-valid", "01600000", "000B",
     {"import_hex": "01016D0167037000",
      "table_hex": "01400070000123000B"}, "valid", "accept"),
    ("table-global-import-mutable", "01600000", "000B",
     {"import_hex": "01016D0167037001",
      "table_hex": "01400070000123000B"}, "invalid", "reject"),
    ("table-global-defined-unavailable", "01600000", "000B",
     {"global_hex": "017F0041000B",
      "table_hex": "01400070000123000B"}, "invalid", "reject"),
    ("elem-expr-global-mutable", "01600000", "000B",
     {"global_hex": "017001D0700B",
      "elem_hex": "0105700123000B"}, "invalid", "reject"),
    ("data-offset-global-valid", "01600000", "000B",
     {"memory_hex": "010001", "global_hex": "017F0041000B",
      "datacount_hex": "01", "data_hex": "010023000B00"},
     "valid", "accept"),
    ("const-global-type-mismatch", "01600000", "000B",
     {"global_hex": "01700041000B"}, "invalid", "reject"),
    ("const-global-null-valid", "01600000", "000B",
     {"global_hex": "017000D0700B"}, "valid", "accept"),
    ("const-global-nonnull-null", "01600000", "000B",
     {"global_hex": "01647000D0700B"}, "invalid", "reject"),
    ("const-global-nonnull-valid", "01600000", "000B",
     {"global_hex": "01647000D2000B"}, "valid", "accept"),
    ("const-global-two-values", "01600000", "000B",
     {"global_hex": "017F00410041010B"}, "invalid", "reject"),
    ("const-global-get-type", "01600000", "000B",
     {"global_hex": "027F0041000B7E0023000B"}, "invalid", "reject"),
    ("table-init-type-mismatch", "01600000", "000B",
     {"table_hex": "01400070000141000B"}, "invalid", "reject"),
    ("table-init-null-valid", "01600000", "000B",
     {"table_hex": "014000700001D0700B"}, "valid", "accept"),
    ("data-offset-type-mismatch", "01600000", "000B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010042000B0100"}, "invalid", "reject"),
    ("element-expr-type-mismatch", "01600000", "000B",
     {"elem_hex": "0105700141000B"}, "invalid", "reject"),
    ("element-expr-null-valid", "01600000", "000B",
     {"elem_hex": "01057001D0700B"}, "valid", "accept"),
    ("element-offset-type-mismatch", "01600000", "000B",
     {"table_hex": "01700001", "elem_hex": "010042000B0100"},
     "invalid", "reject"),
    ("element-offset-valid", "01600000", "000B",
     {"table_hex": "01700001", "elem_hex": "010041000B0100"},
     "valid", "accept"),
    ("global-set-immutable", "01600000", "00410024000B",
     {"global_hex": "017F0041000B"}, "invalid", "reject"),
    ("global-set-mutable-valid", "01600000", "00410024000B",
     {"global_hex": "017F0141000B"}, "valid", "accept"),
    ("global-set-import-immutable", "01600000", "00410024000B",
     {"import_hex": "01016D0167037F00"}, "invalid", "reject"),
    ("memory-load-no-memory", "01600000", "0041002802001A0B",
     {}, "invalid", "reject"),
    ("memory-size-no-memory", "01600000", "003F001A0B",
     {}, "invalid", "reject"),
    ("memory-copy-no-memory", "01600000", "00410041004100FC0A00000B",
     {}, "invalid", "reject"),
    ("memory-init-no-memory", "01600000", "00410041004100FC0800000B",
     {"datacount_hex": "01", "data_hex": "010100"}, "invalid", "reject"),
    ("memory-copy-valid", "01600000", "00410041004100FC0A00000B",
     {"memory_hex": "010001"}, "valid", "accept"),
    ("data-drop-no-memory-valid", "01600000", "00FC09000B",
     {"datacount_hex": "01", "data_hex": "010100"}, "valid", "accept"),
    ("data-active-no-memory", "01600000", "000B",
     {"datacount_hex": "01", "data_hex": "010041000B00"}, "invalid", "reject"),
    ("data-active-valid", "01600000", "000B",
     {"memory_hex": "010001", "datacount_hex": "01",
      "data_hex": "010041000B00"}, "valid", "accept"),
    ("local-get-oob", "01600000", "0020001A0B",
     {}, "invalid", "reject"),
    ("local-get-valid", "01600000", "01017F20001A0B",
     {}, "valid", "accept"),
    ("local-set-oob", "01600000", "00410121000B",
     {}, "invalid", "reject"),
    ("local-tee-oob", "01600000", "00410122001A0B",
     {}, "invalid", "reject"),
    ("local-param-valid", "0160017F00", "0020001A0B",
     {}, "valid", "accept"),
    ("local-param-oob", "0160017F00", "0020011A0B",
     {}, "invalid", "reject"),
    ("local-groups-valid", "01600000", "02027F017E20021A0B",
     {}, "valid", "accept"),
    ("local-groups-oob", "01600000", "02027F017E20031A0B",
     {}, "invalid", "reject"),
    ("func-code-without-func", "01600000", "000B",
     {"omit_func_section": True}, "error", "reject"),
    ("func-code-missing-code", "01600000", "000B",
     {"func_count": 1, "code_count": 0}, "error", "reject"),
    ("func-code-2-vs-1", "01600000", "000B",
     {"func_count": 2, "code_count": 1}, "error", "reject"),
    ("func-code-1-vs-2", "01600000", "000B",
     {"func_count": 1, "code_count": 2}, "error", "reject"),
    ("func-code-empty-valid", "01600000", "000B",
     {"func_count": 0, "code_count": 0}, "valid", "accept"),
    ("func-code-one-valid", "01600000", "000B",
     {"func_count": 1, "code_count": 1}, "valid", "accept"),
    ("export-func-oob", "01600000", "000B",
     {"export_hex": "0101660005"}, "invalid", "reject"),
    ("export-func-valid", "01600000", "000B",
     {"export_hex": "0101660000"}, "valid", "accept"),
    ("export-table-oob", "01600000", "000B",
     {"table_hex": "01700001", "export_hex": "0101740105"},
     "invalid", "reject"),
    ("export-table-valid", "01600000", "000B",
     {"table_hex": "01700001", "export_hex": "0101740100"},
     "valid", "accept"),
    ("export-memory-oob", "01600000", "000B",
     {"memory_hex": "010001", "export_hex": "01016D0205"},
     "invalid", "reject"),
    ("export-memory-valid", "01600000", "000B",
     {"memory_hex": "010001", "export_hex": "01016D0200"},
     "valid", "accept"),
    ("export-global-oob", "01600000", "000B",
     {"global_hex": "017F0041000B", "export_hex": "0101670305"},
     "invalid", "reject"),
    ("export-global-valid", "01600000", "000B",
     {"global_hex": "017F0041000B", "export_hex": "0101670300"},
     "valid", "accept"),
    ("export-import-table-valid", "01600000", "000B",
     {"import_hex": "01016D017401700001", "export_hex": "0101740100"},
     "valid", "accept"),
    ("export-import-table-oob", "01600000", "000B",
     {"import_hex": "01016D017401700001", "export_hex": "0101740105"},
     "invalid", "reject"),
    ("export-duplicate-name", "01600000", "000B",
     {"export_hex": "020166000001660000"}, "invalid", "reject"),
    ("export-duplicate-cross-kind", "01600000", "000B",
     {"table_hex": "01700001", "export_hex": "020178000001780100"},
     "invalid", "reject"),
    ("export-duplicate-utf8-name", "01600000", "000B",
     {"export_hex": "0206E4BDA0E5A5BD000006E4BDA0E5A5BD0000"},
     "invalid", "reject"),
    ("export-utf8-name-valid", "01600000", "000B",
     {"export_hex": "0106E4BDA0E5A5BD0000"}, "valid", "accept"),
    ("export-name-invalid-utf8", "01600000", "000B",
     {"export_hex": "0101FF0000"}, "error", "reject"),
]

CALL_REF_CASES = [
    # name, type-section payload, call_ref type index, our status, external result
    ("core-call-ref-valid", "01600000", 0, "valid", "accept"),
    ("core-call-ref-struct", "026000005F017F00", 1, "invalid", "reject"),
    ("core-call-ref-oob", "01600000", 5, "invalid", "reject"),
]

CORE_CODE_CASES = [
    # name, type-section payload, body, table section, our status, external result
    ("core-block-valid", "01600000", "0002000B0B", None, "valid", "accept"),
    ("core-block-struct", "026000005F017F00", "0002010B0B", None, "invalid", "reject"),
    ("core-call-ind-valid", "01600000", "0041001100000B", "01700000", "valid", "accept"),
    ("core-call-ind-struct", "026000005F017F00", "0041001101000B", "01700000", "invalid", "reject"),
    ("core-call-ind-table-missing", "01600000", "0041001100000B", None, "invalid", "reject"),
    ("core-call-ind-table-extern", "01600000", "0041001100000B", "016F0000", "invalid", "reject"),
    ("core-call-ind-table-oob", "01600000", "0041001100010B", "01700000", "invalid", "reject"),
    ("core-call-ind-table-concrete", "02600000600000", "0041001100000B", "0163000000", "valid", "accept"),
    ("core-return-call-ind-table-extern", "01600000", "0041001300000B", "016F0000", "invalid", "reject"),
    ("core-table-non-defaultable", "01600000", "000B", "0164700000", "invalid", "reject"),
    ("core-table-initialized", "01600000", "000B", "01400064700000D2000B", "valid", "accept"),
    ("core-table-bad-flags", "01600000", "000B", "01400164700000D2000B", "error", "reject"),
    ("core-refnull-oob", "01600000", "00D0051A0B", None, "invalid", "reject"),
    ("core-refnull-valid", "01600000", "00D0001A0B", None, "valid", "accept"),
    (
        "core-select-oob", "01600000",
        "00D06ED06E41001C0163051A0B", None, "invalid", "reject",
    ),
]


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv, "--json")
    try:
        return rc, json.loads(out), err
    except json.JSONDecodeError:
        raise AssertionError(
            f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:160]!r} "
            f"stderr={err[:160]!r}"
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--wasm-tools",
        default=os.environ.get("WASM_TOOLS", "wasm-tools"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    wasm_tools = args.wasm_tools
    if os.sep in wasm_tools:
        if not Path(wasm_tools).is_file():
            return 77
    elif shutil.which(wasm_tools) is None:
        return 77

    work = Path(tempfile.mkdtemp(prefix="lf_typediff_"))

    def diff_module(name, module_bytes, expected_ours, expected_external):
        path = work / (name + ".wasm")
        path.write_bytes(module_bytes)
        invalid = 0
        if expected_ours in ("error", "unsupported"):
            code = "LF-E001" if expected_ours == "error" else "LF-E002"
            rc, _, err = run(cli, "gc-type-check", path, "--json")
            check(rc == 2, f"{name}.ours.exit")
            check(code in err, f"{name}.ours.code")
            rc, _, err = run(cli, "gc-check-type", path, "--json")
            check(rc == 2, f"{name}.recheck.exit")
            check(code in err, f"{name}.recheck.code")
            # 结构层拒绝必须同时被准入拒绝：分析命令不改变准入结论。
            # 拒绝码可以不同：准入可能先按 GC 构造拒绝（LF-E002），
            # 分析层再按结构规则拒绝（例如前向 supertype 的 LF-E001）。
            rc, out, err = run(cli, "gc-admit", path)
            check(rc in (2, 3), f"{name}.admit.exit")
        else:
            rc, report, _ = json_command(cli, "gc-type-check", path)
            expected_rc = 3 if expected_ours == "invalid" else 0
            check(rc == expected_rc, f"{name}.ours.exit")
            check(report.get("status") == expected_ours, f"{name}.ours.status")
            if expected_ours == "invalid":
                invalid = 1
            rc, recheck, _ = json_command(cli, "gc-check-type", path)
            check(rc == 0, f"{name}.recheck.exit")
            check(recheck.get("status") == "verified", f"{name}.recheck.status")
        proc = subprocess.run(
            [wasm_tools, "validate", str(path)],
            capture_output=True,
            text=True,
            check=False,
        )
        accepted = proc.returncode == 0
        check(
            accepted == (expected_external == "accept"),
            f"{name}.external expected {expected_external}: "
            f"rc={proc.returncode} stderr={proc.stderr.strip()[:160]!r}",
        )
        return invalid

    our_invalid = 0
    for name, payload, expected_ours, expected_external, _ in CASES:
        our_invalid += diff_module(
            name, type_module(payload), expected_ours, expected_external
        )
    for name, type_payload, body, expected_ours, expected_external in CODE_CASES:
        our_invalid += diff_module(
            name, code_module(type_payload, body), expected_ours, expected_external
        )
    for (
        name, type_payload, body, elem, datacount, data,
        expected_ours, expected_external,
    ) in SEGMENT_CASES:
        our_invalid += diff_module(
            name,
            code_module(type_payload, body, None, elem, datacount, data),
            expected_ours,
            expected_external,
        )
    for name, type_payload, body, table, expected_ours, expected_external in CORE_CODE_CASES:
        our_invalid += diff_module(
            name, code_module(type_payload, body, table), expected_ours, expected_external
        )
    for (
        name, body, export_func, elem_payload, import_funcs,
        globals_payload, expected_ours, expected_external,
    ) in REF_FUNC_CASES:
        our_invalid += diff_module(
            name,
            ref_func_module(
                body, export_func, elem_payload, import_funcs,
                globals_payload,
            ),
            expected_ours, expected_external,
        )
    for name, body, tables, elements, expected_ours, expected_external in TABLE_OP_CASES:
        our_invalid += diff_module(
            name,
            table_op_module(body, tables, elements),
            expected_ours, expected_external,
        )
    for name, type_payload, body, extras, expected_ours, expected_external in INDEX_CASES:
        our_invalid += diff_module(
            name, code_module(type_payload, body, **extras),
            expected_ours, expected_external,
        )
    for name, type_payload, call_type, expected_ours, expected_external in CALL_REF_CASES:
        our_invalid += diff_module(
            name, call_ref_module(type_payload, call_type),
            expected_ours, expected_external,
        )
    for name, parts, expected_ours, expected_external in SHAPE_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in PAGE_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in WIDE_LIMIT_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in PADDED_FLAGS_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in SHARED_TABLE_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in CUSTOM_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in IMPORT_GROUP_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in REF_DECL_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )
    for name, parts, expected_ours, expected_external in STRUCTURE_CASES:
        our_invalid += diff_module(
            name, shape_module(parts), expected_ours, expected_external
        )

    check(our_invalid >= 45, "at least forty-five modules are rejected by our check")
    print(
        f"gc-type-diff: {CHECKS}/{CHECKS} checks passed "
        f"({len(CASES) + len(CODE_CASES) + len(SEGMENT_CASES) + len(CORE_CODE_CASES) + len(REF_FUNC_CASES) + len(TABLE_OP_CASES) + len(INDEX_CASES) + len(CALL_REF_CASES) + len(SHAPE_CASES) + len(PAGE_CASES) + len(WIDE_LIMIT_CASES) + len(PADDED_FLAGS_CASES) + len(SHARED_TABLE_CASES) + len(CUSTOM_CASES) + len(IMPORT_GROUP_CASES) + len(REF_DECL_CASES) + len(STRUCTURE_CASES)} modules, "
        f"our-invalid {our_invalid})"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        raise SystemExit(f"gc-type-diff: FAILED: {error}")
