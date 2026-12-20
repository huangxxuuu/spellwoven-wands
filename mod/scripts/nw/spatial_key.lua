-- Integer cell coordinates, integer padding and a scan tag group. The common
-- case fits in 51 exact bits of a Lua number (16 + 16 + 16 + 3). Keep large
-- modded maps and oversized queries distinct without clamping their values.
return function(cx,cz,pad,group)
    if cx>=-32768 and cx<32768 and cz>=-32768 and cz<32768
        and pad>=0 and pad<65536 and group>=0 and group<8 then
        return (((cx+32768)*65536+cz+32768)*65536+pad)*8+group
    end
    return cx..":"..cz..":"..pad..":"..group
end
