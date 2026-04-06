-- ============================================================================
-- script-executor.lua - NPC Script Execution Engine
-- ============================================================================
-- PURPOSE: Parses and executes scripted NPC sequences received from the GM.
--
-- SCRIPT FORMAT (one directive per line):
--   say <text>      - Character says the line aloud
--   yell <text>     - Character yells the line
--   emote <text>    - Character performs the emote
--   delay <seconds> - Pause before the next directive
--
-- LUA 5.0 NOTES:
--   - Mutable state stored on the service table, not in closure upvalues
--   - OnUpdate uses global `arg1` for elapsed time
--   - string.gfind for line splitting
-- ============================================================================

EreaNpcScriptExecutor = {}

-- ============================================================================
-- STATE (stored on the table to avoid closure upvalue mutation in Lua 5.0)
-- ============================================================================
EreaNpcScriptExecutor._running      = false
EreaNpcScriptExecutor._pendingSteps = nil  -- array of {cmd, text, delay}
EreaNpcScriptExecutor._stepIndex    = 0
EreaNpcScriptExecutor._stepElapsed  = 0
EreaNpcScriptExecutor._timerFrame   = nil

-- ============================================================================
-- Initialize() - Create the OnUpdate timer frame
-- ============================================================================
function EreaNpcScriptExecutor:Initialize()
    local timerFrame = CreateFrame("Frame")
    timerFrame:SetScript("OnUpdate", function()
        -- Lua 5.0: elapsed time is in global arg1
        local elapsed = arg1
        if not EreaNpcScriptExecutor._running then return end

        local steps = EreaNpcScriptExecutor._pendingSteps
        if not steps then return end

        local step = steps[EreaNpcScriptExecutor._stepIndex]
        if step and step.cmd == "delay" then
            EreaNpcScriptExecutor._stepElapsed = EreaNpcScriptExecutor._stepElapsed + elapsed
            if EreaNpcScriptExecutor._stepElapsed >= step.delay then
                EreaNpcScriptExecutor:_AdvanceStep()
            end
        end
    end)
    self._timerFrame = timerFrame
end

-- ============================================================================
-- ExecuteCmd() - Execute a single chat command immediately
-- ============================================================================
-- @param cmdType: "say" | "yell" | "emote"
-- @param text:    The text to deliver
-- ============================================================================
function EreaNpcScriptExecutor:ExecuteCmd(cmdType, text)
    if not text or text == "" then return end
    if cmdType == "say" then
        SendChatMessage(text, "SAY")
    elseif cmdType == "yell" then
        SendChatMessage(text, "YELL")
    elseif cmdType == "emote" then
        SendChatMessage(text, "EMOTE")
    end
end

-- ============================================================================
-- ExecuteScript() - Parse and start a multi-line script
-- ============================================================================
-- @param scriptBody: Full script text with newline-separated directives
-- ============================================================================
function EreaNpcScriptExecutor:ExecuteScript(scriptBody)
    self:Stop()

    if not scriptBody or scriptBody == "" then return end

    -- Parse lines into step array
    local steps = {}
    -- Lua 5.0: string.gfind to iterate lines
    for line in string.gfind(scriptBody .. "\n", "([^\n]*)\n") do
        -- Trim whitespace
        local trimmed = string.gsub(line, "^%s*(.-)%s*$", "%1")
        if trimmed ~= "" then
            -- Split into directive and rest: "say Hello there"
            local directive = string.match(trimmed, "^(%a+)")
            local rest = string.match(trimmed, "^%a+%s*(.*)")
            if directive then
                directive = string.lower(directive)
                if directive == "delay" then
                    local secs = tonumber(rest) or 0
                    table.insert(steps, { cmd = "delay", delay = secs })
                elseif directive == "say" or directive == "yell" or directive == "emote" then
                    table.insert(steps, { cmd = directive, text = rest or "" })
                end
                -- Unrecognized directives are silently skipped
            end
        end
    end

    if table.getn(steps) == 0 then return end

    self._pendingSteps = steps
    self._stepIndex    = 0
    self._stepElapsed  = 0
    self._running      = true
    self:_AdvanceStep()
end

-- ============================================================================
-- Stop() - Abort the currently running script
-- ============================================================================
function EreaNpcScriptExecutor:Stop()
    self._running      = false
    self._pendingSteps = nil
    self._stepIndex    = 0
    self._stepElapsed  = 0
end

-- ============================================================================
-- _AdvanceStep() - Move to and execute the next step in the sequence
-- ============================================================================
-- Non-delay steps execute immediately and recurse to the next step.
-- Delay steps set _stepElapsed = 0 and let the OnUpdate timer advance them.
-- ============================================================================
function EreaNpcScriptExecutor:_AdvanceStep()
    self._stepIndex = self._stepIndex + 1

    local steps = self._pendingSteps
    if not steps or self._stepIndex > table.getn(steps) then
        self:Stop()
        return
    end

    local step = steps[self._stepIndex]
    self._stepElapsed = 0

    if step.cmd == "delay" then
        if step.delay <= 0 then
            -- Zero-delay: advance immediately (no wait)
            self:_AdvanceStep()
        end
        -- Positive delay: OnUpdate will call _AdvanceStep when time elapses
    else
        self:ExecuteCmd(step.cmd, step.text)
        self:_AdvanceStep()
    end
end
