shader_type spatial;
// painterly.gdshader for the hero's rags while he wears body armour: leaves out what lies under his arms.
#define HIDES_UNDER_ARMOUR
// The mark that keeps the red attack circle off bodies (BodyMark).
stencil_mode write, 1;
#include "res://assets/shaders/painterly.gdshaderinc"
