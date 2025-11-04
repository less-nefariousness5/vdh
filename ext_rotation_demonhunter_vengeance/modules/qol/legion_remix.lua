--[[
    Vengeance Demon Hunter - Legion Remix Abilities

    Handles Twisted Crusade and Felspike Legion Remix spells.

    Logic:
    - 1-3 enemies (configurable): Wait until 5s left on Dreadlord, then Felspike
    - 4+ enemies: Use Felspike immediately

    Priority: After major offensive CDs in the rotation
]]

local S = require("spells")

---@class LegionRemix
local M = {}

-- Constants
local DEFAULT_ENEMY_THRESHOLD = 3
local FELSPIKE_DELAY_THRESHOLD = 5.0  -- Use Felspike when buff has 5s or less remaining
local TWISTED_CRUSADE_BUFF = 1237711  -- Buff ID for Twisted Crusade (Dreadlord)

---Execute Legion Remix rotation
---@param player game_object
---@param target game_object
---@param menu table
---@return boolean action_taken
function M:Execute(player, target, menu)
    -- Validate player and target
    if not (player and player:is_valid()) then
        return false
    end

    if not (target and target:is_valid() and target:is_alive()) then
        return false
    end

    -- Check if Legion Remix is enabled
    if not menu.LEGION_REMIX:get_state() then
        return false
    end

    -- Get nearby enemy count
    local nearby_enemies = target:get_enemies_in_splash_range_count(8)
    local enemy_threshold = DEFAULT_ENEMY_THRESHOLD

    -- Check if Dreadlord buff is active
    local twisted_crusade_buff = player:buff_up(TWISTED_CRUSADE_BUFF)

    if twisted_crusade_buff then
        -- Dreadlord active: Check if we should use Felspike
        local remaining_time = player:buff_remains_sec(TWISTED_CRUSADE_BUFF)
        local should_use_felspike = false

        if nearby_enemies > enemy_threshold then
            -- High enemy count: Use Felspike immediately
            should_use_felspike = true
        elseif remaining_time <= FELSPIKE_DELAY_THRESHOLD then
            -- Low enemy count but time running out: Use Felspike
            should_use_felspike = true
        end

        if should_use_felspike then
            if S.FELSPIKE:cast_safe(player, "Felspike (Legion Remix)", {
                skip_facing = true,
                skip_range = true,
            }) then
                return true
            end
        end
    else
        -- Dreadlord not active: Try to cast Twisted Crusade
        if S.TWISTED_CRUSADE:cast_safe(player, "Twisted Crusade (Legion Remix)", {
            skip_facing = true,
            skip_range = true,
        }) then
            return true
        end
    end

    return false
end

return M

