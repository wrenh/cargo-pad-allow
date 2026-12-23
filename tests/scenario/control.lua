local PANEL_NAME = "cargo-pad-allow-controls"
local main_index = defines.logistic_member_index.cargo_landing_pad_provider
local trash_index = defines.logistic_member_index.cargo_landing_pad_trash_provider
local player, pad, other_pad, roboport, chest, requests, main, trash, requester
local requester_enabled, auto_trash, stage, stage_tick, reloaded

local function get_panel()
  return player.gui.relative[PANEL_NAME] or player.gui.screen[PANEL_NAME]
end

local function dispatch(name, event)
  event.name = name
  event.tick = game.tick
  event.player_index = player.index
  remote.call("cargo-pad-allow-tests", "dispatch", event)
end

local function open_pad(entity)
  player.set_controller({ type = defines.controllers.remote, surface = entity.surface, position = entity.position })
  player.opened = entity
  dispatch(defines.events.on_gui_opened, { gui_type = defines.gui_type.entity, entity = entity })
  assert(player.opened == entity, "The controls replaced the native landing pad window")
  return assert(get_panel(), "Pickup controls were not created")
end

local function change(name, checked)
  local checkbox = assert(get_panel()[name])
  checkbox.state = checked
  dispatch(defines.events.on_gui_checked_state_changed, { element = checkbox })
end

local function click(element, button)
  dispatch(defines.events.on_gui_click, { element = element, button = button or defines.mouse_button_type.left })
end

local function choose_placement(choice)
  local panel = assert(get_panel())
  if not panel.placement_menu.visible then
    click(panel.titlebar.dock_toggle)
  end
  assert(panel.placement_menu.visible, "The placement menu did not open")
  click(panel.placement_menu["place_" .. choice])
  panel = assert(get_panel())
  assert(not panel.placement_menu.visible, "Choosing a placement did not close the menu")
  assert(player.opened == pad and not panel.inventory_pickups.state and not main.enabled and trash.enabled,
    "Moving the pane changed the native window or pickup settings")
  return panel
end

local function exercise_placement()
  local panel = assert(get_panel())
  assert(panel.titlebar.heading.caption[1] == "cargo-pad-allow.title",
    "The pane does not use the localized Logistics heading")
  assert(panel.placement_menu.column_count == 3 and #panel.placement_menu.children == 6,
    "The placement menu must match the editor's six-choice, three-column layout")
  click(panel.titlebar.dock_toggle, defines.mouse_button_type.right)
  assert(not panel.placement_menu.visible, "A right click changed panel placement controls")
  for _, choice in ipairs({ "left", "right", "top", "bottom" }) do
    panel = choose_placement(choice)
    assert(player.gui.relative[PANEL_NAME] == panel and not player.gui.screen[PANEL_NAME]
      and panel.anchor.gui == defines.relative_gui_type.cargo_landing_pad_gui
      and panel.anchor.position == defines.relative_gui_position[choice]
      and panel.placement_menu["place_" .. choice].toggled and panel.titlebar.heading.drag_target == nil
      and not panel.titlebar.lock_toggle.visible,
      "A docked placement has the wrong anchor or controls")
  end

  panel = choose_placement("floating")
  assert(player.gui.screen[PANEL_NAME] == panel and not player.gui.relative[PANEL_NAME]
    and panel.auto_center and panel.titlebar.drag_target == panel
    and panel.titlebar.heading.drag_target == panel and panel.titlebar.drag_space.drag_target == panel
    and panel.titlebar.lock_toggle.visible and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-unlock",
    "The floating window is not centered and draggable")
  panel.location = { x = -100, y = -100 }
  dispatch(defines.events.on_gui_location_changed, { element = panel })
  assert(panel.location.x == 0 and panel.location.y == 0 and not panel.auto_center,
    "Dragging can lose the floating title bar off screen")
  panel.location = { x = 100, y = 120 }
  dispatch(defines.events.on_gui_location_changed, { element = panel })
  local original_panel = panel
  click(panel.titlebar.lock_toggle)
  assert(get_panel() == original_panel and panel.location.x == 100 and panel.location.y == 120
    and not panel.auto_center and player.opened == pad and not main.enabled and trash.enabled,
    "Locking rebuilt or moved the window, or changed the native GUI or pickup settings")
  assert(panel.titlebar.drag_target == nil and panel.titlebar.heading.drag_target == nil
    and panel.titlebar.drag_space.drag_target == nil
    and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock",
    "Locking did not disable all title-bar drag targets and show the closed padlock")
  click(panel.titlebar.lock_toggle)
  assert(get_panel() == original_panel and panel.titlebar.drag_target == panel
    and panel.titlebar.heading.drag_target == panel and panel.titlebar.drag_space.drag_target == panel
    and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-unlock"
    and panel.location.x == 100 and panel.location.y == 120,
    "Unlocking did not restore dragging without moving the window")
  click(panel.titlebar.lock_toggle)
  choose_placement("right")
  click(get_panel().titlebar.lock_toggle)
  panel = choose_placement("floating")
  assert(panel.location.x == 100 and panel.location.y == 120 and not panel.auto_center
    and panel.titlebar.lock_toggle.visible and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock"
    and panel.titlebar.drag_space.drag_target == nil,
    "Docking or a hidden lock-button event lost the remembered floating position or lock state")

  panel = open_pad(other_pad)
  assert(player.gui.screen[PANEL_NAME] == panel and panel.inventory_pickups.state
    and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock",
    "Placement was not remembered per player independently of the pad")
  panel = open_pad(pad)
  assert(panel.location.x == 100 and panel.location.y == 120 and not panel.inventory_pickups.state,
    "Switching pads lost the floating position or per-pad pickup setting")
  dispatch(defines.events.on_gui_closed, { gui_type = defines.gui_type.entity, entity = other_pad })
  assert(get_panel() == panel, "A stale close event removed the current floating pane")
  player.opened = nil
  dispatch(defines.events.on_gui_closed, { gui_type = defines.gui_type.entity, entity = pad })
  assert(not get_panel(), "Closing the landing pad left a floating pane behind")
  panel = open_pad(pad)
  assert(panel.location.x == 100 and panel.location.y == 120 and not panel.inventory_pickups.state
    and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock"
    and panel.titlebar.drag_space.drag_target == nil,
    "Reopening lost the floating position, lock state or pickup setting")

  choose_placement("right")
  panel = choose_placement("center")
  assert(player.gui.screen[PANEL_NAME] == panel and panel.auto_center
    and panel.placement_menu.place_floating.toggled and panel.titlebar.drag_space.drag_target == nil
    and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock",
    "Center must switch a docked pane to centered Floating without forgetting its lock state")
  choose_placement("right")
  panel = choose_placement("floating")
  assert(panel.auto_center and panel.titlebar.lock_toggle.sprite == "virtual-signal/signal-lock",
    "Center did not discard the old dragged position while retaining the lock")
  dispatch(defines.events.on_player_display_resolution_changed, {})
  assert(panel.auto_center and panel.titlebar.drag_space.drag_target == nil,
    "Display recovery changed the floating lock state")
  click(panel.titlebar.lock_toggle)
  panel.location = { x = 100, y = 120 }
  dispatch(defines.events.on_gui_location_changed, { element = panel })
  dispatch(defines.events.on_player_display_resolution_changed, {})
  assert(panel.auto_center, "A display change did not recover the floating window")

  local foreign_frame = player.gui.screen.add({ type = "frame", name = "foreign-placement" })
  local foreign = foreign_frame.add({ type = "button", name = "place_left", tags = { placement = "left" } })
  click(foreign)
  assert(get_panel() == panel and player.gui.screen[PANEL_NAME] == panel,
    "A foreign placement button moved the pane")
  foreign_frame.destroy()
  choose_placement("right")
  log("CARGO_PAD_LOGISTICS_TEST: all six placements, lock/unlock, remembered position and lock, Center and display recovery passed")
end

local function make_surface(name)
  local surface = game.create_surface(name, {
    width = 64,
    height = 64,
    default_enable_all_autoplace_controls = false
  })
  surface.request_to_generate_chunks({ 0, 0 }, 1)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -20, 20 do
    for y = -20, 20 do
      tiles[#tiles + 1] = { name = "grass-1", position = { x, y } }
    end
  end
  surface.set_tiles(tiles)
  return surface
end

local function request(slot, item, count)
  requests.set_slot(slot, { value = { name = item, quality = "normal", comparator = "=" }, min = count })
end

script.on_load(function()
  reloaded = true
end)

script.on_event(defines.events.on_tick, function()
  if reloaded then
    assert(storage.phase == "reload", "Unexpected persistence-test save")
    local saved_pad, saved_other = storage.pad, storage.other_pad
    assert(saved_pad.valid and saved_other.valid, "Saved landing pads were lost")
    assert(not saved_pad.get_logistic_point(main_index).enabled
      and saved_pad.get_logistic_point(trash_index).enabled, "Saved inventory settings changed after reload")
    assert(saved_other.get_logistic_point(main_index).enabled
      and saved_other.get_logistic_point(trash_index).enabled, "Per-pad settings were mixed after reload")
    log("CARGO_PAD_LOGISTICS_RELOAD_PASSED")
    script.finish_test(true)
    return
  end

  if game.is_multiplayer() and script.test_arg ~= "pickup-controls" then
    if not pad then
      local force = game.forces.player
      pad = assert(make_surface("saved-pad-tests").create_entity({
        name = "cargo-landing-pad", position = { 0, 0 }, force = force
      }))
      other_pad = assert(make_surface("saved-other-pad-tests").create_entity({
        name = "cargo-landing-pad", position = { 0, 0 }, force = force
      }))
      pad.get_logistic_point(main_index).enabled = false
      storage.pad, storage.other_pad, storage.phase = pad, other_pad, "reload"
      game.server_save("cargo-pad-allow-tests")
    end
    return
  end

  if not pad then
    remote.call("cargo-pad-allow-tests", "run_unit_tests")
    log("CARGO_PAD_LOGISTICS_TEST: unit tests passed for synchronization, per-pad isolation and stale/foreign events")
    game.speed = 100
    player = assert(game.get_player(1))
    local force = game.forces.player
    force.technologies["logistic-robotics"].researched = true
    force.technologies["logistic-system"].researched = true
    local surface = make_surface("pickup-tests")
    roboport = assert(surface.create_entity({ name = "roboport", position = { 0, 0 }, force = force }))
    pad = assert(surface.create_entity({ name = "cargo-landing-pad", position = { 10, 0 }, force = force }))
    chest = assert(surface.create_entity({ name = "requester-chest", position = { 0, 10 }, force = force }))
    other_pad = assert(make_surface("pad-isolation-tests").create_entity({
      name = "cargo-landing-pad", position = { 0, 0 }, force = force
    }))
    assert(roboport.get_inventory(defines.inventory.roboport_robot).insert({ name = "logistic-robot", count = 10 }) == 10)
    main = assert(pad.get_logistic_point(main_index), "Native main provider is unavailable")
    trash = assert(pad.get_logistic_point(trash_index), "Native trash provider is unavailable")
    assert(main.enabled and trash.enabled, "Native inventory pickups and trash collection must default to enabled")
    requester = assert(pad.get_logistic_point(defines.logistic_member_index.cargo_landing_pad_requester))
    requester_enabled, auto_trash = requester.enabled, requester.trash_not_requested
    requests = assert(chest.get_logistic_point(defines.logistic_member_index.logistic_container).add_section())

    local panel = open_pad(pad)
    local checkboxes = 0
    for _, child in ipairs(panel.children) do
      if child.type == "checkbox" then checkboxes = checkboxes + 1 end
    end
    assert(checkboxes == 1 and panel.inventory_pickups.type == "checkbox"
      and panel.inventory_pickups.state and not panel.trash_pickups,
      "The native window must have only one enabled-by-default inventory pickup checkbox")
    assert(panel.anchor.gui == defines.relative_gui_type.cargo_landing_pad_gui
      and panel.anchor.position == defines.relative_gui_position.right, "The panel has the wrong native anchor")
    change("inventory_pickups", false)
    assert(not main.enabled and trash.enabled, "The inventory checkbox changed the trash point")
    local stale = panel.inventory_pickups
    panel = open_pad(other_pad)
    assert(panel.inventory_pickups.state, "A second pad inherited the first pad's setting")
    dispatch(defines.events.on_gui_checked_state_changed, { element = stale })
    assert(other_pad.get_logistic_point(main_index).enabled, "A stale checkbox changed a different pad")
    dispatch(defines.events.on_gui_closed, { gui_type = defines.gui_type.entity, entity = pad })
    assert(player.gui.relative[PANEL_NAME] == panel, "A delayed close event destroyed the current pad's controls")
    player.opened = nil
    dispatch(defines.events.on_gui_closed, { gui_type = defines.gui_type.entity, entity = other_pad })
    assert(not player.gui.relative[PANEL_NAME], "Closing the pad did not clean up its controls")
    panel = open_pad(pad)
    assert(not panel.inventory_pickups.state, "Reopening the pad reset its setting")
    local foreign_panel = player.gui.screen.add({ type = "frame", name = "foreign-pickup-controls" })
    local foreign = foreign_panel.add({ type = "checkbox", name = "inventory_pickups", state = true })
    dispatch(defines.events.on_gui_checked_state_changed, { element = foreign })
    assert(not main.enabled, "A foreign GUI changed the pad")
    foreign_panel.destroy()
    log("CARGO_PAD_LOGISTICS_TEST: exactly one checkbox defaults enabled, remains per-pad and preserves the native window")
    exercise_placement()

    assert(pad.get_inventory(defines.inventory.cargo_landing_pad_main).insert({ name = "iron-plate", count = 20 }) == 20)
    assert(pad.get_inventory(defines.inventory.cargo_landing_pad_trash).insert({ name = "copper-plate", count = 20 }) == 20)
    request(1, "iron-plate", 10)
    request(2, "copper-plate", 10)
    stage, stage_tick = "inventory-disabled", game.tick
  end

  roboport.energy = 100000000
  local elapsed = game.tick - stage_tick
  if stage == "inventory-disabled" then
    if chest.get_item_count("copper-plate") >= 10 and elapsed >= 360 then
      assert(chest.get_item_count("iron-plate") == 0
        and pad.get_inventory(defines.inventory.cargo_landing_pad_main).get_item_count("iron-plate") == 20,
        "Disabled main pickups still supplied the requester")
      log("CARGO_PAD_LOGISTICS_TEST: real robots collect trash while main-inventory pickups are disabled")
      change("inventory_pickups", true)
      assert(pad.get_inventory(defines.inventory.cargo_landing_pad_trash).insert({ name = "steel-plate", count = 20 }) == 20)
      request(3, "steel-plate", 5)
      stage, stage_tick = "inventory-enabled", game.tick
    elseif elapsed >= 1800 then
      error("Enabled trash pickups did not supply items through logistic robots")
    end
  elseif stage == "inventory-enabled" then
    if chest.get_item_count("iron-plate") >= 10 and chest.get_item_count("steel-plate") >= 5 and elapsed >= 360 then
      assert(main.enabled and trash.enabled, "Re-enabling inventory pickups changed trash collection")
      log("CARGO_PAD_LOGISTICS_TEST: re-enabling inventory pickups supplies main items and leaves trash collection working")
      change("inventory_pickups", false)
      assert(pad.get_inventory(defines.inventory.cargo_landing_pad_main).insert({ name = "stone", count = 20 }) == 20)
      assert(pad.get_inventory(defines.inventory.cargo_landing_pad_trash).insert({ name = "stone-brick", count = 20 }) == 20)
      request(4, "stone", 5)
      request(5, "stone-brick", 5)
      stage, stage_tick = "inventory-disabled-again", game.tick
    elseif elapsed >= 1800 then
      error("Re-enabled inventory pickups or unchanged trash collection did not supply items through logistic robots")
    end
  elseif stage == "inventory-disabled-again" then
    if chest.get_item_count("stone-brick") >= 5 and elapsed >= 360 then
      assert(chest.get_item_count("stone") == 0
        and pad.get_inventory(defines.inventory.cargo_landing_pad_main).get_item_count("stone") == 20,
        "Robots picked up new main-inventory items after disabling the checkbox again")
      assert(trash.enabled and requester.enabled == requester_enabled and requester.trash_not_requested == auto_trash,
        "The inventory control changed trash collection, cargo requests or auto-trash settings")
      assert(other_pad.get_logistic_point(main_index).enabled and other_pad.get_logistic_point(trash_index).enabled,
        "The physical pickup tests changed another pad's settings")
      log("CARGO_PAD_LOGISTICS_TEST: disabling inventory pickups again blocks only main items and preserves trash collection")
      log("CARGO_PAD_LOGISTICS_TESTS_PASSED")
      script.finish_test(true)
    elseif elapsed >= 1800 then
      error("Trash collection stopped when inventory pickups were disabled again")
    end
  end
end)
