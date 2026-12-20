-- Exercise the actual guide/panel constructors and callbacks without a renderer.
UIFONT="font";MOVE_UP=1;MOVE_DOWN=2;MOVE_LEFT=3;MOVE_RIGHT=4;ANCHOR_LEFT=1
local ui=dofile("tests/guide_panel_widgets.lua")
local widget=ui.widget
package.loaded["widgets/spinner"]=function(options,width,height)
    assert(#options>0,"native spinner requires an initial selection")
    local w=widget();w.options=options;w.text=widget();w.leftimage=ui.button();w.rightimage=ui.button()
    w.width=width;w.height=height;w.background=widget()
    function w:UpdateBG() end
    function w:Layout() end
    function w:SetOptions(v) self.options=v end
    function w:SetSelectedIndex(i) assert(self.options[i]);self.selected=i end
    function w:SetOnChangedFn(fn) self.changed=fn end
    return w
end
local mode="target"
package.loaded["nw/cast_direction"]={get=function() return mode end,set=function(v) mode=v end,load=function(fn) fn() end}
package.loaded["nw/cast_binding"]={ready=function() return true end,pending=function() return false end,
    get=function() return "mouse:1001" end,get_override=function() end,get_default=function() return "mouse:1001" end,
    subscribe=function() return function() end end,query=function() end}
package.loaded["nw/cast_key"]={label=function(value) return value end}
TheSim={GetPersistentString=function(_,_,cb) cb(false,"") end,SetPersistentString=function(_,_,_,_,cb) cb() end}
TheFrontEnd={PushScreen=function(_,screen) TheFrontEnd.screen=screen end,PopScreen=function() end}
local Settings=require("nw/performance_settings")
local changed,listener,unsubscribed
Settings.query=function() end
Settings.poll=function() end
Settings.subscribe=function(fn) Settings.allowed=false;Settings.synced=false;listener=fn;return function() unsubscribed=true;listener=nil end end
Settings.change=function(key,index) changed={key,index};return true end
local guide=require("nw/quickguide").open()
assert(TheFrontEnd.screen==guide and guide.direction)
assert(guide.active_page=="guide" and guide.guide.shown and not guide.personal.shown)
local icons={}
for _,child in ipairs(guide.guide.children) do
    if child.texture then icons[child.texture]=(icons[child.texture] or 0)+1 end
end
assert(#guide.guide.children==22 and icons["nw_workbench.tex"]==1 and icons["nw_engraver.tex"]==1
    and icons["nw_disassembler.tex"]==1 and icons["diamond.tex"]==2,
    "introduction contains three building rows, two decorated separators and a row background")
assert(guide.performance_tab.shown and not guide.performance.shown,"everyone can open the performance tab")
guide.performance_tab.click();assert(guide.performance.shown)
local panel=guide.performance
assert(#panel.rows==7 and not panel.rows[1].spinner.enabled)
assert(panel.rows[1].spinner.options[1].text=="同步中…")
Settings.synced=true;Settings.client_values.limit_projectiles=400;listener()
assert(panel.rows[1].spinner.selected==7 and not panel.rows[1].spinner.enabled)
panel.rows[1].spinner.changed(1);assert(not changed,"read-only callbacks cannot send writes")
guide.tabs.personal.click();assert(guide.personal.shown and not panel.shown and not guide.guide.shown)
guide.trail_limit.changed(1300);assert(require("nw/trail_budget").limit==1300,"personal trails need no admin permission")
guide.limit_speech.changed(false);assert(not require("nw/limit_feedback").enabled,"personal speech needs no admin permission")
assert(guide.trail_limit.focus[MOVE_DOWN]==guide.limit_speech)
Settings.allowed=true;listener()
guide.tabs.performance.click()
assert(panel.shown and panel.rows[1].spinner.enabled)
panel.rows[1].spinner.changed(6);assert(changed[1]=="limit_projectiles" and changed[2]==6)
panel.refresh()
assert(#panel.rows[5].spinner.options==31,"all 30 payload depths must fit in the selector")
panel.rows[5].spinner.changed(31);assert(changed[1]=="limit_depth" and changed[2]==31)
Settings.pending={};panel.refresh();assert(not panel.rows[5].spinner.enabled)
Settings.pending=nil;Settings.allowed=false;Settings.client_values.limit_projectiles=800;listener()
assert(panel.shown and guide.performance_tab.shown and not panel.rows[1].spinner.enabled)
assert(panel.rows[1].spinner.selected==11,"permission revocation keeps the latest server value visible")
guide.tabs.personal.click();assert(not panel.shown and guide.menu.focus[MOVE_UP]==guide.cast_key_reset)
guide.direction.changed("mouse");assert(mode=="mouse","existing personal preference must still work")
guide.events.onremove();assert(unsubscribed and guide.cancelled)
require("nw/locale").configure("en","en")
local english=require("nw/quickguide").open();Settings.allowed=true;listener()
assert(english.performance.rows[1].title:GetString()=="Live projectiles per world" and english.trail_limit.selected==5)
english.events.onremove()
print("performance guide: three separate tabs, public read-only performance, server values and syncing placeholder, independent personal trails, all depths, pending disable, permission revocation, existing preference, English and teardown")
