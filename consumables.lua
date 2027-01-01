-- LC86 original Voucher, Planet and Tarot.
SMODS.Atlas {key='laboratory',path='laboratory.png',px=71,py=95}
SMODS.Atlas {key='andromeda',path='andromeda.png',px=71,py=95}
SMODS.Atlas {key='the_alchemist',path='the_alchemist.png',px=71,py=95}

SMODS.Voucher {
    key='laboratory',atlas='laboratory',pos={x=0,y=0},cost=10,
    unlocked=true,discovered=true,config={extra=2},
    loc_txt={name='The Laboratory',text={
        '{C:attention}+2{} Joker slots',
        '{C:attention}+2{} consumable slots'
    }},
    redeem=function(self,card)
        local game=G.GAME
        local function expand()
            if G.GAME~=game or not G.jokers or not G.consumeables then return true end
            for _,area in ipairs({G.jokers,G.consumeables}) do
                if area.change_size then area:change_size(2)
                else area.config.card_limit=(area.config.card_limit or 0)+2 end
            end
            -- Preserve the increase in any explicitly configured LC86 minimum.
            if game.lc86_joker_floor then game.lc86_joker_floor=game.lc86_joker_floor+2 end
            if game.lc86_consumable_floor then game.lc86_consumable_floor=game.lc86_consumable_floor+2 end
            if game.lc86_capacity_pending then
                local p=game.lc86_capacity_pending
                p.jokers=p.jokers+2;p.consumeables=p.consumeables+2
            end
            return true
        end
        if G.E_MANAGER and Event then G.E_MANAGER:add_event(Event({trigger='immediate',func=expand}))
        else expand() end
    end
}

local function available_hands()
    local visible,all={},{}
    for name,hand in pairs(G.GAME and G.GAME.hands or {}) do
        if type(name)=='string' and type(hand)=='table' and type(hand.level)=='number' then
            all[#all+1]=name
            if hand.visible~=false then visible[#visible+1]=name end
        end
    end
    local pool=#visible>0 and visible or all
    table.sort(pool)
    return pool
end
SMODS.Consumable {
    key='andromeda',set='Planet',atlas='andromeda',pos={x=0,y=0},
    cost=4,unlocked=true,discovered=true,config={extra=3},
    loc_txt={name='Andromeda',text={'Upgrade one random available','poker hand by {C:attention}3{} levels'}},
    can_use=function(self,card) return #available_hands()>0 end,
    use=function(self,card,area,copier)
        local pool=available_hands()
        if #pool==0 then return end
        local name=pool[pseudorandom('lc86_andromeda',1,#pool)]
        if SMODS.upgrade_poker_hands then
            SMODS.upgrade_poker_hands({hands={name},level_up=3,from=card,instant=false})
        else level_up_hand(card,name,false,3) end
    end
}

local function planets_used()
    return tonumber(G.GAME and G.GAME.consumeable_usage_total and G.GAME.consumeable_usage_total.planet) or 0
end
local function grant_planet()
    local area=G.consumeables
    local card=SMODS.create_card({set='Planet',area=area,no_edition=true,
        skip_materialize=true,allow_duplicates=true,key_append='lc86_alchemist'})
    assert(card,'Alchemist could not generate Planet')
    if SMODS.add_to_deck then SMODS.add_to_deck(card,{area=area}) end
    for _,c in ipairs(area.cards) do if c==card then return end end
    if not card.added_to_deck and card.add_to_deck then card:add_to_deck() end
    area:emplace(card)
    for _,c in ipairs(area.cards) do if c==card then return end end
    error('Alchemist could not place Planet')
end
SMODS.Consumable {
    key='the_alchemist',set='Tarot',atlas='the_alchemist',pos={x=0,y=0},
    cost=4,unlocked=true,discovered=true,config={extra={dollars=5,planets=3}},
    loc_txt={name='The Alchemist',text={
        'Earn {C:money}$5{} for each Planet',
        'used this run {C:inactive}(Currently {C:money}$#1#{C:inactive}){}',
        'Create {C:planet}3{} random Planet cards',
        '{C:inactive}(May exceed consumable slots){}'
    }},
    loc_vars=function(self,info_queue,card) return {vars={5*planets_used()}} end,
    can_use=function(self,card) return G.GAME~=nil and G.consumeables~=nil end,
    use=function(self,card,area,copier)
        local game=G.GAME
        local payout=5*planets_used()
        if payout>0 then
            if ease_dollars then ease_dollars(payout) else game.dollars=(game.dollars or 0)+payout end
        end
        local function create()
            if G.GAME~=game or not G.consumeables then return true end
            for i=1,3 do grant_planet() end
            return true
        end
        -- Run once the used card has left the area; direct placement permits overflow.
        if G.E_MANAGER and Event then G.E_MANAGER:add_event(Event({trigger='after',delay=0.1,func=create}))
        else create() end
    end
}
