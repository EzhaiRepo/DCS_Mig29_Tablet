-- Read the table literals written by MiGTablet's snapshot writers.
-- The input is data only. No chunks are compiled or evaluated.
local M = {}
local maxBytes = 2 * 1024 * 1024
local escapes = {a='\a', b='\b', f='\f', n='\n', r='\r', t='\t', v='\v',
    ['\\']='\\', ['"']='"', ["'"]="'", ['\n']='\n'}

function M.parse(text)
    assert(type(text)=='string' and #text<=maxBytes, 'invalid snapshot size')
    local pos, entries = 1, 0
    local function skip()
        local _,last = text:find('^%s*',pos)
        pos = last+1
    end
    local function take(token)
        skip()
        if text:sub(pos,pos+#token-1)~=token then return false end
        pos=pos+#token
        return true
    end
    local function match(pattern)
        local first,last=text:find(pattern,pos)
        if not first then return nil end
        pos=last+1
        return text:sub(first,last)
    end
    local function quoted(delimiter)
        pos=pos+1
        local parts={}
        while true do
            local stop=text:find('[\\'..delimiter..'\r\n]',pos)
            assert(stop,'unterminated snapshot string')
            parts[#parts+1]=text:sub(pos,stop-1)
            local ch=text:sub(stop,stop)
            pos=stop+1
            if ch==delimiter then return table.concat(parts) end
            assert(ch=='\\','unexpected newline')
            local digits=match('^%d%d?%d?')
            if digits then
                parts[#parts+1]=string.char(tonumber(digits))
            else
                local escaped=text:sub(pos,pos)
                pos=pos+1
                if escaped=='\r' and text:sub(pos,pos)=='\n' then escaped='\n'; pos=pos+1 end
                parts[#parts+1]=assert(escapes[escaped],'unsupported string escape')
            end
        end
    end
    local value
    local function fields(depth)
        assert(depth<=40,'snapshot nesting limit')
        local result,index={},1
        while not take('}') do
            entries=entries+1
            assert(entries<=150000,'snapshot field limit')
            local key
            if take('[') then
                key=value(depth)
                assert((type(key)=='number' or type(key)=='string' or type(key)=='boolean')
                    and take(']') and take('='),'invalid snapshot key')
            else
                local start=pos
                key=match('^[%a_][%w_]*')
                if not key or not take('=') then
                    pos=start; key=index; index=index+1
                end
            end
            result[key]=value(depth)
            if not take(',') and not take(';') then
                assert(take('}'),'expected end of snapshot table')
                break
            end
        end
        return result
    end
    function value(depth)
        skip()
        local ch=text:sub(pos,pos)
        if take('{') then return fields(depth+1) end
        if ch=='"' or ch=="'" then return quoted(ch) end
        if take('true') then return true end
        if take('false') then return false end
        if take('nil') then return nil end
        local mantissa=match('^[+-]?%d+%.?%d*') or match('^[+-]?%.%d+')
        assert(mantissa,'expected snapshot literal')
        local exponent=match('^[eE][+-]?%d+') or ''
        local n=tonumber(mantissa..exponent)
        assert(n and n>-math.huge and n<math.huge,'invalid snapshot number')
        return n
    end
    assert(take('return') and take('{'),'expected snapshot table')
    local data=fields(1)
    take(';');skip()
    assert(pos==#text+1,'unexpected trailing snapshot data')
    return data
end

function M.read(path)
    local file=assert(io.open(path,'rb'))
    local text=file:read(maxBytes+1)
    file:close()
    return M.parse(text)
end
return M

