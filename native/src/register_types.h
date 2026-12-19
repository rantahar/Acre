// Registration of the Acre native classes with Godot.
//
// Declares the initialize and uninitialize hooks that Godot calls on load.
#pragma once

#include <godot_cpp/core/class_db.hpp>

// Registers the native classes at the scene level.
//
// [param p_level]: The initialization level Godot is at; other levels than
// the scene level are ignored.
void initialize_acre_native(godot::ModuleInitializationLevel p_level);
// Shutdown hook; does nothing.
//
// [param p_level]: The initialization level Godot is at.
void uninitialize_acre_native(godot::ModuleInitializationLevel p_level);
