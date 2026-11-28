# Batch 53: Reaper N/A follows Config.DISABLED independently of cooldown

- [ ] Replace **LocalScript** `StarterGui.GameGui.GameController`.

Keep all other scripts. Restart the play session.

`Disabled` is a Frame directly inside each Reaper ability button. Only the shared ability DISABLED handler now writes its Visible property, exactly as for the other abilities. The Reaper-specific timer updater no longer shows/hides this frame for cooldown, casting, health or stun states.

As long as a value named DISABLED exists in the selected tower's Config, the Disabled frame is visible and activation is rejected. Presence is the condition even if a BoolValue's Value is false. Adding/removing the marker updates the panel through selection-scoped listeners. This includes zero cooldown, active cooldown, and cooldown ending while the marker remains. Removing the marker hides N/A, while other reasons such as cooldown or stun can still block input independently.

Cooldown remains a separate overlay/countdown. No DISABLED value means cooldown alone does not show N/A. The existing server Reaper validator already rejects Config.DISABLED and is unchanged.

Automated coverage now executes both the actual shared applyState function and Reaper updater, rather than only the latter, verifying the frame stays visible after cooldown refresh/end and input stays blocked until the marker is removed. Verify the exact Studio case from the screenshots after replacing the LocalScript.
