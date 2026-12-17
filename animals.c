#include <math.h>

#include "animals.h"

void sim_step_animals(Animal *animals, int count, Shape2D *shapes, int t)
	{
	for (int i = 0; i < count; i++)
		{
		Animal *a = &animals[i];
		Shape2D *head = &shapes[a->body];

		float action_t = a->amplitude_t * sin(t / a->period_t);

		for (int s = 1; s < a->size; s++)
			{
			shapes[a->body + s].action =
			    action_t + a->amplitude_b * sin(s / a->period_b);
			}
		}
	}
