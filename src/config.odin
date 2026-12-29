package main

import "core:encoding/ini"
import "core:flags"
import "core:fmt"
import "core:os"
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
	ini_population:  int `usage:"Initial number of animals."`,
	max_population:  int `usage:"Maximum number of animals."`,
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
		zoom_max = 15.0,
		max_population = 30000,
		ini_population = 30000,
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

/* Converts INI entries into flag arguments so core:flags handles all field
 * lookup, type parsing, validation, and error messages.
 */
load_ini_file_args :: proc(path: string, out: ^[dynamic]string) -> bool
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
		key, raw_value, ok := ini.iterate(&it)
		if !ok
		{
			break
		}

		flag_key, allocated := strings.replace_all(key, "_", "-", context.allocator)
		arg := fmt.aprintf("--%s=%s", flag_key, trim_quotes(raw_value))
		if allocated
		{
			delete(flag_key)
		}
		append(out, arg)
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
	if cfg.ini_population < 0 || cfg.eels < 0 || cfg.eels > cfg.ini_population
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

	file_args := make([dynamic]string)
	defer


	
	{
		for arg in file_args
		{
			delete(arg)
		}
		delete(file_args)
	}

	if path != ""
	{
		if os.exists(path)
		{
			if !load_ini_file_args(path, &file_args)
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

	/* File-derived flags come first, then actual CLI arguments, so CLI wins. */
	combined_args := make([dynamic]string, 0, len(file_args) + len(args))
	defer delete(combined_args)

	program := len(args) > 0 ? args[0] : "physics_evo"
	append(&combined_args, program)
	for arg in file_args
	{
		append(&combined_args, arg)
	}
	if len(args) > 1
	{
		for arg in args[1:]
		{
			append(&combined_args, arg)
		}
	}

	flags.parse_or_exit(&cfg, combined_args[:], .Unix)

	if !validate_config(&cfg)
	{
		os.exit(1)
	}

	return cfg
}
