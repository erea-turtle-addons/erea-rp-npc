-- ============================================================================
-- rp-npc.lua - Main Entry Point for EreaNpc Addon
-- ============================================================================
-- PURPOSE: Initialise the NPC puppet addon. No UI, no configuration.
--          Installing this addon is the opt-in; uninstalling it is the opt-out.
--
-- On first world entry, a notice in chat confirms NPC mode is active.
-- ============================================================================

local Log = EreaRpLibraries:Logging("EreaNpc")
local ADDON_VERSION = (RP_VERSION_TAG and RP_VERSION_TAG ~= "0.0.0") and RP_VERSION_TAG or (RP_BUILD_TIME or "unknown")
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFFD700[RP NPC]|r Version: " .. ADDON_VERSION)

-- ============================================================================
-- INITIALIZE SERVICES
-- ============================================================================
EreaNpcScriptExecutor:Initialize()
EreaNpcEventHandler:Initialize()

-- ============================================================================
-- UPDATE RP PLAYER TITLE TO SHOW NPC MODE
-- ============================================================================
-- erea-rp-player checks IsAddOnLoaded("erea-rp-npc") during its own load,
-- but since erea-rp-npc depends on erea-rp-player, it hasn't loaded yet at
-- that point. Set the title here now that both addons are loaded.
EreaRpPlayerBagFrameTitle:SetText("RP Player - |cFFFF6600NPC Mode|r")

-- ============================================================================
-- LOGIN NOTICE
-- ============================================================================
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
loadFrame:SetScript("OnEvent", function()
    if event ~= "PLAYER_ENTERING_WORLD" then return end
    loadFrame:UnregisterEvent("PLAYER_ENTERING_WORLD")
end)

Log("rp-npc.lua loaded")
