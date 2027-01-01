-- LC86's own starting-run and queued-item integration. No game assets are bundled.
return function(menu)
    local M={}
    local controls=assert(SMODS.load_file("controls.lua"))()()
    SMODS.current_mod.lc86_controls=controls
    local pending,side,side_signature,previous_speed
    local night_side,night_signature,night_status
    local function night_message(msg) night_status=msg;night_signature=nil end
    local defaults={money=4,hands=4,discards=3,hand_size=8,joker_slots=5,consumable_slots=2}
    local function num(t,k,d) return tonumber(t and t[k]) or d end
    local function run() return G and G.STAGE==G.STAGES.RUN and G.GAME end
    local function active() return run() and G.GAME.lc86_setup end
    local function safe_phase()
        return run() and G.STATE_COMPLETE and not G.OVERLAY_MENU and not G.SETTINGS.paused
            and (G.STATE==G.STATES.BLIND_SELECT or G.STATE==G.STATES.SHOP)
            and not (G.CONTROLLER and G.CONTROLLER.locked) and G.play
    end
    local function report(err)
        if G.GAME then G.GAME.lc86_error=tostring(err) end
        print('[LC86] '..tostring(err))
    end
    -- Steamodded's newer slot model exposes total_slots separately from
    -- effective card_limit. Measure baseline before increasing it, so
    -- Negative-edition slots remain temporary and voucher bonuses survive.
    local function base_slots(area)
        local conf=area.config
        local limits=conf.card_limits
        if type(limits)=='table' and type(limits.total_slots)=='number' then
            local bonuses=0
            if area.count_property then
                bonuses=area:count_property('card_limit') or 0
            else
                for _,c in ipairs(area.cards or {}) do
                    bonuses=bonuses+(c.ability and tonumber(c.ability.card_limit) or 0)
                end
            end
            return limits.total_slots-bonuses
        end
        if type(limits)=='table' and type(limits.card_limit)=='number' then
            return limits.card_limit
        end
        return tonumber(conf.card_limit) or 0
    end
    local function capacity(area,target,exact)
        if not area or not area.config or type(target)~='number' then return end
        local delta=target-base_slots(area)
        if delta==0 or (not exact and delta<0) then return end
        if area.change_size then
            area:change_size(delta)
        else
            area.config.card_limit=(area.config.card_limit or 0)+delta
        end
        -- Some loaders recalculate their cached limits only after the
        -- change-size call; try the ordinary config setter if necessary.
        local remaining=target-base_slots(area)
        if remaining>0 or (exact and remaining~=0) then
            area.config.card_limit=(area.config.card_limit or 0)+remaining
            if area.handle_card_limit then area:handle_card_limit() end
        end
    end
    local function selected_counts(setup)
        local j,c=0,0
        for _,item in pairs(setup.items or {}) do
            if type(item)=='table' and type(item.count)=='number' and item.count>0 then
                if item.kind=='Joker' then j=j+item.count
                elseif item.kind~='Playing Card' and item.kind~='Booster'
                    and item.kind~='Voucher' and item.kind~='Tag' then c=c+item.count end
            end
        end
        return j,c
    end
    -- Old saved runs already contain their original immutable setup snapshot.
    -- Reconstruct the missing Joker floor without regranting any items.
    local function migrate_slot_floors(g)
        if g.lc86_slot_floors_v2 or not g.lc86_setup then return end
        local st=g.lc86_setup.stats or {}
        local j,c=selected_counts(g.lc86_setup)
        local js,cs=num(st,'joker_slots',defaults.joker_slots),num(st,'consumable_slots',defaults.consumable_slots)
        if js~=defaults.joker_slots or j>defaults.joker_slots then
            g.lc86_joker_floor=math.max(js,j,g.lc86_joker_floor or 0)
        end
        if cs~=defaults.consumable_slots or c>defaults.consumable_slots then
            g.lc86_consumable_floor=math.max(cs,c,g.lc86_consumable_floor or 0)
        end
        g.lc86_slot_floors_v2=true
    end
    local function ensure_owned(card,area)
        assert(card,'Card creation returned nil')
        for _,c in ipairs(area.cards) do if c==card then return end end
        if not card.added_to_deck and card.add_to_deck then card:add_to_deck() end
        assert(not card.area or card.area==area,'Generated card in unexpected area')
        area:emplace(card)
    end
    local function queue(game,item)
        game.lc86_queue=game.lc86_queue or {}
        game.lc86_queue[#game.lc86_queue+1]={kind=item.kind,key=item.key,count=item.count}
    end
    local function apply(setup)
        local g=G.GAME
        g.lc86_setup=setup
        g.lc86_queue={}
        local st,opt=setup.stats or {},setup.options or {}
        local starting=g.starting_params or {};local resets=g.round_resets or {};local round=g.current_round or {}
        local function override(name,fn)
            local n=num(st,name,defaults[name])
            if n~=defaults[name] then fn(n) end
        end
        override('money',function(n)g.dollars=n;starting.dollars=n end)
        g.dollars=(g.dollars or 0)+num(opt,'cash_add',0)
        override('hands',function(n)starting.hands=n;resets.hands=n;round.hands_left=n end)
        override('discards',function(n)starting.discards=n;resets.discards=n;round.discards_left=n end)
        override('hand_size',function(n)starting.hand_size=n;G.hand.config.card_limit=n end)
        override('joker_slots',function(n)starting.joker_slots=n end)
        override('consumable_slots',function(n)starting.consumable_slots=n end)
        local function option(k,d,fn)
            local n=num(opt,k,d);if n~=d then fn(n) end
        end
        option('reroll_cost',5,function(n)starting.reroll_cost=n;resets.reroll_cost=n;round.reroll_cost=n end)
        if opt.free_rerolls then round.reroll_cost=0;resets.reroll_cost=0;starting.reroll_cost=0 end
        option('shop_slots',2,function(n)if g.shop then g.shop.joker_max=n end end)
        option('interest_cap',5,function(n)g.interest_cap=n*5 end)
        option('game_speed',1,function(n)previous_speed=G.SETTINGS.GAMESPEED;G.SETTINGS.GAMESPEED=n end)
        if opt.sandbox or opt.unlock_all or next(setup.choices or {}) or next(setup.properties or {}) then g.seeded=true end
        option('interest_amount',1,function(n)g.interest_amount=n end)
        local boss=controls.forced_boss()
        if boss and resets.blind_choices then resets.blind_choices.Boss=boss end
        option('win_ante',8,function(n)g.win_ante=n end)
        option('starting_ante',1,function(n)resets.ante=n;resets.blind_ante=n end)
        for name,level in pairs(setup.hands or {}) do
            local h=g.hands and g.hands[name];local n=tonumber(level)
            if h and n and n~=1 then
                local delta=n-(h.level or 1)
                h.level=n;h.chips=math.max(0,(h.chips or 0)+delta*(h.l_chips or 0));h.mult=math.max(1,(h.mult or 1)+delta*(h.l_mult or 0))
            end
        end
        local items,playing,jokers,consumeables={},0,0,0
        for _,item in pairs(setup.items or {}) do
            if type(item)=='table' and type(item.count)=='number' and item.count>0 then
                items[#items+1]=item
                if item.kind=='Playing Card' and G.P_CARDS[item.key] then playing=playing+item.count
                elseif item.kind=='Joker' then jokers=jokers+item.count
                elseif item.kind~='Booster' and item.kind~='Voucher' and item.kind~='Tag' then consumeables=consumeables+item.count end
            end
        end
        table.sort(items,function(a,b)return table.concat({a.kind,a.key,a.edition or '',a.enhancement or '',a.seal or ''},'|')<table.concat({b.kind,b.key,b.edition or '',b.enhancement or '',b.seal or ''},'|') end)
        -- Only replace the deck when the player has actually chosen playing cards.
        if playing>0 then
            for i=#G.playing_cards,1,-1 do
                local c=G.playing_cards[i]
                if c.area then c.area:remove_card(c) end
                c:remove()
            end
            G.playing_cards={};G.deck.config.card_limit=playing
            g.starting_deck_size=playing
        end
        -- Use the saved menu settings, not a mutable post-grant area limit.
        local requested_jokers=num(st,'joker_slots',defaults.joker_slots)
        local requested_consumables=num(st,'consumable_slots',defaults.consumable_slots)
        local joker_custom=requested_jokers~=defaults.joker_slots
        local consumable_custom=requested_consumables~=defaults.consumable_slots
        local joker_base=base_slots(G.jokers)
        local consumeable_base=base_slots(G.consumeables)
        local joker_target=math.max(joker_custom and requested_jokers or joker_base,#G.jokers.cards+jokers)
        local consumeable_target=math.max(consumable_custom and requested_consumables or consumeable_base,#G.consumeables.cards+consumeables)
        g.lc86_joker_floor=(joker_custom or joker_target>joker_base) and joker_target or nil
        g.lc86_consumable_floor=(consumable_custom or consumeable_target>consumeable_base) and consumeable_target or nil
        g.lc86_slot_floors_v2=true
        print('[LC86] Joker slots: '..requested_jokers..' -> '..joker_target
            ..'; consumable slots: '..requested_consumables..' -> '..consumeable_target)
        capacity(G.jokers,joker_target,joker_custom)
        capacity(G.consumeables,consumeable_target,consumable_custom)
        g.lc86_capacity_pending={jokers=joker_target,consumeables=consumeable_target}
        for _,item in ipairs(items) do
            if item.kind=='Booster' or item.kind=='Voucher' or item.kind=='Tag' then
                queue(g,item)
            elseif (item.kind=='Playing Card' and G.P_CARDS[item.key]) or G.P_CENTERS[item.key] then
                local area=item.kind=='Playing Card' and G.deck or item.kind=='Joker' and G.jokers or G.consumeables
                for _=1,item.count do
                    local args={set=item.kind,area=area,skip_materialize=true,no_edition=true,silent=true,immediate=true,allow_duplicates=true}
                    if item.kind=='Playing Card' then
                        args.set=item.enhancement~='' and 'Enhanced' or 'Base'
                        args.front=item.key;args.key=(item.enhancement and item.enhancement~='') and item.enhancement or 'c_base'
                        args.enhancement=(item.enhancement and item.enhancement~='') and item.enhancement or nil
                        args.seal=(item.seal and item.seal~='') and item.seal or nil
                    else args.key=item.key end
                    if item.edition and item.edition~='' then args.edition=item.edition;args.no_edition=false end
                    local ok,err=pcall(function()
                        if area==G.consumeables then
                            -- Explicit ownership prevents consumables being left outside their area.
                            args.set=G.P_CENTERS[item.key].set or item.kind
                            local card=SMODS.create_card(args)
                            assert(card,'Could not create '..item.key)
                            if SMODS.add_to_deck then SMODS.add_to_deck(card,{area=area}) end
                            ensure_owned(card,area)
                        else
                            SMODS.add_card(args)
                        end
                    end)
                    if not ok then report('Grant '..item.key..': '..tostring(err));break end
                end
            end
        end
        if playing>0 then
            G.deck.config.card_limit=#G.deck.cards
            if G.deck.shuffle then G.deck:shuffle('lc86_start') end
        end
        capacity(G.jokers,joker_target);capacity(G.consumeables,consumeable_target)
        if G.HUD and G.HUD.recalculate then G.HUD:recalculate() end
        if type(save_run)=='function' then save_run() end
    end
    M.apply=apply
    -- A fresh run receives a snapshot once. Resumed runs keep their own saved cards and queue.
    local original_start=Game.start_run
    function Game:start_run(args,...)
        pending=nil
        if previous_speed then G.SETTINGS.GAMESPEED=previous_speed;previous_speed=nil end
        if side then side:remove();side=nil;side_signature=nil end
        if night_side then night_side:remove();night_side=nil;night_signature=nil end
        night_status=nil
        local fresh=not (args and args.savetext)
        local setup=fresh and menu.snapshot() or nil
        local prepared=controls.prepare(self,args,setup)
        local ok,result=pcall(original_start,self,prepared,...)
        controls.finish()
        if not ok then controls.sync();error(result,0) end
        if fresh then pending=setup
        else controls.sync() end
        return result
    end
    local queue_index=1
    local function entries()
        local a={}
        for _,q in ipairs(G.GAME.lc86_queue or {}) do if q.count>0 then a[#a+1]=q end end
        if queue_index>#a then queue_index=1 end
        return a
    end
    local function open_one()
        if not safe_phase() then return end
        local a=entries();local q=a[queue_index];if not q then return end
        local ok,err=pcall(function()
            if q.kind=='Tag' then
                add_tag(Tag(q.key))
            else
                local center=assert(G.P_CENTERS[q.key],'Missing item: '..q.key)
                local card=SMODS.create_card({set=q.kind,key=center.key or q.key,area=G.play,skip_materialize=true,no_edition=true})
                card.cost=0;card.from_tag=true
                G.FUNCS.use_card({config={ref_table=card}})
                if card.start_materialize then card:start_materialize() end
            end
            q.count=math.max(0,q.count-1)
            if side then side:remove();side=nil end
        end)
        if not ok then report(err) end
        side_signature=nil
    end
    G.FUNCS.lc86_queue_open=open_one
    G.FUNCS.lc86_queue_prev=function()if safe_phase() then local a=entries();queue_index=(queue_index-2)%math.max(1,#a)+1;side_signature=nil end end
    G.FUNCS.lc86_queue_next=function()if safe_phase() then local a=entries();queue_index=queue_index%math.max(1,#a)+1;side_signature=nil end end
    local function side_update()
        local ok=active() and safe_phase()
        local a=ok and entries() or {};local q=a[queue_index]
        local signature=q and (q.key..':'..q.count..':'..queue_index..':'..#a) or nil
        if signature and signature==side_signature and side then return end
        if side then side:remove();side=nil end
        side_signature=signature
        if not q then return end
        local center=(q.kind=='Tag' and G.P_TAGS or G.P_CENTERS)[q.key]
        local name=center and center.name or q.key
        if type(name)~='string' then name=q.key end
        if #name>19 then name=name:sub(1,16)..'...' end
        local total=0;for _,v in ipairs(a) do total=total+v.count end
        side=UIBox{definition={n=G.UIT.ROOT,config={align='cm',colour={0.075,0.105,0.13,1},r=0.08,padding=0.05},nodes={
            {n=G.UIT.R,config={align='cm'},nodes={{n=G.UIT.T,config={text='LC86 queue: '..total,scale=0.23,colour=G.C.WHITE}}}},
            {n=G.UIT.R,config={align='cm'},nodes={{n=G.UIT.T,config={text=name..' x'..q.count,scale=0.22,colour=G.C.WHITE}}}},
            {n=G.UIT.R,config={align='cm'},nodes={
                UIBox_button{button='lc86_queue_prev',label={'<'},minw=0.32,minh=0.34,scale=0.23,colour=G.C.BLUE},
                UIBox_button{button='lc86_queue_open',label={q.kind=='Booster' and 'Open' or 'Use'},minw=0.9,minh=0.34,scale=0.25,colour=G.C.GREEN},
                UIBox_button{button='lc86_queue_next',label={'>'},minw=0.32,minh=0.34,scale=0.23,colour=G.C.BLUE}
            }}
        }},config={align='tr',offset={x=-0.12,y=2.8},major=G.ROOM_ATTACH,bond='Weak'}}
    end
    local function chosen(area)
        if not area then return end
        -- There can briefly be more than one highlighted card after emplacing
        -- a duplicate. Prefer the most recently highlighted owned card.
        local highlighted=area.highlighted or {}
        for i=#highlighted,1,-1 do
            local c=highlighted[i]
            if not c.removed and not c.getting_sliced then
                for _,owned in ipairs(area.cards or {}) do if owned==c then return c end end
            end
        end
        for i=#(area.cards or {}),1,-1 do
            local c=area.cards[i]
            if c.highlighted and not c.removed and not c.getting_sliced then return c end
        end
    end
    local function negative(c)
        return c.edition and (c.edition.negative or c.edition.key=='e_negative')
    end
    local function nightfall_action(kind)
        if not safe_phase() then return end
        local bank=G.GAME.lc86_nightfall_bank
        if not bank or (bank[kind] or 0)<=0 then night_message('No charges');return end
        local area=kind=='joker' and G.jokers or G.consumeables
        local c=chosen(area)
        if not c then night_message('Select a card');return end
        if kind=='joker' and c.edition and next(c.edition) then night_message('Already editioned');return end
        local ok,err=pcall(function()
            if kind=='joker' then
                c:set_edition('e_negative',true,true)
                assert(negative(c),'Negative edition failed')
            else
                -- Fresh same-center card avoids importing the original's
                -- Negative slot metadata, highlighted state or lifecycle flags.
                local center=c.config and c.config.center
                local key=center and center.key or c.config and c.config.center_key or c.key
                local set=center and center.set or c.ability and c.ability.set
                if not set and key and G.P_CENTERS[key] then set=G.P_CENTERS[key].set end
                assert(key and set,'Selected consumable has no center')
                local new=SMODS.create_card({key=key,set=set,area=area,no_edition=true,
                    skip_materialize=true,allow_duplicates=true})
                assert(new and new~=c,'Consumable copy failed')
                if negative(c) then
                    if new.edition then new:set_edition(nil,true,true) end
                    assert(not new.edition or not next(new.edition),'Ordinary copy failed')
                else
                    new:set_edition('e_negative',true,true)
                    assert(negative(new),'Negative edition failed')
                end
                -- Explicit emplacement avoids inventory-limit gating. Verify
                -- ownership before spending a charge, including overflow.
                if SMODS.add_to_deck then SMODS.add_to_deck(new,{area=area}) end
                ensure_owned(new,area)
                local found=false
                for _,owned in ipairs(area.cards) do if owned==new then found=true;break end end
                assert(found,'Consumable copy could not enter inventory')
            end
            bank[kind]=math.max(0,bank[kind]-1)
            if night_side then night_side:remove();night_side=nil end
            night_message('Done')
            if type(save_run)=='function' then save_run() end
        end)
        if not ok then night_message('Try again');report(err) end
    end
    G.FUNCS.lc86_nightfall_negative=function()nightfall_action('joker')end
    G.FUNCS.lc86_nightfall_duplicate=function()nightfall_action('consumable')end
    local function nightfall_update()
        local b=safe_phase() and G.GAME.lc86_nightfall_bank
        local j,c=math.max(0,b and tonumber(b.joker) or 0),math.max(0,b and tonumber(b.consumable) or 0)
        local signature=(j>0 or c>0) and (j..':'..c..':'..tostring(side~=nil)) or nil
        if signature and signature==night_signature and night_side then return end
        if night_side then night_side:remove();night_side=nil end
        night_signature=signature
        if not signature then return end
        night_side=UIBox{definition={n=G.UIT.ROOT,config={align='cm',colour={0.075,0.105,0.13,1},r=0.08,padding=0.05},nodes={
            {n=G.UIT.R,config={align='cm'},nodes={{n=G.UIT.T,config={text='Nightfall',scale=0.23,colour=G.C.WHITE}}}},
            {n=G.UIT.R,config={align='cm'},nodes={{n=G.UIT.T,config={text=night_status or 'Select a card',scale=0.20,colour=G.C.WHITE}}}},
            {n=G.UIT.R,config={align='cm'},nodes={UIBox_button{button=j>0 and 'lc86_nightfall_negative' or nil,label={'Neg Joker x'..j},minw=1.4,minh=0.34,scale=0.22,colour=j>0 and G.C.BLUE or G.C.GREY}}},
            {n=G.UIT.R,config={align='cm'},nodes={UIBox_button{button=c>0 and 'lc86_nightfall_duplicate' or nil,label={'Dupe card x'..c},minw=1.4,minh=0.34,scale=0.22,colour=c>0 and G.C.GREEN or G.C.GREY}}}
        }},config={align='tr',offset={x=-0.12,y=side and 4.1 or 2.8},major=G.ROOM_ATTACH,bond='Weak'}}
    end
    local old_update=Game.update
    local function apply_pending()
        if pending and run() and G.deck and G.jokers and G.consumeables and G.playing_cards and G.hand then
            local s=pending;pending=nil
            local ok,err=pcall(apply,s);if not ok then report(err) end
            controls.sync()
        end
    end
    function Game:update(dt,...)
        apply_pending()
        if not pending then controls.sync() end
        local result=old_update(self,dt,...)
        apply_pending()
        if not pending then controls.sync() end
        if run() and G.GAME.lc86_capacity_pending and safe_phase() then
            local wanted=G.GAME.lc86_capacity_pending
            capacity(G.jokers,wanted.jokers);capacity(G.consumeables,wanted.consumeables)
            G.GAME.lc86_capacity_pending=nil
            if G.HUD and G.HUD.recalculate then G.HUD:recalculate() end
            if type(save_run)=='function' then save_run() end
        end
        -- Reconcile both area baselines during every run phase, including
        -- resumed pre-015 saves. No item grant is performed here.
        if active() then
            local g=G.GAME
            migrate_slot_floors(g)
            if g.lc86_joker_floor then capacity(G.jokers,g.lc86_joker_floor) end
            if g.lc86_consumable_floor then capacity(G.consumeables,g.lc86_consumable_floor) end
        end
        if previous_speed and not run() then G.SETTINGS.GAMESPEED=previous_speed;previous_speed=nil end
        local ok,err=pcall(side_update);if not ok then
            if side then side:remove();side=nil end
            if G.GAME and not G.GAME.lc86_queue_ui_error then G.GAME.lc86_queue_ui_error=true;report(err) end
        end
        local nok,nerr=pcall(nightfall_update)
        if not nok then
            if night_side then night_side:remove();night_side=nil end
            if G.GAME and not G.GAME.lc86_nightfall_ui_error then G.GAME.lc86_nightfall_ui_error=true;report(nerr) end
        end
        return result
    end
    if type(get_blind_amount)=='function' then
        local original=get_blind_amount
        function get_blind_amount(...)
            local base=original(...)
            local s=active()
            return s and base*num(s.options,'ante_scale',1) or base
        end
    end
    if type(Card)=='table' and Card.set_cost then
        local original=Card.set_cost
        function Card:set_cost(...)
            original(self,...)
            local s=active();local mul=s and num(s.options,'shop_price',1) or 1
            if mul~=1 and self.area and (self.area==G.shop_jokers or self.area==G.shop_vouchers or self.area==G.shop_booster) then self.cost=math.max(0,math.floor(self.cost*mul)) end
        end
    end
    if type(calculate_reroll_cost)=='function' then
        local original=calculate_reroll_cost
        function calculate_reroll_cost(...)
            local r=original(...)
            if active() and active().options.free_rerolls then G.GAME.current_round.reroll_cost=0 end
            return r
        end
    end
    if type(Blind)=='table' and Blind.set_blind then
        local original=Blind.set_blind
        function Blind:set_blind(blind,...)
            local r=original(self,blind,...)
            local s=active()
            if s and blind then
                local k=blind.key or blind.name or ''
                local field,default
                if k=='bl_small' or k=='Small Blind' then field,default='small_reward',3
                elseif k=='bl_big' or k=='Big Blind' then field,default='big_reward',4
                else field,default='boss_reward',5 end
                local n=num(s.options,field,default)
                if n~=default then self.dollars=n end
            end
            return r
        end
    end
    return M
end
