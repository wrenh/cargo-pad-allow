local PANEL_NAME = "cargo-pad-allow-controls"
local PROVIDER_INDEX = defines.logistic_member_index.cargo_landing_pad_provider
local PANEL_WIDTH = 296
local FLOATING_LOCK_SPRITES = { locked = "virtual-signal/signal-lock", unlocked = "virtual-signal/signal-unlock" }
local PLACEMENTS = { "left", "right", "top", "bottom", "floating", "center" }
local DOCK_POSITIONS = {
  left = defines.relative_gui_position.left,
  right = defines.relative_gui_position.right,
  top = defines.relative_gui_position.top,
  bottom = defines.relative_gui_position.bottom
}

local function get_player(index)
  local player = game.get_player(index)
  if not player then
    log("Cargo pad allow: missing player " .. tostring(index))
  end
  return player
end

local function get_preferences(player)
  storage.player_preferences = storage.player_preferences or {}
  local preferences = storage.player_preferences[player.index]
  if not preferences then
    preferences = { placement = "right", locked = false }
    storage.player_preferences[player.index] = preferences
  end
  return preferences
end

local function get_panel(player)
  return player.gui.relative[PANEL_NAME] or player.gui.screen[PANEL_NAME]
end

local function opened_pad(player)
  if player.opened_gui_type ~= defines.gui_type.entity then
    return
  end
  local entity = player.opened
  if entity and entity.valid and entity.type == "cargo-landing-pad" then
    return entity
  end
end

local function clamp_position(player, position)
  local resolution, scale = player.display_resolution, player.display_scale
  return {
    x = math.max(0, math.min(position.x, math.max(0, resolution.width - PANEL_WIDTH * scale))),
    y = math.max(0, math.min(position.y, math.max(0, resolution.height - 32 * scale)))
  }
end

local function destroy_panel(player)
  local floating = player.gui.screen[PANEL_NAME]
  if floating and not floating.auto_center and floating.location then
    get_preferences(player).position = floating.location
  end
  for _, root in ipairs({ player.gui.relative, player.gui.screen }) do
    local panel = root[PANEL_NAME]
    if panel then
      panel.destroy()
    end
  end
end

local function refresh_panel(panel, pad)
  local point = pad.get_logistic_point(PROVIDER_INDEX)
  local checkbox = panel.inventory_pickups
  checkbox.enabled = point ~= nil
  checkbox.state = point ~= nil and point.enabled
  if point then
    checkbox.tooltip = { "cargo-pad-allow.allow-inventory-pickups-tooltip" }
  else
    checkbox.tooltip = { "cargo-pad-allow.unavailable" }
    log("Cargo pad allow: pad " .. tostring(pad.unit_number) .. " has no inventory pickup point")
  end
end

local function update_lock_controls(player, panel)
  local floating = player.gui.screen[PANEL_NAME] == panel
  local locked = get_preferences(player).locked == true
  local titlebar = panel.titlebar
  titlebar.lock_toggle.visible = floating
  titlebar.lock_toggle.sprite = locked and FLOATING_LOCK_SPRITES.locked or FLOATING_LOCK_SPRITES.unlocked
  titlebar.lock_toggle.tooltip = { locked and "cargo-pad-allow.unlock-tooltip" or "cargo-pad-allow.lock-tooltip" }
  local drag_target = floating and not locked and panel or nil
  titlebar.drag_target = drag_target
  titlebar.heading.drag_target = drag_target
  titlebar.drag_space.drag_target = drag_target
end

local function rebuild_panel(player, center)
  destroy_panel(player)
  local pad = opened_pad(player)
  if not pad then
    return
  end
  local preferences = get_preferences(player)
  if center then
    preferences.position = nil
  end
  local floating = preferences.placement == "floating"
  local definition = {
    type = "frame",
    name = PANEL_NAME,
    direction = "vertical",
    tags = { pad_unit_number = pad.unit_number }
  }
  local root = player.gui.screen
  if not floating then
    root = player.gui.relative
    definition.anchor = {
      gui = defines.relative_gui_type.cargo_landing_pad_gui,
      position = DOCK_POSITIONS[preferences.placement]
    }
  end
  local panel = root.add(definition)
  panel.style.width = PANEL_WIDTH
  local titlebar = panel.add({
    type = "flow",
    name = "titlebar",
    direction = "horizontal",
    style = "frame_header_flow"
  })
  titlebar.style.vertical_align = "center"
  titlebar.style.horizontal_spacing = 2
  titlebar.add({
    type = "label",
    name = "heading",
    caption = { "cargo-pad-allow.title" },
    style = "frame_title"
  })
  local drag_space = titlebar.add({
    type = "empty-widget", name = "drag_space", style = "draggable_space_header"
  })
  drag_space.style.horizontally_stretchable = true
  drag_space.style.minimal_width = 0
  drag_space.style.height = 24
  titlebar.add({
    type = "sprite-button",
    name = "dock_toggle",
    sprite = floating and "utility/collapse" or "utility/expand",
    style = "frame_action_button",
    tooltip = { "cargo-pad-allow.placement-menu" }
  })
  titlebar.add({
    type = "sprite-button",
    name = "lock_toggle",
    sprite = FLOATING_LOCK_SPRITES.unlocked,
    style = "frame_action_button"
  })

  local menu = panel.add({
    type = "table", name = "placement_menu", column_count = 3, visible = false
  })
  menu.style.horizontal_spacing = 4
  menu.style.vertical_spacing = 4
  for _, choice in ipairs(PLACEMENTS) do
    local button = menu.add({
      type = "button",
      name = "place_" .. choice,
      caption = { "cargo-pad-allow.placement-" .. choice },
      tags = { placement = choice }
    })
    button.style.width = 88
    button.style.height = 28
    button.toggled = preferences.placement == choice
  end
  panel.add({
    type = "checkbox",
    name = "inventory_pickups",
    caption = { "cargo-pad-allow.allow-inventory-pickups" },
    state = false
  })
  refresh_panel(panel, pad)
  update_lock_controls(player, panel)
  if floating then
    if preferences.position then
      panel.auto_center = false
      panel.location = clamp_position(player, preferences.position)
    else
      panel.auto_center = true
      panel.force_auto_center()
    end
  end
end

local function rebuild_all_panels()
  for _, player in pairs(game.players) do
    rebuild_panel(player)
  end
end

script.on_init(rebuild_all_panels)
script.on_configuration_changed(rebuild_all_panels)

script.on_event(defines.events.on_gui_opened, function(event)
  local player = get_player(event.player_index)
  if player then
    rebuild_panel(player)
  end
end)

script.on_event(defines.events.on_gui_closed, function(event)
  local player = get_player(event.player_index)
  if player then
    local panel = get_panel(player)
    if not opened_pad(player) or (panel and event.gui_type == defines.gui_type.entity
      and event.entity and event.entity.valid and panel.tags.pad_unit_number == event.entity.unit_number) then
      destroy_panel(player)
    end
  end
end)

local function get_event_context(event)
  local element = event.element
  if not element or not element.valid or element.get_mod() ~= script.mod_name then
    return
  end
  local player = get_player(event.player_index)
  if not player then
    return
  end
  local pad = opened_pad(player)
  local panel = get_panel(player)
  if not pad or not panel or not panel.valid or panel.tags.pad_unit_number ~= pad.unit_number then
    return
  end
  return player, panel, pad
end

script.on_event(defines.events.on_gui_checked_state_changed, function(event)
  local player, panel, pad = get_event_context(event)
  if not player or event.element ~= panel.inventory_pickups then
    return
  end

  local point = pad.get_logistic_point(PROVIDER_INDEX)
  if not point then
    player.print({ "cargo-pad-allow.unavailable" }, { color = { r = 1, g = 0.3, b = 0.3 } })
    refresh_panel(panel, pad)
    return
  end
  point.enabled = event.element.state
  for _, other in pairs(game.connected_players) do
    local other_pad = opened_pad(other)
    local other_panel = get_panel(other)
    if other_pad and other_pad.unit_number == pad.unit_number and other_panel
      and other_panel.valid and other_panel.tags.pad_unit_number == pad.unit_number then
      refresh_panel(other_panel, pad)
    end
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  if event.button ~= defines.mouse_button_type.left then
    return
  end
  local player, panel = get_event_context(event)
  if not player then
    return
  end
  local element = event.element
  if element == panel.titlebar.dock_toggle then
    panel.placement_menu.visible = not panel.placement_menu.visible
    if player.gui.screen[PANEL_NAME] == panel and panel.auto_center then
      panel.force_auto_center()
    end
  elseif element == panel.titlebar.lock_toggle then
    if player.gui.screen[PANEL_NAME] == panel then
      local preferences = get_preferences(player)
      preferences.locked = not preferences.locked
      update_lock_controls(player, panel)
    end
  elseif element.parent == panel.placement_menu then
    local choice = element.tags.placement
    if choice == "center" or choice == "floating" or DOCK_POSITIONS[choice] then
      get_preferences(player).placement = choice == "center" and "floating" or choice
      rebuild_panel(player, choice == "center")
    else
      log("Cargo pad allow: invalid panel placement " .. tostring(choice))
    end
  end
end)

script.on_event(defines.events.on_gui_location_changed, function(event)
  local player, panel = get_event_context(event)
  if player and event.element == panel and player.gui.screen[PANEL_NAME] == panel
    and not get_preferences(player).locked then
    panel.location = clamp_position(player, panel.location)
    panel.auto_center = false
    get_preferences(player).position = panel.location
  end
end)

local function on_display_changed(event)
  local player = get_player(event.player_index)
  if player then
    get_preferences(player).position = nil
    local panel = player.gui.screen[PANEL_NAME]
    if panel then
      panel.auto_center = true
      panel.force_auto_center()
    end
  end
end

script.on_event(defines.events.on_player_display_resolution_changed, on_display_changed)
script.on_event(defines.events.on_player_display_scale_changed, on_display_changed)
script.on_event(defines.events.on_player_controller_changed, function(event)
  local player = get_player(event.player_index)
  if player and not opened_pad(player) then
    destroy_panel(player)
  end
end)
script.on_event(defines.events.on_player_left_game, function(event)
  local player = get_player(event.player_index)
  if player then
    destroy_panel(player)
  end
end)
script.on_event(defines.events.on_player_removed, function(event)
  if storage.player_preferences then
    storage.player_preferences[event.player_index] = nil
  end
end)
