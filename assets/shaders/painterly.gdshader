shader_type spatial;
// The painted look of characters, gear and props. All of it is in the include.
// The mark that keeps the red attack circle off bodies (BodyMark).
stencil_mode write, 1;
#include "res://assets/shaders/painterly.gdshaderinc"
