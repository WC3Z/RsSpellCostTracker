ExecuteConsoleCommand("ppr pell-Cost-Tracker")
ExecuteConsoleCommand("ppe Spell-Cost-Tracker trackingAccess")

local spell_config = require("src/config")
local App = require("src/app")
local SpellTracker = require("src/tracker/spell_tracker")
local prices = require("src/game/prices")
local equipment = require("src/game/equipment")
local cast_listener = require("src/game/cast_listener")
local saved_totals = require("src/game/saved_totals")
local Session = require("src/game/session")
local session_history = require("src/game/session_history")
local game_clock = require("src/game/game_clock")
local player_settings = require("src/interface/player_settings")
local content_view = require("src/interface/content_view")
local cost_tracker_window = require("src/interface/cost_tracker_window")
local session_history_window = require("src/interface/session_history_window")
local account_storage = require("src/game/account_storage")

---@type SpellTrackerOptions
local tracker_options = {
    spells = spell_config.spells,
    necro_gear = spell_config.necro_item_ids,
    get_price = prices.by_item_name(spell_config.item_ids),
    fallback_prices = spell_config.fallback_prices,
    only_stalls = player_settings.only_stalls
}

local tracker = SpellTracker.new(tracker_options)
tracker:restore(saved_totals.load(spell_config.spells))

local app = App.new({
    spells = spell_config.spells,
    fallback_prices = spell_config.fallback_prices,
    get_store_price = prices.store_price_by_item_name(
        spell_config.item_config_names, spell_config.store_price_multipliers
    ),
    tracker = tracker,
    session = Session.new(tracker_options),
    saved_totals = saved_totals,
    session_history = session_history,
    game_clock = game_clock,
    equipment = equipment,
    player_settings = player_settings,
    content_view = content_view,
    cost_tracker_window = cost_tracker_window,
    session_history_window = session_history_window
})

-- The account's totals are loaded when the game says which account it is, which account_storage
-- tells of once it's started: so it's listened for first.
account_storage.on_change(function ()
    app:load_account()
end)
account_storage.start()
cost_tracker_window.set_transparent(player_settings.transparent_window())
cost_tracker_window.set_session_controls({
    pause = function ()
        app:pause_session()
    end,
    resume = function ()
        app:resume_session()
    end,
    new_session = function ()
        app:new_session()
    end,
    show_history = function ()
        app:show_history()
    end
})
cast_listener.start(spell_config.spells, spell_config.rune_count_var_ids, function (spell, casts)
    app:on_cast(spell, casts)
end)
game_clock.start(function (minutes)
    app:on_clock(minutes)
end)

content_view.start({
    cost_lines = function () return app:page_lines() end,
    settings_changed = function ()
        app:settings_changed()
    end,
    open_window = function ()
        app:open_cost_tracker()
    end
})

-- Called by the game when the plugin is turned off.
function PluginShutdown()
    account_storage.stop()
    content_view.stop()
    cost_tracker_window.destroy()
    session_history_window.destroy()
    cast_listener.stop()
    game_clock.stop()
end
