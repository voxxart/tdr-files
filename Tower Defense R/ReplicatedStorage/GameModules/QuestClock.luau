-- Daily 19:00 America/New_York; weekly Sunday at the same time, including DST.
local Clock={}
local function weekday(t) return (math.floor(t/86400)+4)%7 end
local function firstSunday(year,month)
 local first=DateTime.fromUniversalTime(year,month,1).UnixTimestamp
 return 1+(7-weekday(first))%7
end
local function offset(t)
 local year=DateTime.fromUnixTimestamp(t):ToUniversalTime().Year
 local spring=DateTime.fromUniversalTime(year,3,firstSunday(year,3)+7,7).UnixTimestamp
 local autumn=DateTime.fromUniversalTime(year,11,firstSunday(year,11),6).UnixTimestamp
 return if t>=spring and t<autumn then -14400 else -18000
end
local function boundary(day)
 local localTime=day*86400+19*3600
 return localTime-offset(localTime+18000)
end
function Clock.Periods(now)
 local daily=math.floor((now+offset(now)-19*3600)/86400)
 local weekly=math.floor((daily-3)/7)
 return daily,weekly,boundary(daily+1),boundary((weekly+1)*7+3)
end
return Clock
