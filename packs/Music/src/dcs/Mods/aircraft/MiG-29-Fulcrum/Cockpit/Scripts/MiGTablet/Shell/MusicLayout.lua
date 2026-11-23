-- MiGTablet Music: shared geometry. Normalized screen coordinates, origin top-left,
-- on the 23.4 x 16.6 cm landscape tablet. Music.lua (touch) and MusicPage.lua (drawing) both read it.
local L={}
L.rows=6                      -- visible list rows (preloaded; scrolling only rebinds their text)
L.rowY0,L.rowStep=.272,.0845  -- centre of row 1, distance between rows
L.list={x0=.036,y0=.232,x1=.308,y1=.75}
L.scroll={x=.315,y0=.262,y1=.752,thumb=.16}
L.stop={x0=.738,y0=.025,x1=.832,y1=.078}
L.home={x0=.842,y0=.025,x1=.972,y1=.078}
L.homeBar={x0=.37,y0=.962,x1=.63,y1=1}
L.rescan={x0=.212,y0=.158,x1=.306,y1=.214}
L.seek={x0=.364,x1=.958,y=.509,hit={x0=.35,y0=.47,x1=.972,y1=.565}}
L.volume={x0=.416,x1=.958,y=.84,hit={x0=.405,y0=.80,x1=.972,y1=.88}}
L.mute={x0=.355,y0=.80,x1=.405,y1=.88}
L.controlY=.642
L.buttons={
 {id='shuffle',x=.450,r=.045},
 {id='prev',x=.565,r=.05},
 {id='play',x=.661,r=.062},
 {id='next',x=.757,r=.05},
 {id='repeat',x=.884,r=.045},
}
L.A=.1662629/.2337126  -- height fraction -> width fraction
-- Pointer drag gain: tablet widths per screen width of mouse travel (same idea as the tablet's own sliders).
L.pointerGain=1.7

function L.inside(r,x,y) return r~=nil and x>=r.x0 and x<=r.x1 and y>=r.y0 and y<=r.y1 end
function L.rowY(i) return L.rowY0+(i-1)*L.rowStep end
function L.rowAt(x,y)
 if not L.inside(L.list,x,y) then return nil end
 local i=math.floor((y-(L.rowY0-.04))/L.rowStep)+1
 if i>=1 and i<=L.rows then return i end
end
function L.buttonAt(x,y)
 for _,b in ipairs(L.buttons) do
  if math.abs(x-b.x)<=b.r*L.A*1.3 and math.abs(y-L.controlY)<=b.r*1.3 then return b.id end
 end
end
return L
