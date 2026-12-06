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
| coverage_control | small(<1KiB) | 259 | 775 | 3.74 / 3.96 | 2.31 / 2.47 | 2.10 / 2.25 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.32 / 3.57 | 2.29 / 2.43 | 2.05 / 2.14 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.52 / 3.59 | 2.42 / 2.50 | 2.09 / 2.18 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.27 / 3.59 | 2.30 / 2.37 | 2.03 / 2.18 |
| global_counter | small(<1KiB) | 68 | 356 | 3.41 / 3.91 | 2.39 / 3.14 | 2.20 / 2.95 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.30 / 3.54 | 2.27 / 2.39 | 2.06 / 2.13 |
| simple_add | small(<1KiB) | 56 | 347 | 3.25 / 3.30 | 2.22 / 2.34 | 2.01 / 2.11 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.28 / 3.50 | 2.31 / 2.85 | 2.07 / 2.18 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.18 / 3.41 | 2.18 / 2.76 | 1.93 / 2.30 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.32 / 3.41 | 2.21 / 2.40 | 2.05 / 2.07 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.19 / 3.26 | 2.14 / 2.21 | 1.90 / 1.98 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.18 / 3.29 | 2.17 / 2.31 | 1.94 / 2.05 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.24 / 3.27 | 2.16 / 2.29 | 1.92 / 2.06 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.19 / 3.39 | 2.14 / 2.28 | 1.91 / 2.00 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.28 / 9.24 | 2.18 / 2.28 | 1.94 / 2.04 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.36 / 3.65 | 2.31 / 2.38 | 2.05 / 2.18 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.24 / 7.14 | 2.14 / 2.29 | 1.90 / 2.27 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.23 / 3.31 | 2.15 / 2.25 | 1.96 / 2.06 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.34 / 3.41 | 2.17 / 2.30 | 1.97 / 2.04 |
| add42 | small(<1KiB) | 80 | 365 | 3.24 / 3.30 | 2.24 / 2.30 | 2.08 / 2.12 |
| fib | small(<1KiB) | 141 | 494 | 3.39 / 3.47 | 2.26 / 2.36 | 2.07 / 2.24 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.40 / 3.55 | 2.23 / 3.17 | 2.05 / 2.22 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.28 / 3.70 | 2.22 / 2.30 | 2.01 / 2.17 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 13.92 / 14.07 | 4.02 / 4.09 | 2.45 / 2.55 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.09 / 6.20 | 2.66 / 2.88 | 2.11 / 2.21 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 411.26 / 418.45 | 238.15 / 240.79 | 62.97 / 63.89 |

**Overall (p50 of per-module p50):** instrument 3.30 ms, verify 2.24 ms, bound 2.05 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 411.26 ms | 238.15 ms | 62.97 ms |
| medium(1-8KiB) | 4 | 3.52 ms | 2.42 ms | 2.09 ms |
| small(<1KiB) | 21 | 3.28 ms | 2.22 ms | 2.03 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124752 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 412.69 ms, last-quarter p50 440.94 ms, drift +6.8%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  16.4 ms
  ratio:    2.66x
```
