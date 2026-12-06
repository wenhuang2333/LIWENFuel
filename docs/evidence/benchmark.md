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
| coverage_control | small(<1KiB) | 259 | 775 | 3.69 / 3.78 | 2.34 / 2.63 | 2.11 / 2.19 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.31 / 3.46 | 2.24 / 2.40 | 2.01 / 2.11 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.42 / 3.56 | 2.31 / 2.39 | 1.97 / 2.10 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.23 / 3.36 | 2.21 / 2.31 | 1.99 / 2.06 |
| global_counter | small(<1KiB) | 68 | 356 | 3.14 / 3.23 | 2.15 / 2.34 | 1.94 / 2.11 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.20 / 3.35 | 2.14 / 2.39 | 1.98 / 2.21 |
| simple_add | small(<1KiB) | 56 | 347 | 3.18 / 3.34 | 2.14 / 2.32 | 1.97 / 2.36 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.11 / 3.35 | 2.17 / 2.28 | 1.98 / 2.05 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.13 / 3.18 | 2.03 / 2.17 | 1.85 / 1.99 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.26 / 3.44 | 2.14 / 2.28 | 1.96 / 2.09 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.08 / 3.33 | 2.07 / 2.19 | 1.88 / 1.93 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.11 / 3.25 | 2.09 / 2.17 | 1.88 / 1.91 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.16 / 3.25 | 2.09 / 2.21 | 1.88 / 1.97 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.13 / 3.32 | 2.12 / 2.20 | 1.90 / 1.95 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.13 / 3.40 | 2.08 / 2.39 | 1.82 / 2.28 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.28 / 3.37 | 2.15 / 2.29 | 1.90 / 2.33 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.20 / 3.27 | 2.13 / 2.22 | 1.87 / 2.03 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.13 / 3.30 | 2.09 / 2.22 | 1.87 / 2.01 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.21 / 3.43 | 2.14 / 2.18 | 1.89 / 1.96 |
| add42 | small(<1KiB) | 80 | 365 | 3.21 / 3.36 | 2.17 / 2.44 | 1.97 / 2.02 |
| fib | small(<1KiB) | 141 | 494 | 3.42 / 3.46 | 2.23 / 2.42 | 2.02 / 2.19 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.32 / 3.64 | 2.17 / 2.36 | 2.01 / 2.15 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.25 / 3.35 | 2.20 / 2.30 | 1.99 / 2.03 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.93 / 14.18 | 3.97 / 4.15 | 2.47 / 2.54 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.05 / 6.20 | 2.59 / 2.79 | 2.08 / 2.16 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 412.52 / 419.00 | 239.86 / 242.95 | 63.60 / 64.56 |

**Overall (p50 of per-module p50):** instrument 3.21 ms, verify 2.15 ms, bound 1.97 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 412.52 ms | 239.86 ms | 63.60 ms |
| medium(1-8KiB) | 4 | 3.42 ms | 2.31 ms | 1.97 ms |
| small(<1KiB) | 21 | 3.20 ms | 2.14 ms | 1.96 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78224 KiB
- verify: 124688 KiB
- bound: 57664 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 410.99 ms, last-quarter p50 415.12 ms, drift +1.0%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.1 ms
  ratio:    2.63x
```
