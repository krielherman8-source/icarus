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

## v2 (attachment fix + fuller wings)

- Data now stores vertices centred on each piece's bbox centre; `centre` is where that centre sits in the joint space. v1 stored pivot-relative vertices and also used `C1 = CFrame.new(-centre)`, so the offset was applied twice and every piece slid away from the shoulder by its own centre.
- Each tier has `hinge` (WingHinge position on the torso, right wing): `(0.45, 0.42, 0.55)`, on the shoulder blades just behind the back. The old part wings keep `(1.05, 0.42, 0.15)`.
- New `Harness` piece (joint `torso`, Role Frame, colorKey `strap`, Leather) welded to the torso.
- Fuller feathers: more and wider primaries, a staggered second row of secondaries, tertials at the root, up to 4 covert rows and a shade-coloured backing layer under the feathers. Per-wing triangles: T0 6.3k, T1 7.6k, T2 8.0k, T3 9.6k, T4 10.5k, T5 10.7k.
- PoseController rescans wing joints on `DescendantAdded` (Motor6D), so the fold pose applies even if joints replicate after the wing Model.
