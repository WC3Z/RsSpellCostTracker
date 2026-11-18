-- Works out what the spells cost at shop prices, for the "Iron btw" setting.
-- Costs are always tracked at Grand Exchange prices; this recalculates them.
-- Shop prices never change, so every cast, old or new, costs the same.
local rune_cost = require("src/tracker/rune_cost")
local sets = require("src/tracker/sets")

local shop_cost = {}

-- Returns a copy of one spell's totals with the cost worked out at shop
-- prices. If a rune has no shop price, its rough price from config.lua is
-- used and the rune is marked as estimated, just like for GE prices.
---@param totals SpellTotals
---@param get_store_price PriceLookup
---@param fallback_prices table<RuneName, number>
---@return SpellTotals
local function shop_priced(totals, get_store_price, fallback_prices)
    local cost = rune_cost.none()
    for item_name, quantity in pairs(totals.runes_used) do
        rune_cost.add(cost, item_name, quantity, get_store_price, fallback_prices)
    end

    local priced = {}
    for field, value in pairs(totals) do
        priced[field] = value
    end
    priced.gp = cost.gp
    priced.estimated_gp = cost.estimated_gp
    priced.estimated_items = sets.sorted_list(cost.estimated_items)
    priced.unpriced_items = sets.sorted_list(cost.unpriced_items)
    return priced
end

---@param spell_totals SpellTotals[] Every spell's totals, as SpellTracker:totals() gives them
---@param get_store_price PriceLookup Gives the shop price of a rune
---@param fallback_prices? table<RuneName, number> Rough prices for runes with no shop price
---@return SpellTotals[]
function shop_cost.reprice(spell_totals, get_store_price, fallback_prices)
    local result = {}
    for _, totals in ipairs(spell_totals) do
        table.insert(result, shop_priced(totals, get_store_price, fallback_prices or {}))
    end
    return result
end

return shop_cost
