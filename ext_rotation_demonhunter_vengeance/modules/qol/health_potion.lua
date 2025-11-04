--[[
    Vengeance Demon Hunter - Auto Health Consumables

    Automatically uses health potions and healthstones when HP falls below threshold.
    Uses izi_sdk for best potion detection and safe usage.
]]

local izi = require("common/izi_sdk")

local M = {}

-- State tracking
local state = {
    last_potion_time = 0,
    last_healthstone_time = 0,
    total_potions_used = 0,
    total_healthstones_used = 0,
}

-- Cooldowns
local POTION_COOLDOWN = 60.0  -- 60 seconds (1 minute)
local HEALTHSTONE_COOLDOWN = 60.0  -- 60 seconds (1 minute)

-- Healthstone item ID
local HEALTHSTONE_ID = 5512

---Check if potion is off cooldown
---@return boolean
local function is_potion_ready()
    local current_time = izi.now()
    local time_since_last = current_time - state.last_potion_time

    return time_since_last >= POTION_COOLDOWN
end

---Check if healthstone is off cooldown
---@return boolean
local function is_healthstone_ready()
    local current_time = izi.now()
    local time_since_last = current_time - state.last_healthstone_time

    return time_since_last >= HEALTHSTONE_COOLDOWN
end

---Use health potion
---@param player game_object
---@param menu table
---@return boolean success
local function use_health_potion(player, menu)
    -- Get HP threshold
    local hp_threshold = menu.POTION_HP_THRESHOLD:get()

    -- Check HP threshold
    local current_hp_pct = player:get_health_percentage()
    if current_hp_pct > hp_threshold then
        return false
    end

    -- Check potion cooldown
    if not is_potion_ready() then
        return false
    end

    -- Use best health potion with safe checks
    local success_potion = izi.use_best_health_potion_safe({
        skip_moving = false,      -- Can use while moving
        skip_casting = false,     -- Can use while casting (potions don't interrupt casts)
        skip_gcd = true,          -- Potions don't trigger GCD
    })

    if success_potion then
        state.last_potion_time = izi.now()
        state.total_potions_used = state.total_potions_used + 1
        return true
    end

    return false
end

---Use healthstone
---@param player game_object
---@param menu table
---@return boolean success
local function use_healthstone(player, menu)
    -- Get HP threshold (default 35%)
    local hp_threshold = 35

    -- Check HP threshold
    local current_hp_pct = player:get_health_percentage()
    if current_hp_pct > hp_threshold then
        return false
    end

    -- Check healthstone cooldown
    if not is_healthstone_ready() then
        return false
    end

    -- Create healthstone item wrapper
    local healthstone = izi.item(HEALTHSTONE_ID)

    -- Check if healthstone is in inventory
    if not healthstone:in_inventory() then
        return false
    end

    -- Check if healthstone is usable
    if not healthstone:is_usable() then
        return false
    end

    -- Use healthstone with safe checks
    if healthstone:use_self_safe(string.format("Healthstone (%.1f%% HP)", current_hp_pct)) then
        state.last_healthstone_time = izi.now()
        state.total_healthstones_used = state.total_healthstones_used + 1
        return true
    end

    return false
end

---Main function: Auto Health Consumables Usage
---@param player game_object
---@param menu table
---@return boolean success
function M:Execute(player, menu)
    if not player or not player:is_valid() or not player:is_alive() then
        return false
    end

    -- Only use in combat
    if not player:affecting_combat() then
        return false
    end

    -- Try health potion first (if enabled)
    if menu.AUTO_POTION:get_state() then
        if use_health_potion(player, menu) then
            return true
        end
    end

    -- Try healthstone as backup
    if use_healthstone(player, menu) then
        return true
    end

    return false
end

---Update function (alias for Execute, matches Warrior Protection API)
---@param player game_object
---@param menu table
function M.update(player, menu)
    M:Execute(player, menu)
end

---Initialize auto-potion module
function M:Initialize()
    -- Log initialization (with error handling)
    pcall(function()
        core.log("[Auto-Potion] Initialized - Using IZI SDK best health potion detection")
    end)
end

---Get total potions used (analytics)
---@return number
function M:GetPotionsUsed()
    return state.total_potions_used
end

---Get total healthstones used (analytics)
---@return number
function M:GetHealthstonesUsed()
    return state.total_healthstones_used
end

---Get last potion time (analytics)
---@return number
function M:GetLastPotionTime()
    return state.last_potion_time
end

---Get last healthstone time (analytics)
---@return number
function M:GetLastHealthstoneTime()
    return state.last_healthstone_time
end

---Reset metrics
function M:ResetMetrics()
    state.last_potion_time = 0
    state.last_healthstone_time = 0
    state.total_potions_used = 0
    state.total_healthstones_used = 0
end

return M

