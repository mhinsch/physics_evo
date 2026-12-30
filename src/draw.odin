package main

import "core:c"
import "core:math"
import rl "vendor:raylib"
import rlgl "vendor:raylib/rlgl"

SEGMENT_ATLAS_COLS :: 4
SEGMENT_ATLAS_ROWS :: 2

fract :: proc(x: f32) -> f32
{
	return x - math.floor_f32(x)
}

segment_pattern_value :: proc(seg_type: SegmentType, u, v: f32) -> f32
{
	switch seg_type
	{
	case SEG_MOUTH:
		/* Horizontal teeth-like bands. */
		return u > 0.5 ? (fract(v * 4.0) < 0.35 ? 0.35 : 1.0) : 1.0
	case SEG_STORAGE:
		/* Dotted grid. */
		du := fract(u * 2.0) - 0.5
		dv := fract(v * 2.0) - 0.5
		return du * du + dv * dv < 0.10 ? 1.0 : 0.40
	case SEG_MOVE:
		/* Diagonal stripes. */
		return (fract((u + v) * 4.0) < 0.5) || (abs(fract((u - v) * 4.0)) < 0.5) ? 0.35 : 1.0
	case SEG_REPRO:
		/* Diagonal stripes. */
		return (fract(u) > 0.5 || fract(v) > 0.5) ? 0.35 : 1.0
	case SEG_NONE:
		return 1.0
	}
	return 1.0
}

/* Generates a small atlas of segment-type patterns.
 * Row 0: patterns for polygon shapes (geometry provides the silhouette).
 * Row 1: pattern combined with a circular alpha mask for circle shapes.
 */
make_segment_atlas :: proc(cell_size: int) -> rl.Texture2D
{
	cell := max(cell_size, 8)
	width := cell * SEGMENT_ATLAS_COLS
	height := cell * SEGMENT_ATLAS_ROWS
	img := rl.GenImageColor(c.int(width), c.int(height), rl.Color{255, 255, 255, 0})

	for row in 0 ..< SEGMENT_ATLAS_ROWS
	{
		for col in 0 ..< SEGMENT_ATLAS_COLS
		{
			seg_type := SegmentType(col)
			for py in 0 ..< cell
			{
				for px in 0 ..< cell
				{
					u := (f32(px) + 0.5) / f32(cell)
					v := (f32(py) + 0.5) / f32(cell)

					alpha := u8(255)
					if row == 1
					{
						dx := u * 2.0 - 1.0
						dy := v * 2.0 - 1.0
						if dx * dx + dy * dy > 1.0
						{
							alpha = 0
						}
					}

					if alpha > 0
					{
						brightness := clamp(segment_pattern_value(seg_type, u, v), 0.0, 1.0)
						gray := u8(brightness * 255.0 + 0.5)
						rl.ImageDrawPixel(
							&img,
							c.int(col * cell + px),
							c.int(row * cell + py),
							rl.Color{gray, gray, gray, alpha},
						)
					}
				}
			}
		}
	}

	tex := rl.LoadTextureFromImage(img)
	rl.UnloadImage(img)
	rl.SetTextureFilter(tex, .POINT)
	return tex
}

to_world :: proc(bx, by: f32, c, s: f32, lx, ly: f32) -> rl.Vector2
{
	return rl.Vector2{bx + c * lx - s * ly, by + s * lx + c * ly}
}

span_of :: proc(shape: Geometry) -> f32
{
	if shape.type == SHAPE_CIRCLE
	{
		return 2 * max(shape.geom.circle.rx, shape.geom.circle.ry)
	}
	if shape.type == SHAPE_TRIANGLE
	{
		return shape.geom.tri.base + shape.geom.tri.height
	}
	return max(shape.geom.rect.h, shape.geom.rect.w)
}

tex_vertex :: proc(p: rl.Vector2, u, v: f32)
{
	rlgl.TexCoord2f(u, v)
	rlgl.Vertex2f(p.x, p.y)
}

draw_bodies_fast :: proc(
	shapes: []Geometry,
	segments: []Segment,
	atlas: rl.Texture2D,
	cam: rl.Camera2D,
)
{
	/* Optional simple view bounds check */
	half_w := f32(rl.GetScreenWidth()) * 0.5 / cam.zoom
	half_h := f32(rl.GetScreenHeight()) * 0.5 / cam.zoom
	min_x := cam.target.x - half_w
	max_x := cam.target.x + half_w
	min_y := cam.target.y - half_h
	max_y := cam.target.y + half_h

	du := 1.0 / f32(SEGMENT_ATLAS_COLS)
	dv := 1.0 / f32(SEGMENT_ATLAS_ROWS)

	rlgl.SetTexture(atlas.id)
	rlgl.DisableBackfaceCulling()
	rlgl.Begin(rlgl.TRIANGLES)

	for b, i in shapes
	{
		col := b.color
		pad := span_of(b)
		if b.x + pad < min_x || b.x - pad > max_x || b.y + pad < min_y || b.y - pad > max_y
		{
			continue
		}

		seg_type := SEG_NONE
		if i < len(segments)
		{
			seg_type = segments[i].type
		}
		col_index := clamp(int(seg_type), 0, SEGMENT_ATLAS_COLS - 1)
		u0 := f32(col_index) * du

		rlgl.Color4ub(col[0], col[1], col[2], col[3])

		if b.type == SHAPE_RECT
		{
			hw := b.geom.rect.w * 0.5
			hh := b.geom.rect.h * 0.5
			p0 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -hw, -hh)
			p1 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, hw, -hh)
			p2 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, hw, hh)
			p3 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -hw, hh)

			v0 := f32(0.0)
			v1 := dv
			tex_vertex(p0, u0, v0)
			tex_vertex(p1, u0 + du, v0)
			tex_vertex(p2, u0 + du, v1)
			tex_vertex(p0, u0, v0)
			tex_vertex(p2, u0 + du, v1)
			tex_vertex(p3, u0, v1)
		}
		else if b.type == SHAPE_TRIANGLE
		{
			/* Local vertices relative to centroid (base/3, height/3) */
			base := b.geom.tri.base
			height := b.geom.tri.height
			cx := base / 3.0
			cy := height / 3.0
			v0 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -cx, -cy)
			v1 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, base - cx, -cy)
			v2 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -cx, height - cy)

			tex_vertex(v0, u0, 0.0)
			tex_vertex(v1, u0 + du, 0.0)
			tex_vertex(v2, u0, dv)
		}
		else // SHAPE_CIRCLE / ellipse
		
		{
			rx := b.geom.circle.rx
			ry := b.geom.circle.ry
			p0 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -rx, -ry)
			p1 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, rx, -ry)
			p2 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, rx, ry)
			p3 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -rx, ry)

			/* Row 1 contains the circle alpha mask. */
			v0 := dv
			v1 := dv * 2.0
			tex_vertex(p0, u0, v0)
			tex_vertex(p1, u0 + du, v0)
			tex_vertex(p2, u0 + du, v1)
			tex_vertex(p0, u0, v0)
			tex_vertex(p2, u0 + du, v1)
			tex_vertex(p3, u0, v1)
		}
	}

	rlgl.End()
}


draw_resource_points :: proc(
	food: FoodSpace,
	cam: rl.Camera2D,
	r: f32,
	screen_w: int,
	screen_h: int,
)
{
	rlgl.SetTexture(rlgl.GetTextureIdDefault())
	rlgl.DisableBackfaceCulling()
	rlgl.Begin(rlgl.TRIANGLES)

	for x in 0 ..< food.nx
	{
		for y in 0 ..< food.ny
		{
			if check(food, x, y) <= 0
			{
				continue
			}
			px := x * food.scale + food.scale / 2
			py := y * food.scale + food.scale / 2
			sx := (f32(px) - cam.target.x) * cam.zoom + cam.offset.x
			sy := (f32(py) - cam.target.y) * cam.zoom + cam.offset.y

			// project and cull...
			if sx < 0 || sx > f32(screen_w) || sy < 0 || sy > f32(screen_h)
			{
				continue
			}

			rlgl.Color4ub(0, 255, 0, 255)

			x0 := sx - r
			y0 := sy - r
			x1 := sx + r
			y1 := sy + r

			rlgl.Vertex2f(f32(x0), f32(y0))
			rlgl.Vertex2f(f32(x1), f32(y0))
			rlgl.Vertex2f(f32(x1), f32(y1))

			rlgl.Vertex2f(f32(x0), f32(y0))
			rlgl.Vertex2f(f32(x1), f32(y1))
			rlgl.Vertex2f(f32(x0), f32(y1))
		}
	}

	rlgl.End()
}
