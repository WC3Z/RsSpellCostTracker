local App = require("src/app")
local SpellTracker = require("src/tracker/spell_tracker")
local assert_helpers = require("tests/helpers/assert")

local lord_of_bones = {
    key = "LordOfBones",
    name = "Lord of Bones",
    can_stall = true,
    runes = { ["Spirit rune"] = 8, ["Bone rune"] = 6 },
}
local spells = { lord_of_bones }
local necro_gear = { [100] = true }

local function ge_price(item_name)
    return ({ ["Spirit rune"] = 10, ["Bone rune"] = 20 })[item_name]
end

local function store_price(item_name)
    return ({ ["Spirit rune"] = 1, ["Bone rune"] = 2 })[item_name]
end

-- A session that only counts casts, standing in for Session (which saves to the game's storage).
local function fake_session(tracker_options)
    local session = { tracker = SpellTracker.new(tracker_options), current_state = "running", run_minutes = 0, calls = {} }
    function session:totals() return self.tracker:totals() end
    function session:state() return self.current_state end
    function session:minutes() return self.run_minutes end
    function session:started_at() return 5 end
    function session:has_anything() return self.run_minutes > 0 or self.tracker:totals()[1].casts > 0 end
    function session:on_cast(spell, worn_item_ids, casts) self.tracker:on_cast(spell, worn_item_ids, casts) end
    function session:on_clock(minutes) self.run_minutes = minutes end
    function session:start(now) table.insert(self.calls, "start at " .. now); self.tracker:reset(); self.run_minutes = 0 end
    function session:pause() self.current_state = "paused" end
    function session:resume() self.current_state = "running" end
    function session:reload() table.insert(self.calls, "reload") end
    return session
end

-- An app with stand-ins for the game and the windows, which note what they were told.
local function new_app()
    local told = { saved = {}, history = {}, window_refreshes = 0, page_refreshes = 0 }
    local player = { iron_btw = false, only_stalls = false, transparent = false, worn = {} }
    local tracker_options = {
        spells = spells,
        necro_gear = necro_gear,
        get_price = ge_price,
        only_stalls = function () return player.only_stalls end,
    }
    local app = App.new({
        spells = spells,
        fallback_prices = {},
        get_store_price = store_price,
        tracker = SpellTracker.new(tracker_options),
        session = fake_session(tracker_options),
        saved_totals = {
            save = function (spell, totals) table.insert(told.saved, spell.key .. " " .. totals.casts) end,
            load = function () return told.saved_before or {} end,
        },
        session_history = {
            add = function (entry) table.insert(told.history, entry) end,
            list = function () return told.history end,
        },
        game_clock = { now = function () return 77 end },
        equipment = { worn_item_ids = function () return player.worn end },
        player_settings = {
            iron_btw = function () return player.iron_btw end,
            transparent_window = function () return player.transparent end,
            shown = function () return { casts = true, runes = true, cost = true, total = true, spells = {} } end,
        },
        content_view = { refresh = function () told.page_refreshes = told.page_refreshes + 1 end },
        cost_tracker_window = {
            refresh = function (pages) told.window_refreshes = told.window_refreshes + 1; told.window_pages = pages end,
            open = function (pages) told.opened_pages = pages end,
            set_transparent = function (on) told.transparent = on end,
        },
        session_history_window = {
            refresh = function (lines) told.history_lines = lines end,
            open = function (lines) told.opened_history = lines end,
        },
    })
    return app, told, player
end

local tests = {}

function tests.a_cast_is_saved_counted_in_the_session_and_shown()
    local app, told = new_app()

    app:on_cast(lord_of_bones, 2)

    assert_helpers.equal(told.saved[1], "LordOfBones 2")
    assert_helpers.equal(app.session:totals()[1].casts, 2)
    assert_helpers.equal(told.page_refreshes, 1)
    assert_helpers.equal(told.window_refreshes, 1)
    assert_helpers.same_lines(app:page_lines(), { "Lord of Bones: 400 gp", "Total: 400 gp" })
end

function tests.a_cast_the_tracker_ignores_is_not_saved_or_counted_in_the_session()
    local app, told, player = new_app()
    player.only_stalls = true
    player.worn = { [3] = 100 }

    app:on_cast(lord_of_bones, 1)

    assert_helpers.equal(#told.saved, 0)
    assert_helpers.equal(app.session:totals()[1].casts, 0)
    assert_helpers.equal(told.window_refreshes, 0)
end

function tests.iron_btw_shows_shop_prices_for_earlier_casts_too()
    local app, _, player = new_app()
    app:on_cast(lord_of_bones, 1)
    assert_helpers.same_lines(app:page_lines(), { "Lord of Bones: 200 gp", "Total: 200 gp" })

    player.iron_btw = true

    assert_helpers.same_lines(app:page_lines(), { "Lord of Bones: 20 gp", "Total: 20 gp" })
    assert_helpers.equal(app:session_gp(), 20)
end

function tests.the_window_shows_all_casts_on_one_tab_and_the_session_on_the_other()
    local app = new_app()
    app:on_cast(lord_of_bones, 1)
    app.session.tracker:reset()

    local pages = app:window_pages()

    assert_helpers.equal(pages.session_state, "running")
    assert_helpers.equal(pages.total[1], "Lord of Bones: 1 cast")
    assert_helpers.equal(pages.session[2], "No spells cast yet")
end

function tests.a_new_session_moves_the_old_one_to_the_history_at_the_shown_cost()
    local app, told, player = new_app()
    app:on_cast(lord_of_bones, 1)
    app:on_clock(12)
    player.iron_btw = true

    app:new_session()

    assert_helpers.equal(#told.history, 1)
    assert_helpers.equal(told.history[1].started_at, 5)
    assert_helpers.equal(told.history[1].minutes, 12)
    assert_helpers.equal(told.history[1].gp, 20)
    assert_helpers.equal(app.session.calls[1], "start at 77")
    assert_helpers.equal(#told.history_lines > 0, true)
end

function tests.a_new_session_after_an_empty_one_adds_nothing_to_the_history()
    local app, told = new_app()

    app:new_session()

    assert_helpers.equal(#told.history, 0)
    assert_helpers.equal(app.session.calls[1], "start at 77")
end

function tests.pausing_and_resuming_show_in_the_window()
    local app, told = new_app()

    app:pause_session()
    assert_helpers.equal(told.window_pages.session_state, "paused")

    app:resume_session()
    assert_helpers.equal(told.window_pages.session_state, "running")
end

function tests.the_clock_only_refreshes_the_window()
    local app, told = new_app()

    app:on_clock(3)

    assert_helpers.equal(app.session:minutes(), 3)
    assert_helpers.equal(told.window_refreshes, 1)
    assert_helpers.equal(told.page_refreshes, 0)
end

function tests.another_account_loads_its_own_totals_session_and_settings()
    local app, told, player = new_app()
    app:on_cast(lord_of_bones, 1)
    told.saved_before = { { key = "LordOfBones", casts = 7, gp = 70, estimated_items = {}, unpriced_items = {} } }
    player.transparent = true

    app:load_account()

    assert_helpers.equal(app.tracker:totals()[1].casts, 7)
    assert_helpers.equal(app.session.calls[1], "reload")
    assert_helpers.equal(told.transparent, true)
    assert_helpers.equal(told.window_pages.total[1], "Lord of Bones: 7 casts")
    assert_helpers.equal(type(told.history_lines), "table")
end

function tests.a_changed_setting_shows_right_away()
    local app, told, player = new_app()
    player.transparent = true

    app:settings_changed()

    assert_helpers.equal(told.transparent, true)
    assert_helpers.equal(told.page_refreshes, 1)
    assert_helpers.equal(told.window_refreshes, 1)
end

function tests.opening_the_windows_shows_the_latest()
    local app, told = new_app()
    app:on_cast(lord_of_bones, 3)

    app:open_cost_tracker()
    app:show_history()

    assert_helpers.equal(told.opened_pages.total[1], "Lord of Bones: 3 casts")
    assert_helpers.equal(type(told.opened_history), "table")
end

return tests
