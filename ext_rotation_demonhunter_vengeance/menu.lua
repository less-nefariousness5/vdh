--[[
    Vengeance Demon Hunter - Menu Configuration

    Menu system for Vengeance Demon Hunter rotation with essential settings.
    Balanced between simplicity and configurability following reference pattern.
]]

---@meta menu
local m = core.menu
local key_helper = require("common/utility/key_helper")
local control_panel_helper = require("common/utility/control_panel_helper")

-- Constants
local PLUGIN_PREFIX = "vengeance_dh"
local TTD_MIN = 1
local TTD_MAX = 120
local TTD_DEFAULT = 15
local HP_MIN = 1
local HP_MAX = 100

---Creates an ID with prefix for our rotation
---@param key string
local function id(key)
    return string.format("%s_%s", PLUGIN_PREFIX, key)
end

---@class vengeance_dh_menu
local menu = {
    -- Global
    MAIN_TREE = m.tree_node(),
    GLOBAL_CHECK = m.checkbox(true, id("global_toggle")),

    -- Keybinds
    KEYBIND_TREE = m.tree_node(),
    ROTATION_KEYBIND = m.keybind(999, false, id("rotation_toggle")),
    COOLDOWNS_KEYBIND = m.keybind(999, false, id("cooldowns_toggle")),

    -- General
    GENERAL_TREE = m.tree_node(),
    PRECOMBAT_CHECK = m.checkbox(true, id("precombat_toggle")),
    AOE_THRESHOLD = m.slider_int(2, 10, 3, id("aoe_threshold")),
    USE_TTD_OPTIMIZATION = m.checkbox(true, id("use_ttd_optimization")),
    TTD_COOLDOWN_THRESHOLD = m.slider_int(TTD_MIN, TTD_MAX, 10, id("ttd_cooldown_threshold")),
    HERO_TREE = m.slider_int(0, 2, 0, id("hero_tree")),  -- 0=Auto, 1=AR, 2=Felscarred

    -- Cooldowns
    COOLDOWNS_TREE = m.tree_node(),

    METAMORPHOSIS_TREE = m.tree_node(),
    METAMORPHOSIS_CHECK = m.checkbox(true, id("metamorphosis_toggle")),
    METAMORPHOSIS_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("metamorphosis_min_ttd")),

    THE_HUNT_TREE = m.tree_node(),
    THE_HUNT_CHECK = m.checkbox(true, id("the_hunt_toggle")),
    THE_HUNT_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("the_hunt_min_ttd")),

    FIERY_BRAND_TREE = m.tree_node(),
    FIERY_BRAND_CHECK = m.checkbox(true, id("fiery_brand_toggle")),
    FIERY_BRAND_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("fiery_brand_min_ttd")),

    SOUL_CARVER_TREE = m.tree_node(),
    SOUL_CARVER_CHECK = m.checkbox(true, id("soul_carver_toggle")),
    SOUL_CARVER_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("soul_carver_min_ttd")),

    SIGIL_OF_SPITE_TREE = m.tree_node(),
    SIGIL_OF_SPITE_CHECK = m.checkbox(true, id("sigil_of_spite_toggle")),
    SIGIL_OF_SPITE_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("sigil_of_spite_min_ttd")),

    FEL_DEVASTATION_TREE = m.tree_node(),
    FEL_DEVASTATION_CHECK = m.checkbox(true, id("fel_devastation_toggle")),
    FEL_DEVASTATION_MIN_TTD = m.slider_int(TTD_MIN, TTD_MAX, TTD_DEFAULT, id("fel_devastation_min_ttd")),

    -- Defensives
    DEFENSIVES_TREE = m.tree_node(),

    DEMON_SPIKES_CHECK = m.checkbox(true, id("demon_spikes_toggle")),

    -- Utility
    UTILITY_TREE = m.tree_node(),
    AUTO_INTERRUPT = m.checkbox(true, id("auto_interrupt")),

    -- QoL
    QOL_TREE = m.tree_node(),
    AUTO_LOOT = m.checkbox(false, id("auto_loot")),
    AUTO_POTION = m.checkbox(false, id("auto_potion")),
    POTION_HP_THRESHOLD = m.slider_int(HP_MIN, HP_MAX, 40, id("potion_hp_threshold")),
    ANTI_AFK = m.checkbox(false, id("anti_afk")),
    LEGION_REMIX = m.checkbox(false, id("legion_remix")),
}

---Returns true if the plugin is enabled
---@return boolean enabled
function menu:is_enabled()
    return self.GLOBAL_CHECK:get_state()
end

---Returns true if the plugin and rotation are enabled
---@return boolean enabled
function menu:is_rotation_enabled()
    return self.GLOBAL_CHECK:get_state() and self.ROTATION_KEYBIND:get_toggle_state()
end

---Returns true if cooldowns are enabled (no keybind = always enabled)
---@return boolean enabled
function menu:are_cooldowns_enabled()
    if self.COOLDOWNS_KEYBIND:get_key_code() == 999 then
        return true  -- No keybind = always enabled
    end
    return self.COOLDOWNS_KEYBIND:get_toggle_state()
end

---Alias our menu to M so its shorter when rendering
---@class vengeance_dh_menu
local M = menu

-- Register menu render callback
core.register_on_render_menu_callback(function()
    M.MAIN_TREE:render("Vengeance Demon Hunter", function()
        M.GLOBAL_CHECK:render("Plugin Enabled", "Global toggle for the plugin")

        if not M.GLOBAL_CHECK:get_state() then
            return
        end

        M.KEYBIND_TREE:render("Keybinds", function()
            M.ROTATION_KEYBIND:render("Rotation Enabled", "Toggles rotation on / off")
            M.COOLDOWNS_KEYBIND:render("Cooldowns Toggle", "Optional keybind to disable offensive cooldowns")
        end)

        M.GENERAL_TREE:render("General", function()
            M.PRECOMBAT_CHECK:render("Precombat Actions", "Enable precombat buffs (Sigil of Flame, Immolation Aura)")
            M.AOE_THRESHOLD:render("AoE Threshold", "Number of enemies to switch to AoE rotation")
            M.USE_TTD_OPTIMIZATION:render("Use TTD Optimization", "Avoid wasting cooldowns on dying targets")

            if M.USE_TTD_OPTIMIZATION:get_state() then
                M.TTD_COOLDOWN_THRESHOLD:render("Min TTD for Cooldowns", "Don't use major cooldowns if target dies in X seconds")
            end

            local hero_tree_val = M.HERO_TREE:get()
            local hero_tree_text = "Auto Detect"
            if hero_tree_val == 1 then
                hero_tree_text = "Aldrachi Reaver"
            elseif hero_tree_val == 2 then
                hero_tree_text = "Felscarred"
            end
            M.HERO_TREE:render("Hero Tree", string.format("Hero tree selection: %s (0=Auto, 1=AR, 2=Felscarred)", hero_tree_text))
        end)

        M.COOLDOWNS_TREE:render("Offensive Cooldowns", function()
            M.METAMORPHOSIS_TREE:render("Metamorphosis", function()
                M.METAMORPHOSIS_CHECK:render("Enabled", "Use Metamorphosis on cooldown")
                if M.METAMORPHOSIS_CHECK:get_state() then
                    M.METAMORPHOSIS_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Metamorphosis")
                end
            end)

            M.THE_HUNT_TREE:render("The Hunt", function()
                M.THE_HUNT_CHECK:render("Enabled", "Use The Hunt for damage and mobility")
                if M.THE_HUNT_CHECK:get_state() then
                    M.THE_HUNT_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use The Hunt")
                end
            end)

            M.FIERY_BRAND_TREE:render("Fiery Brand", function()
                M.FIERY_BRAND_CHECK:render("Enabled", "Use Fiery Brand for damage and survivability")
                if M.FIERY_BRAND_CHECK:get_state() then
                    M.FIERY_BRAND_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Fiery Brand")
                end
            end)

            M.SOUL_CARVER_TREE:render("Soul Carver", function()
                M.SOUL_CARVER_CHECK:render("Enabled", "Use Soul Carver for soul fragments and damage")
                if M.SOUL_CARVER_CHECK:get_state() then
                    M.SOUL_CARVER_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Soul Carver")
                end
            end)

            M.SIGIL_OF_SPITE_TREE:render("Sigil of Spite", function()
                M.SIGIL_OF_SPITE_CHECK:render("Enabled", "Use Sigil of Spite for AoE damage and soul fragments")
                if M.SIGIL_OF_SPITE_CHECK:get_state() then
                    M.SIGIL_OF_SPITE_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Sigil of Spite")
                end
            end)

            M.FEL_DEVASTATION_TREE:render("Fel Devastation", function()
                M.FEL_DEVASTATION_CHECK:render("Enabled", "Use Fel Devastation for damage and healing")
                if M.FEL_DEVASTATION_CHECK:get_state() then
                    M.FEL_DEVASTATION_MIN_TTD:render("Min TTD", "Minimum Time To Die (seconds) to use Fel Devastation")
                end
            end)
        end)

        M.DEFENSIVES_TREE:render("Defensive Cooldowns", function()
            M.DEMON_SPIKES_CHECK:render("Demon Spikes", "Maintain Demon Spikes uptime (priority defensive)")
        end)

        M.UTILITY_TREE:render("Utility", function()
            M.AUTO_INTERRUPT:render("Auto Interrupt", "Automatically interrupt enemy casts")
        end)

        M.QOL_TREE:render("Quality of Life", function()
            M.AUTO_LOOT:render("Auto Loot", "Automatically loot corpses out of combat")
            M.AUTO_POTION:render("Auto Health Potion", "Automatically use health potions")
            if M.AUTO_POTION:get_state() then
                M.POTION_HP_THRESHOLD:render("Potion HP Threshold", "Use potion when HP drops below this percentage")
            end
            M.ANTI_AFK:render("Anti-AFK", "Prevent AFK kick with tiny movements")
            M.LEGION_REMIX:render("Legion Remix", "Enable Twisted Crusade and Felspike abilities")
        end)
    end)
end)

-- Control panel callback
core.register_on_render_control_panel_callback(function()
    local elements = {}

    if not M.GLOBAL_CHECK:get_state() then
        return elements
    end

    control_panel_helper:insert_toggle(
        elements,
        {
            name = string.format("[Vengeance DH] Rotation (%s)",
                key_helper:get_key_name(M.ROTATION_KEYBIND:get_key_code())
            ),
            keybind = M.ROTATION_KEYBIND
        }
    )

    -- Only show cooldowns toggle if keybind is bound
    if M.COOLDOWNS_KEYBIND:get_key_code() ~= 999 then
        control_panel_helper:insert_toggle(
            elements,
            {
                name = string.format("[Vengeance DH] Cooldowns (%s)",
                    key_helper:get_key_name(M.COOLDOWNS_KEYBIND:get_key_code())
                ),
                keybind = M.COOLDOWNS_KEYBIND
            }
        )
    end

    return elements
end)

return menu

