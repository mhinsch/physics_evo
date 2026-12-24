package main

import "core:os"
import "core:sync"
import "core:thread"

ShapeRange :: struct
{
	start: int,
	end:   int,
}

PhysicsPool :: struct
{
	threads:      []^thread.Thread,
	worker_count: int,
	start_sema:   sync.Sema,
	done_sema:    sync.Sema,
	shutdown:     int,

	ranges:    []ShapeRange,
	shapes:    []Shape2D,
	geoms:     []Geometry,
	fluid:     ^Fluid2D,
	dt:        f32,
	pos_iters: int,
	steps:     int,
}

physics_worker_proc :: proc(t: ^thread.Thread)
{
	pool := cast(^PhysicsPool)t.data
	worker_index := t.user_index

	for
	{
		sync.sema_wait(&pool.start_sema)

		if sync.atomic_load(&pool.shutdown) != 0
		{
			return
		}

		range := pool.ranges[worker_index]
		if range.end > range.start
		{
			for _ in 0 ..< pool.steps
			{
				sim_step_range(
					pool.shapes,
					pool.geoms,
					range.start,
					range.end,
					pool.fluid,
					pool.dt,
					pool.pos_iters,
				)
			}
		}

		sync.sema_post(&pool.done_sema, 1)
	}
}

physics_pool_init :: proc(pool: ^PhysicsPool, requested_workers: int = 0)
{
	pool^ = PhysicsPool{}

	worker_count := requested_workers
	if worker_count <= 0
	{
		worker_count = os.get_processor_core_count()
		worker_count = clamp(worker_count, 1, 8)
	}

	pool.worker_count = worker_count
	pool.ranges = make([]ShapeRange, worker_count)
	pool.threads = make([]^thread.Thread, worker_count)

	for i in 0 ..< worker_count
	{
		t := thread.create(physics_worker_proc)
		t.data = pool
		t.user_index = i
		t.init_context = context
		pool.threads[i] = t
	}

	for t in pool.threads
	{
		thread.start(t)
	}
}

physics_pool_destroy :: proc(pool: ^PhysicsPool)
{
	if pool.worker_count <= 0
	{
		return
	}

	sync.atomic_store(&pool.shutdown, 1)
	sync.sema_post(&pool.start_sema, pool.worker_count)

	for t in pool.threads
	{
		thread.join(t)
		thread.destroy(t)
	}

	delete(pool.ranges)
	delete(pool.threads)
	pool^ = PhysicsPool{}
}

physics_pool_run :: proc(
	pool: ^PhysicsPool,
	shapes: []Shape2D,
	geoms: []Geometry,
	animals: []Animal,
	fluid: ^Fluid2D,
	dt: f32,
	pos_iters: int,
	steps: int,
)
{
	if pool.worker_count <= 0
	{
		for _ in 0 ..< steps
		{
			sim_step(shapes, geoms, fluid, dt, pos_iters)
		}
		return
	}

	if len(animals) == 0 || len(shapes) == 0 || steps <= 0
	{
		return
	}

	for i in 0 ..< pool.worker_count
	{
		pool.ranges[i] = ShapeRange{}
	}

	total_shapes := 0
	for a in animals
	{
		total_shapes += a.size
	}
	if total_shapes <= 0
	{
		return
	}

	workers := pool.worker_count
	target := max(1, (total_shapes + workers - 1) / workers)

	worker_index := 0
	chunk_start := animals[0].body
	accumulated := 0

	for a in 0 ..< len(animals)
	{
		if worker_index < workers - 1 && accumulated > 0 && accumulated >= target
		{
			pool.ranges[worker_index] = ShapeRange{
				start = chunk_start,
				end   = animals[a].body,
			}
			worker_index += 1
			chunk_start = animals[a].body
			accumulated = 0
		}
		accumulated += animals[a].size
	}

	last := animals[len(animals) - 1]
	if worker_index < workers
	{
		pool.ranges[worker_index] = ShapeRange{
			start = chunk_start,
			end   = last.body + last.size,
		}
	}

	pool.shapes = shapes
	pool.geoms = geoms
	pool.fluid = fluid
	pool.dt = dt
	pool.pos_iters = pos_iters
	pool.steps = steps

	sync.sema_post(&pool.start_sema, workers)
	for _ in 0 ..< workers
	{
		sync.sema_wait(&pool.done_sema)
	}
}
