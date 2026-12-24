local addonName = ...
local version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "unknown"

-- WoW loads the settings entry point on login. Defer all controller frames,
-- secure handlers and game events until the first opt-in.
local function createController()
local listener = CreateFrame("Frame", nil, UIParent)
listener:Hide()
listener:SetSize(1, 1)
listener:SetPoint("CENTER")
local events = CreateFrame("Frame")
local deadline
local menu, enabled, active
local elapsed

local function report(message)
    if MelotechEUIQuickdrawDB.chat then print("|cff66ccffMelotech Quickdraw|r " .. message) end
end

-- Internal Quickdraw view methods, verified against the installed module.
-- SetSelection paints the preview. Secure confirmation still uses the cursor.
local view, target, targetPalette, targetCell
local menuSeconds = 20

-- Stick navigation uses radians and EUI's existing geometry. No binding,
-- profile, action or frame ownership here. Secure handlers use degrees.
local deadZone = 0.35
local turn = 2 * math.pi

local function arcSlot(theta, n, step, start, full)
    if n < 1 then return end
    if n == 1 or step <= 0 then return 1 end
    local offset = (theta - start + step / 2) % turn
    local index = math.floor(offset / step) + 1
    if index <= n then return index end
    if full then return 1 end
end

local function angleOffset(theta, center)
    return (theta - center + math.pi) % turn - math.pi
end

-- Project concentric rows onto one angular sweep. Compute once on entry.
-- Use each native icon center for the hit test, including overlapping angles.
local function buildSweep(geometry, c)
    local sweep = {}
    local span = c.n * math.rad(12)
    for _, row in ipairs(c.rows) do span = math.max(span, row.n * row.step) end
    for j = 1, c.n do
        local radius, theta = geometry:ChildRingPos(c, j)
        if not radius or not theta then return end
        sweep[j] = {radius=radius, theta=theta, index=c.base+j,
            offset=angleOffset(theta, c.angle)}
    end
    table.sort(sweep, function(a,b)
        if a.offset == b.offset then return a.index < b.index end
        return a.offset < b.offset
    end)
    return sweep, math.min(span, turn)
end

local function childSlot(geometry, branch, theta)
    local c = branch.claim
    if #c.rows == 1 then return geometry:HitTest(theta, c.rows[1].radius) end
    if not branch.sweep then return end
    local offset = angleOffset(theta, c.angle)
    if math.abs(offset) > math.max(math.pi/2, branch.span/2) then return end
    local pos = 1 + math.floor((offset / branch.span + 0.5) * c.n)
    local item = branch.sweep[math.max(1, math.min(pos, c.n))]
    if geometry:HitTest(item.theta, item.radius) == item.index then return item.index end
end

-- Resolve on demand so module initialization and menu rebuilds remain EUI-owned.
local function quickdrawAPI()
    local registry = EllesmereUI and EllesmereUI._ModuleNS
    local module = registry and registry.EllesmereUIQuickdraw
    return module and module._qdInternals
end

local function visibleSlot(index)
    local widget = index and view:GetSlotWidget(index)
    if widget and widget:IsVisible() then return index end
end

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
    -- Ignore the return spring and small drift while the thumb moves to A.
    -- Never carry a selection across menus or a changed slot assignment.
    if stick.len < deadZone then
        if target and view:GetPaletteIndex() == targetPalette and (target <= view:ShownCount() or validChild(target))
            and view:CellSlot(target) == targetCell then
            if visibleSlot(target) and retainHighlight() then return target end
        end
        return nil
    end
    if nest and nest.entered and not active.combat then
        if view:ArmedClaim() ~= nest.key or view.claims[nest.key] ~= nest.claim then return end
        local index = childSlot(view, nest, math.atan2(stick.x, stick.y))
        if validChild(index) then return visibleSlot(index) end
        return
    end
    local n = view:ShownCount()
    return visibleSlot(arcSlot(math.atan2(stick.x, stick.y), n, view:ArcGeom(n)))
end

local function preview(stick)
    local nextSlot
    if active.secureAim and active.combat then
        -- Paint only the slot the protected handler can confirm, including
        -- after centering. Never feed the visual selection into secure code.
        local header = active.secureAim
        if header:GetAttribute("palette") == view:GetPaletteIndex() then
            local retained = header:GetAttribute("retained")
            local key = header:GetAttribute("branch")
            if key then
                local c = view.claims and view.claims[key]
                if c and view:ArmedClaim() == key and retained and (retained == c.parent
                    or (retained > c.base and retained <= c.base + c.n)) then
                    view:UpdateNestShown(c.parent)
                    nextSlot = visibleSlot(retained)
                end
            elseif retained and retained <= view:ShownCount() then
                nextSlot = visibleSlot(retained)
            end
        end
    else
        if nest and not nest.entered and not active.combat and stick.len < deadZone then
            nest.entered = true
            local c = nest.claim
            if #c.rows > 1 and c.angle and view.ChildRingPos then
                nest.sweep, nest.span = buildSweep(view, c)
            end
        end
        nextSlot = aimedSlot(stick)
        if not active.combat and observedButton then
            if nest and not nest.entered and nextSlot ~= nest.claim.parent then leaveNest() end
            if nest and nest.entered then
                if not nextSlot and stick.len >= deadZone then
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
    end
    target = nextSlot
    if view:GetSelection() ~= target then
        view:SetSelection(target)
    end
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
    local api = quickdrawAPI()
    if not api or not api.CONFIRM_BUTTON or not api.CANCEL_BUTTON
        or api.CANCEL_BUTTON == api.CONFIRM_BUTTON then return end
    local prefix = "CLICK " .. name .. ":"
    if selectRoute ~= prefix .. api.CONFIRM_BUTTON or cancelRoute ~= prefix .. api.CANCEL_BUTTON
        or GetBindingAction("ESCAPE", true) ~= cancelRoute then return end
    return button, cancelRoute, name, api.CANCEL_BUTTON, api.CONFIRM_BUTTON
end

local function installBindings()
    local button, route, name, cancelClick, selectClick = resolveRoutes()
    if not button or selectClick ~= "RightButton" or handoff then return "Unverified EUI bindings" end
    if button:GetAttribute("eqdDefault") ~= nil then return "Existing default preserved" end
    observedButton = button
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
-- Temporary beta trace. Keep only the last three openings, no frame history.
local function traceOpening(session)
    local db = MelotechEUIQuickdrawDB
    local trace = {version=version, combat=not not session.combat, started=GetTime()}
    db.previousCamera, db.lastCamera, db.camera = db.lastCamera, db.camera, trace
    session.trace = trace
end

local movementDue, cameraDue
local function resetSequence()
    movementDue, cameraDue = false, false
    camera:Hide()
end

local function releaseSticks()
    observer:Hide()
    resetSequence()
end

observer:SetScript("OnGamePadStick", function(_, stick, _, _, length)
    if not active or not active.combat then return end
    if active.expired and stick == "Right" and length and length > 0 then active.trace.right = true end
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
    if stick == "Camera" then
        if active.expired then active.trace.caught = true end
        resetSequence()
    elseif stick == "Movement" or stick == "Left" then
        active.trace.orderMismatch = GetTime() - active.trace.started
        -- Unexpected ordering. Give movement priority for this opening.
        releaseSticks()
        report("Combat stick order mismatch.")
    end
end)

local combatOpening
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
            local ok, resumed = pcall(resumeAfterMap, opening)
            if not ok and active == opening then stop("map return failed") end
            if not ok or not resumed then report("Quickdraw paused. Cancel with B.") end
        end)
    end)
    watchedMap = map
end

stop = function(reason)
    if not active then return end
    local token = active
    token.trace.stop = reason
    token.trace.duration = GetTime() - token.trace.started
    token.trace.visibleAtStop = menu:IsVisible()
    local warn = active.combat and active.secureAim and (reason == "other window" or reason == "typing")
    active = false
    releaseSticks()
    pressedCell, pressedSlot = nil, nil
    local cleared = pcall(releaseBindings)
    listener:Hide()
    observedButton = nil
    if nest then pcall(leaveNest) end
    local restored = pcall(restorePointer)
    view, target, targetPalette, targetCell = nil, nil, nil, nil
    events:SetScript("OnUpdate", nil)
    if warn then
        report("Quickdraw paused. Avoid A until the highlight returns.")
        pcall(watchMapReturn, token)
    end
    if not InCombatLockdown() then
        if not cleared then report("Cancel cleanup failed.") end
        pcall(listener.EnableGamePadStick, listener, false)
    end
    if not restored then report("Pointer restore failed.") end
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
    preview(right)
    return true
end

-- EUI owns the menu lifetime. Expire only the choice, keeping camera
-- suppression and native Cancel until close, focus loss or disable.
local function expireSelection()
    if active.expired then return end
    active.expired = true
    active.trace.expired = GetTime() - active.trace.started
    active.trace.listener = listener:IsVisible()
    active.trace.observer = observer:IsVisible()
    pressedCell, pressedSlot = nil, nil
    if nest then pcall(leaveNest) end
    pcall(restorePointer)
    report("Selection expired. Press B and reopen Quickdraw.")
end

local function update(_, dt)
    if movementDue or cameraDue then resetSequence() end
    local okFocus, reason = pcall(blocked, active and active.combat)
    if not okFocus then return stop("focus check failed") end
    if reason then return stop(reason) end

    if active.expired then return end
    -- In combat the protected handler owns confirmation and its sample
    -- budget. Never hide the preview while it can still confirm.
    if not (active.combat and active.secureAim) and GetTime() >= deadline then
        return expireSelection()
    end

    -- The secure sample is authoritative. Paint a change on the first
    -- focused frame. Do not sample the same device again in ordinary Lua.
    if active.combat and active.secureAim then
        local header = active.secureAim
        if header:GetAttribute("palette") == nil then return expireSelection() end
        if header:GetAttribute("retained") ~= target and not pcall(preview) then
            return stop("preview failed")
        end
    end
    elapsed = elapsed + dt
    if elapsed < 0.05 then return end
    elapsed = 0
    if active.combat and active.secureAim then
        -- EUI may repaint the pointer without changing the secure selection.
        local ok, selected = pcall(view.GetSelection, view)
        if not ok or (selected ~= target and not pcall(preview)) then stop("preview failed") end
        return
    end
    local ok, result = pcall(sample)
    if not ok then return stop("read failed") end
    if not result then stop("no mapped state") end
end

local function onStick(self, stick, _, _, length)
    if not active then return end
    if InCombatLockdown() then return stop("combat") end
    local pass = stick ~= "Right" and stick ~= "Camera" and stick ~= "Look"
    if not pcall(self.SetPropagateKeyboardInput, self, pass) then
        return stop("propagation unavailable")
    end
    if active.expired and length and length > 0 then
        if stick == "Right" then active.trace.right = true end
        if stick == "Camera" then active.trace.caught = true end
    end
end

local function acquire()
    listener:SetPropagateKeyboardInput(true)
    listener:SetScript("OnGamePadStick", onStick)
    listener:EnableGamePadStick(true)
    listener:Show()
end

local function beginMenu(arc, session)
    view = arc
    elapsed = 0
    deadline = GetTime() + menuSeconds
    session.trace.stage = "active"
    active = session
    events:SetScript("OnUpdate", update)
    C_Timer.After(menuSeconds, function()
        if active == session and not (session.combat and session.secureAim) then expireSelection() end
    end)

    return session
end

-- EUI stamps eqdOwner before eqdLatched and clears the cancel frame's
-- bindings on teardown. Add only a non-priority alias on that same owner.
local combatHeader, wrapped, sampling = nil, {}, false
-- The protected click reads hardware state directly. A visual highlight
-- from ordinary Lua is never used as authority for a combat action.
-- Forever's SecureStateDriver resolves changed attributes on its own
-- schedule. Only this private header requests another sample, only while
-- Quickdraw owns the latched palette. No insecure writes during combat.
-- Build a sweep only when entering a claim. Quickdraw publishes the row
-- edges in degrees and the absolute base of each row. Never import a slot
-- from the insecure view into this handler.
local enterClaim = [[
    local count = menu:GetAttribute("eqdGNum" .. key)
    local base = menu:GetAttribute("eqdGBase" .. key)
    local rows = menu:GetAttribute("eqdCRows" .. key)
    local center = menu:GetAttribute("eqdCAngle" .. key)
    local valid = base and base >= n and count and count > 0 and count <= 20
        and base + count <= (menu:GetAttribute("eqdTotal") or 0)
        and rows and rows > 0 and rows <= count and center
    if valid then
        local angles, order = newtable(), newtable()
        local size, span = 0, count * 12
        for r = 1, rows do
            local tag = "eqdCR" .. key .. "_" .. r
            local num = menu:GetAttribute(tag .. "N")
            local pitch = menu:GetAttribute(tag .. "StepDeg")
            local edge = menu:GetAttribute(tag .. "StartDeg")
            if not num or num < 1 or size + num > count or not pitch or pitch <= 0 or not edge
                or menu:GetAttribute(tag .. "Base") ~= base + size then
                valid = false
                break
            end
            if num * pitch > span then span = num * pitch end
            for j = 1, num do
                local a = (edge + (j - 0.5) * pitch - center + 180) % 360 - 180
                size = size + 1
                local pos = size
                while pos > 1 and angles[pos-1] > a do
                    angles[pos], order[pos] = angles[pos-1], order[pos-1]
                    pos = pos - 1
                end
                angles[pos], order[pos] = a, base + size
            end
        end
        if valid and size == count then
            for i = 1, count do self:SetAttribute("child" .. i, order[i]) end
            self:SetAttribute("span", span > 360 and 360 or span)
            self:SetAttribute("branch", key)
            self:SetAttribute("entered", nil)
            menu:SetAttribute("eqdArmed", key)
        else
            slot = nil
        end
    else
        slot = nil
    end
]]

-- Same calculation for preview and both A edges. The selected child must
-- still belong to the current EUI claim when the native click is forwarded.
local childAim = [[
    local theta = atan2(stick.x, stick.y)
    local tag = "eqdCR" .. key .. "_1"
    if menu:GetAttribute("eqdCRows" .. key) == 1 then
        local relative = (theta - menu:GetAttribute(tag .. "StartDeg")) % 360
        local pitch = menu:GetAttribute(tag .. "StepDeg")
        if relative < pitch * count then slot = base + 1 + floor(relative / pitch) end
    else
        local span = header:GetAttribute("span")
        local offset = (theta - menu:GetAttribute("eqdCAngle" .. key) + 180) % 360 - 180
        if abs(offset) <= 90 or abs(offset) <= span / 2 then
            local pos = 1 + floor((offset / span + 0.5) * count)
            if pos < 1 then pos = 1 elseif pos > count then pos = count end
            slot = header:GetAttribute("child" .. pos)
        end
    end
]]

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
        local branch = self:GetAttribute("branch")
        if branch and menu and menu:GetAttribute("eqdArmed") == branch and cancel
            and cancel:GetAttribute("eqdOwner") == index then menu:SetAttribute("eqdArmed", nil) end
        self:SetAttribute("branch", nil)
        self:SetAttribute("retained", nil)
        self:SetAttribute("palette", nil)
        return
    end
    local pad = GetGamePadState()
    local stick = pad and pad.sticks and pad.sticks[2]
    local n = tonumber(menu:GetAttribute("eqdShown"))
    local step = tonumber(menu:GetAttribute("eqdStepDeg"))
    local start = tonumber(menu:GetAttribute("eqdStartDeg"))
    local key = self:GetAttribute("branch")
    local armed = menu:GetAttribute("eqdArmed")
    local slot = self:GetAttribute("retained")
    if not stick or not stick.len or not n or n < 1 or not step or step <= 0 or not start
        or armed ~= key then
        if key and armed == key then menu:SetAttribute("eqdArmed", nil) end
        slot = nil
        self:SetAttribute("branch", nil)
    elseif stick.len < 0.35 then
        if key and not self:GetAttribute("entered") then self:SetAttribute("entered", true) end
    elseif key and self:GetAttribute("entered") then
        local header = self
        local base = menu:GetAttribute("eqdGBase" .. key)
        local count = menu:GetAttribute("eqdGNum" .. key)
        slot = nil
        if base and count then
]] .. childAim .. [[
        end
        if not slot or slot <= base or slot > base + count then
            slot = nil
            menu:SetAttribute("eqdArmed", nil)
            self:SetAttribute("branch", nil)
        end
    else
        slot = 1 + floor((atan2(stick.x, stick.y) - start) / step + 0.5) % n
        if key and slot ~= self:GetAttribute("retained") then
            menu:SetAttribute("eqdArmed", nil)
            self:SetAttribute("branch", nil)
            key = nil
        end
        if not key and menu:GetAttribute("eqdPal" .. slot) then
            local parent = slot
            slot = nil
            -- ARC stores the parent angle. eqdCSlot belongs to SCROLL only.
            local angle = start + (parent - 1) * step
            for k = 1, (menu:GetAttribute("eqdClaims") or 0) do
                local center = menu:GetAttribute("eqdCAngle" .. k)
                if center and abs((center - angle + 180) % 360 - 180) < 0.001 then
                    key, slot = k, parent
]] .. enterClaim .. [[
                    break
                end
            end
        end
    end
    if slot ~= self:GetAttribute("retained") then self:SetAttribute("retained", slot) end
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
        or (control:GetAttribute("remaining") or 0) <= 0
        or button ~= "RightButton" or not SecureCmdOptionParse("[combat] yes")
        or not menu:GetAttribute("eqdLatched") or menu:GetAttribute("eqdMode") ~= "ANGULAR"
        or not menu:GetAttribute("eqdFull")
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
    local key = control:GetAttribute("branch")
    if menu:GetAttribute("eqdArmed") ~= key then return false end
    if key then
        local header = control
        local base = menu:GetAttribute("eqdGBase" .. key)
        local count = menu:GetAttribute("eqdGNum" .. key)
        if not control:GetAttribute("entered") or not base or base < n or not count
            or base + count > (menu:GetAttribute("eqdTotal") or 0) then return false end
        if stick.len >= 0.35 then
]] .. childAim .. [[
        else
            slot = control:GetAttribute("retained")
        end
        if not slot or slot <= base or slot > base + count then return false end
    elseif stick.len >= 0.35 then
        slot = 1 + floor((atan2(stick.x, stick.y) - start) / step + 0.5) % n
    else
        slot = control:GetAttribute("retained")
    end
    if control:GetAttribute("palette") ~= menu:GetAttribute("eqdPalette")
        or slot ~= control:GetAttribute("retained") then return false end
    if not slot or (not key and slot > n) or menu:GetAttribute("eqdPal" .. slot) then return false end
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
    if not self:GetAttribute("eqdLatched") or SecureCmdOptionParse("[combat] yes; no") ~= "yes" then return end
    -- A new opening invalidates the previous press even if this menu
    -- has its own default or bindings and cannot take controller input.
    local old = control:GetAttribute("palette")
    if old then
        local previous = control:GetFrameRef("select" .. old)
        if previous then previous:SetAttribute("aim", nil) end
        control:SetAttribute("palette", nil)
        control:SetAttribute("branch", nil)
        control:SetAttribute("retained", nil)
    end
    if self:GetAttribute("eqdMode") ~= "ANGULAR" then return end
    local selectKey = self:GetAttribute("eqdConfirm")
    if not selectKey or selectKey == "" or selectKey == self:GetAttribute("eqdCancelKey")
        or selectKey == "PAD2" or self:GetAttribute("eqdCancelKey") == "PAD2" then return end
    local cancel = self:GetFrameRef("cancel")
    local index = self:GetAttribute("eqdPalette")
    if not cancel or not index or cancel:GetAttribute("eqdOwner") ~= index then return end
    cancel:SetBindingClick(false, "PAD2", self, control:GetAttribute("cancelClick"))
    local proxy = control:GetFrameRef("select" .. index)
    if not proxy or not control:GetAttribute("allowA") or selectKey == "PAD1"
        or self:GetAttribute("eqdCancelKey") == "PAD1" or not self:GetAttribute("eqdFull")
        or self:GetAttribute("eqdDefault") ~= nil then return end
    control:SetAttribute("branch", nil)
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
    local api = quickdrawAPI()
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
        end
    end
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
    local button, cancel = resolveRoutes(arc)
    if not button or button ~= token.button or GetBindingAction("PAD2", true) ~= cancel
        or GetBindingAction("PAD1", true) ~= token.aRoute then return end
    view, active = arc, token
    elapsed = 0
    preview()
    resetSequence()
    observer:Show()
    events:SetScript("OnUpdate", update)
    report("Combat preview resumed. Slot=" .. tostring(target))
    return true
end

local function inspectCombat(token)
    if token ~= combatOpening or not enabled or not InCombatLockdown() or not visible(menu) then return end
    local arc = findArc()
    if not arc then return report("Combat: no supported arc.") end
    token.trace.stage = "combat routes"
    local button, cancelRoute = resolveRoutes(arc)
    if not button then return report("Combat: native routes unverified.") end
    token.button = button
    if active or blocked(true) or GetBindingAction("PAD2", true) ~= cancelRoute then return end
    if button:GetAttribute("eqdDefault") ~= nil then return report("Existing default preserved. B cancels.") end
    token.combat = true
    beginMenu(arc, token)
    resetSequence()
    observer:Show()
    local a = GetBindingAction("PAD1", true)
    if a == "CLICK MelotechQuickdrawCombatA" .. arc:GetPaletteIndex() .. ":RightButton" then
        token.arc, token.aRoute = arc, a
        token.secureAim = combatHeader
        report("Wait for the highlight, release the stick, then press A. B cancels.")
    else
        report("Combat preview only. B cancels.")
    end
end

local function closed()
    if not enabled then return end
    local token = combatOpening
    combatOpening = nil
    stop("hidden")
    if token and token.button and enabled then
        C_Timer.After(0, function()
            if enabled and not combatOpening and not active then
                refreshCombat()
            end
        end)
    end
end

local function start()
    if not enabled or active then return end
    local token = {combat=InCombatLockdown()}
    traceOpening(token)
    token.trace.stage = "focus"
    if token.combat then
        combatOpening = token
        C_Timer.After(0, function()
            if not pcall(inspectCombat, token) then
                if active == token then stop("combat setup failed") end
                report("Combat route check failed.")
            end
        end)
        return
    end
    local ok, reason = pcall(blocked)
    if not ok then return report("Skipped (focus check failed).") end
    if reason then return report("Skipped (" .. reason .. ").") end

    token.trace.stage = "layout"
    local found, arc = pcall(findArc)
    if not found or not arc then
        return report("No supported Quickdraw arc found.")
    end
    token.mouseOpen = IsCursorVisible and IsCursorVisible() == true
    local session = beginMenu(arc, token)
    if not pcall(acquire) then return stop("listener unavailable") end
    C_Timer.After(0, function()
        if active ~= session then return end
        local checked, lost = pcall(blocked)
        if not checked or lost then return stop(lost or "focus check failed") end
        local success, problem = pcall(installBindings)
        if not success or problem then
            stop(success and problem or "cancel setup error")
            return report(success and problem or "Controller setup failed. Close normally.")
        end
        report("A selects through Quickdraw. B cancels.")
    end)
end

local function locateMenu()
    local internals = quickdrawAPI()
    local live = internals and internals.liveFrame
    if _G.EUIQuickdrawFrame then return _G.EUIQuickdrawFrame end
    if live and live.GetName and live:GetName() == "EUIQuickdrawFrame" then return live end
end

-- Validate the highlighted slot before forwarding a hardware click.
local function validateSelection()
    local reason = blocked()
    if reason then
        stop(reason)
        return "Inactive"
    end
    if active.expired or GetTime() >= deadline then
        expireSelection()
        return "Selection expired"
    end
    local state = C_GamePad.GetDeviceMappedState()
    local right = state and state.sticks and state.sticks[2]
    if not right then return "No stick data" end
    local slot = aimedSlot(right)
    if not slot then
        return "No direction"
    end
    if slot ~= target or slot ~= view:GetSelection() then return "Aim and highlight differ" end
    if targetPalette ~= view:GetPaletteIndex() or targetCell ~= view:CellSlot(slot) then
        return "Menu changed"
    end
    local button, cancelRoute = resolveRoutes()
    if not button or button ~= observedButton
        or GetBindingAction("PAD1", true) ~= "CLICK MelotechEUIQuickdrawSelect:RightButton"
        or GetBindingAction("PAD2", true) ~= cancelRoute then return "Route changed" end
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
    return nil, slot, snapX, snapY
end

local function prepareSelect(click, down)
    local cell, previous = pressedCell, pressedSlot
    pressedCell, pressedSlot = nil, nil
    if click ~= "RightButton" or not active or not pending or InCombatLockdown() or handoff then return end
    local reason, slot, snapX, snapY = validateSelection()
    if not slot then
        if not down then report("Select skipped: " .. reason) end
        return
    end
    if down then
        pressedCell, pressedSlot = targetCell, slot
        return
    end
    if previous ~= slot or cell ~= targetCell then return report("Aim changed. Try A again.") end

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
    end
    item.button:SetAttribute("eqdDefault", slot)
    if item.button:GetAttribute("eqdDefault") ~= slot then return disarm() end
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
    if not pcall(disarm) then report("Select cleanup failed. Close and reload.") end
end)

local function attach()
    if menu then return true end
    if not C_GamePad or not C_GamePad.GetDeviceMappedState then return false end
    menu = locateMenu()
    if not menu then return false end
    menu:HookScript("OnShow", start)
    menu:HookScript("OnHide", closed)
    MelotechEUIQuickdrawDB.cameraBuild.attached = true
    return true
end

events:SetScript("OnEvent", function(_, event)
    if event == "UPDATE_BINDINGS" then
        if not pending then refreshCombat() end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if nest then pcall(leaveNest) end
        releaseSticks()
        if active and active.combat then
            local ok, reason = pcall(blocked)
            if not ok or reason then
                stop("combat ended without focus")
            else
                -- Keep this preview and its original deadline. No mid-menu A binding.
                active.trace.combatEnded = GetTime() - active.trace.started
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
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
        events:RegisterEvent("PLAYER_LEAVING_WORLD")
        events:RegisterEvent("PLAYER_LOGOUT")
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("UPDATE_BINDINGS")
        attach()
        refreshCombat()
        report("Controller support on.")
    else
        events:UnregisterAllEvents()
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
        report("Controller support off.")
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
    db.cameraBuild = {version=version, started=GetTime()}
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
