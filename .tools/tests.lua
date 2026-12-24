-- Lua 5.1 smoke tests. Simulate the UI boundary without a running game.
local toc = assert(io.open("MelotechEUIQuickdraw.toc", "r"))
local version = assert(toc:read("*a"):match("## Version: ([%d%.]+)"))
toc:close()
local frames, timers, now, combat = {}, {}, 0, false
local function noop() end
local function frame()
    local f = { SetSize=noop, SetPoint=noop, RegisterEvent=noop, EnableMouse=noop, RegisterForClicks=noop }
    f.SetHitRectInsets=noop
    function f:RegisterEvent(event) self.events=self.events or {}; self.events[event]=true end
    function f:UnregisterAllEvents() self.events={} end
    function f:SetChecked(on) self.checked=on end
    function f:GetChecked() return self.checked end
    function f:CreateFontString() return {SetPoint=noop,SetText=noop} end
    function f:SetScript(key, handler) self[key] = handler end
    f.HookScript = f.SetScript
    function f:SetFrameStrata(layer) self.layer=layer end
    function f:Show() self.visible = true end
    function f:Hide() self.visible = false end
    function f:IsVisible() return self.visible end
    function f:EnableGamePadStick(on) self.sticks = on end
    function f:SetAttribute(key,value) self[key]=value end
    function f:GetFrameRef(key) return self[key] end
    function f:GetAttribute(key) return self[key] end
    function f:SetPropagateKeyboardInput(on) assert(not combat); self.pass = on end
    return f
end

local menu = frame()
local view = {frame=menu}
function view:GetPaletteIndex() return self.palette or 1 end
function view:ShownCount() return 3 end
function view:LayoutMode() return "ARC" end
function view:ArcGeom() return math.pi * 2 / 3, 0, true end
function view:GetSelection() return self.selected end
function view:SetSelection(i) self.selected = i end
function view:AdvanceArc() self.selected = nil end
function view:GetSlotWidget() return menu end
local cells = {}
function view:CellSlot(i) return cells[i] or i end
function view:P() return {} end
function menu:GetChildren() return {view=view} end

local stick = {len=1, x=0, y=1}
local attrs = {eqdPalette=1, eqdMode="ANGULAR", eqdShown=3, eqdLatched=true,
    eqdConfirm="SHIFT-DELETE",eqdGX=100,eqdGY=100,eqdScale=1}
local addon = "MelotechEUIQuickdraw"
local route = "CLICK EUIQuickdrawButton1:MiddleButton"
local bound, driver, prior, escape = nil, nil, "", route
local aRoute, priorA = nil, ""
local selectRoute = "CLICK EUIQuickdrawButton1:RightButton"
local x, mouseVisible = 100, true
local pendingTimers={}
local function tick()
    local queue=pendingTimers
    pendingTimers={}
    for _,cb in ipairs(queue) do cb() end
end
local proxy, before, after, sandbox
local chatCount, sampler, category = 0
local env = {
    Settings={
        VarType={Boolean="boolean"},
        RegisterVerticalLayoutCategory=function(name)
            assert(name=="Melotech EUI Quickdraw")
            return {}
        end,
        RegisterProxySetting=function(_,key,kind,title,default,get,set)
            assert(kind=="boolean" and default==false)
            return {key=key,title=title,get=get,set=set}
        end,
        CreateCheckbox=function(rows,setting,tooltip)
            assert(tooltip and setting.title)
            table.insert(rows,setting)
        end,
        RegisterAddOnCategory=function(rows) category=rows end,
        NotifyUpdate=function(key) assert(key==category[1].key) end,
    },
    UIParent={GetWidth=function() return 240 end, GetHeight=function() return 200 end, GetEffectiveScale=function() return 1 end},
    GetCursorPosition=function() return x,100 end,
    GetBindingKey=function(command) assert(command=="EUI_RADIAL1") return "SHIFT-INSERT" end,
    GetBindingAction=function(key)
        if key=="SHIFT-DELETE" or key=="F9" then return selectRoute end
        if key=="F8" then return route end
        if key=="ESCAPE" then return escape end
        if key=="PAD1" then return aRoute or priorA end
        if key=="PAD2" then return bound or prior end
        return ""
    end,
    RegisterStateDriver=function(owner, state, condition)
        if state=="meqdaim" then assert(not sampler); sampler=owner; assert(condition=="[combat] pulse; off" and owner["_onstate-meqdaim"]); return end
        assert(state=="combat" and condition=="[combat] yes; no")
        driver=owner
    end,
    UnregisterStateDriver=function(owner,state)
        if state=="meqdaim" then assert(sampler==owner); sampler=nil; return end
        assert(owner==driver); driver=nil
    end,
    SetOverrideBindingClick=function(owner, priority, key, name, click)
        assert(owner==driver and not priority and not combat)
        if key=="PAD1" then
            assert(name=="MelotechEUIQuickdrawSelect" and click=="RightButton")
            aRoute="CLICK "..name..":"..click
            return
        end
        assert(key=="PAD2")
        bound="CLICK "..name..":"..click
    end,
    ClearOverrideBindings=function(owner)
        assert(not combat and owner==driver)
        if aRoute and not aRoute:find("CombatA") then bound,aRoute=nil,nil end
    end,
    CreateFrame=function() local f=frame() frames[#frames+1]=f return f end,
    InCombatLockdown=function() return combat end,
    GetTime=function() return now end, date=os.date, print=function() chatCount=chatCount+1 end,
    C_Timer={After=function(delay, cb) if delay==0 then table.insert(pendingTimers,cb) else timers[delay]=cb end end},
    C_AddOns={GetAddOnMetadata=function(name, key)
        assert(name==addon and key=="Version")
        return version
    end},
    EUIQuickdrawFrame=menu, SlashCmdList={},
    EUIQuickdrawButton1={GetAttribute=function(_,key) return attrs[key] end,
        SetAttribute=function(_,key,val)
            assert((not combat or sandbox.executing) and (key=="eqdDefault" or key=="eqdArmed" or key=="eqdGX" or key=="eqdGY"))
            attrs[key]=val
        end},
    EllesmereUI={_ModuleNS={EllesmereUIQuickdraw={
        _qdInternals={CONFIRM_BUTTON="RightButton", CANCEL_BUTTON="MiddleButton"}
    }}},
    IsCursorVisible=function() return mouseVisible end,
    C_GamePad={ButtonBindingToIndex=function(key) return key=="PAD1" and 0 or 1 end,
        GetDeviceMappedState=function()
        return {buttons={false,true},sticks={{len=0},stick}}
    end}
}
local native = env.EUIQuickdrawButton1
env.EllesmereUI._ModuleNS.EllesmereUIQuickdraw._qdInternals.secureButtons={native}
local cancel = frame()
attrs.eqdFull,attrs.eqdStepDeg,attrs.eqdStartDeg=true,120,0
local ui={GetMousePosition=function() return .5,.5 end,GetWidth=function() return 200 end,GetHeight=function() return 200 end}
env.SecureHandlerSetFrameRef=function(frame,key,value) frame[key]=value end
cancel.eqdOwner=1
function cancel:SetBindingClick(priority,key,target,click)
    if key=="PAD1" then
        assert(not priority and target==proxy and click=="RightButton" and combat)
        aRoute="CLICK MelotechQuickdrawCombatA1:RightButton"
        return
    end
    assert(not priority and key=="PAD2" and target==native and combat)
    bound="CLICK EUIQuickdrawButton1:"..click
end
function native:GetFrameRef(key) if key=="ui" then return ui end; assert(key=="cancel"); return cancel end
local latch
function env.SecureHandlerWrapScript(button, script, header, body, post)
    if script=="OnClick" then
        proxy=button
        sandbox={newtable=function() return {} end,self=button,control=header,button="RightButton",floor=math.floor,abs=math.abs,
            atan2=function(x,y) return math.deg(math.atan2(x,y)) end,tonumber=tonumber,
            GetGamePadState=env.C_GamePad.GetDeviceMappedState,
            SecureCmdOptionParse=function() return combat and "yes" or nil end}
        before=setfenv(assert(loadstring(body)),sandbox)
        after=setfenv(assert(loadstring(post)),sandbox)
        return
    end
    assert(not combat and not latch and button==native and script=="PostClick")
    latch=assert(loadstring(body))
    setfenv(latch,{self=native,control=header,down=true,
        SecureCmdOptionParse=function() return combat and "yes" or nil end})
end
env._G = env
setmetatable(env, {__index=_G, __newindex=function(t,k,v)
    assert(k=="SLASH_MELOTECHEUIQUICKDRAW1" or k==addon.."DB", "Unexpected global "..k)
    rawset(t,k,v)
end})
-- Reload settings in a separate sandbox, including missing EUI and a
-- combat login. Do not initialize live handlers until the login is safe.
do
    local function login(saved,locked)
        local made,rows={},nil
        local settings=setmetatable({RegisterAddOnCategory=function(c) rows=c end},{__index=env.Settings})
        local isolated=setmetatable({
            Settings=settings, SlashCmdList={}, MelotechEUIQuickdrawDB=saved,
            EUIQuickdrawFrame=false, EllesmereUI=false, C_GamePad=false,
            CreateFrame=function() local f=frame(); made[#made+1]=f; return f end,
            InCombatLockdown=function() return locked end, print=noop,
        },{__index=env})
        isolated._G=isolated
        setfenv(assert(loadfile("Probe.lua")),isolated)(addon,{})
        local loginFrame=made[1]
        loginFrame:OnEvent("PLAYER_LOGIN")
        if locked then
            assert(#made==1 and loginFrame.events.PLAYER_REGEN_ENABLED)
            locked=false
            loginFrame:OnEvent("PLAYER_REGEN_ENABLED")
        end
        return isolated.MelotechEUIQuickdrawDB,made,rows
    end
    local saved,made,rows=login({enabled=true,chat=true,cameraBuild={}},true)
    assert(rows[1].get() and rows[2].get() and not saved.cameraBuild)
    assert(#made>1 and not made[3].OnUpdate)
    rows[1].set(false)
    assert(not next(made[3].events))
    local again,disabled=login(saved,false)
    assert(not again.enabled and again.chat and #disabled==1)
    local invalid,clean=login("invalid",false)
    assert(not invalid.enabled and not invalid.chat and #clean==1)
end
local chunk = assert(loadfile("Probe.lua"))
setfenv(chunk, env)(addon, {})
assert(#frames==1)
local panel=frames[1]
panel:OnEvent("PLAYER_LOGIN")
local enable,chat=unpack(category)
local press=env.SlashCmdList.MELOTECHEUIQUICKDRAW
assert(enable.key==addon.."_Enabled" and chat.key==addon.."_Chat" and not enable.get() and not chat.get())
assert(#frames==1 and not menu.OnShow and not sampler and not next(panel.events))
enable.set(true)
assert(enable.get() and sampler and chatCount==0)
local listener, probe, confirm, observer, camera = unpack(frames,2)
chat.set(true)
assert(env.MelotechEUIQuickdrawDB.chat)
combat=true; press(); enable.set(false); combat=false
assert(enable.get() and sampler)
press()
assert(not enable.get() and not sampler and not next(probe.events) and chatCount==1)
chat.set(false)
assert(not env.MelotechEUIQuickdrawDB.chat)
local function tapA(beforeRelease, replacement)
    confirm:PreClick("RightButton",true)
    assert(not confirm.type)
    confirm:PostClick()
    if beforeRelease then beforeRelease() end
    confirm:PreClick("RightButton",false)
    local slot
    if confirm.type then
        assert(confirm.type=="click" and confirm.clickbutton==env["EUIQuickdrawButton"..view:GetPaletteIndex()])
        slot=assert(attrs.eqdDefault)
        if replacement then attrs.eqdDefault=replacement end
    end
    confirm:PostClick()
    tick()
    assert(not confirm.type and not confirm.clickbutton and not confirm.macrotext)
    return slot
end
assert(env.MelotechEUIQuickdrawDB.log==nil)
local function idle()
    assert(not observer.visible and not camera.visible)
    assert(not probe.OnUpdate and not listener.visible and not bound and not aRoute)
end
local bench=os.getenv("MEQD_BENCH")=="1" and dofile(".tools/benchmark.lua")
local function open()
    attrs.eqdLatched=true
    menu:Show()
    menu:OnShow(); tick()
    assert(listener.visible and aRoute and bound==route and probe.OnUpdate)
end
idle()
press("")
assert(enable.get() and sampler and chatCount==1)
assert(env.MelotechEUIQuickdrawDB.enabled)
latch()
idle()
open()
listener:OnGamePadStick("Movement")
assert(listener.pass)
listener:OnGamePadStick("Right")
assert(not listener.pass)
assert(bound==route)
probe:OnUpdate(.1)
assert(view.selected==1)
assert(tapA()==1 and attrs.eqdDefault==nil)
-- Exercise both sides of each sector boundary, including the wrap at north.
local directions={{359,1},{59,1},{61,2},{179,2},{181,3},{299,3},{301,1}}
local function checkDirections(sample, confirmSlot)
    for _,case in ipairs(directions) do
        local angle=math.rad(case[1])
        stick.x,stick.y,stick.len=math.sin(angle),math.cos(angle),1
        sample()
        assert(view.selected==case[2])
        stick.len=0
        sample()
        assert(view.selected==case[2] and confirmSlot()==case[2])
    end
    stick.x,stick.y,stick.len=0,1,1
end
checkDirections(function() probe:OnUpdate(.1) end, tapA)
stick.x,stick.y=1,-.5
assert(not tapA() and view.selected==1)
probe:OnUpdate(.1)
assert(view.selected==2)
stick.x=-1
probe:OnUpdate(.1)
assert(view.selected==3)
stick.len=0
probe:OnUpdate(.1)
assert(view.selected==3)
view.selected=nil
probe:OnUpdate(.1)
assert(view.selected==3)
assert(tapA(function() view.selected=nil end)==3 and attrs.eqdDefault==nil)
view.selected=2
assert(not tapA() and view.selected==2)
view.selected=nil
x=120
assert(not tapA() and view.selected==nil)
x=100
view.selected=3
assert(tapA()==3 and attrs.eqdDefault==nil)
assert(tapA(function() mouseVisible=false; x=156; view.selected=2; probe:OnUpdate(.1); assert(view.selected==3) end)==3)
assert(attrs.eqdGX==100 and attrs.eqdGY==100 and not attrs.eqdDefault)
assert(tapA()==3)
x=140
assert(not tapA())
mouseVisible=true
x=100
assert(tapA(nil,2)==3 and attrs.eqdDefault==2)
assert(not tapA() and attrs.eqdDefault==2)
attrs.eqdDefault=nil
assert(not tapA(function() x=120 end))
x=100
attrs.eqdShown=4
assert(not tapA())
attrs.eqdShown=3
attrs.eqdPal3=true
assert(not tapA())
attrs.eqdPal3=nil
local setter=env.EUIQuickdrawButton1.SetAttribute
env.EUIQuickdrawButton1.SetAttribute=function() end
assert(not tapA())
env.EUIQuickdrawButton1.SetAttribute=setter
x=100
attrs.eqdDefault=nil
attrs.eqdConfirm="F9"
attrs.eqdCancelKey="F8"
menu:Hide()
menu:OnHide(); tick()
idle()
-- Even if the UI still displays the old slot, a fresh trial must start empty.
open()
probe:OnUpdate(.1)
assert(not tapA())
menu:Hide()
menu:OnHide(); tick()
idle()
assert(not bound and not aRoute)
attrs.eqdConfirm="F10"
menu:Show()
menu:OnShow(); tick()
idle()
attrs.eqdConfirm="F9"
attrs.eqdCancelKey="F11"
menu:OnShow(); tick()
idle()
attrs.eqdCancelKey=nil
priorA="JUMP"
menu:Show()
menu:OnShow(); tick()
idle()
assert(env.GetBindingAction("PAD1")=="JUMP")
priorA=""
prior="JUMP"
menu:Show()
menu:OnShow(); tick()
idle()
assert(env.GetBindingAction("PAD2")=="JUMP")
prior=""
escape="TOGGLEGAMEMENU"
menu:OnShow(); tick()
idle()
escape=route
-- A route takeover between the two hardware edges must not fire.
stick.x,stick.y,stick.len=0,1,1
open()
probe:OnUpdate(.1)
local originalA=aRoute
assert(not tapA(function() aRoute="OTHER" end))
aRoute=originalA
assert(not tapA(function() bound="OTHER" end))
bound=route
assert(not tapA(function() view.palette=2 end))
view.palette=1
stick.len=0
assert(not tapA(function() now=now+21 end))
assert(listener.visible and bound==route and not tapA())
probe:OnUpdate(.1)
assert(not tapA() and not view.selected)
stick.x,stick.y,stick.len=1,-.5,1
probe:OnUpdate(.1)
stick.len=0
probe:OnUpdate(.1)
assert(view.selected==2 and tapA()==2)
stick.x,stick.y,stick.len=0,1,1
listener:OnGamePadStick("Right",1,0,1)
listener:OnGamePadStick("Camera",1,0,1)
assert(not listener.pass)
listener:OnGamePadStick("Movement")
assert(listener.pass)
menu:Hide(); menu:OnHide(); tick()
idle()
-- A second menu uses its own button, and never inherits a highlight.
local firstAttrs,firstRoute,firstSelect=attrs,route,selectRoute
attrs={eqdPalette=2,eqdMode="ANGULAR",eqdLatched=true,eqdShown=3,eqdConfirm="F9",eqdGX=100,eqdGY=100}
rawset(env,"EUIQuickdrawButton2",{GetAttribute=function(_,k) return attrs[k] end,
    SetAttribute=function(_,k,v) attrs[k]=v end})
view.palette=2
route,selectRoute="CLICK EUIQuickdrawButton2:MiddleButton","CLICK EUIQuickdrawButton2:RightButton"
escape=route
stick.len=0
open()
probe:OnUpdate(.1)
assert(not tapA())
stick.len=1
probe:OnUpdate(.1)
assert(tapA()==1 and not attrs.eqdDefault and not firstAttrs.eqdDefault)
assert(not tapA(function() rawset(env,"GetCurrentKeyBoardFocus",function() return menu end) end))
rawset(env,"GetCurrentKeyBoardFocus",nil)
idle()
attrs,route,selectRoute=firstAttrs,firstRoute,firstSelect
escape,view.palette=route,1
attrs.eqdDefault=2
menu:OnShow(); tick()
idle()
assert(attrs.eqdDefault==2)
attrs.eqdDefault=nil
open()
rawset(env,"WorldMapFrame",menu)
probe:OnUpdate(.1)
idle()
rawset(env,"WorldMapFrame",nil)
open()
press("")
idle()
assert(env.MelotechEUIQuickdrawDB.enabled == false)
combat=true; latch(); idle(); combat=false
menu:OnShow(); tick()
idle()
enable.set(true)
assert(sampler and probe.events.UPDATE_BINDINGS)
open()
assert(probe.OnUpdate and listener.visible)
probe:OnEvent("PLAYER_LEAVING_WORLD")
idle()
probe:OnEvent("PLAYER_ENTERING_WORLD")
do
    local function close()
        menu:Hide(); menu:OnHide(); tick()
        idle()
        assert(not driver and not next(pendingTimers))
    end
    local initial=#frames
    local showHook,hideHook=menu.OnShow,menu.OnHide
    for i=1,100 do
        open()
        probe:OnUpdate(.05)
        enable.set(false)
        assert(not sampler and not next(probe.events))
        close()
        enable.set(true)
        assert(#frames==initial and sampler and menu.OnShow==showHook and menu.OnHide==hideHook)
    end
    local mode,count,widget=view.LayoutMode,view.ShownCount,view.GetSlotWidget
    view.LayoutMode=function() return "GRID" end
    menu:Show(); menu:OnShow(); tick(); idle()
    view.LayoutMode=mode
    view.ShownCount=function() return 0 end
    menu:OnShow(); tick(); idle()
    view.ShownCount=count
    -- Close before the deferred binding callback and immediately reopen.
    menu:OnShow(); menu:Hide(); menu:OnHide()
    open()
    probe:OnUpdate(.05)
    assert(not tapA(function() view.GetSlotWidget=function() return nil end end))
    view.GetSlotWidget=widget
    assert(not tapA(function() cells[1]={} end))
    cells[1]=nil
    close()
    for _,name in ipairs({"SettingsPanel","GameMenuFrame","MerchantFrame","CharacterFrame","ContainerFrame1"}) do
        open()
        probe:OnUpdate(.05)
        assert(not tapA(function() rawset(env,name,menu) end))
        rawset(env,name,nil)
        close()
    end
    open()
    probe:OnUpdate(.05)
    assert(not tapA(function() probe:OnEvent("PLAYER_LOGOUT") end))
    close()
    local read=env.C_GamePad.GetDeviceMappedState
    open()
    env.C_GamePad.GetDeviceMappedState=function() return nil end
    probe:OnUpdate(.05)
    idle()
    env.C_GamePad.GetDeviceMappedState=read
    close()
    -- A fixed-position menu must not borrow the hidden cursor fallback.
    attrs.eqdFixed=true
    open()
    probe:OnUpdate(.05)
    assert(not tapA(function() mouseVisible=false; x=150 end))
    assert(attrs.eqdGX==100 and attrs.eqdGY==100 and not attrs.eqdDefault)
    attrs.eqdFixed,mouseVisible,x=nil,true,100
    close()
    -- Repeated held input must not turn the 20 Hz fallback into a per-frame poll.
    local reads=0
    env.C_GamePad.GetDeviceMappedState=function() reads=reads+1; return read() end
    open()
    for i=1,5 do
        listener:OnGamePadStick("Right",0,1,1)
        probe:OnUpdate(1/144)
        assert(view.selected==1 and reads==1)
    end
    stick.len=0
    listener:OnGamePadStick("Right",0,0,0)
    probe:OnUpdate(1/144)
    assert(reads==2 and view.selected==1)
    stick.x,stick.y,stick.len=1,-.5,1
    listener:OnGamePadStick("Right",1,-.5,1)
    probe:OnUpdate(1/144)
    assert(reads==3 and view.selected==2)
    stick.len=0
    listener:OnGamePadStick("Right",0,0,0)
    probe:OnUpdate(1/144)
    assert(reads==4 and tapA()==2)
    close()
    env.C_GamePad.GetDeviceMappedState=read
    stick.x,stick.y,stick.len=0,1,1
    if bench then bench.ordinary(env,view,stick,probe,open,close,tapA,enable,frames,listener) end
end
open()
probe:OnUpdate(.1)
for i=1,5 do
    now=now+10
    probe:OnUpdate(.1)
    assert(view.selected==1 and listener.visible and bound==route)
end
assert(tapA()==1)
stick.len=0
now=now+25
probe:OnUpdate(.1)
assert(listener.visible and bound==route and not tapA())
stick.len=1
rawset(env,"WorldMapFrame",menu)
probe:OnUpdate(.1)
rawset(env,"WorldMapFrame",nil)
idle()
open()
combat=true
local secure = assert(loadstring(driver["_onstate-combat"]))
setfenv(secure, {newstate="yes",self={ClearBindings=function() bound,aRoute=nil,nil end}})
secure()
probe:OnEvent("PLAYER_REGEN_DISABLED")
idle()
attrs.eqdLatched=nil; latch(); idle()
attrs.eqdLatched=1
getfenv(latch).down=false; latch(); idle()
getfenv(latch).down=true
cancel.eqdOwner=2; latch(); idle()
cancel.eqdOwner=1
attrs.eqdConfirm="PAD2"; latch(); idle()
attrs.eqdConfirm="F9"
menu:Show()
latch()
menu:OnShow(); tick()
assert(bound==route and aRoute and not listener.visible)
local header=getfenv(latch).control
local pulse=assert(loadstring(header["_onstate-meqdaim"]))
local state=setmetatable({self=header},{__index=sandbox})
setfenv(pulse,state)
local function driverTick()
    local value=combat and "pulse" or "off"
    if header["state-meqdaim"]==value then return end
    header["state-meqdaim"]=value
    sandbox.executing=true
    state.newstate=value
    pulse()
    if not header["state-meqdaim"] then
        state.newstate=nil
        pulse()
    end
    sandbox.executing=false
end
local function edge(down)
    sandbox.down=down
    sandbox.executing=true
    local allow,slot=before()
    if allow==false then
        assert(not proxy.type and not attrs.eqdDefault)
    else
        assert(not down and proxy.type=="click" and proxy.clickbutton==native and attrs.eqdDefault==slot)
        sandbox.message=slot
        after()
        assert(not proxy.type and not attrs.eqdDefault)
    end
    sandbox.executing=false
    return slot
end
stick.len=0
assert(not edge(true) and not edge(false))
stick.x,stick.y,stick.len=1,-.5,1
assert(not edge(true) and not edge(false))
driverTick()
probe:OnUpdate(.1)
assert(view.selected==2 and header.retained==2)
stick.len=0
driverTick()
probe:OnUpdate(.1)
assert(view.selected==2)
assert(not edge(true) and edge(false)==2)
checkDirections(function() driverTick(); probe:OnUpdate(.1) end,
    function() assert(not edge(true)); return edge(false) end)
stick.x,stick.y=1,-.5
driverTick()
probe:OnUpdate(.1)
stick.len=1
assert(not edge(true))
stick.len=0
assert(edge(false)==2)
stick.len=1
edge(true)
stick.x=-1
assert(not edge(false))
driverTick()
edge(true)
attrs.eqdGX=10
assert(not edge(false))
attrs.eqdGX=100
edge(true)
cancel.eqdOwner=2
assert(not edge(false))
cancel.eqdOwner=1
edge(true)
assert(edge(false)==3)
-- Reopen before the driver sees a closed palette, even with A held.
edge(true)
bound,aRoute=nil,nil
attrs.eqdLatched=nil
menu:Hide(); menu:OnHide()
stick.len=0
attrs.eqdLatched=1
menu:Show(); latch(); menu:OnShow(); tick()
assert(not header.retained and not proxy.aim and not edge(false))
driverTick()
assert(not edge(true) and not edge(false))
-- Switch from one confirmed highlight to another, then center before A.
stick.x,stick.y,stick.len=0,1,1
driverTick(); probe:OnUpdate(.008)
assert(view.selected==1)
stick.x,stick.y=-1,-.5
probe:OnUpdate(.008)
assert(view.selected==1 and not edge(true) and not edge(false))
driverTick(); probe:OnUpdate(.008)
assert(view.selected==3)
stick.len=0
driverTick(); probe:OnUpdate(.1)
assert(view.selected==3 and not edge(true) and edge(false)==3)
assert(observer.visible and observer.pass and not camera.pass and not camera.visible)
assert(observer.layer=="BACKGROUND" and camera.layer=="TOOLTIP")
local function input(key)
    local receiver=camera.visible and camera or observer
    assert(receiver.visible)
    receiver:OnGamePadStick(key,1,0,1)
    return receiver.pass
end
assert(input("Left") and input("Right") and input("Movement"))
assert(not input("Camera") and not camera.visible)
assert(input("Right") and not input("Camera"))
assert(input("Left") and input("Movement"))
assert(input("Right") and camera.visible)
probe:OnUpdate(.01)
assert(not camera.visible and not confirm.type)
stick.x,stick.y,stick.len=0,1,1
driverTick()
probe:OnUpdate(.1)
assert(view.selected==1)
if bench then bench.combat(probe,driverTick,header) end
local originalRead=env.C_GamePad.GetDeviceMappedState
local reads=0
env.C_GamePad.GetDeviceMappedState=function() reads=reads+1; return originalRead() end
view.selected=nil
probe:OnUpdate(.1)
probe:OnUpdate(.1)
env.C_GamePad.GetDeviceMappedState=originalRead
assert(reads==0 and view.selected==1 and probe.OnUpdate)
stick.x,stick.y=1,-.5
driverTick()
probe:OnUpdate(.1)
assert(view.selected==2)
stick.x=-1
driverTick()
probe:OnUpdate(.1)
assert(view.selected==3)
stick.len=0
driverTick()
probe:OnUpdate(.1)
assert(view.selected==3 and aRoute and not attrs.eqdDefault)
bound,aRoute=nil,nil -- EUI's cancel owner clears all menu bindings.
attrs.eqdWhy="escaped"
menu:Hide(); menu:OnHide()
attrs.eqdLatched=nil
driverTick()
assert(not header.retained and not header.palette)
attrs.eqdLatched=1
idle()
tick()
menu:Show(); latch(); menu:OnShow(); tick()
assert(input("Right") and camera.visible)
assert(not header.retained and not edge(true) and not edge(false))
stick.x,stick.y,stick.len=0,1,1
driverTick()
edge(true)
assert(proxy.aim==1)
bound,aRoute=nil,nil
attrs.eqdDefault=2
latch()
assert(not header.palette and not header.retained and not proxy.aim and not aRoute)
assert(attrs.eqdDefault==2 and bound==route)
attrs.eqdDefault=nil
latch()
-- Run the full combat budget without altering remaining or waiting in-game.
-- Model 60 frames/s and one secure pulse per 12 frames for 25 seconds.
do
    local start=now
    assert(header.remaining==90)
    for frameNumber=1,1500 do
        now=start+frameNumber/60
        if frameNumber%12==0 then driverTick() end
        probe:OnUpdate(1/60)
        if frameNumber==12 then
            assert(view.selected==1 and header.retained==1)
            stick.len=0
        elseif frameNumber==89*12 then
            assert(header.remaining==1 and view.selected==1)
            edge(true)
            assert(proxy.aim==1)
        elseif frameNumber==90*12 then
            assert(header.remaining==0 and not edge(false))
        elseif frameNumber>=91*12 then
            assert(not header.palette and not header.retained and not view.selected)
        end
        assert(observer.visible and probe.OnUpdate and bound==route and not attrs.eqdDefault)
    end
    stick.x,stick.y,stick.len=1,0,1
    assert(input("Left") and input("Right") and input("Movement"))
    assert(not input("Camera") and not camera.visible)
    driverTick(); probe:OnUpdate(.01)
    assert(not edge(true) and not edge(false) and not header.retained)
    assert(bound==route and not attrs.eqdDefault)
    -- B goes to EUI. Exercise our wrapper, then model EUI's native teardown.
    getfenv(latch).button="MiddleButton"
    latch()
    assert(not header.palette and not header.retained)
    getfenv(latch).button="LeftButton"
    attrs.eqdLatched=nil
    bound,aRoute=nil,nil
    menu:Hide(); menu:OnHide(); tick()
    idle()
    attrs.eqdLatched=1
    stick.len=0
end
menu:Show(); latch(); menu:OnShow(); tick()
assert(input("Right") and camera.visible)
camera:OnGamePadStick("Movement")
assert(not camera.visible and not observer.visible)
bound,aRoute=nil,nil
menu:Hide(); menu:OnHide(); tick()
menu:Show(); latch(); menu:OnShow(); tick()
assert(input("Right") and camera.visible)
stick.x,stick.y,stick.len=0,1,1
driverTick()
assert(header.retained==1)
local beforeCancel=header.remaining
getfenv(latch).button="MiddleButton"
latch()
assert(header.remaining==beforeCancel and header.retained==1)
getfenv(latch).button="RightButton"
latch()
assert(header.remaining==beforeCancel and header.retained==1)
getfenv(latch).button="LeftButton"
local map=frame()
map.IsProtected=function() return false end
map:Show()
rawset(env,"WorldMapFrame",map)
local savedRoute=aRoute
aRoute="MAP"
probe:OnUpdate(.1)
assert(not timers[.35] and header.retained==1)
assert(not observer.visible and not camera.visible and probe.OnUpdate)
map:Hide(); probe:OnUpdate(.008)
assert(not observer.visible)
aRoute=savedRoute; probe:OnUpdate(.008)
assert(observer.visible and probe.OnUpdate and view.selected==1)
stick.x,stick.y=1,-.5
driverTick(); probe:OnUpdate(.008)
assert(view.selected==2)
map:Show(); probe:OnUpdate(.1)
map:Hide()
rawset(env,"SettingsPanel",menu)
probe:OnUpdate(.008)
assert(not observer.visible and not camera.visible and probe.OnUpdate)
stick.x=-1
driverTick(); probe:OnUpdate(.008)
assert(view.selected==3 and not observer.visible)
rawset(env,"SettingsPanel",nil)
rawset(env,"WorldMapFrame",nil)
probe:OnUpdate(.008)
assert(observer.visible and view.selected==3)
stick.len=0
assert(not edge(true) and edge(false)==view.selected)
rawset(env,"GetCurrentKeyBoardFocus",function() return menu end)
probe:OnUpdate(.008)
assert(not observer.visible)
rawset(env,"GetCurrentKeyBoardFocus",nil)
probe:OnUpdate(.008)
assert(observer.visible and view.selected==3)
bound,aRoute=nil,nil
menu:Hide(); menu:OnHide(); tick()
menu:Show(); menu:OnShow()
menu:Hide(); menu:OnHide(); tick()
idle()
menu:Show(); latch(); menu:OnShow(); tick()
assert(observer.visible)
combat=false
probe:OnEvent("PLAYER_REGEN_ENABLED")
assert(not observer.visible and not camera.visible and probe.OnUpdate and listener.visible and aRoute and bound==route)
assert(getfenv(latch).control.ready)
listener:OnGamePadStick("Right")
assert(not listener.pass)
listener:OnGamePadStick("Movement")
assert(listener.pass)
stick.x,stick.y,stick.len=0,1,1
driverTick()
probe:OnUpdate(.1)
assert(view.selected==1)
bound,aRoute=nil,nil
menu:Hide(); menu:OnHide(); tick()
idle()
assert(getfenv(latch).control.ready)
assert(not driver)
local settingsWindow=frame()
settingsWindow.IsProtected=function() return true end
rawset(env,"SettingsPanel",settingsWindow)
map.IsProtected=function() return true end
rawset(env,"WorldMapFrame",map)
probe:OnEvent("UPDATE_BINDINGS")
assert(header.worldMap==map and header.mapGuard)
map:Hide()
combat=true
latch()
driverTick()
assert(header.retained==1)
edge(true)
settingsWindow:Show()
assert(not edge(false))
assert(not edge(true))
settingsWindow:Hide()
rawset(env,"SettingsPanel",nil)
edge(true)
map:Show()
assert(not edge(false))
driverTick()
assert(not header.retained and not header.palette)
combat=false
bound,aRoute=nil,nil
rawset(env,"WorldMapFrame",nil)
prior="JUMP"
probe:OnEvent("UPDATE_BINDINGS")
combat=true; latch(); idle(); combat=false
prior=""
probe:OnEvent("UPDATE_BINDINGS")
-- Nested ARC. Quickdraw owns the displayed cell and hit test.
local claim={parent=1,angle=0,base=3,n=2,rows={{radius=100,n=1,step=.2},{radius=150,n=1,step=.2}}}
function view:ChildRingPos(c,j)
    local row=j<=c.rows[1].n and c.rows[1] or c.rows[2]
    local k=row==c.rows[1] and j or j-c.rows[1].n
    return row.radius,c.angle+(k-(row.n+1)/2)*row.step
end
view.claims={claim}
local oldCell=view.CellSlot
function view:CellSlot(i)
    if i>3 then return i,claim end
    return oldCell(self,i)
end
function view:ArmedClaim() return attrs.eqdArmed end
function view:UpdateNestShown() self.openNest=attrs.eqdArmed end
function view:HitTest(theta,radius)
    assert(self.openNest==1)
    if math.abs(theta)>1 then return 2 end
    return radius==100 and 4 or 5
end
attrs.eqdPal1,attrs.eqdTotal,attrs.eqdGBase1,attrs.eqdGNum1,attrs.eqdCRows1=true,5,3,2,2
open()
local function aim(len)
    stick.x,stick.y,stick.len=0,len,len
    probe:OnUpdate(.1)
end
aim(1)
assert(attrs.eqdArmed==1 and view.openNest==1 and not tapA())
aim(0)
local function steer(deg,len)
    stick.len=len or 1
    stick.x,stick.y=math.sin(math.rad(deg))*stick.len,math.cos(math.rad(deg))*stick.len
    probe:OnUpdate(.1)
end
steer(-6)
assert(view.selected==4)
steer(6)
steer(6,.45)
assert(view.selected==5)
aim(0)
assert(tapA()==5 and not attrs.eqdDefault)
attrs.eqdTotal=4
assert(not tapA())
attrs.eqdTotal=5
menu:Hide(); menu:OnHide(); tick()
assert(not attrs.eqdArmed)
idle()
open()
aim(1); aim(0)
steer(180)
assert(not attrs.eqdArmed and not tapA())
menu:Hide(); menu:OnHide(); tick()
-- A seven-plus-two layout, including icons left and right of the angle seam.
claim.n,claim.angle=9,math.pi
claim.rows={{radius=100,n=7,step=.2},{radius=150,n=2,step=.18}}
attrs.eqdGNum1,attrs.eqdTotal=9,12
function view:HitTest(theta,radius)
    for j=1,claim.n do
        local r,a=self:ChildRingPos(claim,j)
        if r==radius and theta==a then return claim.base+j end
    end
end
open()
aim(1); aim(0)
for i,expected in ipairs({4,5,6,11,7,12,8,9,10}) do
    steer(180+(i-5)*12)
    assert(view.selected==expected and tapA()==expected)
    aim(0)
    assert(view.selected==expected and tapA()==expected)
end
menu:Hide(); menu:OnHide(); tick()
idle()
-- Same seven-plus-two ARC, with no SCROLL attributes or insecure slot inputs.
attrs.eqdStartDeg=-180
attrs.eqdClaims,attrs.eqdCAngle1=1,180
local function row(i,base,n,step)
    local tag="eqdCR1_"..i
    attrs[tag.."N"],attrs[tag.."Base"]=n,base
    attrs[tag.."StepDeg"]=math.deg(step)
    attrs[tag.."StartDeg"]=(180-math.deg(step)*n/2)%360
end
row(1,3,7,.2)
row(2,10,2,.18)
map:Hide() -- The protected map reference survives the previous interruption test.
local function combatAim(deg,len)
    stick.len=len or 1
    stick.x,stick.y=math.sin(math.rad(deg))*stick.len,math.cos(math.rad(deg))*stick.len
    driverTick()
    probe:OnUpdate(.01)
end
combat=true
menu:Show(); latch(); menu:OnShow(); tick()
combatAim(180)
assert(attrs.eqdArmed==1 and view.openNest==1 and view.selected==1)
assert(not edge(true) and not edge(false))
combatAim(180,0)
assert(not edge(true) and not edge(false))
for i,expected in ipairs({4,5,6,11,7,12,8,9,10}) do
    combatAim(180+(i-5)*12)
    assert(view.selected==expected and header.retained==expected)
    assert(not edge(true) and edge(false)==expected)
    combatAim(0,0)
    assert(view.selected==expected and not edge(true) and edge(false)==expected)
end
edge(true)
attrs.eqdTotal=11
assert(not edge(false))
attrs.eqdTotal=12
combatAim(0)
assert(not attrs.eqdArmed and not header.retained and not edge(true) and not edge(false))
attrs.eqdCRows1,attrs.eqdGNum1,attrs.eqdTotal=1,7,10
claim.n=7
claim.rows[2]=nil
combatAim(180); combatAim(0,0); combatAim(180)
assert(view.selected==7 and not edge(true) and edge(false)==7)
edge(true)
attrs.eqdArmed=nil
assert(not edge(false))
driverTick()
assert(not header.retained)
attrs.eqdCR1_1Base=2
combatAim(180)
assert(not header.branch and not header.retained and not attrs.eqdArmed)
bound,aRoute=nil,nil
menu:Hide(); menu:OnHide(); tick()
combat=false
probe:OnEvent("PLAYER_REGEN_ENABLED")
idle()
open()
env.C_GamePad.GetDeviceMappedState=function() error("device gone") end
probe:OnUpdate(.1)
idle()
assert(chatCount==1 and env.MelotechEUIQuickdrawDB.log==nil)
enable.set(false)
assert(not sampler and not next(probe.events) and not enable.get())
idle()
print("Lua smoke tests passed")
