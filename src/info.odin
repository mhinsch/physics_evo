package main

import "core:fmt"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

INFO_FONT_PATH :: "assets/LiberationSans-Regular.ttf"
INFO_FONT_SIZE :: 16

InfoOverlay :: struct
{
	visible:     bool,
	text:        string,
	mouse_down:  bool,
	press_pos:   rl.Vector2,
	font:        rl.Font,
	font_loaded: bool,
}

info_init :: proc(info: ^InfoOverlay)
{
	info.font = rl.GetFontDefault()
	info.font_loaded = false

	candidates := [?]string{
		INFO_FONT_PATH,
		"src/assets/LiberationSans-Regular.ttf",
	}
	for path in candidates
	{
		font := rl.LoadFontEx(fmt.ctprintf("%s", path), INFO_FONT_SIZE, nil, 0)
		if rl.IsFontValid(font)
		{
			info.font = font
			info.font_loaded = true
			break
		}
	}
}

info_destroy :: proc(info: ^InfoOverlay)
{
	if info.font_loaded
	{
		rl.UnloadFont(info.font)
	}
	if len(info.text) > 0
	{
		delete(info.text)
	}
}

shape_bounds :: proc(g: Geometry) -> (min_x, min_y, max_x, max_y: f32)
{
	c := g.cos_angle
	s := g.sin_angle

	min_x = g.x
	max_x = g.x
	min_y = g.y
	max_y = g.y

	switch g.type
	{
	case SHAPE_RECT:
		hw := g.geom.rect.w * 0.5
		hh := g.geom.rect.h * 0.5
		ex := abs(c) * hw + abs(s) * hh
		ey := abs(s) * hw + abs(c) * hh
		min_x = g.x - ex
		max_x = g.x + ex
		min_y = g.y - ey
		max_y = g.y + ey
	case SHAPE_CIRCLE:
		rx := g.geom.circle.rx
		ry := g.geom.circle.ry
		ex := math.sqrt_f32(rx * rx * c * c + ry * ry * s * s)
		ey := math.sqrt_f32(rx * rx * s * s + ry * ry * c * c)
		min_x = g.x - ex
		max_x = g.x + ex
		min_y = g.y - ey
		max_y = g.y + ey
	case SHAPE_TRIANGLE:
		base := g.geom.tri.base
		height := g.geom.tri.height
		cx := base / 3.0
		cy := height / 3.0
		p0x := g.x + c * (-cx) - s * (-cy)
		p0y := g.y + s * (-cx) + c * (-cy)
		p1x := g.x + c * (base - cx) - s * (-cy)
		p1y := g.y + s * (base - cx) + c * (-cy)
		p2x := g.x + c * (-cx) - s * (height - cy)
		p2y := g.y + s * (-cx) + c * (height - cy)
		min_x = min(p0x, min(p1x, p2x))
		max_x = max(p0x, max(p1x, p2x))
		min_y = min(p0y, min(p1y, p2y))
		max_y = max(p0y, max(p1y, p2y))
	}

	return
}

animal_bounds :: proc(
	animals: []Animal,
	geoms: []Geometry,
	animal_index: int,
) -> (
	min_x, min_y, max_x, max_y: f32,
	ok: bool,
)
{
	if animal_index < 0 || animal_index >= len(animals)
	{
		return
	}
	a := animals[animal_index]
	if a.body < 0 || a.size <= 0 || a.body >= len(geoms)
	{
		return
	}

	end := min(a.body + a.size, len(geoms))
	first := true
	for i in a.body ..< end
	{
		smin_x, smin_y, smax_x, smax_y := shape_bounds(geoms[i])
		if first
		{
			min_x = smin_x
			min_y = smin_y
			max_x = smax_x
			max_y = smax_y
			first = false
		}
		else
		{
			min_x = min(min_x, smin_x)
			min_y = min(min_y, smin_y)
			max_x = max(max_x, smax_x)
			max_y = max(max_y, smax_y)
		}
	}
	ok = !first
	return
}

find_animal_at :: proc(
	animals: []Animal,
	geoms: []Geometry,
	world_point: rl.Vector2,
) -> (
	int,
	bool,
)
{
	for a in 0 ..< len(animals)
	{
		min_x, min_y, max_x, max_y, ok := animal_bounds(animals, geoms, a)
		if !ok
		{
			continue
		}
		if world_point.x >= min_x && world_point.x <= max_x &&
		   world_point.y >= min_y && world_point.y <= max_y
		{
			return a, true
		}
	}
	return -1, false
}

segment_type_name :: proc(t: SegmentType) -> string
{
	switch t
	{
	case SEG_MOUTH:
		return "mouth"
	case SEG_STORAGE:
		return "storage"
	case SEG_MOVE:
		return "move"
	case SEG_NONE:
		return "none"
	}
	return "?"
}

shape_type_name :: proc(t: ShapeType) -> string
{
	switch t
	{
	case SHAPE_RECT:
		return "rect"
	case SHAPE_CIRCLE:
		return "ellipse"
	case SHAPE_TRIANGLE:
		return "triangle"
	}
	return "?"
}

format_animal_info :: proc(
	animal_index: int,
	animals: []Animal,
	shapes: []Shape2D,
	geoms: []Geometry,
	segments: []Segment,
) -> string
{
	a := animals[animal_index]
	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)

	fmt.sbprintf(&sb, "Animal %d\n", animal_index)
	fmt.sbprintf(&sb, "body: %d  size: %d\n", a.body, a.size)
	fmt.sbprintf(&sb, "age: %d  generation: %d\n", a.age, a.generation)
	fmt.sbprintf(&sb, "energy: %.3f / min %.3f\n", a.energy, a.min_energy)
	fmt.sbprintf(&sb, "energy_share: %.3f\n", a.energy_share)
	fmt.sbprintf(&sb, "speed d: %.4f\n", a.d)
	fmt.sbprintf(&sb, "origin: %.2f, %.2f\n", a.oldx, a.oldy)
	fmt.sbprintf(&sb, "amp t/b: %.3f / %.3f\n", a.amplitude_t, a.amplitude_b)
	fmt.sbprintf(&sb, "period t/b: %.3f / %.3f\n", a.period_t, a.period_b)
	fmt.sbprintf(
		&sb,
		"color: %d,%d,%d,%d\n",
		a.color[0],
		a.color[1],
		a.color[2],
		a.color[3],
	)
	fmt.sbprintf(&sb, "\nShapes:\n")

	end := min(a.body + a.size, len(geoms))
	for i := a.body; i < end; i += 1
	{
		g := geoms[i]
		shape_label := shape_type_name(g.type)
		segment_label := "?"
		if i < len(segments)
		{
			segment_label = segment_type_name(segments[i].type)
		}
		mass := f32(0)
		if i < len(shapes)
		{
			mass = shapes[i].mass
		}

		fmt.sbprintf(
			&sb,
			"#%d %s/%s mass %.2f\n",
			i,
			shape_label,
			segment_label,
			mass,
		)
		fmt.sbprintf(&sb, "  pos %.1f, %.1f\n", g.x, g.y)
	}

	return strings.clone(strings.to_string(sb))
}

info_update :: proc(
	info: ^InfoOverlay,
	camera: ^rl.Camera2D,
	animals: []Animal,
	shapes: []Shape2D,
	geoms: []Geometry,
	segments: []Segment,
)
{
	if rl.IsKeyPressed(.I)
	{
		info.visible = !info.visible
	}

	if rl.IsMouseButtonPressed(.LEFT)
	{
		info.mouse_down = true
		info.press_pos = rl.GetMousePosition()
	}

	if info.mouse_down && rl.IsMouseButtonReleased(.LEFT)
	{
		info.mouse_down = false
		mouse := rl.GetMousePosition()
		dx := mouse.x - info.press_pos.x
		dy := mouse.y - info.press_pos.y

		if dx * dx + dy * dy <= 16.0
		{
			world := rl.GetScreenToWorld2D(mouse, camera^)
			if animal_index, ok := find_animal_at(animals, geoms, world); ok
			{
				new_text := format_animal_info(
					animal_index,
					animals,
					shapes,
					geoms,
					segments,
				)
				if len(info.text) > 0
				{
					delete(info.text)
				}
				info.text = new_text
			}
		}
	}
}

draw_info_overlay :: proc(info: ^InfoOverlay)
{
	if !info.visible
	{
		return
	}

	screen_w := rl.GetScreenWidth()
	screen_h := rl.GetScreenHeight()
	panel_w := i32(f32(screen_w) * 0.2)
	if panel_w < 1
	{
		panel_w = 1
	}

	rl.DrawRectangle(0, 0, panel_w, screen_h, rl.Color{0, 0, 0, 165})
	rl.DrawRectangleLines(
		0,
		0,
		panel_w,
		screen_h,
		rl.Color{255, 255, 255, 70},
	)

	text := info.text
	if len(text) == 0
	{
		text = "Click an animal to inspect.\nPress I to toggle overlay."
	}

	rl.DrawTextEx(
		info.font,
		fmt.ctprintf("%s", text),
		rl.Vector2{12, 12},
		INFO_FONT_SIZE,
		1,
		rl.Color{235, 235, 235, 255},
	)
}
