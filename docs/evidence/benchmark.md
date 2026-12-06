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
| coverage_control | small(<1KiB) | 259 | 775 | 3.82 / 4.00 | 2.37 / 2.50 | 2.19 / 2.29 |
| coverage_memory | small(<1KiB) | 260 | 562 | 3.39 / 3.48 | 2.40 / 2.47 | 2.10 / 2.16 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 3.69 / 3.80 | 2.46 / 2.69 | 2.16 / 2.28 |
| coverage_table | small(<1KiB) | 148 | 447 | 3.39 / 3.56 | 2.35 / 2.42 | 2.15 / 2.22 |
| global_counter | small(<1KiB) | 68 | 356 | 3.33 / 3.49 | 2.30 / 2.46 | 2.09 / 2.15 |
| memory_hello | small(<1KiB) | 60 | 351 | 3.40 / 3.46 | 2.31 / 2.40 | 2.10 / 2.25 |
| simple_add | small(<1KiB) | 56 | 347 | 3.37 / 3.53 | 2.27 / 2.39 | 2.07 / 2.21 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 3.42 / 3.56 | 2.27 / 2.40 | 2.08 / 2.19 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 3.24 / 3.57 | 2.18 / 2.32 | 1.98 / 2.05 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 3.47 / 3.69 | 2.37 / 2.45 | 2.12 / 2.42 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.34 / 3.45 | 2.21 / 2.28 | 1.99 / 2.02 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 3.29 / 3.35 | 2.22 / 2.28 | 1.97 / 2.02 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 3.26 / 3.39 | 2.25 / 2.36 | 1.99 / 2.13 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 3.32 / 3.37 | 2.20 / 2.28 | 2.02 / 2.43 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 3.38 / 3.41 | 2.23 / 2.33 | 2.01 / 2.06 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 3.40 / 3.49 | 2.27 / 2.29 | 2.00 / 2.04 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 3.38 / 3.44 | 2.26 / 2.34 | 1.98 / 2.06 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 3.31 / 3.54 | 2.25 / 2.30 | 1.99 / 2.10 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 3.33 / 3.43 | 2.24 / 2.32 | 1.99 / 2.03 |
| add42 | small(<1KiB) | 80 | 365 | 3.38 / 3.46 | 2.32 / 2.37 | 2.11 / 2.22 |
| fib | small(<1KiB) | 141 | 494 | 3.48 / 3.56 | 2.33 / 2.42 | 2.16 / 2.20 |
| fib_slow | small(<1KiB) | 125 | 461 | 3.47 / 3.73 | 2.30 / 2.39 | 2.10 / 2.41 |
| import_side_effect | small(<1KiB) | 86 | 377 | 3.38 / 3.49 | 2.31 / 2.57 | 2.09 / 2.18 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 15.03 / 15.47 | 4.23 / 4.40 | 2.65 / 2.70 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 6.52 / 6.64 | 2.82 / 2.88 | 2.28 / 2.38 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 445.15 / 455.54 | 260.01 / 261.62 | 69.06 / 70.70 |

**Overall (p50 of per-module p50):** instrument 3.39 ms, verify 2.30 ms, bound 2.09 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 445.15 ms | 260.01 ms | 69.06 ms |
| medium(1-8KiB) | 4 | 3.69 ms | 2.46 ms | 2.16 ms |
| small(<1KiB) | 21 | 3.38 ms | 2.27 ms | 2.08 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78240 KiB
- verify: 124752 KiB
- bound: 57680 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 474.59 ms, last-quarter p50 453.01 ms, drift -4.5%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.5 ms
  metered:  16.9 ms
  ratio:    2.59x
```
