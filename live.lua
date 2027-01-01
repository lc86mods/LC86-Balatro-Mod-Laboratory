-- Global LC86 live preferences. Independent of the new-run setup.
local live={}
local mod=SMODS.current_mod
local values={music=true,rare_chance='5'}
live.values=values
function live.normalize()
    values.music=values.music~=false
    local raw=tostring(values.rare_chance or ''):gsub('[Oo]','0'):gsub('[%s%%,]','')
    local n=raw:match('^%d+$') and tonumber(raw) or 5
    n=math.floor(math.max(0,math.min(100,n)))
    values.rare_chance=tostring(n)
    return n
end
function live.reset()
    values.music=true;values.rare_chance='5'
end
function live.restore(s)
    if type(s)=='table' then
        values.music=s.music~=false
        values.rare_chance=tostring(s.rare_chance or 5)
    else live.reset() end
    live.normalize()
end
function live.snapshot()
    live.normalize()
    return {music=values.music,rare_chance=values.rare_chance}
end
live.restore(mod.config and mod.config.live)

-- Official Steamodded track selector. Returning nil allows vanilla selection.
local function on_run()
    return G and G.STAGES and G.STAGE==G.STAGES.RUN
end
if SMODS.Sound then
    SMODS.Sound {
        key='music_midnight_menagerie',path='midnight_menagerie.ogg',volume=0.85,
        select_music_track=function(self)
            if values.music and G and G.STAGES and G.STAGE~=G.STAGES.RUN then return 100 end
        end
    }
    SMODS.Sound {
        key='music_cabbages_casino',path='cabbages_casino.ogg',volume=0.85,
        select_music_track=function(self)
            if values.music and on_run() then return 100 end
        end
    }
end

-- For standard rarity rolls, redistribute the default weights (70/25/5)
-- proportionally to the requested percentage. Apply only during a native
-- Joker poll so all availability/seed/pool rules remain intact.
if type(SMODS.poll_rarity)=='function' then
    local poll=SMODS.poll_rarity
    SMODS.poll_rarity=function(pool,...)
        if pool~='Joker' or not on_run() or not G.GAME then return poll(pool,...) end
        local n=math.max(0,math.min(100,tonumber(values.rare_chance) or 5))
        if n==5 then return poll(pool,...) end
        local game=G.GAME
        local c,u,r=game.common_mod,game.uncommon_mod,game.rare_mod
        local other=(100-n)/95
        game.common_mod=(tonumber(c) or 1)*other
        game.uncommon_mod=(tonumber(u) or 1)*other
        game.rare_mod=(tonumber(r) or 1)*n/5
        local ok,result=pcall(poll,pool,...)
        game.common_mod,game.uncommon_mod,game.rare_mod=c,u,r
        if not ok then error(result,0) end
        -- An empty eligible pool must not prevent normal Joker generation.
        if result==nil and (n==0 or n==100) then return poll(pool,...) end
        return result
    end
end
return live
