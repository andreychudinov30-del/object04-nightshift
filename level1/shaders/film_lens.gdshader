shader_type canvas_item;
// Плёнка с линзой: лёгкое расхождение цветов по самым краям кадра. Читает экран, поэтому только для ПК.
render_mode unshaded;
#define LENS
#include "res://level1/shaders/film.gdshaderinc"
