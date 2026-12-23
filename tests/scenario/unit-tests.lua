return function(handler)
  local real_game, real_log = game, log
  local main_index = defines.logistic_member_index.cargo_landing_pad_provider
  local trash_index = defines.logistic_member_index.cargo_landing_pad_trash_provider
  local panel_name = "cargo-pad-allow-controls"
  local message, logged

  local function make_pad(id)
    local points = { [main_index] = { enabled = true }, [trash_index] = { enabled = true } }
    return {
      valid = true,
      type = "cargo-landing-pad",
      unit_number = id,
      get_logistic_point = function(index) return points[index] end
    }, points
  end
  local function make_panel(pad)
    local panel = { valid = true, tags = { pad_unit_number = pad.unit_number } }
    panel.inventory_pickups = {
      valid = true,
      name = "inventory_pickups",
      state = true,
      parent = panel,
      get_mod = function() return script.mod_name end
    }
    return panel
  end
  local function make_player(pad)
    return {
      opened = pad,
      opened_gui_type = defines.gui_type.entity,
      gui = { relative = { [panel_name] = make_panel(pad) }, screen = {} },
      print = function(value) message = value end
    }
  end

  local first, first_points = make_pad(1)
  local second, second_points = make_pad(2)
  local players = { make_player(first), make_player(first) }
  game = {
    get_player = function(index) return players[index] end,
    connected_players = players
  }
  log = function(value) logged = value end

  local passed, failure = pcall(function()
    local function change(index, name, checked)
      local element = players[index].gui.relative[panel_name][name]
      element.state = checked
      handler({ player_index = index, element = element })
    end
    change(1, "inventory_pickups", false)
    assert(not first_points[main_index].enabled and first_points[trash_index].enabled,
      "Main pickup changes affected the trash setting")
    assert(not players[2].gui.relative[panel_name].inventory_pickups.state,
      "Another player viewing the same pad was not synchronized")

    local stale_panel = players[2].gui.relative[panel_name]
    players[2].opened = second
    players[2].gui.relative[panel_name] = make_panel(second)
    change(1, "inventory_pickups", true)
    assert(first_points[main_index].enabled and first_points[trash_index].enabled,
      "Re-enabling inventory pickups affected trash collection")
    assert(second_points[main_index].enabled and second_points[trash_index].enabled
      and players[2].gui.relative[panel_name].inventory_pickups.state,
      "Changing one pad affected a different pad")
    handler({
      player_index = 1,
      element = {
        valid = true,
        name = "trash_pickups",
        state = false,
        parent = players[1].gui.relative[panel_name],
        get_mod = function() return script.mod_name end
      }
    })
    assert(first_points[trash_index].enabled, "A removed trash control still changed trash collection")
    second_points[trash_index].enabled = false
    change(2, "inventory_pickups", false)
    change(2, "inventory_pickups", true)
    assert(not second_points[trash_index].enabled, "Inventory controls reset an existing trash pickup setting")

    stale_panel.inventory_pickups.state = false
    handler({ player_index = 2, element = stale_panel.inventory_pickups })
    assert(second_points[main_index].enabled, "A stale panel changed the newly opened pad")
    local panel = players[2].gui.relative[panel_name]
    panel.tags.pad_unit_number = first.unit_number
    change(2, "inventory_pickups", false)
    assert(second_points[main_index].enabled, "A mismatched entity tag changed the pad")
    panel.tags.pad_unit_number = second.unit_number

    local foreign = {
      valid = true,
      name = "inventory_pickups",
      state = false,
      parent = panel,
      get_mod = function() return "other-mod" end
    }
    handler({ player_index = 2, element = foreign })
    assert(second_points[main_index].enabled, "A foreign mod GUI changed the pad")
    handler({ player_index = 99, element = panel.inventory_pickups })
    assert(logged and logged:find("99", 1, true), "A missing player was not logged")

    first_points[main_index] = nil
    change(1, "inventory_pickups", true)
    local checkbox = players[1].gui.relative[panel_name].inventory_pickups
    assert(not checkbox.enabled and not checkbox.state
      and message and message[1] == "cargo-pad-allow.unavailable",
      "An unavailable pickup point was silently treated as working")
  end)

  game, log = real_game, real_log
  if not passed then error(failure, 0) end
end
