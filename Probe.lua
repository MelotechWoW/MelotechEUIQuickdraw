local addonName = ...
local version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "unknown"

-- Out-of-combat test of per-event propagation. A can request only the verified sit emote. B cancels.
local listener = CreateFrame("Frame", nil, UIParent)
listener:Hide()
listener:SetSize(1, 1)
listener:SetPoint("CENTER")
local counts
local probe = CreateFrame("Frame")
local leftPeak, speedPeak, deadline
local menu, enabled, active
local elapsed, samples, peak

-- Only store probe summaries. WoW saves the table on reload or logout.
local function report(message, announce)
    if type(MelotechEUIQuickdrawDB) ~= "table" then MelotechEUIQuickdrawDB = {} end
    local db = MelotechEUIQuickdrawDB
    if type(db.log) ~= "table" then db.log = {} end
    local log = db.log
    log[#log + 1] = date("%Y-%m-%d %H:%M:%S") .. " " .. message
    if #log > 100 then table.remove(log, 1) end
    if announce then print("|cff66ccffMelotech Quickdraw|r " .. message) end
end

local function read(fn, ...)
    if type(fn) ~= "function" then return "n/a" end
    local ok, value = pcall(fn, ...)
    return ok and tostring(value) or "unknown"
end

-- Internal Quickdraw view methods, verified against the installed module.
-- SetSelection paints the preview. Secure confirmation still uses the cursor.
local view, target, targetPalette, targetCell
local checkAfter
local trialSeconds = 20

-- Read only the live menu's prepared action. Never log action values or
-- macro bodies. A match does not mean the secure cursor will pick this slot.
local function checkAction(index)
    local palette = view:GetPaletteIndex()
    local button = _G["EUIQuickdrawButton" .. palette]
    if not button or button:GetAttribute("eqdPalette") ~= palette
        or button:GetAttribute("eqdMode") ~= "ANGULAR"
        or button:GetAttribute("eqdShown") ~= view:ShownCount()
        or not button:GetAttribute("eqdLatched") then
        return "Menu state mismatch"
    end
    if button:GetAttribute("eqdPal" .. index) or button:GetAttribute("eqdCycN" .. index) then
        return "Nested or cycling slot"
    end
    local module = EllesmereUI._ModuleNS.EllesmereUIQuickdraw
    local slot = view:CellSlot(index)
    if not slot then return "Missing slot" end
    local kind, key, value = module.ResolveAction(slot, view:P())
    if not kind or not key or value == nil then return "No prepared secure action" end
    if kind ~= button:GetAttribute("eqdT" .. index)
        or key ~= button:GetAttribute("eqdK" .. index)
        or value ~= button:GetAttribute("eqdV" .. index) then
        return "Action mismatch"
    end
    local sit = type(slot) == "table" and slot.kind == "emote"
        and kind == "macro" and key == "macrotext"
        and type(value) == "string" and value:lower() == "/sit"
    return "Matched menu " .. palette .. " (" .. kind .. ")", sit
end

local function restorePointer()
    if target and view and menu:IsVisible() and view:GetSelection() == target then
        view:AdvanceArc()
    end
    target, targetPalette, targetCell, checkAfter = nil, nil, nil, nil
end

local function beginPreview()
    for _, child in ipairs({menu:GetChildren()}) do
        local v = child.view
        if type(v) == "table" and v.frame == menu and v.GetSlotWidget and v.ArcGeom and v.SetSelection
            and v.GetSelection and v.AdvanceArc then
            local mode = v:LayoutMode()
            report("Layout " .. mode .. " slots=" .. v:ShownCount())
            if mode == "ARC" and v:ShownCount() > 0 then view = v end
            return
        end
    end
end

local function aimedSlot(stick)
    local nextSlot
    -- Ignore the return spring and small drift while the thumb moves to A.
    -- Never carry a selection across menus or a changed slot assignment.
    if stick.len < 0.35 then
        if target and view:GetPaletteIndex() == targetPalette and target <= view:ShownCount()
            and view:CellSlot(target) == targetCell and view:GetSelection() == target then
            local widget = view:GetSlotWidget(target)
            if widget and widget:IsVisible() then return target end
        end
        return nil
    end
    do
        local n = view:ShownCount()
        local step, start, full = view:ArcGeom(n)
        local angle = math.atan2(stick.x, stick.y)
        local index = 1
        if n > 1 and step > 0 then
            local offset = (angle - start + step / 2) % (2 * math.pi)
            index = math.floor(offset / step) + 1
            if full and index > n then index = 1 end
        end
        local widget = index <= n and view:GetSlotWidget(index)
        if widget and widget:IsVisible() then nextSlot = index end
    end
    return nextSlot
end

local function preview(stick)
    local nextSlot = aimedSlot(stick)
    if not nextSlot then
        restorePointer()
        return
    end
    if target ~= nextSlot then
        targetPalette, targetCell = view:GetPaletteIndex(), view:CellSlot(nextSlot)
        report("Native preview slot " .. nextSlot)
        checkAfter = GetTime() + 0.5
    end
    target = nextSlot
    if view:GetSelection() ~= target then
        view:SetSelection(target)
    elseif checkAfter and GetTime() >= checkAfter then
        checkAfter = nil
        local ok, result = pcall(checkAction, target)
        report("Slot " .. target .. " check: " .. (ok and result or "API unavailable"))
    end
end

-- Compare effective bindings before, during and after the trial.
local function bindings(phase)
    local parts = {phase}
    for _, key in ipairs({"PAD1", "PAD2", "ESCAPE"}) do
        local command = read(GetBindingAction, key, true)
        if command == "" then command = "unbound" end
        if command:match("^MACRO ") then command = "macro" end
        parts[#parts + 1] = key .. "=" .. command
    end
    report(table.concat(parts, " "))
end

-- Only the physical release can request a fixed /sit. Never copy user macro text.
local confirm = CreateFrame("Button", "MelotechEUIQuickdrawSit", UIParent, "SecureActionButtonTemplate")
confirm:RegisterForClicks("AnyDown", "AnyUp")
confirm:EnableMouse(false)
confirm:SetAttribute("useOnKeyDown", false)
confirm:SetAttribute("macrotext", "/sit")
local pressedCell, pressedSlot, attempted
local observedButton, owner, pending
local function releaseBindings()
    if not pending or InCombatLockdown() then return end
    -- Only this addon's private frame owns the temporary override.
    ClearOverrideBindings(owner)
    UnregisterStateDriver(owner, "combat")
    pending = false
end

local function installBindings()
    local index = view:GetPaletteIndex()
    local name = "EUIQuickdrawButton" .. index
    local button = _G[name]
    local route = "CLICK " .. name .. ":MiddleButton"
    if not button or button:GetAttribute("eqdPalette") ~= index
        or not button:GetAttribute("eqdLatched")
        or GetBindingAction("ESCAPE", true) ~= route then
        return "No verified Quickdraw cancel route"
    end
    observedButton = button
    if GetBindingAction("PAD2", true) ~= "" then return "B already bound" end
    if GetBindingAction("PAD1", true) ~= "" then return "A already bound" end
    if not owner then
        owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        -- The secure state driver can release on combat entry even in lockdown.
        owner:SetAttribute("_onstate-combat", [[
            if newstate == "yes" then self:ClearBindings() end
        ]])
    end
    pending = true
    RegisterStateDriver(owner, "combat", "[combat] yes; no")
    SetOverrideBindingClick(owner, false, "PAD2", name, "MiddleButton")
    if GetBindingAction("PAD2", true) ~= route then return "B route unavailable" end
    SetOverrideBindingClick(owner, false, "PAD1", "MelotechEUIQuickdrawSit", "LeftButton")
    if GetBindingAction("PAD1", true) ~= "CLICK MelotechEUIQuickdrawSit:LeftButton" then
        return "A route unavailable"
    end
    bindings("Open")
end

local function stop(reason)
    if not active then return end
    active = false
    pressedCell, pressedSlot, attempted = nil, nil, nil
    local cleared = pcall(releaseBindings)
    listener:Hide()
    local button = observedButton
    observedButton = nil
    local restored = pcall(restorePointer)
    view, target, targetPalette, targetCell, checkAfter = nil, nil, nil, nil, nil
    probe:SetScript("OnUpdate", nil)
    if not InCombatLockdown() then
        if not cleared then report("Cancel cleanup failed.", true) end
        pcall(listener.EnableGamePadStick, listener, false)
    end
    if not restored then report("Pointer restore failed.") end
    local summary = {}
    for name, count in pairs(counts) do summary[#summary+1] = name .. "=" .. count end
    report("Released (" .. reason .. "). " .. table.concat(summary, " "))
    if reason == "hidden" then
        C_Timer.After(0, function()
            if not active and not menu:IsVisible() then
                bindings("Closed")
                if button then
                    report("Quickdraw result=" .. read(button.GetAttribute, button, "eqdWhy")
                        .. " slot=" .. read(button.GetAttribute, button, "eqdIdx")
                        .. " latched=" .. read(button.GetAttribute, button, "eqdLatched"))
                end
            end
        end)
    end
    report(string.format("Left peak %.2f. Speed during left input %s", leftPeak,
        speedPeak and string.format("%.2f", speedPeak) or "unavailable"))

    report(string.format("Samples %d. Right peak %.2f.", samples, peak))
end

local function visible(frame)
    return frame and frame:IsVisible()
end

local function blocked()
    if not visible(menu) then return "hidden" end
    if InCombatLockdown() then return "combat" end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return "typing" end
    if visible(GameMenuFrame) or visible(SettingsPanel) or visible(WorldMapFrame)
        or visible(ContainerFrameCombinedBags) or visible(ContainerFrame1)
        or visible(CharacterFrame) or visible(SpellBookFrame)
        or visible(PlayerSpellsFrame) or visible(MerchantFrame)
        or visible(GossipFrame) or visible(QuestFrame)
        or (StaticPopup_AnyVisible and StaticPopup_AnyVisible()) then
        return "other window"
    end
end

local function sample()
    local state = C_GamePad.GetDeviceMappedState()
    if not state or not state.sticks then return false end
    local right = state.sticks[2]
    if not right then return false end
    peak = math.max(peak, right.len)
    preview(right)
    local left = state.sticks[1]
    if left then
        leftPeak = math.max(leftPeak, left.len)
        if left.len > 0.35 and GetUnitSpeed then
            local ok, speed = pcall(GetUnitSpeed, "player")
            if ok and type(speed) == "number" and not (issecretvalue and issecretvalue(speed)) then
                speedPeak = math.max(speedPeak or 0, speed)
            end
        end
    end
    samples = samples + 1
    return true
end

local function update(_, dt)
    if GetTime() >= deadline then return stop("timeout") end
    local okFocus, reason = pcall(blocked)
    if not okFocus then return stop("focus check failed") end
    if reason then return stop(reason) end

    elapsed = elapsed + dt
    if elapsed < 0.05 then return end
    elapsed = 0
    local ok, result = pcall(sample)
    if not ok then return stop("read failed") end
    if not result then stop("no mapped state") end
end

local function onStick(self, stick)
    if not active then return end
    if InCombatLockdown() then return stop("combat") end
    local pass = stick ~= "Right" and stick ~= "Camera" and stick ~= "Look"
    if not pcall(self.SetPropagateKeyboardInput, self, pass) then
        return stop("propagation unavailable")
    end
    counts[stick] = (counts[stick] or 0) + 1
end

local function acquire()
    listener:SetPropagateKeyboardInput(true)
    listener:SetScript("OnGamePadStick", onStick)
    listener:EnableGamePadStick(true)
    listener:Show()
end

local function start()
    if not enabled or active then return end
    enabled = false
    report("Quickdraw opened for trial.")
    local ok, reason = pcall(blocked)
    if not ok then return report("Skipped (focus check failed).") end
    if reason then return report("Skipped (" .. reason .. ").") end

    if not pcall(beginPreview) or not view then
        return report("No supported Quickdraw arc found.", true)
    end
    counts = {}
    elapsed, samples, peak = 0, 0, 0
    leftPeak, speedPeak, deadline = 0, nil, GetTime() + trialSeconds
    active = true
    probe:SetScript("OnUpdate", update)
    local trial = deadline
    C_Timer.After(trialSeconds, function()
        if active and deadline == trial then stop("timeout") end
    end)

    if not pcall(acquire) then return stop("listener unavailable") end
    C_Timer.After(0, function()
        if not active or deadline ~= trial then return end
        local checked, lost = pcall(blocked)
        if not checked or lost then return stop(lost or "focus check failed") end
        local success, problem = pcall(installBindings)
        if not success or problem then
            stop(success and problem or "cancel setup error")
            return report("Button test skipped. Close normally.", true)
        end
        report("A requests /sit and closes. B cancels.", true)
    end)
end

probe:RegisterEvent("PLAYER_LOGIN")
probe:RegisterEvent("PLAYER_REGEN_ENABLED")
probe:RegisterEvent("PLAYER_REGEN_DISABLED")
probe:RegisterEvent("PLAYER_LEAVING_WORLD")
probe:RegisterEvent("PLAYER_LOGOUT")
probe:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then return releaseBindings() end
    if event == "PLAYER_LOGIN" then
        return report(version .. " loaded.")
    end
    if enabled then report("Disarmed before opening. " .. event) end
    enabled = false
    stop(event)
end)

local function locateMenu()
    local registry = EllesmereUI and EllesmereUI._ModuleNS
    local module = registry and registry.EllesmereUIQuickdraw
    local internals = module and module._qdInternals
    local live = internals and internals.liveFrame
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    report(version .. " core=" .. read(loaded, "EllesmereUI")
        .. " quickdraw=" .. read(loaded, "EllesmereUIQuickdraw")
        .. " blocked=" .. tostring(not not EUI_CLIENT_BLOCKED)
        .. " button=" .. type(_G.EUIQuickdrawButton1)
        .. " global=" .. type(_G.EUIQuickdrawFrame)
        .. " registered=" .. type(live))
    if _G.EUIQuickdrawFrame then return _G.EUIQuickdrawFrame end
    if live and live.GetName and live:GetName() == "EUIQuickdrawFrame" then return live end
end

-- A second /meqd press only checks the current aim. No secure clicks or bindings.
local function dryCheck()
    local reason = blocked()
    if reason or GetTime() >= deadline then
        stop(reason or "timeout")
        return "Inactive"
    end
    local state = C_GamePad.GetDeviceMappedState()
    local right = state and state.sticks and state.sticks[2]
    if not right then return "No stick data" end
    local slot = aimedSlot(right)
    if not slot then return "No direction" end
    if slot ~= target or slot ~= view:GetSelection() then return "Aim and highlight differ" end
    local mode = right.len < 0.35 and " (centered)" or ""
    local result, sit = checkAction(slot)
    local same = targetPalette == view:GetPaletteIndex() and targetCell == view:CellSlot(slot)
    return "Slot " .. slot .. " - " .. result .. mode, sit and same
end

confirm:SetScript("PreClick", function(self, button, down)
    if not active or not pending or InCombatLockdown() or button ~= "LeftButton" then return end
    self:SetAttribute("type", nil)
    local cell, index = pressedCell, pressedSlot
    pressedCell, pressedSlot = nil, nil
    local ok, result, sit = pcall(dryCheck)
    if not ok then return stop("A check failed") end
    if not active then return end
    if down then
        if sit then pressedCell, pressedSlot = targetCell, target end
        return
    end
    if not sit or not cell or cell ~= targetCell or index ~= target or attempted then
        return report("A dry check: " .. result, true)
    end
    attempted = true
    report("A requested sit. " .. result)
    self:SetAttribute("type", "macro")
end)

-- EUI's internal Close handles the latch, Escape and gates. PostClick
-- confirms dispatch only, not whether the character actually sat down.
local function closeAfterSit()
    if blocked() or not observedButton or view:GetPaletteIndex() ~= targetPalette
        or observedButton ~= _G["EUIQuickdrawButton" .. targetPalette]
        or not observedButton:GetAttribute("eqdLatched") then return false end
    local module = EllesmereUI._ModuleNS.EllesmereUIQuickdraw
    if type(module.Close) ~= "function" then return false end
    report("Requesting Quickdraw close after sit")
    module.Close()
    return not menu:IsVisible()
end

confirm:SetScript("PostClick", function(self)
    if InCombatLockdown() then return end
    local dispatched = self:GetAttribute("type") == "macro"
    self:SetAttribute("type", nil)
    if not dispatched or not attempted or not active or not pending then return end
    local ok, closed = pcall(closeAfterSit)
    if not ok or not closed then
        report("Automatic close unavailable. Use B to cancel.", true)
    end
end)

SLASH_MELOTECHEUIQUICKDRAW1 = "/meqd"
SlashCmdList.MELOTECHEUIQUICKDRAW = function()
    report(version .. " /meqd received.")
    if active then
        local ok, result = pcall(dryCheck)
        if not ok then return stop("dry check failed") end
        return report("Dry check: " .. result, true)
    end
    if enabled then
        enabled = false
        stop("disabled")
        return report("Probe off.", true)
    end
    if not C_GamePad or not C_GamePad.GetDeviceMappedState then
        return report("Mapped gamepad API unavailable.", true)
    end
    if not menu then
        menu = locateMenu()
        if not menu then
            C_Timer.After(5, function() if not menu then locateMenu() end end)
            return report("Quickdraw unavailable. Diagnostics only.", true)
        end
        menu:HookScript("OnShow", start)
        menu:HookScript("OnHide", function() stop("hidden") end)
    end
    bindings("Before")
    report("Button test armed. Open Quickdraw within 60 seconds.", true)
    local arm = {}
    enabled = arm
    C_Timer.After(60, function()
        if enabled == arm then
            enabled = false
            report("Arm expired without Quickdraw opening.", true)
        end
    end)
end
