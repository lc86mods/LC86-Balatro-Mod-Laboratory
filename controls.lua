-- Per-run controls; registry changes are reversible and never written to the profile.
return function()
    local M={}
    local pending,applied,patched=nil,nil,{}
    local function current()
        if pending then return pending end
        if G and G.STAGES and G.STAGE==G.STAGES.RUN and G.GAME then return G.GAME.lc86_setup end
    end
    local function path(kind,key,field)
        if kind~='Seal' and kind~='Joker' and kind~='Edition' and kind~='Enhanced' then return end
        local center
        if kind=='Seal' then center=(G.P_SEALS or {})[key]
        else center=(G.P_CENTERS or {})[key] end
        if not center or (kind~='Seal' and center.set~=kind) then return end
        if type(field)~='string' or not field:match('^config%.') then return end
        local t=center
        local pieces={}
        for p in field:gmatch('[^.]+') do pieces[#pieces+1]=p end
        if #pieces<2 or #pieces>4 then return end
        for i=1,#pieces-1 do
            t=type(t)=='table' and t[pieces[i]]
            if type(t)~='table' then return end
        end
        local k=pieces[#pieces]
        if type(t[k])=='number' then return t,k end
    end
    function M.original(kind,key,field,default)
        local t,k=path(kind,key,field)
        for _,p in ipairs(patched or {}) do if p.t==t and p.k==k then return p.old end end
        return default
    end
    function M.property_default(kind,key,field)
        local t,k=path(kind,key,field)
        if t then return M.original(kind,key,field,t[k]) end
    end
    local function restore()
        for i=#(patched or {}),1,-1 do
            local p=patched[i]
            if p.t[p.k]==p.new then p.t[p.k]=p.old end
        end
        patched={};applied=nil
    end
    local function apply_properties(setup)
        if applied==setup then return end
        restore()
        applied=setup
        if not setup then return end
        for id,value in pairs(setup.properties or {}) do
            local kind,key,field=tostring(id):match('^([^|]+)|([^|]+)|([^|]+)$')
            local n=tonumber(value)
            if kind and n and n==n and math.abs(n)<=999999999999 then
                local t,k=path(kind,key,field)
                if t and t[k]~=n then
                    patched[#patched+1]={t=t,k=k,old=t[k],new=n}
                    t[k]=n
                end
            end
        end
    end
    local function stake_index(key)
        for i,v in ipairs(G.P_CENTER_POOLS and G.P_CENTER_POOLS.Stake or {}) do
            if v.key==key then return i end
        end
        for i,v in pairs(G.P_STAKES or {}) do
            if type(v)=='table' and (v.key==key or i==key) then
                return tonumber(v.stake_level) or tonumber(i)
            end
        end
        local v=(SMODS.Stakes or {})[key]
        return type(v)=='table' and tonumber(v.stake_level) or nil
    end
    local function find_challenge(key)
        for _,registry in ipairs({G.CHALLENGES or {},SMODS.Challenges or {}}) do
            for k,v in pairs(registry) do
                if type(v)=='table' and (v.id==key or v.key==key or k==key) then return v end
            end
        end
    end
    function M.prepare(self,args,setup)
        restore()
        pending=setup
        if not setup then return args end
        apply_properties(setup)
        local choices=setup.choices or {}
        local a={}
        for k,v in pairs(args or {}) do a[k]=v end
        local challenge=choices.Challenges and find_challenge(choices.Challenges)
        if challenge then
            a.challenge=challenge
            a.stake=1
        elseif not a.challenge then
            local stake=choices.Stakes and stake_index(choices.Stakes)
            if stake then a.stake=stake end
            local back=choices.Decks and (G.P_CENTERS or {})[choices.Decks]
            if back and back.set=='Back' and Back and self.GAME then
                self.GAME.selected_back=Back(back)
            end
        end
        return a
    end
    function M.finish()
        pending=nil
    end
    function M.sync()
        apply_properties(current())
    end
    -- Unlock flags exist only for the duration of pool generation. Never
    -- mutate them during progression saves or change discovered/alerted data.
    local function unlocked_call(fn,...)
        local s=current()
        if not (s and s.options and s.options.unlock_all) then return fn(...) end
        local changed={}
        for _,obj in pairs(G.P_CENTERS or {}) do
            if type(obj)=='table' and obj.unlocked==false and not obj.no_collection then
                changed[#changed+1]=obj;obj.unlocked=true
            end
        end
        local function pack(...)return {n=select('#',...),...}end
        local result=pack(pcall(fn,...))
        for _,obj in ipairs(changed) do obj.unlocked=false end
        if not result[1] then error(result[2],0) end
        return (table.unpack or unpack)(result,2,result.n)
    end
    if type(get_current_pool)=='function' then
        local old=get_current_pool
        function get_current_pool(...) return unlocked_call(old,...) end
    end
    -- Boss selection is an explicit run override, including later antes.
    local function forced_boss()
        local s=current()
        local key=s and s.choices and s.choices.Blinds
        local proto=key and (G.P_BLINDS or {})[key]
        return proto and proto.boss and key or nil
    end
    M.forced_boss=forced_boss
    if type(get_new_boss)=='function' then
        local old=get_new_boss
        function get_new_boss(...)
            local key=forced_boss()
            if key then
                local used=G.GAME and G.GAME.bosses_used
                if used then used[key]=(used[key] or 0)+1 end
                return key
            end
            return old(...)
        end
    end
    return M
end
