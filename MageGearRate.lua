local ADDON_NAME = ...

local SCORE_WEIGHTS = {
    ITEM_MOD_SPELL_POWER_SHORT = 1,
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 1,
    ITEM_MOD_SPELL_PENETRATION_SHORT = 2.3,
    ITEM_MOD_INTELLECT_SHORT = 0.7,
    ITEM_MOD_SPIRIT_SHORT = 0.5,
    ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = 0.65,
    ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 0.35,
}

-- Rating values are not percentages. Convert each item's rating to the
-- corresponding spell-stat percentage using the client's level-aware API.
local RATING_STATS = {
    { key = "ITEM_MOD_HIT_RATING_SHORT",       combatRating = "CR_HIT_SPELL",  weight = 15 },
    { key = "ITEM_MOD_HIT_SPELL_RATING_SHORT", combatRating = "CR_HIT_SPELL",  weight = 15 },
    { key = "ITEM_MOD_CRIT_RATING_SHORT",      combatRating = "CR_CRIT_SPELL", weight = 10 },
    { key = "ITEM_MOD_CRIT_SPELL_RATING_SHORT",combatRating = "CR_CRIT_SPELL", weight = 10 },
    { key = "ITEM_MOD_HASTE_RATING_SHORT",     combatRating = "CR_HASTE_SPELL",weight = 10 },
    { key = "ITEM_MOD_HASTE_SPELL_RATING_SHORT",combatRating = "CR_HASTE_SPELL",weight = 10 },
}

local function getItemScore(itemLink)
    if not itemLink or not C_Item or not C_Item.GetItemStats then
        return nil
    end

    local ok, stats = pcall(C_Item.GetItemStats, itemLink)
    if not ok then
        return nil
    end
    if not stats then
        return nil
    end

    local score = 0
    for stat, weight in pairs(SCORE_WEIGHTS) do
        score = score + (stats[stat] or 0) * weight
    end

    if type(GetCombatRatingBonusForCombatRatingValue) == "function" then
        for _, ratingStat in ipairs(RATING_STATS) do
            local rating = stats[ratingStat.key]
            local ratingIndex = _G[ratingStat.combatRating]
            if rating and ratingIndex then
                local ok, percent = pcall(GetCombatRatingBonusForCombatRatingValue, ratingIndex, rating)
                if ok and type(percent) == "number" then
                    score = score + percent * ratingStat.weight
                end
            end
        end
    end

    local stamina = stats.ITEM_MOD_STAMINA_SHORT or stats.ITEM_MOD_STAMINA or 0
    return score, stamina
end

local function formatNumber(value)
    local rounded = math.floor(value + 0.5)
    if math.abs(value - rounded) < 0.0001 then
        return tostring(rounded)
    end
    return ("%.1f"):format(value):gsub("%.0$", "")
end

local function updateTooltip(tooltip, tooltipData)
    if not tooltip or not tooltip.GetItem then
        return
    end

    local _, itemLink = tooltip:GetItem()
    if not itemLink and tooltipData and tooltipData.id then
        itemLink = "item:" .. tostring(tooltipData.id)
    end
    local score, stamina = getItemScore(itemLink)
    local tooltipName = tooltip.GetName and tooltip:GetName()
    local rightText = tooltipName and _G[tooltipName .. "TextRight1"]
    if not rightText then
        return
    end

    if score then
        rightText:SetText(formatNumber(score) .. "-" .. formatNumber(stamina))
        rightText:SetTextColor(0.35, 1, 0.35)
        rightText:Show()
    else
        rightText:SetText("")
    end
end

local function onTooltipSetItem(tooltip)
    updateTooltip(tooltip)
end

-- Forever uses TooltipDataProcessor for item tooltips. Keep the script hooks
-- as a fallback for older clients and custom tooltips that still fire them.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        updateTooltip(tooltip, data)
    end)
end

local function hookTooltip(tooltip)
    if tooltip and not tooltip.MageGearRateHooked then
        tooltip:HookScript("OnTooltipSetItem", onTooltipSetItem)
        tooltip.MageGearRateHooked = true
    end
end

local TOOLTIP_FRAMES = {
    "GameTooltip",
    "ItemRefTooltip",
    "ShoppingTooltip1",
    "ShoppingTooltip2",
    "ItemRefShoppingTooltip1",
    "ItemRefShoppingTooltip2",
}

local function hookAllTooltips()
    for _, tooltipName in ipairs(TOOLTIP_FRAMES) do
        hookTooltip(_G[tooltipName])
    end
end

hookAllTooltips()

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, addonName)
    if event ~= "ADDON_LOADED" or addonName ~= ADDON_NAME then
        return
    end

    hookAllTooltips()
end)
