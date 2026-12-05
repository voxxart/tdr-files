"""Execute owned/sale UI rendering and seasonal skin registry integration."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R (Lobby)'
catalog=(base/'ReplicatedStorage/GameModules/SeasonShopData.luau').read_text()
skins=(base/'ReplicatedStorage/SkinShop.luau').read_text()
ui=(base/'StarterGui/MainGUI (THIS IS A SCREENGUI)/SeasonShop.client.luau').read_text()
render=ui[ui.index('local function render()'):ui.index('local function status()')]
code='local catalog=(function()\n'+catalog+'\nend)()\n'+r'''
local game={ReplicatedStorage={GameModules={SeasonShopData=catalog}}}
local require=function(value) return value end
local skins=(function()
'''+skins+r'''
end)()
for name,item in catalog.Items do
 if item.Kind=='Skin' then
  local def=skins[item.Tower][name]
  assert(def.SkinName==name and def.OriginalTower==item.Tower and def.OnSale==false)
 end
end
local busy=false
local state={Pending=false,Owned={['Festive Tree']=true}}
local function comma(value) return tostring(value) end
local buttons={}
for id in catalog.Items do
 local gradients={}
 for i=1,4 do
  table.insert(gradients,{Name='Owned',IsA=function() return true end})
  table.insert(gradients,{Name='Sale',IsA=function() return true end})
 end
 local label={IsA=function(_,kind) return kind=='TextLabel' end}
 local button={GetDescendants=function() return gradients end,FindFirstChild=function() return label end}
 local card={IsA=function(_,kind) return kind=='GuiButton' end,GetDescendants=function() return gradients end}
 buttons[id]={Button=button,Card=card,Gradients=gradients,Label=label}
end
'''+render+r'''
render()
assert(not buttons['Festive Tree'].Button.Interactable and not buttons['Festive Tree'].Card.Interactable)
for _,gradient in buttons['Festive Tree'].Gradients do assert(gradient.Enabled==(gradient.Name=='Owned')) end
assert(buttons['Festive Tree'].Label.Text=='Owned')
assert(buttons.Coins.Button.Interactable and buttons.Gems.Button.Interactable)
for _,gradient in buttons.Coins.Gradients do assert(gradient.Enabled==(gradient.Name=='Sale')) end
busy=true;render();for _,record in buttons do assert(not record.Button.Interactable) end
busy=false;state.Pending=true;render();for _,record in buttons do assert(not record.Button.Interactable) end
state.Pending=false;state.Owned['Santa Mortar']=true;render()
assert(not buttons['Santa Mortar'].Button.Interactable and buttons.Gems.Button.Interactable)
print('Season shop UI: all Owned/Sale gradients, permanent skin disable, repeatable bundles, busy/pending disable and equip metadata passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
