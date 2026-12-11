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
| coverage_control | small(<1KiB) | 259 | 775 | 3.76 / 3.84 | 2.34 / 2.50 | 2.12 / 2.13 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.40 / 3.52 | 2.31 / 2.34 | 2.08 / 2.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.59 / 3.68 | 2.44 / 2.50 | 2.11 / 2.17 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.31 / 3.37 | 2.27 / 2.35 | 2.04 / 2.09 |
| global_counter | small(<1KiB) | 68 | 356 | 3.26 / 3.38 | 2.23 / 2.34 | 2.03 / 2.07 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.26 / 3.34 | 2.22 / 2.37 | 2.03 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.29 / 3.38 | 2.24 / 2.33 | 2.07 / 2.17 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.32 / 3.40 | 2.23 / 2.34 | 2.03 / 2.14 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.25 / 3.34 | 2.14 / 2.26 | 1.92 / 1.99 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.35 / 3.43 | 2.24 / 2.34 | 2.02 / 2.15 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.24 / 3.28 | 2.16 / 2.25 | 1.95 / 2.26 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.20 / 3.32 | 2.16 / 2.21 | 1.99 / 2.01 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.34 / 3.42 | 2.22 / 2.37 | 2.01 / 2.23 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.46 / 5.49 | 2.32 / 3.93 | 2.06 / 4.53 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.28 / 3.41 | 2.19 / 2.26 | 1.93 / 2.02 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.35 / 3.55 | 2.23 / 2.33 | 2.01 / 2.12 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.61 / 3.83 | 2.37 / 2.56 | 2.07 / 2.56 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.45 / 3.53 | 2.29 / 2.76 | 2.05 / 2.11 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.45 / 3.56 | 2.31 / 2.43 | 2.02 / 2.09 |
| add42 | small(<1KiB) | 80 | 365 | 3.44 / 3.76 | 2.30 / 2.58 | 2.10 / 2.23 |
| fib | small(<1KiB) | 141 | 494 | 3.44 / 3.52 | 2.27 / 2.40 | 2.07 / 2.13 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.44 / 3.58 | 2.26 / 2.41 | 2.08 / 2.15 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.27 / 3.42 | 2.27 / 2.31 | 2.06 / 2.09 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.05 / 14.12 | 4.05 / 4.12 | 2.49 / 2.57 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.15 / 6.24 | 2.72 / 2.79 | 2.21 / 2.34 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 416.74 / 434.78 | 244.25 / 251.88 | 65.15 / 65.91 |

**Overall (p50 of per-module p50):** instrument 3.40 ms, verify 2.27 ms, bound 2.06 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 416.74 ms | 244.25 ms | 65.15 ms |
| medium(1-8KiB) | 4 | 3.59 ms | 2.44 ms | 2.11 ms |
| small(<1KiB) | 21 | 3.34 ms | 2.24 ms | 2.04 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78416 KiB
- verify: 124912 KiB
- bound: 57792 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 436.36 ms, last-quarter p50 443.60 ms, drift +1.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.4 ms
  metered:  19.9 ms
  ratio:    3.13x
```
