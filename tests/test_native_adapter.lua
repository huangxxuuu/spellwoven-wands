local Adapter=require("nw/native_adapter")
local function original() return "original" end
local function outer() return "outer" end
local function inner() return "inner" end
local function foreign() return "foreign" end
local object=setmetatable({},{__index={method=original}})
local function nested()
    assert(object:method()=="outer")
    local function fail()
        assert(object:method()=="inner")
        error("nested failure")
    end
    assert(not pcall(Adapter.with_field,object,"method",inner,fail))
    assert(object:method()=="outer")
    return nil,2,nil
end
local result=Adapter.pack(Adapter.with_field(object,"method",outer,nested))
assert(result.n==3 and result[2]==2 and rawget(object,"method")==nil)
Adapter.with_field(object,"method",outer,function() object.method=foreign end)
assert(object.method==foreign)
object.method=nil

local function make_site(fn)
    return function() return fn() end
end
local call=make_site(original)
local _,index=Adapter.upvalue(call,"fn",4)
local function recurse()
    assert(call()=="outer")
    assert(Adapter.with_upvalue(call,index,original,inner,call)=="inner")
    assert(call()=="outer")
    error("outer failure")
end
assert(not pcall(Adapter.with_upvalue,call,index,original,outer,recurse))
assert(call()=="original")
Adapter.with_upvalue(call,index,original,outer,function() debug.setupvalue(call,index,foreign) end)
assert(call()=="foreign")
assert(Adapter.with_upvalue(call,index,original,inner,call)=="foreign")

local changes={}
Adapter.stage(changes,object,"method",original,outer)
Adapter.stage(changes,call,index,foreign,inner)
local setup=debug.setupvalue
debug.setupvalue=nil
assert(not Adapter.install(changes) and rawget(object,"method")==nil)
debug.setupvalue=function() error("unwritable") end
assert(not Adapter.install(changes) and rawget(object,"method")==nil)
debug.setupvalue=function() object.method=foreign;error("foreign override") end
assert(not Adapter.install(changes) and object.method==foreign)
debug.setupvalue=setup
assert(call()=="foreign")
