#include "physics.h"

typedef struct
	{
	int body;
	int size;

	float energy;

	float amplitude_b;
	float amplitude_t;
	float period_t;
	float period_b;
	} Animal;

void sim_step_animals(Animal *animals, int count, Shape2D *shapes, int t);
