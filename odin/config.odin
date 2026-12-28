package main

import "core:encoding/ini"
import "core:flags"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"

DEFAULT_CONFIG_PATH :: "config.ini"

Config :: struct
{
	config:          string `usage:"Path to an INI configuration file."`,
	window_width:    int `usage:"Window width in pixels."`,
	window_height:   int `usage:"Window height in pixels."`,
	target_fps:      int `usage:"Target frame rate."`,
	zoom_min:        f32 `usage:"Minimum camera zoom."`,
	zoom_max:        f32 `usage:"Maximum camera zoom."`,
	population:      int `usage:"Initial number of animals."`,
	eels:            int `usage:"Initial number of eels."`,
	max_shapes:      int `usage:"Maximum shapes per random animal."`,
	speedup:         int `usage:"Physics substeps per rendered frame."`,
	sim_animal_freq: int `usage:"Animal update period in frames."`,
	sim_pop_freq:    int `usage:"Population update period in frames."`,
	dt:              f32 `usage:"Physics timestep."`,
	pos_iters:       int `usage:"Positional projection iterations."`,
	food:            int `usage:"Food cells added per frame."`,
	nutrition:       f32 `usage:"Energy content per food cell."`,
	upkeep_cost:     f32 `usage:"Energy cost per unit of sqrt(body mass)."`,
	movement_cost:   f32 `usage:"Energy cost per unit of movement work."`,
	fluid_density:   f32 `usage:"Fluid density."`,
	drag_normal:     f32 `usage:"Pressure drag coefficient."`,
	drag_tangent:    f32 `usage:"Skin-friction drag coefficient."`,
	rot_drag:        f32 `usage:"Rotational drag coefficient."`,
	gravity_x:       f32 `usage:"Fluid gravity/buoyancy bias in X."`,
	gravity_y:       f32 `usage:"Fluid gravity/buoyancy bias in Y."`,
}

default_config :: proc() -> Config
{
	return Config {
		config = "",
		window_width = 2000,
		window_height = 1200,
		target_fps = 60,
		zoom_min = 0.5,
		zoom_max = 10.0,
		population = 30000,
		eels = 5000,
		max_shapes = 7,
		speedup = 5,
		sim_animal_freq = 3,
		sim_pop_freq = 10,
		dt = 0.01,
		pos_iters = 3,
		food = 20,
		nutrition = 25.0,
		upkeep_cost = 0.004,
		movement_cost = 0.005,
		fluid_density = 1.0,
		drag_normal = 1.2,
		drag_tangent = 0.1,
		rot_drag = 0.15,
		gravity_x = 0.0,
		gravity_y = 0.0,
	}
}

/* Finds --config / -config in either "--config=path" or "--config path" form. */
find_config_arg :: proc(args: []string) -> (path: string, specified: bool)
{
	for i := 1; i < len(args); i += 1
	{
		arg := args[i]

		if arg == "--config" || arg == "-config"
		{
			if i + 1 < len(args)
			{
				return args[i + 1], true
			}
			return "", true
		}

		if strings.has_prefix(arg, "--config=")
		{
			return arg[len("--config="):], true
		}
		if strings.has_prefix(arg, "-config=")
		{
			return arg[len("-config="):], true
		}
	}

	return "", false
}

trim_quotes :: proc(s: string) -> string
{
	if len(s) >= 2
	{
		if (s[0] == '"' && s[len(s) - 1] == '"') || (s[0] == '\'' && s[len(s) - 1] == '\'')
		{
			return s[1:len(s) - 1]
		}
	}
	return s
}

apply_ini_value :: proc(cfg: ^Config, key, raw_value: string) -> bool
{
	value := trim_quotes(raw_value)

	switch key
	{
	case "window_width":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.window_width = v
	case "window_height":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.window_height = v
	case "target_fps":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.target_fps = v
	case "zoom_min":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.zoom_min = v
	case "zoom_max":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.zoom_max = v

	case "population":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.population = v
	case "eels":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.eels = v
	case "max_shapes":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.max_shapes = v
	case "speedup":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.speedup = v
	case "sim_animal_freq":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.sim_animal_freq = v
	case "sim_pop_freq":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.sim_pop_freq = v
	case "dt":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.dt = v
	case "pos_iters":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.pos_iters = v

	case "food":
		v, ok := strconv.parse_int(value)
		if !ok
		{return false}
		cfg.food = v
	case "nutrition":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.nutrition = v
	case "upkeep_cost":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.upkeep_cost = v
	case "movement_cost":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.movement_cost = v

	case "fluid_density":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.fluid_density = v
	case "drag_normal":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.drag_normal = v
	case "drag_tangent":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.drag_tangent = v
	case "rot_drag":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.rot_drag = v
	case "gravity_x":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.gravity_x = v
	case "gravity_y":
		v, ok := strconv.parse_f32(value)
		if !ok
		{return false}
		cfg.gravity_y = v

	case:
		return false
	}

	return true
}

/* Loads an INI file into cfg. Only keys present in the file are modified;
 * missing keys leave the existing defaults/config values untouched.
 */
load_ini_file :: proc(cfg: ^Config, path: string) -> bool
{
	data, err := os.read_entire_file(path, context.allocator)
	if err != nil
	{
		fmt.eprintfln("config: unable to read %q: %v", path, err)
		return false
	}
	defer delete(data)

	it := ini.iterator_from_string(string(data))
	for
	{
		key, value, ok := ini.iterate(&it)
		if !ok
		{
			break
		}

		if !apply_ini_value(cfg, key, value)
		{
			fmt.eprintfln("config: invalid key/value in %q: %s = %s", path, key, value)
			return false
		}
	}

	return true
}

validate_config :: proc(cfg: ^Config) -> bool
{
	if cfg.window_width <= 0 || cfg.window_height <= 0
	{
		fmt.eprintfln("config: window dimensions must be positive")
		return false
	}
	if cfg.zoom_min <= 0 || cfg.zoom_max < cfg.zoom_min
	{
		fmt.eprintfln("config: invalid zoom range")
		return false
	}
	if cfg.population < 0 || cfg.eels < 0 || cfg.eels > cfg.population
	{
		fmt.eprintfln("config: invalid population/eels count")
		return false
	}
	if cfg.max_shapes < 2 || cfg.speedup <= 0 || cfg.dt <= 0 || cfg.pos_iters < 0
	{
		fmt.eprintfln("config: invalid simulation parameters")
		return false
	}
	if cfg.sim_animal_freq <= 0 || cfg.sim_pop_freq <= 0 || cfg.food < 0
	{
		fmt.eprintfln("config: invalid update frequencies or food count")
		return false
	}
	if cfg.upkeep_cost < 0 || cfg.movement_cost < 0
	{
		fmt.eprintfln("config: energy costs must be non-negative")
		return false
	}
	return true
}

/* Loads defaults, applies an optional INI file, then applies command-line
 * overrides using core:flags. Pass os.args for regular program use.
 */
load_config :: proc(args: []string) -> Config
{
	cfg := default_config()

	path, specified := find_config_arg(args)
	if path == "" && !specified
	{
		path = DEFAULT_CONFIG_PATH
	}

	if path != ""
	{
		if os.exists(path)
		{
			if !load_ini_file(&cfg, path)
			{
				os.exit(1)
			}
		}
		else if specified
		{
			fmt.eprintfln("config: file not found: %q", path)
			os.exit(1)
		}
	}

	/* CLI arguments are applied last, so they override the file and defaults. */
	flags.parse_or_exit(&cfg, args, .Unix)

	if !validate_config(&cfg)
	{
		os.exit(1)
	}

	return cfg
}
