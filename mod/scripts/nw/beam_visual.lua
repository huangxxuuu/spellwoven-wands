local C=require("nw/constants/visuals/beam_visual")
local Path=require("nw/beam_path")
local Front=require("nw/beam_front")
local Glow=require("nw/projectile_glow")
local Budget=require("nw/trail_budget")
local Flight=require("nw/elemental_flight")
local Pool=require("nw/visual_pool")
local BASE_RADIUS=require("nw/constants/projectile_runtime").size.hit_radius
local M={}
local FRAME=C.frame
local BANK=C.bank
local MATERIAL_SLICES=C.material_slices
local MATERIAL_FRAMES=C.material_frames
local SUBDIVISIONS=C.subdivisions
local NATIVE_LENGTH=C.native_length
local NATIVE_WIDTH=C.native_width
local BEAM_WIDTH_SCALE=C.beam_width_scale
local STAR_SCALE=C.star_scale
local HEAD_BANK=C.head_bank
local HEAD_WIDTH=C.head_width
local HEAD_PERIOD=C.head_period
local HEAD_RATE=C.head_rate
local HEAD_SORT_RADIUS=STAR_SCALE*C.head_sort_pixels/C.head_pixels
local HEAD_CONNECTOR_LENGTH=C.head_connector_length
local START_TAPER_RADIUS=C.start_taper_radius
local CONNECTOR_NATIVE_LENGTH=C.connector_native_length
local CONNECTOR_RESERVE=C.connector_reserve
local JOIN_EPS=C.join_eps
local JOIN_OVERLAP=C.join_overlap
local NATIVE_PERIOD=MATERIAL_FRAMES/C.animation_fps
local TIP_MAX_DISTANCE=Path.front_max_distance
local TIP_MAX_AGE=Path.front_max_age

-- Light override alone can leave a coloured silhouette against dark ground.
-- Sample every visible piece at its final world position; the viewer's ambient
-- floor and clock are the only values shared by the batch.
function M.shade(fx,alpha,ambient,clock,visible)
    if visible==false then
        if not fx._nw_beam_hidden then fx:Hide();fx._nw_beam_hidden=true end
        return
    elseif fx._nw_beam_hidden then fx:Show();fx._nw_beam_hidden=nil end
    local state=fx._nw_beam_light or {}
    fx._nw_beam_light=state
    local x,y,z
    if not ambient or ambient<Glow.threshold then x,y,z=fx.Transform:GetWorldPosition() end
    local value=Glow.strength_at(state,x,y,z,clock,ambient)
    local opacity=alpha*value
    if not fx._nw_beam_clip or state.light~=value then
        fx.AnimState:SetLightOverride(value)
        state.light=value
    end
    if not fx._nw_beam_clip or state.opacity~=opacity then
        fx.AnimState:SetMultColour(1,1,1,opacity)
        state.opacity=opacity
    end
end

local function play(fx,phase,animation)
    local head=animation:sub(1,4)=="head"
    if fx._nw_beam_clip~=animation then
        fx._nw_beam_clip=animation
        fx.AnimState:PlayAnimation(animation,true)
        if head then fx.AnimState:SetDeltaTimeMultiplier(HEAD_RATE) end
    else return end
    fx.AnimState:SetTime(head and (phase*HEAD_RATE)%HEAD_PERIOD or phase%NATIVE_PERIOD)
end

local function new_piece(phase,animation)
    local fx=CreateEntity()
    fx:AddTag("can_offset_sort_pos")
    fx.entity:AddTransform();fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
    local isbeam=animation:sub(1,5)=="beam_" or animation:sub(1,5)=="fade_"
    local ishead=animation:sub(1,4)=="head"
    local bank=isbeam and BANK or HEAD_BANK
    fx.AnimState:SetBank(bank);fx.AnimState:SetBuild(bank)
    fx.AnimState:SetOrientation(ishead and ANIM_ORIENTATION.BillBoard or ANIM_ORIENTATION.OnGround)
    fx.AnimState:SetFinalOffset(ishead and C.head_offset or isbeam and C.beam_offset or C.connector_offset)
    fx.AnimState:SetMultColour(1,1,1,1)
    play(fx,phase,animation)
    return fx
end

local function discard_fx(fx)
    if fx:IsValid() then fx:Remove() end
end

local function clip_name(id,index,count)
    local stem="beam_"..((id-1)%MATERIAL_SLICES)
    return count==1 and stem or stem.."_part_"..(index-1)
end

local function beam_piece(s,id,phase)
    -- The full-span clip has the identical UV window and clock. When the
    -- detail budget is full, retain the path with a single local light sample.
    local count=Budget.can_emit(s.inst,SUBDIVISIONS) and SUBDIVISIONS or 1
    local slices={}
    for index=1,count do
        local fx=new_piece(phase,clip_name(id,index,count))
        if count>1 then Budget.track(fx,phase,discard_fx) end
        slices[index]=fx
    end
    slices[1]._nw_beam_slices=slices
    return slices[1]
end

local function discard_piece(part)
    if not part then return end
    local slices=part.fx._nw_beam_slices
    if slices then
        for _,fx in ipairs(slices) do
            if fx._trail_record then Budget.remove(fx) else discard_fx(fx) end
        end
    else discard_fx(part.fx) end
end

local function sort_at_head(fx,s,x,z,x1,z1,x2,z2,halfwidth)
    local anchor=s.ended and s.endpoint or s.anchor
    if s.head and anchor then
        local hx,hz=s.front_x,s.front_z
        local ax,az=x1-hx,z1-hz
        local bx,bz=x2-hx,z2-hz
        local px,pz=az*s.sort_c-ax*s.sort_s,(ax*s.sort_c+az*s.sort_s)*s.sort_pitch
        local qx,qz=bz*s.sort_c-bx*s.sort_s,(bx*s.sort_c+bz*s.sort_s)*s.sort_pitch
        local dx,dz=qx-px,qz-pz
        local length_sq=dx*dx+dz*dz
        local t=length_sq>0 and math.max(0,math.min(1,-(px*dx+pz*dz)/length_sq)) or 0
        if (px+t*dx)^2+(pz+t*dz)^2<=(math.max(BASE_RADIUS,anchor.radius)*HEAD_SORT_RADIUS+halfwidth)^2 then
            fx.AnimState:SetSortWorldOffset(hx-x,0,hz-z)
            return
        end
    end
    fx.AnimState:SetSortWorldOffset(0,0,0)
end

local function clamp(value)
    return math.max(0,math.min(1,value))
end

local function smoothstep(value)
    local t=clamp(value)
    return t*t*(3-2*t)
end

local function connected(left,right)
    return left and right and right.id==left.id+1
        and math.abs(left.x2-right.x1)<=JOIN_EPS
        and math.abs(left.z2-right.z1)<=JOIN_EPS
end

local function sync_chains(s,now)
    local ids=s.ids
    if not ids then
        ids={}
        for id in pairs(s.parts) do ids[#ids+1]=id end
        table.sort(ids)
        s.ids=ids
    end
    for _,id in ipairs(ids) do
        local part=s.parts[id]
        local previous=s.parts[id-1]
        if connected(previous,part) then
            part.start_born=math.min(part.born,previous.born)
            part.origin_dist=previous.origin_dist+previous.length
            part.chain_root=previous.chain_root
        else
            if part.start_born==nil then part.start_born=part.born-FRAME
            else part.start_born=math.min(part.start_born,part.born) end
            if part.origin_dist==nil then
                part.origin_dist=(id==1 or now-part.born<Path.hold) and 0 or math.huge
            end
            part.chain_root=part.chain_root or id
        end
    end
    return ids
end

local function taper_length(part,s)
    local target=START_TAPER_RADIUS*part.radius
    local connector=s.connector
    if connector and connector.chain_root==part.chain_root and connector.junction_dist then
        return math.min(target,math.max(.001,connector.junction_dist))
    end
    return target
end

local function profile_at(part,dist,born_at,now,s)
    local age=math.max(0,now-born_at)
    local age_w=Path.width(age)
    if age>=Path.lifetime-.000001 or age_w<=0 then return 0,0 end
    local start_w=1
    if dist<math.huge then
        local span=taper_length(part,s)
        if span>0 and dist<span then start_w=clamp(dist/span) end
    end
    return smoothstep(age_w)*smoothstep(start_w),age_w*start_w
end

local function visible_length(part,s)
    return math.max(0,part.length-(s.front_clips[part.id] or 0))
end

local function set_line(part,x1,z1,x2,z2,radius,length)
    part.x1,part.z1,part.x2,part.z2=x1,z1,x2,z2
    part.radius,part.length=radius,length
    part.ux,part.uz=(x2-x1)/length,(z2-z1)/length
    part.rotation=-math.deg(math.atan2(z2-z1,x2-x1))
    part.held_height=nil
end

local function measure_join(left,right,s,now)
    if not connected(left,right) then return 0 end
    local a,b=visible_length(left,s),visible_length(right,s)
    if a<=.001 or b<=.001 then return 0 end
    local ux,uz=left.ux,left.uz
    local vx,vz=right.ux,right.uz
    if math.abs(left.x1+ux*a-right.x1)>JOIN_EPS
        or math.abs(left.z1+uz*a-right.z1)>JOIN_EPS then return 0 end
    local joint_scale,joint_alpha=profile_at(left,(left.origin_dist or math.huge)+left.length,left.born,now,s)
    if joint_scale<=0 or joint_alpha<=0 then return 0 end
    local base=joint_alpha>=1
        and math.min(JOIN_OVERLAP,C.overlap_fraction*math.min(a,b)/SUBDIVISIONS) or 0
    local dot=math.max(-1,math.min(1,ux*vx+uz*vz))
    local halfwidth=BEAM_WIDTH_SCALE*math.max(left.radius,right.radius)*joint_scale
    local turn=halfwidth*math.sqrt((1-dot)/math.max(.000001,1+dot))
    return math.min(base+turn,halfwidth,C.join_length_limit*math.min(a,b))
end

-- Adjacent slices ask for the same join from opposite sides of the seam.
-- Neither the connector nor the clip map changes within this draw pass.
local function join_overlap(left,right,s,now)
    if not left or not right then return 0 end
    if left.join_pass~=s.draw_pass then
        left.join_pass=s.draw_pass
        left.join=measure_join(left,right,s,now)
    end
    return left.join
end

-- Slices are unparented native animations. During a fully lit hold they keep
-- playing without any Lua writes. Only skip a segment if its entire projected
-- length, including the joins, is outside the head's sorting footprint.
local function clear_of_head(part,s,back,forward)
    local anchor=s.ended and s.endpoint or s.anchor
    if not s.head or not anchor then return true end
    local dx,dz=part.x1-s.front_x,part.z1-s.front_z
    local px,pz=dz*s.sort_c-dx*s.sort_s,(dx*s.sort_c+dz*s.sort_s)*s.sort_pitch
    local extent=part.length+back+forward+JOIN_OVERLAP+JOIN_EPS
        +math.max(BASE_RADIUS,anchor.radius)*HEAD_SORT_RADIUS+part.radius*BEAM_WIDTH_SCALE
    return px*px+pz*pz>extent*extent
end

local function draw(part,height,clip,s,now)
    local length=math.max(0,part.length-(clip or 0))
    local ux,uz=part.ux,part.uz
    if not part.fx:IsValid() then
        discard_piece(part)
        part.fx=beam_piece(s,part.id,now)
        part.held_height=nil
    end
    local slices=part.fx._nw_beam_slices
    local count=#slices
    local piece_length=length/count
    local previous=s.parts[part.id-1]
    local following=s.parts[part.id+1] or s.tip and s.tip.id==part.id+1 and s.tip
    local back=join_overlap(previous,part,s,now)
    local forward=join_overlap(part,following,s,now)
    local start_born=part.start_born or part.born
    local origin_dist=part.origin_dist or math.huge
    if not clip and part~=s.tip and s.ambient>=Glow.threshold
        and now-start_born<Path.hold-.000001 and clear_of_head(part,s,back,forward) then
        local taper=taper_length(part,s)
        if height==part.held_height and origin_dist==part.held_origin and taper==part.held_taper
            and back==part.held_back and forward==part.held_forward then return end
        part.held_height,part.held_origin,part.held_taper=height,origin_dist,taper
        part.held_back,part.held_forward=back,forward
    else
        part.held_height=nil
    end
    local rotation=part.rotation
    local span_born=part.born-start_born
    local cutoff_born=now-Path.lifetime
    local max_overlap=math.min(JOIN_OVERLAP,C.overlap_fraction*piece_length)
    for index,fx in ipairs(slices) do
        local raw_begin=(index-1)*piece_length
        local raw_finish=index*piece_length
        local u0=raw_begin/part.length
        local u1=raw_finish/part.length
        local t0=start_born+span_born*u0
        local t1=start_born+span_born*u1
        if length<=.001 or t1<=cutoff_born+.000001 then
            M.shade(fx,0,s.ambient,s.clock,false)
        else
            local alive_begin=raw_begin
            local alive_t0=t0
            if t0<cutoff_born and span_born>.000001 then
                local u_cut=(cutoff_born-start_born)/span_born
                alive_begin=math.max(raw_begin,math.min(raw_finish,u_cut*part.length))
                alive_t0=cutoff_born
            end
            local mid_pos=(alive_begin+raw_finish)*.5
            local mid_born=(alive_t0+t1)*.5
            local slice_scale,slice_alpha=profile_at(part,origin_dist+mid_pos,mid_born,now,s)
            if slice_scale<=0 or slice_alpha<=0 or raw_finish-alive_begin<=.000001 then
                M.shade(fx,0,s.ambient,s.clock,false)
            else
                local trimmed=alive_begin>raw_begin+.000001
                local left_alpha=not trimmed and index>1
                    and select(2,profile_at(part,origin_dist+raw_begin,t0,now,s)) or 0
                local right_alpha=index<count
                    and select(2,profile_at(part,origin_dist+raw_finish,t1,now,s)) or 0
                local back_ext=trimmed and 0
                    or (index==1 and back or (slice_alpha>=1 and left_alpha>=1 and max_overlap or 0))
                local forward_ext=index==count and forward
                    or (slice_alpha>=1 and right_alpha>=1 and max_overlap or 0)
                local begin=alive_begin-back_ext
                local finish=raw_finish+forward_ext
                local ax,az=part.x1+ux*begin,part.z1+uz*begin
                local bx,bz=part.x1+ux*finish,part.z1+uz*finish
                local x,z=(ax+bx)*.5,(az+bz)*.5
                local halfwidth=part.radius*slice_scale*BEAM_WIDTH_SCALE
                fx.Transform:SetPosition(x,height,z)
                fx.Transform:SetRotation(rotation)
                fx.AnimState:SetScale((finish-begin)/(NATIVE_LENGTH/count),2*halfwidth/NATIVE_WIDTH)
                sort_at_head(fx,s,x,z,ax,az,bx,bz,halfwidth)
                M.shade(fx,slice_alpha,s.ambient,s.clock,true)
            end
        end
    end
end

local function remove_part(s,id)
    local part=s.parts[id]
    if part then
        discard_piece(part)
        s.parts[id]=nil
        s.ids=nil
        s.retired=math.max(s.retired,id)
    end
end

local function remove_tip(s)
    discard_piece(s.tip)
    s.tip=nil
end

local function remove_front(s)
    remove_tip(s)
    discard_piece(s.head)
    s.head=nil
    discard_piece(s.connector)
    s.connector=nil
    s.front_tail=nil;s.front_cut=nil;s.front_x=nil;s.front_z=nil
end

local function leave_pool(s)
    local pool=s.pool
    if not pool then return end
    s.pool=nil
    Pool.remove(pool,pool.shots,s)
end

local function refresh_tip(s,now,height)
    local anchor=s.ended and s.endpoint or s.anchor
    if not anchor or s.ended and (not s.parts[anchor.id] or s.parts[anchor.id].fading)
        or not s.ended and now-s.received+anchor.age>TIP_MAX_AGE then remove_front(s);return false end
    local x,z=anchor.x,anchor.z
    if not s.ended then
        local _
        x,_,z=s.inst.Transform:GetWorldPosition()
    end
    local dx,dz=x-anchor.x,z-anchor.z
    local length=math.sqrt(dx*dx+dz*dz)
    if length>TIP_MAX_DISTANCE then remove_front(s);return false end
    s.front_tail=nil;s.front_cut=nil
    if not s.ended and TheWorld.ismastersim==false then
        local heading=s.inst.Transform.GetRotation and s.inst.Transform:GetRotation() or nil
        local resolved=Front.resolve(s.parts,anchor,x,z,heading)
        if resolved then
            local part=resolved.part
            x,z=resolved.x,resolved.z
            local previous=s.parts[part.id-1]
            if resolved.length<.001 and previous
                and math.abs(previous.x2-x)<=JOIN_EPS and math.abs(previous.z2-z)<=JOIN_EPS then
                part=previous;resolved.length=part.length;resolved.clip=0
            end
            s.front_tail={id=part.id,fx=part.fx,x1=part.x1,z1=part.z1,x2=x,z2=z,
                length=resolved.length,radius=part.radius,width=part.width,
                origin_dist=part.origin_dist,chain_root=part.chain_root}
            s.front_cut=resolved.clip
        end
    end
    s.front_x,s.front_z=x,z
    local vx,vz=dx,dz
    if s.front_tail then
        vx,vz=x-s.front_tail.x1,z-s.front_tail.z1
    end
    if vx*vx+vz*vz<.000001 then vx,vz=anchor.dx,anchor.dz end
    local face=Flight.motion_direction("end_beam",x,height,z,vx,0,vz,C.directions)
    local animation="head_dir_"..face
    if not s.head then s.head={fx=new_piece(now,animation)}
    else play(s.head.fx,now,animation) end
    local head=s.head.fx
    head.Transform:SetPosition(x,height,z)
    local headscale=2*math.max(BASE_RADIUS,anchor.radius)*STAR_SCALE/HEAD_WIDTH
    head.AnimState:SetScale(headscale,headscale)
    M.shade(head,1,s.ambient,s.clock)
    if s.ended then remove_tip(s);return true end
    if s.front_tail then remove_tip(s);return true end
    if length<.001 then remove_tip(s);return true end
    local tip_id=anchor.id+1
    if s.tip and s.tip.id~=tip_id then remove_tip(s) end
    if not s.tip then s.tip={id=tip_id,fx=beam_piece(s,tip_id,now)} end
    local tip=s.tip
    set_line(tip,anchor.x,anchor.z,x,z,anchor.radius,length)
    return true
end

local function without_connector(s)
    discard_piece(s.connector);s.connector=nil
    return s.front_clips,0
end

local function front_clips(s,now,height)
    local clips=s.front_clips
    for id in pairs(clips) do clips[id]=nil end
    if s.front_tail then
        for id,part in pairs(s.parts) do
            if id>s.front_tail.id then clips[id]=part.length end
        end
        clips[s.front_tail.id]=s.front_cut
    end
    if not s.head then return without_connector(s) end
    local anchor=s.ended and s.endpoint or s.anchor
    local tail=s.front_tail or s.tip or anchor and s.parts[anchor.id]
    if not tail or tail.length<.001 then return without_connector(s) end
    local hx,hz=s.front_x,s.front_z
    if math.abs(tail.x2-hx)>JOIN_EPS or math.abs(tail.z2-hz)>JOIN_EPS then return without_connector(s) end
    local dx,dz=(tail.x2-tail.x1)/tail.length,(tail.z2-tail.z1)/tail.length
    local wanted=HEAD_CONNECTOR_LENGTH*anchor.radius
    local count,total=0,0
    local part=tail
    local x,z=hx,hz
    while part do
        local px,pz=part.x2-part.x1,part.z2-part.z1
        local dot=(px*dx+pz*dz)/part.length
        local lateral=math.abs((part.x1-hx)*dz-(part.z1-hz)*dx)
        if math.abs(part.x2-x)>JOIN_EPS or math.abs(part.z2-z)>JOIN_EPS
            or dot<1-.000001 or lateral>math.min(JOIN_EPS,tail.radius*.01)
            or math.abs(part.width-tail.width)>.000001
            or math.abs(part.radius*part.width-tail.radius*tail.width)>.000001 then break end
        count=count+1;total=total+part.length
        if total>=wanted+CONNECTOR_RESERVE then break end
        x,z=part.x1,part.z1
        part=s.parts[part.id-1]
    end
    local remaining=math.min(wanted,total-CONNECTOR_RESERVE)
    if remaining<=CONNECTOR_RESERVE then return without_connector(s) end
    local terminal,cut
    local candidate=tail
    for index=1,count do
        if remaining<candidate.length then
            cut=math.min(remaining,math.max(0,candidate.length-CONNECTOR_RESERVE))
            terminal=candidate
            break
        end
        clips[candidate.id]=(clips[candidate.id] or 0)+candidate.length
        remaining=remaining-candidate.length
        candidate=s.parts[candidate.id-1]
    end
    if not terminal then
        for id in pairs(clips) do clips[id]=nil end
        if s.front_tail then
            for id,part in pairs(s.parts) do if id>s.front_tail.id then clips[id]=part.length end end
            clips[s.front_tail.id]=s.front_cut
        end
        return without_connector(s)
    end
    clips[terminal.id]=(clips[terminal.id] or 0)+cut
    local fraction=(terminal.length-cut)/terminal.length
    local jx=terminal.x1+(terminal.x2-terminal.x1)*fraction
    local jz=terminal.z1+(terminal.z2-terminal.z1)*fraction
    local length=math.sqrt((hx-jx)^2+(hz-jz)^2)
    local animation="connector_"..((terminal.id-1)%MATERIAL_SLICES)
    if not s.connector then s.connector={fx=new_piece(now,animation)} end
    local connector=s.connector
    play(connector.fx,now,animation)
    connector.terminal=terminal.id
    connector.chain_root=terminal.chain_root
    connector.junction_dist=(terminal.origin_dist or 0)+terminal.length*fraction
    local fx=connector.fx
    fx.Transform:SetPosition((jx+hx)*.5,height,(jz+hz)*.5)
    fx.Transform:SetRotation(-math.deg(math.atan2(hz-jz,hx-jx)))
    fx.AnimState:SetScale(length/CONNECTOR_NATIVE_LENGTH,2*terminal.radius*terminal.width*BEAM_WIDTH_SCALE/NATIVE_WIDTH)
    fx.AnimState:SetSortWorldOffset(hx-(jx+hx)*.5,0,hz-(jz+hz)*.5)
    M.shade(fx,terminal.width,s.ambient,s.clock)
    return clips,s.tip and clips[s.tip.id] or 0
end

local function update(s,now,ambient)
    if not s.inst:IsValid() then M.detach(s.inst);return false end
    local camera=TheCamera
    s.ambient=ambient or Glow.ambient_floor()
    s.clock=now
    local heading=(camera and camera.heading or 0)*math.pi/180
    s.sort_c,s.sort_s=math.cos(heading),math.sin(heading)
    s.sort_pitch=math.sin((camera and camera.pitch or C.camera_pitch)*math.pi/180)
    local height=s.inst._height:value()
    local ids=sync_chains(s,now)
    local remaining=false
    for _,id in ipairs(ids) do
        local part=s.parts[id]
        local age=math.max(0,now-part.born)
        local width=Path.width(age)
        if age>=Path.lifetime-.000001 or width<=0 then remove_part(s,id)
        else part.width=width;part.fading=age>=Path.hold-.000001;remaining=true end
    end
    local tip=refresh_tip(s,now,height)
    if s.tip then
        s.tip.width=1
        s.tip.born=now
        local anchor_part=s.anchor and s.parts[s.anchor.id]
        if connected(anchor_part,s.tip) then
            s.tip.start_born=math.min(now,anchor_part.born)
            s.tip.origin_dist=anchor_part.origin_dist+anchor_part.length
            s.tip.chain_root=anchor_part.chain_root
        else
            s.tip.start_born=now-FRAME
            s.tip.origin_dist=0
            s.tip.chain_root=s.tip.id
        end
    end
    local clips,tipclip=front_clips(s,now,height)
    s.draw_pass=(s.draw_pass or 0)+1
    for id,part in pairs(s.parts) do draw(part,height,clips[id],s,now) end
    if s.tip then draw(s.tip,height,tipclip,s,now) end
    return remaining or tip or not s.ended and s.anchor and now-s.received+s.anchor.age<=TIP_MAX_AGE
end

local function tick(world)
    local pool=world._nw_beam_visuals
    if not pool then return end
    local now,ambient=GetTime(),Glow.ambient_floor()
    for index=#pool.shots,1,-1 do
        local s=pool.shots[index]
        if not update(s,now,ambient) then leave_pool(s) end
    end
end

local function enter_pool(s)
    if s.pool then return end
    local pool=TheWorld._nw_beam_visuals
    if not pool then
        pool={shots={}}
        pool.onremove=function()
            for index=#pool.shots,1,-1 do M.detach(pool.shots[index].inst) end
        end
        Pool.start(TheWorld,"_nw_beam_visuals",pool,FRAME,tick)
    end
    Pool.add(pool,pool.shots,s)
end

function M.detach(inst)
    local s=inst._nw_beam_visual
    if not s then return end
    for id in pairs(s.parts) do remove_part(s,id) end
    remove_front(s)
    leave_pool(s)
    inst:RemoveEventCallback("nw_beamdirty",s.onrefresh)
    inst:RemoveEventCallback("nw_projectiledirty",s.onrefresh)
    inst:RemoveEventCallback("onremove",s.onremove)
    s.world:RemoveEventCallback("onremove",s.onworldremove)
    inst._nw_beam_visual=nil
end

local function apply_segment(s,segment,now)
    local id=segment.id
    local part=s.parts[id]
    if not part and id<=s.retired then return end
    local same=part and part.x1==segment.x1 and part.z1==segment.z1
        and part.x2==segment.x2 and part.z2==segment.z2 and part.radius==segment.radius
    local length
    if same then
        length=part.length
    else
        local dx,dz=segment.x2-segment.x1,segment.z2-segment.z1
        length=math.sqrt(dx*dx+dz*dz)
    end
    if segment.age>=Path.lifetime or segment.radius<=0 or length<=.001 then
        remove_part(s,id)
        s.retired=math.max(s.retired,id)
        return
    end
    local born=now-segment.age
    if not part then
        part={id=id,fx=beam_piece(s,id,now),born=born}
        s.parts[id]=part
        s.ids=nil
    elseif born<part.born then
        part.born=born
    end
    if not same then
        set_line(part,segment.x1,segment.z1,segment.x2,segment.z2,segment.radius,length)
    end
    part.revision=s.revision
end

local function merge_snapshot(s,snapshot,now)
    if not snapshot or s.stamp and snapshot.time<s.stamp then return end
    if not s.stamp or snapshot.time>s.stamp then s.received=now end
    s.stamp=snapshot.time
    s.revision=s.revision+1
    local newest
    for _,segment in ipairs(snapshot.segments) do
        if not newest or segment.id>newest.id then newest=segment end
        apply_segment(s,segment,now)
    end
    for id,part in pairs(s.parts) do
        if part.revision~=s.revision then remove_part(s,id) end
    end
    -- The reader overwrites its rows on the next packet. Keep the endpoint
    -- independent so an old or malformed packet cannot move a stopped head.
    s.anchor=newest and {id=newest.id,x=newest.x2,z=newest.z2,
        dx=newest.x2-newest.x1,dz=newest.z2-newest.z1,radius=newest.radius,age=newest.age} or nil
    if s.ended and s.anchor then s.endpoint=s.anchor end
end

function M.refresh(inst)
    if TheNet:IsDedicated() or not inst._beam_path then return end
    local s=inst._nw_beam_visual
    if not s then return M.attach(inst) end
    if inst._launch_heading and inst._launch_heading:value()==0 then return end
    s.ended=s.ended or inst._beam_ended:value()
    if s.ended then remove_tip(s) end
    local snapshot=Path.decode(inst._beam_path:value(),s.reader)
    local now=GetTime()
    merge_snapshot(s,snapshot,now)
    if update(s,now) then enter_pool(s) else leave_pool(s) end
end

function M.attach(inst)
    if TheNet:IsDedicated() or not inst._beam_path or not inst:IsValid() then return end
    local previous=inst._nw_beam_visual
    if previous then return previous end
    local s={inst=inst,world=TheWorld,parts={},front_clips={},reader={},revision=0,
        retired=0,received=-math.huge,ended=false}
    s.onrefresh=function() M.refresh(inst) end
    s.onremove=function() M.detach(inst) end
    s.onworldremove=s.onremove
    inst._nw_beam_visual=s
    inst:ListenForEvent("nw_beamdirty",s.onrefresh)
    inst:ListenForEvent("nw_projectiledirty",s.onrefresh)
    inst:ListenForEvent("onremove",s.onremove)
    s.world:ListenForEvent("onremove",s.onworldremove)
    M.refresh(inst)
    return s
end

-- A swept contact is a brief wisp, distinct from the actual endpoint event.
-- The shared impact prefab owns the cue, its position and its lifetime.
function M.contact(inst,visual,age)
    if TheNet:IsDedicated() then return end
    local face=Flight.direction(inst._heading:value(),"end_beam",C.directions)
    if visual._nw_beam_face~=face then
        visual._nw_beam_face=face
        visual.AnimState:PlayAnimation("contact_dir_"..face,true)
    end
    local t=math.min(1,age/(6*FRAME))
    local scale=math.max(1,inst._size:value())*(.56+.38*t)
    visual.Transform:SetScale(scale,scale,scale)
    M.shade(visual,.85*(1-t)^2,Glow.ambient_floor(),GetTime())
end

return M
