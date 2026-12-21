package main

import "core:c"
import "core:math"
import rl "vendor:raylib"
import rlgl "vendor:raylib/rlgl"

/* Create once at init */
make_circle_texture :: proc(size: int) -> rl.Texture2D
{
	rt := rl.LoadRenderTexture(c.int(size), c.int(size))
	rl.BeginTextureMode(rt)
	rl.ClearBackground(rl.BLANK)
	rl.DrawCircleV(rl.Vector2{f32(size) * 0.5, f32(size) * 0.5}, f32(size) * 0.45, rl.WHITE)
	rl.EndTextureMode()
	tex := rt.texture
	/* Note: RenderTexture Y is flipped in OpenGL; handle via negative source
	 * height or shader */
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
		return 2 * shape.geom.circle.r
	}
	if shape.type == SHAPE_TRIANGLE
	{
		return shape.geom.tri.base + shape.geom.tri.height
	}
	return max(shape.geom.rect.h, shape.geom.rect.w)
}

draw_bodies_fast :: proc(
	shapes: []Geometry,
	colors: []rl.Color,
	circle_tex: rl.Texture2D,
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

	/* Pass 1: Batch all triangles & rectangle quads in one RL_TRIANGLES stream
	 */
	rlgl.SetTexture(rlgl.GetTextureIdDefault())
	rlgl.DisableBackfaceCulling()
	rlgl.Begin(rlgl.TRIANGLES)

	for b, i in shapes
	{
		col := colors[i]
		pad := span_of(b)
		if b.x + pad < min_x || b.x - pad > max_x || b.y + pad < min_y || b.y - pad > max_y
		{
			continue
		}

		rlgl.Color4ub(col[0], col[1], col[2], col[3])

		if b.type == SHAPE_RECT
		{
			hw := b.geom.rect.w * 0.5
			hh := b.geom.rect.h * 0.5
			p0 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -hw, -hh)
			p1 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, hw, -hh)
			p2 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, hw, hh)
			p3 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -hw, hh)

			rlgl.Vertex2f(p0.x, p0.y)
			rlgl.Vertex2f(p1.x, p1.y)
			rlgl.Vertex2f(p2.x, p2.y)
			rlgl.Vertex2f(p0.x, p0.y)
			rlgl.Vertex2f(p2.x, p2.y)
			rlgl.Vertex2f(p3.x, p3.y)
		}
		else if b.type == SHAPE_TRIANGLE
		{
			/* Local vertices relative to centroid (base/3, height/3) */
			cx := b.geom.tri.base / 3.0
			cy := b.geom.tri.height / 3.0
			v0 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -cx, -cy)
			v1 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, b.geom.tri.base - cx, -cy)
			v2 := to_world(b.x, b.y, b.cos_angle, b.sin_angle, -cx, b.geom.tri.height - cy)

			rlgl.Vertex2f(v0.x, v0.y)
			rlgl.Vertex2f(v1.x, v1.y)
			rlgl.Vertex2f(v2.x, v2.y)
		}
	}

	rlgl.End()

	/* Pass 2: Draw circles as textured quads (batches under circle_tex) */
	src := rl.Rectangle{0.0, 0.0, f32(circle_tex.width), -f32(circle_tex.height)}
	for b, i in shapes
	{
		col := colors[i]
		if b.type != SHAPE_CIRCLE
		{
			continue
		}

		r := b.geom.circle.r
		if b.x + r < min_x || b.x - r > max_x || b.y + r < min_y || b.y - r > max_y
		{
			continue
		}

		/* Circle texture was drawn with radius ~0.45 * size; scale dst slightly
		 * so radius matches */
		draw_r := r / (2 * 0.45)
		dst := rl.Rectangle{b.x, b.y, draw_r * 2.0, draw_r * 2.0}
		origin := rl.Vector2{draw_r, draw_r}
		rl.DrawTexturePro(circle_tex, src, dst, origin, 0, col)
	}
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
