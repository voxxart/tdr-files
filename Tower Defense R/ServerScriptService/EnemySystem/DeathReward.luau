-- Optional kill-only cash bonus. The enemy service owns the death guard.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local events=Rep:WaitForChild('Events')
local remote=events:FindFirstChild('EnemyReward')
if not remote then remote=Instance.new('RemoteEvent');remote.Name='EnemyReward';remote.Parent=events end
assert(remote:IsA('RemoteEvent'),'Events.EnemyReward must be a RemoteEvent')
local Reward={}
function Reward.Pay(runtime,position)
 if not runtime or not runtime.Dead or runtime.Cleaned or runtime.DeathRewardPaid then return 0 end
 local model=runtime.Model
 local stats=model and model:FindFirstChild('EnemyStats')
 local value=stats and stats:FindFirstChild('Reward')
 if not value or not value:IsA('IntValue') or value.Value<=0 then return 0 end
 local total=value.Value
 if total~=total or total==math.huge then return 0 end
 local recipients={}
 for _,player in Players:GetPlayers() do
  local cash=player:FindFirstChild('Cash')
  if cash and (cash:IsA('IntValue') or cash:IsA('NumberValue')) then
   table.insert(recipients,{Player=player,Cash=cash})
  end
 end
 -- Seal before crediting cash or notifying clients; retries cannot pay twice.
 runtime.DeathRewardPaid=true
 if #recipients==0 then return 0 end
 local share=math.floor(total/#recipients)
 if share<=0 then return 0 end
 for _,recipient in recipients do recipient.Cash.Value+=share end
 local towerEffects=events:FindFirstChild('TowerEffects')
 local orbs=towerEffects and towerEffects:FindFirstChild('FarmOrbs')
 for _,recipient in recipients do
  remote:FireClient(recipient.Player,share,position)
  if orbs and orbs:IsA('RemoteEvent') then orbs:FireClient(recipient.Player,'Coin',0.5,1,position,recipient.Player) end
 end
 return share*#recipients
end
return Reward
