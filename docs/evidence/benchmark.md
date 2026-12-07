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
| coverage_control | small(<1KiB) | 259 | 775 | 5.67 / 8.45 | 3.50 / 4.27 | 3.17 / 3.33 |
| coverage_memory | small(<1KiB) | 260 | 562 | 4.92 / 5.10 | 3.34 / 3.48 | 3.06 / 3.13 |
| coverage_numeric | medium(1-8KiB) | 1197 | 1491 | 4.87 / 5.21 | 3.27 / 3.59 | 2.83 / 3.09 |
| coverage_table | small(<1KiB) | 148 | 447 | 4.41 / 4.53 | 3.02 / 3.10 | 2.76 / 2.91 |
| global_counter | small(<1KiB) | 68 | 356 | 4.37 / 4.44 | 2.92 / 3.06 | 2.73 / 2.90 |
| memory_hello | small(<1KiB) | 60 | 351 | 4.34 / 4.44 | 2.94 / 3.16 | 2.73 / 2.84 |
| simple_add | small(<1KiB) | 56 | 347 | 4.10 / 4.38 | 2.77 / 3.02 | 2.54 / 2.82 |
| validate_smith_alpha | small(<1KiB) | 154 | 428 | 4.16 / 4.28 | 2.81 / 2.97 | 2.52 / 2.74 |
| validate_smith_bravo | small(<1KiB) | 169 | 447 | 4.01 / 4.16 | 2.71 / 2.76 | 2.41 / 2.47 |
| validate_smith_charlie | small(<1KiB) | 283 | 605 | 4.15 / 4.28 | 2.82 / 2.87 | 2.55 / 2.59 |
| validate_smith_delta | small(<1KiB) | 323 | 603 | 3.99 / 4.08 | 2.68 / 2.78 | 2.44 / 2.47 |
| validate_smith_echo | small(<1KiB) | 166 | 449 | 4.02 / 4.14 | 2.67 / 2.79 | 2.42 / 2.59 |
| validate_smith_foxtrot | small(<1KiB) | 463 | 743 | 4.05 / 4.17 | 2.76 / 2.87 | 2.42 / 2.50 |
| validate_smith_golf | small(<1KiB) | 516 | 796 | 4.08 / 4.14 | 2.69 / 2.76 | 2.43 / 2.50 |
| validate_smith_hotel | small(<1KiB) | 649 | 933 | 4.10 / 4.23 | 2.71 / 2.78 | 2.44 / 2.52 |
| validate_smith_india | small(<1KiB) | 685 | 965 | 4.09 / 4.17 | 2.69 / 2.76 | 2.47 / 2.50 |
| validate_smith_juliet | small(<1KiB) | 903 | 1186 | 4.08 / 4.22 | 2.72 / 2.82 | 2.42 / 2.58 |
| validate_smith_kilo | small(<1KiB) | 571 | 854 | 4.13 / 4.21 | 2.72 / 2.84 | 2.42 / 2.52 |
| validate_smith_lima | medium(1-8KiB) | 1158 | 1441 | 4.10 / 4.36 | 2.76 / 2.86 | 2.43 / 2.58 |
| add42 | small(<1KiB) | 80 | 365 | 4.13 / 4.21 | 2.79 / 2.93 | 2.54 / 2.79 |
| fib | small(<1KiB) | 141 | 494 | 4.26 / 4.42 | 2.81 / 2.86 | 2.58 / 2.60 |
| fib_slow | small(<1KiB) | 125 | 461 | 4.28 / 4.47 | 2.79 / 2.90 | 2.58 / 2.69 |
| import_side_effect | small(<1KiB) | 86 | 377 | 4.17 / 4.24 | 2.79 / 2.89 | 2.55 / 2.76 |
| print42 | medium(1-8KiB) | 7192 | 13276 | 18.17 / 18.36 | 5.18 / 5.29 | 3.12 / 3.18 |
| print_str | medium(1-8KiB) | 1693 | 3564 | 7.83 / 8.12 | 3.35 / 3.46 | 2.70 / 2.77 |
| large_1mib | large(>8KiB) | 1070954 | 1113032 | 549.22 / 569.99 | 317.75 / 320.87 | 83.88 / 87.91 |

**Overall (p50 of per-module p50):** instrument 4.16 ms, verify 2.79 ms, bound 2.55 ms over 26 modules

| bucket | modules | instrument p50 | verify p50 | bound p50 |
| --- | --- | --- | --- | --- |
| large(>8KiB) | 1 | 549.22 ms | 317.75 ms | 83.88 ms |
| medium(1-8KiB) | 4 | 4.87 ms | 3.27 ms | 2.70 ms |
| small(<1KiB) | 21 | 4.13 ms | 2.79 ms | 2.54 ms |

**Peak RSS** on largest module `large_1mib.wasm` (1070954 B):

- instrument: 78288 KiB
- verify: 124736 KiB
- bound: 57696 KiB

**Long-run stability** on the same module: 40 consecutive instrument runs, first-quarter p50 540.94 ms, last-quarter p50 555.39 ms, drift +2.7%

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 7.5 ms
  metered:  21.2 ms
  ratio:    2.84x
```
