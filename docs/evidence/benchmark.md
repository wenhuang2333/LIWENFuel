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
| coverage_control | small(<1KiB) | 259 | 775 | 3.88 / 3.95 | 2.52 / 2.58 | 2.21 / 2.31 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.52 / 3.73 | 2.52 / 2.75 | 2.28 / 2.49 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.65 / 3.75 | 2.54 / 2.62 | 2.19 / 2.23 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.40 / 3.50 | 2.33 / 2.42 | 2.17 / 2.20 |
| global_counter | small(<1KiB) | 68 | 356 | 3.36 / 3.44 | 2.32 / 2.35 | 2.16 / 2.32 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.36 / 3.45 | 2.35 / 2.45 | 2.15 / 2.24 |
| simple_add | small(<1KiB) | 56 | 347 | 3.34 / 3.60 | 2.33 / 2.47 | 2.15 / 2.29 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.38 / 3.52 | 2.35 / 2.41 | 2.09 / 2.19 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.23 / 3.34 | 2.27 / 2.32 | 2.00 / 2.10 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.40 / 3.52 | 2.32 / 2.41 | 2.13 / 2.23 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.26 / 3.37 | 2.25 / 2.30 | 2.01 / 2.04 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.26 / 3.36 | 2.22 / 2.29 | 2.04 / 2.08 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.32 / 3.38 | 2.23 / 2.30 | 2.00 / 2.15 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.28 / 3.45 | 2.23 / 2.37 | 2.04 / 2.08 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.31 / 3.47 | 2.29 / 2.37 | 2.01 / 2.11 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.35 / 3.53 | 2.28 / 2.39 | 2.05 / 2.10 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.36 / 3.41 | 2.25 / 2.34 | 2.03 / 2.21 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.37 / 3.43 | 2.34 / 2.54 | 2.04 / 2.12 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.40 / 3.49 | 2.29 / 2.36 | 2.03 / 2.09 |
| add42 | small(<1KiB) | 80 | 365 | 3.38 / 3.46 | 2.32 / 2.46 | 2.13 / 2.17 |
| fib | small(<1KiB) | 141 | 494 | 3.42 / 3.79 | 2.33 / 2.42 | 2.14 / 2.24 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.51 / 3.56 | 2.42 / 2.45 | 2.15 / 2.25 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.40 / 3.55 | 2.41 / 2.52 | 2.15 / 2.24 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.23 / 14.43 | 4.27 / 4.39 | 2.66 / 2.75 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.29 / 6.44 | 2.88 / 3.05 | 2.33 / 2.38 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 412.26 / 417.56 | 241.22 / 245.48 | 64.63 / 65.30 |

**Overall (p50 of per-module p50):** instrument 3.38 ms, verify 2.33 ms, bound 2.14 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 412.26 ms | 241.22 ms | 64.63 ms |
| medium(1-8KiB) | 4 | 3.65 ms | 2.54 ms | 2.19 ms |
| small(<1KiB) | 21 | 3.36 ms | 2.32 ms | 2.13 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78624 KiB
- verify: 125136 KiB
- bound: 58080 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 413.36 ms, last-quarter p50 410.81 ms, drift -0.6%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 5.9 ms
  metered:  16.6 ms
  ratio:    2.81x
```
