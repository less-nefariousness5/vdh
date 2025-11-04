--[[
    Vengeance Demon Hunter - Main Rotation

    Flat structure following reference pattern.
    All rotation logic is inline with helper functions.

    Features:
    - Soul fragment tracking and management
    - Fury generation and spending optimization
    - Hero tree detection (Aldrachi Reaver vs Felscarred)
    - Complex variable calculations for Spirit Bomb windows
    - Demon Spikes maintenance
    - Metamorphosis and Fel Devastation windows
]]

-- Import dependencies
local SPELLS = require("spells")
local menu = require("menu")
local izi = require("common/izi_sdk")
local enums = require("common/enums")

-- Apply IZI SDK patches
izi.apply()

-- Constants
local BUFFS = enums.buff_db

-- Buff IDs (from constants)
local BUFF_IDS = {
    IMMOLATION_AURA = 258920,        -- Immolation Aura buff
    STUDENT_OF_SUFFERING = 453239,  -- Student of Suffering buff (Fel-Scarred)
    -- Demonsurge auras - specific IDs for each empowered spell type
    DEMONSURGE_SOUL_CLEAVE = 452462,     -- Soul Cleave empowerment (lost first)
    DEMONSURGE_IMMOLATION_AURA = 452493, -- Immolation Aura empowerment
    DEMONSURGE_SIGIL_OF_FLAME = 452492,  -- Sigil of Flame empowerment
    DEMONSURGE_FEL_DEVASTATION = 452491, -- Fel Devastation empowerment (lost before Fel Desolation)
    DEMONSURGE_SPIRIT_BOMB = 452463,     -- Spirit Bomb empowerment (lost after Spirit Burst)
    DEMONSURGE_BASE = 452402,            -- Base Demonsurge aura
    DEMONSURGE_ACTIVE = 452443,          -- Active Demonsurge aura
    DEMONSURGE_HARDCAST = 452489,        -- Demonsurge (from Meta hardcast)
    DEMONSURGE_SPIRIT_BURST = 453236,    -- Alternative Spirit Burst empowerment ID
    DEMONSURGE_SOUL_SUNDER = 453239,     -- Alternative Soul Sunder empowerment ID
    DEMONSURGE_OTHER1 = 452435,          -- Other Demonsurge variants
    DEMONSURGE_OTHER2 = 452416,
    DEMONSURGE_OTHER3 = 469995,
    DEMONIC_INTENSITY = 452415,          -- Demonic Intensity capstone
    ART_OF_THE_GLAIVE = 444661,          -- Art of the Glaive stacks (Aldrachi Reaver)
    SOUL_BURST = 452437,                 -- Empowered Spirit Bomb buff (Fel-Scarred)
    REAVERS_GLAIVE = 444764,             -- Reaver's Glaive buff (Throw Glaive empowered - Aldrachi Reaver)
    -- Inner Resilience - not found in provided constants, leaving as TODO
}

-- Debuff IDs (from constants)
local DEBUFF_IDS = {
    SIGIL_OF_FLAME = 204598,        -- Sigil of Flame debuff
    SIGIL_OF_DOOM = 462030,         -- Empowered Sigil of Flame (Fel-Scarred)
}

-- Talent IDs (from constants)
local TALENT_IDS = {
    FIERY_DEMISE = 452486,
    SOUL_SIGILS = 395446,
    STUDENT_OF_SUFFERING = 452412,
    FALLOUT = 227174,
    VOLATILE_FLAMEBLOOD = 452468,
    AURA_OF_PAIN = 207347,
    DARKGLARE_BOON = 389708,
    FLAMES_OF_FURY = 389694,
    CYCLE_OF_BINDING = 389718,
    ILLUMINATED_SIGILS = 428557,
    QUICKENED_SIGILS = 209281,
    ASCENDING_FLAME = 428603,
    DOWN_IN_FLAMES = 389732,
    UNHINDERED_ASSAULT = 444931,    -- Aldrachi Reaver talent
}

-- Configuration
local CONFIG = {
    -- Fury management
    FURY_CAP = 100,
    
    -- AOE
    AOE_SPLASH_RADIUS = 8,
    
    -- Soul fragments
    SOUL_FRAGMENT_BUFF_IDS = {203981, 210788, 204254},  -- Soul Fragment buff IDs (multiple possible IDs)
    
    -- Prediction
    DEFENSIVE_PREDICTION_WINDOW = 2.0,  -- Look ahead 2 seconds
}

-- Cached state variables (updated each frame) - grouped into tables to reduce upvalues
local state = {
    -- Core state
    ping_ms = 0,
    ping_sec = 0,
    game_time_ms = 0,
    gcd = 0,
    gcd_max = 0,
    fury = 0,
    fury_max = 0,
    fury_deficit = 0,
    last_cast_spell_id = 0,
    
    -- Buff states
    metamorphosis_up = false,
    metamorphosis_remains = 0,
    demon_spikes_up = false,
    demon_spikes_remains = 0,
    immolation_aura_up = false,
    immolation_aura_remains = 0,
    student_of_suffering_up = false,
    student_of_suffering_remains = 0,
    demonsurge_spirit_burst_up = false,
    demonsurge_soul_sunder_up = false,
    demonsurge_hardcast_up = false,
    demonsurge_base_up = false,
    demonsurge_active_up = false,
    demonic_intensity_up = false,
    -- Specific Demonsurge empowerment tracking
    demonsurge_soul_cleave_up = false,
    demonsurge_immolation_aura_up = false,
    demonsurge_sigil_of_flame_up = false,
    demonsurge_fel_devastation_up = false,
    demonsurge_spirit_bomb_up = false,
    demonsurge_other1_up = false,
    demonsurge_other2_up = false,
    demonsurge_other3_up = false,
    rending_strike_up = false,
    glaive_flurry_up = false,
    reavers_glaive_up = false,
    reavers_glaive_stacks = 0,
    reavers_glaive_ready_soon = false,  -- Predictive tracking for resource optimization
    art_of_the_glaive_stacks = 0,
    inner_resilience_up = false,
    
    -- Debuff states (on target)
    fiery_brand_ticking = false,
    fiery_brand_remains = 0,
    sigil_of_flame_ticking = false,
    sigil_of_flame_remains = 0,
    sigil_of_doom_ticking = false,
    sigil_of_doom_remains = 0,
    
    -- Empowered spell states (Fel-Scarred)
    soul_burst_up = false,
    fracture_empowered = false,
    soul_cleave_empowered = false,
    immolation_aura_empowered = false,
    sigil_of_flame_empowered = false,
    fel_devastation_empowered = false,
    
    -- Soul fragment tracking
    soul_fragments_active = 0,
    soul_fragments_total = 0,
    soul_fragments_inactive = 0,
    
    -- Cooldown states
    fel_devastation_cooldown = 0,
    fel_devastation_duration = 0,
    metamorphosis_cooldown = 0,
    metamorphosis_duration = 0,
    sigil_of_flame_charges = 0,
    sigil_of_flame_max_charges = 0,
    sigil_of_flame_cooldown = 0,
    sigil_of_flame_duration = 0,
    sigil_of_flame_charges_fractional = 0,
    sigil_of_spite_cooldown = 0,
    sigil_of_spite_duration = 0,
    fiery_brand_cooldown = 0,
    fiery_brand_duration = 0,
    fiery_brand_charges = 0,
    fiery_brand_max_charges = 0,
    fiery_brand_charges_fractional = 0,
    fiery_brand_full_recharge_time = 0,
    soul_carver_cooldown = 0,
    soul_carver_duration = 0,
    fracture_charges = 0,
    fracture_charges_fractional = 0,
    felblade_cooldown = 0,
    
    -- Rotation variables
    enemy_count = 0,
    single_target = false,
    small_aoe = false,
    big_aoe = false,
    fight_remains = 999999,
    time_in_combat = 0,
    
    -- Felscarred variables (calculated each frame)
    num_spawnable_souls = 0,
    crit_pct = 0,
    fel_dev_sequence_time = 0,
    fel_dev_passive_fury_gen = 0,
    spbomb_threshold = 5,
    can_spbomb = false,
    can_spbomb_soon = false,
    can_spbomb_one_gcd = false,
    spburst_threshold = 5,
    can_spburst = false,
    can_spburst_soon = false,
    can_spburst_one_gcd = false,
    meta_prep_time = 0,
    dont_soul_cleave = false,
    fiery_brand_back_before_meta = false,
    hold_sof_for_meta = false,
    hold_sof_for_fel_dev = false,
    hold_sof_for_student = false,
    hold_sof_for_dot = false,
    hold_sof_for_precombat = false,
    
    -- Vengeful Retreat return tracking
    vengeful_retreat_position = nil,
    vengeful_retreat_pending_return = false,
    vengeful_retreat_cast_time = 0,
    
    -- Interrupt overlap tracking
    sigil_interrupt_last_cast_time = 0,  -- Time when sigil interrupt (Misery/Silence) was last cast (ms)
    -- Block duration calculated dynamically: 2s activation delay + ping
}

-- Talent tracking (separate to reduce state table size)
local talents = {
    spirit_bomb = false,
    fracture = false,
    fiery_demise = false,
    soul_sigils = false,
    soul_sigils_rank = 0,
    student_of_suffering = false,
    fallout = false,
    volatile_flameblood = false,
    aura_of_pain = false,
    darkglare_boon = false,
    flames_of_fury = false,
    cycle_of_binding = false,
    illuminated_sigils = false,
    quickened_sigils = false,
    ascending_flame = false,
    down_in_flames = false,
    unhindered_assault = false,
}

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

---Update cached state variables
---@param me game_object
---@param target game_object|nil
local function update_cached_state(me, target)
    state.ping_ms = core.get_ping()
    state.ping_sec = state.ping_ms / 1000
    state.game_time_ms = izi.now_game_time_ms()
    state.gcd = me:gcd()
    state.gcd_max = state.gcd
    state.fury = me:power_current(enums.power_type.FURY)
    state.fury_max = me:power_max(enums.power_type.FURY)
    state.fury_deficit = state.fury_max - state.fury

    -- Combat time tracking
    if me:affecting_combat() then
        state.time_in_combat = me:time_in_combat() or 0
        if target and target:is_valid() and target:is_alive() then
            state.fight_remains = target:time_to_die() or 999999
        else
            state.fight_remains = 999999
        end
    else
        state.time_in_combat = 0
        state.fight_remains = 999999
    end

    -- Buff states
    state.metamorphosis_up = me:buff_up(BUFFS.METAMORPHOSIS)
    state.metamorphosis_remains = me:buff_remains_sec(BUFFS.METAMORPHOSIS)
    state.demon_spikes_up = me:buff_up(BUFFS.DEMON_SPIKES)
    state.demon_spikes_remains = me:buff_remains_sec(BUFFS.DEMON_SPIKES)
    state.immolation_aura_up = me:buff_up(BUFF_IDS.IMMOLATION_AURA)
    state.immolation_aura_remains = me:buff_remains_sec(BUFF_IDS.IMMOLATION_AURA)
    
    -- Student of Suffering buff
    state.student_of_suffering_up = me:buff_up(BUFF_IDS.STUDENT_OF_SUFFERING)
    state.student_of_suffering_remains = me:buff_remains_sec(BUFF_IDS.STUDENT_OF_SUFFERING)
    
    -- Demonsurge auras (Fel-Scarred) - track specific empowerment types
    -- Base Demonsurge detection
    state.demonsurge_base_up = me:aura_up(BUFF_IDS.DEMONSURGE_BASE)
    state.demonsurge_active_up = me:aura_up(BUFF_IDS.DEMONSURGE_ACTIVE)
    state.demonsurge_hardcast_up = me:aura_up(BUFF_IDS.DEMONSURGE_HARDCAST)
    state.demonic_intensity_up = me:aura_up(BUFF_IDS.DEMONIC_INTENSITY)
    
    -- Specific spell empowerment tracking (from Meta window)
    state.demonsurge_soul_cleave_up = me:aura_up(BUFF_IDS.DEMONSURGE_SOUL_CLEAVE)
    state.demonsurge_immolation_aura_up = me:aura_up(BUFF_IDS.DEMONSURGE_IMMOLATION_AURA)
    state.demonsurge_sigil_of_flame_up = me:aura_up(BUFF_IDS.DEMONSURGE_SIGIL_OF_FLAME)
    state.demonsurge_fel_devastation_up = me:aura_up(BUFF_IDS.DEMONSURGE_FEL_DEVASTATION)
    state.demonsurge_spirit_bomb_up = me:aura_up(BUFF_IDS.DEMONSURGE_SPIRIT_BOMB)
    
    -- Alternative/legacy IDs
    state.demonsurge_spirit_burst_up = me:aura_up(BUFF_IDS.DEMONSURGE_SPIRIT_BURST)
    state.demonsurge_soul_sunder_up = me:aura_up(BUFF_IDS.DEMONSURGE_SOUL_SUNDER)
    state.demonsurge_other1_up = me:aura_up(BUFF_IDS.DEMONSURGE_OTHER1)
    state.demonsurge_other2_up = me:aura_up(BUFF_IDS.DEMONSURGE_OTHER2)
    state.demonsurge_other3_up = me:aura_up(BUFF_IDS.DEMONSURGE_OTHER3)
    
    -- Aldrachi Reaver buffs
    state.rending_strike_up = me:buff_up(BUFFS.RENDING_STRIKE)
    state.glaive_flurry_up = me:buff_up(BUFFS.GLAIVE_FLURRY)
    -- Reaver's Glaive aura (444764) - hidden aura, use aura_up/get_aura_stacks
    state.reavers_glaive_up = me:aura_up(BUFF_IDS.REAVERS_GLAIVE)
    state.reavers_glaive_stacks = me:get_aura_stacks(BUFF_IDS.REAVERS_GLAIVE) or 0

    -- Art of the Glaive stacks (Aldrachi Reaver)
    state.art_of_the_glaive_stacks = me:get_buff_stacks(BUFF_IDS.ART_OF_THE_GLAIVE) or 0

    -- Predict when Reaver's Glaive will be available (similar to apocalypse_ready_soon pattern in Unholy DK)
    -- Reaver's Glaive procs when: (1) consuming 20 Art of the Glaive stacks OR (2) The Hunt is used
    -- SimC: the_hunt,if=!buff.reavers_glaive.up&(buff.art_of_the_glaive.stack+soul_fragments.total)<20
    -- We check if we're close (>=18) to avoid wasting The Hunt when naturally proccing soon
    state.reavers_glaive_ready_soon = (state.art_of_the_glaive_stacks + state.soul_fragments_total) >= 18
    
    -- Inner Resilience (from tome trinket) - TODO: Find buff ID
    state.inner_resilience_up = false  -- TODO: Find actual buff ID for Inner Resilience

    -- Check if any Demonsurge variant is active
    -- Track specific empowerments for priority casting during Meta/Fel Dev windows
    local demonsurge_active = state.demonsurge_base_up or state.demonsurge_active_up or 
                               state.demonsurge_hardcast_up or
                               state.demonsurge_soul_cleave_up or state.demonsurge_immolation_aura_up or
                               state.demonsurge_sigil_of_flame_up or state.demonsurge_fel_devastation_up or
                               state.demonsurge_spirit_bomb_up or
                               state.demonsurge_spirit_burst_up or state.demonsurge_soul_sunder_up or
                               state.demonsurge_other1_up or state.demonsurge_other2_up or state.demonsurge_other3_up
    
    -- Specific empowerment states (use specific Demonsurge auras when available)
    state.soul_burst_up = me:buff_up(BUFF_IDS.SOUL_BURST)  -- Empowered Spirit Bomb buff
    state.fracture_empowered = demonsurge_active or state.demonsurge_soul_cleave_up  -- FRACTURE empowered during demonsurge
    state.soul_cleave_empowered = demonsurge_active or state.demonsurge_soul_cleave_up  -- SOUL_CLEAVE empowered (specific aura)
    state.immolation_aura_empowered = demonsurge_active or state.demonsurge_immolation_aura_up  -- IMMOLATION_AURA empowered (specific aura)
    state.sigil_of_flame_empowered = demonsurge_active or state.demonsurge_sigil_of_flame_up or state.sigil_of_doom_ticking  -- SIGIL_OF_FLAME empowered (specific aura + debuff)
    state.fel_devastation_empowered = demonsurge_active or state.demonsurge_fel_devastation_up  -- FEL_DEVASTATION empowered (specific aura)
    state.spirit_bomb_empowered = demonsurge_active or state.demonsurge_spirit_bomb_up or state.demonsurge_spirit_burst_up  -- SPIRIT_BOMB empowered (specific aura)
    
    -- Note: throw_glaive_empowered removed - use reavers_glaive_up instead

    -- Debuff states (on target)
    if target and target:is_valid() and target:is_alive() then
        state.fiery_brand_ticking = target:debuff_up(BUFFS.FIERY_BRAND)
        state.fiery_brand_remains = target:debuff_remains_sec(BUFFS.FIERY_BRAND)
        
        -- Sigil of Flame debuff
        state.sigil_of_flame_ticking = target:debuff_up(DEBUFF_IDS.SIGIL_OF_FLAME)
        state.sigil_of_flame_remains = target:debuff_remains_sec(DEBUFF_IDS.SIGIL_OF_FLAME)
        
        -- Sigil of Doom (Empowered Sigil of Flame - Fel-Scarred)
        state.sigil_of_doom_ticking = target:debuff_up(DEBUFF_IDS.SIGIL_OF_DOOM)
        state.sigil_of_doom_remains = target:debuff_remains_sec(DEBUFF_IDS.SIGIL_OF_DOOM)
    else
        state.fiery_brand_ticking = false
        state.fiery_brand_remains = 0
        state.sigil_of_flame_ticking = false
        state.sigil_of_flame_remains = 0
        state.sigil_of_doom_ticking = false
        state.sigil_of_doom_remains = 0
    end

    -- Cooldown states
    state.fel_devastation_cooldown = SPELLS.FEL_DEVASTATION:cooldown_remains()
    state.fel_devastation_duration = SPELLS.FEL_DEVASTATION:cooldown()
    state.metamorphosis_cooldown = SPELLS.METAMORPHOSIS:cooldown_remains()
    state.metamorphosis_duration = SPELLS.METAMORPHOSIS:cooldown()
    
    state.sigil_of_flame_charges = SPELLS.SIGIL_OF_FLAME:charges()
    state.sigil_of_flame_max_charges = SPELLS.SIGIL_OF_FLAME:max_charges()
    state.sigil_of_flame_cooldown = SPELLS.SIGIL_OF_FLAME:cooldown_remains()
    state.sigil_of_flame_duration = SPELLS.SIGIL_OF_FLAME:cooldown()
    state.sigil_of_flame_charges_fractional = SPELLS.SIGIL_OF_FLAME:charges_fractional()
    
    state.sigil_of_spite_cooldown = SPELLS.SIGIL_OF_SPITE:cooldown_remains()
    state.sigil_of_spite_duration = SPELLS.SIGIL_OF_SPITE:cooldown()
    
    state.fiery_brand_cooldown = SPELLS.FIERY_BRAND:cooldown_remains()
    state.fiery_brand_duration = SPELLS.FIERY_BRAND:cooldown()
    state.fiery_brand_charges = SPELLS.FIERY_BRAND:charges()
    state.fiery_brand_max_charges = SPELLS.FIERY_BRAND:max_charges()
    state.fiery_brand_charges_fractional = SPELLS.FIERY_BRAND:charges_fractional()
    state.fiery_brand_full_recharge_time = SPELLS.FIERY_BRAND:recharge() or 0
    
    state.soul_carver_cooldown = SPELLS.SOUL_CARVER:cooldown_remains()
    state.soul_carver_duration = SPELLS.SOUL_CARVER:cooldown()
    
    if SPELLS.FRACTURE:is_learned() then
        state.fracture_charges = SPELLS.FRACTURE:charges()
        state.fracture_charges_fractional = SPELLS.FRACTURE:charges_fractional()
    else
        state.fracture_charges = 0
        state.fracture_charges_fractional = 0
    end
    
    state.felblade_cooldown = SPELLS.FELBLADE:cooldown_remains()

    -- Enemy count (for AoE detection)
    if target and target:is_valid() and target:is_alive() then
        state.enemy_count = target:get_enemies_in_splash_range_count(CONFIG.AOE_SPLASH_RADIUS)
        state.single_target = state.enemy_count == 1
        state.small_aoe = state.enemy_count >= 2 and state.enemy_count <= 5
        state.big_aoe = state.enemy_count >= 6
    else
        state.enemy_count = 0
        state.single_target = false
        state.small_aoe = false
        state.big_aoe = false
    end

    -- Enhanced soul fragment tracking via buff stacks
    -- Soul Fragments can appear as multiple buff IDs: 203981, 210788, etc.
    state.soul_fragments_active = 0
    for _, buff_id in ipairs(CONFIG.SOUL_FRAGMENT_BUFF_IDS) do
        if me:buff_up(buff_id) then
            local stacks = me:get_buff_stacks(buff_id) or 0
            state.soul_fragments_active = state.soul_fragments_active + stacks
        end
    end
    
    -- Cap soul fragments at 5
    state.soul_fragments_active = math.min(state.soul_fragments_active, 5)
    state.soul_fragments_total = state.soul_fragments_active  -- Simplified: assume all are active
    state.soul_fragments_inactive = 0
    
    -- Talent detection
    talents.spirit_bomb = SPELLS.SPIRIT_BOMB:is_learned()
    talents.fracture = SPELLS.FRACTURE:is_learned()
    talents.fiery_demise = SPELLS.TALENT_FIERY_DEMISE:is_learned()
    talents.soul_sigils = SPELLS.TALENT_SOUL_SIGILS:is_learned()
    -- Soul Sigils has only one rank (395446)
    talents.soul_sigils_rank = talents.soul_sigils and 1 or 0
    talents.student_of_suffering = SPELLS.TALENT_STUDENT_OF_SUFFERING:is_learned()
    talents.fallout = SPELLS.TALENT_FALLOUT:is_learned()
    talents.volatile_flameblood = SPELLS.TALENT_VOLATILE_FLAMEBLOOD:is_learned()
    talents.aura_of_pain = SPELLS.TALENT_AURA_OF_PAIN:is_learned()
    talents.darkglare_boon = SPELLS.TALENT_DARKGLARE_BOON:is_learned()
    talents.flames_of_fury = SPELLS.TALENT_FLAMES_OF_FURY:is_learned()
    talents.cycle_of_binding = SPELLS.TALENT_CYCLE_OF_BINDING:is_learned()
    talents.illuminated_sigils = SPELLS.TALENT_ILLUMINATED_SIGILS:is_learned()
    talents.quickened_sigils = SPELLS.TALENT_QUICKENED_SIGILS:is_learned()
    talents.ascending_flame = SPELLS.TALENT_ASCENDING_FLAME:is_learned()
    talents.down_in_flames = SPELLS.TALENT_DOWN_IN_FLAMES:is_learned()
    talents.unhindered_assault = SPELLS.TALENT_UNHINDERED_ASSAULT:is_learned()
end

---Check if previous GCD was a specific spell
---@param spell_id number
---@return boolean
local function prev_gcd_was(spell_id)
    return state.last_cast_spell_id == spell_id
end

---Get the appropriate Soul Cleave spell (base or empowered)
---@return izi_spell
local function get_soul_cleave_spell()
    -- Base Demonsurge: Soul Cleave becomes Soul Sunder during Metamorphosis with demonsurge buffs
    if state.metamorphosis_up and (state.demonsurge_spirit_burst_up or state.demonsurge_soul_sunder_up) then
        return SPELLS.SOUL_SUNDER
    end
    return SPELLS.SOUL_CLEAVE
end

---Get the appropriate Spirit Bomb spell (base or empowered)
---@return izi_spell
local function get_spirit_bomb_spell()
    -- Base Demonsurge: Spirit Bomb becomes Spirit Burst during Metamorphosis with demonsurge buffs
    if state.metamorphosis_up and state.demonsurge_spirit_burst_up then
        return SPELLS.SPIRIT_BURST
    end
    return SPELLS.SPIRIT_BOMB
end

---Get the appropriate Fel Devastation spell (base or empowered)
---@return izi_spell
local function get_fel_devastation_spell()
    -- Demonic Intensity Capstone: Fel Devastation becomes Fel Desolation on hardcast Metamorphosis
    if state.demonsurge_hardcast_up then
        return SPELLS.FEL_DESOLATION
    end
    return SPELLS.FEL_DEVASTATION
end

---Get the appropriate Immolation Aura spell (base or empowered)
---@return izi_spell
local function get_immolation_aura_spell()
    -- Demonic Intensity Capstone: Immolation Aura becomes Consuming Fire on hardcast Metamorphosis
    if state.demonsurge_hardcast_up then
        return SPELLS.CONSUMING_FIRE
    end
    return SPELLS.IMMOLATION_AURA
end

---Get the appropriate Sigil of Flame spell (base or empowered)
---@return izi_spell
local function get_sigil_of_flame_spell()
    -- Demonic Intensity Capstone: Sigil of Flame becomes Sigil of Doom on hardcast Metamorphosis
    if state.demonsurge_hardcast_up then
        return SPELLS.SIGIL_OF_DOOM
    end
    return SPELLS.SIGIL_OF_FLAME
end

---Get the appropriate Throw Glaive spell (base or empowered for Aldrachi Reaver)
---Note: Casting THROW_GLAIVE automatically uses empowered version when reavers_glaive_up buff is active
---@return izi_spell
local function get_throw_glaive_spell()
    -- Always return THROW_GLAIVE - casting it will automatically use empowered version when buff is active
    return SPELLS.THROW_GLAIVE
end

---Get number of spawnable soul fragments
---@return number
local function get_num_spawnable_souls()
    local num = 0
    
    -- Talent: Soul Sigils
    if talents.soul_sigils and state.sigil_of_flame_cooldown <= 0 then
        num = math.max(num, 1)
    end
    
    -- Talent: Fracture
    if talents.fracture then
        if state.fracture_charges_fractional >= 1 then
            if state.metamorphosis_up then
                num = math.max(num, 3)
            else
                num = math.max(num, 2)
            end
        end
    end
    
    -- Soul Carver
    if SPELLS.SOUL_CARVER:is_learned() then
        if state.soul_carver_cooldown > (state.soul_carver_duration - 3) then
            num = num + 1
        end
    end
    
    return num
end

---Calculate all Felscarred rotation variables
---@param me game_object
---@param target game_object
local function calculate_felscarred_variables(me, target)
    -- Reset num_spawnable_souls
    state.num_spawnable_souls = 0
    if talents.soul_sigils and state.sigil_of_flame_cooldown <= 0 then
        state.num_spawnable_souls = math.max(state.num_spawnable_souls, 1)
    end
    if talents.fracture and state.fracture_charges_fractional >= 1 then
        if state.metamorphosis_up then
            state.num_spawnable_souls = math.max(state.num_spawnable_souls, 3)
        else
            state.num_spawnable_souls = math.max(state.num_spawnable_souls, 2)
        end
    end
    if SPELLS.SOUL_CARVER:is_learned() and state.soul_carver_cooldown > (state.soul_carver_duration - 3) then
        state.num_spawnable_souls = state.num_spawnable_souls + 1
    end
    
    -- crit_pct calculation
    state.crit_pct = 0
    if state.sigil_of_flame_ticking and talents.volatile_flameblood then
        -- Simplified: would need actual crit_pct from debuff
        -- state.crit_pct = (sigil_of_flame_crit_pct + (talents.aura_of_pain * 6)) % 100
        state.crit_pct = 0  -- Placeholder
    end
    
    -- fel_dev_sequence_time calculation
    state.fel_dev_sequence_time = 2 + (2 * state.gcd_max)
    if talents.fiery_demise and state.fiery_brand_cooldown <= 0 then
        state.fel_dev_sequence_time = state.fel_dev_sequence_time + state.gcd_max
    end
    if state.sigil_of_flame_cooldown <= 0 or state.sigil_of_flame_cooldown < state.fel_dev_sequence_time then
        state.fel_dev_sequence_time = state.fel_dev_sequence_time + state.gcd_max
    end
    if state.immolation_aura_up or state.immolation_aura_remains < state.fel_dev_sequence_time then
        state.fel_dev_sequence_time = state.fel_dev_sequence_time + state.gcd_max
    end
    
    -- fel_dev_passive_fury_gen calculation
    state.fel_dev_passive_fury_gen = 0
    
    -- Student of Suffering passive fury
    if talents.student_of_suffering then
        if state.student_of_suffering_remains > 1 or prev_gcd_was(SPELLS.SIGIL_OF_FLAME:id()) then
            local student_remains_in_sequence = math.min(state.student_of_suffering_remains, state.fel_dev_sequence_time)
            state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + (2.5 * math.floor(student_remains_in_sequence))
        end
    end
    
    -- Sigil of Flame fury gen
    if state.sigil_of_flame_cooldown < state.fel_dev_sequence_time then
        local enemies_in_sigil_range = state.enemy_count  -- Simplified
        state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + 30
        if talents.flames_of_fury then
            state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + (2 * enemies_in_sigil_range)
        end
    end
    
    -- Immolation Aura fury gen
    local immolation_aura_cooldown = SPELLS.IMMOLATION_AURA:cooldown_remains() or 0
    if immolation_aura_cooldown < state.fel_dev_sequence_time then
        state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + 8
    end
    if state.immolation_aura_remains > 1 then
        local immolation_remains_in_sequence = math.min(state.immolation_aura_remains, state.fel_dev_sequence_time)
        state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + (2 * math.floor(immolation_remains_in_sequence))
        
        -- Volatile Flameblood fury gen
        if talents.volatile_flameblood then
            state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + (7.5 * state.crit_pct * math.floor(immolation_remains_in_sequence))
        end
    end
    
    -- Darkglare Boon fury gen
    if talents.darkglare_boon then
        state.fel_dev_passive_fury_gen = state.fel_dev_passive_fury_gen + 22
    end
    
    -- Spirit Bomb thresholds
    local base_threshold = (state.single_target and 5 or 0) + (state.small_aoe and 5 or 0) + (state.big_aoe and 4 or 0)
    state.spbomb_threshold = base_threshold
    if talents.fiery_demise and state.fiery_brand_ticking then
        state.spbomb_threshold = base_threshold  -- Same value in simc
    end
    
    state.spburst_threshold = state.spbomb_threshold  -- Same calculation
    
    -- can_spbomb checks
    state.can_spbomb = false
    state.can_spbomb_soon = false
    state.can_spbomb_one_gcd = false
    if talents.spirit_bomb then
        state.can_spbomb = state.soul_fragments_active >= state.spbomb_threshold
        state.can_spbomb_soon = state.soul_fragments_total >= state.spbomb_threshold
        state.can_spbomb_one_gcd = (state.soul_fragments_total + state.num_spawnable_souls) >= state.spbomb_threshold
    end
    
    -- can_spburst checks
    state.can_spburst = false
    state.can_spburst_soon = false
    state.can_spburst_one_gcd = false
    if talents.spirit_bomb then
        state.can_spburst = state.soul_fragments_active >= state.spburst_threshold
        state.can_spburst_soon = state.soul_fragments_total >= state.spburst_threshold
        state.can_spburst_one_gcd = (state.soul_fragments_total + state.num_spawnable_souls) >= state.spburst_threshold
    end
    
    -- meta_prep_time calculation
    state.meta_prep_time = 0
    if talents.fiery_demise and state.fiery_brand_cooldown <= 0 then
        state.meta_prep_time = state.meta_prep_time + SPELLS.FIERY_BRAND:cast_time()
    end
    state.meta_prep_time = state.meta_prep_time + (SPELLS.SIGIL_OF_FLAME:cast_time() * state.sigil_of_flame_charges)
    
    -- dont_soul_cleave calculation
    state.dont_soul_cleave = false
    if state.metamorphosis_up and state.demonsurge_hardcast_up then
        state.dont_soul_cleave = state.demonsurge_spirit_burst_up or 
                          (state.metamorphosis_remains < (state.gcd_max * 2) and 
                           (not ((state.fury + state.fel_dev_passive_fury_gen) >= 120) or 
                            not (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4)))
    else
        state.dont_soul_cleave = state.fel_devastation_cooldown < (state.gcd_max * 3) and
                          (not ((state.fury + state.fel_dev_passive_fury_gen) >= 120) or
                           not (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4))
    end
    
    -- fiery_brand_back_before_meta calculation
    if talents.down_in_flames then
        state.fiery_brand_back_before_meta = (state.fiery_brand_charges >= state.fiery_brand_max_charges) or
                                       (state.fiery_brand_charges_fractional >= 1 and 
                                        state.fiery_brand_full_recharge_time <= (state.gcd + SPELLS.FIERY_BRAND:cast_time())) or
                                       (state.fiery_brand_charges_fractional >= 1 and
                                        ((1 - (state.fiery_brand_charges_fractional - 1)) * state.fiery_brand_duration) <= state.metamorphosis_cooldown)
    else
        state.fiery_brand_back_before_meta = state.fiery_brand_duration <= state.metamorphosis_cooldown
    end
    
    -- hold_sof_for_meta calculation
    if talents.illuminated_sigils then
        state.hold_sof_for_meta = (state.sigil_of_flame_charges_fractional >= 1 and
                            ((1 - (state.sigil_of_flame_charges_fractional - 1)) * state.sigil_of_flame_duration) > state.metamorphosis_cooldown)
    else
        state.hold_sof_for_meta = state.sigil_of_flame_duration > state.metamorphosis_cooldown
    end
    
    -- hold_sof_for_fel_dev calculation
    if talents.illuminated_sigils then
        state.hold_sof_for_fel_dev = (state.sigil_of_flame_charges_fractional >= 1 and
                               ((1 - (state.sigil_of_flame_charges_fractional - 1)) * state.sigil_of_flame_duration) > state.fel_devastation_cooldown)
    else
        state.hold_sof_for_fel_dev = state.sigil_of_flame_duration > state.fel_devastation_cooldown
    end
    
    -- hold_sof_for_student calculation
    state.hold_sof_for_student = false
    if talents.student_of_suffering then
        local quickened_bonus = talents.quickened_sigils and 1 or 0
        state.hold_sof_for_student = prev_gcd_was(SPELLS.SIGIL_OF_FLAME:id()) or
                              (state.student_of_suffering_remains > (4 - quickened_bonus))
    end
    
    -- hold_sof_for_dot calculation
    state.hold_sof_for_dot = false
    if talents.ascending_flame then
        state.hold_sof_for_dot = false  -- Don't hold with Ascending Flame
    else
        local quickened_bonus = talents.quickened_sigils and 1 or 0
        state.hold_sof_for_dot = prev_gcd_was(SPELLS.SIGIL_OF_FLAME:id()) or
                           (state.sigil_of_flame_remains > (4 - quickened_bonus))
    end
    
    -- hold_sof_for_precombat calculation
    local quickened_bonus = talents.quickened_sigils and 1 or 0
    state.hold_sof_for_precombat = talents.illuminated_sigils and (state.time_in_combat < (2 - quickened_bonus))
end

---Check if target TTD is valid for cooldown usage
---@param target game_object
---@return boolean valid
local function is_ttd_valid_for_cooldown(target)
    if not menu.USE_TTD_OPTIMIZATION:get_state() then
        return true
    end

    local ttd = target:time_to_die()
    local threshold = menu.TTD_COOLDOWN_THRESHOLD:get()
    return ttd > threshold
end

---Check if we have a talent
---@param talent_spell izi_spell
---@return boolean
local function has_talent(talent_spell)
    return talent_spell:is_learned()
end

---Detect hero tree (Aldrachi Reaver vs Felscarred)
---@return string "ar"|"fs"|nil
local function get_hero_tree()
    local hero_tree_setting = menu.HERO_TREE:get()
    
    -- 0 = Auto Detect, 1 = Aldrachi Reaver, 2 = Felscarred
    if hero_tree_setting == 1 then
        return "ar"
    elseif hero_tree_setting == 2 then
        return "fs"
    end
    
    -- Auto-detect: Check for Aldrachi Reaver talent (442290) - PRIMARY METHOD
    if SPELLS.TALENT_ALDRACHI_REAVER:is_learned() then
        return "ar"
    end
    
    -- Fallback: Check for Reaver's Glaive spell (442294) - secondary detection
    if SPELLS.REAVERS_GLAIVE:is_learned() then
        return "ar"
    end
    
    -- Default to Felscarred if not detected
    return "fs"
end

---Update last cast spell ID
---@param spell_id number
local function update_last_cast(spell_id)
    state.last_cast_spell_id = spell_id
end

---Check if can spirit bomb
---@param threshold number
---@return boolean
local function can_spirit_bomb(threshold)
    return state.soul_fragments_active >= threshold
end

---Check if can spirit bomb soon
---@param threshold number
---@return boolean
local function can_spirit_bomb_soon(threshold)
    return state.soul_fragments_total >= threshold
end

---Check if can spirit bomb in one GCD
---@param threshold number
---@return boolean
local function can_spirit_bomb_one_gcd(threshold)
    local num_spawnable = get_num_spawnable_souls()
    return (state.soul_fragments_total + num_spawnable) >= threshold
end

-- ============================================================================
-- QOL MODULES
-- ============================================================================

local legion_esp = require("modules/qol/legion_remix_esp")
local anti_afk_module = require("modules/qol/anti_afk")
local auto_loot_module = require("modules/qol/auto_loot")
local health_potion_module = require("modules/qol/health_potion")
local legion_remix_module = require("modules/qol/legion_remix")

-- ============================================================================
-- UTILITY FUNCTIONS
-- ============================================================================

---Check if player is snared or rooted
---@param me game_object
---@return boolean
local function check_snare_or_root(me)
    -- Check if rooted (500ms minimum duration)
    local is_rooted, _, _ = me:is_rooted(500)
    if is_rooted then
        return true
    end
    
    -- Check if slowed (30% threshold, 2s minimum duration)
    local is_slowed, _, _ = me:is_slowed(0.30, 2000)
    if is_slowed then
        return true
    end
    
    return false
end

---Handle Infernal Strike return after Vengeful Retreat
---@param me game_object
---@return boolean success
local function handle_vengeful_retreat_return(me)
    -- Check if we need to return
    if not state.vengeful_retreat_pending_return then
        return false
    end
    
    -- Check if we have a saved position
    if not state.vengeful_retreat_position then
        -- Reset state if position is missing
        state.vengeful_retreat_pending_return = false
        return false
    end
    
    -- Check if enough time has passed (ping + small buffer)
    local time_since_cast = izi.now_game_time_ms() - state.vengeful_retreat_cast_time
    local delay_required = state.ping_ms + 50  -- 50ms buffer
    if time_since_cast < delay_required then
        return false
    end
    
    -- Check if Infernal Strike is available (can use reserved charge)
    if not SPELLS.INFERNAL_STRIKE:cooldown_up() then
        return false
    end
    
    -- Check if Infernal Strike has at least 1 charge available (reserved charge can be used)
    local infernal_charges = SPELLS.INFERNAL_STRIKE:charges()
    if infernal_charges < 1 then
        return false
    end
    
    -- Cast Infernal Strike to return position
    if SPELLS.INFERNAL_STRIKE:cast_safe(me, "Infernal Strike Return", {
        cast_pos = state.vengeful_retreat_position,
        skip_gcd = true,
    }) then
        update_last_cast(SPELLS.INFERNAL_STRIKE:id())
        -- Reset state after successful return
        state.vengeful_retreat_pending_return = false
        state.vengeful_retreat_position = nil
        state.vengeful_retreat_cast_time = 0
        return true
    end
    
    return false
end

---Cast Vengeful Retreat to remove snares/roots, then return with Infernal Strike
---@param me game_object
---@return boolean success
local function cast_vengeful_retreat_for_snare(me)
    -- Check if we have snares/roots
    if not check_snare_or_root(me) then
        return false
    end
    
    -- Check if Vengeful Retreat is off cooldown
    if not SPELLS.VENGEFUL_RETREAT:cooldown_up() then
        return false
    end
    
    -- Don't cast if we're already pending a return
    if state.vengeful_retreat_pending_return then
        return false
    end
    
    -- Save current position before casting
    local current_pos = me:get_position()
    if not current_pos then
        return false
    end
    
    -- Cast Vengeful Retreat
    if SPELLS.VENGEFUL_RETREAT:cast_safe(me, "Vengeful Retreat (Remove Snare)") then
        update_last_cast(SPELLS.VENGEFUL_RETREAT:id())
        -- Set up return tracking
        state.vengeful_retreat_position = current_pos
        state.vengeful_retreat_pending_return = true
        state.vengeful_retreat_cast_time = izi.now_game_time_ms()
        return true
    end
    
    return false
end

---Check if we're in the sigil interrupt block period
---Sigils have a 2s activation period (1s with Quickened Sigils talent), so we wait activation_time + ping before using backup interrupts
---@return boolean
local function is_sigil_interrupt_blocked()
    if state.sigil_interrupt_last_cast_time == 0 then
        return false
    end
    
    local time_since_sigil_interrupt = izi.now_game_time_ms() - state.sigil_interrupt_last_cast_time
    -- Quickened Sigils talent (209281) reduces activation time from 2s to 1s
    local activation_delay = talents.quickened_sigils and 1000 or 2000
    local block_duration = activation_delay + state.ping_ms
    return time_since_sigil_interrupt < block_duration
end

---Check if player is in a dungeon
---@param me game_object
---@return boolean
local function is_in_dungeon(me)
    if not me then return false end
    
    -- Check instance type
    local instance_type = core.get_instance_type()
    if instance_type == "party" then
        return true
    end
    
    -- Check if we have party members (dungeon indicator)
    local party_members = me:get_party_members_in_range(100)
    if #party_members > 0 then
        return true
    end
    
    return false
end

---Check if enemies are spread out (not in tight pack)
---@param me game_object
---@param enemies game_objects_table
---@return boolean
local function are_enemies_spread_out(me, enemies)
    if not me or not enemies or #enemies < 3 then
        return false
    end
    
    -- Check average distance between enemies
    local total_distance = 0
    local count = 0
    
    for i = 1, #enemies do
        for j = i + 1, #enemies do
            local dist = enemies[i]:distance_to(enemies[j])
            total_distance = total_distance + dist
            count = count + 1
        end
    end
    
    if count == 0 then return false end
    
    local avg_distance = total_distance / count
    -- Consider spread out if average distance > 8 meters
    return avg_distance > 8
end

---Handle interrupt logic with Sigil of Misery/Silence priority
---@param me game_object
---@param target game_object
---@return boolean success
local function handle_interrupts(me, target)
    if not menu.AUTO_INTERRUPT:get_state() then
        return false
    end
    
    if not target or not target:is_valid() or not target:is_alive() then
        return false
    end
    
    -- Check if target is casting
    if not target:is_casting() then
        return false
    end
    
    local cast_remaining = target:get_cast_remaining_sec()
    if cast_remaining <= 0.3 or cast_remaining >= 2.0 then
        return false
    end
    
    -- Priority 1: Sigil of Misery (only for enemy casts)
    if SPELLS.SIGIL_OF_MISERY:is_learned() and SPELLS.SIGIL_OF_MISERY:cooldown_up() then
        if SPELLS.SIGIL_OF_MISERY:cast_safe(target, "Sigil of Misery (Interrupt)") then
            update_last_cast(SPELLS.SIGIL_OF_MISERY:id())
            state.sigil_interrupt_last_cast_time = izi.now_game_time_ms()
            return true
        end
    end
    
    -- Priority 2: Sigil of Silence (only for enemy casts)
    if SPELLS.SIGIL_OF_SILENCE:is_learned() and SPELLS.SIGIL_OF_SILENCE:cooldown_up() then
        if SPELLS.SIGIL_OF_SILENCE:cast_safe(target, "Sigil of Silence (Interrupt)") then
            update_last_cast(SPELLS.SIGIL_OF_SILENCE:id())
            state.sigil_interrupt_last_cast_time = izi.now_game_time_ms()
            return true
        end
    end
    
    -- Priority 3: Disrupt (only if not blocked by sigil interrupt)
    if not is_sigil_interrupt_blocked() then
        if SPELLS.DISRUPT:cast_safe(target, "Interrupt") then
            update_last_cast(SPELLS.DISRUPT:id())
            return true
        end
    end
    
    -- Priority 4: Chaos Nova (only if not blocked by sigil interrupt)
    if not is_sigil_interrupt_blocked() then
        if SPELLS.CHAOS_NOVA:is_learned() and SPELLS.CHAOS_NOVA:cooldown_up() then
            if SPELLS.CHAOS_NOVA:cast_safe(target, "Chaos Nova (Interrupt)") then
                update_last_cast(SPELLS.CHAOS_NOVA:id())
                return true
            end
        end
    end
    
    return false
end

---Handle Sigil of Chains for grouping spread out mobs
---@param me game_object
---@param target game_object
---@return boolean success
local function handle_sigil_of_chains(me, target)
    if not SPELLS.SIGIL_OF_CHAINS:is_learned() then
        return false
    end
    
    if not SPELLS.SIGIL_OF_CHAINS:cooldown_up() then
        return false
    end
    
    if not target or not target:is_valid() or not target:is_alive() then
        return false
    end
    
    -- Need 3+ enemies
    if state.enemy_count < 3 then
        return false
    end
    
    -- Get enemies in range
    local enemies = target:get_enemies_in_splash_range(CONFIG.AOE_SPLASH_RADIUS)
    if not enemies or #enemies < 3 then
        return false
    end
    
    -- Check if enemies are spread out
    if not are_enemies_spread_out(me, enemies) then
        return false
    end
    
    -- Cast Sigil of Chains on target
    if SPELLS.SIGIL_OF_CHAINS:cast_safe(target, "Sigil of Chains (Group Mobs)") then
        update_last_cast(SPELLS.SIGIL_OF_CHAINS:id())
        return true
    end
    
    return false
end

---Handles utility actions (QoL modules, interrupts, defensives)
---@param me game_object
---@param target game_object|nil
---@return boolean success
local function utility(me, target)
    -- Vengeful Retreat return handler (must be first)
    if handle_vengeful_retreat_return(me) then
        return true
    end
    
    -- Vengeful Retreat for snare removal
    if cast_vengeful_retreat_for_snare(me) then
        return true
    end
    
    -- QoL modules
    if not me:affecting_combat() then
        auto_loot_module.update(me, menu)
    end
    
    anti_afk_module.update(me, menu)
    health_potion_module.update(me, menu)
    
    if target and target:is_valid() and target:is_alive() then
        legion_remix_module:Execute(me, target, menu)
    end
    
    -- Sigil of Chains (for grouping spread out mobs)
    if target and target:is_valid() and target:is_alive() then
        if handle_sigil_of_chains(me, target) then
            return true
        end
    end
    
    -- Interrupt logic (with Sigil of Misery/Silence priority)
    if target and target:is_valid() and target:is_alive() then
        if handle_interrupts(me, target) then
            return true
        end
    end
    
    return false
end

-- ============================================================================
-- DEFENSIVE FUNCTIONS
-- ============================================================================

---Maintain Demon Spikes (priority defensive)
---@param me game_object
---@param target game_object|nil
---@return boolean success
local function maintain_demon_spikes(me, target)
    if not menu.DEMON_SPIKES_CHECK:get_state() then
        return false
    end

    if not me:affecting_combat() then
        return false
    end

    -- Use Demon Spikes if not active
    if not state.demon_spikes_up then
        if SPELLS.DEMON_SPIKES:cast_safe(me, "Demon Spikes", {
            skip_gcd = true,
        }) then
            update_last_cast(SPELLS.DEMON_SPIKES:id())
            return true
        end
    end

    return false
end

-- ============================================================================
-- FELSCARRED ACTION LISTS
-- ============================================================================

---Fel Devastation action list (during Fel Devastation window)
---@param me game_object
---@param target game_object
---@return boolean success
local function fel_dev_action_list(me, target)
    -- Spirit Bomb if demonsurge_spirit_burst up
    if state.demonsurge_spirit_burst_up and (state.can_spburst or state.soul_fragments_active >= 4 or state.metamorphosis_remains < (state.gcd_max * 2)) then
        if talents.spirit_bomb and SPELLS.SPIRIT_BOMB:cast_safe(target, "Fel Dev Spirit Bomb") then
            update_last_cast(SPELLS.SPIRIT_BOMB:id())
            return true
        end
    end
    
    -- Soul Cleave if demonsurge_soul_sunder up
    if state.demonsurge_soul_sunder_up and (not state.demonsurge_spirit_burst_up or state.metamorphosis_remains < (state.gcd_max * 2)) then
        if SPELLS.SOUL_CLEAVE:cast_safe(target, "Fel Dev Soul Cleave") then
            update_last_cast(SPELLS.SOUL_CLEAVE:id())
            return true
        end
    end
    
    -- Sigil of Spite if low fragments and spirit burst up
    if (not talents.cycle_of_binding or state.sigil_of_spite_duration < (state.metamorphosis_cooldown + 18)) and
       state.soul_fragments_total <= 2 and state.demonsurge_spirit_burst_up then
        if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Fel Dev Sigil of Spite") then
                update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
                return true
            end
        end
    end
    
    -- Soul Carver if low fragments and spirit burst up
    if state.soul_fragments_total <= 2 and not prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id()) and state.demonsurge_spirit_burst_up then
        if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SOUL_CARVER:cast_safe(target, "Fel Dev Soul Carver") then
                update_last_cast(SPELLS.SOUL_CARVER:id())
                return true
            end
        end
    end
    
    -- Shear/Fracture if low fragments and spirit burst up
    if talents.fracture and state.soul_fragments_total <= 2 and state.demonsurge_spirit_burst_up then
        if SPELLS.FRACTURE:cast_safe(target, "Fel Dev Fracture") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Felblade if demonsurge buffs up
    if (state.demonsurge_spirit_burst_up or state.demonsurge_soul_sunder_up) and SPELLS.FELBLADE:cast_safe(target, "Fel Dev Felblade") then
        update_last_cast(SPELLS.FELBLADE:id())
        return true
    end
    
    -- Shear/Fracture if demonsurge buffs up
    if talents.fracture and (state.demonsurge_spirit_burst_up or state.demonsurge_soul_sunder_up) then
        if SPELLS.FRACTURE:cast_safe(target, "Fel Dev Fracture") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    return false
end

---Fel Devastation Preparation action list
---@param me game_object
---@param target game_object
---@return boolean success
local function fel_dev_prep_action_list(me, target)
    -- Note: Reaver's Glaive removed from fel_dev_prep - only used in AR rotation and as filler
    
    -- Sigil of Flame (use empowered version if available)
    -- Only cast if debuff is not present (check both base and empowered versions)
    if not state.hold_sof_for_precombat and not state.hold_sof_for_student and not state.hold_sof_for_dot then
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Fel Dev Prep Sigil of Flame") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    -- Fiery Brand prep
    if talents.fiery_demise and ((state.fury + state.fel_dev_passive_fury_gen) >= 120) and
       (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) and
       not state.fiery_brand_ticking and
       ((state.metamorphosis_cooldown < (SPELLS.FIERY_BRAND:cast_time() + get_fel_devastation_spell():cast_time() + (state.gcd_max * 2))) or
        state.fiery_brand_back_before_meta) then
        if menu.FIERY_BRAND_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.FIERY_BRAND:cast_safe(target, "Fel Dev Prep Fiery Brand") then
                update_last_cast(SPELLS.FIERY_BRAND:id())
                return true
            end
        end
    end
    
    -- Fel Devastation (use empowered version if available)
    if ((state.fury + state.fel_dev_passive_fury_gen) >= 120) and
       (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) then
        if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
            local fel_dev_spell = get_fel_devastation_spell()
            if fel_dev_spell:cast_safe(me, "Fel Devastation", {
                skip_gcd = true,
            }) then
                update_last_cast(fel_dev_spell:id())
                return true
            end
        end
    end
    
    -- Sigil of Spite prep
    if (not talents.cycle_of_binding or state.sigil_of_spite_duration < (state.metamorphosis_cooldown + 18)) and
       (state.soul_fragments_total <= 1 or
        (not (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) and
         (not talents.fracture or state.fracture_charges_fractional < 1))) then
        if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Fel Dev Prep Sigil of Spite") then
                update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
                return true
            end
        end
    end
    
    -- Soul Carver prep
    if (not talents.cycle_of_binding or state.metamorphosis_cooldown > 20) and
       (state.soul_fragments_total <= 1 or
        (not (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) and
         (not talents.fracture or state.fracture_charges_fractional < 1))) and
       not prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id()) and
       not prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id()) then  -- Checking prev_gcd_was(2) as well
        if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SOUL_CARVER:cast_safe(target, "Fel Dev Prep Soul Carver") then
                update_last_cast(SPELLS.SOUL_CARVER:id())
                return true
            end
        end
    end
    
    -- Felblade if not enough fury
    if not ((state.fury + state.fel_dev_passive_fury_gen) >= 120) and
       (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) then
        if SPELLS.FELBLADE:cast_safe(target, "Fel Dev Prep Felblade") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Shear/Fracture if not enough fury or fragments
    if talents.fracture and
       (not (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) or
        not ((state.fury + state.fel_dev_passive_fury_gen) >= 120)) then
        if SPELLS.FRACTURE:cast_safe(target, "Fel Dev Prep Fracture") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Felblade filler
    if SPELLS.FELBLADE:cast_safe(target, "Fel Dev Prep Felblade Filler") then
        update_last_cast(SPELLS.FELBLADE:id())
        return true
    end
    
    -- Shear/Fracture filler
    if talents.fracture and SPELLS.FRACTURE:cast_safe(target, "Fel Dev Prep Fracture Filler") then
        update_last_cast(SPELLS.FRACTURE:id())
        return true
    end
    
    -- Wait logic (simplified - just cast Fel Devastation when ready)
    if ((state.fury + state.fel_dev_passive_fury_gen) >= 120) and
       (state.can_spburst or state.can_spburst_soon or state.soul_fragments_total >= 4) then
        if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
            local fel_dev_spell = get_fel_devastation_spell()
            if fel_dev_spell:cast_safe(me, "Fel Devastation Final", {
                skip_gcd = true,
            }) then
                update_last_cast(fel_dev_spell:id())
                return true
            end
        end
    end
    
    -- Soul Cleave if way overcap (use empowered version if available)
    if ((state.fury + state.fel_dev_passive_fury_gen) >= 150) then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Fel Dev Prep Soul Cleave Overcap") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Note: Throw Glaive removed from fel_dev_prep - only used as filler in main rotations
    
    return false
end

---Metamorphosis action list (during Metamorphosis window)
---@param me game_object
---@param target game_object
---@return boolean success
local function metamorphosis_action_list(me, target)
    -- Fel Devastation if low remaining time (use empowered version if available)
    if state.metamorphosis_remains < (state.gcd_max * 3) then
        if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
            local fel_dev_spell = get_fel_devastation_spell()
            if fel_dev_spell:cast_safe(me, "Meta Fel Devastation", {
                skip_gcd = true,
            }) then
                update_last_cast(fel_dev_spell:id())
                return true
            end
        end
    end
    
    -- Felblade if low fury and low remaining time
    if state.fury < 50 and state.metamorphosis_remains < (state.gcd_max * 3) and state.fel_devastation_cooldown <= 0 then
        if SPELLS.FELBLADE:cast_safe(target, "Meta Felblade Low Fury") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Shear/Fracture if low fury and low remaining time
    if talents.fracture and state.fury < 50 and state.felblade_cooldown > 0 and
       state.metamorphosis_remains < (state.gcd_max * 3) and state.fel_devastation_cooldown <= 0 then
        if SPELLS.FRACTURE:cast_safe(target, "Meta Fracture Low Fury") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Sigil of Flame if illuminated sigils and cycle of binding (use empowered version if available)
    -- Only cast if debuff is not present (check both base and empowered versions)
    if talents.illuminated_sigils and talents.cycle_of_binding and state.sigil_of_flame_charges >= state.sigil_of_flame_max_charges then
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Meta Sigil of Flame Max Charges") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    -- Immolation Aura removed from combat rotation (only out of combat in dungeons)
    -- Handled in precombat function instead
    
    -- Sigil of Flame maintenance (use empowered version if available)
    if not talents.student_of_suffering then
        if talents.ascending_flame or
           (not talents.ascending_flame and not prev_gcd_was(SPELLS.SIGIL_OF_FLAME:id()) and
            state.sigil_of_doom_remains < (4 - talents.quickened_sigils)) then
            -- Only cast if debuff is not present (check both base and empowered versions)
            if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
                local sigil_spell = get_sigil_of_flame_spell()
                if sigil_spell:cast_safe(target, "Meta Sigil of Flame") then
                    update_last_cast(sigil_spell:id())
                    return true
                end
            end
        end
    end
    
    if talents.student_of_suffering and
       not prev_gcd_was(SPELLS.SIGIL_OF_FLAME:id()) and
       state.student_of_suffering_remains < (4 - talents.quickened_sigils) then
        -- Only cast if debuff is not present (check both base and empowered versions)
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Meta Sigil of Flame Student") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    if state.metamorphosis_remains < ((2 - talents.quickened_sigils) + (state.sigil_of_flame_charges * state.gcd_max)) then
        -- Only cast if debuff is not present (check both base and empowered versions)
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Meta Sigil of Flame Expiring") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    -- Fel Devastation if low fragments (use empowered version if available)
    if state.soul_fragments_active <= 3 and (state.soul_fragments_inactive >= 2 or prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id())) then
        if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
            local fel_dev_spell = get_fel_devastation_spell()
            if fel_dev_spell:cast_safe(me, "Meta Fel Devastation Low Fragments", {
                skip_gcd = true,
            }) then
                update_last_cast(fel_dev_spell:id())
                return true
            end
        end
    end
    
    -- Felblade prep for upcoming spells
    if ((state.sigil_of_spite_cooldown < SPELLS.FELBLADE:cast_time() or
         state.soul_carver_cooldown < SPELLS.FELBLADE:cast_time()) and
        state.fel_devastation_cooldown < (SPELLS.FELBLADE:cast_time() + state.gcd_max) and
        state.fury < 50) then
        if SPELLS.FELBLADE:cast_safe(target, "Meta Felblade Prep") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Soul Carver
    if (not talents.spirit_bomb or (state.single_target and not state.demonsurge_spirit_burst_up)) or
       ((state.soul_fragments_total + 3) <= 6 and state.fury >= 40 and not prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id())) then
        if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SOUL_CARVER:cast_safe(target, "Meta Soul Carver") then
                update_last_cast(SPELLS.SOUL_CARVER:id())
                return true
            end
        end
    end
    
    -- Sigil of Spite
    if not talents.spirit_bomb or
       (state.fury >= 80 and (state.can_spburst or state.can_spburst_soon)) or
       (state.soul_fragments_total <= (2 - talents.soul_sigils_rank)) then
        if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Meta Sigil of Spite") then
                update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
                return true
            end
        end
    end
    
    -- Spirit Bomb if demonsurge_spirit_burst up (use empowered version)
    if state.can_spburst and state.demonsurge_spirit_burst_up then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Meta Spirit Bomb") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    -- Fel Devastation (use empowered version if available)
    if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
        local fel_dev_spell = get_fel_devastation_spell()
        if fel_dev_spell:cast_safe(me, "Meta Fel Devastation", {
            skip_gcd = true,
        }) then
            update_last_cast(fel_dev_spell:id())
            return true
        end
    end
    
    -- The Hunt
    if menu.THE_HUNT_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.THE_HUNT:cast_safe(target, "Meta The Hunt") then
            update_last_cast(SPELLS.THE_HUNT:id())
            return true
        end
    end
    
    -- Soul Cleave if demonsurge_soul_sunder up (use empowered version)
    if state.demonsurge_soul_sunder_up and not state.demonsurge_spirit_burst_up and not state.can_spburst_one_gcd then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Meta Soul Cleave") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Spirit Bomb with conditions (use empowered version if available)
    if state.can_spburst and
       ((talents.fiery_demise and state.fiery_brand_ticking) or state.big_aoe) and
       state.metamorphosis_remains > (state.gcd_max * 2) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Meta Spirit Bomb Conditional") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    -- Felblade if low fury and spirit bomb window
    if state.fury < 40 and (state.can_spburst or state.can_spburst_soon) and
       (state.demonsurge_spirit_burst_up or (talents.fiery_demise and state.fiery_brand_ticking) or state.big_aoe) then
        if SPELLS.FELBLADE:cast_safe(target, "Meta Felblade Spirit Bomb") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Shear/Fracture if low fury and spirit bomb window
    if talents.fracture and state.fury < 40 and
       (state.can_spburst or state.can_spburst_soon or state.can_spburst_one_gcd) and
       (state.demonsurge_spirit_burst_up or (talents.fiery_demise and state.fiery_brand_ticking) or state.big_aoe) then
        if SPELLS.FRACTURE:cast_safe(target, "Meta Fracture Spirit Bomb") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Shear/Fracture for one GCD spirit bomb
    if talents.fracture and state.can_spburst_one_gcd and
       (state.demonsurge_spirit_burst_up or state.big_aoe) and
       not prev_gcd_was(SPELLS.FRACTURE:id()) then
        if SPELLS.FRACTURE:cast_safe(target, "Meta Fracture One GCD") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Soul Cleave single target (use empowered version if available)
    if state.single_target and not state.dont_soul_cleave then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Meta Soul Cleave ST") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Spirit Bomb if sufficient remaining time (use empowered version if available)
    if state.can_spburst and state.metamorphosis_remains > (state.gcd_max * 2) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Meta Spirit Bomb Remaining") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    -- Felblade if fury deficit
    if state.fury_deficit >= 40 then
        if SPELLS.FELBLADE:cast_safe(target, "Meta Felblade Deficit") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Soul Cleave if not holding (use empowered version if available)
    if not state.dont_soul_cleave and not (state.big_aoe and (state.can_spburst or state.can_spburst_soon)) then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Meta Soul Cleave") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Felblade filler
    if SPELLS.FELBLADE:cast_safe(target, "Meta Felblade Filler") then
        update_last_cast(SPELLS.FELBLADE:id())
        return true
    end
    
    -- Shear/Fracture filler
    if talents.fracture and not prev_gcd_was(SPELLS.FRACTURE:id()) then
        if SPELLS.FRACTURE:cast_safe(target, "Meta Fracture Filler") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    return false
end

---Metamorphosis Preparation action list
---@param me game_object
---@param target game_object
---@return boolean success
local function meta_prep_action_list(me, target)
    -- Metamorphosis if sigil charges low
    if state.sigil_of_flame_charges < 1 then
        if menu.METAMORPHOSIS_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.METAMORPHOSIS:cast_safe(me, "Meta Prep Metamorphosis", {
                skip_gcd = true,
            }) then
                update_last_cast(SPELLS.METAMORPHOSIS:id())
                return true
            end
        end
    end
    
    -- Fiery Brand prep
    if talents.fiery_demise and
       ((talents.down_in_flames and state.fiery_brand_charges >= state.fiery_brand_max_charges) or
        not state.fiery_brand_ticking) then
        if menu.FIERY_BRAND_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.FIERY_BRAND:cast_safe(target, "Meta Prep Fiery Brand") then
                update_last_cast(SPELLS.FIERY_BRAND:id())
                return true
            end
        end
    end
    
    -- Sigil of Flame (use empowered version if available)
    local sigil_spell = get_sigil_of_flame_spell()
    if sigil_spell:cast_safe(target, "Meta Prep Sigil of Flame") then
        update_last_cast(sigil_spell:id())
        return true
    end
    
    return false
end

---Execute action list (fight_remains < 20)
---@param me game_object
---@param target game_object
---@return boolean success
local function fs_execute_action_list(me, target)
    -- Metamorphosis
    if menu.METAMORPHOSIS_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.METAMORPHOSIS:cast_safe(me, "Execute Metamorphosis", {
            skip_gcd = true,
        }) then
            update_last_cast(SPELLS.METAMORPHOSIS:id())
            return true
        end
    end
    
    -- The Hunt
    if menu.THE_HUNT_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.THE_HUNT:cast_safe(target, "Execute The Hunt") then
            update_last_cast(SPELLS.THE_HUNT:id())
            return true
        end
    end
    
    -- Sigil of Flame (use empowered version if available)
    local sigil_spell = get_sigil_of_flame_spell()
    if sigil_spell:cast_safe(target, "Execute Sigil of Flame") then
        update_last_cast(sigil_spell:id())
        return true
    end
    
    -- Fiery Brand
    if menu.FIERY_BRAND_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.FIERY_BRAND:cast_safe(target, "Execute Fiery Brand") then
            update_last_cast(SPELLS.FIERY_BRAND:id())
            return true
        end
    end
    
    -- Sigil of Spite
    if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Execute Sigil of Spite") then
            update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
            return true
        end
    end
    
    -- Soul Carver
    if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.SOUL_CARVER:cast_safe(target, "Execute Soul Carver") then
            update_last_cast(SPELLS.SOUL_CARVER:id())
            return true
        end
    end
    
    -- Fel Devastation (use empowered version if available)
    local fel_dev_spell = get_fel_devastation_spell()
    if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if fel_dev_spell:cast_safe(me, "Execute Fel Devastation", {
            skip_gcd = true,
        }) then
            update_last_cast(fel_dev_spell:id())
            return true
        end
    end
    
    return false
end

-- ============================================================================
-- PRECOMBAT
-- ============================================================================

---Precombat actions
---@param me game_object
---@return boolean success
local function precombat(me)
    if not menu.PRECOMBAT_CHECK:get_state() then
        return false
    end
    
    if me:affecting_combat() then
        return false
    end

    -- Arcane Torrent (racial)
    if SPELLS.ARCANE_TORRENT:is_learned() then
        if SPELLS.ARCANE_TORRENT:cast_safe(me, "Precombat Arcane Torrent") then
            update_last_cast(SPELLS.ARCANE_TORRENT:id())
            return true
        end
    end

    -- Sigil of Flame (if hero tree conditions met) - Note: Not empowered in precombat
    local hero_tree = get_hero_tree()
    local should_cast_sigil = false
    
    if hero_tree == "ar" then
        should_cast_sigil = true
    elseif hero_tree == "fs" then
        -- Check for Student of Suffering talent
        should_cast_sigil = talents.student_of_suffering
    end
    
    if should_cast_sigil then
        local target = izi.target()
        if target and target:is_valid() and target:is_alive() then
            -- Precombat: Use base Sigil of Flame (not empowered)
            -- Only cast if debuff is not already present (check both base and empowered versions)
            if not target:debuff_up(DEBUFF_IDS.SIGIL_OF_FLAME) and not target:debuff_up(DEBUFF_IDS.SIGIL_OF_DOOM) then
                if SPELLS.SIGIL_OF_FLAME:cast_safe(target, "Precombat Sigil of Flame") then
                    update_last_cast(SPELLS.SIGIL_OF_FLAME:id())
                    return true
                end
            end
        end
    end

    -- Immolation Aura (only out of combat, in dungeon)
    if not me:affecting_combat() and is_in_dungeon(me) then
        if SPELLS.IMMOLATION_AURA:cast_safe(me, "Precombat Immolation Aura") then
            update_last_cast(SPELLS.IMMOLATION_AURA:id())
            return true
        end
    end

    return false
end

-- ============================================================================
-- ALDRACHI REAVER ROTATION
-- ============================================================================

---Aldrachi Reaver hero tree rotation (aligned with simc APL)
---@param me game_object
---@param target game_object
---@return boolean success
local function aldrachi_reaver_rotation(me, target)
    -- Metamorphosis maintenance (if not up)
    if menu.METAMORPHOSIS_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if not state.metamorphosis_up then
            if SPELLS.METAMORPHOSIS:cast_safe(me, "Metamorphosis", {
                skip_gcd = true,
            }) then
                update_last_cast(SPELLS.METAMORPHOSIS:id())
                return true
            end
        end
    end

    -- Fel Devastation (if !rending_strike.up & !glaive_flurry.up)
    if menu.FEL_DEVASTATION_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if not state.rending_strike_up and not state.glaive_flurry_up then
            if SPELLS.FEL_DEVASTATION:cast_safe(me, "Fel Devastation", {
                skip_gcd = true,
            }) then
                update_last_cast(SPELLS.FEL_DEVASTATION:id())
                return true
            end
        end
    end

    -- Soul Cleave (if !rending_strike.up & glaive_flurry.up)
    if not state.rending_strike_up and state.glaive_flurry_up then
        if SPELLS.SOUL_CLEAVE:cast_safe(target, "Soul Cleave (Glaive Flurry)") then
            update_last_cast(SPELLS.SOUL_CLEAVE:id())
            return true
        end
    end

    -- Shear/Fracture (if glaive_flurry.up)
    if state.glaive_flurry_up then
        if talents.fracture then
            if SPELLS.FRACTURE:cast_safe(target, "Fracture (Glaive Flurry)") then
                update_last_cast(SPELLS.FRACTURE:id())
                return true
            end
        else
            if SPELLS.SHEAR:cast_safe(target, "Shear (Glaive Flurry)") then
                update_last_cast(SPELLS.SHEAR:id())
                return true
            end
        end
    end

    -- Reaver's Glaive (if !rending_strike.up & !glaive_flurry.up)
    -- Cast THROW_GLAIVE when empowered (reavers_glaive_up aura active) - game transforms it automatically
    -- Using multiple fallback methods like Paladin Holy Armaments and Twisted Crusade patterns

    -- DEBUG: Check conditions
    local rg_debug_outer = not state.rending_strike_up and not state.glaive_flurry_up
    local rg_debug_aura = state.reavers_glaive_up
    local rg_debug_aura_raw = me:aura_up(BUFF_IDS.REAVERS_GLAIVE)
    local rg_debug_stacks = state.art_of_the_glaive_stacks

    -- Always log when we have Art of Glaive stacks
    if rg_debug_stacks >= 15 then
        izi.printf("[RG DEBUG] AoG Stacks: %d | Aura Cached: %s | Aura Raw: %s | RS: %s | GF: %s",
            rg_debug_stacks,
            tostring(rg_debug_aura),
            tostring(rg_debug_aura_raw),
            tostring(state.rending_strike_up),
            tostring(state.glaive_flurry_up))
    end

    if rg_debug_outer then
        if rg_debug_aura then
            izi.print("[RG DEBUG] ATTEMPTING CAST - All conditions met!")

            -- Method 1: Try Throw Glaive base spell with cast_safe() (primary method)
            izi.print("[RG DEBUG] Method 1: THROW_GLAIVE:cast_safe()")
            if SPELLS.THROW_GLAIVE:cast_safe(target, "Reaver's Glaive") then
                izi.print("[RG DEBUG] Method 1 SUCCESS!")
                update_last_cast(SPELLS.THROW_GLAIVE:id())
                return true
            end
            izi.print("[RG DEBUG] Method 1 FAILED")

            -- Method 2: Fallback to Reaver's Glaive direct ID with cast_safe()
            izi.print("[RG DEBUG] Method 2: REAVERS_GLAIVE:cast_safe()")
            if SPELLS.REAVERS_GLAIVE:cast_safe(target, "Reaver's Glaive (Fallback ID)") then
                izi.print("[RG DEBUG] Method 2 SUCCESS!")
                update_last_cast(SPELLS.REAVERS_GLAIVE:id())
                return true
            end
            izi.print("[RG DEBUG] Method 2 FAILED")

            -- Method 3: Fallback to cast() without validation (like Twisted Crusade pattern)
            izi.print("[RG DEBUG] Method 3: THROW_GLAIVE:cast()")
            if SPELLS.THROW_GLAIVE:cast(target, "Reaver's Glaive (cast fallback)") then
                izi.print("[RG DEBUG] Method 3 SUCCESS!")
                update_last_cast(SPELLS.THROW_GLAIVE:id())
                return true
            end
            izi.print("[RG DEBUG] Method 3 FAILED")

            -- Method 4: Last resort - direct core.input casting
            izi.print("[RG DEBUG] Method 4: core.input.cast_target_spell()")
            if core.input.cast_target_spell(204157, target) then
                izi.print("[RG DEBUG] Method 4 SUCCESS!")
                update_last_cast(204157)
                return true
            end
            izi.print("[RG DEBUG] Method 4 FAILED - ALL METHODS EXHAUSTED")
        else
            -- Log when outer condition met but aura not detected
            if rg_debug_stacks >= 18 then
                izi.printf("[RG DEBUG] BLOCKED: Aura not detected! AoG: %d | Cached: %s | Raw: %s",
                    rg_debug_stacks, tostring(rg_debug_aura), tostring(rg_debug_aura_raw))
            end
        end
    end

    -- The Hunt (if !reavers_glaive.up & (art_of_the_glaive.stack+soul_fragments.total)<20)
    -- Don't waste The Hunt if Reaver's Glaive is active OR about to proc naturally (predictive tracking)
    if menu.THE_HUNT_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if not state.reavers_glaive_up and not state.reavers_glaive_ready_soon then
            if is_ttd_valid_for_cooldown(target) then
                if SPELLS.THE_HUNT:cast_safe(target, "The Hunt") then
                    update_last_cast(SPELLS.THE_HUNT:id())
                    return true
                end
            end
        end
    end

    -- Fiery Brand (if talent.fiery_demise & !dot.fiery_brand.ticking)
    if menu.FIERY_BRAND_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if talents.fiery_demise and not state.fiery_brand_ticking then
            if is_ttd_valid_for_cooldown(target) then
                if SPELLS.FIERY_BRAND:cast_safe(target, "Fiery Brand") then
                    update_last_cast(SPELLS.FIERY_BRAND:id())
                    return true
                end
            end
        end
    end

    -- Soul Carver (if !talent.fiery_demise|(talent.fiery_demise&dot.fiery_brand.ticking))
    if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if (not talents.fiery_demise or (talents.fiery_demise and state.fiery_brand_ticking)) then
            if is_ttd_valid_for_cooldown(target) then
                if SPELLS.SOUL_CARVER:cast_safe(target, "Soul Carver") then
                    update_last_cast(SPELLS.SOUL_CARVER:id())
                    return true
                end
            end
        end
    end

    -- Sigil of Spite
    if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if is_ttd_valid_for_cooldown(target) then
            if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Sigil of Spite") then
                update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
                return true
            end
        end
    end

    -- Immolation Aura (if talent.fallout) - Note: Removed from combat per user request, only precombat
    -- Skipped in combat rotation as per requirement (only out of combat in dungeons)

    -- Bulk Extraction (if spell_targets>=3)
    if SPELLS.BULK_EXTRACTION:is_learned() and state.enemy_count >= 3 then
        if SPELLS.BULK_EXTRACTION:cast_safe(target, "Bulk Extraction") then
            update_last_cast(SPELLS.BULK_EXTRACTION:id())
            return true
        end
    end
    
    -- Shear/Fracture (if talent.fracture & buff.metamorphosis.up)
    if talents.fracture and state.metamorphosis_up then
        if SPELLS.FRACTURE:cast_safe(target, "Fracture (Meta)") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Sigil of Flame
    if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
        if SPELLS.SIGIL_OF_FLAME:cast_safe(target, "Sigil of Flame") then
            update_last_cast(SPELLS.SIGIL_OF_FLAME:id())
            return true
        end
    end
    
    -- Shear/Fracture (if talent.fracture)
    if talents.fracture then
        if SPELLS.FRACTURE:cast_safe(target, "Fracture") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Spirit Bomb (if spell_targets>=12&soul_fragments>=4)
    if SPELLS.SPIRIT_BOMB:is_learned() and state.enemy_count >= 12 and state.soul_fragments_active >= 4 then
        if SPELLS.SPIRIT_BOMB:cast_safe(target, "Spirit Bomb") then
            update_last_cast(SPELLS.SPIRIT_BOMB:id())
            return true
        end
    end
    
    -- Soul Cleave
    if SPELLS.SOUL_CLEAVE:cast_safe(target, "Soul Cleave") then
        update_last_cast(SPELLS.SOUL_CLEAVE:id())
        return true
    end
    
    -- Immolation Aura - Skipped in combat per user request (only out of combat in dungeons)
    
    -- Felblade
    if SPELLS.FELBLADE:cast_safe(target, "Felblade") then
        update_last_cast(SPELLS.FELBLADE:id())
        return true
    end
    
    -- Vengeful Retreat (if talent.unhindered_assault)
    if talents.unhindered_assault then
        if SPELLS.VENGEFUL_RETREAT:cast_safe(me, "Vengeful Retreat") then
            update_last_cast(SPELLS.VENGEFUL_RETREAT:id())
            return true
        end
    end
    
    -- Shear (if !talent.fracture) - filler before Throw Glaive
    if not talents.fracture then
        if SPELLS.SHEAR:cast_safe(target, "Shear") then
            update_last_cast(SPELLS.SHEAR:id())
            return true
        end
    end
    
    -- Throw Glaive (filler - ONLY when NOT empowered, and ONLY as absolute last resort)
    -- Should only be cast when nothing else is available
    if not state.reavers_glaive_up then
        if SPELLS.THROW_GLAIVE:cast_safe(target, "Throw Glaive") then
            update_last_cast(SPELLS.THROW_GLAIVE:id())
            return true
        end
    end

    return false
end

-- ============================================================================
-- FELSCARRED ROTATION
-- ============================================================================

---Felscarred hero tree rotation (full implementation)
---@param me game_object
---@param target game_object
---@return boolean success
local function felscarred_rotation(me, target)
    -- Calculate all Felscarred variables first
    calculate_felscarred_variables(me, target)
    
    -- Execute phase (< 20s remaining)
    if state.fight_remains < 20 then
        if fs_execute_action_list(me, target) then
            return true
        end
    end
    
    -- Fel Devastation window (during Metamorphosis with demonsurge buffs)
    if state.metamorphosis_up and not state.demonsurge_hardcast_up and
       (state.demonsurge_soul_sunder_up or state.demonsurge_spirit_burst_up) then
        if fel_dev_action_list(me, target) then
            return true
        end
    end
    
    -- Metamorphosis window (hardcast demonsurge)
    if state.metamorphosis_up and state.demonsurge_hardcast_up then
        if metamorphosis_action_list(me, target) then
            return true
        end
    end
    
    -- Fel Devastation Preparation
    if not state.demonsurge_hardcast_up and
       (state.fel_devastation_cooldown <= 0 or state.fel_devastation_cooldown <= (state.gcd_max * 3)) then
        if fel_dev_prep_action_list(me, target) then
            return true
        end
    end
    
    -- Metamorphosis Preparation
    if state.metamorphosis_cooldown <= state.meta_prep_time and
       state.fel_devastation_cooldown > 10 and
       state.fel_devastation_cooldown > 0 and
       not state.demonsurge_soul_sunder_up and
       not state.demonsurge_spirit_burst_up then
        if meta_prep_action_list(me, target) then
            return true
        end
    end
    
    -- Standard rotation priority
    
    -- Immolation Aura removed from combat rotation (only out of combat in dungeons)
    -- Handled in precombat function instead
    
    -- Sigil of Flame (use empowered version if available)
    -- Only cast if debuff is not present (check both base and empowered versions)
    if not talents.student_of_suffering and not state.hold_sof_for_dot and not state.hold_sof_for_precombat then
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Sigil of Flame") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    if not state.hold_sof_for_precombat and
       (state.sigil_of_flame_charges >= state.sigil_of_flame_max_charges or
        (not state.hold_sof_for_student and not state.hold_sof_for_dot and not state.hold_sof_for_meta and not state.hold_sof_for_fel_dev)) then
        -- Only cast if debuff is not present (check both base and empowered versions)
        if not state.sigil_of_flame_ticking and not state.sigil_of_doom_ticking then
            local sigil_spell = get_sigil_of_flame_spell()
            if sigil_spell:cast_safe(target, "Sigil of Flame Charges") then
                update_last_cast(sigil_spell:id())
                return true
            end
        end
    end
    
    -- Fiery Brand
    if not state.fiery_brand_ticking and
       (not talents.fiery_demise or
        ((talents.down_in_flames and state.fiery_brand_charges >= state.fiery_brand_max_charges) or
         state.fiery_brand_back_before_meta)) then
        if menu.FIERY_BRAND_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.FIERY_BRAND:cast_safe(target, "Fiery Brand") then
                update_last_cast(SPELLS.FIERY_BRAND:id())
                return true
            end
        end
    end
    
    -- The Hunt
    if menu.THE_HUNT_CHECK:get_state() and menu:are_cooldowns_enabled() then
        if SPELLS.THE_HUNT:cast_safe(target, "The Hunt") then
            update_last_cast(SPELLS.THE_HUNT:id())
            return true
        end
    end
    
    -- Felblade prep for upcoming spells
    if ((state.sigil_of_spite_cooldown < SPELLS.FELBLADE:cast_time() or
         state.soul_carver_cooldown < SPELLS.FELBLADE:cast_time()) and
        state.fel_devastation_cooldown < (SPELLS.FELBLADE:cast_time() + state.gcd_max) and
        state.fury < 50) then
        if SPELLS.FELBLADE:cast_safe(target, "Felblade Prep") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Soul Carver
    if (not talents.fiery_demise or (talents.fiery_demise and state.fiery_brand_ticking)) and
       ((not talents.spirit_bomb or state.single_target) or
        (talents.spirit_bomb and not prev_gcd_was(SPELLS.SIGIL_OF_SPITE:id()) and
         ((state.soul_fragments_total + 3) <= 5 and state.fury >= 40) or
         (state.soul_fragments_total == 0 and state.fury >= 15))) then
        if menu.SOUL_CARVER_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SOUL_CARVER:cast_safe(target, "Soul Carver") then
                update_last_cast(SPELLS.SOUL_CARVER:id())
                return true
            end
        end
    end
    
    -- Sigil of Spite
    if (not talents.cycle_of_binding or state.sigil_of_spite_duration < (state.metamorphosis_cooldown + 18)) and
       (not talents.spirit_bomb or
        (state.fury >= 80 and (state.can_spbomb or state.can_spbomb_soon)) or
        (state.soul_fragments_total <= (2 - talents.soul_sigils_rank))) then
        if menu.SIGIL_OF_SPITE_CHECK:get_state() and menu:are_cooldowns_enabled() then
            if SPELLS.SIGIL_OF_SPITE:cast_safe(target, "Sigil of Spite") then
                update_last_cast(SPELLS.SIGIL_OF_SPITE:id())
                return true
            end
        end
    end
    
    -- Spirit Bomb (Fiery Demise + Fiery Brand) (use empowered version if available)
    if state.can_spburst and talents.fiery_demise and state.fiery_brand_ticking and
       state.fel_devastation_cooldown >= (state.gcd_max * 3) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Spirit Bomb Fiery Demise") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    if state.can_spbomb and talents.fiery_demise and state.fiery_brand_ticking and
       state.fel_devastation_cooldown >= (state.gcd_max * 3) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Spirit Bomb Fiery Demise Bomb") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    -- Soul Cleave single target (use empowered version if available)
    if state.single_target and not state.dont_soul_cleave then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Soul Cleave ST") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Spirit Bomb standard (use empowered version if available)
    if state.can_spburst and state.fel_devastation_cooldown >= (state.gcd_max * 3) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Spirit Bomb") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    if state.can_spbomb and state.fel_devastation_cooldown >= (state.gcd_max * 3) then
        local spirit_bomb_spell = get_spirit_bomb_spell()
        if talents.spirit_bomb and spirit_bomb_spell:cast_safe(target, "Spirit Bomb Soon") then
            update_last_cast(spirit_bomb_spell:id())
            return true
        end
    end
    
    -- Felblade if low fury and spirit bomb window
    if state.fury < 40 and
       ((state.metamorphosis_up and (state.can_spburst or state.can_spburst_soon)) or
        (not state.metamorphosis_up and (state.can_spbomb or state.can_spbomb_soon))) then
        if SPELLS.FELBLADE:cast_safe(target, "Felblade Spirit Bomb") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Shear/Fracture if low fury and spirit bomb window
    if talents.fracture and
       (state.fury < 40 and
        ((state.metamorphosis_up and (state.can_spburst or state.can_spburst_soon)) or
         (not state.metamorphosis_up and (state.can_spbomb or state.can_spbomb_soon))) or
        (state.metamorphosis_up and state.can_spburst_one_gcd) or
        (not state.metamorphosis_up and state.can_spbomb_one_gcd)) then
        if SPELLS.FRACTURE:cast_safe(target, "Fracture Spirit Bomb") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Felblade if fury deficit
    if state.fury_deficit >= 40 then
        if SPELLS.FELBLADE:cast_safe(target, "Felblade Deficit") then
            update_last_cast(SPELLS.FELBLADE:id())
            return true
        end
    end
    
    -- Soul Cleave if not holding (use empowered version if available)
    if not state.dont_soul_cleave then
        local soul_cleave_spell = get_soul_cleave_spell()
        if soul_cleave_spell:cast_safe(target, "Soul Cleave") then
            update_last_cast(soul_cleave_spell:id())
            return true
        end
    end
    
    -- Shear/Fracture filler
    if talents.fracture then
        if SPELLS.FRACTURE:cast_safe(target, "Fracture Filler") then
            update_last_cast(SPELLS.FRACTURE:id())
            return true
        end
    end
    
    -- Shear filler (if !talent.fracture) - filler before Throw Glaive
    if not talents.fracture then
        if SPELLS.SHEAR:cast_safe(target, "Shear Filler") then
            update_last_cast(SPELLS.SHEAR:id())
            return true
        end
    end
    
    -- Throw Glaive filler - ONLY when NOT empowered (absolute last resort filler)
    -- Should only be cast when nothing else is available
    if not state.reavers_glaive_up then
        if SPELLS.THROW_GLAIVE:cast_safe(target, "Throw Glaive") then
            update_last_cast(SPELLS.THROW_GLAIVE:id())
            return true
        end
    end
    
    return false
end

-- ============================================================================
-- MAIN UPDATE CALLBACK
-- ============================================================================

core.register_on_update_callback(function()
    -- Check if rotation is enabled
    if not menu:is_rotation_enabled() then
        return
    end

    -- Get player
    local me = izi.me()
    if not (me and me.is_valid and me:is_valid()) then
        return
    end

    -- Skip if mounted
    if me:is_mounted() then
        return
    end

    -- Get target
    local target = izi.target()
    
    -- Run utility/QoL modules even when no target (for auto_loot, anti_afk, etc.)
    if not (target and target:is_valid() and target:is_alive()) then
        -- Still run utility for QoL modules (auto_loot, anti_afk, health_potion)
        utility(me, nil)
        -- Try precombat actions
        precombat(me)
        return
    end

    -- Update cached state
    update_cached_state(me, target)

    -- Fel Devastation cancel logic
    -- Cancel Fel Devastation channel if Darkglare Boon talent is not equipped
    if me:is_channeling() then
        local channel_id = me:get_active_cast_or_channel_id()
        local fel_dev_id = SPELLS.FEL_DEVASTATION:id()
        local fel_desolation_id = SPELLS.FEL_DESOLATION:id()
        
        -- Check if we're channeling Fel Devastation or Fel Desolation
        if channel_id == fel_dev_id or channel_id == fel_desolation_id then
            -- Only cancel if Darkglare Boon talent is NOT equipped
            if not talents.darkglare_boon then
                core.input.cancel_spells()
            end
        end
    end

    -- Skip immune or weak CC targets
    if target:is_damage_immune(target.DMG.ANY) then
        return
    end
    if target:is_cc_weak() then
        return
    end

    -- Utility first (QoL modules, interrupts)
    if utility(me, target) then
        return
    end

    -- Skip rotation if not in combat
    if not me:affecting_combat() then
        return
    end

    -- Defensive maintenance (Demon Spikes)
    if maintain_demon_spikes(me, target) then
        return
    end

    -- Hero tree detection and routing
    local hero_tree = get_hero_tree()
    if hero_tree == "ar" then
        if aldrachi_reaver_rotation(me, target) then
            return
        end
    elseif hero_tree == "fs" then
        if felscarred_rotation(me, target) then
            return
        end
    end
end)

-- Initialize QoL modules
anti_afk_module:Initialize()

if health_potion_module then
    health_potion_module:Initialize()
end

-- ============================================================================
-- ESP MODULE REGISTRATION
-- ============================================================================

-- Initialize ESP module
if legion_esp then
    legion_esp:Initialize()
end

-- Register ESP update callback (runs every frame)
core.register_on_update_callback(function()
    -- Only run ESP when enabled in menu
    if menu.LEGION_REMIX:get_state() then
        legion_esp:OnUpdate()
    end
end)

-- Register ESP render callback (runs every frame for drawing)
core.register_on_render_callback(function()
    -- Only run ESP when enabled in menu
    if menu.LEGION_REMIX:get_state() then
        legion_esp:OnRender()
    end
end)

