-- Poll legacy duration requests in the existing simulation pass, without connections.
local Effects=require(script.Parent.EnemyEffects)
local Bridge={}
function Bridge.Bind(runtime,folder)
 runtime.LegacyBurn=folder:FindFirstChild('BurnTime')
 runtime.LegacyBurnDamage=folder:FindFirstChild('FireDamage')
 runtime.LegacyBleed=folder:FindFirstChild('BleedTime')
 runtime.LegacyBleedDamage=folder:FindFirstChild('BleedDamage')
 runtime.LegacyBleedMultiplier=folder:FindFirstChild('BleedMultiplier')
 runtime.LegacyStun=folder:FindFirstChild('StunTime')
 runtime.LegacyIsStunned=folder:FindFirstChild('IsStunned')
 runtime.LegacyStunActive=runtime.LegacyIsStunned and runtime.LegacyIsStunned.Value or false
end
function Bridge.Poll(runtime,now)
 local burn,bleed,stun=runtime.LegacyBurn,runtime.LegacyBleed,runtime.LegacyStun
 if burn and burn.Parent and burn.Value>0 and runtime.LegacyBurnDamage then
  if runtime.LegacyBurnDamage.Value>=runtime.BurnDamage then runtime.QuestBurnOwner=burn.Parent:GetAttribute("QuestBurnOwner") end
  Effects.ApplyBurn(runtime,burn.Value,runtime.LegacyBurnDamage.Value,now,burn.Parent:GetAttribute('BurnLeadDetection'));burn.Value=0
 end
 if bleed and bleed.Parent and bleed.Value>0 and runtime.LegacyBleedDamage and runtime.LegacyBleedMultiplier then
  Effects.ApplyBleed(runtime,bleed.Value,runtime.LegacyBleedDamage.Value,runtime.LegacyBleedMultiplier.Value,now,bleed.Parent:GetAttribute('BleedLeadDetection')); bleed.Value=0
 end
 if stun and stun.Parent and stun.Value>0 then Effects.ApplyStun(runtime,stun.Value,now); stun.Value=0 end
 local marker=runtime.LegacyIsStunned
 local stunned=runtime.StunUntil>now
 if runtime.LegacyStunActive~=stunned then
  runtime.LegacyStunActive=stunned
  if marker and marker.Parent then marker.Value=stunned end
 end
end
return Bridge
