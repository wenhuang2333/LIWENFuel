## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261207 (454d7df 2026-12-07)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 3.90 / 4.19 | 2.55 / 2.61 | 2.19 / 2.31 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.51 / 3.65 | 2.52 / 2.73 | 2.22 / 2.34 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.77 / 3.90 | 2.64 / 3.00 | 2.30 / 2.54 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.69 / 4.38 | 2.73 / 2.98 | 2.46 / 2.64 |
| global_counter | small(<1KiB) | 68 | 356 | 3.84 / 4.84 | 2.81 / 3.18 | 2.55 / 2.67 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.61 / 3.74 | 2.54 / 2.90 | 2.30 / 2.49 |
| simple_add | small(<1KiB) | 56 | 347 | 3.69 / 4.09 | 2.71 / 2.89 | 2.44 / 2.91 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.61 / 4.15 | 2.59 / 3.00 | 2.27 / 3.32 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.32 / 3.48 | 2.27 / 2.40 | 2.07 / 2.17 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.43 / 3.50 | 2.33 / 2.44 | 2.19 / 2.30 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.34 / 3.47 | 2.30 / 2.41 | 2.07 / 2.11 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.34 / 3.47 | 2.30 / 2.49 | 2.09 / 2.31 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.37 / 3.51 | 2.31 / 2.43 | 2.04 / 2.25 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.38 / 3.50 | 2.25 / 2.44 | 2.03 / 2.17 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.36 / 3.43 | 2.28 / 2.37 | 2.03 / 2.21 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.37 / 3.42 | 2.29 / 2.36 | 2.05 / 2.16 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.33 / 3.51 | 2.28 / 2.35 | 2.05 / 2.13 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.40 / 3.61 | 2.37 / 2.42 | 2.07 / 2.21 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.53 / 3.60 | 2.35 / 2.57 | 2.05 / 2.18 |
| add42 | small(<1KiB) | 80 | 365 | 3.47 / 3.61 | 2.35 / 2.55 | 2.13 / 2.21 |
| fib | small(<1KiB) | 141 | 494 | 3.64 / 3.80 | 2.46 / 2.67 | 2.20 / 2.48 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.58 / 4.36 | 2.50 / 4.75 | 2.30 / 2.36 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.67 / 7.52 | 2.56 / 2.70 | 2.31 / 2.48 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.49 / 14.55 | 4.37 / 4.52 | 2.71 / 2.80 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.33 / 6.72 | 2.93 / 2.97 | 2.40 / 2.48 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 413.80 / 422.24 | 242.08 / 252.39 | 64.72 / 68.39 |

**Overall (p50 of per-module p50):** instrument 3.58 ms, verify 2.50 ms, bound 2.20 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 413.80 ms | 242.08 ms | 64.72 ms |
| medium(1-8KiB) | 4 | 3.77 ms | 2.64 ms | 2.30 ms |
| small(<1KiB) | 21 | 3.47 ms | 2.37 ms | 2.19 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78624 KiB
- verify: 125120 KiB
- bound: 58080 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 414.25 ms, last-quarter p50 414.62 ms, drift +0.1%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.8 ms
  metered:  16.1 ms
  ratio:    2.76x
```
