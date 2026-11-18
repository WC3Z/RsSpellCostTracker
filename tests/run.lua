-- Run from the repository root: lua tests/run.lua
package.path = "./?.lua;" .. package.path

local test_files = {
    "tests/tracker/necro_gear_test",
    "tests/tracker/cast_detection_test",
    "tests/tracker/rune_count_casts_test",
    "tests/tracker/spell_tracker_test",
    "tests/tracker/totals_text_test",
    "tests/tracker/shop_cost_test",
    "tests/tracker/session_text_test",
    "tests/game/prices_test",
    "tests/game/cast_listener_test",
    "tests/game/saved_totals_test",
    "tests/game/session_test",
    "tests/game/session_history_test",
    "tests/game/game_clock_test",
    "tests/game/account_storage_test",
    "tests/interface/player_settings_test",
    "tests/interface/text_lines_test",
    "tests/interface/content_view_test",
    "tests/interface/cost_tracker_window_test",
    "tests/interface/session_history_window_test",
    "tests/app_test",
    "tests/config_test",
}

local passed, failed = 0, 0
for _, module_name in ipairs(test_files) do
    local tests = require(module_name)
    -- In alphabetical order, so a run is the same every time.
    local test_names = {}
    for test_name in pairs(tests) do
        table.insert(test_names, test_name)
    end
    table.sort(test_names)
    for _, test_name in ipairs(test_names) do
        local ok, err = pcall(tests[test_name])
        if ok then
            passed = passed + 1
        else
            failed = failed + 1
            print("FAIL " .. module_name .. " > " .. test_name .. "\n    " .. tostring(err))
        end
    end
end

print(passed .. " passed, " .. failed .. " failed")
if failed > 0 then
    os.exit(1)
end
