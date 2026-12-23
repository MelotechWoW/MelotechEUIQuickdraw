-- Lua 5.1 smoke tests. Simulate the UI boundary without a running game.
local toc = assert(io.open("MelotechEUIQuickdraw.toc", "r"))
local version = assert(toc:read("*a"):match("## Version: ([%d%.]+)"))
toc:close()
local frames, timers, now, combat = {}, {}, 0, false
local function noop() end
local function frame()
    local f = { SetSize=noop, SetPoint=noop, RegisterEvent=noop, RegisterForClicks=noop }
    function f:SetScript(key, handler) self[key] = handler end
    f.HookScript = f.SetScript
    function f:Show() self.visible = true end
    function f:Hide() self.visible = false end
    function f:IsVisible() return self.visible end
    function f:EnableGamePadStick(on) self.sticks = on end
    function f:SetAttribute(key,value) self[key]=value end
    function f:SetPropagateKeyboardInput(on) self.pass = on end
    return f
end

local menu = frame()
local view = {frame=menu}
function view:GetPaletteIndex() return 1 end
function view:ShownCount() return 3 end
function view:LayoutMode() return "ARC" end
function view:ArcGeom() return math.pi * 2 / 3, 0, true end
function view:GetSelection() return self.selected end
function view:SetSelection(i) self.selected = i end
function view:AdvanceArc() self.selected = nil end
function view:GetSlotWidget() return menu end
function view:CellSlot(i) return i end
function view:P() return {} end
function menu:GetChildren() return {view=view} end

local stick = {len=1, x=0, y=1}
local attrs = {eqdPalette=1, eqdMode="ANGULAR", eqdShown=3, eqdLatched=true,
    eqdT1="spell", eqdK1="spell", eqdV1=1}
local addon = "MelotechEUIQuickdraw"
local route = "CLICK EUIQuickdrawButton1:MiddleButton"
local bound, driver, prior, escape = nil, nil, "", route
local aRoute, priorA = nil, ""
local env = {
    GetBindingAction=function(key)
        if key=="ESCAPE" then return escape end
        if key=="PAD1" then return aRoute or priorA end
        if key=="PAD2" then return bound or prior end
        return ""
    end,
    RegisterStateDriver=function(owner, state, condition)
        assert(state=="combat" and condition=="[combat] yes; no")
        driver=owner
    end,
    UnregisterStateDriver=function(owner) assert(owner==driver) driver=nil end,
    SetOverrideBindingClick=function(owner, priority, key, name, click)
        assert(owner==driver and not priority and not combat)
        if key=="PAD1" then
            assert(name=="MelotechEUIQuickdrawDryCheck" and click=="LeftButton")
            aRoute="CLICK "..name..":"..click
            return
        end
        assert(key=="PAD2")
        bound="CLICK "..name..":"..click
    end,
    ClearOverrideBindings=function(owner)
        assert(not combat and owner==driver)
        bound,aRoute=nil,nil
    end,
    CreateFrame=function() local f=frame() frames[#frames+1]=f return f end,
    InCombatLockdown=function() return combat end,
    GetTime=function() return now end, date=os.date, print=noop,
    C_Timer={After=function(delay, cb) if delay==0 then cb() else timers[delay]=cb end end},
    C_AddOns={GetAddOnMetadata=function(name, key)
        assert(name==addon and key=="Version")
        return version
    end},
    EUIQuickdrawFrame=menu, SlashCmdList={},
    EUIQuickdrawButton1={GetAttribute=function(_,key) return attrs[key] end},
    EllesmereUI={_ModuleNS={EllesmereUIQuickdraw={
        ResolveAction=function(i) return "spell","spell",i end}}},
    C_GamePad={GetDeviceMappedState=function()
        return {buttons={false,true},sticks={{len=0},stick}}
    end}
}
env._G = env
setmetatable(env, {__index=_G, __newindex=function(t,k,v)
    assert(k=="SLASH_MELOTECHEUIQUICKDRAW1" or k==addon.."DB", "Unexpected global "..k)
    rawset(t,k,v)
end})
local chunk = assert(loadfile("Probe.lua"))
setfenv(chunk, env)(addon, {})
local listener, probe, dry = unpack(frames)
probe:OnEvent("PLAYER_LOGIN")
local log = env.MelotechEUIQuickdrawDB.log
assert(log[1]:find(version.." loaded",1,true))
local press = env.SlashCmdList.MELOTECHEUIQUICKDRAW
local function idle()
    assert(not probe.OnUpdate and not listener.visible and not bound and not aRoute)
end
local function open()
    press("")
    menu:Show()
    menu:OnShow()
    assert(listener.visible and aRoute and bound==route and probe.OnUpdate)
end
idle()
open()
listener:OnGamePadStick("Movement")
assert(listener.pass)
listener:OnGamePadStick("Right")
assert(not listener.pass)
assert(bound==route)
probe:OnUpdate(.1)
assert(view.selected==1)
dry:OnClick()
assert(log[#log]:find("A dry check: Slot 1 %- Matched menu"))
stick.x,stick.y=1,-.5
dry:OnClick()
assert(log[#log]:find("highlight differ"))
stick.x,stick.y=0,1
press("")
assert(log[#log]:find("Matched menu"))
attrs.eqdV1=2
press("")
assert(log[#log]:find("Action mismatch"))
stick.x,stick.y=1,-.5
probe:OnUpdate(.1)
assert(view.selected==2)
stick.x=-1
probe:OnUpdate(.1)
assert(view.selected==3)
attrs.eqdT3,attrs.eqdK3,attrs.eqdV3="spell","spell",3
stick.len,stick.x,stick.y=.12,0,.12
probe:OnUpdate(.1)
assert(view.selected==3)
stick.len=0
probe:OnUpdate(.1)
dry:OnClick()
assert(log[#log]:find("Slot 3 %- Matched menu") and log[#log]:find("centered"))
stick.len,stick.x,stick.y=1,1,-.5
probe:OnUpdate(.1)
assert(view.selected==2)
stick.len=0
probe:OnUpdate(.1)
assert(view.selected==2)
menu:Hide()
menu:OnHide()
idle()
-- Even if the UI still displays the old slot, a fresh trial must start empty.
open()
probe:OnUpdate(.1)
dry:OnClick()
assert(log[#log]:find("No direction"))
menu:Hide()
menu:OnHide()
idle()
priorA="JUMP"
press("")
menu:Show()
menu:OnShow()
idle()
assert(env.GetBindingAction("PAD1")=="JUMP")
priorA=""
prior="JUMP"
press("")
menu:Show()
menu:OnShow()
idle()
assert(env.GetBindingAction("PAD2")=="JUMP")
prior=""
escape="TOGGLEGAMEMENU"
press("")
menu:OnShow()
idle()
escape=route
open()
rawset(env,"WorldMapFrame",menu)
probe:OnUpdate(.1)
idle()
rawset(env,"WorldMapFrame",nil)
open()
timers[20]()
idle()
open()
combat=true
local secure = assert(loadstring(driver["_onstate-combat"]))
setfenv(secure, {newstate="yes",self={ClearBindings=function() bound,aRoute=nil,nil end}})
secure()
probe:OnEvent("PLAYER_REGEN_DISABLED")
idle()
combat=false
probe:OnEvent("PLAYER_REGEN_ENABLED")
assert(not driver)
open()
env.C_GamePad.GetDeviceMappedState=function() error("device gone") end
probe:OnUpdate(.1)
idle()
print("Lua smoke tests passed")
