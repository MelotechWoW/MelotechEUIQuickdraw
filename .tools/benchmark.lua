-- Development only. MEQD_BENCH=1 enables this in the Lua smoke harness.
-- Report batch means, never single-call timings from a coarse host clock.
if jit then jit.off(); jit.flush() end
local function measure(label,n,fn)
    for i=1,100 do fn() end
    local times={}
    for batch=1,21 do
        collectgarbage("collect")
        local start=os.clock()
        for i=1,n do fn() end
        times[batch]=(os.clock()-start)*1000000/n
    end
    table.sort(times)
    collectgarbage("collect")
    collectgarbage("stop")
    local mem=collectgarbage("count")
    for i=1,1000 do fn() end
    local allocated=(collectgarbage("count")-mem)*1024/1000
    collectgarbage("restart")
    collectgarbage("collect")
    print(string.format("%s n=%d median=%.3f p95=%.3f us/op gross=%.1f B/op",label,n,times[11],times[20],allocated))
end

local function ordinary(env,view,stick,probe,open,close,tap,enable,frames,listener)
    print("Quickdraw simulated Lua benchmark",_VERSION,jit and jit.version or "standard","JIT off")
    local function idle()
        for _,f in ipairs(frames) do assert(not f.OnUpdate) end
    end
    enable.set(false); idle()
    enable.set(true); idle()
    measure("empty callback",100000,function() end)
    local read=env.C_GamePad.GetDeviceMappedState
    measure("mock device",20000,read)
    local function cycle() open(); close() end
    measure("open+close",2000,cycle)
    local size=#frames
    collectgarbage("collect")
    local before=collectgarbage("count")
    for i=1,10000 do cycle() end
    collectgarbage("collect")
    print(string.format("10000 cycles retained %.2f KiB frames %+d",collectgarbage("count")-before,#frames-size))
    idle()
    stick.x,stick.y,stick.len=0,1,1
    open()
    probe:OnUpdate(.1)
    measure("ordinary frame 60Hz",20000,function() probe:OnUpdate(1/60) end)
    measure("held input frame 60Hz",20000,function() listener:OnGamePadStick("Right",0,1,1); probe:OnUpdate(1/60) end)
    measure("A down+up with mock cleanup",3000,function() assert(tap()==1) end)
    close()
    -- Measure schedule delay and 33 ms flicks over every starting phase.
    -- No real time passes. The focus and game APIs are mocks.
    local set=view.SetSelection
    for _,hz in ipairs({60,90,120,144}) do
        view.selected=nil
        local reads,paints=0,0
        env.C_GamePad.GetDeviceMappedState=function() reads=reads+1; return read() end
        view.SetSelection=function(self,i) paints=paints+1; return set(self,i) end
        open()
        for i=1,hz*10 do listener:OnGamePadStick("Right",0,1,1); probe:OnUpdate(1/hz) end
        assert(paints==1)
        close()
        view.selected=nil
        local total=reads
        local delays,missed={},0
        for phase=0,hz-1 do
            open()
            stick.len=0
            for i=1,phase do probe:OnUpdate(1/hz) end
            stick.len=1
            listener:OnGamePadStick("Right",0,1,1)
            local ticks=0
            repeat
                ticks=ticks+1
                probe:OnUpdate(1/hz)
                assert(ticks<=hz)
            until view.selected==1
            delays[#delays+1]=ticks*1000/hz
            if ticks>math.floor(hz/30) then missed=missed+1 end
            close()
            view.selected=nil
        end
        table.sort(delays)
        print(string.format("%dHz reads/10s=%d highlight median=%.2f p95=%.2f ms short misses=%d/%d",
            hz,total,delays[math.ceil(hz/2)],delays[math.ceil(hz*.95)],missed,hz))
    end
    view.SetSelection=set
    env.C_GamePad.GetDeviceMappedState=read
end

local function combat(probe,driverTick,header)
    local budget=header.remaining
    measure("combat preview 60Hz",20000,function() probe:OnUpdate(1/60) end)
    assert(header.remaining==budget)
    -- Keep the simulated secure pulse in one valid top-level menu.
    measure("combat secure pulse",10000,function()
        header.remaining=budget
        driverTick()
    end)
    header.remaining=budget
end
return {ordinary=ordinary,combat=combat}
