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
| coverage_control | small(<1KiB) | 259 | 775 | 4.48 / 4.65 | 2.72 / 2.86 | 2.46 / 2.57 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.92 / 4.01 | 2.69 / 2.76 | 2.40 / 2.45 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.18 / 4.29 | 2.83 / 2.95 | 2.42 / 2.44 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.88 / 3.90 | 2.63 / 2.74 | 2.39 / 2.51 |
| global_counter | small(<1KiB) | 68 | 356 | 3.84 / 3.95 | 2.62 / 2.67 | 2.39 / 2.49 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.89 / 4.17 | 2.65 / 2.74 | 2.40 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.80 / 3.84 | 2.60 / 2.66 | 2.33 / 2.41 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.85 / 3.98 | 2.63 / 2.77 | 2.35 / 2.57 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.80 / 3.90 | 2.50 / 2.63 | 2.26 / 2.51 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.92 / 4.03 | 2.69 / 2.89 | 2.37 / 2.47 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.85 / 3.96 | 2.55 / 2.78 | 2.30 / 2.41 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.80 / 3.87 | 2.54 / 2.60 | 2.30 / 2.39 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.85 / 3.91 | 2.57 / 2.63 | 2.30 / 2.33 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.85 / 3.97 | 2.58 / 2.63 | 2.29 / 2.34 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.84 / 3.88 | 2.52 / 2.66 | 2.27 / 2.36 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.86 / 3.88 | 2.62 / 2.77 | 2.31 / 2.43 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.92 / 4.06 | 2.58 / 2.63 | 2.32 / 2.38 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.92 / 4.07 | 2.64 / 2.82 | 2.32 / 2.41 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.90 / 4.05 | 2.60 / 2.64 | 2.31 / 2.43 |
| add42 | small(<1KiB) | 80 | 365 | 3.90 / 3.99 | 2.64 / 2.70 | 2.38 / 2.47 |
| fib | small(<1KiB) | 141 | 494 | 4.08 / 4.20 | 2.68 / 2.83 | 2.44 / 2.55 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.04 / 4.09 | 2.65 / 2.88 | 2.46 / 2.57 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.93 / 4.01 | 2.64 / 2.77 | 2.44 / 2.91 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 17.09 / 17.28 | 4.82 / 4.89 | 2.92 / 3.00 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.41 / 7.46 | 3.25 / 3.33 | 2.57 / 2.73 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 514.43 / 518.09 | 297.10 / 305.94 | 77.95 / 79.97 |

**Overall (p50 of per-module p50):** instrument 3.90 ms, verify 2.64 ms, bound 2.38 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 514.43 ms | 297.10 ms | 77.95 ms |
| medium(1-8KiB) | 4 | 4.18 ms | 2.83 ms | 2.42 ms |
| small(<1KiB) | 21 | 3.88 ms | 2.63 ms | 2.35 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78272 KiB
- verify: 124816 KiB
- bound: 57728 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 508.77 ms, last-quarter p50 507.48 ms, drift -0.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.9 ms
  metered:  23.0 ms
  ratio:    2.92x
```
