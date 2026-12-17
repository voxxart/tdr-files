-- One modifier policy for every match-end payout and outcome, including losses.
local Policy={}
Policy.Bonuses={
 ['Double HP']=0.06,['Last Life']=0.04,['Reduced Placement']=0.02,
 ['Death Wish']=1,['More Starting Cash']=-0.3,['Generous Farms']=-0.65,['Extra Lives']=-0.4,
}
function Policy.Read(folder)
 local multiplier=1
 local reducing=false
 local enabled={}
 for _,flag in folder:GetChildren() do
  if flag:IsA('BoolValue') and flag.Value and flag.Name~='None' then
   table.insert(enabled,flag.Name)
   local bonus=Policy.Bonuses[flag.Name] or 0
   multiplier+=bonus
   if bonus<0 then reducing=true end
  end
 end
 return {Multiplier=math.max(0,multiplier),Reducing=reducing,Enabled=enabled}
end
function Policy.Apply(amount,policy)
 return math.max(0,math.round(amount*policy.Multiplier))
end
function Policy.Record(data,policy,triumph,defeat,difficulty)
 data.Losses=data.Losses or 0
 data.ModifierWins=data.ModifierWins or {}
 if defeat then data.Losses+=1 end
 if not triumph or policy.Reducing then return end
 data.Wins=(data.Wins or 0)+1
 local key=({Easy='EasyWins',Normal='NormalWins',Hard='HardWins',Insane='InsaneWins'})[difficulty]
 if key then data[key]=(data[key] or 0)+1 end
 for _,name in policy.Enabled do data.ModifierWins[name]=(data.ModifierWins[name] or 0)+1 end
end
return Policy
