-- Execute modmain with a DST-style mod environment separate from script globals.
local function boot(mode,master,expected)
    local init,task,loaded,ran
    local env,G={},{}
    env.env,env.GLOBAL=env,G
    env.Asset=function() return {} end
    env.GetModConfigData=function(key)
        assert(key=="development_smoke")
        return mode
    end
    env.AddSimPostInit=function(fn)
        assert(not init)
        init=fn
    end
    G.require=function(name)
        if name=="nw/bootstrap" then
            return {configure=function() end,install=function() end}
        end
        assert(mode,"normal startup loaded "..name)
        if name=="nw/development" then return require(name) end
        assert(master and name==expected and not loaded,name)
        loaded=name
        return {run=function(first,second)
            if expected=="nw/smoke_default" then
                assert(first==env and second==G)
            else
                assert(first==G.TheWorld)
            end
            ran=true
        end}
    end
    local start=assert(loadfile("mod/modmain.lua"))
    setfenv(start,env)
    start()
    assert(not loaded and not task)
    if not mode then assert(not init);return end
    G.TheWorld={ismastersim=master,DoTaskInTime=function(self,delay,callback)
        assert(self==G.TheWorld and delay==2 and not task)
        task=callback
    end}
    init()
    if not master then assert(not loaded and not task);return end
    assert(task and not ran)
    task(G.TheWorld)
    assert(ran)
end

boot(false,true)
boot(nil,true)
boot(true,false)
boot("bounds",false)
boot(true,true,"nw/smoke_default")
boot("legacy",true,"nw/smoke_default")
for mode,suffix in pairs({
    loot_only="loot_only",balance="balance",dark_fog="dark_fog",dustbox="dustbox",
    crafting="crafting_filter",journal="spelljournal",wands="wand_generation",
    revision="revision",bag_bonus="bag_bonus",scenes="test_scenes",
    cleanup="motion_cleanup",bounds="world_bounds",
}) do
    boot(mode,true,"nw/smoke_"..suffix)
end
