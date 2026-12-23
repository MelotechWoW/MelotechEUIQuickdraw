local addonName = ...
local version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "unknown"

-- Out-of-combat route test. EUI owns the action data and execution.
local listener = CreateFrame("Frame", nil, UIParent)
listener:Hide()
listener:SetSize(1, 1)
listener:SetPoint("CENTER")
local counts
local probe = CreateFrame("Frame")
local leftPeak, speedPeak, deadline
local menu, enabled, active
local elapsed, samples, peak

-- Store the opt-in and bounded probe summaries. WoW saves the table on reload or logout.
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
local trialSeconds = 20

local function restorePointer()
    if target and view and menu:IsVisible() and view:GetSelection() == target then
        view:AdvanceArc()
    end
    target, targetPalette, targetCell = nil, nil, nil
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
    end
    target = nextSlot
    if view:GetSelection() ~= target then
        view:SetSelection(target)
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

-- Forward only a hardware release to EUI's own Select click. No action payloads.
local confirm = CreateFrame("Button", "MelotechEUIQuickdrawSelect", UIParent, "SecureActionButtonTemplate")
confirm:RegisterForClicks("AnyDown", "AnyUp")
confirm:EnableMouse(false)
confirm:SetAttribute("useOnKeyDown", false)
local pressedCell, pressedSlot, handoff

-- Private integration with the installed EUI angular selector. Only borrow an
-- empty runtime default. Never touch the profile or replace a subsequent writer.
local function disarm()
    if not handoff or InCombatLockdown() then return end
    local item = handoff
    confirm:SetAttribute("type", nil)
    confirm:SetAttribute("clickbutton", nil)
    if item.button:GetAttribute("eqdDefault") == item.slot then
        item.button:SetAttribute("eqdDefault", nil)
    end
    handoff = nil
    report("Select cleanup slot=" .. item.slot .. " default=" ..
        tostring(item.button:GetAttribute("eqdDefault")))
end

local observedButton, owner, pending
local function releaseBindings()
    if not pending or InCombatLockdown() then return end
    -- Only this addon's private frame owns the temporary override.
    ClearOverrideBindings(owner)
    UnregisterStateDriver(owner, "combat")
    pending = false
end

-- EUI_RADIAL<n> is the opener. Quickdraw installs its other two commands
-- only for the latched menu. Resolve them after OnShow, every opening.
local function resolveRoutes()
    local index = view:GetPaletteIndex()
    local name = "EUIQuickdrawButton" .. index
    local button = _G[name]
    if not button or button:GetAttribute("eqdPalette") ~= index
        or not button:GetAttribute("eqdLatched")
        or button:GetAttribute("eqdMode") ~= "ANGULAR" then return end

    local selectKey = button:GetAttribute("eqdConfirm")
    local cancelKey = button:GetAttribute("eqdCancelKey")
    if not cancelKey or cancelKey == "" then cancelKey = "ESCAPE" end
    if not selectKey or selectKey == "" or selectKey == cancelKey then return end
    local selectRoute = GetBindingAction(selectKey, true)
    local cancelRoute = GetBindingAction(cancelKey, true)
    -- Fail closed if another addon took a key or the EUI contract changed.
    local ns = EllesmereUI and EllesmereUI._ModuleNS and EllesmereUI._ModuleNS.EllesmereUIQuickdraw
    local api = ns and ns._qdInternals
    if not api or not api.CONFIRM_BUTTON or not api.CANCEL_BUTTON
        or api.CANCEL_BUTTON == api.CONFIRM_BUTTON then return end
    local prefix = "CLICK " .. name .. ":"
    if selectRoute ~= prefix .. api.CONFIRM_BUTTON or cancelRoute ~= prefix .. api.CANCEL_BUTTON
        or GetBindingAction("ESCAPE", true) ~= cancelRoute then return end
    return button, name, api.CANCEL_BUTTON, selectRoute, cancelRoute, selectKey, cancelKey, api.CONFIRM_BUTTON
end

local function installBindings()
    local button, name, cancelClick, selectRoute, route, selectKey, cancelKey, selectClick = resolveRoutes()
    if not button or selectClick ~= "RightButton" or handoff then return "Unverified EUI bindings" end
    if button:GetAttribute("eqdDefault") ~= nil then return "Existing default preserved" end
    observedButton = button
    local opener = read(GetBindingKey, "EUI_RADIAL" .. view:GetPaletteIndex())
    report("Menu key=" .. opener .. " Select " .. selectKey .. "=" .. selectRoute ..
        " Cancel " .. cancelKey .. "=" .. route)
    local b = GetBindingAction("PAD2", true)
    if b ~= "" and b ~= route then return "B already bound" end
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
    if b == "" then SetOverrideBindingClick(owner, false, "PAD2", name, cancelClick) end
    if GetBindingAction("PAD2", true) ~= route then return "B route unavailable" end
    SetOverrideBindingClick(owner, false, "PAD1", "MelotechEUIQuickdrawSelect", selectClick)
    if GetBindingAction("PAD1", true) ~= "CLICK MelotechEUIQuickdrawSelect:" .. selectClick then
        return "A route unavailable"
    end
    bindings("Open")
end

local function stop(reason)
    if not active then return end
    active = false
    pressedCell, pressedSlot = nil, nil
    local cleared = pcall(releaseBindings)
    listener:Hide()
    local button = observedButton
    observedButton = nil
    local restored = pcall(restorePointer)
    view, target, targetPalette, targetCell = nil, nil, nil, nil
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
    local trial = {}
    active = trial
    probe:SetScript("OnUpdate", update)
    C_Timer.After(trialSeconds, function()
        if active == trial then stop("timeout") end
    end)

    if not pcall(acquire) then return stop("listener unavailable") end
    C_Timer.After(0, function()
        if active ~= trial then return end
        local checked, lost = pcall(blocked)
        if not checked or lost then return stop(lost or "focus check failed") end
        local success, problem = pcall(installBindings)
        if not success or problem then
            stop(success and problem or "cancel setup error")
            return report("Button test skipped. Close normally.", true)
        end
        report("Live test: A selects through Quickdraw. B cancels.", true)
    end)
end

probe:RegisterEvent("PLAYER_LOGIN")
probe:RegisterEvent("PLAYER_REGEN_ENABLED")
probe:RegisterEvent("PLAYER_REGEN_DISABLED")
probe:RegisterEvent("PLAYER_LEAVING_WORLD")
probe:RegisterEvent("PLAYER_LOGOUT")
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
    if targetPalette ~= view:GetPaletteIndex() or targetCell ~= view:CellSlot(slot) then
        return "Menu changed"
    end
    local button, _, _, selectRoute = resolveRoutes()
    if not button or button ~= observedButton then return "Route changed" end
    -- Mirror only the unmoved test from the installed EUI release snippet.
    -- Decline any existing default, cursor motion or changed layout.
    local gx, gy = tonumber(button:GetAttribute("eqdGX")), tonumber(button:GetAttribute("eqdGY"))
    local scale = tonumber(button:GetAttribute("eqdScale")) or 1
    local x, y = GetCursorPosition()
    local uiScale = UIParent:GetEffectiveScale()
    if not gx or not gy or scale <= 0 or uiScale <= 0
        or math.abs(x/uiScale - gx) >= scale or math.abs(y/uiScale - gy) >= scale then
        return "Pointer moved or unknown"
    end
    if button:GetAttribute("eqdDefault") ~= nil then return "Existing default preserved" end
    if button:GetAttribute("eqdShown") ~= view:ShownCount() or not targetCell
        or button:GetAttribute("eqdPal" .. slot) or button:GetAttribute("eqdArmed") then
        return "Unsupported or changed layout"
    end
    return "Stick slot " .. slot .. " | " .. selectRoute, slot
end

local function prepareSelect(click, down)
    local cell, previous = pressedCell, pressedSlot
    pressedCell, pressedSlot = nil, nil
    if click ~= "RightButton" or not active or not pending or InCombatLockdown() or handoff then return end
    local reason, slot = dryCheck()
    if not slot then
        if not down then report("Select skipped: " .. reason, true) end
        return
    end
    if down then
        pressedCell, pressedSlot = targetCell, slot
        return
    end
    if previous ~= slot or cell ~= targetCell then return report("Aim changed. Try A again.", true) end

    local item = {button=observedButton, slot=slot}
    handoff = item
    -- Backstop if the UI interrupts the normal PostClick cleanup.
    C_Timer.After(0, function() if handoff == item then disarm() end end)
    if handoff ~= item then return end
    item.button:SetAttribute("eqdDefault", slot)
    if item.button:GetAttribute("eqdDefault") ~= slot then return disarm() end
    report("Forwarding " .. reason)
    confirm:SetAttribute("clickbutton", item.button)
    confirm:SetAttribute("type", "click")
end

confirm:SetScript("PreClick", function(_, click, down)
    if not pcall(prepareSelect, click, down) then
        pcall(disarm)
        stop("select setup failed")
    end
end)
confirm:SetScript("PostClick", function()
    if not pcall(disarm) then report("Select cleanup failed. Close and reload.", true) end
end)

local function attach()
    if menu then return true end
    if not C_GamePad or not C_GamePad.GetDeviceMappedState then return false end
    menu = locateMenu()
    if not menu then return false end
    menu:HookScript("OnShow", start)
    menu:HookScript("OnHide", function() stop("hidden") end)
    return true
end

-- One diagnostic sample per reload. No bindings, action attributes or EUI writes.
local reader, watching
local function watchCombat()
    if reader or InCombatLockdown() then return end
    reader = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    reader:SetAttribute("_onstate-meqdread", [[
        if newstate ~= "yes" or self:GetAttribute("result") then return end
        self:SetAttribute("result", "API unavailable")
        if not GetGamePadState then return end
        self:SetAttribute("result", "read attempted")
        local state = GetGamePadState()
        local stick = state and state.sticks and state.sticks[2]
        if not stick then
            self:SetAttribute("result", "no right stick")
        elseif type(stick.x) == "number" and type(stick.y) == "number" then
            self:SetAttribute("result", "coordinates available")
        else
            self:SetAttribute("result", "missing coordinates")
        end
    ]])
    RegisterStateDriver(reader, "meqdread", "[combat] yes; no")
    watching = true
    report("Secure stick check armed.")
end

local function finishRead()
    if not watching or InCombatLockdown() then return end
    UnregisterStateDriver(reader, "meqdread")
    watching = false
    if enabled then report("Secure combat stick: " .. (reader:GetAttribute("result") or "no sample")) end
end

probe:RegisterEvent("PLAYER_ENTERING_WORLD")
probe:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then disarm(); releaseBindings(); return finishRead() end
    if event == "PLAYER_LOGIN" then
        report(version .. " loaded.")
        enabled = MelotechEUIQuickdrawDB.enabled == true
        if enabled and attach() then watchCombat() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if enabled and not attach() then report("Quickdraw controller support unavailable.") end
        return
    end
    stop(event)
end)

SLASH_MELOTECHEUIQUICKDRAW1 = "/meqd"
SlashCmdList.MELOTECHEUIQUICKDRAW = function()
    report(version .. " /meqd received.")
    if enabled then
        enabled = false
        MelotechEUIQuickdrawDB.enabled = false
        stop("disabled")
        finishRead()
        return report("Controller support off.", true)
    end
    if not attach() then return report("Quickdraw or gamepad API unavailable.", true) end
    enabled = true
    MelotechEUIQuickdrawDB.enabled = true
    watchCombat()
    bindings("Before")
    report("Controller support on. Open Quickdraw normally. /meqd turns it off.", true)
end
