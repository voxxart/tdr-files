local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local controller=require(Rep:WaitForChild('GameModules'):WaitForChild('PartyMenuUI')).Start({
 Gui=gui,Player=Players.LocalPlayer,Request=Rep:WaitForChild('PartyRequest'),Updates=Rep:WaitForChild('PartyState'),
})
script.Destroying:Connect(function() controller:Destroy() end)
