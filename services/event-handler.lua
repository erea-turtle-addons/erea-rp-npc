-- ============================================================================
-- event-handler.lua - NPC Addon Message Receiver
-- ============================================================================
-- PURPOSE: Listens for NPC commands from the GM and dispatches them to the
--          script executor. Silently ignores messages not addressed to this
--          character.
--
-- HANDLED MESSAGE TYPES:
--   NPC_CMD    -> Execute a single say/yell/emote immediately
--   NPC_SCRIPT -> Parse and run a multi-line scripted sequence
--   NPC_STOP   -> Abort the currently running script
--
-- CHAT RELAY: Relays nearby SAY/YELL/EMOTE chat back to GM via NPC_CHAT_RELAY
-- ============================================================================

EreaNpcEventHandler = {}

-- ============================================================================
-- IMPORTS
-- ============================================================================
local messaging = EreaRpLibraries:Messaging()
local unitUtils = EreaRpLibraries:UnitUtils()
local Log = EreaRpLibraries:Logging("EreaNpc")

-- ============================================================================
-- Initialize() - Register CHAT_MSG_ADDON listener
-- ============================================================================
function EreaNpcEventHandler:Initialize()
    -- Addon message handler (NPC commands from GM)
    local eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("CHAT_MSG_ADDON")
    eventFrame:SetScript("OnEvent", function()
        -- Lua 5.0: event, arg1..arg4 are globals
        if event ~= "CHAT_MSG_ADDON" then return end

        local prefix  = arg1
        local message = arg2
        -- arg3 = distribution, arg4 = sender (unused — we filter by targetName)

        if prefix ~= messaging.ADDON_PREFIX then return end

        local msgType, parts = messaging.ParseMessage(message)
        if not msgType then return end

        local myName = UnitName("player")

        if msgType == messaging.MESSAGE_TYPES.NPC_CMD then
            -- FORMAT: NPC_CMD^targetName^cmdType^text
            local targetName = parts[2] or ""
            if targetName ~= myName then return end
            local cmdType = parts[3] or ""
            local text    = parts[4] or ""
            Log("NPC_CMD received: " .. cmdType .. " \"" .. text .. "\"")
            EreaNpcScriptExecutor:ExecuteCmd(cmdType, text)

        elseif msgType == messaging.MESSAGE_TYPES.NPC_SCRIPT then
            -- FORMAT: Base64("NPC_SCRIPT^targetName^scriptBody")
            local targetName = parts[2] or ""
            if targetName ~= myName then return end
            local scriptBody = parts[3] or ""
            Log("NPC_SCRIPT received (" .. string.len(scriptBody) .. " chars)")
            EreaNpcScriptExecutor:ExecuteScript(scriptBody)

        elseif msgType == messaging.MESSAGE_TYPES.NPC_STOP then
            -- FORMAT: NPC_STOP^targetName
            local targetName = parts[2] or ""
            if targetName ~= myName then return end
            Log("NPC_STOP received")
            EreaNpcScriptExecutor:Stop()

        elseif msgType == messaging.MESSAGE_TYPES.NPC_CMD_RANGED then
            -- FORMAT: NPC_CMD_RANGED^targetName^cmdType^text^playerName
            local targetName = parts[2] or ""
            if targetName ~= myName then return end
            local cmdType    = parts[3] or ""
            local text       = parts[4] or ""
            local playerName = parts[5] or ""
            Log("NPC_CMD_RANGED received: " .. cmdType .. " for player " .. playerName)

            -- Only execute if the triggering player is within inspect range (~28 yards)
            if playerName ~= "" and unitUtils.CheckPlayerInRangeInspect(playerName) then
                EreaNpcScriptExecutor:ExecuteCmd(cmdType, text)
                Log("NPC_CMD_RANGED: player " .. playerName .. " in range, executed")
            else
                Log("NPC_CMD_RANGED: player " .. playerName .. " NOT in range, skipping")
            end
        end
    end)

    -- Chat relay: relay nearby SAY/YELL/EMOTE back to GM
    local chatRelayFrame = CreateFrame("Frame")
    chatRelayFrame:RegisterEvent("CHAT_MSG_SAY")
    chatRelayFrame:RegisterEvent("CHAT_MSG_YELL")
    chatRelayFrame:RegisterEvent("CHAT_MSG_EMOTE")
    chatRelayFrame:SetScript("OnEvent", function()
        -- Lua 5.0: arg1 = message, arg2 = sender
        local chatMessage = arg1
        local senderName  = arg2

        -- Map WoW event to chat type
        local chatType
        if event == "CHAT_MSG_SAY" then
            chatType = "SAY"
        elseif event == "CHAT_MSG_YELL" then
            chatType = "YELL"
        elseif event == "CHAT_MSG_EMOTE" then
            chatType = "EMOTE"
        else
            return
        end

        messaging.SendNpcChatRelayMessage(chatType, senderName, chatMessage)
    end)

    Log("EreaNpcEventHandler initialized")
end
