-- LC86 Mod Laboratory: menu framework.
-- Draft values are deliberately separate from all gameplay state.
local menu = {}
local current = 'run'
local owned_overlay
local catalogues, pages
local draft=assert(SMODS.load_file('draft.lua'))()
local mod=SMODS.current_mod
local live=assert(mod.lc86_live,'Missing LC86 live settings')
local save_status={text='Setup: next run | Live Settings: now.'}
local values = {}
local fields = {
    {id='money', label='Starting money', default='4', min=0},
    {id='hands', label='Hands per round', default='4', min=1},
    {id='discards', label='Discards per round', default='3', min=0},
    {id='hand_size', label='Hand size', default='8', min=1},
    {id='joker_slots', label='Joker slots', default='5', min=0},
    {id='consumable_slots', label='Consumable slots', default='2', min=0}
}
local by_id = {}
for _, field in ipairs(fields) do
    values[field.id] = field.default
    by_id[field.id] = field
end

local tabs = {
    {id='run', label='Run Settings'},
    {id='economy', label='Economy'},
    {id='jokers', label='Jokers'},
    {id='deck', label='Deck Builder'},
    {id='consumables', label='Consumables'},
    {id='vouchers', label='Vouchers & Tags'},
    {id='gameplay', label='Gameplay'},
    {id='live', label='Live Settings'},
    {id='content', label='LC86 Content'}
}
local tab_by_id = {}
for _, tab in ipairs(tabs) do tab_by_id[tab.id] = tab end

local palette = {
    outer={0.075,0.105,0.13,1},
    panel={0.115,0.15,0.18,1},
    button={0.16,0.22,0.26,1},
    selected={0.11,0.38,0.47,1},
    line={0.20,0.59,0.69,1},
    cyan={0.31,0.82,0.96,1},
    gold={0.98,0.80,0.40,1},
    white={0.94,0.95,0.93,1},
    muted={0.65,0.74,0.77,1},
    close={0.52,0.21,0.21,1},
    reset={0.16,0.34,0.28,1}
}
-- 12 digits fits exactly in Lua's double precision integers.
-- This is only the editor limit; it is not an artificial gameplay cap.
local editing_max = 999999999999
local function normalize(field)
    local n = draft.integer(values[field.id],tonumber(field.default),field.min)
    values[field.id] = string.format('%.0f', n)
    return n
end
local function normalize_all()
    for _, field in ipairs(fields) do normalize(field) end
end

local function text_node(text, scale, colour)
    return {n=G.UIT.T,config={text=text, scale=scale or 0.36, colour=colour or palette.white}}
end
local function row(nodes, config)
    return {n=G.UIT.R,config=config or {align='cm'},nodes=nodes}
end
local function col(nodes, config)
    return {n=G.UIT.C,config=config or {align='cm'},nodes=nodes}
end
local function button(label, callback, width, height, colour, data, scale)
    return col({text_node(label,scale or 0.33)}, {
        align='cm', minw=width, minh=height, colour=colour or palette.button,
        r=0.035, padding=0.035, button=callback, hover=true, shadow=true,
        ref_table=data, focus_args={type='none'}
    })
end
local function spacer(w,h)
    return {n=G.UIT.B,config={w=w or 0,h=h or 0}}
end
local function line(w)
    return row({spacer(w,0.035)}, {align='cm',colour=palette.line})
end

local function stat_row(field)
    local input = create_text_input({
        ref_table=values, ref_value=field.id,
        max_length=12, w=2.45, h=0.46,
        text_scale=0.29, colour=palette.button,
        hooked_colour=palette.selected,
        all_caps=false, extended_corpus=true,
        prompt_text=field.default
    })
    return row({
        col({text_node(field.label,0.32)}, {align='cl',minw=3.0}),
        button('-', 'lc86_menu_minus', 0.48,0.43,palette.button,field,0.4),
        col({input}, {align='cm',minw=2.5}),
        button('+', 'lc86_menu_plus', 0.48,0.43,palette.button,field,0.4),
        button('Reset','lc86_menu_reset_field',0.82,0.43,palette.button,field,0.25)
    }, {align='cl',padding=0.035})
end

local function content()
    local nodes = {
        row({text_node(tab_by_id[current].label,0.48,palette.cyan)}, {align='cl'}),
        row({spacer(0,0.09)}, {align='cl'})
    }
    if current == 'run' then
        for _, field in ipairs(fields) do nodes[#nodes+1]=stat_row(field) end
        nodes[#nodes+1]=row({
            button('Restore defaults','lc86_menu_reset_all',2.55,0.46,palette.reset,nil,0.31)
        }, {align='cl',padding=0.11})
        nodes[#nodes+1]=row({text_node('Large values may crash the game once enabled.',0.23,palette.gold)}, {align='cl'})
    elseif current=='live' then
        nodes[#nodes+1]=row({
            col({text_node('LC86 soundtrack',0.32)},{align='cl',minw=3.0}),
            button(live.values.music and 'ON' or 'OFF','lc86_live_music',2.5,0.46,live.values.music and palette.reset or palette.close,nil,0.33)
        },{align='cl',padding=0.07})
        nodes[#nodes+1]=row({text_node('Title: Midnight Menagerie',0.26,palette.muted)},{align='cl',padding=0.05})
        nodes[#nodes+1]=row({text_node("Run: Cabbage's Casino",0.26,palette.muted)},{align='cl',padding=0.05})
        nodes[#nodes+1]=row({spacer(0,0.15)},{align='cl'})
        local rare_input=create_text_input({ref_table=live.values,ref_value='rare_chance',max_length=3,w=2.45,h=0.46,
            text_scale=0.29,colour=palette.button,hooked_colour=palette.selected,
            all_caps=false,extended_corpus=true,prompt_text='5'})
        nodes[#nodes+1]=row({
            col({text_node('Rare Joker chance (%)',0.31)},{align='cl',minw=3.0}),
            button('-','lc86_live_rare_minus',0.48,0.43,palette.button,nil,0.4),
            col({rare_input},{align='cm',minw=2.5}),
            button('+','lc86_live_rare_plus',0.48,0.43,palette.button,nil,0.4),
            button('Reset','lc86_live_rare_reset',0.82,0.43,palette.button,nil,0.25)
        },{align='cl',padding=0.035})
        nodes[#nodes+1]=row({text_node('5% = normal | 100% = eligible Rare rolls',0.26,palette.gold)},{align='cl',padding=0.07})
        nodes[#nodes+1]=row({text_node('Affects new Joker rolls, including rerolls.',0.25,palette.muted)},{align='cl',padding=0.04})
        nodes[#nodes+1]=row({text_node('Applies during the current run.',0.25,palette.muted)},{align='cl',padding=0.04})
    elseif current=='economy' or current=='gameplay'  then
        for _,node in ipairs(pages[current]()) do nodes[#nodes+1]=node end
    else
        for _,node in ipairs(catalogues.nodes(current)) do nodes[#nodes+1]=node end
    end
    return col(nodes,{align='tl',minw=7.65,minh=5.2,colour=palette.panel,r=0.04,padding=0.14})
end

local function body()
    local nav = {}
    for _, tab in ipairs(tabs) do
        nav[#nav+1] = row({
            button(tab.label,'lc86_menu_tab',2.75,0.48,current==tab.id and palette.selected or palette.button,tab,0.31)
        },{align='cl',padding=0.025})
    end
    return {n=G.UIT.ROOT,config={align='cm',colour=G.C.CLEAR,padding=0},nodes={
        row({
            col(nav,{align='tl',padding=0.03,minw=2.9}),
            col({spacer(0.10,0)}, {align='cm'}),
            content()
        },{align='tm'})
    }}
end

function menu.definition()
    return {n=G.UIT.ROOT,config={align='cm',colour=palette.outer,r=0.065,padding=0.16},nodes={
        row({
            col({text_node('LC86',0.72,palette.cyan)}, {align='cl',minw=1.45}),
            col({text_node('MOD MENU',0.47)}, {align='cl',minw=8.6}),
            button('X','lc86_menu_close',0.62,0.56,palette.close,nil,0.44)
        },{align='cl',padding=0.07}),
        line(10.8),
        row({
            {n=G.UIT.O,config={id='lc86_menu_body',object=UIBox{
                definition=body(),
                config={type='cm'}
            }}}
        },{align='cm',padding=0.08}),
        line(10.8),
        row({
            col({{n=G.UIT.T,config={ref_table=save_status,ref_value='text',scale=0.25,colour=palette.muted}}},{align='cl',minw=5.20}),
            button('Clear All','lc86_menu_clear_all',2.35,0.49,palette.close,nil,0.32),
            button('Save & Close','lc86_menu_save_close',2.70,0.49,palette.reset,nil,0.32)
        }, {align='cl',padding=0.08})
    }}
end

local function is_open()
    return owned_overlay ~= nil and G.OVERLAY_MENU == owned_overlay
end
local function commit_current()
    if catalogues then catalogues.commit(current) end
    if pages then pages.commit() end
    live.normalize()
end
local function clear_input()
    -- Do not retain an input hook pointing to an element we are about to remove.
    if G.CONTROLLER then G.CONTROLLER.text_input_hook = nil end
end
function menu.refresh()
    if not is_open() then return end
    clear_input()
    local node=G.OVERLAY_MENU:get_UIE_by_ID('lc86_menu_body')
    if not node or not node.config.object then return end
    node.config.object:remove()
    node.config.object=UIBox{definition=body(),config={parent=node,type='cm'}}
    node.UIBox:recalculate()
end
function menu.open(from_config)
    if not G or not G.FUNCS or not G.SETTINGS then return end
    if is_open() then return end
    if G.OVERLAY_MENU then
        if not from_config then return end
        G.FUNCS.exit_overlay_menu()
    end
    normalize_all()
    save_status.text='Setup: next run | Live Settings: now.'
    G.SETTINGS.paused=true
    G.FUNCS.overlay_menu({definition=menu.definition()})
    owned_overlay=G.OVERLAY_MENU
end
function menu.close(e)
    if not is_open() then return end
    normalize_all()
    commit_current()
    clear_input()
    owned_overlay=nil
    G.FUNCS.exit_overlay_menu(e)
end

function menu.save_close(e)
    if not is_open() then return end
    normalize_all()
    commit_current()
    mod.config=mod.config or {}
    local previous,previous_live=mod.config.setup,mod.config.live
    mod.config.setup=draft.snapshot(values)
    mod.config.live=live.snapshot()
    local ok,result=pcall(function()
        assert(type(SMODS.save_mod_config)=='function','Save API unavailable')
        return SMODS.save_mod_config(mod)
    end)
    if not ok or result==false then
        mod.config.setup=previous
        mod.config.live=previous_live
        save_status.text='Save failed. Please try again.'
        print('[LC86] Save failed: '..tostring(result))
        return
    end
    menu.close(e)
end

G.FUNCS.lc86_menu_save_close=menu.save_close
G.FUNCS.lc86_menu_close=menu.close
G.FUNCS.lc86_menu_open=function() menu.open(true) end
G.FUNCS.lc86_menu_tab=function(e)
    local tab=e.config.ref_table
    if not is_open() or not tab or not tab_by_id[tab.id] then return end
    normalize_all()
    commit_current()
    current=tab.id
    catalogues.sync()
    menu.refresh()
end
local function alter(e, direction)
    local field=e.config.ref_table
    if not is_open() or not field or not by_id[field.id] then return end
    local n=normalize(field)
    local step=1
    if love.keyboard.isDown('lshift','rshift') then step=10 end
    values[field.id]=string.format('%.0f',math.max(field.min,math.min(editing_max,n+direction*step)))
    normalize_all()
    menu.refresh()
end
G.FUNCS.lc86_menu_minus=function(e) alter(e,-1) end
G.FUNCS.lc86_menu_plus=function(e) alter(e,1) end
G.FUNCS.lc86_menu_reset_field=function(e)
    local field=e.config.ref_table
    if not is_open() or not field or not by_id[field.id] then return end
    values[field.id]=field.default
    normalize_all()
    menu.refresh()
end
G.FUNCS.lc86_menu_reset_all=function()
    if not is_open() then return end
    for _, field in ipairs(fields) do values[field.id]=field.default end
    menu.refresh()
end
G.FUNCS.lc86_menu_clear_all=function()
    if not is_open() then return end
    clear_input()
    for _,field in ipairs(fields) do values[field.id]=field.default end
    draft.restore({},values)
    live.reset()
    catalogues.reset()
    pages.reset()
    current='run'
    save_status.text='All tabs cleared. Save & Close to keep.'
    menu.refresh()
end
G.FUNCS.lc86_live_music=function()
    if not is_open() then return end
    live.normalize()
    live.values.music=not live.values.music
    menu.refresh()
end
local function alter_rare(dir)
    if not is_open() then return end
    local step=love.keyboard.isDown('lshift','rshift') and 10 or 1
    live.values.rare_chance=tostring(math.max(0,math.min(100,live.normalize()+dir*step)))
    menu.refresh()
end
G.FUNCS.lc86_live_rare_minus=function()alter_rare(-1)end
G.FUNCS.lc86_live_rare_plus=function()alter_rare(1)end
G.FUNCS.lc86_live_rare_reset=function()
    if not is_open() then return end
    live.values.rare_chance='5';menu.refresh()
end
local ui={
    palette=palette,row=row,col=col,text=text_node,button=button,spacer=spacer,
    is_open=function(view) return is_open() and (not view or current==view) end,
    refresh=menu.refresh
}
catalogues=assert(SMODS.load_file('catalogues.lua'))()(ui,draft)
pages=assert(SMODS.load_file('pages.lua'))()(ui,draft,values)
-- Restore the single saved setup, not a named preset.
if mod.config and type(mod.config.setup)=='table' then
    draft.restore(mod.config.setup,values)
    normalize_all()
    pages.commit()
end

SMODS.Keybind{
    key='open_lab',
    key_pressed='c',
    event='pressed',
    action=function() menu.open(false) end
}
SMODS.current_mod.config_tab=function()
    return {n=G.UIT.ROOT,config={align='cm',colour=G.C.CLEAR,padding=0.2},nodes={
        row({button('Open LC86 Mod Menu','lc86_menu_open',4.6,0.75,palette.selected,nil,0.4)})
    }}
end
function menu.snapshot()
    normalize_all();commit_current();return draft.snapshot(values)
end
return menu
