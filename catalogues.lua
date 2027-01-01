-- Original catalogue interface; the installed game supplies all native artwork.
-- Temporary preview objects never enter the player's hand or inventory.
return function(ui,draft)
    local M={}
    local p=ui.palette
    local views={}
    local view_info={
        jokers={types={'Joker'},label='Jokers'},
        deck={types={'Playing Card'},label='Playing cards'},
        consumables={types={'All','Tarot','Planet','Spectral','Booster'},label='Consumables'},
        vouchers={types={'Voucher','Tag'},label='Vouchers & Tags'},
        content={types={'All','Joker','Tarot','Planet','Spectral','Voucher','Tag','Booster'},label='LC86 content'}
    }
    local sources={'All','Vanilla','LC86','Other mods'}
    local rarities={'All','Common','Uncommon','Rare','Legendary','Other'}
    local rarity_labels={[1]='Common',[2]='Uncommon',[3]='Rare',[4]='Legendary'}
    local function clip(s,n)
        s=tostring(s or '')
        if #s<=n then return s end
        local i=n-3
        while i>0 and (s:byte(i+1) or 0)>=128 and (s:byte(i+1) or 0)<192 do i=i-1 end
        return s:sub(1,i)..'...'
    end
    local function name_of(center,key,set)
        local ok,name=pcall(localize,{type='name_text',set=set,key=key})
        if ok and type(name)=='string' and name~='' and name~='ERROR' then return name end
        return type(center.name)=='string' and center.name or key
    end
    local function source_of(center,key)
        if key:find('_lc86_',1,true) or (type(center.mod)=='table' and center.mod.id=='LC86') then return 'LC86' end
        if center.mod or center.original_mod then return 'Other mods' end
        return 'Vanilla'
    end
    local function rarity_of(center)
        if rarity_labels[center.rarity] then return rarity_labels[center.rarity] end
        if type(center.rarity)=='string' then
            for _,label in ipairs(rarities) do if center.rarity:lower()==label:lower() then return label end end
        end
        return 'Other'
    end
    local function sort(list)
        table.sort(list,function(a,b)
            local x,y=a.name:lower(),b.name:lower()
            return x==y and a.key<b.key or x<y
        end)
        return list
    end
    local function all_items(view)
        local result={}
        if view=='deck' then
            local ranks={A='Ace',K='King',Q='Queen',J='Jack',T='10'}
            local suits={S='Spades',H='Hearts',C='Clubs',D='Diamonds'}
            for key,front in pairs(G.P_CARDS or {}) do
                if type(key)=='string' and type(front)=='table' and key~='empty' and (front.suit or key:find('_',1,true)) then
                    local s,r=key:match('^([^_]+)_(.+)$')
                    local suit=tostring(front.suit or suits[s] or s or '?')
                    local rank=tostring(front.value or ranks[r] or r or '?')
                    result[#result+1]={key=key,name=rank..' of '..suit,short=rank..' '..suit,
                        front=front,center=G.P_CENTERS.c_base,kind='Playing Card',source='Vanilla',suit=suit}
                end
            end
            return sort(result)
        end
        local function add(key,center,kind)
            if type(key)~='string' or type(center)~='table' or type(kind)~='string' or center.no_collection or key=='j_rand_fallback' then return end
            local source=source_of(center,key)
            if view=='content' and source~='LC86' then return end
            result[#result+1]={key=key,name=name_of(center,key,kind),center=center,kind=kind,source=source,rarity=rarity_of(center)}
        end
        for key,center in pairs(G.P_CENTERS or {}) do
            local kind=type(center)=='table' and center.set
            if (view=='jokers' and kind=='Joker')
                or (view=='consumables' and (kind=='Tarot' or kind=='Planet' or kind=='Spectral' or kind=='Booster' or (type(center)=='table' and center.consumeable)))
                or (view=='vouchers' and kind=='Voucher')
                or (view=='content' and (kind=='Joker' or kind=='Tarot' or kind=='Planet' or kind=='Spectral' or kind=='Voucher' or kind=='Booster' or (type(center)=='table' and center.consumeable))) then
                add(key,center,kind)
            end
        end
        if view=='vouchers' or view=='content' then
            for key,center in pairs(G.P_TAGS or {}) do add(key,center,'Tag') end
        end
        return sort(result)
    end
    local function state_for(view)
        if not views[view] then views[view]={page=1,edition='',enhancement='',seal='',labels={},total_text=''} end
        return views[view]
    end
    local function find(all,key) for _,a in ipairs(all) do if a.key==key then return a end end end
    local function modifiers(kind)
        local result={{key='',name=kind=='Enhanced' and 'Base' or 'None'}}
        if kind=='Seal' then
            for key,center in pairs(G.P_SEALS or {}) do
                if type(center)=='table' then
                    local id=type(key)=='string' and key or center.key
                    if id then result[#result+1]={key=id,name=type(center.name)=='string' and center.name or id} end
                end
            end
        else
            for key,center in pairs(G.P_CENTERS or {}) do
                if center.set==kind and not center.no_collection and key~='e_base' then
                    result[#result+1]={key=key,name=name_of(center,key,kind)}
                end
            end
        end
        table.sort(result,function(a,b) if a.key=='' then return b.key~='' end;if b.key=='' then return false end;return a.name<b.name end)
        return result
    end
    local function get_mod_label(kind,key)
        for _,m in ipairs(modifiers(kind)) do if m.key==key then return m.name end end
        return 'None'
    end
    local function variant(s,item)
        local e=(item.kind=='Playing Card' or item.kind=='Joker') and s.edition or ''
        local h=item.kind=='Playing Card' and s.enhancement or ''
        local seal=item.kind=='Playing Card' and s.seal or ''
        return e,h,seal
    end
    local function item_label(item)
        local n=draft.total(item.kind,item.key)
        local label=clip(item.short or item.name,n>0 and 10 or 15)
        if n>0 then label=label..' x'..(n>9999 and '9999+' or string.format('%.0f',n)) end
        return label
    end
    local function update_total(view,s)
        local kind=view=='deck' and 'Playing Card' or view=='jokers' and 'Joker' or nil
        local total=0
        if kind then total=draft.total(kind)
        else for _,item in ipairs(all_items(view)) do total=total+draft.total(item.kind,item.key) end end
        s.total_text='Selected copies: '..string.format('%.0f',total)
    end
    local function add_item(view,item)
        if not ui.is_open(view) or not item then return end
        local s=state_for(view)
        local e,h,seal=variant(s,item)
        local old=draft.quantity(item.kind,item.key,e,h,seal)
        draft.put(item.kind,item.key,math.min(draft.max,old+1),e,h,seal)
        -- Update the existing text nodes, without destroying the card whose
        -- native click is currently being processed.
        s.labels[item.key]=item_label(item)
        update_total(view,s)
    end
    local function preview(item,view)
        local w,h=0.93,1.25
        if item.kind=='Tag' then
            local atlas=G.ASSET_ATLAS and G.ASSET_ATLAS[item.center.atlas or 'tags']
            if atlas and item.center.pos then
                local icon=Sprite(0,0,0.89,0.89,atlas,item.center.pos)
                icon.states.collide.can=false
                return ui.col({{n=G.UIT.O,config={object=icon}}},{align='cm',minh=h,button='lc86_cat_add',ref_table={view=view,key=item.key},hover=true})
            end
            return ui.col({ui.text('TAG',0.34,p.gold)},{align='cm',minw=w,minh=h,button='lc86_cat_add',ref_table={view=view,key=item.key},hover=true})
        end
        if not item.center then return ui.col({ui.text('CARD',0.3,p.muted)},{align='cm',minh=h}) end
        local area=CardArea(0,0,w,h,{card_limit=1,type='title',highlight_limit=0,collection=true,card_w=w,card_h=h})
        local card=Card(0,0,w,h,item.front or G.P_CARDS.empty,item.center,{
            bypass_discovery_center=true,bypass_discovery_ui=true,bypass_lock=true
        })
        area:emplace(card)
        card.states.drag.can=false;card.states.collide.can=true;card.states.hover.can=true
        if card.states.click then card.states.click.can=true end
        card.click=function() add_item(view,item) end
        return {n=G.UIT.O,config={object=area}}
    end
    local function tile(item,view,s)
        if not item then return ui.col({ui.spacer(1.63,1.61)},{align='cm',minw=1.65}) end
        local n=draft.total(item.kind,item.key)
        s.labels[item.key]=item_label(item)
        local label=ui.button(s.labels[item.key],'lc86_cat_add',1.60,0.32,n>0 and p.reset or p.button,{view=view,key=item.key},0.215)
        local config=label.nodes[1].config
        config.text=nil;config.ref_table=s.labels;config.ref_value=item.key
        return ui.col({
            ui.row({preview(item,view)},{align='cm'}),
            ui.row({label},{align='cm',padding=0.025})
        },{align='cm',minw=1.69,padding=0.025})
    end
    local function btn(label,action,w,view,data,colour)
        return ui.button(label,'lc86_cat_'..action,w,0.37,colour or p.button,{view=view,value=data},0.25)
    end
    local function row(nodes) return ui.row(nodes,{align='cl',padding=0.025}) end
    function M.nodes(view)
        local s=state_for(view)
        local all=all_items(view)
        local list=all
        local page_size=8
        local pages=math.max(1,math.ceil(#list/page_size))
        s.page=math.max(1,math.min(s.page,pages))
        local first=(s.page-1)*page_size
        local nodes={}
        if view=='deck' or view=='jokers' or view=='content' then
            local modnodes={btn('Edition: '..clip(get_mod_label('Edition',s.edition),14),'modifier',view=='deck' and 2.12 or 3.25,view,'edition')}
            if view=='deck' then
                modnodes[#modnodes+1]=btn('Enh: '..clip(get_mod_label('Enhanced',s.enhancement),13),'modifier',2.14,view,'enhancement')
                modnodes[#modnodes+1]=btn('Seal: '..clip(get_mod_label('Seal',s.seal),13),'modifier',2.13,view,'seal')
            end
            nodes[#nodes+1]=row(modnodes)
        end
        if #list==0 then nodes[#nodes+1]=ui.row({ui.text('No registered items.',0.32,p.muted)},{align='cm',minh=3.08})
        else
            for r=0,page_size/4-1 do
                local tiles={}
                for c=1,4 do tiles[c]=tile(list[first+r*4+c],view,s) end
                nodes[#nodes+1]=row(tiles)
            end
        end
        nodes[#nodes+1]=row({btn('<','prev',0.54,view),ui.col({ui.text('Page '..s.page..' / '..pages..'  |  '..#list..' of '..#all,0.27,p.white)},{align='cm',minw=5.42}),btn('>','next',0.54,view)})
        update_total(view,s)
        local total=ui.text(s.total_text,0.25,p.gold)
        total.config.text=nil;total.config.ref_table=s;total.config.ref_value='total_text'
        nodes[#nodes+1]=row({total,ui.col({ui.spacer(0.15,0)}),btn('Clear choices','clear_counts',2.55,view)})
        return nodes
    end
    function M.commit(view) end
    function M.reset() views={} end
    function M.sync()
        for view,s in pairs(views) do
            for _,item in ipairs(all_items(view)) do s.labels[item.key]=item_label(item) end
            update_total(view,s)
        end
    end
    local function run(action)
        return function(e)
            local d=e and e.config and e.config.ref_table
            if not d or not view_info[d.view] or not ui.is_open(d.view) then return end
            local view=d.view;local s=state_for(view);local all=all_items(view)
            if action=='add' then
                add_item(view,find(all,d.key))
                return
            end
            if action=='prev' then s.page=math.max(1,s.page-1)
            elseif action=='next' then s.page=s.page+1
            elseif action=='modifier' then
                local field=d.value;local kind=({edition='Edition',enhancement='Enhanced',seal='Seal'})[field]
                if kind then
                    local opts=modifiers(kind);local i=1
                    for k,m in ipairs(opts) do if m.key==s[field] then i=k;break end end
                    s[field]=opts[i%#opts+1].key
                end
            elseif action=='clear_counts' then
                local keys={};for _,a in ipairs(all) do keys[a.kind..'|'..a.key]=true end
                for id,a in pairs(draft.items) do if keys[a.kind..'|'..a.key] then draft.items[id]=nil end end
                s.page=1

            end
            ui.refresh()
        end
    end
    for _,a in ipairs({'add','prev','next','modifier','clear_counts'}) do
        G.FUNCS['lc86_cat_'..a]=run(a)
    end
    return M
end
