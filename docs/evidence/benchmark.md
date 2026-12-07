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
| coverage_control | small(<1KiB) | 259 | 775 | 6.73 / 7.33 | 4.25 / 4.69 | 3.75 / 4.20 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.45 / 6.62 | 4.42 / 4.52 | 3.99 / 4.20 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.05 / 7.22 | 4.91 / 4.99 | 4.12 / 4.20 |
| coverage_table | small(<1KiB) | 148 | 447 | 6.26 / 6.90 | 4.37 / 4.62 | 3.98 / 4.11 |
| global_counter | small(<1KiB) | 68 | 356 | 6.62 / 6.76 | 4.43 / 4.81 | 4.00 / 4.60 |
| memory_hello | small(<1KiB) | 60 | 351 | 6.54 / 6.81 | 4.40 / 4.55 | 4.11 / 4.27 |
| simple_add | small(<1KiB) | 56 | 347 | 6.50 / 6.90 | 4.57 / 5.01 | 4.13 / 4.35 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 6.59 / 6.85 | 4.52 / 4.85 | 4.02 / 4.25 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 6.27 / 6.72 | 4.36 / 4.67 | 3.80 / 4.12 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 6.54 / 6.84 | 4.47 / 4.95 | 3.77 / 4.36 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 5.75 / 5.97 | 3.78 / 4.00 | 3.32 / 4.08 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 5.75 / 5.88 | 3.95 / 4.12 | 3.47 / 3.73 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 5.65 / 6.07 | 3.92 / 4.24 | 3.46 / 3.69 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 6.30 / 6.49 | 4.34 / 5.01 | 3.84 / 4.04 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 6.43 / 6.53 | 4.37 / 4.60 | 3.91 / 4.00 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 6.60 / 6.82 | 4.54 / 4.68 | 3.99 / 4.15 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 6.44 / 6.80 | 4.42 / 5.04 | 3.86 / 4.10 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 6.41 / 6.58 | 4.33 / 4.45 | 3.78 / 3.94 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 6.35 / 6.46 | 4.20 / 4.37 | 3.75 / 3.87 |
| add42 | small(<1KiB) | 80 | 365 | 5.69 / 5.98 | 3.92 / 4.07 | 3.50 / 3.59 |
| fib | small(<1KiB) | 141 | 494 | 5.72 / 5.87 | 3.80 / 3.91 | 3.41 / 3.50 |
| fib_slow | small(<1KiB) | 125 | 461 | 5.75 / 5.85 | 3.81 / 4.15 | 3.48 / 3.56 |
| import_side_effect | small(<1KiB) | 86 | 377 | 5.64 / 5.76 | 3.79 / 3.99 | 3.42 / 3.62 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 23.84 / 24.50 | 6.99 / 7.18 | 4.24 / 4.32 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 9.34 / 9.64 | 4.08 / 4.12 | 3.28 / 3.35 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 547.86 / 706.65 | 325.43 / 386.84 | 85.34 / 105.22 |

**Overall (p50 of per-module p50):** instrument 6.44 ms, verify 4.37 ms, bound 3.84 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 547.86 ms | 325.43 ms | 85.34 ms |
| medium(1-8KiB) | 4 | 7.05 ms | 4.20 ms | 3.75 ms |
| small(<1KiB) | 21 | 6.41 ms | 4.36 ms | 3.80 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124752 KiB
- bound: 57712 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 610.96 ms, last-quarter p50 529.92 ms, drift -13.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.2 ms
  metered:  21.0 ms
  ratio:    2.93x
```
