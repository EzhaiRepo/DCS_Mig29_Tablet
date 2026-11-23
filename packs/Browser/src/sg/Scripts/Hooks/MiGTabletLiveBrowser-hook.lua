-- Live-browser bridge. Loaded before cockpit materials; separate companion.
local root=require('lfs').writedir()..'Scripts/MiGTablet/BrowserBridge/'
local allowed,feature=pcall(dofile,root..'Feature.lua')
if not allowed or type(feature)~='table' or feature.enabled~=true then return end
local load,err=package.loadlib(root..'MiGTabletBrowserBridge.dll','luaopen_MiGTabletBrowserBridge')
local function report(s)log.write('MIGTABLET_BROWSER_BRIDGE',log.INFO,tostring(s))end
if not load then report(err);return end
local ok,api=pcall(load)
if not ok or type(api)~='table' then report(api);return end
if not api.start(root..'bridge.log')then report('native start failed');return end
local nextLog=0
local callbacks={}
function callbacks.onSimulationFrame()
    if DCS.isMultiplayer()then api.stop();return end
    local now=DCS.getRealTime()
    if now>=nextLog then nextLog=now+10;report(api.status())end
end
function callbacks.onSimulationStop()api.event(8,0,0,'0');report(api.status())end
DCS.setUserCallbacks(callbacks)
