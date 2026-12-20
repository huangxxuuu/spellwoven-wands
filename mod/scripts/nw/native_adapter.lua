-- Lua 5.1 callbacks may share an upvalue across several timeline entries.
-- Probe the complete group before changing either closures or state methods.
local M={}
function M.upvalue(fn,wanted,limit)
    if type(fn)~="function" or not (debug and type(debug.getupvalue)=="function") then return end
    for i=1,limit do
        local ok,name,value=pcall(debug.getupvalue,fn,i)
        if not ok or not name then return end
        if name==wanted then return value,i end
    end
end

function M.source(fn,file)
    if type(fn)~="function" or not (debug and type(debug.getinfo)=="function") then return false end
    local ok,info=pcall(debug.getinfo,fn,"S")
    if not (ok and info and info.what=="Lua" and type(info.source)=="string") then return false end
    local source=info.source:gsub("\\","/")
    return source:sub(-#file)==file
end

function M.stage(changes,owner,key,original,replacement)
    changes[#changes+1]={owner=owner,key=key,original=original,replacement=replacement}
end

local function read(site)
    if type(site.owner)=="table" then return site.owner[site.key] end
    if not (debug and type(debug.getupvalue)=="function" and type(debug.setupvalue)=="function") then return end
    local ok,name,value=pcall(debug.getupvalue,site.owner,site.key)
    if ok and name then return value end
end

local function write(site,value)
    if type(site.owner)=="table" then
        site.owner[site.key]=value
    else
        return debug.setupvalue(site.owner,site.key,value)
    end
end

local function rollback(changes,last)
    for i=last,1,-1 do
        local site=changes[i]
        -- An intervening third-party replacement belongs to its installer.
        if read(site)==site.replacement then
            if type(site.owner)=="table" then rawset(site.owner,site.key,site.raw)
            else pcall(write,site,site.original) end
        end
    end
end

function M.install(changes)
    for _,site in ipairs(changes) do
        if read(site)~=site.original then return false,"native callback changed before installation" end
        if type(site.owner)=="table" then site.raw=rawget(site.owner,site.key) end
    end
    for i,site in ipairs(changes) do
        local current=read(site)
        if current~=site.replacement then
            if current~=site.original or not pcall(write,site,site.replacement) or read(site)~=site.replacement then
                rollback(changes,i)
                return false,"native callback installation failed"
            end
        end
    end
    return true
end

function M.pack(...) return {n=select("#",...),...} end
function M.result(ok,...)
    if not ok then error((...),0) end
    return ...
end

-- Pass results through varargs, including no results or trailing nils.
local function restore_field(object,key,previous,wrapper,...)
    if rawget(object,key)==wrapper then rawset(object,key,previous) end
    return M.result(...)
end
function M.with_field(object,key,wrapper,fn,...)
    local previous=rawget(object,key)
    rawset(object,key,wrapper)
    return restore_field(object,key,previous,wrapper,pcall(fn,...))
end

-- A recursive native spawner can share its own binding with the outer
-- callback. Only nest over our wrappers, never overwrite a foreign one.
local active={}
local function restore_upvalue(site,...)
    active[site.replacement]=nil
    if read(site)==site.replacement then write(site,site.original) end
    return M.result(...)
end
function M.with_upvalue(owner,key,expected,wrapper,fn,...)
    local site={owner=owner,key=key,replacement=wrapper}
    local previous=read(site)
    if previous==wrapper or previous~=expected and active[previous]~=expected then return fn(...) end
    site.original=previous
    if not M.install({site}) then return fn(...) end
    active[wrapper]=expected
    return restore_upvalue(site,pcall(fn,...))
end
return M
