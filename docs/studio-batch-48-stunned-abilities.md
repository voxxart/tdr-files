# Batch 48: block abilities while a tower is stunned

Replace both:

- [ ] **ModuleScript** `ServerScriptService.Main.TowerServer`.
- [ ] **LocalScript** `StarterGui.GameGui.GameController`.

No new runtime scripts, values or events. Restart the play session.

The shared server ability validator now rejects active numeric Stunned values and live StunnedUntil deadlines, using the existing stun system. This covers Commander/Sergeant buffs, unit summons, Reaper requests including hold/release validation, Bounty, missile abilities and helicopter modes. Existing effects already activated before a stun are not retroactively cancelled.

Client ability handlers check stun markers before starting aim, sending requests or beginning local cooldowns. Bounty aiming cancels if its tower becomes stunned before placement. Reaper Cancel messages still work, and the server revalidates activation after holding. Automatic passive systems and ordinary upgrade/sell actions are unchanged. Client checks do not compare server os.clock deadlines against the unrelated client clock; normal stun cleanup restores access.

Test clicking abilities while stunned, recovering and activating, Bounty being stunned mid-aim, and Reaper being stunned during its hold. Automated checks execute the actual shared server and client guards, alongside the Bounty regression suite.
