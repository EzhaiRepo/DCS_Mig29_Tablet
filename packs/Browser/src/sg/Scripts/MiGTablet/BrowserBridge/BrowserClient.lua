-- Shared layout and cockpit input for the experimental live browser.
local M={}
M.content={x0=.02,y0=.12,x1=.98,y1=.92}
M.keys={}
M.warning='do not type in personal or money info, especially password!'
local function installed()
    local ok,feature=pcall(dofile,require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/Feature.lua')
    return ok and type(feature)=='table' and feature.enabled==true
end
for row,line in ipairs({'1234567890','qwertyuiop','asdfghjkl','zxcvbnm.-/'}) do
    local step=.085
    local left=.5-#line*step/2
    for i=1,#line do
        M.keys[#M.keys+1]={label=line:sub(i,i),x0=left+(i-1)*step,y0=.48+(row-1)*.086,x1=left+i*step-.006,y1=.555+(row-1)*.086}
    end
end
for _,v in ipairs({{'SHIFT',.04,.83,.18,.92},{'SPACE',.20,.83,.54,.92},{'BKSP',.56,.83,.70,.92},{'ENTER',.72,.83,.96,.92}})do
 M.keys[#M.keys+1]={label=v[1],x0=v[2],y0=v[3],x1=v[4],y1=v[5]}
end
local function inside(b,x,y)return x>=b.x0 and x<=b.x1 and y>=b.y0 and y<=b.y1 end
function M.new(put)
    local root=require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/'
    local available=installed()
    local load=available and package.loadlib(root..'MiGTabletBrowserBridge.dll','luaopen_MiGTabletBrowserBridge')
    local ok,api=pcall(function()return load and load()end)
    if not ok or type(api)~='table' then api=nil end
    -- Reuse the existing tablet mouse-position reader; no global input hooks.
    local readPointer=available and package.loadlib(require('lfs').writedir()..'Scripts/MiGTablet/MiGTabletPointer.dll','luaopen_MiGTabletPointer')
    local function pointer()
        if not readPointer then return nil end
        local good,x,y,down,w,h=pcall(readPointer)
        if good and type(x)=='number' and type(h)=='number' and h>0 then return {x=x,y=y,down=down,w=w,h=h} end
    end
    local self={keyboard=false,addressMode=false,address='',shift=false,active=false,lastActive=false,now=0,warningUntil=0,nextAddress=0,lastAddress=nil,lastWarning=false}
    local function send(kind,x,y,text)
        if not api then put('WEB_STATUS','Browser bridge unavailable');return false end
        local good,result=pcall(api.event,kind,x or 0,y or 0,text or '')
        if not good or not result then put('WEB_STATUS','Reconnecting browser');return false end
        put('WEB_STATUS',' ');return true
    end
    local function publish()
        put('WEB_KEYBOARD',self.keyboard and 1 or 0)
        put('WEB_ADDRESS',self.lastAddress and self.lastAddress:sub(-43) or 'Web address')
        put('WEB_KEYMODE',self.addressMode and 'Web address' or 'Type into page')
    end
    function self:setVolume(value)
        value=math.max(0,math.min(1,tonumber(value)or .5))
        if self.tabletVolume~=value then self.tabletVolume=value;self.sentVolume=nil end
    end
    function self:shutdown(permanent)
        self.active=false;self.lastActive=false;self.keyboard=false;self.gesture=nil
        if api then pcall(api.event,8,0,0,'0');if permanent and api.stop then pcall(api.stop)end end
        if available then local f=io.open(root..'Helper/stop-companion','w');if f then f:write('tablet shutdown');f:close()end end
        put('WEB_ON',0);put('WEB_KEYBOARD',0)
    end
    function self:open(action)
        if not available or action=='search' then return false end
        if api and api.start then pcall(api.start,root..'bridge.log')end
        self.active=true;self.addressMode=false;self.keyboard=self.addressMode
        self.warningUntil=self.now+5
        send(13,0,0,tostring(self.tabletVolume or .5));self.sentVolume=self.tabletVolume;send(8,0,0,'1');publish()
        if self.addressMode and api then api.focus(1) end
        if action=='promo' then send(5,0,0,'https://www.youtube.com/watch?v=YHy8JmWX3kw') end
        return true
    end
    function self:update(on,now)
        self.now=tonumber(now)or self.now
        if not available then return end
        on=on and self.active or false
        if not on then self.gesture=nil end
        local g=self.gesture
        if g then
            local p=pointer()
            if not p then self.gesture=nil
            elseif p.down==0 then
                if not g.moved then send(1,g.x,g.y) end
                self.gesture=nil
            else
                if math.abs(p.x-g.start.x)+math.abs(p.y-g.start.y)>=6 then g.moved=true end
                if g.moved then
                    local delta=(g.last.y-p.y)*1216/p.h
                    if math.abs(delta)>=1 then
                        send(2,g.x,g.y,tostring(math.floor(math.max(-150,math.min(150,delta)))))
                        g.last=p
                    end
                end
            end
        end
        if on~=self.lastActive then send(8,0,0,on and '1' or '0');if not on and api then api.focus(0)end;self.lastActive=on end
        if on and self.sentVolume~=self.tabletVolume then send(13,0,0,tostring(self.tabletVolume or .5));self.sentVolume=self.tabletVolume end
        if on and self.now>=(self.nextHeartbeat or 0)then send(8,0,0,'1');self.nextHeartbeat=self.now+2 end
        local warning=on and self.now<self.warningUntil
        if warning~=self.lastWarning then put('WEB_WARNING',warning and 1 or 0);self.lastWarning=warning end
        if on and api and self.now>=self.nextAddress then
            self.nextAddress=self.now+.20
            local good,value=pcall(api.address)
            if good and value and value~='' and value~=self.lastAddress then put('WEB_ADDRESS',value:sub(-43));self.lastAddress=value end
        end
    end
    function self:capture(x,y)
        if not available then return 'close' end
        if api then api.focus(0)end
        if y>=.02 and y<=.10 then
            if x<.10 then send(6)
            elseif x<.19 then send(7)
            elseif x<.68 then self.addressMode=true;self.keyboard=true;if api then api.focus(1)end
            elseif x<.81 then self.keyboard=not self.keyboard;self.addressMode=false
            else self.active=false;self.keyboard=false;send(8,0,0,'0');publish();return 'close' end
            publish();return
        end
        if self.keyboard then
            if y>=.40 and y<=.47 and x>.86 then self.keyboard=false;publish();return end
            for _,k in ipairs(M.keys)do if inside(k,x,y)then
                local key=k.label
                if self.addressMode and api then
                    -- Preserve the helper's partially edited URL across keyboard taps.
                    send(11,.001,0,'1')
                end
                if key=='SHIFT' then self.shift=not self.shift
                elseif key=='ENTER' then
                    send(4,0,0,'Enter');if self.addressMode then self.keyboard=false;self.addressMode=false end
                elseif key=='BKSP' then
                    send(4,0,0,'Backspace')
                else
                    local text=key=='SPACE' and ' ' or (self.shift and key:upper() or key)
                    send(3,0,0,text)
                end
                publish();return
            end end
            if y>=.40 then return end
        end
        if y>=.93 then send(2,.5,.5,x<.5 and '-450' or '450');return end
        if inside(M.content,x,y)then
            local px,py=(x-M.content.x0)/(M.content.x1-M.content.x0),(y-M.content.y0)/(M.content.y1-M.content.y0)
            local p=pointer()
            if p and p.down==1 then
                if not self.gesture then self.gesture={x=px,y=py,start=p,last=p,moved=false} end
            else send(1,px,py) end
        end
    end
    put('WEB_DIM',.5) -- Half-strength browser baseline, followed by the shared master dimmer.
    publish();put('WEB_STATUS',' ')
    put('WEB_WARNING',0)
    return self
end
function M.draw(api,parent)
    if not installed()then return end
    local page=api.gate(parent,'SHELL_MODE',5.9,6.1)
    local ink={237,247,250,255};local card={40,66,80,255}
    api.rect(page,0,0,1,1,{13,29,40,255})
    local function button(b,label)
        api.round(page,b.x0,b.y0,b.x1,b.y1,.012,card)
        api.text(page,(b.x0+b.x1)/2,(b.y0+b.y1)/2,label,ink,.025,'CenterCenter',nil,'r')
    end
    button({x0=.02,y0=.02,x1=.095,y1=.10},'Back')
    button({x0=.105,y0=.02,x1=.185,y1=.10},'Home')
    api.round(page,.20,.02,.67,.10,.012,card)
    api.text(page,.22,.06,nil,ink,.022,'LeftCenter','WEB_ADDRESS','r')
    button({x0=.685,y0=.02,x1=.80,y1=.10},'Keyboard')
    button({x0=.815,y0=.02,x1=.98,y1=.10},'Close')
    local b=M.content
    api.tex(page,b.x0,b.y0,b.x1,b.y1,require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/MiGTabletBrowser.dds',nil,nil,true)
    button({x0=.02,y0=.93,x1=.49,y1=.99},'Scroll up')
    button({x0=.51,y0=.93,x1=.98,y1=.99},'Scroll down')
    local keyboard=api.gate(page,'WEB_KEYBOARD',.9,1.1)
    api.rect(keyboard,0,.40,1,.93,{16,36,48,255})
    api.text(keyboard,.07,.435,nil,ink,.027,'LeftCenter','WEB_KEYMODE','r')
    api.round(keyboard,.87,.405,.97,.47,.012,card)
    api.text(keyboard,.92,.4375,'Hide',ink,.025,'CenterCenter',nil,'r')
    -- Draw keyboard buttons in their own visibility group.
    for _,k in ipairs(M.keys)do
        api.round(keyboard,k.x0,k.y0,k.x1,k.y1,.01,card)
        api.text(keyboard,(k.x0+k.x1)/2,(k.y0+k.y1)/2,k.label,ink,.026,'CenterCenter',nil,'r')
    end
    api.text(page,.5,.115,nil,{255,205,130,255},.020,'CenterCenter','WEB_STATUS','r')
    local warning=api.gate(page,'WEB_WARNING',.9,1.1)
    api.round(warning,.04,.15,.96,.34,.02,{48,30,13,250})
    api.text(warning,.5,.21,'do not type in personal or money info,',{255,221,143,255},.032,'CenterCenter',nil,'b')
    api.text(warning,.5,.28,'especially password!',{255,221,143,255},.032,'CenterCenter',nil,'b')
    -- Final browser-only attenuation layer, above page/keyboard/warning.
    local shade=api.element('ceMeshPoly',page,0,0)
    shade.material=api.mat({0,0,0,255});shade.vertices={{0,0},{api.W,0},{api.W,-api.H},{0,-api.H}};shade.indices={0,1,2,0,2,3}
    shade.change_opacity=true;shade.element_params={'MIGTAB_WEB_DIM'};shade.controllers={{'opacity_using_parameter',0}};api.add(shade)
end
return M
