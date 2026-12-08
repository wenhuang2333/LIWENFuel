## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261126 (ccd306a 2026-11-26)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 6.78 / 7.03 | 4.11 / 4.55 | 3.67 / 3.97 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.53 / 6.71 | 4.56 / 4.91 | 4.04 / 4.18 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 6.42 / 6.85 | 4.35 / 4.72 | 3.75 / 4.43 |
| coverage_table | small(<1KiB) | 148 | 447 | 5.98 / 6.33 | 4.30 / 4.55 | 3.98 / 4.06 |
| global_counter | small(<1KiB) | 68 | 356 | 6.19 / 6.88 | 4.34 / 4.78 | 4.03 / 4.47 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.18 / 6.88 | 4.67 / 5.44 | 4.03 / 11.08 |
| simple_add | small(<1KiB) | 56 | 347 | 6.33 / 6.51 | 4.57 / 4.79 | 4.12 / 8.05 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.13 / 7.30 | 4.20 / 4.52 | 3.68 / 4.21 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.29 / 6.76 | 4.39 / 5.41 | 3.96 / 4.86 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.56 / 6.97 | 4.64 / 5.38 | 4.18 / 5.58 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.70 / 8.32 | 3.85 / 4.19 | 3.41 / 3.85 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 6.14 / 8.83 | 4.15 / 4.55 | 3.81 / 4.45 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 6.42 / 7.36 | 4.43 / 5.90 | 3.93 / 5.01 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.29 / 6.62 | 4.29 / 4.58 | 3.83 / 4.26 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.36 / 7.30 | 4.41 / 5.27 | 3.90 / 4.49 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.49 / 7.28 | 4.55 / 5.37 | 4.11 / 10.07 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 5.94 / 6.92 | 4.21 / 4.78 | 3.75 / 4.12 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.46 / 7.56 | 4.56 / 5.02 | 3.87 / 5.13 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 5.90 / 6.08 | 3.92 / 4.73 | 3.55 / 3.76 |
| add42 | small(<1KiB) | 80 | 365 | 6.19 / 7.34 | 4.19 / 8.07 | 4.05 / 4.49 |
| fib | small(<1KiB) | 141 | 494 | 6.85 / 9.21 | 4.59 / 5.08 | 4.22 / 11.38 |
| fib_slow | small(<1KiB) | 125 | 461 | 6.36 / 7.03 | 4.28 / 4.84 | 3.84 / 4.06 |
| import_side_effect | small(<1KiB) | 86 | 377 | 6.74 / 6.92 | 4.51 / 5.76 | 4.20 / 4.93 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 24.83 / 26.58 | 8.45 / 9.16 | 5.03 / 9.06 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 12.30 / 13.13 | 5.40 / 6.01 | 4.38 / 4.96 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 693.20 / 702.88 | 399.35 / 409.24 | 106.57 / 111.47 |

**Overall (p50 of per-module p50):** instrument 6.36 ms, verify 4.41 ms, bound 3.98 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 693.20 ms | 399.35 ms | 106.57 ms |
| medium(1-8KiB) | 4 | 6.42 ms | 4.35 ms | 3.75 ms |
| small(<1KiB) | 21 | 6.33 ms | 4.39 ms | 3.96 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78320 KiB
- verify: 124784 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 692.61 ms, last-quarter p50 688.81 ms, drift -0.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 9.4 ms
  metered:  34.1 ms
  ratio:    3.64x
```
