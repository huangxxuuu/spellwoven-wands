local C=require("nw/constants/projectile_runtime").beam
local M={hold=C.hold,fade=C.fade,lifetime=C.hold+C.fade,interval=C.interval,snapshot_interval=C.snapshot_interval}
M.front_max_age=M.snapshot_interval*C.front_snapshot_count+1/C.front_frame_rate
M.front_max_distance=require("nw/spell_limits").max_speed*M.front_max_age

function M.width(age)
    return math.max(0,math.min(1,(M.lifetime-math.max(0,age))/M.fade))
end

-- Only the live projectile supplies a reusable buffer. Its completed sweeps
-- never move. Preview/tool callers can edit a segment between ordinary encodes.
function M.encode(segments,now,buffer)
    local rows=buffer or {}
    local count=1
    rows[1]=string.format("1,%.3f",now)
    for _,s in ipairs(segments) do
        local age=math.max(0,now-s.born)
        if age<M.lifetime then
            if buffer then
                if not s._path_start then
                    s._path_start=string.format(";%d,%.3f,%.3f,%.3f,%.3f,",s.id,s.x1,s.z1,s.x2,s.z2)
                    s._path_end=string.format(",%.4f",s.radius)
                end
                rows[count+1],rows[count+2],rows[count+3]=s._path_start,string.format("%.3f",age),s._path_end
                count=count+3
            else
                count=count+1
                rows[count]=string.format(";%d,%.3f,%.3f,%.3f,%.3f,%.3f,%.4f",
                    s.id,s.x1,s.z1,s.x2,s.z2,age,s.radius)
            end
        end
    end
    for index=#rows,count+1,-1 do rows[index]=nil end
    return table.concat(rows)
end

-- A private reader belongs to one visual. Its rows are borrowed until the
-- next decode. The ordinary single-argument API still returns owned tables.
function M.decode(text,reader)
    if type(text)~="string" or text=="" then return end
    if reader and reader.text==text then return reader.snapshot end
    local rows=text:gmatch("[^;]+")
    local header=rows()
    if not header then return end
    local version,stamp=header:match("^(%d+),([%d%.%-]+)$")
    stamp=tonumber(stamp)
    if version~="1" or not stamp then return end
    local result=reader and reader.snapshot or {segments={}}
    local values=reader and reader.values or {}
    if reader then
        reader.text=nil
        reader.snapshot,reader.values=result,values
    end
    local segments,index=result.segments,0
    for row in rows do
        local count=0
        for value in row:gmatch("[^,]+") do
            count=count+1
            if count>7 then return end
            local number=tonumber(value)
            if not number or number~=number or math.abs(number)==math.huge then return end
            values[count]=number
        end
        if count~=7 or values[1]<1 or values[1]%1~=0 or values[6]<0 or values[7]<0 then return end
        index=index+1
        local segment=segments[index]
        if not segment then segment={};segments[index]=segment end
        segment.id,segment.x1,segment.z1=values[1],values[2],values[3]
        segment.x2,segment.z2,segment.age,segment.radius=values[4],values[5],values[6],values[7]
    end
    for i=#segments,index+1,-1 do segments[i]=nil end
    result.time=stamp
    if reader then reader.text=text end
    return result
end

return M
