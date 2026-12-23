require("pickups")
local run_unit_tests = require("unit-tests")

remote.add_interface("cargo-pad-allow-tests", {
  dispatch = function(event)
    local handler = assert(script.get_event_handler(event.name), "Missing production event handler")
    handler(event)
  end,
  run_unit_tests = function()
    run_unit_tests(assert(script.get_event_handler(defines.events.on_gui_checked_state_changed)))
  end
})
