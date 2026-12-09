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
| coverage_control | small(<1KiB) | 259 | 775 | 3.68 / 3.76 | 2.30 / 2.35 | 2.05 / 2.14 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.31 / 3.36 | 2.24 / 2.30 | 2.01 / 2.22 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.47 / 3.54 | 2.36 / 2.45 | 2.00 / 2.07 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.23 / 3.34 | 2.19 / 2.25 | 1.99 / 2.12 |
| global_counter | small(<1KiB) | 68 | 356 | 3.21 / 3.31 | 2.18 / 2.23 | 1.99 / 2.09 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.22 / 3.28 | 2.22 / 2.30 | 2.02 / 2.07 |
| simple_add | small(<1KiB) | 56 | 347 | 3.23 / 3.39 | 2.16 / 2.25 | 1.98 / 2.04 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.43 / 6.37 | 2.36 / 2.70 | 2.19 / 2.29 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.22 / 3.47 | 2.17 / 2.36 | 1.96 / 2.20 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.32 / 3.46 | 2.26 / 2.28 | 2.02 / 2.08 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.24 / 3.28 | 2.14 / 2.22 | 1.93 / 2.03 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.12 / 3.26 | 2.11 / 2.20 | 1.91 / 2.02 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.17 / 3.23 | 2.11 / 2.17 | 1.91 / 1.97 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.16 / 3.28 | 2.13 / 2.23 | 1.92 / 1.96 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.17 / 3.25 | 2.11 / 2.15 | 1.88 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.20 / 3.27 | 2.15 / 2.21 | 1.89 / 1.97 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.22 / 3.28 | 2.14 / 2.32 | 1.89 / 1.97 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.25 / 3.29 | 2.13 / 2.20 | 1.94 / 1.97 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.28 / 3.43 | 2.17 / 2.24 | 1.93 / 2.02 |
| add42 | small(<1KiB) | 80 | 365 | 3.22 / 3.29 | 2.19 / 2.26 | 1.99 / 2.05 |
| fib | small(<1KiB) | 141 | 494 | 3.39 / 3.57 | 2.21 / 2.29 | 2.01 / 2.25 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.33 / 3.41 | 2.21 / 2.34 | 1.99 / 2.07 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.21 / 3.31 | 2.19 / 2.24 | 1.96 / 2.06 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.96 / 14.10 | 3.95 / 4.03 | 2.44 / 2.51 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.08 / 6.12 | 2.64 / 2.70 | 2.14 / 2.21 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 423.20 / 472.40 | 244.36 / 261.78 | 65.17 / 70.00 |

**Overall (p50 of per-module p50):** instrument 3.24 ms, verify 2.19 ms, bound 1.99 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 423.20 ms | 244.36 ms | 65.17 ms |
| medium(1-8KiB) | 4 | 3.47 ms | 2.36 ms | 2.00 ms |
| small(<1KiB) | 21 | 3.22 ms | 2.18 ms | 1.98 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78304 KiB
- verify: 124768 KiB
- bound: 57776 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 408.24 ms, last-quarter p50 409.31 ms, drift +0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.8 ms
  ratio:    2.72x
```
