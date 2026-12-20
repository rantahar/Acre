// Registration of the Acre native classes with Godot.
//
// acre_native_init is the entry point named in acre_native.gdextension.
// This file defines it and the hooks declared in the header.
#include "register_types.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "block_grid.h"
#include "water.h"

using namespace godot;

void initialize_acre_native(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(BlockGrid);
	GDREGISTER_CLASS(Water);
}

void uninitialize_acre_native(ModuleInitializationLevel p_level) {
}

// Extension entry point, called by Godot on load. Registers the initialize
// and terminate hooks and the minimum initialization level.
//
// [param p_get_proc_address]: Godot's function for looking up interface functions.
// [param p_library]: Handle of this extension library.
// [param r_initialization]: Filled in with the initialization callbacks.
//
// Returns: true if the binding was initialized.
extern "C" {
GDExtensionBool GDE_EXPORT acre_native_init(
		GDExtensionInterfaceGetProcAddress p_get_proc_address,
		const GDExtensionClassLibraryPtr p_library,
		GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialize_acre_native);
	init_obj.register_terminator(uninitialize_acre_native);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
