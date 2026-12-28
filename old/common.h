#ifndef COMMON_H
#define COMMON_H

#define SQRT2 1.4142135623730951f

static float clampf(float value, float min_value, float max_value)
	{
	if (value < min_value)
		{
		return min_value;
		}
	if (value > max_value)
		{
		return max_value;
		}
	return value;
	}

#endif
