# Compatibility entry point for the original project location.
source [file join [file dirname [file normalize [info script]]] .. .. scripts register_stage.tcl]
::hourglass_project::register hourglass_control
