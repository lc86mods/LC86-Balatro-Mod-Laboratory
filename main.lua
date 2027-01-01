-- LC86 Mod Laboratory / v1.0.0 (development build 019)
-- Original LC86 animal Jokers
SMODS.Atlas {key='modicon',path='icon.png',px=32,py=32}
SMODS.Atlas {
    key = 'lord_cabbage',
    path = 'lord_cabbage.png',
    px = 71,
    py = 95
}

-- Migrate older Lord Cabbage instances from the temporary +Mult version.
local function cabbage_extra(card)
    local e=card.ability.extra
    if type(e)~='table' then e={};card.ability.extra=e end
    if type(e.xmult)~='number' then e.xmult=1 end
    if type(e.income)~='number' then e.income=3 end
    if type(e.growth)~='number' then e.growth=0.25 end
    if type(e.earned)~='number' then e.earned=0 end
    if type(e.last_round)~='number' then e.last_round=-1 end
    return e
end

SMODS.Joker {
    key = 'lord_cabbage',
    atlas = 'lord_cabbage',
    pos = { x = 0, y = 0 },
    rarity = 3,
    cost = 4,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    config = { extra = { xmult=1, income=3, growth=0.25, earned=0, last_round=-1 } },
    loc_txt = {
        name = 'Lord Cabbage',
        text = {
            'Earn {C:money}$#1#{} and add a random',
            'playing card after each won round',
            'Payout and sell value increase',
            'by {C:money}$1{} each won round',
            'Gains {X:mult,C:white}X#2#{} Mult per playing',
            'card added to your deck',
            '{C:inactive}(Currently {X:mult,C:white}X#3#{}{C:inactive} Mult){}'
        }
    },
    loc_vars = function(self, info_queue, card)
        local e=cabbage_extra(card)
        return {vars={e.income,e.growth,e.xmult}}
    end,
    calculate = function(self, card, context)
        local e=cabbage_extra(card)
        if context.joker_main then
            return {xmult=e.xmult}
        end
        if context.blueprint then return end
        if context.playing_card_added and not context.blueprint then
            local count=type(context.cards)=='table' and #context.cards or 0
            if count>0 then
                e.xmult=e.xmult+e.growth*count
                return {message='Hoarded!',colour=G.C.MULT}
            end
        end
        if context.end_of_round and context.main_eval and not context.game_over
            and not context.blueprint and G.GAME and G.deck then
            local round=G.GAME.round or 0
            if e.last_round~=round then
                e.last_round=round
                e.earned=e.income
                e.income=e.income+1
                card.ability.extra_value=(card.ability.extra_value or 0)+1
                if card.set_cost then card:set_cost() end
                local add=function()
                    if not G.deck then return true end
                    local previous_xmult=e.xmult
                    local new_card=SMODS.add_card({set='Base',area=G.deck,skip_materialize=true,
                        no_edition=true,silent=true,immediate=true,key_append='lc86_hoard'})
                    if new_card then
                        if G.playing_cards and G.deck.config then
                            G.deck.config.card_limit=math.max(G.deck.config.card_limit or 0,#G.playing_cards)
                        end
                        -- Some loaders may already dispatch this context during add_card.
                        if e.xmult~=previous_xmult then return true end
                        -- Notify all interested Jokers once.
                        if SMODS.calculate_context then
                            SMODS.calculate_context({playing_card_added=true,cards={new_card}})
                        else
                            e.xmult=e.xmult+e.growth
                        end
                    end
                    return true
                end
                if G.E_MANAGER and Event then G.E_MANAGER:add_event(Event({trigger='immediate',func=add}))
                else add() end
                return {message='Collected!',colour=G.C.MONEY}
            end
        end
    end,
    calc_dollar_bonus = function(self,card)
        local e=cabbage_extra(card)
        -- The round-end evaluation locks the payout before increasing next round's value.
        if e.last_round==(G.GAME and G.GAME.round or -2) then return e.earned end
        return 0
    end
}

-- 8 Below: exactly eight random additional scoring-card repetitions per hand.
SMODS.Atlas {
    key='eight_below', path='eight_below.png', px=71, py=95
}
local plans=setmetatable({},{__mode='k'})
local function octo_extra(card)
    local e=card.ability.extra
    if type(e)~='table' then e={};card.ability.extra=e end
    if e.mechanic~=2 then
        e.mechanic=2;e.retriggers=8;e.numerator=1;e.denominator=8
    end
    return e
end
local function enhancement_key(seed)
    if SMODS.poll_enhancement then
        local key=SMODS.poll_enhancement({key=seed,guaranteed=true})
        if type(key)=='string' and G.P_CENTERS[key] then return key end
    end
    local keys={}
    for key,center in pairs(G.P_CENTERS or {}) do
        if center.set=='Enhanced' and not center.no_collection then keys[#keys+1]=key end
    end
    table.sort(keys)
    if #keys>0 then return keys[pseudorandom(seed,1,#keys)] end
end
local function chance(card,e)
    if SMODS.pseudorandom_probability then
        return SMODS.pseudorandom_probability(card,'lc86_eight_enhance',e.numerator,e.denominator)
    end
    return pseudorandom('lc86_eight_enhance') < e.numerator/e.denominator
end
local function still_owned(target)
    if target.removed or target.getting_sliced or target.shattered then return false end
    for _,c in ipairs(G.playing_cards or {}) do if c==target then return true end end
    return false
end
SMODS.Joker {
    key='eight_below', atlas='eight_below', pos={x=0,y=0},
    rarity=3, cost=8, unlocked=true, discovered=true,
    blueprint_compat=false, eternal_compat=true, perishable_compat=true,
    config={extra={mechanic=2,retriggers=8,numerator=1,denominator=8}},
    loc_txt={
        name='8 Below',
        text={
            'Retriggers {C:attention}#1#{} random scoring cards',
            'each played hand, with replacement',
            '{C:green}#2# in #3#{} chance per extra trigger',
            'to randomly enhance that card',
            'after scoring'
        }
    },
    loc_vars=function(self,info_queue,card)
        local e=octo_extra(card)
        local n,d=e.numerator,e.denominator
        if SMODS.get_probability_vars then n,d=SMODS.get_probability_vars(card,n,d,'lc86_eight_enhance') end
        return {vars={e.retriggers,n,d}}
    end,
    calculate=function(self,card,context)
        if context.blueprint or context.retrigger_joker then return end
        local e=octo_extra(card)
        local plan_key=context.lc86_copy_token or card
        if context.before then
            local eligible={}
            for _,c in ipairs(context.scoring_hand or {}) do
                if not c.debuff then eligible[#eligible+1]=c end
            end
            local plan={counts={},used={},upgrades={},order={}}
            plans[plan_key]=plan
            if #eligible>0 then
                for _=1,e.retriggers do
                    local target=eligible[pseudorandom('lc86_eight_target',1,#eligible)]
                    if not plan.counts[target] then plan.order[#plan.order+1]=target end
                    plan.counts[target]=(plan.counts[target] or 0)+1
                end
            end
        elseif context.repetition and not context.repetition_only and context.cardarea==G.play then
            local plan=plans[plan_key]
            local target=context.other_card
            if not plan or not target or plan.used[target] or target.debuff then return end
            local count=plan.counts[target] or 0
            if count==0 then return end
            plan.used[target]=true
            for _=1,count do
                if chance(card,e) then
                    local key=enhancement_key('lc86_eight_enhancement_pool')
                    if key then plan.upgrades[target]=key end
                end
            end
            return {repetitions=count,message='Again!',card=context.lc86_copy_owner or card}
        elseif context.after then
            local plan=plans[plan_key]
            plans[plan_key]=nil
            if not plan then return end
            local changed=false
            for _,target in ipairs(plan.order) do
                local key=plan.upgrades[target]
                if key and still_owned(target) and G.P_CENTERS[key] and target.set_ability then
                    target:set_ability(G.P_CENTERS[key])
                    changed=true
                end
            end
            if changed then return {message='Enhanced!',colour=G.C.MULT} end
        end
    end
}

-- The Collector: scavenges a Tarot, Planet and enhanced playing card after a win.
SMODS.Atlas {
    key='the_collector',path='the_collector.png',px=71,py=95
}
local function consumable_space()
    local area=G.consumeables
    if not area or not area.config or not area.cards then return false end
    local limit=area.config.true_card_limit or area.config.card_limit or 0
    local used=#area.cards
    if area.count_extra_slots_used then used=area:count_extra_slots_used(area.cards) end
    return used+(G.GAME.consumeable_buffer or 0)<limit
end
local function collector_find_card()
    -- Detect an existing card-addition context on loaders which already send one.
    local cabbage_before={}
    for _,j in ipairs(G.jokers and G.jokers.cards or {}) do
        local center=j.config and j.config.center
        if center and center.key=='j_lc86_lord_cabbage' and not j.debuff then
            cabbage_before[j]=cabbage_extra(j).xmult
        end
    end
    local new=SMODS.add_card({set='Enhanced',area=G.deck,skip_materialize=true,
        no_edition=true,silent=true,immediate=true,key_append='lc86_collector_playing'})
    if not new then return end
    if G.playing_cards and G.deck.config then
        G.deck.config.card_limit=math.max(G.deck.config.card_limit or 0,#G.playing_cards)
    end
    for j,before in pairs(cabbage_before) do
        if cabbage_extra(j).xmult~=before then return end
    end
    if SMODS.calculate_context then SMODS.calculate_context({playing_card_added=true,cards={new}}) end
end
SMODS.Joker {
    key='the_collector',atlas='the_collector',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=false,eternal_compat=true,perishable_compat=true,
    config={extra={last_round=-1}},
    loc_txt={
        name='The Collector',
        text={
            'After each won round, create a',
            'random {C:tarot}Tarot{} and {C:planet}Planet{} card',
            '{C:inactive}(Must have room){}',
            'Add a random {C:attention}enhanced{}',
            'playing card to your deck'
        }
    },
    calculate=function(self,card,context)
        if not context.end_of_round or not context.main_eval or context.game_over
            or context.blueprint or context.retrigger_joker or not G.GAME or not G.deck then return end
        local e=context.lc86_copy_token or card.ability.extra
        if type(e)~='table' then e={last_round=-1};card.ability.extra=e end
        local round=G.GAME.round or 0
        if e.last_round==round then return end
        e.last_round=round
        local game=G.GAME
        local function collect()
            if G.GAME~=game or not G.deck then return true end
            for _,set in ipairs({'Tarot','Planet'}) do
                if consumable_space() then
                    SMODS.add_card({set=set,area=G.consumeables,skip_materialize=true,
                        no_edition=true,allow_duplicates=true,key_append='lc86_collector_'..set})
                end
            end
            collector_find_card()
            return true
        end
        if G.E_MANAGER and Event then G.E_MANAGER:add_event(Event({trigger='immediate',func=collect}))
        else collect() end
        return {message='Scavenged!',colour=G.C.MONEY}
    end
}

-- Never Forget: each played ranked card remembers one base rank's worth
-- of chips. Apply after scoring so the bonus starts on its next play.
SMODS.Atlas {
    key='never_forget',path='never_forget.png',px=71,py=95
}
local memory_plans=setmetatable({},{__mode='k'})
SMODS.Joker {
    key='never_forget',atlas='never_forget',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=false,eternal_compat=true,perishable_compat=true,
    loc_txt={
        name='Remember',
        text={
            'Each played ranked card permanently',
            'gains its base rank value in {C:chips}Chips{}',
            'after scoring, once per hand',
            '{C:inactive}(Applies from its next play){}'
        }
    },
    calculate=function(self,card,context)
        if context.blueprint or context.retrigger_joker then return end
        local plan_key=context.lc86_copy_token or card
        if context.before then
            local plan={}
            -- Include played cards that do not contribute to the poker hand.
            -- Rankless and debuffed cards cannot gain memory.
            for _,target in ipairs(context.full_hand or context.scoring_hand or {}) do
                local nominal=target.base and tonumber(target.base.nominal)
                if target.ability and nominal and nominal>0 and not target.debuff
                    and not (SMODS.has_no_rank and SMODS.has_no_rank(target)) then
                    plan[target]=nominal
                end
            end
            memory_plans[plan_key]=plan
        elseif context.after then
            local plan=memory_plans[plan_key]
            memory_plans[plan_key]=nil
            if not plan then return end
            local changed=false
            for target,nominal in pairs(plan) do
                if still_owned(target) and target.ability and not target.debuff then
                    target.ability.perma_bonus=(target.ability.perma_bonus or 0)+nominal
                    changed=true
                end
            end
            if changed then return {message='Remembered!',colour=G.C.CHIPS} end
        end
    end
}

-- Golden Retriever converts the current bank balance into additive scoring.
SMODS.Atlas {key='golden_retriever',path='golden_retriever.png',px=71,py=95}
local function golden_values()
    local money=math.max(0,tonumber(G.GAME and G.GAME.dollars) or 0)
    return money*5,math.floor(money/5)
end
SMODS.Joker {
    key='golden_retriever',atlas='golden_retriever',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=true,eternal_compat=true,perishable_compat=true,
    loc_txt={name='Golden Retriever',text={
        '{C:chips}+5{} Chips for every {C:money}$1{} held',
        '{C:mult}+1{} Mult for every {C:money}$5{} held',
        '{C:inactive}(Currently {C:chips}+#1#{C:inactive} Chips,',
        '{C:mult}+#2#{C:inactive} Mult){}'
    }},
    loc_vars=function(self,info_queue,card)
        local chips,mult=golden_values()
        return {vars={chips,mult}}
    end,
    calculate=function(self,card,context)
        if context.joker_main then
            local chips,mult=golden_values()
            return {chips=chips,mult=mult}
        end
    end
}

-- Copycat uses the native Blueprint helper for each immediate neighbour.
SMODS.Atlas {key='copycat',path='copycat.png',px=71,py=95}
local special_copy={
    j_lc86_eight_below=true,j_lc86_the_collector=true,j_lc86_never_forget=true,
    j_lc86_the_trickster=true,j_lc86_nightfall=true
}
local copy_tokens=setmetatable({},{__mode='k'})
local function copy_eligible(target,card)
    if not target or target==card or target.debuff then return false end
    local center=target.config and target.config.center
    return center and center.key~='j_lc86_copycat' and (center.blueprint_compat~=false or special_copy[center.key])
end
local function copy_context(context)
    local copy={}
    for k,v in pairs(context) do copy[k]=v end
    return copy
end
SMODS.Joker {
    key='copycat',atlas='copycat',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=false,eternal_compat=true,perishable_compat=true,
    loc_txt={name='Copycat',text={
        'Copies the ability of the',
        '{C:attention}Joker{} on each side',
        '{C:inactive}(LC86 and compatible Jokers; no loops){}'
    }},
    calculate=function(self,card,context)
        if context.blueprint or context.retrigger_joker or context.lc86_copy_token or not G.jokers then return end
        local list=G.jokers.cards or {}
        local index
        for i,j in ipairs(list) do if j==card then index=i;break end end
        if not index then return end
        local effects={}
        for _,i in ipairs({index-1,index+1}) do
            local target=list[i]
            if copy_eligible(target,card) then
                local center=target.config.center
                local ctx=copy_context(context)
                local effect
                if special_copy[center.key] and center.calculate then
                    local tokens=copy_tokens[card]
                    if not tokens then tokens=setmetatable({},{__mode='k'});copy_tokens[card]=tokens end
                    if not tokens[target] then tokens[target]={} end
                    ctx.lc86_copy_token=tokens[target];ctx.lc86_copy_owner=card
                    effect=center:calculate(target,ctx)
                elseif SMODS.blueprint_effect then
                    effect=SMODS.blueprint_effect(card,target,ctx)
                end
                if type(effect)=='table' and next(effect) then effects[#effects+1]=effect end
            end
        end
        if #effects==1 then return effects[1] end
        if #effects==2 then
            if context.repetition and (effects[1].repetitions or effects[2].repetitions) then
                return {repetitions=(effects[1].repetitions or 0)+(effects[2].repetitions or 0),message='Again!',card=card}
            end
            -- Chain the two calculated effects without overwriting either
            -- multiplier or altering the original target's result table.
            local root=copy_context(effects[1])
            local node,tail=effects[1],root
            while type(node.extra)=='table' do
                tail.extra=copy_context(node.extra)
                node,tail=node.extra,tail.extra
            end
            tail.extra=effects[2]
            return root
        end
    end
}

-- Silver Shadow gains additive Mult with the size of its current pack and
-- permanently grows when a new Joker is acquired while it is owned.
SMODS.Atlas {key='silver_shadow',path='silver_shadow.png',px=71,py=95}
local wolf_seen=setmetatable({},{__mode='k'})
local function wolf_extra(card)
    local e=card.ability.extra
    if type(e)~='table' then e={};card.ability.extra=e end
    if type(e.growth)~='number' then e.growth=0 end
    -- Existing runs store the old accumulated Mult. Convert only once.
    if e.balance_version~=2 then e.growth=e.growth/2;e.balance_version=2 end
    return e
end
local function wolf_mult(card)
    return 5*#(G.jokers and G.jokers.cards or {})+wolf_extra(card).growth
end
SMODS.Joker {
    key='silver_shadow',atlas='silver_shadow',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=true,eternal_compat=true,perishable_compat=true,
    config={extra={growth=0,balance_version=2}},
    loc_txt={name='Silver Shadow',text={
        '{C:mult}+5{} Mult for each owned Joker',
        'Gains permanent {C:mult}+2.5{} Mult',
        'whenever another Joker is acquired',
        '{C:inactive}(Currently {C:mult}+#1#{C:inactive} Mult){}'
    }},
    loc_vars=function(self,info_queue,card)
        return {vars={wolf_mult(card)}}
    end,
    calculate=function(self,card,context)
        if context.joker_main then return {mult=wolf_mult(card)} end
        if context.blueprint or context.retrigger_joker then return end
        if context.card_added then
            local target=context.card
            local center=target and target.config and target.config.center
            local is_joker=target and (center and center.set=='Joker' or target.ability and target.ability.set=='Joker')
            if not is_joker or target==card then return end
            local seen=wolf_seen[card]
            if not seen then seen=setmetatable({},{__mode='k'});wolf_seen[card]=seen end
            if seen[target] then return end
            seen[target]=true
            wolf_extra(card).growth=wolf_extra(card).growth+2.5
            return {message='Pack grows!',colour=G.C.MULT}
        end
    end
}

-- The Trickster: upgrade the poker hand just played, after its score is fixed.
SMODS.Atlas {key='the_trickster',path='the_trickster.png',px=71,py=95}
local trickster_plans=setmetatable({},{__mode='k'})
SMODS.Joker {
    key='the_trickster',atlas='the_trickster',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=false,eternal_compat=true,perishable_compat=true,
    config={extra={levels=3}},
    loc_txt={name='The Trickster',text={
        'Upgrade the played poker hand',
        'by {C:attention}3{} levels after scoring'
    }},
    calculate=function(self,card,context)
        if context.blueprint or context.retrigger_joker then return end
        local key=context.lc86_copy_token or card
        if context.before then
            trickster_plans[key]=context.scoring_name
        elseif context.after then
            local name=trickster_plans[key]
            trickster_plans[key]=nil
            if name and G.GAME.hands and G.GAME.hands[name] then
                local owner=context.lc86_copy_owner or card
                if SMODS.upgrade_poker_hands then
                    SMODS.upgrade_poker_hands({hands={name},level_up=3,instant=true,from=owner})
                else level_up_hand(owner,name,true,3) end
                return {message='Level up!',colour=G.C.SECONDARY_SET and G.C.SECONDARY_SET.Planet or G.C.BLUE}
            end
        end
    end
}

-- Nightfall: independently bank both player-directed effects after a win.
SMODS.Atlas {key='nightfall',path='nightfall.png',px=71,py=95}
SMODS.Joker {
    key='nightfall',atlas='nightfall',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=false,eternal_compat=true,perishable_compat=true,
    config={extra={last_round=-1}},
    loc_txt={name='Nightfall',text={
        'After each won round, bank one charge',
        'to make a chosen uneditioned Joker',
        '{C:dark_edition}Negative{}, and one charge to',
        'duplicate a chosen consumable',
        'as {C:dark_edition}Negative{} (if already Negative,',
        'the copy is ordinary)',
        '{C:inactive}(Select targets between rounds){}'
    }},
    calculate=function(self,card,context)
        if not context.end_of_round or not context.main_eval or context.game_over
            or context.blueprint or context.retrigger_joker or not G.GAME then return end
        local e=context.lc86_copy_token or card.ability.extra
        if type(e)~='table' then e={last_round=-1};card.ability.extra=e end
        local round=G.GAME.round or 0
        if e.last_round==round then return end
        e.last_round=round
        local bank=G.GAME.lc86_nightfall_bank or {joker=0,consumable=0}
        G.GAME.lc86_nightfall_bank=bank
        bank.joker=bank.joker+1;bank.consumable=bank.consumable+1
        return {message='Nightfall!',colour=G.C.DARK_EDITION or G.C.BLUE}
    end
}

-- Apex: multiplicative Chips rather than additive Chips or XMult.
SMODS.Atlas {key='apex',path='apex.png',px=71,py=95}
SMODS.Joker {
    key='apex',atlas='apex',pos={x=0,y=0},
    rarity=3,cost=8,unlocked=true,discovered=true,
    blueprint_compat=true,eternal_compat=true,perishable_compat=true,
    config={extra={xchips=2,last_round=-1}},
    loc_txt={name='Apex',text={
        'Gives {X:chips,C:white}X#1#{} Chips',
        'Gains {X:chips,C:white}X0.5{} Chips',
        'after every won round'
    }},
    loc_vars=function(self,info_queue,card)
        local e=card.ability.extra
        return {vars={type(e)=='table' and e.xchips or 2}}
    end,
    calculate=function(self,card,context)
        local e=card.ability.extra
        if type(e)~='table' then e={xchips=2,last_round=-1};card.ability.extra=e end
        if context.joker_main then return {xchips=e.xchips} end
        if context.blueprint or context.retrigger_joker then return end
        if context.end_of_round and context.main_eval and not context.game_over and G.GAME then
            local round=G.GAME.round or 0
            if e.last_round~=round then
                e.last_round=round;e.xchips=e.xchips+0.5
                return {message='Apex grows!',colour=G.C.CHIPS}
            end
        end
    end
}

-- All original Jokers use the standard Rare pool, with no forced first-shop offer.
assert(SMODS.load_file('consumables.lua'))()

-- Initialize live settings once; shared by all menu instances.
SMODS.current_mod.lc86_live=assert(SMODS.load_file('live.lua'))()

-- Load the original LC86 menu and runtime.
local menu=assert(SMODS.load_file('menu.lua'))()
assert(SMODS.load_file('runtime.lua'))()(menu)
