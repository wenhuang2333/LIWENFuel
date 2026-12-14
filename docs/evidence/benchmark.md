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
| coverage_control | small(<1KiB) | 259 | 775 | 3.94 / 4.07 | 2.40 / 2.57 | 2.26 / 2.32 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.41 / 3.69 | 2.46 / 2.61 | 2.11 / 2.15 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.72 / 3.87 | 2.51 / 2.57 | 2.20 / 2.29 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.37 / 3.53 | 2.45 / 2.58 | 2.14 / 2.24 |
| global_counter | small(<1KiB) | 68 | 356 | 3.39 / 3.54 | 2.37 / 2.59 | 2.09 / 2.21 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.39 / 3.60 | 2.36 / 2.54 | 2.11 / 2.20 |
| simple_add | small(<1KiB) | 56 | 347 | 3.36 / 3.53 | 2.36 / 2.50 | 2.10 / 2.13 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.36 / 3.56 | 2.35 / 2.51 | 2.12 / 2.33 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.31 / 3.51 | 2.24 / 2.36 | 2.04 / 2.36 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.44 / 3.62 | 2.29 / 2.38 | 2.13 / 2.27 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.32 / 3.38 | 2.27 / 2.34 | 2.02 / 2.12 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.27 / 3.45 | 2.25 / 2.36 | 2.01 / 2.26 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.34 / 3.47 | 2.32 / 2.56 | 1.99 / 2.14 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.45 / 3.64 | 2.23 / 2.30 | 2.04 / 2.26 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.39 / 3.55 | 2.31 / 2.35 | 2.03 / 2.08 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.60 / 4.48 | 2.48 / 2.88 | 2.11 / 2.35 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.53 / 4.00 | 2.47 / 3.14 | 2.25 / 3.53 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.47 / 4.18 | 2.38 / 2.71 | 2.13 / 2.48 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.48 / 3.62 | 2.36 / 2.94 | 2.13 / 2.41 |
| add42 | small(<1KiB) | 80 | 365 | 3.43 / 3.60 | 2.33 / 2.44 | 2.11 / 2.23 |
| fib | small(<1KiB) | 141 | 494 | 3.45 / 3.49 | 2.32 / 2.36 | 2.17 / 2.23 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.49 / 3.57 | 2.39 / 2.48 | 2.12 / 2.27 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.37 / 3.44 | 2.36 / 2.43 | 2.09 / 2.27 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.15 / 14.25 | 4.15 / 4.25 | 2.59 / 2.61 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.21 / 6.27 | 2.79 / 2.94 | 2.22 / 2.37 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 416.44 / 434.10 | 241.79 / 248.61 | 64.20 / 68.28 |

**Overall (p50 of per-module p50):** instrument 3.44 ms, verify 2.36 ms, bound 2.12 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 416.44 ms | 241.79 ms | 64.20 ms |
| medium(1-8KiB) | 4 | 3.72 ms | 2.51 ms | 2.20 ms |
| small(<1KiB) | 21 | 3.39 ms | 2.36 ms | 2.11 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78624 KiB
- verify: 125120 KiB
- bound: 58096 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 416.55 ms, last-quarter p50 415.32 ms, drift -0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.1 ms
  metered:  16.4 ms
  ratio:    2.69x
```
