local SCORE_WEIGHTS = {
    ITEM_MOD_SPELL_POWER_SHORT = 1,
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 1,
    ITEM_MOD_SPELL_PENETRATION_SHORT = 2.3,
    ITEM_MOD_INTELLECT_SHORT = 0.7,
    ITEM_MOD_SPIRIT_SHORT = 0.5,
    ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = 0.65,
    ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = 0.35,
}

local defaults = { showOnlyEquipment = true }
local EQUIPMENT_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true,
    INVTYPE_BODY = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true,
    INVTYPE_WRIST = true, INVTYPE_HAND = true, INVTYPE_FINGER = true,
    INVTYPE_TRINKET = true, INVTYPE_CLOAK = true, INVTYPE_WEAPON = true,
    INVTYPE_SHIELD = true, INVTYPE_2HWEAPON = true,
    INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_HOLDABLE = true, INVTYPE_RANGED = true,
    INVTYPE_THROWN = true, INVTYPE_RANGEDRIGHT = true,
    INVTYPE_RELIC = true, INVTYPE_TABARD = true,
}

local function isEquipmentItem(itemLink, itemID)
    local getItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local equipLoc
    local itemInfo = itemLink or itemID
    if type(getItemInfoInstant) == "function" and itemInfo then
        local ok, instantItemID, instantItemType, instantItemSubType, instantEquipLoc = pcall(getItemInfoInstant, itemInfo)
        if ok and instantItemID then
            equipLoc = instantEquipLoc
        end
    end

    -- Fall back to GetItemInfo for clients where the instant API is absent.
    if equipLoc == nil then
        local _, _, _, _, _, _, _, _, cachedEquipLoc = GetItemInfo(itemLink or itemID or "")
        equipLoc = cachedEquipLoc
    end
    if equipLoc == nil then return nil end
    return EQUIPMENT_SLOTS[equipLoc] == true
end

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

local pendingLoads = setmetatable({}, { __mode = "k" })
local RETRY_DELAYS = { 0.1, 0.3, 0.8 }

local function getItemLink(tooltip, tooltipData)
    local link = tooltipData and tooltipData.hyperlink
    local itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    itemID = itemID or (tooltipData and tonumber(tooltipData.itemID))
        or (tooltipData and tonumber(tooltipData.id))

    if type(link) ~= "string" and tooltip and tooltip.GetItem then
        local ok, _, tooltipLink = pcall(tooltip.GetItem, tooltip)
        if ok and type(tooltipLink) == "string" then
            link = tooltipLink
        end
    end

    local linkedItemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    itemID = linkedItemID or itemID
    if type(link) ~= "string" and itemID then
        link = "item:" .. itemID
    end

    return link, itemID
end

local updateTooltip

local function requestStatsAndRetry(tooltip, itemID, attempt)
    if not itemID or not C_Item or not C_Item.RequestLoadItemDataByID then
        return
    end

    pendingLoads[tooltip] = itemID
    pcall(C_Item.RequestLoadItemDataByID, itemID)

    local delay = RETRY_DELAYS[attempt]
    if not delay or not C_Timer or not C_Timer.After then
        return
    end

    C_Timer.After(delay, function()
        if pendingLoads[tooltip] ~= itemID then
            return
        end
        if tooltip.IsShown and not tooltip:IsShown() then
            pendingLoads[tooltip] = nil
            return
        end

        local currentLink, currentID = getItemLink(tooltip)
        if currentID and currentID ~= itemID then
            return
        end
        updateTooltip(tooltip, { id = itemID, hyperlink = currentLink }, attempt + 1)
    end)
end

updateTooltip = function(tooltip, tooltipData, attempt)
    if not tooltip then
        return
    end

    local itemLink, itemID = getItemLink(tooltip, tooltipData)
    if MageGearRateDB and MageGearRateDB.showOnlyEquipment then
        local isEquipment = isEquipmentItem(itemLink, itemID)
        if isEquipment == nil then
            requestStatsAndRetry(tooltip, itemID, (attempt or 0) + 1)
            return
        elseif not isEquipment then
        local tooltipName = tooltip.GetName and tooltip:GetName()
        local rightText = tooltipName and _G[tooltipName .. "TextRight1"]
        if rightText then rightText:SetText("") end
        pendingLoads[tooltip] = nil
        return
        end
    end
    local score, stamina = getItemScore(itemLink)
    local tooltipName = tooltip.GetName and tooltip:GetName()
    local rightText = tooltipName and _G[tooltipName .. "TextRight1"]
    if not rightText then
        return
    end

    if score == nil then
        rightText:SetText("")
        requestStatsAndRetry(tooltip, itemID, (attempt or 0) + 1)
        return
    end

    pendingLoads[tooltip] = nil
    if score then
        rightText:SetText(formatNumber(score) .. "-" .. formatNumber(stamina))
        rightText:SetTextColor(0.35, 1, 0.35)
        rightText:Show()
    end
end

local function initializeOptions()
    MageGearRateDB = MageGearRateDB or {}
    if MageGearRateDB.showOnlyEquipment == nil then
        MageGearRateDB.showOnlyEquipment = defaults.showOnlyEquipment
    end

    if not InterfaceOptions_AddCategory then return end
    local panel = CreateFrame("Frame", "MageGearRateOptionsPanel", UIParent)
    panel.name = "MageGearRate"
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("MageGearRate")

    local checkbox = CreateFrame("CheckButton", "MageGearRateEquipmentOnlyCheckbox", panel, "InterfaceOptionsCheckButtonTemplate")
    checkbox:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -2, -12)
    _G[checkbox:GetName() .. "Text"]:SetText("只对装备显示评分")
    checkbox.tooltipText = "启用后，非装备物品的鼠标提示中不会显示评分。"
    checkbox:SetScript("OnShow", function(self) self:SetChecked(MageGearRateDB.showOnlyEquipment) end)
    checkbox:SetScript("OnClick", function(self) MageGearRateDB.showOnlyEquipment = self:GetChecked() and true or false end)
    InterfaceOptions_AddCategory(panel)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", initializeOptions)

-- Forever routes item and comparison tooltips through TooltipDataProcessor.
-- Avoid HookScript("OnTooltipSetItem"): that script hook is rejected by this
-- client and causes the addon load to abort.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        updateTooltip(tooltip, data)
    end)
end
