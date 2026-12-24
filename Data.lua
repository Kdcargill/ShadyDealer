-- ShadyDealer: what a rogue carries, what it is made of, and what uses it.
-- Item and recipe IDs are the Classic-era ones WoW Forever uses (checked against
-- EllesmereUI's Forever supplies list and the QuestieDB Forever database).
local _, SD = ...

-- Vendor reagents
SD.REAGENT = {
    DUST_DECAY  = 2928,  -- Dust of Decay
    DUST_DETER  = 8924,  -- Dust of Deterioration
    ESS_PAIN    = 2930,  -- Essence of Pain
    ESS_AGONY   = 8923,  -- Essence of Agony
    DEATHWEED   = 5173,  -- Deathweed
    EMPTY_VIAL  = 3371,  -- Empty Vial
    LEADED_VIAL = 3372,  -- Leaded Vial
    CRYSTAL_VIAL = 8925, -- Crystal Vial
    FADELEAF    = 3818,  -- Fadeleaf (herb: no vendor sells it)
    SWIFTTHISTLE = 2452, -- Swiftthistle (herb: no vendor sells it)
    SPRING_WATER = 159,  -- Refreshing Spring Water
}
local R = SD.REAGENT

-- Display names used before the game has the item cached.
SD.FALLBACK_NAMES = {
    [5140] = "Flash Powder", [5530] = "Blinding Powder", [7676] = "Thistle Tea",
    [2928] = "Dust of Decay", [8924] = "Dust of Deterioration", [2930] = "Essence of Pain",
    [8923] = "Essence of Agony", [5173] = "Deathweed", [3371] = "Empty Vial",
    [3372] = "Leaded Vial", [8925] = "Crystal Vial", [3818] = "Fadeleaf",
    [2452] = "Swiftthistle", [159] = "Refreshing Spring Water",
}

-- Supplies: things the rogue keeps a stock of.
--   kind "vendor": bought (Flash Powder)
--   kind "craft":  made with the Poisons skill from reagents
--   cook = true: a craft made with Cooking instead (Thistle Tea). Only a character
--     with Cooking and the recipe makes it; everyone else buys it at the Auction House.
-- spells: abilities that use the item up, for the "can't cast" warning.
SD.SUPPLIES = {
    {
        key = "flash", item = 5140, kind = "vendor", default = 20,
        spells = { 1856, 1857 },           -- Vanish ranks 1 and 2
        perkFree = true,                    -- the Legacy perk Reagent Economy: Vanish needs none
        note = "Vanish uses one each cast.",
    },
    {
        key = "blinding", item = 5530, kind = "craft", default = 10,
        spells = { 2094 },                  -- Blind
        -- one craft (1 Fadeleaf) makes 3 Blinding Powder
        ranks = { { item = 5530, recipe = 6510, level = 34, makes = 3, reagents = { [R.FADELEAF] = 1 } } },
        note = "Blind uses one each cast. Made from Fadeleaf (Herbalism or the Auction House); 1 Fadeleaf makes 3.",
    },
    {
        key = "thistle", item = 7676, kind = "craft", cook = true, default = 5,
        skillLine = 185,                    -- Cooking
        ranks = { { item = 7676, recipe = 9513, level = 1, reagents = { [R.SWIFTTHISTLE] = 1, [R.SPRING_WATER] = 1 } } },
        note = "Restores energy. Cooked from Swiftthistle and Refreshing Spring Water if you have Cooking and the recipe; otherwise bought at the Auction House.",
    },
}

-- Poisons: applied to a weapon. Ranks from lowest to highest.
-- book: the item that teaches a rank no trainer does; it counts only once you know it.
SD.POISONS = {
    {
        key = "instant", name = "Instant Poison", default = 20, lethal = true,
        ranks = {
            { item = 6947, recipe = 8681,  level = 20, reagents = { [R.DUST_DECAY] = 1, [R.EMPTY_VIAL] = 1 } },
            { item = 6949, recipe = 8687,  level = 28, reagents = { [R.DUST_DECAY] = 3, [R.LEADED_VIAL] = 1 } },
            { item = 6950, recipe = 8691,  level = 36, reagents = { [R.DUST_DETER] = 1, [R.LEADED_VIAL] = 1 } },
            { item = 8926, recipe = 11341, level = 44, reagents = { [R.DUST_DETER] = 2, [R.CRYSTAL_VIAL] = 1 } },
            { item = 8927, recipe = 11342, level = 52, reagents = { [R.DUST_DETER] = 3, [R.CRYSTAL_VIAL] = 1 } },
            { item = 8928, recipe = 11343, level = 60, reagents = { [R.DUST_DETER] = 4, [R.CRYSTAL_VIAL] = 1 } },
        },
    },
    {
        key = "deadly", name = "Deadly Poison", default = 20, lethal = true,
        ranks = {
            { item = 2892,  recipe = 2835,  level = 30, reagents = { [R.DEATHWEED] = 1, [R.LEADED_VIAL] = 1 } },
            { item = 2893,  recipe = 2837,  level = 38, reagents = { [R.DEATHWEED] = 2, [R.LEADED_VIAL] = 1 } },
            { item = 8984,  recipe = 11357, level = 46, reagents = { [R.DEATHWEED] = 3, [R.CRYSTAL_VIAL] = 1 } },
            { item = 8985,  recipe = 11358, level = 54, reagents = { [R.DEATHWEED] = 5, [R.CRYSTAL_VIAL] = 1 } },
            { item = 20844, recipe = 25347, level = 60, book = 21302, reagents = { [R.DEATHWEED] = 7, [R.CRYSTAL_VIAL] = 1 } },
        },
    },
    {
        key = "crippling", name = "Crippling Poison", default = 10,
        ranks = {
            { item = 3775, recipe = 3420, level = 20, reagents = { [R.ESS_PAIN] = 1, [R.EMPTY_VIAL] = 1 } },
            { item = 3776, recipe = 3421, level = 50, reagents = { [R.ESS_AGONY] = 3, [R.CRYSTAL_VIAL] = 1 } },
        },
    },
    {
        key = "numbing", name = "Mind-numbing Poison", default = 10,
        ranks = {
            { item = 5237, recipe = 5763,  level = 24, reagents = { [R.DUST_DECAY] = 1, [R.ESS_PAIN] = 1, [R.EMPTY_VIAL] = 1 } },
            { item = 6951, recipe = 8694,  level = 38, reagents = { [R.DUST_DECAY] = 4, [R.ESS_PAIN] = 4, [R.LEADED_VIAL] = 1 } },
            { item = 9186, recipe = 11400, level = 52, reagents = { [R.DUST_DETER] = 2, [R.ESS_AGONY] = 2, [R.CRYSTAL_VIAL] = 1 } },
        },
    },
    {
        key = "wound", name = "Wound Poison", default = 10, lethal = true,
        ranks = {
            { item = 10918, recipe = 13220, level = 32, reagents = { [R.ESS_PAIN] = 1, [R.DEATHWEED] = 1, [R.LEADED_VIAL] = 1 } },
            { item = 10920, recipe = 13228, level = 40, reagents = { [R.ESS_PAIN] = 1, [R.DEATHWEED] = 2, [R.LEADED_VIAL] = 1 } },
            { item = 10921, recipe = 13229, level = 48, reagents = { [R.ESS_AGONY] = 1, [R.DEATHWEED] = 2, [R.CRYSTAL_VIAL] = 1 } },
            { item = 10922, recipe = 13230, level = 56, reagents = { [R.ESS_AGONY] = 2, [R.DEATHWEED] = 2, [R.CRYSTAL_VIAL] = 1 } },
        },
    },
}

SD.POISONS_SKILL_LINE = 40   -- the Poisons profession
SD.COOKING_SPELLS = { 2550, 3102, 3413, 18260 }   -- Cooking: Apprentice to Artisan

-- Every tracked thing (supplies and poisons) by key, filled in below.
SD.BY_KEY = {}
for _, s in ipairs(SD.SUPPLIES) do SD.BY_KEY[s.key] = s end
for _, p in ipairs(SD.POISONS) do p.kind = "craft"; p.isPoison = true; SD.BY_KEY[p.key] = p end
