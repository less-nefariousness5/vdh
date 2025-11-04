--[[
    Vengeance Demon Hunter - Spells

    This file defines all spell objects using izi.spell().
    Spells are organized by category for easy reference.
]]

local izi = require("common/izi_sdk")

local M = {}

-- ============================================================================
-- SPENDERS (Cost Fury)
-- ============================================================================

M.SOUL_CLEAVE = izi.spell(228477)
M.SOUL_SUNDER = izi.spell(452436)  -- Empowered Soul Cleave (Demonsurge base)
M.SPIRIT_BOMB = izi.spell(247454)  -- Talent
M.SPIRIT_BURST = izi.spell(452437)  -- Empowered Spirit Bomb (Demonsurge base)
M.FEL_DEVASTATION = izi.spell(212084)
M.FEL_DESOLATION = izi.spell(452488)  -- Empowered Fel Devastation (Demonic Intensity capstone) - TODO: Verify ID

-- ============================================================================
-- MAJOR COOLDOWNS
-- ============================================================================

M.METAMORPHOSIS = izi.spell(187827)
M.THE_HUNT = izi.spell(370965)
M.FIERY_BRAND = izi.spell(204021)
M.SOUL_CARVER = izi.spell(214743)
M.SIGIL_OF_SPITE = izi.spell(207684)
M.BULK_EXTRACTION = izi.spell(320341)  -- Talent
M.REAVERS_GLAIVE = izi.spell(442294)  -- Aldrachi Reaver hero tree

-- ============================================================================
-- BUILDERS (Generate Fury)
-- ============================================================================

M.SHEAR = izi.spell(203782)
M.FRACTURE = izi.spell(263642)  -- Talent replacement for Shear
M.FELBLADE = izi.spell(232893)
M.IMMOLATION_AURA = izi.spell(258920)
M.CONSUMING_FIRE = izi.spell(452487)  -- Empowered Immolation Aura (Demonic Intensity capstone)
M.SIGIL_OF_FLAME = izi.spell(204596)
M.SIGIL_OF_DOOM = izi.spell(452490)  -- Empowered Sigil of Flame (Demonic Intensity capstone)
M.THROW_GLAIVE = izi.spell(204157)

-- ============================================================================
-- DEFENSIVES
-- ============================================================================

M.DEMON_SPIKES = izi.spell(203720)
M.INFERNAL_STRIKE = izi.spell(189110)

-- ============================================================================
-- UTILITIES
-- ============================================================================

M.DISRUPT = izi.spell(183752)
M.VENGEFUL_RETREAT = izi.spell(198793)
M.CHAOS_NOVA = izi.spell(179057)

-- ============================================================================
-- SIGILS
-- ============================================================================

M.SIGIL_OF_MISERY = izi.spell(207682)  -- Interrupt sigil
M.SIGIL_OF_SILENCE = izi.spell(202137)  -- Interrupt sigil
M.SIGIL_OF_CHAINS = izi.spell(202138)  -- AoE pull sigil

-- ============================================================================
-- RACIAL ABILITIES
-- ============================================================================

M.ARCANE_TORRENT = izi.spell(69179)  -- Blood Elf

-- ============================================================================
-- LEGION REMIX SPELLS
-- ============================================================================

M.TWISTED_CRUSADE = izi.spell(1237711)
M.FELSPIKE = izi.spell(1242973)

-- ============================================================================
-- TALENTS (for talent detection)
-- ============================================================================

M.TALENT_FIERY_DEMISE = izi.spell(452486)
M.TALENT_SOUL_SIGILS = izi.spell(395446)
M.TALENT_STUDENT_OF_SUFFERING = izi.spell(452412)
M.TALENT_FALLOUT = izi.spell(227174)
M.TALENT_VOLATILE_FLAMEBLOOD = izi.spell(452468)
M.TALENT_AURA_OF_PAIN = izi.spell(207347)
M.TALENT_DARKGLARE_BOON = izi.spell(389708)
M.TALENT_FLAMES_OF_FURY = izi.spell(389694)
M.TALENT_CYCLE_OF_BINDING = izi.spell(389718)
M.TALENT_ILLUMINATED_SIGILS = izi.spell(428557)
M.TALENT_QUICKENED_SIGILS = izi.spell(209281)
M.TALENT_ASCENDING_FLAME = izi.spell(428603)
M.TALENT_DOWN_IN_FLAMES = izi.spell(389732)
M.TALENT_UNHINDERED_ASSAULT = izi.spell(444931)  -- Aldrachi Reaver talent
M.TALENT_ALDRACHI_REAVER = izi.spell(442290)  -- Aldrachi Reaver hero tree talent

return M

