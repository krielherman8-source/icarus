--!strict
-- WingMeshes: turns the Blender wing data in WingMeshData/T0..T5 (beside this module) into MeshParts.
-- Lives in ServerScriptService (src/server/WingMeshes.luau); data ModuleScripts in src/server/WingMeshData/
-- so the vertex data never downloads to clients (only the baked meshes replicate).
-- WingsService only calls get / preload / isReady and clones the returned Set. It does not know
-- whether a template was baked here or cloned from an uploaded MeshPart.
--
-- Today the active source is sources.auto: if ServerStorage.WingTemplates has the tier, those
-- MeshParts are cloned; otherwise the runtime bake runs. To switch later, assign
-- WingMeshes.source = WingMeshes.sources.serverStorage (or .bake) and leave WingsService alone.
-- Uploaded layout (both sides, already mirrored):
--   ServerStorage.WingTemplates.T0.Wrist  (Vector3, right wing; mirrored when L has no Wrist)
--   ServerStorage.WingTemplates.T0.Hinge  (optional Vector3, right wing; default DEFAULT_HINGE)
--   ServerStorage.WingTemplates.T0.R and .L  — MeshParts named Frame, Wax, Coverts, Feathers,
--   Primaries, PrimaryCoverts, PrimaryTrim, Harness. Attributes: Role, ColorKey, Joint ("shoulder"|"wrist"|"torso"),
--   Centre (Vector3, bbox centre in that side's pivot space) or C1 (CFrame, used as-is).
--
-- v2 data (Blender wings v2): vertices are stored CENTRED on each piece's bbox centre and 'centre' says where that
-- centre sits in the joint space, so C1 = CFrame.new(-centre) is right whether or not Roblox recentres the mesh.
-- (v1 stored pivot-relative vertices AND used C1 = -centre; Roblox keeps EditableMesh vertices in part space, so the
-- offset was applied twice and every piece slid away from the shoulder by its own centre.)
-- Pieces with joint "torso" (the Harness) attach to the torso; 'hinge' is where the WingHinge sits on the torso.
--
-- The bake path builds an EditableMesh per piece, bakes it with CreateDataModelContentAsync,
-- and caches the MeshPart. get() returns nil on any failure so WingsService uses the old part wings.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local WingMeshes = {}

export type Piece = {
	name: string,
	role: string,
	colorKey: string,
	joint: string, -- "shoulder" (attach to Bone), "wrist" (attach to the Hand part) or "torso" (attach to the torso)
	offset: number,
	nv: number,
	nt: number,
	scale: number,
	centre: Vector3,
	size: Vector3,
}

export type TierData = {
	key: string,
	tier: number,
	hinge: Vector3?, -- WingHinge position on the torso (right wing); DEFAULT_HINGE when absent
	wrist: Vector3,
	pieces: { Piece },
	data: string,
}

export type Template = {
	piece: Piece,
	part: MeshPart,
	c1: CFrame, -- Motor6D.C1 so the pivot sits at the joint origin
}

export type Set = {
	hinge: Vector3, -- WingHinge C0 position on the torso, already mirrored for the side
	wrist: Vector3, -- already mirrored for the side
	templates: { Template },
}

export type TemplateSource = (tier: number, side: number) -> Set?

-- Wing root on the upper back (shoulder blades), just behind the torso's back face. Matches HINGE in export_luau.py.
WingMeshes.DEFAULT_HINGE = Vector3.new(0.45, 0.42, 0.55)

-- Flip if the meshes show their dark side in Studio (winding convention check).
WingMeshes.FLIP_WINDING = false

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local decodeMap: { [number]: number } = {}
for i = 1, #B64 do
	decodeMap[string.byte(B64, i)] = i - 1
end

local function base64ToBuffer(s: string): buffer
	local len = #s
	local pad = 0
	if string.sub(s, -2) == "==" then
		pad = 2
	elseif string.sub(s, -1) == "=" then
		pad = 1
	end
	local outLen = (len // 4) * 3 - pad
	local out = buffer.create(outLen)
	local o = 0
	for i = 1, len, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local n = bit32.lshift(decodeMap[a], 18)
			+ bit32.lshift(decodeMap[b], 12)
			+ bit32.lshift(decodeMap[c] or 0, 6)
			+ (decodeMap[d] or 0)
		if o < outLen then
			buffer.writeu8(out, o, bit32.extract(n, 16, 8))
		end
		if o + 1 < outLen then
			buffer.writeu8(out, o + 1, bit32.extract(n, 8, 8))
		end
		if o + 2 < outLen then
			buffer.writeu8(out, o + 2, bit32.extract(n, 0, 8))
		end
		o += 3
	end
	return out
end
WingMeshes._base64ToBuffer = base64ToBuffer

-- Decodes one piece into plain arrays (exposed for tests).
function WingMeshes.decodePiece(
	buf: buffer,
	piece: Piece,
	side: number
): ({ Vector3 }, { Vector3 }, { { number } })
	local positions = table.create(piece.nv)
	local normals = table.create(piece.nv)
	local tris = table.create(piece.nt)
	local base = piece.offset
	local s = piece.scale
	for i = 0, piece.nv - 1 do
		local at = base + i * 6
		positions[i + 1] = Vector3.new(
			side * buffer.readi16(buf, at) * s,
			buffer.readi16(buf, at + 2) * s,
			buffer.readi16(buf, at + 4) * s
		)
	end
	local nb = base + piece.nv * 6
	for i = 0, piece.nv - 1 do
		local at = nb + i * 3
		local n = Vector3.new(
			side * buffer.readi8(buf, at) / 127,
			buffer.readi8(buf, at + 1) / 127,
			buffer.readi8(buf, at + 2) / 127
		)
		normals[i + 1] = if n.Magnitude > 1e-4 then n.Unit else Vector3.yAxis
	end
	local tb = nb + piece.nv * 3
	-- Mirroring X flips handedness, so reverse the winding on the left wing.
	local reverse = (side < 0) ~= WingMeshes.FLIP_WINDING
	for i = 0, piece.nt - 1 do
		local at = tb + i * 6
		local a = buffer.readu16(buf, at) + 1
		local b = buffer.readu16(buf, at + 2) + 1
		local c = buffer.readu16(buf, at + 4) + 1
		tris[i + 1] = if reverse then { a, c, b } else { a, b, c }
	end
	return positions, normals, tris
end

local function buildEditable(
	positions: { Vector3 },
	normals: { Vector3 },
	tris: { { number } }
): EditableMesh?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local vIds = table.create(#positions)
	local nIds = table.create(#normals)
	for i, p in positions do
		vIds[i] = mesh:AddVertex(p)
		nIds[i] = mesh:AddNormal(normals[i])
	end
	for _, t in tris do
		local face = mesh:AddTriangle(vIds[t[1]], vIds[t[2]], vIds[t[3]])
		mesh:SetFaceNormals(face, { nIds[t[1]], nIds[t[2]], nIds[t[3]] })
	end
	return mesh
end

local function bake(mesh: EditableMesh): MeshPart?
	local ok, result, content = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	end)
	if not ok or result ~= Enum.CreateContentResult.Success then
		warn("[WingMeshes] bake failed:", if ok then result else result)
		return nil
	end
	local made, part = pcall(function()
		return AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if not made then
		warn("[WingMeshes] CreateMeshPartAsync failed:", part)
		return nil
	end
	return part
end

local buffers: { [number]: buffer } = {}
local sets: { [string]: Set | false } = {}
local building: { [string]: boolean } = {}

local function dataFolder(): Instance?
	local parent = script.Parent
	return parent and parent:FindFirstChild("WingMeshData")
end

local function loadTier(tier: number): TierData?
	local folder = dataFolder()
	local module = folder and folder:FindFirstChild("T" .. tostring(tier))
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, data = pcall(require, module)
	if not ok then
		warn("[WingMeshes] data require failed:", data)
		return nil
	end
	return data :: TierData
end

local function build(tier: number, side: number): Set?
	local data = loadTier(tier)
	if not data then
		return nil
	end
	local buf = buffers[tier]
	if not buf then
		buf = base64ToBuffer(data.data)
		buffers[tier] = buf
	end
	local templates: { Template } = {}
	local function dropTemplates()
		for _, template in templates do
			template.part:Destroy()
		end
	end
	for _, piece in data.pieces do
		local positions, normals, tris = WingMeshes.decodePiece(buf, piece, side)
		local okMesh, mesh = pcall(buildEditable, positions, normals, tris)
		if not okMesh or not mesh then
			warn("[WingMeshes] EditableMesh failed for", data.key, piece.name, mesh)
			dropTemplates()
			return nil
		end
		local part = bake(mesh)
		mesh:Destroy()
		if not part then
			dropTemplates()
			return nil
		end
		part.Name = piece.name
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		part:SetAttribute("Role", piece.role)
		part:SetAttribute("ColorKey", piece.colorKey)
		local centre = Vector3.new(side * piece.centre.X, piece.centre.Y, piece.centre.Z)
		-- Vertices are centred on the bbox centre, so the part origin is the bbox centre; C1 puts the joint at the pivot.
		table.insert(templates, { piece = piece, part = part, c1 = CFrame.new(-centre) })
		task.wait() -- spread the work over frames
	end
	local hinge = data.hinge or WingMeshes.DEFAULT_HINGE
	return {
		hinge = Vector3.new(side * hinge.X, hinge.Y, hinge.Z),
		wrist = Vector3.new(side * data.wrist.X, data.wrist.Y, data.wrist.Z),
		templates = templates,
	}
end

local function attributeString(instance: Instance, name: string, fallback: string): string
	local value = instance:GetAttribute(name)
	if typeof(value) == "string" then
		return value
	end
	return fallback
end

-- Clones uploaded MeshParts. Returns nil when that tier/side is not in ServerStorage,
-- so the bake source (or the part-wing fallback) can take over.
local function loadUploaded(tier: number, side: number): Set?
	local root = ServerStorage:FindFirstChild("WingTemplates")
	if not root then
		return nil
	end
	local tierFolder = root:FindFirstChild("T" .. tostring(tier))
	if not tierFolder then
		return nil
	end
	local sideFolder = tierFolder:FindFirstChild(if side < 0 then "L" else "R")
	if not sideFolder then
		return nil
	end
	local sideWrist = sideFolder:GetAttribute("Wrist")
	local tierWrist = tierFolder:GetAttribute("Wrist")
	local wrist: Vector3
	if typeof(sideWrist) == "Vector3" then
		wrist = sideWrist
	elseif typeof(tierWrist) == "Vector3" then
		wrist = Vector3.new(side * tierWrist.X, tierWrist.Y, tierWrist.Z)
	else
		wrist = Vector3.zero
	end
	local templates: { Template } = {}
	for _, child in sideFolder:GetChildren() do
		if not child:IsA("MeshPart") then
			continue
		end
		local centreAttr = child:GetAttribute("Centre")
		local storedC1 = child:GetAttribute("C1")
		local centre = if typeof(centreAttr) == "Vector3" then centreAttr else child.Size * 0.5
		local c1 = if typeof(storedC1) == "CFrame" then storedC1 else CFrame.new(-centre)
		local piece: Piece = {
			name = child.Name,
			role = attributeString(child, "Role", "Feather"),
			colorKey = attributeString(child, "ColorKey", "feather"),
			joint = attributeString(child, "Joint", "shoulder"),
			offset = 0,
			nv = 0,
			nt = 0,
			scale = 1,
			centre = centre,
			size = child.Size,
		}
		local part = child:Clone()
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		part:SetAttribute("Role", piece.role)
		part:SetAttribute("ColorKey", piece.colorKey)
		table.insert(templates, { piece = piece, part = part, c1 = c1 })
	end
	if #templates == 0 then
		return nil
	end
	local hingeAttr = tierFolder:GetAttribute("Hinge")
	local hinge = if typeof(hingeAttr) == "Vector3" then hingeAttr else WingMeshes.DEFAULT_HINGE
	return { hinge = Vector3.new(side * hinge.X, hinge.Y, hinge.Z), wrist = wrist, templates = templates }
end

local sources: { [string]: TemplateSource } = {}

function sources.bake(tier: number, side: number): Set?
	return build(tier, side)
end

function sources.serverStorage(tier: number, side: number): Set?
	return loadUploaded(tier, side)
end

function sources.auto(tier: number, side: number): Set?
	if ServerStorage:FindFirstChild("WingTemplates") ~= nil then
		local uploaded = sources.serverStorage(tier, side)
		if uploaded then
			return uploaded
		end
	end
	return sources.bake(tier, side)
end

WingMeshes.sources = sources
WingMeshes.source = sources.auto

-- Returns cached templates for a tier/side, building them on first use (yields). nil means "use old wings".
function WingMeshes.get(tier: number, side: number): Set?
	local key = tostring(tier) .. ":" .. tostring(side)
	while building[key] do
		task.wait()
	end
	local cached = sets[key]
	if cached ~= nil then
		return if cached then cached else nil
	end
	building[key] = true
	local loader = WingMeshes.source
	local ok, result = pcall(loader, tier, side)
	building[key] = nil
	if not ok then
		warn("[WingMeshes] build error:", result)
	end
	local set = if ok then result else nil
	sets[key] = set or false
	return set
end

-- Warm every tier in the background at server start.
function WingMeshes.preload(maxTier: number)
	task.spawn(function()
		for tier = 0, maxTier do
			WingMeshes.get(tier, 1)
			WingMeshes.get(tier, -1)
		end
	end)
end

function WingMeshes.isReady(tier: number, side: number): boolean
	return sets[tostring(tier) .. ":" .. tostring(side)] ~= nil
end

return WingMeshes
