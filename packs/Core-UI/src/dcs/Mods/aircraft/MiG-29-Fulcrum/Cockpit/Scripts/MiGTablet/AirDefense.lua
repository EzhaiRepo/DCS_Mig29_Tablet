-- Static mission-planned threat sites. Live RWR remains a separate scope.
local M={}
local radii={['SA-6']=25000,['SA-8']=10300,['SA-15']=12000,
 ['SA-11']=50000,['SA-3']=18000,['PATRIOT']=100000,
 ['SA-10']=120000,['SA-2']=43000,['SA-5']=255000,['HAWK']=45000}
local function finite(v)return type(v)=='number'and v==v and math.abs(v)<math.huge end
function M.update(snapshot,now,catalog,ownX,ownZ)
 local out,seen={},{}
 if type(snapshot)~='table'or not finite(snapshot.time)or not finite(now)
  or now-snapshot.time>2 or snapshot.time>now+.25 then return out,'AD SOURCE UNAVAILABLE',0 end
 local function add(t,p,source)
  local name=t.unit or t.label
  local code=catalog.byName[catalog.normal(name)]
  -- Core UI 0.6.28: entries with sys/role (SA-2/3/5/6/10/11 radars) show their role,
  -- e.g. 'SA-11 SR SNOW DRIFT' and map symbol '11S'; all other entries display as before.
  local entry=code and (catalog.entryFor and catalog.entryFor(name) or catalog.get(code))
  local base=entry and (entry.sys or entry.label:match('^(SA%-%d+)'))
  local label=base
  if entry and entry.sys and entry.role then label=base..' '..entry.role..' '..(entry.label:gsub('^SA%-[%d/]+%s*',''))end
  if name=='Patriot str'then label='PATRIOT';base=label elseif name=='Hawk tr'then label='HAWK';base=label end
  label=label or t.label
  local radius=finite(t.radius)and t.radius>0 and t.radius or radii[base or label]
  if not label or type(p)~='table'or not finite(p.x)or not finite(p.z)or not t.id then return end
  local id=tostring(t.id)
  if seen[id]then return end
  seen[id]=true
  local roleMark=entry and entry.sys and ({SR='S',TR='T',LN='L'})[entry.role]or''
  local symbol=(label:match('SA%-(%d+)')and label:match('SA%-(%d+)')..roleMark)or(({PATRIOT='P',HAWK='H'})[label])or(name:lower():find('gepard',1,true)and 'G')or(label:find('EWR',1,true)and 'EW')or 'AD'
  out[#out+1]={symbol=symbol,id=t.id,unit=name,harmSelectable=code~=nil,label=label,x=p.x,z=p.z,radius=radius,level=1,source=source}
 end
 local f=snapshot.exportAD or snapshot.plannedAD
 local source=snapshot.exportAD and 'export_snapshot' or 'mission_preplanned'
 if type(f)=='table'and f.source==source and f.ownID==snapshot.ownID
  and snapshot.ownID and finite(f.time)and now-f.time<=2 and f.time<=now+.25 then
  for _,t in ipairs(f.sites or {})do
   if t.source==source then add(t,t,source=='export_snapshot'and 'export_snapshot'or 'planned')end
  end
 end
 table.sort(out,function(a,b)
  if finite(ownX)and finite(ownZ)then
   local da=(a.x-ownX)^2+(a.z-ownZ)^2;local db=(b.x-ownX)^2+(b.z-ownZ)^2
   if da~=db then return da<db end
  end
  return tostring(a.id)<tostring(b.id)
 end)
 local total=#out
 while #out>64 do out[#out]=nil end
 local state='PPT / WAITING FOR MISSION DATA'
 if type(f)=='table'and f.source==source and f.ownID==snapshot.ownID
  and snapshot.ownID and finite(f.time)and now-f.time<=2 and f.time<=now+.25 then
  state=total>0 and ('PPT '..#out..'/'..total..' / NOMINAL RINGS')or 'PPT / NO VISIBLE SITES'
 end
 if source=='export_snapshot'and type(f)=='table'then
  state=f.status=='READY'and (total>0 and ('AD '..#out..'/'..total..' / EXPORT SNAPSHOT')or 'AD / NO EXPORTED SITES')or ('AD / '..tostring(f.status))
 end
 return out,state,total>0 and 1 or 0
end
return M

