# Register the standalone timer-to-sand target calculation stage.
source [file join [file dirname [file normalize [info script]]] register_stage.tcl]
::hourglass_project::register sand_budget
