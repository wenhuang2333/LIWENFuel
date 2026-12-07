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
| coverage_control | small(<1KiB) | 259 | 775 | 4.49 / 4.79 | 2.75 / 2.85 | 2.52 / 2.74 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.95 / 4.01 | 2.68 / 2.77 | 2.40 / 2.49 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.26 / 4.39 | 2.88 / 2.99 | 2.45 / 2.54 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.92 / 4.21 | 2.68 / 3.27 | 2.44 / 2.62 |
| global_counter | small(<1KiB) | 68 | 356 | 3.83 / 3.91 | 2.61 / 2.83 | 2.38 / 2.51 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.86 / 3.93 | 2.55 / 2.71 | 2.35 / 2.48 |
| simple_add | small(<1KiB) | 56 | 347 | 3.87 / 4.01 | 2.61 / 2.65 | 2.36 / 2.45 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.87 / 3.96 | 2.63 / 2.82 | 2.37 / 2.46 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.79 / 3.87 | 2.46 / 2.64 | 2.24 / 2.35 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.87 / 3.97 | 2.59 / 2.69 | 2.35 / 2.45 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.70 / 3.89 | 2.52 / 2.65 | 2.29 / 2.40 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.72 / 3.84 | 2.48 / 2.72 | 2.21 / 2.31 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.82 / 4.05 | 2.48 / 2.51 | 2.24 / 2.49 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.85 / 3.98 | 2.55 / 2.64 | 2.25 / 2.44 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.84 / 3.95 | 2.50 / 2.56 | 2.22 / 2.33 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.93 / 4.18 | 2.59 / 2.76 | 2.28 / 2.78 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.87 / 3.99 | 2.58 / 2.63 | 2.27 / 2.60 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.83 / 3.89 | 2.50 / 2.60 | 2.27 / 2.36 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.88 / 3.99 | 2.53 / 2.64 | 2.28 / 2.30 |
| add42 | small(<1KiB) | 80 | 365 | 3.87 / 3.95 | 2.58 / 2.65 | 2.34 / 2.45 |
| fib | small(<1KiB) | 141 | 494 | 4.00 / 4.07 | 2.62 / 2.66 | 2.37 / 2.47 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.06 / 4.34 | 2.67 / 2.97 | 2.38 / 2.50 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.87 / 4.08 | 2.66 / 2.73 | 2.33 / 2.65 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 16.93 / 17.17 | 4.79 / 4.88 | 2.92 / 2.98 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.45 / 7.76 | 3.24 / 3.38 | 2.55 / 3.09 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 504.32 / 508.58 | 293.26 / 295.38 | 77.38 / 80.41 |

**Overall (p50 of per-module p50):** instrument 3.87 ms, verify 2.61 ms, bound 2.35 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 504.32 ms | 293.26 ms | 77.38 ms |
| medium(1-8KiB) | 4 | 4.26 ms | 2.88 ms | 2.45 ms |
| small(<1KiB) | 21 | 3.87 ms | 2.59 ms | 2.34 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124720 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 501.09 ms, last-quarter p50 507.74 ms, drift +1.3%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.2 ms
  metered:  21.2 ms
  ratio:    2.60x
```
