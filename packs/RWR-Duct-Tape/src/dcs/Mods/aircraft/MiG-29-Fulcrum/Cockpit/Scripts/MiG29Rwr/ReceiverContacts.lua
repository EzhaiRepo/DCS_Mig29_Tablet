-- Native receiver slots are observations, not guaranteed selectable world IDs.
local M={}
local symbols={{'snr_75','2'},{'snr s-125','3'},{'1s91','6'},{'kub','6'},
 {'osa','8'},{'9a33','8'},{'s-300','10'},{'40b6','10'},{'64h6','10'},
 {'9a310','11'},{'9s18','11'},{'buk','11'},{'9a331','15'},{'tor ','15'},
 {'patriot','PT'},{'hawk','HK'},{'roland','RD'},{'tunguska','S9'},
 {'shilka','AA'},{'zsu-23','AA'},{'55g6','EW'},{'1l13','EW'},{'ewr','EW'},
 {'f-14','14'},{'f-15','15'},{'f-16','16'},{'fa-18','18'},{'f/a-18','18'},
 {'mig-29','29'},{'su-27','27'},{'su-30','30'},{'aim-120','M'},{'r-77','M'},
 {'5n62','5'},{'s-200','5'},{'f-35','35'},{'f-22','22'},{'b-52','52'},
 {'b-1','51'},{'mirage','M2'},{'su-24','24'},{'mig-21','21'},{'mig-23','23'},
 {'e-2','E2'},{'e-3','E3'},{'a-50','50'}}
function M.label(unit)
 local name=tostring(unit or ''):lower()
 for _,entry in ipairs(symbols) do if name:find(entry[1],1,true) then return entry[2] end end
 return 'U'
end
function M.read(read)
 local contacts,byID={},{}
 for slot=1,16 do
  local unit=tostring(read(slot,'UNIT_TYPE') or '')
  local signal,power=tonumber(read(slot,'SIGNAL')) or 0,tonumber(read(slot,'POWER')) or 0
  if unit~='' and unit~='0' and signal>=.5 and power>0 then
   local source=tonumber(read(slot,'SOURCE'))
   local id=source and source>0 and source%1==0 and source<4294967296 and source or nil
   local c={id=id,source='RWR_SLOT:'..slot..':'..unit,label=M.label(unit),unit=unit,
    -- Native azimuth is positive left; the tablet scope is positive right.
    azimuth=-(tonumber(read(slot,'AZIMUTH')) or 0),power=power,
    priority=tonumber(read(slot,'PRIORITY')) or 0,level=signal>=3 and 3 or (signal>=2 and 2 or 1)}
   c.signal=c.level==3 and 'missile_radio_guided' or (c.level==2 and 'lock' or 'scan')
   local old=id and byID[id]
   if old then
    if c.level>old.level or (c.level==old.level and c.power>old.power) then
     for i,v in ipairs(contacts) do if v==old then contacts[i]=c;break end end
     byID[id]=c
    end
   else contacts[#contacts+1]=c;if id then byID[id]=c end end
  end
 end
 table.sort(contacts,function(a,b)
  if a.level~=b.level then return a.level>b.level end
  if a.priority~=b.priority then return a.priority>b.priority end
  return (a.id or 0)<(b.id or 0)
 end)
 return contacts
end
return M
