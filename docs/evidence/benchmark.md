| module | in(B) | out(B) | instrument(ms) | verify(ms) | bound(ms) |
| --- | --- | --- | --- | --- | --- |
| coverage_control | 259 | 775 | 3.63 | 3.03 | 2.21 |
| coverage_memory | 260 | 562 | 3.58 | 2.98 | 2.04 |
| coverage_numeric | 1197 | 1491 | 3.26 | 3.08 | 2.08 |
| coverage_reference | 128 | 456 | 3.16 | 3.07 | 2.24 |
| coverage_table | 148 | 444 | 3.43 | 2.87 | 2.09 |
| global_counter | 68 | 356 | 3.13 | 2.88 | 2.05 |
| memory_hello | 60 | 351 | 3.01 | 2.92 | 2.06 |
| simple_add | 56 | 347 | 3.09 | 2.92 | 2.17 |
| validate_smith_alpha | 154 | 428 | 2.96 | 3.20 | 2.17 |
| validate_smith_bravo | 169 | 447 | 3.00 | 2.77 | 2.11 |
| validate_smith_charlie | 283 | 605 | 3.21 | 2.97 | 2.15 |
| validate_smith_delta | 323 | 603 | 3.25 | 2.89 | 1.93 |
| validate_smith_echo | 166 | 449 | 3.66 | 3.79 | 2.56 |
| validate_smith_foxtrot | 463 | 743 | 3.45 | 3.40 | 3.57 |
| validate_smith_golf | 516 | 796 | 4.55 | 4.22 | 2.65 |
| validate_smith_hotel | 649 | 933 | 4.42 | 3.19 | 2.49 |
| validate_smith_india | 685 | 965 | 3.59 | 3.46 | 3.17 |
| validate_smith_juliet | 903 | 1186 | 4.15 | 3.43 | 2.25 |
| validate_smith_kilo | 571 | 854 | 3.49 | 3.22 | 2.51 |
| validate_smith_lima | 1158 | 1441 | 3.48 | 3.38 | 2.45 |
| add42 | 80 | 365 | 3.56 | 3.01 | 2.18 |
| fib | 141 | 494 | 3.30 | 2.95 | 2.11 |
| fib_slow | 125 | 461 | 3.24 | 2.92 | 2.11 |
| import_side_effect | 86 | 377 | 3.77 | 2.98 | 2.24 |
| print42 | 7192 | 13276 | 14.78 | 4.61 | 2.65 |
| print_str | 1693 | 3564 | 6.47 | 3.71 | 2.47 |

Summary: 26 modules; median instrument 3.46 ms, verify 3.05 ms, bound 2.19 ms

## 运行时开销（V8，Phase 3）

```
runtime overhead (V8, 1000000 calls, each doing 10 i32.add):
  original: 6.7 ms
  metered:  18.4 ms
  ratio:    2.76x
```
