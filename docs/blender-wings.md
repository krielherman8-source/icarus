# Blender wings

The six wing tiers are modelled in Blender (`ICARUS_Wings.blend`, `make_wings.py`, `export_luau.py` in the icarus-blender project) and baked into MeshParts when the server starts.

Files in this repo:

- `src/server/WingMeshes.luau` loads a tier and returns unparented MeshPart templates.
- `src/server/WingMeshData/T0.luau` through `T5.luau` are the right-wing vertex blobs. The left wing mirrors X. Do not edit these by hand.

Regenerate after a Blender change:

```
blender -b --python make_wings.py
blender -b --python export_luau.py
```

Then copy the new `T0.luau`–`T5.luau` and `WingMeshes.luau` back. Do not copy the box-only test harness.

`Config.Wings.UseBlenderMeshes` turns the sculpted wings off. If the bake fails (API disabled, budget, error), `WingMeshes.get` returns nil and `WingsService` builds the old block wings.

`WingsService` only calls `get`, `preload`, and `isReady`. It does not care where the templates came from. The loader's active source is `WingMeshes.sources.auto`: when `ServerStorage.WingTemplates` exists it clones those MeshParts, otherwise it bakes. To switch later without touching `WingsService`, set `WingMeshes.source` to `WingMeshes.sources.serverStorage` or `WingMeshes.sources.bake`.

Uploaded layout, both sides already mirrored:

- `ServerStorage.WingTemplates.T0` with a `Wrist` Vector3 attribute (right wing; mirrored for the left when `L` has no Wrist of its own).
- `T0.R` and `T0.L` MeshParts named Frame, Wax, Coverts, Feathers, Primaries, PrimaryCoverts, PrimaryTrim.
- Attributes: `Role`, `ColorKey`, `Joint` (`shoulder` or `wrist`), and `Centre` (Vector3, bbox centre in that side's pivot space) or `C1` (CFrame, used as-is).

Published games need Studio > Game Settings > Security > Allow Mesh / Image APIs (the owner must be 13+ and ID-verified). Studio play of a local place file does not need that toggle. These meshes are our own vertex data. The sanctioned alternative is uploading the FBX and cloning those MeshParts through the source above.
