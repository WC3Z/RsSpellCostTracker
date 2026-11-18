-- Checks src/config.lua against itself: everything a spell needs is there.
local spell_config = require("src/config")
local assert_helpers = require("tests/helpers/assert")

local tests = {}

function tests.every_rune_a_spell_uses_can_be_priced()
    for _, spell in ipairs(spell_config.spells) do
        for item_name in pairs(spell.runes) do
            local where = spell.key .. "'s " .. item_name
            assert(spell_config.item_ids[item_name], where .. " has no item id, for its Grand Exchange price")
            assert(spell_config.item_config_names[item_name], where .. " has no config name, for its shop price")
            assert(spell_config.fallback_prices[item_name], where .. " has no rough price, for when there's no other")
        end
    end
end

function tests.every_spell_has_a_way_to_tell_its_casts()
    for _, spell in ipairs(spell_config.spells) do
        assert(spell.ability_id or spell.timer, spell.key .. " has neither an ability id nor a timer")
        if spell.counted_by_rune then
            assert(spell.runes[spell.counted_by_rune], spell.key .. " is counted by a rune it doesn't use")
            assert(spell_config.rune_count_var_ids[spell.counted_by_rune],
                spell.key .. " is counted by " .. spell.counted_by_rune .. ", which has no rune count var")
        end
    end
end

function tests.spell_keys_are_unique()
    local seen = {}
    for _, spell in ipairs(spell_config.spells) do
        assert_helpers.equal(seen[spell.key], nil)
        seen[spell.key] = true
    end
end

return tests
