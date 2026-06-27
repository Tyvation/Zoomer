local json = require("zoomer.json")
local floor, huge = math.floor, math.huge

local dumper = {}

-- DeepCopy from luoyikun@cnblogs:/p/17655572.html
function dumper.DeepCopy(object)
    -- 已经复制过的table，key为复制源table，value为复制后的table
    -- 为了防止table中的某个属性为自身时出现死循环
    -- 避免本该是同一个table的属性，在复制时变成2个不同的table(内容同，但是地址关系和原来的不一样了)
    local lookup_table = {}
    local function _copy(object)
        if type(object) ~= 'table' then -- 非table类型都直接返回
            return object
        elseif lookup_table[object] then
            return lookup_table[object]
        end 
        local new_table = {}
        lookup_table[object] = new_table
        for k,v in pairs(object) do
            new_table[_copy(k)] = _copy(v) 
        end 
        -- 这里直接拿mt来用是因为一般对table操作不会很粗暴的修改mt的相关内容
        return setmetatable(new_table, getmetatable(object))
    end 
    return _copy(object)                    
end

-- remove_cycles from Bing copilot "dkjson reference cycle"
function dumper.remove_cycles(tbl)
    local seen = {}
	local function remove_cycle(tbl)
        if type(tbl) == "table" then
            if seen[tbl] then
                return tostring(tbl) or nil -- break the cycle
            end
            seen[tbl] = true
            for k, v in pairs(tbl) do
                tbl[k] = remove_cycle(v)
            end
        end
        return tbl
    end
	return remove_cycle(tbl)
end

-- json from github.com/LuaDist/dkjson
function dumper.safe_encode(value)
	local value_local = dumper.DeepCopy(value)
	local function remove_unsupport_type(tbl)
		local function type_check(tbl)
			for key,value in pairs(tbl) do
				if (type(value) == "function" or type(value) == "userdata" or type(value) == "thread") then
					value = tostring(value) or nil
					tbl[key] = tostring(tbl[key]) or nil
				elseif type(value) == "table" then
					tbl[key] = type_check(tbl[key])
				end
			end
			return tbl
		end
		tbl = type_check(tbl)
		return tbl
	end
    return json.encode(remove_unsupport_type(dumper.remove_cycles(value_local)))
end

-- print_table from gist.github.com/revolucas/dd1ecccfca32d558fddf70ddb39eb8a6
--[[
Most pure lua print table functions I've seen have a problem with deep recursion and tend to cause a stack overflow when 
going too deep. This print table function that I've written does not have this problem. It should also be capable of handling 
really large tables due to the way it handles concatenation. In my personal usage of this function, it outputted 63k lines to 
file in about a second.
 
The output also keeps lua syntax and the script can easily be modified for simple persistent storage by writing the output to 
file if modified to allow only number, boolean, string and table data types to be formatted.
 
author: Alundaio (aka Revolucas)
--]]
function dumper.print_table(node)
    -- to make output beautiful
    local function tab(amt)
        local str = ""
        for i=1,amt do
            str = str .. "\t"
        end
        return str
    end
 
    local cache, stack, output = {},{},{}
    local depth = 1
    local output_str = "{\n"
 
    while true do
        local size = 0
        for k,v in pairs(node) do
            size = size + 1
        end
 
        local cur_index = 1
        for k,v in pairs(node) do
            if (cache[node] == nil) or (cur_index >= cache[node]) then
               
                if (string.find(output_str,"}",output_str:len())) then
                    output_str = output_str .. ",\n"
                elseif not (string.find(output_str,"\n",output_str:len())) then
                    output_str = output_str .. "\n"
                end
 
                -- This is necessary for working with HUGE tables otherwise we run out of memory using concat on huge strings
                table.insert(output,output_str)
                output_str = ""
               
                local key
                if (type(k) == "number" or type(k) == "boolean") then
                    key = "["..tostring(k).."]"
                else
                    key = "['"..tostring(k).."']"
                end
 
                if (type(v) == "number" or type(v) == "boolean") then
                    output_str = output_str .. tab(depth) .. key .. " = "..tostring(v)
                elseif (type(v) == "table") then
                    output_str = output_str .. tab(depth) .. key .. " = {\n"
                    table.insert(stack,node)
                    table.insert(stack,v)
                    cache[node] = cur_index+1
                    break
                else
                    output_str = output_str .. tab(depth) .. key .. " = '"..tostring(v).."'"
                end
 
                if (cur_index == size) then
                    output_str = output_str .. "\n" .. tab(depth-1) .. "}"
                else
                    output_str = output_str .. ","
                end
            else
                -- close the table
                if (cur_index == size) then
                    output_str = output_str .. "\n" .. tab(depth-1) .. "}"
                end
            end
 
            cur_index = cur_index + 1
        end
 
        if (#stack > 0) then
            node = stack[#stack]
            stack[#stack] = nil
            depth = cache[node] == nil and depth + 1 or depth - 1
        else
            break
        end
    end
 
    -- This is necessary for working with HUGE tables otherwise we run out of memory using concat on huge strings
    table.insert(output,output_str)
    output_str = table.concat(output)
   
    return output_str
end

return dumper