-- Data readiness is server-owned; the client only acknowledges its finished HUD setup.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local events=Rep:WaitForChild('Events')
local remote=events:FindFirstChild('PlayerLoaded')
if not remote then remote=Instance.new('RemoteEvent');remote.Name='PlayerLoaded';remote.Parent=events end
assert(remote:IsA('RemoteEvent'),'PlayerLoaded must be a RemoteEvent')
local acknowledged=setmetatable({}, {__mode='k'})
local Ready={}
local function characterReady(player)
 local character=player.Character
 local humanoid=character and character:FindFirstChildWhichIsA('Humanoid')
 return character and character.Parent and character:FindFirstChild('HumanoidRootPart') and humanoid and humanoid.Health>0
  and player:FindFirstChild('Cash') and player:FindFirstChild('Kills') and player:FindFirstChild('PlacedTowers')
end
remote.OnServerEvent:Connect(function(player)
 if player.Parent==Players and player:GetAttribute('DataLoaded')==true and characterReady(player) then acknowledged[player]=player.Character end
end)
Players.PlayerRemoving:Connect(function(player) acknowledged[player]=nil end)
function Ready.Any()
 for _,player in Players:GetPlayers() do
  if player:GetAttribute('DataLoaded')==true and acknowledged[player]==player.Character and characterReady(player) then return true end
 end
 return false
end
function Ready.WaitForOne(active)
 while not Ready.Any() do
  if active and not active() then return false end
  task.wait(.25)
 end
 return not active or active()
end
function Ready.Countdown(seconds,active,tick)
 local deadline
 local displayed
 while active() do
  if not Ready.Any() then
   deadline=nil
   if displayed~=false then displayed=false;tick(nil) end
  else
   deadline=deadline or os.clock()+seconds
   local remaining=math.max(0,math.ceil(deadline-os.clock()-1e-7))
   if remaining~=displayed then displayed=remaining;tick(remaining) end
   if remaining==0 then return true end
  end
  task.wait(.1)
 end
 return false
end
return Ready
