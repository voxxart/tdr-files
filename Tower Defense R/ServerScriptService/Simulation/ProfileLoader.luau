-- Bounded, cancellable fresh-read retries. Never substitute defaults after a failed read.
local Loader={}
function Loader.Read(options)
 local deadline=options.Now()+(options.Timeout or 90)
 local nilReads=0
 local lastError='Data load timed out'
 for attempt=1,options.Attempts or 10 do
  if not options.Present() then return false,nil,'Left' end
  while options.Budget and not options.Budget() do
   if not options.Present() then return false,nil,'Left' end
   if options.Now()>=deadline then return false,nil,lastError end
   options.Wait(.5)
  end
  local ok,value=pcall(options.Read)
  if not options.Present() then return false,nil,'Left' end
  if ok and type(value)=='table' then return true,value end
  if ok and value==nil then
   nilReads+=1
   if nilReads>=2 then return true,nil end -- Confirm absence across two uncached reads.
   lastError='Confirming a new profile'
  else
   nilReads=0
   lastError=if ok then 'Unexpected profile data type' else tostring(value)
   options.Report(attempt,lastError)
  end
  if options.Now()>=deadline then break end
  options.Wait(math.min(if ok and value==nil then 1 else 2^math.min(attempt-1,3)+(options.Jitter and options.Jitter() or 0),math.max(0,deadline-options.Now())))
 end
 return false,nil,lastError
end
return Loader
