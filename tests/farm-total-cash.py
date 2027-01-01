"""Track actual Farm payouts and the UpgradeUI total without changing tower damage stats."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R'
client=(base/'StarterGui/GameGui/GameController.client.luau').read_text()
a=client.index('\t\tlocal economy = config:FindFirstChild("Cash")')
b=client.index('\n\t\tupgradeGui.ExtraButtons.ExtraStats.TotalSpent.Count.Text',a)
initial=client[a:b]
a=client.index('\t\tlocal totalValue = if economy')
b=client.index('\n\t\tdamageStatConnection =',a)
binding=client[a:b]
paths={'engine':root/'tests/fixtures/settings-engine.luau','farm':base/'ServerScriptService/TowerSystem/Supports/Farm.luau'}
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local node=engine.Node
local function value(p,name,v) local n=node('NumberValue',name,p);n.Value=v;return n end
local world=node('Workspace','Workspace');local info=node('Folder','Info',world)
local wave=value(info,'Wave',1);local modifiers=node('Folder','Modifiers',info)
value(node('Folder','GenerousFarms',modifiers),'FarmModifierBuff',1.5)
local rep=node('Folder','Rep');node('Folder','Events',rep)
local tweens={};local tween={Create=function(_,object,_,goal)
 local t={Completed=engine.Signal()};function t:Play() for k,v in goal do object[k]=v end;self.Completed:Fire(1) end
 table.insert(tweens,t);return t
end}
local income=0;local metrics={Economy=function(_,amount) income+=amount end}
local game={ServerScriptService={Simulation={QuestMetrics='metrics'}},GetService=function(_,name) return if name=='ReplicatedStorage' then rep elseif name=='TweenService' then tween else {} end}
local env=setmetatable({game=game,workspace=world,Instance={new=function(class) return node(class) end},
 require=function() return metrics end,Vector3={new=function(...) return {...} end},TweenInfo={new=function() return {} end},Enum={EasingStyle={Quad=1},EasingDirection={Out=1},PlaybackState={Completed=1}}},{__index=getfenv()})
local fn=assert(loadstring(sources.farm));setfenv(fn,env);local Farm=fn()
local tower=node('Model','Mob Farm',world);local config=node('Folder','Config',tower)
value(config,'Cash',75);value(config,'TotalDamage',123);value(config,'TotalSpent',1000)
local attachment=node('Attachment','FarmAttachment',node('Part','Head',tower))
local billboard=node('BillboardGui','CashCounter',attachment);local text=node('TextLabel','Cash',billboard);node('UIStroke','UIStroke',text)
local player=node('Player','Owner');value(player,'Cash',500)
local scope={Task={delay=function() end}}
function scope:Connect(signal,fn) return signal:Connect(fn) end
function scope:OnCancel(fn) self.Cleanup=fn end
function scope:Own(resource) return resource end
function scope:Once(signal,fn) return signal:Connect(fn) end
Farm.Start(scope,{Tower={},GetGameSpeed=function() return 1 end,WaveValue=wave,getEcoDebuffMultiplier=function() return .8 end,Comma=tostring},tower,player)
assert(config.TotalCash.Value==0)
local upgradeGui=node('Frame','UpgradeUI');local extra=node('Frame','ExtraButtons',upgradeGui);local stats=node('Frame','ExtraStats',extra)
for _,name in {'TotalDamage','TotalCash'} do node('TextLabel','Count',node('Frame',name,stats)) end
local function Comma(n) return tostring(n) end
local damageConnection;local thisSelection,currentSelectionId=1,1
'''+initial+binding+r'''
assert(not stats.TotalDamage.Visible and stats.TotalCash.Visible and stats.TotalCash.Count.Text=='$0')
wave.Value=2
assert(player.Cash.Value==590 and config.TotalCash.Value==90 and income==90 and stats.TotalCash.Count.Text=='$90')
-- In-place cash upgrades use the new payout while retaining the existing total.
config.Cash.Value=120;wave.Value=3
assert(player.Cash.Value==734 and config.TotalCash.Value==234 and income==234 and stats.TotalCash.Count.Text=='$234')
assert(config.TotalDamage.Value==123,'cash payouts changed the damage total')
-- Selection cancellation protects another tower's UI from stale value callbacks.
currentSelectionId=2;wave.Value=4
assert(config.TotalCash.Value==378 and stats.TotalCash.Count.Text=='$234')
damageConnection:Disconnect();scope.Cleanup();assert(not billboard.Enabled)
print('Mob Farm totals passed: rounded actual payouts after modifiers/debuffs, cumulative server cash, in-place upgrades, TotalCash UI/visibility, unchanged damage and stale selection protection')
'''
# UI source uses ordinary child-name lookup, as Roblox Instances do.
code=code.replace("local node=engine.Node", """local function node(...)
 local n=engine.Node(...);local mt=getmetatable(n);local basic=mt.__index
 mt.__index=function(self,key)
  local v=basic(self,key);if v~=nil then return v end
  return self:FindFirstChild(key)
 end
 return n
end""")
with tempfile.TemporaryDirectory() as d:
 p=Path(d)/'farm-total-cash.luau';p.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(p)],check=True,cwd=root)
