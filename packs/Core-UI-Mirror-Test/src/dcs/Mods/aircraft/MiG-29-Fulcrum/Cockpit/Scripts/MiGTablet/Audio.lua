-- Tablet RWR is intentionally silent, independent of browser/media volume.
-- Do not create an audio host or any new-contact, lock or missile-warning sound.
local M={}
function M.new(create)
    return {update=function(self,now,contacts,on,gain) end}
end
return M
