| module | in(B) | out(B) | instrument(ms) | verify(ms) | bound(ms) |
| --- | --- | --- | --- | --- | --- |
| coverage_control | 259 | 775 | 3.64 | 2.87 | 2.19 |
| coverage_memory | 260 | 562 | 3.90 | 3.17 | 2.52 |
| coverage_numeric | 1197 | 1491 | 3.61 | 3.35 | 2.34 |
| coverage_reference | 128 | 456 | 3.28 | 3.30 | 2.17 |
| coverage_table | 148 | 444 | 3.44 | 3.02 | 2.12 |
| global_counter | 68 | 356 | 3.11 | 2.98 | 2.06 |
| memory_hello | 60 | 351 | 3.06 | 2.81 | 2.05 |
| simple_add | 56 | 347 | 3.04 | 2.90 | 2.07 |
| validate_smith_alpha | 154 | 428 | 3.09 | 2.85 | 2.09 |
| validate_smith_bravo | 169 | 447 | 2.92 | 2.81 | 1.96 |
| validate_smith_charlie | 283 | 605 | 3.36 | 3.26 | 2.09 |
| validate_smith_delta | 323 | 603 | 3.15 | 2.78 | 2.04 |
| validate_smith_echo | 166 | 449 | 2.88 | 2.74 | 1.94 |
| validate_smith_foxtrot | 463 | 743 | 2.96 | 2.78 | 2.03 |
| validate_smith_golf | 516 | 796 | 3.12 | 2.79 | 2.01 |
| validate_smith_hotel | 649 | 933 | 3.03 | 3.03 | 1.98 |
| validate_smith_india | 685 | 965 | 3.10 | 2.89 | 2.02 |
| validate_smith_juliet | 903 | 1186 | 3.05 | 2.84 | 1.97 |
| validate_smith_kilo | 571 | 854 | 3.08 | 2.79 | 1.96 |
| validate_smith_lima | 1158 | 1441 | 3.23 | 2.81 | 2.34 |
| add42 | 80 | 365 | 3.08 | 2.88 | 2.03 |
| fib | 141 | 494 | 3.31 | 3.34 | 2.30 |
| fib_slow | 125 | 461 | 3.52 | 3.11 | 2.40 |
| import_side_effect | 86 | 377 | 3.38 | 3.06 | 2.27 |
| print42 | 7192 | 13276 | 14.79 | 4.68 | 2.55 |
| print_str | 1693 | 3564 | 6.04 | 3.37 | 2.26 |

Summary: 26 modules; median instrument 3.14 ms, verify 2.90 ms, bound 2.08 ms

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.3 ms
  metered:  16.2 ms
  ratio:    2.58x
```
