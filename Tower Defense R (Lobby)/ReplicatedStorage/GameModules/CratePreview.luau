local Preview = {}
Preview.__index = Preview

function Preview.SkinSource(rep, reward)
	local repository = rep:FindFirstChild('TowerViewport')
	local tower = repository and repository:FindFirstChild(reward.Tower)
	return tower and tower:FindFirstChild(reward.Skin)
end

function Preview.Safe(model)
	local root = model.PrimaryPart or model:FindFirstChild('HumanoidRootPart', true) or model:FindFirstChildWhichIsA('BasePart', true)
	for _, object in model:GetDescendants() do
		if object:IsA('Script') or object:IsA('LocalScript') then object:Destroy()
		elseif object:IsA('Sound') then object:Stop();object.PlayOnRemove=false
		elseif object:IsA('BasePart') then
			object.Anchored=object==root;object.CanCollide=false;object.CanTouch=false;object.CanQuery=false;object.Massless=true
		end
	end
end

function Preview.Idle(model)
	local animations = model:FindFirstChild('Animations')
	local idle = animations and animations:FindFirstChild('Idle')
	local controller = model:FindFirstChildWhichIsA('AnimationController', true) or model:FindFirstChildWhichIsA('Humanoid', true)
	if not controller or not idle or not idle:IsA('Animation') then return nil end
	local animator = controller:FindFirstChildWhichIsA('Animator')
	if not animator then animator=Instance.new('Animator');animator.Parent=controller end
	local ok, track = pcall(function()
		local result=animator:LoadAnimation(idle);result.Looped=true;result:Play();return result
	end)
	return if ok then track else nil
end

function Preview.new(viewport, source, animated)
	if not viewport or not source or not source:IsA('Model') then return nil end
	local self=setmetatable({}, Preview)
	self.World=Instance.new('WorldModel');self.World.Name='CrateSkinPreview';self.World.Parent=viewport
	self.Model=source:Clone();Preview.Safe(self.Model);self.Model.Parent=self.World;self.Model:PivotTo(CFrame.new())
	self.Base=self.Model:GetPivot()
	local bounds, size=self.Model:GetBoundingBox()
	-- Accessories/VFX can shift the bounding box far away from the body.
	-- Rotate about the rig root so the character stays centered instead of orbiting.
	local root=self.Model:FindFirstChild('HumanoidRootPart',true) or self.Model.PrimaryPart
	self.Center=if root and root:IsA('BasePart') then root.Position else self.Base.Position
	local focus=Vector3.new(self.Center.X,bounds.Position.Y,self.Center.Z)
	self.Camera=Instance.new('Camera');self.Camera.Name='CrateSkinCamera';self.Camera.FieldOfView=40;self.Camera.Parent=viewport
	local aspect=viewport.AbsoluteSize.X/math.max(1,viewport.AbsoluteSize.Y)
	local offset=bounds.Position-self.Center
	local radius=math.sqrt((math.abs(offset.X)+size.X*.5)^2+(math.abs(offset.Z)+size.Z*.5)^2)
	local distance=math.max(size.Y,radius*2/math.max(.1,aspect),1)*.6/math.tan(math.rad(20))+radius
	self.Camera.CFrame=CFrame.lookAt(focus+Vector3.new(0,0,-distance),focus)
	self.Viewport=viewport;self.PreviousCamera=viewport.CurrentCamera;viewport.CurrentCamera=self.Camera
	if animated then self.Track=Preview.Idle(self.Model) end
	return self
end

function Preview:Step(angle)
	self.Model:PivotTo(CFrame.new(self.Center)*CFrame.Angles(0,angle,0)*CFrame.new(-self.Center)*self.Base)
end

function Preview:Destroy()
	if self.Track then self.Track:Stop(0);self.Track:Destroy() end
	if self.Viewport.CurrentCamera==self.Camera then self.Viewport.CurrentCamera=self.PreviousCamera end
	self.World:Destroy();self.Camera:Destroy()
end

return Preview
