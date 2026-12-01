const input = document.getElementById("mizaInput");
const output = document.getElementById("output");
const convertButton = document.getElementById("convertButton");
const downloadButton = document.getElementById("downloadButton");

let convertedXML = "";

function escapeXML(text) {
	return text
		.replaceAll("&", "&amp;")
		.replaceAll("<", "&lt;")
		.replaceAll(">", "&gt;")
		.replaceAll('"', "&quot;")
		.replaceAll("'", "&apos;");
}

function parseMiza(text) {
	text = text.replaceAll("\r\n", "\n").replaceAll("\r", "\n");

	const data = {
		name: "MIZA Animation",
		loop: false,
		priority: "Movement",
		duration: 1,
		keyframes: [],
	};

	let currentKeyframe = null;
	let poseStack = {};

	const lines = text.split("\n");

	for (const rawLine of lines) {
		const line = rawLine.trim();

		if (!line) continue;

		const indentCount = rawLine.length - rawLine.trimStart().length;
		const depth = Math.floor(indentCount / 2);

		const firstWord = line.split(/\s+/)[0];

		if (firstWord === "MIZA") {
			data.version = line.replace(/^MIZA\s+/, "") || "v2";
		} else if (firstWord === "NAME") {
			data.name = line.slice(5).trim();
		} else if (firstWord === "LOOP") {
			data.loop = line.slice(5).trim() === "true";
		} else if (firstWord === "PRIORITY") {
			data.priority = line.slice(10).trim();
		} else if (firstWord === "DURATION") {
			data.duration = parseFloat(line.slice(10).trim()) || 1;
		} else if (firstWord === "K") {
			const time = parseFloat(line.slice(2).trim()) || 0;

			currentKeyframe = {
				time,
				poses: [],
			};

			data.keyframes.push(currentKeyframe);
			poseStack = {};
		} else if (currentKeyframe) {
			const tokens = line.split(/\s+/);

			if (tokens.length < 3) continue;

			const rotationText = tokens[tokens.length - 1];
			const positionText = tokens[tokens.length - 2];
			const poseName = tokens.slice(0, -2).join(" ");

			const position = positionText.split(",").map(Number);
			const rotation = rotationText.split(",").map(Number);

			if (position.length !== 3 || rotation.length !== 9) continue;

			const pose = {
				name: poseName,
				cframe: {
					x: position[0],
					y: position[1],
					z: position[2],
					r00: rotation[0],
					r01: rotation[1],
					r02: rotation[2],
					r10: rotation[3],
					r11: rotation[4],
					r12: rotation[5],
					r20: rotation[6],
					r21: rotation[7],
					r22: rotation[8],
				},
				children: [],
			};

			if (depth === 0) {
				currentKeyframe.poses.push(pose);
				poseStack[0] = pose;
			} else {
				const parent = poseStack[depth - 1];

				if (parent) {
					parent.children.push(pose);
				}

				poseStack[depth] = pose;
			}
		}
	}

	data.keyframes.sort((a, b) => a.time - b.time);

	if (data.keyframes.length > 0) {
		data.duration = Math.max(
			data.duration,
			data.keyframes[data.keyframes.length - 1].time
		);
	}

	return data;
}

function cframeToXML(cframe, indent) {
	return `
${indent}<CoordinateFrame name="CFrame">
${indent}  <X>${cframe.x}</X>
${indent}  <Y>${cframe.y}</Y>
${indent}  <Z>${cframe.z}</Z>
${indent}  <R00>${cframe.r00}</R00>
${indent}  <R01>${cframe.r01}</R01>
${indent}  <R02>${cframe.r02}</R02>
${indent}  <R10>${cframe.r10}</R10>
${indent}  <R11>${cframe.r11}</R11>
${indent}  <R12>${cframe.r12}</R12>
${indent}  <R20>${cframe.r20}</R20>
${indent}  <R21>${cframe.r21}</R21>
${indent}  <R22>${cframe.r22}</R22>
${indent}</CoordinateFrame>`;
}

function poseToXML(pose, indent, lines) {
	lines.push(`${indent}<Item class="Pose" referent="RBX${Math.random().toString(36).slice(2, 10)}">`);
	lines.push(`${indent}  <Properties>`);
	lines.push(cframeToXML(pose.cframe, `${indent}    `));
	lines.push(`${indent}    <token name="EasingDirection">0</token>`);
	lines.push(`${indent}    <token name="EasingStyle">0</token>`);
	lines.push(`${indent}    <string name="Name">${escapeXML(pose.name)}</string>`);
	lines.push(`${indent}    <float name="Weight">1</float>`);
	lines.push(`${indent}  </Properties>`);
	lines.push(`${indent}</Item>`);

	for (const child of pose.children) {
		poseToXML(child, indent, lines);
	}
}

function convertToRbxmx(mizaText) {
	const data = parseMiza(mizaText);

	const priorityMap = {
		Idle: 0,
		Movement: 1,
		Action: 2,
		Action2: 3,
		Action3: 4,
		Action4: 5,
		Core: 1000,
	};

	const lines = [
		'<?xml version="1.0" encoding="utf-8"?>',
		'<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
		'\t<Item class="KeyframeSequence" referent="RBX100000">',
		"\t\t<Properties>",
		`\t\t\t<bool name="Loop">${data.loop}</bool>`,
		`\t\t\t<string name="Name">${escapeXML(data.name)}</string>`,
		`\t\t\t<token name="Priority">${priorityMap[data.priority] ?? 1}</token>`,
		"\t\t</Properties>",
	];

	for (const keyframe of data.keyframes) {
		lines.push(`\t\t<Item class="Keyframe" referent="RBX${Math.random().toString(36).slice(2, 10)}">`);
		lines.push("\t\t\t<Properties>");
		lines.push('\t\t\t\t<string name="Name">Keyframe</string>');
		lines.push(`\t\t\t\t<double name="Time">${keyframe.time}</double>`);
		lines.push("\t\t\t</Properties>");

		for (const pose of keyframe.poses) {
			poseToXML(pose, "\t\t\t", lines);
		}

		lines.push("\t\t</Item>");
	}

	lines.push("\t</Item>");
	lines.push("</roblox>");

	return lines.join("\n");
}

convertButton.addEventListener("click", () => {
	try {
		convertedXML = convertToRbxmx(input.value);
		output.textContent = convertedXML;
		downloadButton.disabled = false;
	} catch (error) {
		output.textContent = "Convert failed:\n" + error.message;
		downloadButton.disabled = true;
	}
});

downloadButton.addEventListener("click", () => {
	const blob = new Blob([convertedXML], { type: "application/xml" });
	const url = URL.createObjectURL(blob);

	const link = document.createElement("a");
	link.href = url;
	link.download = "MizaAnimation.rbxmx";
	link.click();

	URL.revokeObjectURL(url);
});
