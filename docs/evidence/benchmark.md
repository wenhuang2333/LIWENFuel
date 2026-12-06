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
| coverage_control | small(<1KiB) | 259 | 775 | 3.89 / 4.06 | 2.37 / 2.66 | 2.19 / 2.34 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.37 / 3.56 | 2.30 / 2.42 | 2.13 / 2.30 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.63 / 3.76 | 2.54 / 2.72 | 2.18 / 2.28 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.37 / 3.45 | 2.30 / 2.37 | 2.05 / 2.42 |
| global_counter | small(<1KiB) | 68 | 356 | 3.41 / 3.56 | 2.30 / 2.41 | 2.09 / 2.18 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.30 / 3.48 | 2.29 / 2.34 | 2.06 / 2.14 |
| simple_add | small(<1KiB) | 56 | 347 | 3.32 / 3.43 | 2.25 / 2.37 | 2.08 / 2.10 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.33 / 3.47 | 2.23 / 2.34 | 2.05 / 2.28 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.26 / 3.31 | 2.19 / 2.27 | 1.95 / 2.04 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.45 / 3.48 | 2.26 / 2.41 | 2.11 / 2.20 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.21 / 3.35 | 2.20 / 2.37 | 1.93 / 2.13 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.15 / 3.32 | 2.17 / 2.24 | 1.99 / 2.04 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.32 / 3.40 | 2.25 / 2.28 | 2.03 / 2.10 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.22 / 3.42 | 2.23 / 2.24 | 1.98 / 2.20 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.37 / 3.58 | 2.25 / 2.45 | 1.99 / 2.21 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.38 / 3.50 | 2.27 / 2.43 | 2.00 / 2.05 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.41 / 3.69 | 2.27 / 2.36 | 2.03 / 2.17 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.23 / 3.36 | 2.21 / 2.36 | 1.98 / 2.03 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.37 / 3.50 | 2.22 / 2.31 | 1.96 / 2.06 |
| add42 | small(<1KiB) | 80 | 365 | 3.45 / 3.53 | 2.29 / 2.42 | 2.06 / 2.14 |
| fib | small(<1KiB) | 141 | 494 | 3.52 / 3.61 | 2.35 / 2.51 | 2.07 / 2.21 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.37 / 3.54 | 2.30 / 2.42 | 2.08 / 2.17 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.35 / 3.43 | 2.25 / 2.33 | 2.08 / 2.21 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 14.78 / 14.95 | 4.18 / 4.39 | 2.53 / 2.64 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.43 / 6.56 | 2.74 / 2.87 | 2.19 / 2.29 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 447.31 / 455.32 | 258.43 / 267.63 | 68.10 / 69.89 |

**Overall (p50 of per-module p50):** instrument 3.37 ms, verify 2.27 ms, bound 2.06 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 447.31 ms | 258.43 ms | 68.10 ms |
| medium(1-8KiB) | 4 | 3.63 ms | 2.54 ms | 2.18 ms |
| small(<1KiB) | 21 | 3.37 ms | 2.26 ms | 2.05 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78256 KiB
- verify: 124704 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 442.24 ms, last-quarter p50 442.91 ms, drift +0.2%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.5 ms
  metered:  17.8 ms
  ratio:    2.75x
```
