-- Prices runes. With no price for a rune, its rough price from config.lua is used, and the rune
-- and what it cost are marked as estimated. With no rough price either, the rune is marked as
-- unpriced and missing from the cost.
local rune_cost = {}

-- A cost being added up. The runes are sets ({ ["Bone rune"] = true }).
---@class RuneCost
---@field gp number
---@field estimated_gp number The part of gp that was priced with rough prices
---@field estimated_items table<RuneName, true> Runes priced with a rough price at least once
---@field unpriced_items table<RuneName, true> Runes with no price at all at least once

---@return RuneCost
function rune_cost.none()
    return { gp = 0, estimated_gp = 0, estimated_items = {}, unpriced_items = {} }
end

-- Adds what some of one rune cost.
---@param cost RuneCost
---@param item_name RuneName
---@param quantity integer
---@param get_price PriceLookup
---@param fallback_prices table<RuneName, number> Rough prices, for when there's no price
function rune_cost.add(cost, item_name, quantity, get_price, fallback_prices)
    local price = get_price(item_name)
    if price == nil then
        price = fallback_prices[item_name]
        if price ~= nil then
            cost.estimated_items[item_name] = true
            cost.estimated_gp = cost.estimated_gp + price * quantity
        end
    end

    if price then
        cost.gp = cost.gp + price * quantity
    else
        cost.unpriced_items[item_name] = true
    end
end

return rune_cost
