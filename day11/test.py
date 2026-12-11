def foo(acc: int):
    yield acc
    acc = acc + 48 if acc < 460 else acc
    yield acc
    acc = 1538 - acc
    yield acc
    acc = 2109 - acc if acc > 1055 else acc
    yield acc
    acc = acc + 513
    yield acc
    acc = acc + -8 if acc > 1554 else acc
    yield acc
    acc = 3937 - acc
    yield acc
    acc = 4773 - acc if acc > 2385 else acc
    yield acc
    acc = acc + 1 if acc > 2380 else acc
    yield acc
    acc = 4765 - acc if acc < 2382 else acc # 2380, 2381, 2384, 2385
    yield acc
    acc = acc + -1 if acc < 2384 else acc # 2384, 2385
    yield acc
    acc = 4769 - acc if acc < 2385 else acc # 2385
    yield acc
    acc = acc + -359 # 2385
    yield acc


a = [412, 415, 416, 421, 422, 423, 424, 429, 430, 433, 438, 441, 442, 447,
448, 449, 450, 455, 456, 459, 460, 463, 464, 469, 470, 471, 472, 477,
478, 481, 486, 489, 490, 495, 496, 497, 498, 503, 504, 507]
b = [foo(c) for c in a]
for i in range(13):
    print([next(d) for d in b], end=" ")
    print()
