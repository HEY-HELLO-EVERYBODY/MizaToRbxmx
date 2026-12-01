--[[ MizaToRbxmx — MIZA v2 to Roblox .rbxmx ]]

local MizaToRbxmx = {}

local PRIORITY_MAP = {
	Idle = 0,
	Movement = 1,
	Action = 2,
	Action2 = 3,
	Action3 = 4,
	Action4 = 5,
	Core = 1000,
}

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function escapeXML(text)
	return (text
		:gsub("&", "&amp;")
		:gsub("<", "&lt;")
		:gsub(">", "&gt;")
		:gsub('"', "&quot;")
		:gsub("'", "&apos;"))
end

local function textToCFrame(positionText, rotationText)
	local px, py, pz = positionText:match("([^,]+),([^,]+),([^,]+)")

	local r00, r01, r02, r10, r11, r12, r20, r21, r22 =
		rotationText:match("([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)")

	if not px or not r00 then
		return nil
	end

	return {
		x = tonumber(px),
		y = tonumber(py),
		z = tonumber(pz),
		r00 = tonumber(r00),
		r01 = tonumber(r01),
		r02 = tonumber(r02),
		r10 = tonumber(r10),
		r11 = tonumber(r11),
		r12 = tonumber(r12),
		r20 = tonumber(r20),
		r21 = tonumber(r21),
		r22 = tonumber(r22),
	}
end

local function parseMiza(text)
	text = text:gsub("\r\n", "\n"):gsub("\r", "\n")

	local data = {
		name = "MIZA Animation",
		loop = false,
		priority = "Movement",
		duration = 1,
		keyframes = {},
	}

	local currentKeyframe = nil
	local poseStack = {}

	for _, rawLine in ipairs(text:split("\n")) do
		local line = trim(rawLine)

		if line ~= "" then
			local indentCount = 0

			for _ in rawLine:gmatch("^  ") do
				indentCount += 2
			end

			local depth = math.floor(indentCount / 2)

			local firstWord = line:match("^(%S+)")

			if firstWord == "MIZA" then
				data.version = line:match("^MIZA%s+(.+)$") or "v2"

			elseif firstWord == "NAME" then
				data.name = trim(line:sub(6))

			elseif firstWord == "LOOP" then
				data.loop = trim(line:sub(6)) == "true"

			elseif firstWord == "PRIORITY" then
				data.priority = trim(line:sub(10))

			elseif firstWord == "DURATION" then
				data.duration = tonumber(trim(line:sub(10))) or 1

			elseif firstWord == "K" then
				local timeText = trim(line:sub(3))

				currentKeyframe = {
					time = tonumber(timeText) or 0,
					poses = {},
				}

				table.insert(data.keyframes, currentKeyframe)
				poseStack = {}

			elseif currentKeyframe then
				local tokens = {}

				for token in line:gmatch("%S+") do
					table.insert(tokens, token)
				end

				if #tokens >= 3 then
					local rotationText = tokens[#tokens]
					local positionText = tokens[#tokens - 1]

					local nameParts = {}

					for index = 1, #tokens - 2 do
						table.insert(nameParts, tokens[index])
					end

					local poseName = table.concat(nameParts, " ")
					local cframe = textToCFrame(positionText, rotationText)

					if cframe then
						local pose = {
							name = poseName,
							cframe = cframe,
							children = {},
						}

						if depth == 0 then
							table.insert(currentKeyframe.poses, pose)
							poseStack[0] = pose
						else
							local parent = poseStack[depth - 1]

							if parent then
								table.insert(parent.children, pose)
							end

							poseStack[depth] = pose
						end
					end
				end
			end
		end
	end

	table.sort(data.keyframes, function(a, b)
		return a.time < b.time
	end)

	if #data.keyframes > 0 then
		data.duration = math.max(
			data.duration,
			data.keyframes[#data.keyframes].time
		)
	end

	return data
end

local function writePose(pose, indent, lines)
	local cf = pose.cframe

	table.insert(lines, indent .. '<Item class="Pose" referent="RBX' .. tostring(math.random(100000, 999999)) .. '">')
	table.insert(lines, indent .. "\t<Properties>")
	table.insert(lines, indent .. '\t\t<CoordinateFrame name="CFrame">')
	table.insert(lines, indent .. "\t\t\t<X>" .. cf.x .. "</X>")
	table.insert(lines, indent .. "\t\t\t<Y>" .. cf.y .. "</Y>")
	table.insert(lines, indent .. "\t\t\t<Z>" .. cf.z .. "</Z>")
	table.insert(lines, indent .. "\t\t\t<R00>" .. cf.r00 .. "</R00>")
	table.insert(lines, indent .. "\t\t\t<R01>" .. cf.r01 .. "</R01>")
	table.insert(lines, indent .. "\t\t\t<R02>" .. cf.r02 .. "</R02>")
	table.insert(lines, indent .. "\t\t\t<R10>" .. cf.r10 .. "</R10>")
	table.insert(lines, indent .. "\t\t\t<R11>" .. cf.r11 .. "</R11>")
	table.insert(lines, indent .. "\t\t\t<R12>" .. cf.r12 .. "</R12>")
	table.insert(lines, indent .. "\t\t\t<R20>" .. cf.r20 .. "</R20>")
	table.insert(lines, indent .. "\t\t\t<R21>" .. cf.r21 .. "</R21>")
	table.insert(lines, indent .. "\t\t\t<R22>" .. cf.r22 .. "</R22>")
	table.insert(lines, indent .. "\t\t</CoordinateFrame>")
	table.insert(lines, indent .. '\t\t<token name="EasingDirection">0</token>')
	table.insert(lines, indent .. '\t\t<token name="EasingStyle">0</token>')
	table.insert(lines, indent .. '\t\t<string name="Name">' .. escapeXML(pose.name) .. "</string>")
	table.insert(lines, indent .. '\t\t<float name="Weight">1</float>')
	table.insert(lines, indent .. "\t</Properties>")
	table.insert(lines, indent .. "</Item>")

	for _, child in ipairs(pose.children) do
		writePose(child, indent, lines)
	end
end

function MizaToRbxmx.convert(mizaText)
	local data = parseMiza(mizaText)

	local lines = {
		'<?xml version="1.0" encoding="utf-8"?>',
		'<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
		'\t<Item class="KeyframeSequence" referent="RBX100000">',
		"\t\t<Properties>",
		'\t\t\t<bool name="Loop">' .. tostring(data.loop) .. "</bool>",
		'\t\t\t<string name="Name">' .. escapeXML(data.name) .. "</string>",
		'\t\t\t<token name="Priority">' .. tostring(PRIORITY_MAP[data.priority] or 1) .. "</token>",
		"\t\t</Properties>",
	}

	for _, keyframe in ipairs(data.keyframes) do
		table.insert(lines, '\t\t<Item class="Keyframe" referent="RBX' .. tostring(math.random(100000, 999999)) .. '">')
		table.insert(lines, "\t\t\t<Properties>")
		table.insert(lines, '\t\t\t\t<string name="Name">Keyframe</string>')
		table.insert(lines, '\t\t\t\t<double name="Time">' .. keyframe.time .. "</double>")
		table.insert(lines, "\t\t\t</Properties>")

		for _, pose in ipairs(keyframe.poses) do
			writePose(pose, "\t\t\t", lines)
		end

		table.insert(lines, "\t\t</Item>")
	end

	table.insert(lines, "\t</Item>")
	table.insert(lines, "</roblox>")

	return table.concat(lines, "\n")
end

return MizaToRbxmx
