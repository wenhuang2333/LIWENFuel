#!/usr/bin/env python3
"""Generate the five byte-level tampering cases used by demo 02."""
import json
import sys
from pathlib import Path


def uleb(buf, pos):
    value = 0
    shift = 0
    while True:
        byte = buf[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, pos
        shift += 7


def encode_uleb(value):
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        out.append(byte | (0x80 if value else 0))
        if not value:
            return bytes(out)


def sleb(buf, pos):
    value = 0
    shift = 0
    while True:
        byte = buf[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        shift += 7
        if byte < 0x80:
            if byte & 0x40:
                value -= 1 << shift
            return value, pos


def encode_sleb(value):
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        done = (value == 0 and not byte & 0x40) or (value == -1 and byte & 0x40)
        out.append(byte if done else byte | 0x80)
        if done:
            return bytes(out)


def sections(data):
    out = []
    pos = 8
    while pos < len(data):
        section_id = data[pos]
        size, payload = uleb(data, pos + 1)
        end = payload + size
        if end > len(data):
            raise ValueError("truncated section")
        out.append((section_id, data[payload:end]))
        pos = end
    if pos != len(data):
        raise ValueError("trailing bytes")
    return out


def encode(parts):
    return data_header + b"".join(bytes([sid]) + encode_uleb(len(payload)) + payload for sid, payload in parts)


def first_body(parts):
    for index, (sid, payload) in enumerate(parts):
        if sid != 10:
            continue
        count, pos = uleb(payload, 0)
        if count < 1:
            raise ValueError("missing function body")
        size, start = uleb(payload, pos)
        end = start + size
        if end > len(payload):
            raise ValueError("truncated function body")
        body = payload[start:end]
        local_groups, local_pos = uleb(body, 0)
        for _ in range(local_groups):
            _, local_pos = uleb(body, local_pos + 1)
        return index, payload, start, end, local_pos
    raise ValueError("missing code section")


def with_body(parts, body):
    index, payload, start, end, _ = first_body(parts)
    suffix = payload[end:]
    new_payload = payload[:start - len(encode_uleb(end - start))] + encode_uleb(len(body)) + body + suffix
    result = list(parts)
    result[index] = (10, new_payload)
    return encode(result)


def function_count(parts):
    return next(uleb(payload, 0)[0] for sid, payload in parts if sid == 3)


def replace_body(parts, old, new):
    _, _, _, _, local_pos = first_body(parts)
    _, payload, start, _, _ = first_body(parts)
    body = payload[start:first_body(parts)[3]]
    offset = body.find(old, local_pos)
    if offset < 0:
        raise ValueError(f"missing byte pattern {old.hex()}")
    return with_body(parts, body[:offset] + new + body[offset + len(old):])


def delete_charge(parts):
    _, payload, start, end, local_pos = first_body(parts)
    body = payload[start:end]
    fragment = bytes.fromhex("230042037d2400230042005304401001") + b"\x0b"
    offset = body.find(fragment, local_pos)
    if offset < 0:
        raise ValueError("entry charge fragment changed")
    return with_body(parts, body[:offset] + body[offset + len(fragment):])


def change_helper(parts):
    count = function_count(parts)
    return replace_body(parts, bytes([0x10, count - 2]), bytes([0x10, count - 1]))


def change_business(parts):
    return replace_body(parts, bytes.fromhex("410141026a"), bytes.fromhex("410141056a"))


def change_rule(data):
    marker = b'"rule_sha256":"'
    offset = data.find(marker)
    if offset < 0:
        raise ValueError("missing rule digest")
    pos = offset + len(marker)
    if pos >= len(data) or data[pos] not in b"0123456789abcdef":
        raise ValueError("invalid rule digest")
    replacement = ord("0") if data[pos] != ord("0") else ord("1")
    return data[:pos] + bytes([replacement]) + data[pos + 1:]


def change_fuel(parts):
    for index, (sid, payload) in enumerate(parts):
        if sid != 6:
            continue
        count, pos = uleb(payload, 0)
        entries = []
        changed = False
        for _ in range(count):
            if pos + 2 > len(payload):
                raise ValueError("truncated global")
            valtype, mutable = payload[pos], payload[pos + 1]
            pos += 2
            opcode = payload[pos]
            if (valtype, opcode) not in ((0x7E, 0x42), (0x7F, 0x41)):
                raise ValueError("unexpected global layout")
            value, end = sleb(payload, pos + 1)
            if payload[end] != 0x0B:
                raise ValueError("unexpected global initializer")
            if valtype == 0x7E and value == 100000000:
                value = 99999999
                changed = True
            entries.append(bytes([valtype, mutable, opcode]) + encode_sleb(value) + b"\x0b")
            pos = end + 1
        if not changed:
            raise ValueError("fuel global initializer changed")
        result = list(parts)
        result[index] = (6, encode_uleb(count) + b"".join(entries))
        return encode(result)
    raise ValueError("missing global section")


data_header = b"\0asm\x01\0\0\0"


def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: tamper_vectors.py BASE.wasm FILL.wasm OUTDIR")
    base = Path(sys.argv[1]).read_bytes()
    fill = Path(sys.argv[2]).read_bytes()
    out = Path(sys.argv[3])
    out.mkdir(parents=True, exist_ok=True)
    base_parts = sections(base)
    fill_parts = sections(fill)
    cases = {
        "delete-charge": delete_charge(base_parts),
        "dynamic-helper": change_helper(fill_parts),
        "business": change_business(base_parts),
        "rule": change_rule(base),
        "fuel": change_fuel(base_parts),
    }
    for name, data in cases.items():
        path = out / f"{name}.wasm"
        path.write_bytes(data)
        print(json.dumps({"case": name, "path": str(path), "bytes": len(data)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
