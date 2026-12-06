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
| coverage_control | small(<1KiB) | 259 | 775 | 3.88 / 4.22 | 2.41 / 2.54 | 2.18 / 2.30 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.45 / 3.59 | 2.40 / 2.53 | 2.13 / 2.23 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.74 / 3.95 | 2.47 / 2.66 | 2.17 / 2.26 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.43 / 3.60 | 2.28 / 2.43 | 2.09 / 2.42 |
| global_counter | small(<1KiB) | 68 | 356 | 3.32 / 3.44 | 2.32 / 2.39 | 2.08 / 2.16 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.32 / 3.48 | 2.29 / 2.64 | 2.09 / 2.13 |
| simple_add | small(<1KiB) | 56 | 347 | 3.32 / 3.43 | 2.27 / 2.37 | 2.11 / 2.16 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.37 / 3.45 | 2.27 / 2.40 | 2.08 / 2.29 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.30 / 3.40 | 2.20 / 2.25 | 1.99 / 2.14 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.33 / 3.58 | 2.24 / 2.39 | 2.03 / 2.10 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.28 / 3.41 | 2.25 / 2.42 | 1.95 / 2.04 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.23 / 3.42 | 2.18 / 2.31 | 1.99 / 2.15 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.35 / 3.66 | 2.27 / 2.41 | 2.01 / 2.11 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.37 / 3.48 | 2.27 / 2.32 | 2.02 / 2.10 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.32 / 3.57 | 2.21 / 2.35 | 1.95 / 2.13 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.29 / 3.37 | 2.22 / 2.28 | 1.95 / 2.01 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.32 / 3.39 | 2.22 / 2.32 | 1.98 / 2.02 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.30 / 3.59 | 2.25 / 2.51 | 1.99 / 2.21 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.40 / 3.54 | 2.27 / 2.35 | 2.01 / 2.07 |
| add42 | small(<1KiB) | 80 | 365 | 3.34 / 3.51 | 2.28 / 2.39 | 2.09 / 2.11 |
| fib | small(<1KiB) | 141 | 494 | 3.47 / 3.67 | 2.32 / 2.39 | 2.10 / 2.12 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.43 / 3.57 | 2.30 / 2.50 | 2.10 / 2.28 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.38 / 3.51 | 2.33 / 2.41 | 2.08 / 2.15 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.92 / 14.99 | 4.22 / 4.31 | 2.54 / 2.60 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.42 / 6.68 | 2.80 / 3.17 | 2.25 / 2.34 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 448.49 / 460.47 | 261.40 / 266.68 | 67.76 / 68.38 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.28 ms, bound 2.08 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 448.49 ms | 261.40 ms | 67.76 ms |
| medium(1-8KiB) | 4 | 3.74 ms | 2.47 ms | 2.17 ms |
| small(<1KiB) | 21 | 3.33 ms | 2.27 ms | 2.08 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124768 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 446.43 ms, last-quarter p50 445.50 ms, drift -0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.2 ms
  metered:  18.2 ms
  ratio:    2.95x
```
