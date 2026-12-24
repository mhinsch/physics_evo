package main


Resource :: struct
{
	x, y: i32,
}


FoodSpace :: struct
{
	food:   [dynamic]i32,
	nx, ny: i32,
	scale:  i32,
	maxf:   i32,
}

create_food :: proc(nx: i32, ny: i32, scale: i32, npre: i32 = 0, maxf: i32 = 1) -> FoodSpace
{
	fs := FoodSpace{}
	fs.nx = nx / scale
	fs.ny = ny / scale
	fs.scale = scale
	fs.maxf = maxf
	fs.food = make([dynamic]i32, fs.nx * fs.ny)


	for i in 0 ..< npre
	{
		add_rnd(fs)
	}

	return fs
}

add_rnd :: proc(fs: FoodSpace)
{
	x := rnd_range(0, i32(len(fs.food)) - 1)

	if fs.food[x] < fs.maxf
	{
		fs.food[x] += 1
	}
}

food_index :: proc(fs: FoodSpace, x: i32, y: i32) -> i32
{
	return x * fs.ny + y
}

check :: proc(fs: FoodSpace, x: i32, y: i32) -> i32
{
	return fs.food[food_index(fs, x, y)]
}

eat_s :: proc(fs: FoodSpace, x: i32, y: i32) -> i32
{
	x_s := clamp(x / fs.scale, 0, fs.nx - 1)
	y_s := clamp(y / fs.scale, 0, fs.ny - 1)
	idx := food_index(fs, x_s, y_s)
	if fs.food[idx] > 0
	{
		fs.food[idx] -= 1
		return 1
	}

	return 0
}
