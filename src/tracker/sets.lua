-- Lists kept as sets ({ ["Bone rune"] = true }), so adding something twice doesn't list it twice.
local sets = {}

---@generic T
---@param list T[]
---@return table<T, true>
function sets.from_list(list)
    local set = {}
    for _, item in ipairs(list) do
        set[item] = true
    end
    return set
end

-- The set's members as a list, in alphabetical order.
---@generic T
---@param set table<T, any>
---@return T[]
function sets.sorted_list(set)
    local list = {}
    for item in pairs(set) do
        table.insert(list, item)
    end
    table.sort(list)
    return list
end

return sets
