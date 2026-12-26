## 环境

```
os:   Darwin 25.5.0 arm64
cpu:  Apple M5
moon: moon 0.1.20261218 (6ec65ea 2026-12-18)
bin:  _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe (debug target, native)
samples: 9 per stage, p50/p95
```

| module | bucket | in(B) | out(B) | instrument p50/p95 | verify p50/p95 | bound p50/p95 |
| --- | --- | --- | --- | --- | --- | --- |
| coverage_control | small(<1KiB) | 259 | 775 | 5.42 / 6.74 | 4.13 / 4.48 | 3.76 / 4.92 |
| coverage_memory | small(<1KiB) | 260 | 562 | 6.20 / 6.76 | 4.55 / 5.51 | 4.18 / 4.77 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 7.73 / 8.26 | 5.40 / 6.41 | 4.94 / 5.79 |
| coverage_table | small(<1KiB) | 148 | 447 | 7.46 / 8.41 | 5.53 / 6.61 | 4.81 / 5.75 |
| global_counter | small(<1KiB) | 68 | 356 | 4.45 / 7.25 | 3.14 / 5.13 | 3.47 / 4.80 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.81 / 6.02 | 3.70 / 4.50 | 3.30 / 4.30 |
| simple_add | small(<1KiB) | 56 | 347 | 5.77 / 6.75 | 4.35 / 5.80 | 4.11 / 4.56 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 7.11 / 7.57 | 5.54 / 6.46 | 4.85 / 5.22 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 7.74 / 8.67 | 5.77 / 6.80 | 5.61 / 6.14 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 8.27 / 8.98 | 6.12 / 7.65 | 5.90 / 6.35 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 9.09 / 10.16 | 6.58 / 7.50 | 6.36 / 6.74 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 9.86 / 11.16 | 6.81 / 8.22 | 6.51 / 7.45 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 11.66 / 12.08 | 8.32 / 9.14 | 7.68 / 8.35 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 11.33 / 12.29 | 8.15 / 8.80 | 7.52 / 8.11 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 11.22 / 12.18 | 8.43 / 9.04 | 7.49 / 8.03 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 11.26 / 11.98 | 8.29 / 8.68 | 7.65 / 8.46 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 11.50 / 12.11 | 8.38 / 9.21 | 7.46 / 7.78 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 11.35 / 12.10 | 8.68 / 9.78 | 7.20 / 7.66 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 11.72 / 12.06 | 8.58 / 9.45 | 7.70 / 8.46 |
| add42 | small(<1KiB) | 80 | 365 | 11.38 / 12.00 | 8.50 / 9.44 | 7.90 / 8.02 |
| fib | small(<1KiB) | 141 | 494 | 11.36 / 11.97 | 8.62 / 9.39 | 7.66 / 8.45 |
| fib_slow | small(<1KiB) | 125 | 461 | 11.68 / 12.26 | 8.74 / 9.03 | 8.13 / 8.71 |
| import_side_effect | small(<1KiB) | 86 | 377 | 11.55 / 12.04 | 8.54 / 8.97 | 7.68 / 8.10 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 30.32 / 33.60 | 14.12 / 14.69 | 9.43 / 9.78 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 16.43 / 17.19 | 10.05 / 10.53 | 8.17 / 8.87 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 1178.32 / 1212.22 | 705.06 / 727.63 | 181.88 / 184.46 |

**Overall (p50 of per-module p50):** instrument 11.26 ms, verify 8.29 ms, bound 7.46 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 1178.32 ms | 705.06 ms | 181.88 ms |
| medium(1-8KiB) | 4 | 11.72 ms | 8.58 ms | 7.70 ms |
| small(<1KiB) | 21 | 9.86 ms | 6.81 ms | 6.51 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78528 KiB
- verify: 125120 KiB
- bound: 57968 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 1108.45 ms, last-quarter p50 1179.52 ms, drift +6.4%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 8.6 ms
  metered:  24.7 ms
  ratio:    2.87x
```
