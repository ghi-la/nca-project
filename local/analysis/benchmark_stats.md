# Benchmark statistics

Valid tasks: 91

| Repository | Tasks | Source files | Gold lines | F2P | P2P | Issue words | Import error | Resolved |
|---|---|---|---|---|---|---|---|---|
| psf/black | 27 | 2 (2–6) | 56 (15–135) | 1 (1–28) | 253 (159–325) | 137 (36–645) | 0 | 2 |
| celery/celery | 25 | 2 (2–6) | 63 (12–193) | 9 (1–346) | 151 (0–384) | 742 (22–2346) | 4 | 1 |
| PrefectHQ/fastmcp | 16 | 2.5 (2–7) | 63 (3–163) | 9 (2–86) | 39 (3–257) | 272 (39–456) | 1 | 4 |
| scrapy/scrapy | 12 | 3 (2–7) | 67 (15–659) | 6 (2–113) | 59.5 (0–302) | 93.5 (20–496) | 1 | 0 |
| modelcontextprotocol/python-sdk | 11 | 3 (2–9) | 105 (20–903) | 12 (1–98) | 41 (0–217) | 311 (80–599) | 6 | 2 |
| All | 91 | 2 (2–9) | 63 (3–903) | 6 (1–346) | 154 (0–384) | 277 (20–2346) | 12 | 9 |

## SWE-bench Verified comparison (same definitions)

| Set | Tasks | Source files (median) | Gold lines (median) |
|---|---|---|---|
| Ours | 91 | 2 | 63 |
| Verified sample (>= 2 source files, seed 42) | 40 | 2 | 34 |
| Verified, all | 500 | 1 | 7 |

### Gold lines by Verified difficulty label

| Label | Tasks | Median gold lines | Our tasks above this median |
|---|---|---|---|
| <15 min fix | 194 | 4 | 89 / 91 |
| 15 min - 1 hour | 261 | 9 | 89 / 91 |
| 1-4 hours | 42 | 34.5 | 69 / 91 |
| >4 hours | 3 | 123 | 11 / 91 |

## Per-task figures

Source files and lines refer to the gold patch. *Import error*: the tests import a name that only the fix introduces. *Rating*: decision of the two authors before discussion (keep = both rated <= 1 on both questions, drop = both rated >= 2 on one question, discuss = they disagree). *GPT-6 Luna*: outcome at L0.

| Task | Source files | Gold lines | Test files | FAIL_TO_PASS | PASS_TO_PASS | Issue words | Import error | Rating | GPT-6 Luna |
|---|---|---|---|---|---|---|---|---|---|
| celery__celery-10598 | 2 | 103 | 1 | 175 | 0 | 685 | yes | drop | not resolved |
| celery__celery-10605 | 2 | 72 | 1 | 7 | 91 | 981 |  | discuss | not resolved |
| celery__celery-10606 | 3 | 95 | 1 | 8 | 78 | 38 |  | discuss | not resolved |
| celery__celery-10668 | 4 | 121 | 6 | 9 | 295 | 83 |  | drop | not resolved |
| celery__celery-10714 | 2 | 20 | 2 | 6 | 36 | 133 |  | keep | resolved |
| celery__celery-10734 | 2 | 28 | 2 | 1 | 123 | 1044 |  |  | not resolved |
| celery__celery-10735 | 2 | 55 | 2 | 2 | 258 | 1482 |  | keep | not resolved |
| celery__celery-10769 | 2 | 56 | 3 | 90 | 260 | 1086 | yes | drop | not resolved |
| celery__celery-10818 | 2 | 78 | 3 | 47 | 332 | 1622 |  | drop | not resolved |
| celery__celery-10822 | 2 | 60 | 2 | 22 | 80 | 1242 |  | drop | not resolved |
| celery__celery-10829 | 2 | 34 | 3 | 334 | 0 | 2346 | yes |  | not resolved |
| celery__celery-10830 | 3 | 63 | 4 | 8 | 234 | 290 |  | drop | not resolved |
| celery__celery-10837 | 2 | 105 | 1 | 9 | 4 | 281 |  |  | not resolved |
| celery__celery-10838 | 2 | 28 | 2 | 4 | 183 | 852 |  |  | not resolved |
| celery__celery-10843 | 4 | 106 | 2 | 4 | 151 | 410 |  |  | not resolved |
| celery__celery-10844 | 2 | 193 | 2 | 10 | 200 | 22 |  |  | not resolved |
| celery__celery-10849 | 2 | 61 | 2 | 5 | 69 | 83 |  |  | not resolved |
| celery__celery-10884 | 2 | 12 | 2 | 5 | 251 | 728 |  |  | not resolved |
| celery__celery-10895 | 2 | 59 | 2 | 12 | 147 | 742 |  |  | not resolved |
| celery__celery-10896 | 2 | 129 | 3 | 15 | 384 | 1687 |  |  | not resolved |
| celery__celery-10901 | 3 | 112 | 3 | 14 | 257 | 1219 |  | drop | not resolved |
| celery__celery-10921 | 2 | 15 | 2 | 5 | 170 | 841 |  | drop | not resolved |
| celery__celery-10956 | 2 | 61 | 2 | 11 | 41 | 175 |  | drop | not resolved |
| celery__celery-10960 | 3 | 63 | 3 | 5 | 172 | 395 |  |  | not resolved |
| celery__celery-10975 | 6 | 141 | 7 | 346 | 59 | 1074 | yes |  | not resolved |
| modelcontextprotocol__python-sdk-3485 | 9 | 903 | 5 | 98 | 21 | 80 | yes | drop | not resolved |
| modelcontextprotocol__python-sdk-3600 | 4 | 118 | 3 | 12 | 52 | 346 |  | drop | not resolved |
| modelcontextprotocol__python-sdk-3620 | 4 | 114 | 3 | 14 | 26 | 599 | yes | drop | not resolved |
| modelcontextprotocol__python-sdk-3622 | 3 | 25 | 1 | 1 | 15 | 311 |  | drop | not resolved |
| modelcontextprotocol__python-sdk-3625 | 3 | 116 | 1 | 13 | 0 | 237 | yes |  | not resolved |
| modelcontextprotocol__python-sdk-3626 | 3 | 69 | 2 | 15 | 170 | 371 | yes | drop | not resolved |
| modelcontextprotocol__python-sdk-3630 | 4 | 108 | 2 | 15 | 66 | 289 | yes |  | empty patch |
| modelcontextprotocol__python-sdk-3635 | 3 | 105 | 4 | 10 | 3 | 542 | yes | drop | not resolved |
| modelcontextprotocol__python-sdk-3719 | 2 | 20 | 2 | 3 | 41 | 142 |  | keep | resolved |
| modelcontextprotocol__python-sdk-3776 | 2 | 34 | 4 | 7 | 208 | 302 |  |  | resolved |
| modelcontextprotocol__python-sdk-3812 | 4 | 44 | 3 | 6 | 217 | 332 |  | drop | not resolved |
| PrefectHQ__fastmcp-6077 | 4 | 163 | 5 | 25 | 154 | 376 |  | drop | not resolved |
| PrefectHQ__fastmcp-6100 | 7 | 62 | 4 | 12 | 90 | 286 |  | drop | not resolved |
| PrefectHQ__fastmcp-6147 | 5 | 126 | 1 | 9 | 3 | 369 |  | discuss | not resolved |
| PrefectHQ__fastmcp-6180 | 2 | 57 | 2 | 86 | 23 | 171 | yes | drop | not resolved |
| PrefectHQ__fastmcp-6187 | 2 | 73 | 2 | 15 | 257 | 308 |  | discuss | not resolved |
| PrefectHQ__fastmcp-6210 | 2 | 23 | 2 | 12 | 26 | 248 |  |  | not resolved |
| PrefectHQ__fastmcp-6245 | 3 | 74 | 2 | 7 | 35 | 258 |  | drop | not resolved |
| PrefectHQ__fastmcp-6310 | 2 | 64 | 1 | 10 | 3 | 332 |  | drop | not resolved |
| PrefectHQ__fastmcp-6342 | 3 | 72 | 3 | 9 | 79 | 255 |  | keep | resolved |
| PrefectHQ__fastmcp-6404 | 2 | 108 | 1 | 8 | 16 | 456 |  |  | not resolved |
| PrefectHQ__fastmcp-6421 | 3 | 45 | 3 | 2 | 54 | 250 |  | drop | resolved |
| PrefectHQ__fastmcp-6427 | 3 | 60 | 2 | 3 | 41 | 369 |  | discuss | not resolved |
| PrefectHQ__fastmcp-6428 | 3 | 22 | 1 | 2 | 6 | 114 |  |  | resolved |
| PrefectHQ__fastmcp-6429 | 2 | 3 | 3 | 9 | 56 | 39 |  | drop | not resolved |
| PrefectHQ__fastmcp-6450 | 2 | 83 | 1 | 8 | 37 | 223 |  |  | not resolved |
| PrefectHQ__fastmcp-6473 | 2 | 4 | 2 | 2 | 52 | 300 |  |  | resolved |
| psf__black-5259 | 3 | 135 | 4 | 3 | 264 | 112 |  | drop | not resolved |
| psf__black-5297 | 2 | 53 | 2 | 2 | 244 | 392 |  | discuss | empty patch |
| psf__black-5304 | 2 | 80 | 1 | 1 | 232 | 140 |  | discuss | empty patch |
| psf__black-5386 | 2 | 69 | 1 | 1 | 172 | 645 |  | discuss | not resolved |
| psf__black-5408 | 2 | 51 | 1 | 2 | 170 | 267 |  | discuss | not resolved |
| psf__black-5411 | 2 | 56 | 1 | 3 | 166 | 238 |  | keep | not resolved |
| psf__black-5416 | 2 | 97 | 1 | 1 | 244 | 59 |  | discuss | not resolved |
| psf__black-5425 | 3 | 18 | 3 | 1 | 242 | 277 |  | keep | not resolved |
| psf__black-5427 | 2 | 54 | 1 | 1 | 245 | 342 |  |  | empty patch |
| psf__black-5431 | 3 | 59 | 1 | 1 | 267 | 54 |  |  | not resolved |
| psf__black-5433 | 6 | 127 | 1 | 28 | 159 | 230 |  | drop | not resolved |
| psf__black-5434 | 2 | 71 | 1 | 1 | 248 | 240 |  |  | not resolved |
| psf__black-5439 | 2 | 17 | 1 | 1 | 253 | 120 |  | keep | resolved |
| psf__black-5442 | 2 | 54 | 1 | 1 | 260 | 137 |  |  | not resolved |
| psf__black-5448 | 2 | 23 | 1 | 1 | 251 | 108 |  |  | empty patch |
| psf__black-5455 | 3 | 56 | 1 | 1 | 257 | 484 |  |  | empty patch |
| psf__black-5473 | 2 | 55 | 1 | 1 | 255 | 100 |  | drop | not resolved |
| psf__black-5496 | 3 | 99 | 1 | 1 | 278 | 36 |  |  | not resolved |
| psf__black-5498 | 2 | 76 | 1 | 1 | 262 | 91 |  |  | empty patch |
| psf__black-5499 | 2 | 37 | 1 | 4 | 200 | 135 |  | drop | not resolved |
| psf__black-5516 | 2 | 79 | 2 | 2 | 278 | 81 |  |  | not resolved |
| psf__black-5526 | 2 | 77 | 2 | 1 | 273 | 112 |  |  | not resolved |
| psf__black-5533 | 3 | 46 | 2 | 2 | 273 | 299 |  |  | not resolved |
| psf__black-5539 | 3 | 110 | 1 | 1 | 280 | 93 |  | drop | empty patch |
| psf__black-5627 | 3 | 51 | 3 | 2 | 325 | 494 |  | drop | not resolved |
| psf__black-5637 | 2 | 22 | 1 | 3 | 218 | 127 |  | drop | not resolved |
| psf__black-5673 | 2 | 15 | 1 | 1 | 314 | 179 |  |  | resolved |
| scrapy__scrapy-8189 | 3 | 35 | 1 | 113 | 0 | 20 | yes | drop | not resolved |
| scrapy__scrapy-8193 | 2 | 33 | 1 | 8 | 54 | 39 |  | discuss | not resolved |
| scrapy__scrapy-8204 | 7 | 67 | 5 | 6 | 53 | 28 |  | discuss | not resolved |
| scrapy__scrapy-8224 | 3 | 78 | 1 | 6 | 36 | 376 |  | discuss | not resolved |
| scrapy__scrapy-8237 | 2 | 158 | 2 | 4 | 41 | 131 |  |  | not resolved |
| scrapy__scrapy-8245 | 3 | 26 | 3 | 5 | 302 | 122 |  | drop | not resolved |
| scrapy__scrapy-8272 | 3 | 67 | 2 | 5 | 69 | 281 |  |  | not resolved |
| scrapy__scrapy-8327 | 2 | 34 | 3 | 2 | 86 | 63 |  | drop | not resolved |
| scrapy__scrapy-8417 | 4 | 358 | 2 | 16 | 65 | 479 |  |  | not resolved |
| scrapy__scrapy-8435 | 3 | 112 | 2 | 11 | 79 | 496 |  | drop | not resolved |
| scrapy__scrapy-8454 | 6 | 659 | 9 | 11 | 285 | 65 |  |  | not resolved |
| scrapy__scrapy-8472 | 2 | 15 | 1 | 3 | 9 | 27 |  | keep | not resolved |
