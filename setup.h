#ifndef SETUP_H
#define SETUP_H

#include "animals.h"
#include "physics.h"

void create_ini_pop(int n, int *count, Shape2D **shapes, Geometry **geom,
                    Animal **animals, int maxx, int maxy);

#endif // SETUP_H
