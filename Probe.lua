local addonName = ...
local version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "unknown"

-- WoW loads the settings entry point on login. Defer all controller frames,
-- secure handlers and game events until the first opt-in.
local function createController()
-- Controller route test. EUI owns the action data and execution.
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
    if announce and db.chat == true then print("|cff66ccffMelotech Quickdraw|r " .. message) end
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

local function findArc()
    for _, child in ipairs({menu:GetChildren()}) do
        local v = child.view
        if type(v) == "table" and v.frame == menu and v.GetSlotWidget and v.ArcGeom and v.SetSelection
            and v.GetSelection and v.AdvanceArc then
            local mode = v:LayoutMode()
            report("Layout " .. mode .. " slots=" .. v:ShownCount())
            if mode == "ARC" and v:ShownCount() > 0 then return v end
            return
        end
    end
end

-- Arm only a verified native ARC claim, never a pointer-owned one.
local observedButton, nest
local function leaveNest()
    if not nest or InCombatLockdown() then return end
    local old = nest
    nest = nil
    if old.button:GetAttribute("eqdArmed") == old.key then
        old.button:SetAttribute("eqdArmed", nil)
        if old.view == view and menu:IsVisible() then view:UpdateNestShown(nil) end
    end
end

local function validChild(slot)
    if not nest or not slot or nest.view ~= view or observedButton ~= nest.button then return false end
    local c = nest.claim
    local _, claim = view:CellSlot(slot)
    return claim == c and view.claims[nest.key] == c and view:ArmedClaim() == nest.key
        and slot > c.base and slot <= c.base + c.n
        and slot <= (observedButton:GetAttribute("eqdTotal") or 0)
end

-- Project concentric rows onto one angular sweep. Compute once on entry.
-- Use each native icon center for the hit test, including overlapping angles.
local function buildSweep(c)
    local sweep = {}
    local span = c.n * math.rad(12)
    for _, row in ipairs(c.rows) do span = math.max(span, row.n * row.step) end
    for j = 1, c.n do
        local radius, theta = view:ChildRingPos(c, j)
        if not radius or not theta then return end
        sweep[j] = {radius=radius, theta=theta, index=c.base+j,
            offset=(theta - c.angle + math.pi) % (2*math.pi) - math.pi}
    end
    table.sort(sweep, function(a,b)
        if a.offset == b.offset then return a.index < b.index end
        return a.offset < b.offset
    end)
    return sweep, math.min(span, 2*math.pi)
end

local function showNest(slot)
    local button = observedButton
    if not button or InCombatLockdown() or not view.claims or not slot
        or not view.HitTest or not view.ArmedClaim or not view.UpdateNestShown
        or button:GetAttribute("eqdArmed") or not button:GetAttribute("eqdPal" .. slot) then return end
    for key, c in ipairs(view.claims) do
        if c.parent == slot and c.rows and #c.rows > 0 and c.n > 0 and c.base
            and button:GetAttribute("eqdGBase" .. key) == c.base
            and button:GetAttribute("eqdGNum" .. key) == c.n
            and button:GetAttribute("eqdCRows" .. key) == #c.rows then
            nest = {view=view, button=button, key=key, claim=c}
            button:SetAttribute("eqdArmed", key)
            view:UpdateNestShown(slot)
            report("Nest parent=" .. slot .. " children=" .. c.n .. " rings=" .. #c.rows)
            return
        end
    end
end

local function pointerAtOrigin(button)
    local gx, gy = tonumber(button:GetAttribute("eqdGX")), tonumber(button:GetAttribute("eqdGY"))
    local scale = tonumber(button:GetAttribute("eqdScale")) or 1
    local x, y = GetCursorPosition()
    local uiScale = UIParent:GetEffectiveScale()
    if not gx or not gy or scale <= 0 or uiScale <= 0 then return false end
    x, y = x/uiScale, y/uiScale
    if math.abs(x-gx) < scale and math.abs(y-gy) < scale then return true end
    -- Forever can hide the pointer away from both the origin and screen center.
    -- Accept one stable hidden position, only after a real stick preview.
    if active.mouseOpen and target and not active.combat and not button:GetAttribute("eqdFixed")
        and IsCursorVisible() == false then
        if not active.hiddenX then
            active.hiddenX, active.hiddenY = x, y
        elseif math.abs(x-active.hiddenX) >= scale or math.abs(y-active.hiddenY) >= scale then
            return false
        end
        return true, x, y
    end
    return false
end

local function retainHighlight()
    local selected = view:GetSelection()
    if selected == target then return true end
    if active.combat or not observedButton or observedButton:GetAttribute("eqdFixed") then return end
    local stationary, snapX = pointerAtOrigin(observedButton)
    if stationary and (selected == nil or snapX) then
        view:SetSelection(target)
        return view:GetSelection() == target
    end
end

local function aimedSlot(stick)
    local nextSlot
    -- Ignore the return spring and small drift while the thumb moves to A.
    -- Never carry a selection across menus or a changed slot assignment.
    if stick.len < 0.35 then
        if target and view:GetPaletteIndex() == targetPalette and (target <= view:ShownCount() or validChild(target))
            and view:CellSlot(target) == targetCell then
            local widget = view:GetSlotWidget(target)
            if widget and widget:IsVisible() and retainHighlight() then return target end
        end
        return nil
    end
    if nest and nest.entered and not active.combat then
        if view:ArmedClaim() ~= nest.key or view.claims[nest.key] ~= nest.claim then return end
        local c, theta = nest.claim, math.atan2(stick.x, stick.y)
        local index
        if #c.rows == 1 then
            index = view:HitTest(theta, c.rows[1].radius)
        elseif nest.sweep then
            local offset = (theta - c.angle + math.pi) % (2*math.pi) - math.pi
            if math.abs(offset) > math.max(math.pi/2, nest.span/2) then return end
            local pos = 1 + math.floor((offset / nest.span + 0.5) * c.n)
            local item = nest.sweep[math.max(1, math.min(pos, c.n))]
            index = view:HitTest(item.theta, item.radius)
            if index ~= item.index then return end
        end
        if validChild(index) then
            local widget = view:GetSlotWidget(index)
            if widget and widget:IsVisible() then return index end
        end
        return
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
    local nextSlot
    if active.secureAim and active.combat then
        -- Paint only the slot the protected handler can confirm, including
        -- after centering. Never feed the visual selection into secure code.
        local header = active.secureAim
        if header:GetAttribute("palette") == view:GetPaletteIndex() then
            local retained = header:GetAttribute("retained")
            local widget = retained and retained <= view:ShownCount() and view:GetSlotWidget(retained)
            if widget and widget:IsVisible() then nextSlot = retained end
        end
    else
        if nest and not nest.entered and not active.combat and stick.len < 0.35 then
            nest.entered = true
            local c = nest.claim
            if #c.rows > 1 and c.angle and view.ChildRingPos then
                nest.sweep, nest.span = buildSweep(c)
            end
        end
        nextSlot = aimedSlot(stick)
        if not active.combat and observedButton then
            if nest and not nest.entered and nextSlot ~= nest.claim.parent then leaveNest() end
            if nest and nest.entered then
                if not nextSlot and stick.len >= 0.35 then
                    leaveNest()
                    restorePointer()
                    return
                end
            elseif not nest and nextSlot ~= target then
                showNest(nextSlot)
            end
        end
    end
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
    if item.x then
        local b = item.button
        if b:GetAttribute("eqdGX") == item.x then b:SetAttribute("eqdGX", item.gx) end
        if b:GetAttribute("eqdGY") == item.y then b:SetAttribute("eqdGY", item.gy) end
    end
    handoff = nil
    report("Select cleanup slot=" .. item.slot .. " default=" ..
        tostring(item.button:GetAttribute("eqdDefault")))
end

local owner, pending
local function releaseBindings()
    if not pending or InCombatLockdown() then return end
    -- Only this addon's private frame owns the temporary override.
    ClearOverrideBindings(owner)
    UnregisterStateDriver(owner, "combat")
    pending = false
end

-- EUI_RADIAL<n> is the opener. Quickdraw installs its other two commands
-- only for the latched menu. Resolve them after OnShow, every opening.
local function resolveRoutes(arc)
    local index = (arc or view):GetPaletteIndex()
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

-- Record only the first mapped A/B press per opening, using the existing
-- sample cadence. These observations never claim input or change cursor mode.
local function traceCursor(phase)
    report(phase .. " visible=" .. read(IsCursorVisible)
        .. " padCursor=" .. read(IsGamePadCursorControlEnabled)
        .. " shift=" .. read(IsShiftKeyDown) .. " ctrl=" .. read(IsControlKeyDown)
        .. " alt=" .. read(IsAltKeyDown))
end

local function mappedIndex(key)
    local index = tonumber(read(C_GamePad.ButtonBindingToIndex, key))
    if index and index >= 0 then return index + 1 end
end

local function traceButtons(token, buttons)
    if token.traceA and buttons[token.traceA] then
        token.traceA = nil
        traceCursor("A held")
        bindings("A held")
    end
    if token.traceB and buttons[token.traceB] then
        token.traceB = nil
        traceCursor("B held")
        bindings("B held")
    end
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
    active.traceA = mappedIndex("PAD1")
    active.traceB = mappedIndex("PAD2")
    report("Fixed=" .. read(button.GetAttribute, button, "eqdFixed")
        .. " A/B=" .. tostring(active.traceA) .. "/" .. tostring(active.traceB)
        .. " cursor clicks=" .. read(GetCVar, "GamePadCursorLeftClick")
        .. "/" .. read(GetCVar, "GamePadCursorRightClick"))
    bindings("Open")
end

-- ConsolePort's radial controller documents the observed event order:
-- https://github.com/seblindfors/ConsolePort/blob/3aeaa652b028198934b03e8790ae34e0f09df2b1/ConsolePort/Controller/Radial.lua#L29-L33
-- Forever experiment: pass movement, intercept only the following camera event.
-- Both propagation flags stay fixed throughout combat.
local function stickFrame(layer, pass)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata(layer)
    frame:SetPropagateKeyboardInput(pass)
    frame:EnableGamePadStick(true)
    return frame
end

local observer = stickFrame("BACKGROUND", true)
local camera = stickFrame("TOOLTIP", false)
local movementDue, cameraDue
local function resetSequence()
    movementDue, cameraDue = false, false
    camera:Hide()
end

local function releaseSticks()
    observer:Hide()
    resetSequence()
end

local function countInput(key)
    counts[key] = (counts[key] or 0) + 1
end

observer:SetScript("OnGamePadStick", function(_, stick, _, _, length)
    if not active or not active.combat then return end
    countInput(stick)
    if stick == "Left" then
        movementDue = true
    elseif stick == "Movement" then
        movementDue = false
        if cameraDue then camera:Show() end
    elseif stick == "Right" and length and length > 0 then
        cameraDue = true
        if not movementDue then camera:Show() end
    elseif stick == "Camera" then
        resetSequence()
    end
end)

camera:SetScript("OnGamePadStick", function(_, stick)
    if not active or not active.combat then return resetSequence() end
    countInput("caught-" .. stick)
    if stick == "Camera" then
        resetSequence()
    elseif stick == "Movement" or stick == "Left" then
        -- Unexpected ordering. Give movement priority for this opening.
        releaseSticks()
        report("Combat stick order mismatch.")
    end
end)

local combatOpening
local function recordInterruption(token, phase)
    if combatOpening ~= token or not token.secureAim then return end
    local map = WorldMapFrame
    local header = token.secureAim
    local palette = token.button:GetAttribute("eqdPalette")
    local bound = GetBindingAction("PAD1", true) == "CLICK MelotechQuickdrawCombatA" .. palette .. ":RightButton"
    report("Focus " .. phase .. " map=" .. read(map and map.IsVisible, map)
        .. " protected=" .. read(map and map.IsProtected, map)
        .. " guard=" .. tostring(header:GetAttribute("mapGuard"))
        .. " A=" .. tostring(bound) .. " retained=" .. tostring(header:GetAttribute("retained"))
        .. " latched=" .. tostring(token.button:GetAttribute("eqdLatched")))
end

-- Observe the binding after the map releases focus without polling while hidden.
local watchedMap, resumeAfterMap, stop
local function watchMapReturn(token)
    local map = WorldMapFrame
    if not map or not map:IsVisible() then return end
    token.mapInterrupted = true
    if watchedMap == map then return end
    map:HookScript("OnHide", function()
        local opening = combatOpening
        if not opening or not opening.mapInterrupted then return end
        opening.mapInterrupted = nil
        C_Timer.After(0, function()
            if opening ~= combatOpening or active then return end
            pcall(recordInterruption, opening, "map closed")
            local ok, resumed = pcall(resumeAfterMap, opening)
            if not ok and active == opening then stop("map return failed") end
            if not ok or not resumed then report("Quickdraw paused. Cancel with B.", true) end
        end)
    end)
    watchedMap = map
end

stop = function(reason)
    if not active then return end
    local token = active
    local warn = active.combat and active.secureAim and (reason == "other window" or reason == "typing")
    active = false
    releaseSticks()
    pressedCell, pressedSlot = nil, nil
    local cleared = pcall(releaseBindings)
    listener:Hide()
    local button = observedButton
    observedButton = nil
    if nest then pcall(leaveNest) end
    local restored = pcall(restorePointer)
    view, target, targetPalette, targetCell = nil, nil, nil, nil
    probe:SetScript("OnUpdate", nil)
    if warn then
        report("Quickdraw paused. Avoid A until the highlight returns.", true)
        pcall(recordInterruption, token, "interrupted")
        pcall(watchMapReturn, token)
        C_Timer.After(0.35, function() pcall(recordInterruption, token, "settled") end)
    end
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
            if enabled and not active and not menu:IsVisible() then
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

local function blocked(inCombat)
    if not visible(menu) then return "hidden" end
    if InCombatLockdown() and not inCombat then return "combat" end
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
    if state.buttons and (active.traceA or active.traceB) then
        pcall(traceButtons, active, state.buttons)
    end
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
    if movementDue or cameraDue then resetSequence() end
    if GetTime() >= deadline then return stop("timeout") end
    local okFocus, reason = pcall(blocked, active and active.combat)
    if not okFocus then return stop("focus check failed") end
    if reason then return stop(reason) end

    -- The secure sample is authoritative. Paint a change on the first
    -- focused frame, independently of the slower diagnostic sampling.
    if active.combat and active.secureAim then
        local header = active.secureAim
        if header:GetAttribute("palette") == nil then return stop("secure aim ended") end
        if header:GetAttribute("retained") ~= target and not pcall(preview) then
            return stop("preview failed")
        end
    end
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

local function beginTrial(arc, trial)
    view = arc
    counts = {}
    elapsed, samples, peak = 0, 0, 0
    leftPeak, speedPeak, deadline = 0, nil, GetTime() + trialSeconds
    active = trial
    probe:SetScript("OnUpdate", update)
    C_Timer.After(trialSeconds, function()
        if active == trial then stop("timeout") end
    end)

    return trial
end

-- EUI stamps eqdOwner before eqdLatched and clears the cancel frame's
-- bindings on teardown. Add only a non-priority alias on that same owner.
local combatHeader, wrapped, sampling = nil, {}, false
-- The protected click reads hardware state directly. A visual highlight
-- from ordinary Lua is never used as authority for a combat action.
-- Forever's SecureStateDriver resolves changed attributes on its own
-- schedule. Only this private header requests another sample, only while
-- Quickdraw owns the latched palette. No insecure writes during combat.
local sampleAim = [[
    if not newstate then return end
    local index = self:GetAttribute("palette")
    if not index then return end
    local proxy = self:GetFrameRef("select" .. index)
    local menu = proxy and proxy:GetFrameRef("menu")
    local cancel = menu and menu:GetFrameRef("cancel")
    local remaining = self:GetAttribute("remaining") or 0
    local map = self:GetFrameRef("worldMap")
    if (map and map:IsVisible()) or newstate ~= "pulse" or not self:GetAttribute("ready") or remaining <= 0
        or not cancel or cancel:GetAttribute("eqdOwner") ~= index
        or not menu:GetAttribute("eqdLatched") or not menu:GetAttribute("eqdFull")
        or menu:GetAttribute("eqdMode") ~= "ANGULAR" then
        self:SetAttribute("retained", nil)
        self:SetAttribute("palette", nil)
        return
    end
    local pad = GetGamePadState()
    local stick = pad and pad.sticks and pad.sticks[2]
    local n = tonumber(menu:GetAttribute("eqdShown"))
    local step = tonumber(menu:GetAttribute("eqdStepDeg"))
    local start = tonumber(menu:GetAttribute("eqdStartDeg"))
    if not stick or not stick.len or not n or n < 1 or not step or step <= 0 or not start then
        self:SetAttribute("retained", nil)
    elseif stick.len >= 0.35 then
        local slot = 1 + floor((atan2(stick.x, stick.y) - start) / step + 0.5) % n
        if menu:GetAttribute("eqdPal" .. slot) then slot = nil end
        self:SetAttribute("retained", slot)
    end
    self:SetAttribute("remaining", remaining - 1)
    self:SetAttribute("state-meqdaim", nil)
]]

local selectDownUp = [[
    self:SetAttribute("type", nil)
    local previous = self:GetAttribute("aim")
    self:SetAttribute("aim", nil)
    local map = control:GetFrameRef("worldMap")
    if map and map:IsVisible() then return false end
    local menu = self:GetFrameRef("menu")
    if not menu or not control:GetAttribute("ready") or not control:GetAttribute("allowA")
        or button ~= "RightButton" or not SecureCmdOptionParse("[combat] yes")
        or not menu:GetAttribute("eqdLatched") or menu:GetAttribute("eqdMode") ~= "ANGULAR"
        or not menu:GetAttribute("eqdFull") or menu:GetAttribute("eqdArmed")
        or menu:GetAttribute("eqdDefault") ~= nil then return false end
    local cancel = menu:GetFrameRef("cancel")
    if not cancel or cancel:GetAttribute("eqdOwner") ~= menu:GetAttribute("eqdPalette") then return false end
    local n = tonumber(menu:GetAttribute("eqdShown"))
    local step = tonumber(menu:GetAttribute("eqdStepDeg"))
    local start = tonumber(menu:GetAttribute("eqdStartDeg"))
    local gamepad = GetGamePadState()
    local stick = gamepad and gamepad.sticks and gamepad.sticks[2]
    if not stick or not stick.len or not n or n < 1 or not step or step <= 0 or not start then return false end
    local slot
    if stick.len >= 0.35 then
        slot = 1 + floor((atan2(stick.x, stick.y) - start) / step + 0.5) % n
    else
        slot = control:GetAttribute("retained")
    end
    if control:GetAttribute("palette") ~= menu:GetAttribute("eqdPalette")
        or slot ~= control:GetAttribute("retained") then return false end
    if not slot or slot > n or menu:GetAttribute("eqdPal" .. slot) then return false end
    local ui = menu:GetFrameRef("ui")
    local gx, gy = menu:GetAttribute("eqdGX"), menu:GetAttribute("eqdGY")
    if not ui or not gx or not gy then return false end
    local x, y = ui:GetMousePosition()
    local scale = tonumber(menu:GetAttribute("eqdScale")) or 1
    if not x or not y or abs(x * ui:GetWidth() - gx) >= scale
        or abs(y * ui:GetHeight() - gy) >= scale then return false end
    if down then
        self:SetAttribute("aim", slot)
        return false
    end
    if previous ~= slot then return false end
    menu:SetAttribute("eqdDefault", slot)
    self:SetAttribute("type", "click")
    return nil, slot
]]
local selectDone = [[
    self:SetAttribute("type", nil)
    local menu = self:GetFrameRef("menu")
    if menu:GetAttribute("eqdDefault") == message then menu:SetAttribute("eqdDefault", nil) end
]]

local function prepareCombatA(index, button)
    local proxy = CreateFrame("Button", "MelotechQuickdrawCombatA" .. index, UIParent, "SecureActionButtonTemplate")
    proxy:EnableMouse(false)
    proxy:RegisterForClicks("AnyDown", "AnyUp")
    proxy:SetAttribute("useOnKeyDown", false)
    proxy:SetAttribute("clickbutton", button)
    SecureHandlerSetFrameRef(proxy, "menu", button)
    SecureHandlerWrapScript(proxy, "OnClick", combatHeader, selectDownUp, selectDone)
    SecureHandlerSetFrameRef(combatHeader, "select" .. index, proxy)
end

local combatCancel = [[
    if not down or not control:GetAttribute("ready") then return end
    -- Cancel and Select presses still have a latch until their release.
    if button == control:GetAttribute("cancelClick") or button == control:GetAttribute("selectClick") then return end
    if not self:GetAttribute("eqdLatched") or self:GetAttribute("eqdMode") ~= "ANGULAR" then return end
    control:SetAttribute("stage", "latched")
    if SecureCmdOptionParse("[combat] yes; no") ~= "yes" then return end
    control:SetAttribute("stage", "combat")
    local selectKey = self:GetAttribute("eqdConfirm")
    if not selectKey or selectKey == "PAD2" or self:GetAttribute("eqdCancelKey") == "PAD2" then return end
    control:SetAttribute("stage", "checking owner")
    local cancel = self:GetFrameRef("cancel")
    local index = self:GetAttribute("eqdPalette")
    if not cancel or not index or cancel:GetAttribute("eqdOwner") ~= index then return end
    control:SetAttribute("stage", "binding")
    cancel:SetBindingClick(false, "PAD2", self, control:GetAttribute("cancelClick"))
    control:SetAttribute("stage", "requested")
    local proxy = control:GetFrameRef("select" .. index)
    if not proxy or not control:GetAttribute("allowA") or selectKey == "PAD1"
        or self:GetAttribute("eqdCancelKey") == "PAD1" or not self:GetAttribute("eqdFull")
        or self:GetAttribute("eqdDefault") ~= nil then return end
    control:SetAttribute("retained", nil)
    control:SetAttribute("palette", index)
    control:SetAttribute("remaining", 90)
    control:SetAttribute("state-meqdaim", nil)
    proxy:SetAttribute("aim", nil)
    proxy:SetAttribute("type", nil)
    cancel:SetBindingClick(false, "PAD1", proxy, "RightButton")
]]

local function configureCombat()
    if InCombatLockdown() then return end
    -- Quickdraw still owns B if combat ended with its menu open.
    if enabled and combatOpening and combatOpening.button and visible(menu) then return end
    if combatHeader then combatHeader:SetAttribute("ready", nil) end
    if not enabled or not menu or not SecureHandlerWrapScript then return end
    local ns = EllesmereUI and EllesmereUI._ModuleNS and EllesmereUI._ModuleNS.EllesmereUIQuickdraw
    local api = ns and ns._qdInternals
    if not api or type(api.secureButtons) ~= "table" or not api.CANCEL_BUTTON
        or api.CANCEL_BUTTON == api.CONFIRM_BUTTON or GetBindingAction("PAD2", true) ~= "" then return end
    if not combatHeader then
        combatHeader = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        combatHeader:SetAttribute("_onstate-meqdaim", sampleAim)
    end
    if not sampling then
        RegisterStateDriver(combatHeader, "meqdaim", "[combat] pulse; off")
        sampling = true
    end
    -- Only already-protected frames are readable from secure code in combat.
    -- Never change the protection status or load the map on our own.
    local map = WorldMapFrame
    if map and map.IsProtected and map:IsProtected() and not combatHeader:GetAttribute("mapGuard") then
        SecureHandlerSetFrameRef(combatHeader, "worldMap", map)
        combatHeader:SetAttribute("mapGuard", true)
    end
    combatHeader:SetAttribute("cancelClick", api.CANCEL_BUTTON)
    combatHeader:SetAttribute("selectClick", api.CONFIRM_BUTTON)
    combatHeader:SetAttribute("allowA", api.CONFIRM_BUTTON == "RightButton" and GetBindingAction("PAD1", true) == "")
    for index, button in pairs(api.secureButtons) do
        if type(index) == "number" and button == _G["EUIQuickdrawButton" .. index] and not wrapped[button] then
            -- EUI has finished its secure OnClick by PostClick. Leave its handler intact.
            SecureHandlerWrapScript(button, "PostClick", combatHeader, combatCancel)
            wrapped[button] = true
            if not pcall(prepareCombatA, index, button) then report("Combat A setup unavailable.") end
            report("Combat buttons prepared for menu " .. index)
        end
    end
    combatHeader:SetAttribute("stage", "waiting")
    combatHeader:SetAttribute("ready", true)
end

local function refreshCombat()
    if not pcall(configureCombat) then report("Combat B setup unavailable.") end
end

-- Observe EUI's actual routes after the secure click.
-- Native bindings may return when the map closes. Resume the original
-- opening only, using the same deadline, timer and secure selection.
resumeAfterMap = function(token)
    if not enabled or not InCombatLockdown() or blocked(true) or GetTime() >= deadline then return end
    local arc = findArc()
    if not arc or arc ~= token.arc or token.secureAim:GetAttribute("palette") ~= arc:GetPaletteIndex() then return end
    local button, _, _, _, cancel = resolveRoutes(arc)
    if not button or button ~= token.button or GetBindingAction("PAD2", true) ~= cancel
        or GetBindingAction("PAD1", true) ~= token.aRoute then return end
    view, active = arc, token
    elapsed = 0
    preview()
    resetSequence()
    observer:Show()
    probe:SetScript("OnUpdate", update)
    report("Combat preview resumed. Slot=" .. tostring(target))
    return true
end

local function inspectCombat(token)
    if token ~= combatOpening or not enabled or not InCombatLockdown() or not visible(menu) then return end
    report("Combat B stage=" .. tostring(combatHeader and combatHeader:GetAttribute("stage"))
        .. " ready=" .. tostring(combatHeader and combatHeader:GetAttribute("ready")))
    local arc = findArc()
    if not arc then return report("Combat: no supported arc.") end
    local button, _, _, selectRoute, cancelRoute = resolveRoutes(arc)
    if not button then return report("Combat: native routes unverified.") end
    token.button = button
    report("Combat Select=" .. selectRoute .. " Cancel=" .. cancelRoute .. " B=" .. GetBindingAction("PAD2", true))
    if active or blocked(true) or GetBindingAction("PAD2", true) ~= cancelRoute then return end
    token.combat = true
    beginTrial(arc, token)
    resetSequence()
    observer:Show()
    local a = GetBindingAction("PAD1", true)
    report("Combat A=" .. a)
    if a == "CLICK MelotechQuickdrawCombatA" .. arc:GetPaletteIndex() .. ":RightButton" then
        token.arc, token.aRoute = arc, a
        token.secureAim = combatHeader
        report("Wait for the highlight, release the stick, then press A. B cancels.", true)
    else
        report("Combat preview only. B cancels.", true)
    end
end

local function closed()
    if not enabled then return end
    local token = combatOpening
    combatOpening = nil
    stop("hidden")
    if token and token.button and enabled then
        local button = token.button
        if token.secureAim then report("Secure samples=" .. (90 - (token.secureAim:GetAttribute("remaining") or 90))) end
        report("Combat close reason=" .. read(button.GetAttribute, button, "eqdWhy")
            .. " slot=" .. read(button.GetAttribute, button, "eqdIdx"))
        C_Timer.After(0, function()
            if enabled and not combatOpening and not active then
                report("Combat default after close=" .. read(button.GetAttribute, button, "eqdDefault"))
                bindings("After combat close")
                refreshCombat()
            end
        end)
    end
end

local function start()
    if not enabled or active then return end
    if InCombatLockdown() then
        local token = {}
        combatOpening = token
        C_Timer.After(0, function()
            if not pcall(inspectCombat, token) then
                if active == token then stop("combat setup failed") end
                report("Combat route check failed.")
            end
        end)
        return
    end
    traceCursor("Quickdraw opened")
    local ok, reason = pcall(blocked)
    if not ok then return report("Skipped (focus check failed).") end
    if reason then return report("Skipped (" .. reason .. ").") end

    local found, arc = pcall(findArc)
    if not found or not arc then
        return report("No supported Quickdraw arc found.", true)
    end
    local trial = beginTrial(arc, {mouseOpen=read(IsCursorVisible) == "true"})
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

-- Validate the highlighted slot before forwarding a hardware click.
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
    if not slot then
        return "No direction target=" .. tostring(target) .. " highlight=" .. tostring(view:GetSelection())
            .. " origin=" .. tostring(observedButton and pointerAtOrigin(observedButton))
    end
    if slot ~= target or slot ~= view:GetSelection() then return "Aim and highlight differ" end
    if targetPalette ~= view:GetPaletteIndex() or targetCell ~= view:CellSlot(slot) then
        return "Menu changed"
    end
    local button, _, _, selectRoute = resolveRoutes()
    if not button or button ~= observedButton then return "Route changed" end
    -- Mirror only the unmoved test from the installed EUI release snippet.
    -- Decline any existing default, cursor motion or changed layout.
    local stationary, snapX, snapY = pointerAtOrigin(button)
    if not stationary then
        return "Pointer moved or unknown"
    end
    if button:GetAttribute("eqdDefault") ~= nil then return "Existing default preserved" end
    if button:GetAttribute("eqdShown") ~= view:ShownCount() or not targetCell
        or button:GetAttribute("eqdPal" .. slot)
        or ((button:GetAttribute("eqdArmed") or slot > view:ShownCount()) and not validChild(slot)) then
        return "Unsupported or changed layout"
    end
    return "Stick slot " .. slot .. " | " .. selectRoute, slot, snapX, snapY
end

local function prepareSelect(click, down)
    local cell, previous = pressedCell, pressedSlot
    pressedCell, pressedSlot = nil, nil
    if click ~= "RightButton" or not active or not pending or InCombatLockdown() or handoff then return end
    local reason, slot, snapX, snapY = dryCheck()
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
    if snapX then
        -- Match the native unmoved test for this one hardware release only.
        local b = item.button
        item.gx, item.gy = b:GetAttribute("eqdGX"), b:GetAttribute("eqdGY")
        item.x, item.y = snapX, snapY
        b:SetAttribute("eqdGX", snapX)
        b:SetAttribute("eqdGY", snapY)
        if b:GetAttribute("eqdGX") ~= snapX or b:GetAttribute("eqdGY") ~= snapY then return disarm() end
        report("Hidden pointer handoff")
    end
    item.button:SetAttribute("eqdDefault", slot)
    if item.button:GetAttribute("eqdDefault") ~= slot then return disarm() end
    report("Forwarding " .. reason)
    confirm:SetAttribute("clickbutton", item.button)
    confirm:SetAttribute("type", "click")
end

confirm:SetScript("PreClick", function(_, click, down)
    if active and down then traceCursor("A received") end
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
    menu:HookScript("OnHide", closed)
    return true
end

probe:SetScript("OnEvent", function(_, event)
    if event == "UPDATE_BINDINGS" then
        if not pending then refreshCombat() end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if nest then pcall(leaveNest) end
        releaseSticks()
        if active and active.combat then
            local ok, reason = pcall(blocked)
            if not ok or reason or GetTime() >= deadline then
                stop("combat ended without focus")
            else
                -- Keep this preview and its original deadline. No mid-menu A binding.
                active.combat = false
                if pcall(acquire) then
                    report("Combat ended. Stick listener resumed.")
                else
                    stop("listener unavailable")
                end
            end
        end
        disarm()
        releaseBindings()
        return refreshCombat()
    end
    if event == "PLAYER_ENTERING_WORLD" then
        if enabled and not attach() then report("Quickdraw controller support unavailable.") end
        refreshCombat()
        return
    end
    stop(event)
end)

return function(on)
    if on == enabled then return end
    enabled = on
    if on then
        report(version .. " loaded.")
        probe:RegisterEvent("PLAYER_REGEN_ENABLED")
        probe:RegisterEvent("PLAYER_REGEN_DISABLED")
        probe:RegisterEvent("PLAYER_LEAVING_WORLD")
        probe:RegisterEvent("PLAYER_LOGOUT")
        probe:RegisterEvent("PLAYER_ENTERING_WORLD")
        probe:RegisterEvent("UPDATE_BINDINGS")
        attach()
        refreshCombat()
        report("Controller support on.", true)
    else
        probe:UnregisterAllEvents()
        combatOpening = nil
        stop("disabled")
        disarm()
        releaseBindings()
        if combatHeader then
            combatHeader:SetAttribute("ready", nil)
            combatHeader:SetAttribute("allowA", nil)
            combatHeader:SetAttribute("palette", nil)
            combatHeader:SetAttribute("retained", nil)
            if sampling then
                UnregisterStateDriver(combatHeader, "meqdaim")
                sampling = false
            end
        end
        report("Controller support off.", true)
    end
end
end

local panel = CreateFrame("Frame")
panel:Hide()
local db, controller
local enabledVariable = addonName .. "_Enabled"

local function setEnabled(on)
    if InCombatLockdown() then
        Settings.NotifyUpdate(enabledVariable)
        return
    end
    if on and not controller then controller = createController() end
    db.enabled = on
    if controller then controller(on) end
end

-- Forever's FocusContainer looks for focusable rows in the settings list.
-- Native rows also provide gamepad navigation when the controller is off.
local function registerOptions()
    local category = Settings.RegisterVerticalLayoutCategory("Melotech EUI Quickdraw")
    local enabled = Settings.RegisterProxySetting(category, enabledVariable, Settings.VarType.Boolean,
        "Enable gamepad support", false, function() return db.enabled end, setEnabled)
    Settings.CreateCheckbox(category, enabled,
        "Use the right stick to aim, A to select and B to cancel. Change outside combat. Beta " .. version)
    local chat = Settings.RegisterProxySetting(category, addonName .. "_Chat", Settings.VarType.Boolean,
        "Show diagnostic messages in chat", false, function() return db.chat end,
        function(on) db.chat = on end)
    Settings.CreateCheckbox(category, chat, "Only affects Melotech Quickdraw messages.")
    Settings.RegisterAddOnCategory(category)
end

SLASH_MELOTECHEUIQUICKDRAW1 = "/meqd"
SlashCmdList.MELOTECHEUIQUICKDRAW = function()
    if db and not InCombatLockdown() then
        setEnabled(not db.enabled)
        Settings.NotifyUpdate(enabledVariable)
    end
end

panel:RegisterEvent("PLAYER_LOGIN")
panel:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if type(MelotechEUIQuickdrawDB) ~= "table" then MelotechEUIQuickdrawDB = {} end
    db = MelotechEUIQuickdrawDB
    db.enabled = db.enabled == true
    db.chat = db.chat == true
    registerOptions()
    if db.enabled then
        if InCombatLockdown() then
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
            self:SetScript("OnEvent", function()
                self:UnregisterAllEvents()
                if db.enabled then setEnabled(true) end
            end)
        else
            setEnabled(true)
        end
    end
end)
