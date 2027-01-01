-- Editable menu pages. Everything here is draft configuration only.
return function(ui,draft,stats)
    local M={}
    local mod=SMODS.current_mod
    local p=ui.palette
    local economy_page=1
    local game_page=1
    local game_pages={'Rules','Poker hands','Blinds','Stakes','Decks','Challenges','Card properties'}
    local browser_state={}
    local property_ui={category=1,target=1,field=1}
    local property_editor
    local property_types={'Enhanced','Edition','Seal','Joker'}
    local economy_fields={
        {{id='cash_add',label='Extra cash',default='0'},{id='reroll_cost',label='Reroll cost',default='5'},{id='shop_slots',label='Shop offers',default='2'},{id='free_rerolls',label='Free rerolls',default=false,toggle=true}},
        {{id='interest_cap',label='Interest steps cap',default='5'},{id='interest_amount',label='Interest per $5',default='1'},{id='shop_price',label='Price multiplier',default='1',decimal=true},{id='small_reward',label='Small Blind reward',default='3'},{id='big_reward',label='Big Blind reward',default='4'},{id='boss_reward',label='Boss Blind reward',default='5'}}
    }
    local rules={
        {id='starting_ante',label='Starting ante',default='1',min=1},
        {id='win_ante',label='Winning ante',default='8',min=1},
        {id='ante_scale',label='Blind score multiplier',default='1',decimal=true},
        {id='game_speed',label='Game speed multiplier',default='1',decimal=true},
        {id='unlock_all',label='Unlock card pool (run)',default=false,toggle=true},
        {id='sandbox',label='Sandbox enabled',default=false,toggle=true}
    }
    local field_map={}
    for _,page in ipairs(economy_fields) do for _,f in ipairs(page) do field_map[f.id]=f end end
    for _,f in ipairs(rules) do field_map[f.id]=f end
    local function clip(s,n)
        s=tostring(s or '')
        if #s<=n then return s end
        local i=n-3
        while i>0 and (s:byte(i+1) or 0)>=128 and (s:byte(i+1) or 0)<192 do i=i-1 end
        return s:sub(1,i)..'...'
    end
    local function row(nodes) return ui.row(nodes,{align='cl',padding=0.045}) end
    local function btn(label,action,w,data,colour,scale)
        return ui.button(label,'lc86_page_'..action,w,0.43,colour or p.button,data,scale or 0.29)
    end
    local function field_store(f) return f.stat and stats or draft.options end
    local function ensure(f)
        local store=field_store(f)
        if store[f.id]==nil then store[f.id]=f.default end
        return store
    end
    local function normalize(f)
        local store=ensure(f)
        if f.toggle then store[f.id]=store[f.id]==true;return end
        local raw=store[f.id]
        local n=f.decimal and draft.number(raw,tonumber(f.default),f.min or 0)
            or draft.integer(raw,tonumber(f.default),f.min or 0)
        store[f.id]=f.decimal and tostring(n) or string.format('%.0f',n)
        return n
    end
    local function numeric_input(store,key,width,length)
        return ui.col({create_text_input({ref_table=store,ref_value=key,max_length=length or 12,
            w=width or 2.40,h=0.43,text_scale=0.26,colour=p.button,hooked_colour=p.selected,
            all_caps=false,extended_corpus=true,prompt_text='0'})},{align='cm'})
    end
    local function field_row(f)
        local store=ensure(f)
        if f.toggle then
            return row({ui.col({ui.text(f.label,0.30)},{align='cl',minw=3.05}),
                btn(store[f.id] and 'ON' or 'OFF','toggle',2.32,{id=f.id},store[f.id] and p.reset or p.close),
                btn('Reset','reset',0.88,{id=f.id},p.button,0.24)})
        end
        return row({ui.col({ui.text(f.label,0.30)},{align='cl',minw=3.05}),
            btn('-','minus',0.45,{id=f.id}),numeric_input(store,f.id),
            btn('+','plus',0.45,{id=f.id}),btn('Reset','reset',0.82,{id=f.id},p.button,0.24)})
    end
    local function commit_property()
        if not property_editor then return end
        local raw=draft.numeric_text(property_editor.value)
        local n=raw:match('^[+-]?%d+%.?%d*$') and tonumber(raw)
        if n and n==n then
            n=math.max(-draft.max,math.min(draft.max,n))
            draft.properties[property_editor.key]=n~=property_editor.default and tostring(n) or nil
        end
    end
    local function normalize_all()
        commit_property()
        -- Old preview field never affected a run; do not reinterpret its value.
        draft.options.interest_step=nil
        for _,f in pairs(field_map) do normalize(f) end
        for key,value in pairs(draft.hands) do draft.hands[key]=string.format('%.0f',draft.integer(value,1,1)) end
        for key,value in pairs(draft.properties) do
            local raw=draft.numeric_text(value)
            local n=raw:match('^[+-]?%d+%.?%d*$') and tonumber(raw)
            local controls=mod.lc86_controls
            local k,id,field=tostring(key):match('^([^|]+)|([^|]+)|([^|]+)$')
            local default=controls and controls.property_default(k,id,field)
            if not n or n~=n or (controls and (default==nil or n==default)) then draft.properties[key]=nil
            else draft.properties[key]=tostring(math.max(-draft.max,math.min(draft.max,n))) end
        end
    end
    M.commit=function() normalize_all();property_editor=nil end
    function M.reset()
        economy_page=1;game_page=1;browser_state={};property_ui={category=1,target=1,field=1};property_editor=nil
    end

    function M.economy()
        local out={row({
            btn('<','economy_prev',0.54),
            ui.col({ui.text((economy_page==1 and 'Cash & shop' or 'Rewards & interest')..'  '..economy_page..' / '..#economy_fields,0.29,p.cyan)},{align='cm',minw=5.45}),
            btn('>','economy_next',0.54)
        })}
        for _,f in ipairs(economy_fields[economy_page]) do out[#out+1]=field_row(f) end
        if economy_page==2 then out[#out+1]=row({ui.text('Interest payout per $5 held. Applies next run.',0.24,p.muted)}) end
        return out
    end

    local function loc_name(key,obj,set)
        local ok,n=pcall(localize,{type='name_text',set=set,key=key})
        if ok and type(n)=='string' and n~='' and n~='ERROR' then return n end
        if type(obj)=='table' then
            if type(obj.name)=='string' then return obj.name end
            if type(obj.loc_txt)=='table' and type(obj.loc_txt.name)=='string' then return obj.loc_txt.name end
        end
        return tostring(key)
    end
    local function named_list(kind)
        local result,seen={},{}
        local function add(key,obj,set)
            key=type(obj)=='table' and (obj.key or obj.id or key) or key
            if type(key)~='string' or seen[key] then return end
            seen[key]=true
            result[#result+1]={key=key,name=loc_name(key,obj,set)}
        end
        if kind=='Blinds' then for k,v in pairs(G.P_BLINDS or {}) do if v.boss then add(k,v,'Blind') end end
        elseif kind=='Stakes' then
            for k,v in pairs(G.P_STAKES or {}) do add(k,v,'Stake') end
            for k,v in pairs(SMODS.Stakes or {}) do add(k,v,'Stake') end
        elseif kind=='Decks' then
            for k,v in pairs(G.P_CENTERS or {}) do if v.set=='Back' and not v.no_collection then add(k,v,'Back') end end
        elseif kind=='Challenges' then
            for k,v in pairs(G.CHALLENGES or {}) do add(k,v,'Challenge') end
            for k,v in pairs(SMODS.Challenges or {}) do add(k,v,'Challenge') end
        elseif kind=='Poker hands' then
            local function hand(k)
                if type(k)=='string' and not seen[k] then
                    seen[k]=true
                    local ok,n=pcall(localize,k,'poker_hands')
                    result[#result+1]={key=k,name=ok and type(n)=='string' and n or k}
                end
            end
            for _,k in ipairs(G.handlist or {}) do hand(k) end
            for k,_ in pairs(G.GAME and G.GAME.hands or {}) do hand(k) end
            for k,_ in pairs(SMODS.PokerHands or {}) do hand(k) end
            if #result==0 then
                for _,k in ipairs({'High Card','Pair','Two Pair','Three of a Kind','Straight','Flush','Full House','Four of a Kind','Straight Flush','Five of a Kind','Flush House','Flush Five'}) do hand(k) end
            end
        end
        table.sort(result,function(a,b) return a.name<b.name end)
        return result
    end
    local function browse_state(kind)
        if not browser_state[kind] then browser_state[kind]={page=1} end
        return browser_state[kind]
    end
    local function browse(kind)
        local all=named_list(kind);local s=browse_state(kind);local ps=6
        local count=math.max(1,math.ceil(#all/ps));s.page=math.min(s.page,count)
        local out={}
        if #all==0 then out[#out+1]=row({ui.text('No registered entries found.',0.32,p.muted)}) end
        for i=(s.page-1)*ps+1,math.min(s.page*ps,#all) do
            local a=all[i]
            if kind=='Poker hands' then
                if draft.hands[a.key]==nil then draft.hands[a.key]='1' end
                out[#out+1]=row({ui.col({ui.text(clip(a.name,26),0.29)},{align='cl',minw=3.30}),numeric_input(draft.hands,a.key,2.05),
                    btn('Reset','hand_reset',0.9,{key=a.key},p.button,0.24)})
            else
                local selected=draft.choices[kind]==a.key
                out[#out+1]=row({ui.col({ui.text(clip(a.name,35),0.31)},{align='cl',minw=4.6}),
                    btn(selected and 'Selected' or 'Select','choice',1.75,{kind=kind,key=a.key},selected and p.reset or p.button,0.28)})
            end
        end
        out[#out+1]=row({btn('<','browse_prev',0.54,{kind=kind}),ui.col({ui.text('Page '..s.page..' / '..count..'  |  '..#all..' entries',0.29)},{align='cm',minw=5.37}),btn('>','browse_next',0.54,{kind=kind})})
        if kind~='Poker hands' then
            out[#out+1]=row({btn('Clear selection','choice_clear',2.5,{kind=kind}),ui.text(kind=='Blinds' and 'Chosen boss each ante' or kind=='Challenges' and 'Overrides deck and stake' or 'Applies next run',0.23,p.muted)})
        end
        return out
    end

    local function property_targets(kind)
        local list={}
        local function add(key,c)
            if type(c)~='table' or type(key)~='string' or c.no_collection then return end
            list[#list+1]={key=key,center=c,name=loc_name(key,c,kind)}
        end
        if kind=='Seal' then
            for k,c in pairs(G.P_SEALS or {}) do add(type(k)=='string' and k or c.key,c) end
        else
            for k,c in pairs(G.P_CENTERS or {}) do if c.set==kind then add(k,c) end end
        end
        table.sort(list,function(a,b)return a.name<b.name end)
        return list
    end
    -- Numeric fields are read from definitions, not assumed to be mutable game state.
    local function property_fields(target,kind)
        local result={}
        local function scan(t,prefix,depth)
            if type(t)~='table' or depth>3 then return end
            for k,v in pairs(t) do
                if type(k)=='string' then
                    local key=prefix..k
                    if type(v)=='number' and v==v and v~=math.huge and v~=-math.huge then
                        local controls=mod.lc86_controls
                        local default=controls and controls.original(kind,target.key,key,v) or v
                        result[#result+1]={key=key,default=default}
                    elseif type(v)=='table' then scan(v,key..'.',depth+1) end
                end
            end
        end
        scan(target.center.config,'config.',1)
        table.sort(result,function(a,b)return a.key<b.key end)
        return result
    end
    local function property_context()
        local kind=property_types[property_ui.category]
        local targets=property_targets(kind)
        property_ui.target=math.max(1,math.min(property_ui.target,#targets))
        local target=targets[property_ui.target]
        local fields=target and property_fields(target,kind) or {}
        property_ui.field=math.max(1,math.min(property_ui.field,#fields))
        local f=fields[property_ui.field]
        return kind,targets,target,fields,f
    end
    local function properties()
        local kind,targets,target,fields,f=property_context()
        property_editor=nil
        local out={row({btn('Type: '..kind,'property_kind',6.45,nil,p.selected)})}
        if not target then out[#out+1]=row({ui.text('No registered definitions.',0.30,p.muted)});return out end
        out[#out+1]=row({btn('<','property_target_prev',0.52),btn(clip(target.name,36),'property_target_next',5.27),btn('>','property_target_next',0.52)})
        out[#out+1]=row({ui.text('Definition '..property_ui.target..' of '..#targets,0.26,p.muted)})
        if not f then
            out[#out+1]=row({ui.text('No exposed numeric config fields.',0.29,p.muted)})
        else
            local key=kind..'|'..target.key..'|'..f.key
            property_editor={key=key,default=f.default,value=tostring(draft.properties[key] or f.default)}
            out[#out+1]=row({btn('<','property_field_prev',0.52),btn(clip(f.key,36),'property_field_next',5.27),btn('>','property_field_next',0.52)})
            out[#out+1]=row({ui.text('Original: '..tostring(f.default),0.29,p.muted)})
            out[#out+1]=row({ui.text('Override',0.32,p.gold),numeric_input(property_editor,'value',3.6,16),
                btn('Reset','property_reset',1.15,{key=key,default=f.default})})
            out[#out+1]=row({ui.text('Numeric config override for next run.',0.25,p.muted)})
        end
        return out
    end

    function M.gameplay()
        local kind=game_pages[game_page]
        local out={row({btn('<','game_prev',0.54),btn(kind,'game_next',5.58,nil,p.selected),btn('>','game_next',0.54)})}
        local contents
        if kind=='Rules' then
            contents={};for _,f in ipairs(rules) do contents[#contents+1]=field_row(f) end
            contents[#contents+1]=row({ui.text('Unlock affects run pools only, not your profile.',0.24,p.muted)})
        elseif kind=='Card properties' then contents=properties()
        else contents=browse(kind) end
        for _,node in ipairs(contents) do out[#out+1]=node end
        return out
    end

    local function action(fn)
        return function(e)
            if not ui.is_open() then return end
            normalize_all()
            property_editor=nil
            fn(e and e.config and e.config.ref_table or {})
            ui.refresh()
        end
    end
    local function set(name,fn) G.FUNCS['lc86_page_'..name]=action(fn) end
    local function alter(data,dir)
        local f=field_map[data.id];if not f or f.toggle then return end
        local n=normalize(f);local step=love.keyboard.isDown('lshift','rshift') and 10 or 1
        if f.decimal then step=step*0.1 end
        local v=math.max(f.min or 0,math.min(draft.max,n+dir*step))
        field_store(f)[f.id]=f.decimal and string.format('%.2f',v) or string.format('%.0f',v)
    end
    set('minus',function(d)alter(d,-1)end);set('plus',function(d)alter(d,1)end)
    set('reset',function(d)local f=field_map[d.id];if f then field_store(f)[f.id]=f.default end end)
    set('toggle',function(d)local f=field_map[d.id];if f and f.toggle then local s=ensure(f);s[f.id]=not s[f.id] end end)
    set('economy_next',function()economy_page=economy_page%#economy_fields+1 end)
    set('economy_prev',function()economy_page=(economy_page-2)%#economy_fields+1 end)
    set('game_next',function()game_page=game_page%#game_pages+1 end)
    set('game_prev',function()game_page=(game_page-2)%#game_pages+1 end)
    set('browse_prev',function(d)if d.kind then local s=browse_state(d.kind);s.page=math.max(1,s.page-1)end end)
    set('browse_next',function(d)if d.kind then local s=browse_state(d.kind);s.page=s.page+1 end end)
    set('choice',function(d)
        if not d.kind or not d.key then return end
        if d.kind=='Challenges' then draft.choices.Decks=nil;draft.choices.Stakes=nil
        elseif d.kind=='Decks' or d.kind=='Stakes' then draft.choices.Challenges=nil end
        draft.choices[d.kind]=d.key
    end)
    set('choice_clear',function(d)if d.kind then draft.choices[d.kind]=nil end end)
    set('hand_reset',function(d)if d.key then draft.hands[d.key]='1' end end)
    set('property_kind',function()property_ui.category=property_ui.category%#property_types+1;property_ui.target=1;property_ui.field=1 end)
    set('property_target_prev',function()property_ui.target=math.max(1,property_ui.target-1);property_ui.field=1 end)
    set('property_target_next',function()local _,all=property_context();property_ui.target=property_ui.target%math.max(1,#all)+1;property_ui.field=1 end)
    set('property_field_prev',function()property_ui.field=math.max(1,property_ui.field-1) end)
    set('property_field_next',function()local _,_,_,all=property_context();property_ui.field=property_ui.field%math.max(1,#all)+1 end)
    set('property_reset',function(d)if d.key then draft.properties[d.key]=nil;property_editor=nil end end)
    return M
end
