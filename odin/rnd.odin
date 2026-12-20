package main

import "core:math/rand"

rnd_f32 :: proc() -> f32
{
	return rand.float32()
}

rnd_f64 :: proc() -> f64
{
	return rand.float64()
}

/* Inclusive range, matching zrand_range(). */
rnd_range :: proc(lo, hi: i32) -> i32
{
	return rand.int32_range(lo, hi + 1)
}

f32_n :: rand.float32_normal
