-- Session working copy. No gameplay API is used by this module.
local M={max=999999999999,items={},options={},properties={},hands={},choices={}}
function M.copy(x)
    if type(x)~='table' then return x end
    local o={}
    for k,v in pairs(x) do o[k]=M.copy(v) end
    return o
end
-- The base game's seed text editor can turn 0 into O/o and pad with spaces.
function M.numeric_text(raw)
    return tostring(raw or ''):gsub('[Oo]','0'):gsub('[%s,]','')
end
function M.integer(raw,default,min)
    local s=M.numeric_text(raw)
    local n=s:match('^%d+$') and tonumber(s) or default or 0
    return math.max(min or 0,math.min(M.max,math.floor(n)))
end
function M.number(raw,default,min)
    local s=M.numeric_text(raw)
    local n=s:match('^%d+%.?%d*$') and tonumber(s) or default or 0
    return math.max(min or 0,math.min(M.max,n))
end
function M.item_id(kind,key,edition,enhancement,seal)
    return table.concat({kind,key,edition or '',enhancement or '',seal or ''},'|')
end
function M.quantity(kind,key,edition,enhancement,seal)
    local item=M.items[M.item_id(kind,key,edition,enhancement,seal)]
    return item and item.count or 0
end
function M.put(kind,key,count,edition,enhancement,seal)
    local id=M.item_id(kind,key,edition,enhancement,seal)
    local n=M.integer(count,0,0)
    if n==0 then M.items[id]=nil
    else M.items[id]={kind=kind,key=key,count=n,edition=edition,enhancement=enhancement,seal=seal} end
end
function M.total(kind,key)
    local n=0
    for _,item in pairs(M.items) do
        if (not kind or kind==item.kind) and (not key or key==item.key) then n=n+item.count end
    end
    return n
end
function M.snapshot(stats)
    return M.copy({stats=stats,items=M.items,options=M.options,properties=M.properties,hands=M.hands,choices=M.choices})
end
function M.restore(s,stats)
    if type(s)~='table' then return false end
    for k,v in pairs(s.stats or {}) do if stats[k]~=nil then stats[k]=tostring(v) end end
    for _,k in ipairs({'items','options','properties','hands','choices'}) do
        M[k]=M.copy(type(s[k])=='table' and s[k] or {})
    end
    return true
end
return M
