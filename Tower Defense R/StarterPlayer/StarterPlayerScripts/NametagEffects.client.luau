-- Discover effect labels on existing in-game overhead nametags.
local Collection=game:GetService('CollectionService')
local Rep=game:GetService('ReplicatedStorage')
local Effects=require(Rep:WaitForChild('GameModules'):WaitForChild('NametagEffects'))
local tag='LobbyNametagEffect'
local watched={}
local function remove(label)
 local connections=watched[label];watched[label]=nil
 if connections then for _,connection in connections do connection:Disconnect() end end
 Effects.Unbind(label)
end
local function add(label)
 if watched[label] or not (label:IsA('TextLabel') or label:IsA('TextButton')) then return end
 local function refresh() Effects.Bind(label,label:GetAttribute('LobbyNametagKey')) end
 watched[label]={label:GetAttributeChangedSignal('LobbyNametagKey'):Connect(refresh),
  label.AncestryChanged:Connect(function() if label:IsDescendantOf(game) then refresh() end end),
  label.Destroying:Connect(function() remove(label) end)}
 refresh()
end
local added=Collection:GetInstanceAddedSignal(tag):Connect(add)
local removed=Collection:GetInstanceRemovedSignal(tag):Connect(remove)
for _,label in Collection:GetTagged(tag) do add(label) end
script.Destroying:Connect(function()
 added:Disconnect();removed:Disconnect()
 local labels={};for label in watched do table.insert(labels,label) end
 for _,label in labels do remove(label) end
end)
