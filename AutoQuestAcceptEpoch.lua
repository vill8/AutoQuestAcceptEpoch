local addonFrame = CreateFrame("Frame")

local THROTTLE_SECONDS = 0.2
local elapsedSinceAction = THROTTLE_SECONDS
local DEFAULT_BUTTON_X = -80
local DEFAULT_BUTTON_Y = -80
local isEnabled = true
local minimapButton

local function printStatus()
    local stateText = isEnabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"
    DEFAULT_CHAT_FRAME:AddMessage("AutoQuestAcceptEpoch: " .. stateText)
end

local function printHelp()
    DEFAULT_CHAT_FRAME:AddMessage("|cffffff00AutoQuestAcceptEpoch commands:|r")
    DEFAULT_CHAT_FRAME:AddMessage("  /aqa - Toggle addon ON/OFF")
    DEFAULT_CHAT_FRAME:AddMessage("  /aqa on - Enable addon")
    DEFAULT_CHAT_FRAME:AddMessage("  /aqa off - Disable addon")
    DEFAULT_CHAT_FRAME:AddMessage("  /aqa help - Show this help")
    DEFAULT_CHAT_FRAME:AddMessage("  Hold SHIFT after selecting a quest to auto-progress quest windows.")
end

local function getDB()
    if type(AutoQuestAcceptEpochDB) ~= "table" then
        AutoQuestAcceptEpochDB = {}
    end

    if AutoQuestAcceptEpochDB.enabled == nil then
        AutoQuestAcceptEpochDB.enabled = true
    end

    if type(AutoQuestAcceptEpochDB.buttonPosX) ~= "number" then
        AutoQuestAcceptEpochDB.buttonPosX = DEFAULT_BUTTON_X
    end

    if type(AutoQuestAcceptEpochDB.buttonPosY) ~= "number" then
        AutoQuestAcceptEpochDB.buttonPosY = DEFAULT_BUTTON_Y
    end

    return AutoQuestAcceptEpochDB
end

local function positionMinimapButton()
    if not minimapButton then
        return
    end

    local db = getDB()

    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", UIParent, "CENTER", db.buttonPosX, db.buttonPosY)
end

local function updateMinimapButtonVisual()
    if not minimapButton then
        return
    end

    if isEnabled then
        minimapButton.icon:SetDesaturated(false)
        minimapButton.border:SetVertexColor(0, 1, 0, 1)
    else
        minimapButton.icon:SetDesaturated(true)
        minimapButton.border:SetVertexColor(1, 0, 0, 1)
    end
end

local function setEnabled(newState, showChatMessage)
    isEnabled = newState and true or false

    local db = getDB()
    db.enabled = isEnabled

    updateMinimapButtonVisual()
    if showChatMessage then
        printStatus()
    end
end

local function shouldRun()
    return isEnabled and IsShiftKeyDown() and not UnitAffectingCombat("player")
end

local function tryAcceptDetail()
    if QuestFrameDetailPanel and QuestFrameDetailPanel:IsShown() then
        if QuestGetAutoAccept() then
            return false
        end

        AcceptQuest()
        return true
    end

    return false
end

local function tryProgress()
    if QuestFrameProgressPanel and QuestFrameProgressPanel:IsShown() then
        CompleteQuest()
        return true
    end

    return false
end

local function tryReward()
    if not (QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown()) then
        return false
    end

    local choices = GetNumQuestChoices() or 0
    if choices > 1 then
        GetQuestReward(1)
        return true
    end

    if choices <= 1 then
        GetQuestReward(1)
        return true
    end

    return false
end

local function doQuestStep()
    if not shouldRun() then
        return
    end

    if tryReward() then
        return
    end

    if tryProgress() then
        return
    end

    if tryAcceptDetail() then
        return
    end

end

addonFrame:SetScript("OnUpdate", function(_, elapsed)
    elapsedSinceAction = elapsedSinceAction + elapsed
    if elapsedSinceAction < THROTTLE_SECONDS then
        return
    end

    elapsedSinceAction = 0
    doQuestStep()
end)

local function createMinimapButton()
    minimapButton = CreateFrame("Button", "AutoQuestAcceptEpochMinimapButton", UIParent)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetWidth(31)
    minimapButton:SetHeight(31)
    minimapButton:SetMovable(true)
    minimapButton:SetClampedToScreen(true)
    minimapButton:RegisterForClicks("LeftButtonUp")
    minimapButton:RegisterForDrag("LeftButton")

    minimapButton.icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    minimapButton.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    minimapButton.icon:SetWidth(20)
    minimapButton.icon:SetHeight(20)
    minimapButton.icon:SetPoint("CENTER", 0, 1)

    minimapButton.border = minimapButton:CreateTexture(nil, "OVERLAY")
    minimapButton.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    minimapButton.border:SetWidth(54)
    minimapButton.border:SetHeight(54)
    minimapButton.border:SetPoint("TOPLEFT")

    minimapButton.background = minimapButton:CreateTexture(nil, "ARTWORK")
    minimapButton.background:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    minimapButton.background:SetAllPoints()

    minimapButton:SetScript("OnClick", function()
        setEnabled(not isEnabled, true)
    end)

    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("AutoQuestAcceptEpoch")
        GameTooltip:AddLine("Left-click: Toggle ON/OFF", 1, 1, 1)
        GameTooltip:AddLine("Drag: Move button anywhere", 1, 1, 1)
        GameTooltip:Show()
    end)

    minimapButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapButton:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)

    minimapButton:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, xOfs, yOfs = self:GetPoint(1)
        if point and relativePoint then
            local db = getDB()
            db.buttonPosX = xOfs
            db.buttonPosY = yOfs
        end
    end)

    positionMinimapButton()
    updateMinimapButtonVisual()
end

addonFrame:RegisterEvent("PLAYER_LOGIN")
addonFrame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then
        return
    end

    local db = getDB()
    setEnabled(db.enabled, false)
    createMinimapButton()
end)

SLASH_AUTOQUESTACCEPTEPOCH1 = "/aqa"
SLASH_AUTOQUESTACCEPTEPOCH2 = "/autoquestacceptepoch"
SlashCmdList.AUTOQUESTACCEPTEPOCH = function(msg)
    local input = string.lower((msg or ""):gsub("^%s+", ""):gsub("%s+$", ""))

    if input == "on" then
        setEnabled(true, true)
        return
    end

    if input == "off" then
        setEnabled(false, true)
        return
    end

    if input == "help" or input == "?" then
        printHelp()
        return
    end

    if input ~= "" then
        DEFAULT_CHAT_FRAME:AddMessage("AutoQuestAcceptEpoch: Unknown command '" .. input .. "'.")
        printHelp()
        return
    end

    setEnabled(not isEnabled, true)
end
