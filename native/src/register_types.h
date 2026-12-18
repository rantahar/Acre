// Registration of the Acre native classes with Godot.
#pragma once

#include <godot_cpp/core/class_db.hpp>

void initialize_acre_native(godot::ModuleInitializationLevel p_level);
void uninitialize_acre_native(godot::ModuleInitializationLevel p_level);
