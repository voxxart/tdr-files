# Batch 106: Fix game datastore startup constructor

Update **Game → ServerScriptService.Datastore** (Script) from `Tower Defense R/ServerScriptService/Datastore.server.luau`.

Line 25 now constructs read options using Roblox's `Instance.new("DataStoreGetOptions")`. `DataStoreGetOptions.new()` is not a Roblox global constructor and stopped the script before its profile-loading listeners could start. `UseCache = false` and the existing retry/readiness behavior are preserved.

The datastore integration test no longer supplies the invented constructor. It executes the actual Datastore script and verifies that each GetAsync receives an Instance-created DataStoreGetOptions with caching disabled, both players reach DataLoaded, and duplicate PlayerAdded notifications do not load either player again.

Six focused execution tests pass: datastore/currency integration, profile retries, server readiness/countdown, client startup, game nametags and loading-screen completion. Datastore compiles and whitespace checks pass. Verify the updated script starts without the line-25 error in Studio or a live test server.
