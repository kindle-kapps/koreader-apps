local function sprite(hat,awake,tail)
    local scale=require("device").screen:scaleBySize(4)
    local bb=require("ffi/blitbuffer")
    local w=require("ui/widget/widget"):new{dimen=require("ui/geometry"):new{w=24*scale,h=16*scale}}
    function w:paintTo(buffer,x,y)
        local function block(a,b,c,d,white)
            buffer:paintRect(x+a*scale,y+b*scale,c*scale,d*scale,white and bb.COLOR_WHITE or bb.COLOR_BLACK)
        end
        block(5,5,14,9); block(6,14,4,2); block(14,14,4,2)
        block(5,2,2,3); block(7,4,2,1); block(17,2,2,3); block(15,4,2,1)
        block(7,8,2,awake and 2 or 1,true);block(15,8,2,awake and 2 or 1,true)
        block(11,10,2,1,true); block(10,11,1,1,true); block(13,11,1,1,true)
        block(3,10,3,1);block(18,10,3,1)
        if tail then block(19,12,4,2);block(22,8,2,5);block(21,7,2,2) end
        if hat==2 then block(8,12,3,3,true);block(13,12,3,3,true);block(11,13,2,1,true)
        elseif hat==3 then block(9,3,6,2);block(9,1,1,2);block(14,1,1,2);block(11,0,2,3) end
    end
    return w
end

return sprite
