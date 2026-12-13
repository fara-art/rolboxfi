local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local LocalizationService = game:GetService("LocalizationService")
local SoundService = game:GetService("SoundService")
local ContextActionService = game:GetService("ContextActionService")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Stars = require(Shared.Stars)
local Mutations = require(Shared.Mutations)
local Constellations = require(Shared.Constellations)
local Items = require(Shared.Items)
local Evolution = require(Shared.Evolution)
local Odds = require(Shared.Odds)
local Sky = require(Shared.Sky)
local Format = require(Shared.Format)
local Lang = require(Shared.Lang)
local Pets = require(Shared.Pets)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RollFn = Remotes:WaitForChild("Roll")
local ActionEv = Remotes:WaitForChild("Action")
local StateEv = Remotes:WaitForChild("State")
local AnnounceEv = Remotes:WaitForChild("Announce")
local PickerEv = Remotes:WaitForChild("OpenPicker")
local OpenWindowEv = Remotes:WaitForChild("OpenWindow")
local GlobalRareEv = Remotes:WaitForChild("GlobalRare")
local CrateEv = Remotes:WaitForChild("CrateResult")
local RareChatEv = Remotes:WaitForChild("RareChat")
local TradeEv = Remotes:WaitForChild("Trade")

local state = nil
local selected: string? = nil
local pickerCell: string? = nil
local rolling = false
local autoRoll = false
local lastResult: { string }? = nil

local autoLang = if string.sub(LocalizationService.RobloxLocaleId, 1, 2) == "ru" then "ru" else "en"
local lang = autoLang
local function t(key: string, ...): string
	return Lang.t(lang, key, ...)
end

---------------------------------------------------------------- Theme: bright sky
local WHITE = Color3.fromRGB(255, 255, 255)
local PANEL = Color3.fromRGB(250, 252, 255)
local PANEL_2 = Color3.fromRGB(233, 243, 255)
local LINE = Color3.fromRGB(190, 216, 245)
local TEXT = Color3.fromRGB(34, 52, 88)
local MUTED = Color3.fromRGB(108, 130, 166)
local BLUE = Color3.fromRGB(70, 158, 255)
local MINT = Color3.fromRGB(56, 196, 146)
local GOLD = Color3.fromRGB(255, 186, 60)
local RED = Color3.fromRGB(240, 102, 102)
local LILAC = Color3.fromRGB(150, 110, 255)
local GREY = Color3.fromRGB(170, 184, 205)
local INK = Color3.fromRGB(26, 28, 48)

local TITLE = Font.new("rbxasset://fonts/families/FredokaOne.json")
local BODY = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold)
local BODY_SEMI = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.SemiBold)

---------------------------------------------------------------- UI helpers
local function make(className: string, props, children)
	local inst = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end

local function corner(radius: number?)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

local function stroke(color: Color3?, thickness: number?)
	return make("UIStroke", { Color = color or LINE, Thickness = thickness or 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function pad(px: number)
	return make("UIPadding", {
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px),
	})
end

local function text(props)
	local max = props.Max or 20
	props.Max = nil
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.TextColor3 = props.TextColor3 or TEXT
	props.FontFace = props.FontFace or BODY
	props.TextScaled = true
	return make("TextLabel", props, { make("UITextSizeConstraint", { MaxTextSize = max }) })
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- Localized static labels: re-applied when the language changes
local bound = {}
local function bind(inst: TextLabel | TextButton, key: string)
	table.insert(bound, { inst = inst, key = key })
	inst.Text = t(key)
	return inst
end

-- Uploaded UI icon (Config.UiIcons) or nil when not configured
local function uiIcon(key: string, props)
	local id = Config.UiIcons[key]
	if (not id or id == "") and Config.UiIconFallback[key] then
		id = Config.UiIcons[Config.UiIconFallback[key]] -- new art not uploaded yet: use the older icon
	end
	if not id or id == "" then
		return nil
	end
	props.BackgroundTransparency = 1
	props.Image = if string.find(id, "://") then id else "rbxassetid://" .. id
	return make("ImageLabel", props, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
end

-- Chunky cartoon button: thick ink outline, white text with ink stroke, optional icon on the left
local function btn(color: Color3, props, onClick, iconKey: string?)
	local max = props.Max or 18
	props.Max = nil
	props.BackgroundColor3 = color
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextStrokeColor3 = INK
	props.TextStrokeTransparency = if props.TextColor3 == WHITE then 0 else 1
	props.FontFace = props.FontFace or TITLE
	props.TextScaled = true
	props.AutoButtonColor = true
	local padding = pad(6)
	local b = make("TextButton", props, {
		corner(12),
		stroke(INK, 3),
		padding,
		make("UITextSizeConstraint", { MaxTextSize = max }),
		make("UIGradient", { Color = ColorSequence.new(WHITE, Color3.fromRGB(200, 212, 232)), Rotation = 90 }),
	})
	if iconKey then
		local icon = uiIcon(iconKey, {
			Size = UDim2.new(1.35, 0, 1.35, 0), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -2, 0.5, 0),
			ZIndex = (props.ZIndex or 1) + 1, Parent = b,
		})
		if icon then
			padding.PaddingLeft = UDim.new(0.3, 0)
		end
	end
	-- juice: grow on hover, squish on press
	local scale = make("UIScale", { Parent = b })
	local function to(value: number)
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = value }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.06)
	end)
	b.MouseLeave:Connect(function()
		to(1)
	end)
	b.MouseButton1Down:Connect(function()
		to(0.92)
	end)
	b.MouseButton1Up:Connect(function()
		to(1.06)
	end)
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

-- Square icon-only button. If the image is missing or still in moderation, shows a short caption instead.
local function iconButton(iconKey: string, captionKey: string, color: Color3, props, onClick)
	props.Text = ""
	props.Max = props.Max or 14
	local b = btn(color, props, onClick)
	make("UIAspectRatioConstraint", { AspectRatio = 1, Parent = b })
	local icon = uiIcon(iconKey, {
		Size = UDim2.new(1.2, 0, 1.2, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
		ZIndex = (props.ZIndex or 1) + 1, Parent = b,
	})
	local function caption()
		bind(b, captionKey)
		if icon then
			icon.Visible = false
		end
	end
	if not icon then
		caption()
	else
		task.delay(6, function()
			if not icon.IsLoaded then
				caption()
			end
		end)
	end
	return b
end

-- red "!" bubble in a button's corner
local function badge(target: GuiObject)
	return make("TextLabel", {
		Size = UDim2.new(0, 24, 0, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 0, 2),
		BackgroundColor3 = RED, Text = "!", TextScaled = true, FontFace = TITLE, TextColor3 = WHITE,
		TextStrokeColor3 = INK, TextStrokeTransparency = 0, Visible = false, ZIndex = (target.ZIndex or 1) + 5, Parent = target,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(INK, 2.5) })
end

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Star icon: uploaded image if configured, otherwise a drawn glowing disc
local function starIcon(star, mutation, props)
	local holder = make("Frame", props, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	holder.BackgroundTransparency = 1
	local id = Config.StarIcons[star.id]
	do
		local disc = make("Frame", {
			Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), BackgroundColor3 = WHITE, ZIndex = holder.ZIndex, Parent = holder,
		}, {
			make("UICorner", { CornerRadius = UDim.new(1, 0) }),
			make("UIGradient", { Color = ColorSequence.new(star.color:Lerp(WHITE, 0.6), star.color), Rotation = 45 }),
			stroke(shade(star.color, 0.25), 2),
		})
		local _ = disc
	end
	if id and id ~= "" then
		-- the photo covers the disc once it has loaded
		make("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = holder.ZIndex,
			Image = if string.find(id, "://") then id else "rbxassetid://" .. id, Parent = holder,
		})
	end
	if mutation and mutation.id ~= "normal" then
		make("Frame", {
			Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = holder.ZIndex, Parent = holder,
		}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(mutation.color, 3) })
	end
	return holder
end

---------------------------------------------------------------- Root
local gui = make("ScreenGui", {
	Name = "SkyHaven",
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
-- HUD pieces that get scaled down / moved on small (phone) screens, see layoutHud at the end
local hud = {}
hud.policy = require(Shared.ClientUi)
function hud.reduceMotion(): boolean
	return game:GetService("GuiService").ReducedMotionEnabled or (state and state.settings and state.settings.reduceMotion == true) == true
end
local function panelFrame(props)
	props.BackgroundColor3 = props.BackgroundColor3 or PANEL
	props.BackgroundTransparency = props.BackgroundTransparency or 0.04
	return make("Frame", props, { corner(16), stroke(INK, 3), pad(10) })
end

-- Original vector-style badges, made of Roblox GUI primitives (no external image IDs).
do
	local palette = {
		income = { Color3.fromRGB(255, 224, 107), Color3.fromRGB(223, 130, 37) },
		coins = { Color3.fromRGB(255, 224, 107), Color3.fromRGB(223, 130, 37) },
		luck = { Color3.fromRGB(138, 255, 191), Color3.fromRGB(29, 171, 126) },
		upgrades = { Color3.fromRGB(138, 255, 191), Color3.fromRGB(29, 171, 126) },
		bolt = { Color3.fromRGB(154, 241, 255), Color3.fromRGB(54, 114, 232) },
		dice2 = { Color3.fromRGB(255, 173, 235), Color3.fromRGB(145, 71, 215) },
		build = { Color3.fromRGB(255, 218, 112), Color3.fromRGB(229, 114, 43) },
		rebirth = { Color3.fromRGB(190, 163, 255), Color3.fromRGB(95, 57, 214) },
		pets = { Color3.fromRGB(255, 173, 212), Color3.fromRGB(217, 72, 131) },
	}

	function hud.statBadge(key, props)
		local asset = hud.policy.upgradeAsset(Config.UpgradeIconAssets[key])
		if asset then
			props.Image = asset
			props.ScaleType = Enum.ScaleType.Fit
			props.BackgroundTransparency = 1
			return make("ImageLabel", props, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
		end
		local native = uiIcon(key, props)
		if native then
			return native
		end
		local colors = palette[key]
		if not colors then
			return nil
		end
		local z = props.ZIndex or 1
		props.BackgroundColor3 = Color3.fromRGB(31, 33, 65)
		local root = make("Frame", props, {
			make("UIAspectRatioConstraint", { AspectRatio = 1 }),
			make("UICorner", { CornerRadius = UDim.new(0.28, 0) }),
			stroke(colors[1], 1.5),
			make("UIGradient", { Color = ColorSequence.new(WHITE, colors[2]), Rotation = 42 }),
		})
		local function shape(x, y, w, h, color, angle, radius, outline)
			local part = make("Frame", {
				Size = UDim2.fromScale(w, h), Position = UDim2.fromScale(x, y), AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = angle or 0, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z + 1, Parent = root,
			}, { make("UICorner", { CornerRadius = UDim.new(radius or 0.18, 0) }) })
			if outline then
				stroke(INK, 1.35).Parent = part
			end
			return part
		end
		local bright, deep = colors[1], colors[2]
		if key == "luck" then
			shape(0.48, 0.51, 0.46, 0.46, deep, 45, 0.19, true)
			shape(0.44, 0.44, 0.29, 0.29, bright, 45)
			shape(0.76, 0.25, 0.16, 0.16, WHITE, 45)
			shape(0.71, 0.72, 0.09, 0.09, bright, 45)
		elseif key == "upgrades" then
			for i = 1, 2 do
				local y = 0.41 + 0.23 * (i - 1)
				local color = if i == 1 then bright else deep
				shape(0.40, y, 0.33, 0.14, color, -42, 0.2, true)
				shape(0.60, y, 0.33, 0.14, color, 42, 0.2, true)
			end
		elseif key == "rebirth" then
			local ring = shape(0.5, 0.5, 0.66, 0.33, bright, -32, 1)
			ring.BackgroundTransparency = 1
			stroke(bright, 2).Parent = ring
			shape(0.49, 0.49, 0.34, 0.34, deep, 0, 1, true)
			shape(0.42, 0.43, 0.15, 0.11, bright, -25, 1)
			shape(0.77, 0.29, 0.10, 0.10, WHITE, 45)
		elseif key == "bolt" then
			shape(0.53, 0.42, 0.26, 0.48, deep, 33, 0.15, true)
			shape(0.48, 0.61, 0.22, 0.43, bright, 33, 0.15, true)
			shape(0.52, 0.50, 0.36, 0.14, bright, 0)
			shape(0.73, 0.25, 0.12, 0.12, WHITE, 45)
		elseif key == "dice2" then
			shape(0.37, 0.43, 0.43, 0.43, deep, -16, 0.16, true)
			shape(0.60, 0.57, 0.43, 0.43, bright, 14, 0.16, true)
			for _, xy in { {0.50, 0.45}, {0.60, 0.57}, {0.70, 0.69} } do
				shape(xy[1], xy[2], 0.08, 0.08, INK, 0, 1)
			end
		elseif key == "build" then
			for i = 1, 3 do
				local y = 0.73 - (i - 1) * 0.21
				shape(0.5, y, 0.76 - i * 0.11, 0.19, if i % 2 == 0 then deep else bright, 0, 0.12, true)
			end
			shape(0.5, 0.24, 0.14, 0.14, WHITE, 45)
		elseif key == "pets" then
			shape(0.5, 0.62, 0.39, 0.30, bright, 0, 1, true)
			for i = 1, 3 do
				shape(0.22 + 0.19 * i, if i == 2 then 0.32 else 0.38, 0.13, 0.17, bright, 0, 1)
			end
		else
			for i = 1, 3 do
				shape(0.42, 0.75 - (i - 1) * 0.15, 0.48, 0.22, if i == 3 then bright else deep, 0, 1, true)
			end
			shape(0.72, 0.34, 0.16, 0.16, WHITE, 45)
			shape(0.82, 0.51, 0.08, 0.08, bright, 45)
		end
		return root
	end
end

---------------------------------------------------------------- Header
local readout, cashValue, incomeValue, luckValue, rollsValue, rebirthValue, luckyBar, luckyFill, luckyText, showerBanner, showToast
do
	local header = panelFrame({ Size = UDim2.new(0, 380, 0, 58), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Parent = gui })
	hud.header = header
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.01, 0), Parent = header })
	readout = function(key: string, color: Color3, iconKey: string?, fallbackIcon: string?)
		local box = make("Frame", { Size = UDim2.new(0.32, 0, 1, 0), BackgroundTransparency = 1, Parent = header })
		bind(text({ Size = UDim2.new(1, 0, 0.36, 0), TextColor3 = MUTED, FontFace = BODY, Max = 12, Parent = box }), key)
		-- icon + number as one centered group
		local line = make("Frame", { Size = UDim2.new(1, 0, 0.64, 0), Position = UDim2.new(0, 0, 0.36, 0), BackgroundTransparency = 1, Parent = box })
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = line,
		})
		-- Bold, consistent icon just before the value
		if iconKey then
			local _ = hud.statBadge(iconKey, { Size = UDim2.new(0, 26, 0, 26), LayoutOrder = 1, Parent = line })
				or (fallbackIcon and uiIcon(fallbackIcon, { Size = UDim2.new(0, 28, 0, 28), LayoutOrder = 3, Parent = line }))
		end
		return make("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = 2,
			Text = "0", TextColor3 = color, TextStrokeColor3 = INK, TextStrokeTransparency = 0.4, FontFace = TITLE, TextSize = 24, Parent = line,
		})
	end
	cashValue = readout("cash", Color3.fromRGB(230, 150, 20), "coins", "cash")
	local headerCashBox = cashValue.Parent.Parent
	incomeValue = readout("perSec", MINT, "income")
	luckValue = readout("luck", BLUE, "luck")
	rollsValue = readout("rolls", LILAC, "rolls")
	local headerRollsBox = rollsValue.Parent.Parent
	-- bottom-left corner: rolls and cash, big and chunky
	local cornerHud = make("Frame", { Size = UDim2.new(0, 360, 0, 120), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10), BackgroundTransparency = 1, Parent = gui })
	hud.corner = cornerHud
	local function hudLine(y: number, iconKey: string, color: Color3)
		local icon = uiIcon(iconKey, { Size = UDim2.new(0, 54, 0, 54), Position = UDim2.new(0, 0, 0, y), Parent = cornerHud })
		local label = make("TextLabel", {
			Size = UDim2.new(1, -64, 0, 54), Position = UDim2.new(0, if icon then 62 else 0, 0, y), BackgroundTransparency = 1, Text = "0",
			FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic), TextScaled = true,
			TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Parent = cornerHud,
		}, { make("UITextSizeConstraint", { MaxTextSize = 46 }), make("UIStroke", { Color = INK, Thickness = 3.5 }) })
		return label
	end
	rollsValue = hudLine(0, "rolls", WHITE)
	cashValue = hudLine(60, "coins", Color3.fromRGB(110, 255, 90))
	headerCashBox:Destroy()
	headerRollsBox:Destroy()
	rebirthValue = readout("rebirths", TEXT, "rebirth")

	-- Lucky roll charge (shared with server, including Lucky Hunter)
	luckyBar = make("Frame", { Size = UDim2.new(0, 300, 0, 26), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), BackgroundColor3 = Color3.fromRGB(60, 66, 90), Parent = gui }, { corner(13), stroke(INK, 2.5) })
	luckyFill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = MINT, BorderSizePixel = 0, Parent = luckyBar }, { corner(13) })
	luckyText = text({ Size = UDim2.new(1, 0, 1, 0), Text = "", FontFace = TITLE, TextColor3 = WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 16, ZIndex = 2, Parent = luckyBar })

	showerBanner = text({ Size = UDim2.new(0.4, 0, 0, 22), Position = UDim2.new(0.3, 0, 0, 102), Text = "", TextColor3 = BLUE, FontFace = TITLE, TextStrokeColor3 = WHITE, TextStrokeTransparency = 0, Max = 18, Parent = gui })
	local announce = text({
		Size = UDim2.new(0.6, 0, 0, 30), Position = UDim2.new(0.2, 0, 0, 126), Text = "", TextTransparency = 1,
		TextStrokeColor3 = WHITE, TextStrokeTransparency = 1, FontFace = TITLE, Max = 22, ZIndex = 50, Parent = gui,
	})
	local announceTween = nil
	showToast = function(message: string, color: Color3?)
		if announceTween then
			announceTween:Cancel()
		end
		announce.Text = message
		announce.TextColor3 = if color then shade(color, 0.2) else TEXT
		announce.TextTransparency = 0
		announce.TextStrokeTransparency = 0
		announceTween = TweenService:Create(announce, TweenInfo.new(1.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 3.5), {
			TextTransparency = 1, TextStrokeTransparency = 1,
		})
		announceTween:Play()
	end
end

---------------------------------------------------------------- Language toggle (top-left)
local setLang
local render
local settingsButton
do
	local langFrame = panelFrame({ Size = UDim2.new(0, 112, 0, 44), Position = UDim2.new(0, 16, 0, 64), Visible = false, Parent = gui }) -- language lives in the settings now
	local enButton, ruButton

	setLang = function(newLang: string)
		lang = newLang
		for _, entry in bound do
			entry.inst.Text = t(entry.key)
		end
		enButton.BackgroundColor3 = if lang == "en" then BLUE else PANEL_2
		enButton.TextColor3 = if lang == "en" then WHITE else MUTED
		ruButton.BackgroundColor3 = if lang == "ru" then BLUE else PANEL_2
		ruButton.TextColor3 = if lang == "ru" then WHITE else MUTED
		if render then
			render(true) -- new language: every open window redraws
		end
	end
	enButton = btn(BLUE, { Size = UDim2.new(0.48, 0, 1, 0), Text = "EN", Max = 16, Parent = langFrame }, function()
		ActionEv:FireServer("SetLang", "en")
		setLang("en")
	end)
	ruButton = btn(PANEL_2, { Size = UDim2.new(0.48, 0, 1, 0), Position = UDim2.new(0.52, 0, 0, 0), Text = "RU", Max = 16, Parent = langFrame }, function()
		ActionEv:FireServer("SetLang", "ru")
		setLang("ru")
	end)

	-- created after windows exist
end

---------------------------------------------------------------- Telescope (left)
local telescope = panelFrame({ Size = UDim2.new(0, 330, 0, 240), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Parent = gui }) -- roll panel at the bottom centre
bind(text({ Size = UDim2.new(1, 0, 0.08, 0), TextColor3 = BLUE, FontFace = TITLE, Max = 14, TextXAlignment = Enum.TextXAlignment.Left, Parent = telescope }), "telescope")
local resultName = bind(text({ Size = UDim2.new(1, 0, 0.16, 0), Position = UDim2.new(0, 0, 0.1, 0), FontFace = TITLE, Max = 24, Parent = telescope }), "rollHint")
local resultChance = text({ Size = UDim2.new(1, 0, 0.08, 0), Position = UDim2.new(0, 0, 0.26, 0), Text = "", TextColor3 = MUTED, Max = 15, Parent = telescope })
local rollButton, autoButton
local rollsLine = text({ Size = UDim2.new(1, 0, 0.08, 0), Position = UDim2.new(0, 0, 0.92, 0), Text = "", TextColor3 = MUTED, FontFace = BODY_SEMI, Max = 14, Parent = telescope })

---------------------------------------------------------------- Windows
local windows, window, catalogueW, skyW, upgradesW, indexW, bookW, oddsW, pickerW, forgeW, holeW, elevatorW, shopW, giftW, tradeW, playersW, tradeReqW, dailyW, codesW, lastCrate, crateInZone, dailyInZone, elevatorInfo, rewardsW, settingsW, sellBar, sellInfo, renderers, isOpen, onWindowOpened, open
do
	windows = {}
	window = function(titleKey: string, group: string, props)
		props.Visible = false
		props.ZIndex = 20
		props.Parent = gui
		local frame = panelFrame(props)
		-- chunky game-style board: dark slate frame, light inside, big title sitting on top
		frame.BackgroundColor3 = Color3.fromRGB(70, 78, 108)
		frame.BackgroundTransparency = 0
		local edge = frame:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Thickness = 4
		end
		local titleLabel = bind(text({
			Size = UDim2.new(1, -80, 0, 50), Position = UDim2.new(0, 4, 0, -62), FontFace = TITLE, TextColor3 = WHITE,
			TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 44, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26, Parent = frame,
		}), titleKey)
		make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = titleLabel })
		local close = btn(RED, { Size = UDim2.fromOffset(58, 58), Position = UDim2.new(1, -36, 0, -50), Text = "X", Max = 34, ZIndex = 27, Parent = frame }, function()
			frame.Visible = false
		end)
		local body = make("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, -8), Position = UDim2.new(0, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(214, 222, 238), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 21,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = INK, Parent = frame,
		}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }), make("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }), corner(10), stroke(INK, 2) })
		local w = { frame = frame, body = body, group = group, title = titleLabel, close = close, scale = make("UIScale", { Parent = frame }) }
		table.insert(windows, w)
		return w
	end

	local CENTER = { Size = UDim2.new(0.42, 0, 0.66, 0), Position = UDim2.new(0.29, 0, 0.16, 0) }
	local function centerProps()
		return { Size = CENTER.Size, Position = CENTER.Position }
	end

	catalogueW = window("catalogue", "side", { Size = UDim2.new(0.25, 0, 0.66, 0), Position = UDim2.new(1, -104, 0.16, 0), AnchorPoint = Vector2.new(1, 0) })
	skyW = window("mySky", "center", centerProps())
	upgradesW = window("upgrades", "center", { Size = UDim2.new(0.63, 0, 0.76, 0), Position = UDim2.new(0.185, 0, 0.12, 0) })
	indexW = window("indexTitle", "center", centerProps())
	bookW = window("bookTitle", "center", centerProps())
	oddsW = window("oddsTitle", "center", centerProps())
	pickerW = window("pickTitle", "center", centerProps())
	forgeW = window("forgeTitle", "center", centerProps())
	holeW = window("holeTitle", "center", centerProps())
	elevatorW = window("elevatorTitle", "center", { Size = UDim2.new(0.26, 0, 0.5, 0), Position = UDim2.new(0.37, 0, 0.22, 0) })
	shopW = window("shop", "center", { Size = UDim2.new(0.66, 0, 0.72, 0), Position = UDim2.new(0.17, 0, 0.15, 0) })
	giftW = window("giftTo", "center", { Size = UDim2.new(0.3, 0, 0.5, 0), Position = UDim2.new(0.35, 0, 0.25, 0) })
	tradeW = window("tradeTitle", "center", { Size = UDim2.new(0.76, 0, 0.82, 0), Position = UDim2.new(0.12, 0, 0.09, 0) })
	playersW = window("tradePlayers", "center", { Size = UDim2.new(0.3, 0, 0.5, 0), Position = UDim2.new(0.35, 0, 0.25, 0) })
	tradeReqW = window("tradeTitle", "center", { Size = UDim2.new(0.36, 0, 0.28, 0), Position = UDim2.new(0.32, 0, 0.3, 0) })
	local crateW = window("crateGot", "center", { Size = UDim2.new(0.4, 0, 0.5, 0), Position = UDim2.new(0.3, 0, 0.24, 0) })
	dailyW = window("dailyTitle", "center", { Size = UDim2.new(0.66, 0, 0.5, 0), Position = UDim2.new(0.17, 0, 0.22, 0) })
	codesW = window("codes", "center", { Size = UDim2.new(0.34, 0, 0.32, 0), Position = UDim2.new(0.33, 0, 0.3, 0) })
	lastCrate = {}
	crateInZone = false
	dailyInZone = false
	elevatorInfo = { plot = 0, floor = 1, floors = 1 }
	rewardsW = window("rewardsTitle", "center", { Size = UDim2.new(0.72, 0, 0.6, 0), Position = UDim2.new(0.14, 0, 0.18, 0) })
	settingsW = window("settings", "center", { Size = UDim2.new(0.38, 0, 0.56, 0), Position = UDim2.new(0.31, 0, 0.18, 0) })

	-- a big picture next to each window title (when the icon is uploaded)
	for _, pair in { { forgeW, "forge" }, { holeW, "blackhole" }, { upgradesW, "upgrades" }, { indexW, "index" }, { rewardsW, "rewards" }, { oddsW, "odds" }, { shopW, "shop" }, { settingsW, "settings" }, { catalogueW, "backpack" }, { tradeW, "trade" } } do
		local w, key = pair[1], pair[2]
		w.titleIcon = hud.statBadge(key, { Size = UDim2.new(0, 72, 0, 72), Position = UDim2.new(0, -18, 0, -86), Rotation = -8, ZIndex = 27, Parent = w.frame })
		if w.titleIcon then
			w.title.Position = UDim2.new(0, 60, 0, -62)
			w.title.Size = UDim2.new(1, -136, 0, 50)
		end
	end

	-- catalogue: list + sell bar at the bottom
	catalogueW.body.Size = UDim2.new(1, 0, 1, -90)
	catalogueW.frame.BackgroundColor3 = Color3.fromRGB(196, 138, 74)
	catalogueW.body.BackgroundColor3 = Color3.fromRGB(74, 52, 40)
	sellBar = make("Frame", { Size = UDim2.new(1, 0, 0, 52), Position = UDim2.new(0, 0, 1, -52), BackgroundTransparency = 1, ZIndex = 21, Visible = false, Parent = catalogueW.frame })
	sellInfo = text({ Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 1, -80), Text = "", TextColor3 = MUTED, FontFace = BODY_SEMI, Max = 14, ZIndex = 21, Parent = catalogueW.frame })

	renderers = {}
	isOpen = function(w): boolean
		return w.frame.Visible
	end
	onWindowOpened = nil -- set by build mode: opening any window leaves build mode
	open = function(w, force: boolean?)
		local willShow = force or not w.frame.Visible
		if willShow then
			for _, other in windows do
				other.frame.Visible = false
			end
			if onWindowOpened then
				onWindowOpened()
			end
		end
		w.frame.Visible = willShow
		if willShow and w.group == "side" and not hud.phone and not hud.reduceMotion() then
			local target = w.frame.Position
			w.frame.Position = target + UDim2.new(0, 520, 0, 0)
			TweenService:Create(w.frame, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = target }):Play()
		elseif willShow and not hud.phone and not hud.reduceMotion() then
			local fit = w.fit or 1 -- smaller on phones (see layoutHud)
			w.scale.Scale = 0.85 * fit
			TweenService:Create(w.scale, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = fit }):Play()
		end
		if willShow and renderers[w] then
			local ok, err = pcall(renderers[w])
			if not ok then
				warn("[UI] window failed to render: " .. tostring(err))
			end
		end
	end
end

---------------------------------------------------------------- Tutorial card (first visit only, closable)
local tutorialCard, tutorialTitle, tutorialText, tutorialStep, tutorialClosed, TUTORIAL_STEPS
local tutorialNext
do
	tutorialCard = panelFrame({ Size = UDim2.fromOffset(350, 168), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 104, 0.42, 0), Visible = false, ZIndex = 40, Parent = gui })
	tutorialTitle = text({ Size = UDim2.new(1, -40, 0, 24), Text = "", FontFace = TITLE, TextColor3 = BLUE, TextXAlignment = Enum.TextXAlignment.Left, Max = 18, ZIndex = 41, Parent = tutorialCard })
	tutorialText = text({ Size = UDim2.new(1, 0, 0, 62), Position = UDim2.new(0, 0, 0, 28), Text = "", FontFace = BODY, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Max = 17, ZIndex = 41, Parent = tutorialCard })
	-- button, created below
	tutorialStep = 1
	tutorialClosed = false
	TUTORIAL_STEPS = 5
	local function finishTutorial()
		tutorialClosed = true
		tutorialCard.Visible = false
		ActionEv:FireServer("TutorialDone")
	end
	hud.tutorialClose = btn(RED, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -4), Text = "X", Max = 18, ZIndex = 42, Parent = tutorialCard }, finishTutorial)
	tutorialNext = btn(MINT, { Size = UDim2.fromOffset(130, 36), AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Text = "", Max = 16, ZIndex = 42, Parent = tutorialCard }, function()
		if tutorialStep >= TUTORIAL_STEPS then
			finishTutorial()
		else
			tutorialStep += 1
		end
	end)
end

---------------------------------------------------------------- Row helpers
local function row(parent: Instance, order: number, height: number, color: Color3?)
	return make("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = color or PANEL_2, LayoutOrder = order, ZIndex = 21, Parent = parent }, { corner(12), stroke(LINE, 1) })
end

local function sortedInventory(filter: ((string) -> boolean)?): { string }
	local keys = {}
	if not state then
		return keys
	end
	for key in state.inventory do
		if Items.parse(key) and (not filter or filter(key)) then
			table.insert(keys, key)
		end
	end
	table.sort(keys, function(a, b)
		return Items.rank(a) > Items.rank(b)
	end)
	return keys
end

-- shimmering rainbow text: every UIGradient tagged "RainbowFx" gets the moving rainbow
task.spawn(function()
	while true do
		local phase = (os.clock() * 0.25) % 1
		local points = {}
		for i = 0, 6 do
			table.insert(points, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((phase + i / 6 * 0.6) % 1, 0.75, 1)))
		end
		local sequence = ColorSequence.new(points)
		for _, gradient in CollectionService:GetTagged("RainbowFx") do
			gradient.Color = sequence
		end
		task.wait(0.05)
	end
end)

-- one inventory row: icon, bold name, subtext, count. Returns the row (a TextButton).
local function itemRow(parent: Instance, order: number, key: string, subText: string, highlighted: boolean?)
	local star, mutation = Items.parse(key)
	local r = make("TextButton", {
		Size = UDim2.new(1, 0, 0, 58), LayoutOrder = order, Text = "", AutoButtonColor = true, ZIndex = 21,
		BackgroundColor3 = if highlighted then Color3.fromRGB(220, 236, 255) else WHITE, Parent = parent,
	}, { corner(12), stroke(if highlighted then BLUE else LINE, if highlighted then 2.5 else 1.5) })
	starIcon(star, mutation, { Size = UDim2.new(0, 46, 0, 46), Position = UDim2.new(0, 6, 0, 6), ZIndex = 22, Parent = r })
	-- name, then the shimmering odds right after it (left side, never under the buttons)
	local head = make("Frame", { Size = UDim2.new(1, -120, 0, 26), Position = UDim2.new(0, 58, 0, 6), BackgroundTransparency = 1, ZIndex = 22, Parent = r }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	make("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1, BackgroundTransparency = 1, Text = Lang.item(lang, key), FontFace = TITLE, TextSize = 19, TextColor3 = TEXT, ZIndex = 22, Parent = head })
	local odds = make("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, BackgroundTransparency = 1, Text = t("oneIn", Format.number(Items.chance(key))), FontFace = TITLE, TextSize = 18, TextColor3 = WHITE, ZIndex = 22, Parent = head })
	make("UIStroke", { Color = INK, Thickness = 1.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = odds })
	CollectionService:AddTag(make("UIGradient", { Parent = odds }), "RainbowFx")
	text({ Size = UDim2.new(1, -120, 0, 18), Position = UDim2.new(0, 58, 0, 33), Text = subText, FontFace = BODY_SEMI, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, Max = 14, ZIndex = 22, Parent = r })
	text({ Size = UDim2.new(0, 56, 1, 0), Position = UDim2.new(1, -60, 0, 0), Text = "x" .. (state.inventory[key] or 0), FontFace = TITLE, TextColor3 = if mutation.id ~= "normal" then shade(mutation.color, 0.2) else BLUE, Max = 20, ZIndex = 22, Parent = r })
	return r
end

local function itemSubText(key: string): string
	local onPlot = 0
	if state then
		for _, cell in state.grid do
			if cell.id == key then
				onPlot += 1
			end
		end
	end
	return t("perSecShort", Format.number(Items.income(key)))
		.. "  ·  " .. t("sellsFor", Format.number(Items.income(key) * Config.SellMultiplier))
		.. (if onPlot > 0 then "  ·  " .. t("onPlot", onPlot) else "")
end

---------------------------------------------------------------- Catalogue
do
	local sell1Button, sellAllButton, petButton
	local petPicked: number? = nil -- pet slot whose info card is shown
	renderers[catalogueW] = function()
		local body = catalogueW.body
		clear(body)
		if selected and not state.inventory[selected] then
			selected = nil
		end
		-- equipped pets: tap one to take it back
		local pets = state.pets or {}
		local slots = Pets.slots(state)
		local petLuck, petSpeed = Pets.totals(pets)
		if petPicked and not pets[petPicked] then
			petPicked = nil
		end
		local panel = make("Frame", { Size = UDim2.new(1, 0, 0, if petPicked then 150 else 104), LayoutOrder = 0, BackgroundColor3 = Color3.fromRGB(44, 34, 80), ZIndex = 21, Parent = body }, { corner(12), stroke(INK, 2.5) })
		local head = text({ Size = UDim2.new(1, -16, 0, 26), Position = UDim2.new(0, 8, 0, 4), Text = t("petsTitle", #pets, slots, math.floor(petLuck * 100 + 0.5), math.floor(petSpeed * 100 + 0.5)), FontFace = TITLE, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Max = 17, ZIndex = 22, Parent = panel })
		make("UIStroke", { Color = INK, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = head })
		local row = make("Frame", { Size = UDim2.new(1, -16, 0, 62), Position = UDim2.new(0, 8, 0, 34), BackgroundTransparency = 1, ZIndex = 22, Parent = panel })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		for slot = 1, slots do
			local key = pets[slot]
			local cell = make("TextButton", { Size = UDim2.new(0, 60, 0, 60), LayoutOrder = slot, Text = if key then "" else "+", FontFace = TITLE, TextSize = 28, TextColor3 = Color3.fromRGB(150, 140, 200), BackgroundColor3 = Color3.fromRGB(70, 58, 120), AutoButtonColor = true, ZIndex = 23, Parent = row }, {
				corner(30), stroke(if key then GOLD else Color3.fromRGB(110, 100, 170), 2.5),
			})
			if key then
				local star, mutation = Items.parse(key)
				if star then
					starIcon(star, mutation, { Size = UDim2.new(0.86, 0, 0.86, 0), Position = UDim2.new(0.07, 0, 0.07, 0), ZIndex = 24, Parent = cell })
				end
				if petPicked == slot then
					stroke(Color3.fromRGB(120, 255, 150), 4).Parent = cell
				end
				cell.Activated:Connect(function()
					petPicked = if petPicked == slot then nil else slot
					renderers[catalogueW]()
				end)
			end
		end
		if petPicked then
			local key = pets[petPicked]
			local info = text({ Size = UDim2.new(1, -150, 0, 36), Position = UDim2.new(0, 8, 0, 104), Text = Lang.item(lang, key) .. "   " .. t("petInfo", math.floor(Pets.luck(key) * 100 + 0.5), math.floor(Pets.speed(key) * 100 + 0.5)), FontFace = TITLE, TextColor3 = Color3.fromRGB(255, 225, 120), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Max = 15, ZIndex = 22, Parent = panel })
			make("UIStroke", { Color = INK, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = info })
			local slotToRemove = petPicked
			btn(RED, { Size = UDim2.new(0, 130, 0, 36), Position = UDim2.new(1, -138, 0, 104), Text = t("petUnequip"), Max = 18, ZIndex = 23, Parent = panel }, function()
				petPicked = nil
				ActionEv:FireServer("PetUnequip", slotToRemove)
			end)
		end
		if #pets == 0 then
			text({ Size = UDim2.new(1, -16, 0, 20), Position = UDim2.new(0, 8, 1, -22), Text = t("petsHint"), TextColor3 = Color3.fromRGB(190, 180, 230), FontFace = BODY_SEMI, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Max = 12, ZIndex = 22, Parent = panel })
		end

		local keys = sortedInventory()
		if #keys == 0 then
			text({ Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1, Text = t("emptyCatalogue"), TextColor3 = MUTED, Max = 16, ZIndex = 21, Parent = body })
		end
		for order, key in keys do
			itemRow(body, order, key, itemSubText(key), selected == key).Activated:Connect(function()
				selected = if selected == key then nil else key
				renderers[catalogueW]()
			end)
		end
		sellBar.Visible = selected ~= nil
		sellInfo.Text = if selected then Lang.item(lang, selected) else ""
		sell1Button.Text = t("sell1")
		sellAllButton.Text = t("sellAll")
		petButton.Text = t("petEquip")
	end
	petButton = btn(Color3.fromRGB(150, 90, 255), { Size = UDim2.new(0.32, 0, 1, 0), Position = UDim2.new(0.68, 0, 0, 0), Text = "", ZIndex = 22, Parent = sellBar }, function()
		if selected then
			ActionEv:FireServer("PetEquip", selected)
		end
	end)
	sell1Button = btn(GOLD, { Size = UDim2.new(0.32, 0, 1, 0), Text = "", ZIndex = 22, Parent = sellBar }, function()
		if selected then
			ActionEv:FireServer("Sell", selected, 1)
		end
	end)
	sellAllButton = btn(RED, { Size = UDim2.new(0.32, 0, 1, 0), Position = UDim2.new(0.34, 0, 0, 0), Text = "", ZIndex = 22, Parent = sellBar }, function()
		if selected and state then
			ActionEv:FireServer("Sell", selected, state.inventory[selected] or 0)
		end
	end)
end

---------------------------------------------------------------- My Sky (overview of the plot)
renderers[skyW] = function()
	local body = skyW.body
	clear(body)
	if not state.hasPlot then
		text({ Size = UDim2.new(1, 0, 0, 50), Text = t("skyNoPlot"), TextColor3 = MUTED, TextWrapped = true, Max = 18, ZIndex = 21, Parent = body })
		return
	end
	text({ Size = UDim2.new(1, 0, 0, 24), Text = t("skyHint"), TextColor3 = MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 15, LayoutOrder = 1, ZIndex = 21, Parent = body })
	local holder = make("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 21, Parent = body })
	local grid = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(150, 210, 140), ZIndex = 21, Parent = holder }, {
		corner(14), stroke(Color3.fromRGB(120, 180, 110), 2), pad(8), make("UIAspectRatioConstraint", { AspectRatio = 1 }),
	})
	-- square that fits the window width
	holder.Size = UDim2.new(1, 0, 0, math.max(200, body.AbsoluteSize.X - 16))
	local size = state.gridSize
	make("UIGridLayout", { CellSize = UDim2.new(1 / size, -6, 1 / size, -6), CellPadding = UDim2.new(0, 6, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local inGroup = {}
	for _, group in state.groups do
		for _, key in group.cells do
			inGroup[key] = group
		end
	end
	for y = 1, size do
		for x = 1, size do
			local key = Sky.key(x, y)
			local cell = state.grid[key]
			local cellFrame = make("Frame", { LayoutOrder = y * 100 + x, BackgroundColor3 = WHITE, BackgroundTransparency = 0.25, ZIndex = 22, Parent = grid }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
			local group = inGroup[key]
			if group then
				stroke(if group.pure then BLUE else GOLD, 3).Parent = cellFrame
			end
			local star, mutation = Items.parse(cell and cell.id)
			if star then
				starIcon(star, mutation, { Size = UDim2.new(0.8, 0, 0.8, 0), Position = UDim2.new(0.1, 0, 0.05, 0), ZIndex = 23, Parent = cellFrame })
				local level = Evolution.level(cell.age or 0)
				text({ Size = UDim2.new(0.6, 0, 0.26, 0), Position = UDim2.new(0.2, 0, 0.74, 0), Text = "Lv" .. level, FontFace = TITLE, TextColor3 = TEXT, Max = 13, ZIndex = 24, Parent = cellFrame })
			end
		end
	end
end

---------------------------------------------------------------- Picker (from a pedestal)
renderers[pickerW] = function()
	local body = pickerW.body
	clear(body)
	local keys = sortedInventory()
	if #keys == 0 then
		text({ Size = UDim2.new(1, 0, 0, 40), Text = t("pickEmpty"), TextColor3 = MUTED, Max = 16, ZIndex = 21, Parent = body })
	end
	for order, key in keys do
		itemRow(body, order, key, itemSubText(key)).Activated:Connect(function()
			if pickerCell then
				ActionEv:FireServer("Place", pickerCell, key)
			end
			pickerW.frame.Visible = false
		end)
	end
end

---------------------------------------------------------------- Upgrades: a sticky, two-tab workshop panel
do
	local upgradesTab = "cash"
	local frame, body = upgradesW.frame, upgradesW.body
	local STONE = Color3.fromRGB(25, 21, 48)
	local SURFACE = Color3.fromRGB(44, 37, 76)
	local PALE = Color3.fromRGB(205, 196, 232)
	local VIOLET = Color3.fromRGB(190, 149, 255)
	local CASH = Color3.fromRGB(123, 245, 166)
	local accents = { luck = CASH, bolt = Color3.fromRGB(118, 209, 255), dice2 = Color3.fromRGB(237, 153, 252),
		build = Color3.fromRGB(255, 201, 88), coins = GOLD, pets = Color3.fromRGB(255, 144, 191) }
	local views = {}
	local currentGrid, currentGridLayout, balanceLabel
	frame.BackgroundColor3 = Color3.fromRGB(49, 39, 85)
	frame:FindFirstChildOfClass("UIStroke").Color = Color3.fromRGB(13, 9, 29)
	body.BackgroundColor3 = STONE
	body.ScrollBarImageColor3 = VIOLET
	body.ScrollBarThickness = 4
	make("Frame", { Size = UDim2.new(1, -24, 0, 3), Position = UDim2.fromOffset(12, 4), BorderSizePixel = 0,
		BackgroundColor3 = WHITE, ZIndex = 22, Parent = frame }, { corner(3),
		make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(85, 66, 165), Color3.fromRGB(117, 230, 220)) }) })

	local nav = make("Frame", { BackgroundTransparency = 1, ZIndex = 24, Parent = frame })
	local tabs = {}
	for i, data in { { "cash", "upCashMode", "coins", CASH }, { "rebirth", "upTabRebirth", "rebirth", VIOLET } } do
		local tab = make("TextButton", { Size = UDim2.new(0.5, -4, 1, 0), Position = UDim2.new((i - 1) * 0.5, 8 * (i - 1), 0, 0),
			AutoButtonColor = false, Text = "", BackgroundColor3 = SURFACE, ZIndex = 25, Parent = nav },
			{ corner(13), stroke(INK, 2) })
		hud.statBadge(data[3], { Size = UDim2.fromOffset(29, 29), AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0), ZIndex = 26, Parent = tab })
		local title = text({ Size = UDim2.new(1, -50, 1, 0), Position = UDim2.fromOffset(42, 0),
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, FontFace = TITLE, Max = 19, ZIndex = 26, Parent = tab })
		tab.Activated:Connect(function()
			if state and upgradesTab ~= data[1] then
				upgradesTab = data[1]
				body.CanvasPosition = Vector2.zero
				renderers[upgradesW]()
			end
		end)
		tabs[data[1]] = { tab = tab, title = title, color = data[4], key = data[2] }
	end

	local function label(parent, value, color, size, pos, max, align)
		return text({ Size = size, Position = pos, Text = value, FontFace = TITLE, TextColor3 = color, TextWrapped = true,
			TextXAlignment = align or Enum.TextXAlignment.Center, Max = max, ZIndex = 24, Parent = parent })
	end

	-- Update price states in place. Cash drips do not reset scroll position or replace live buttons.
	function hud.refreshUpgradeBalance()
		if not state or not frame.Visible then
			return
		end
		local funds = if upgradesTab == "cash" then state.cash or 0 else state.rebirthTokens or 0
		if balanceLabel then
			balanceLabel.Text = if upgradesTab == "cash" then t("upBalance", Format.number(funds)) else t("rebirthTokens", funds)
		end
		for _, v in views do
			local status, fraction = hud.policy.upgradeAvailability(funds, v.cost, v.maxed)
			v.fill.Size = UDim2.fromScale(fraction, 1)
			v.status.Text = t(if status == "ready" then "upReady" elseif status == "locked" then "upLocked" else "upMax")
			v.status.TextColor3 = if status == "ready" then CASH elseif status == "locked" then PALE else VIOLET
			if status ~= v.lastStatus then
				local enabled = status == "ready"
				v.buy.BackgroundColor3 = if enabled then Color3.fromRGB(44, 154, 107) else Color3.fromRGB(75, 66, 108)
				v.buy.Interactable = enabled
				if v.max then
					v.max.Interactable = enabled
					v.max.BackgroundColor3 = if enabled then Color3.fromRGB(193, 122, 34) else Color3.fromRGB(75, 66, 108)
				end
				v.lastStatus = status
			end
		end
	end

	local function buttonsHeight()
		return hud.policy.tapSide(50, upgradesW.fit or 1)
	end

	local function layoutGrid()
		if not currentGrid or not currentGrid.Parent then
			return
		end
		local cols = hud.policy.upgradeColumns(body.AbsoluteSize.X)
		local cardHeight = 141 + buttonsHeight()
		local rows = math.max(1, math.ceil(#views / cols))
		currentGrid.Size = UDim2.new(1, -4, 0, rows * cardHeight + (rows - 1) * 11)
		currentGridLayout.FillDirectionMaxCells = cols
		currentGridLayout.CellSize = UDim2.new(1 / cols, if cols == 1 then 0 else -6, 0, cardHeight)
		for _, v in views do
			v.buy.Size = UDim2.new(if v.max then 0.68 else 1, if v.max then -15 else -20, 0, buttonsHeight())
			if v.max then
				v.max.Size = UDim2.new(0.32, -11, 0, buttonsHeight())
			end
		end
	end

	function hud.layoutUpgrades()
		local hit = buttonsHeight()
		local top = math.max(62, hit + 14)
		upgradesW.close.AnchorPoint = Vector2.new(1, 0)
		upgradesW.close.Position = UDim2.new(1, -9, 0, 9)
		upgradesW.close.Size = UDim2.fromOffset(hit, hit)
		upgradesW.title.Position = UDim2.fromOffset(58, 9)
		upgradesW.title.Size = UDim2.new(1, -hit - 70, 0, hit)
		if upgradesW.titleIcon then
			upgradesW.titleIcon.Visible = true
			upgradesW.titleIcon.Position = UDim2.fromOffset(10, 13)
			upgradesW.titleIcon.Size = UDim2.fromOffset(41, 41)
			upgradesW.titleIcon.Rotation = 0
		end
		nav.Size = UDim2.new(1, -20, 0, hit)
		nav.Position = UDim2.fromOffset(10, top)
		body.Position = UDim2.fromOffset(0, top + hit + 9)
		body.Size = UDim2.new(1, 0, 1, -top - hit - 15)
		layoutGrid()
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutGrid)

	local function card(order, title, icon, level, cap, now, nextValue, cost, action, arg)
		local maxed = level >= cap
		local accent = accents[icon] or VIOLET
		local panel = make("Frame", { LayoutOrder = order, BackgroundColor3 = WHITE, ZIndex = 22, Parent = currentGrid }, {
			corner(15), stroke(accent:Lerp(INK, 0.54), 2),
			make("UIGradient", { Color = ColorSequence.new(SURFACE:Lerp(accent, 0.19), STONE), Rotation = 93 }),
		})
		make("Frame", { Size = UDim2.new(1, -26, 0, 2), Position = UDim2.fromOffset(13, 4), BackgroundColor3 = accent,
			BackgroundTransparency = 0.31, BorderSizePixel = 0, ZIndex = 23, Parent = panel }, { corner(3) })
		hud.statBadge(icon, { Size = UDim2.fromOffset(51, 51), Position = UDim2.fromOffset(10, 11), ZIndex = 24, Parent = panel })
		label(panel, title, WHITE, UDim2.new(1, -80, 0, 30), UDim2.fromOffset(70, 12), 21, Enum.TextXAlignment.Left)
		label(panel, t("upLevel", level) .. (if cap < math.huge then " / " .. cap else ""), PALE,
			UDim2.new(1, -80, 0, 19), UDim2.fromOffset(70, 40), 14, Enum.TextXAlignment.Left)

		local compare = make("Frame", { Size = UDim2.new(1, -20, 0, 39), Position = UDim2.fromOffset(10, 68), ZIndex = 23,
			BackgroundColor3 = Color3.fromRGB(21, 17, 41), Parent = panel }, { corner(10) })
		label(compare, now, if maxed then accent else PALE, UDim2.new(if maxed then 1 else 0.42, 0, 1, 0),
			UDim2.fromScale(0, 0), 21)
		if not maxed then
			label(compare, "→", WHITE, UDim2.fromScale(0.16, 1), UDim2.fromScale(0.42, 0), 18)
			label(compare, nextValue, accent, UDim2.fromScale(0.42, 1), UDim2.fromScale(0.58, 0), 21)
		end
		local statusText = label(panel, "", PALE, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 108), 13, Enum.TextXAlignment.Left)
		local track = make("Frame", { Size = UDim2.new(1, -20, 0, 4), Position = UDim2.fromOffset(10, 128),
			BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 23, Parent = panel }, { corner(3) })
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = accent, BorderSizePixel = 0,
			ZIndex = 24, Parent = track }, { corner(3) })

		local isCash = action ~= "BuyRebirthUp"
		local function canBuy()
			local funds = if isCash then state and state.cash else state and state.rebirthTokens
			return hud.policy.upgradeAvailability(funds or 0, cost, maxed) == "ready"
		end
		local buy = btn(GREY, { Position = UDim2.new(0, 10, 1, -5), AnchorPoint = Vector2.new(0, 1),
			Text = if maxed then t("upMax") elseif isCash then "$" .. Format.number(cost) else t("tokensCost", cost),
			ZIndex = 24, Max = 20, Parent = panel }, function()
			if canBuy() then
				ActionEv:FireServer(action, arg)
			end
		end)
		local maxButton
		if isCash and not maxed then
			maxButton = btn(GREY, { Position = UDim2.new(0.68, 0, 1, -5), AnchorPoint = Vector2.new(0, 1),
				Text = t("upMaxBtn"), ZIndex = 24, Max = 18, Parent = panel }, function()
				if canBuy() then
					ActionEv:FireServer("BuyMax", action)
				end
			end)
		end
		table.insert(views, { buy = buy, max = maxButton, status = statusText, fill = fill, cost = cost, maxed = maxed })
	end

	local function cashCards()
		local luck, speed, multi, floors = state.luckLevel, state.rollSpeedLevel, state.multiRollLevel, state.floors or 1
		local function x(l)
			return "×" .. tostring(1 + l * Config.LuckPerLevel)
		end
		local function seconds(l)
			return tostring(math.floor(Config.RollCooldown(l) * 100 + 0.5) / 100) .. t("upSeconds")
		end
		card(1, t("upLuck"), "luck", luck, Config.MaxLuckLevel, x(luck), x(luck + 1), Config.LuckCost(luck), "BuyLuck")
		card(2, t("upSpeed"), "bolt", speed, Config.MaxRollSpeedLevel, seconds(speed), seconds(speed + 1), Config.RollSpeedCost(speed), "BuySpeed")
		card(3, t("upMulti"), "dice2", multi, Config.MaxMultiRollLevel, "×" .. (1 + multi), "×" .. (2 + multi), Config.MultiRollCost(multi), "BuyMulti")
		card(4, t("upFloor"), "build", floors, Config.MaxFloors, tostring(floors), tostring(floors + 1), Config.FloorCost(floors + 1), "BuyFloor")
	end

	local function rebirthCards()
		for order, upgrade in Config.RebirthUpgrades do
			local level = Config.RebirthUp(state, upgrade.id)
			local function val(l)
				return if upgrade.id == "multi" or upgrade.id == "pets" then "+" .. l
					else "×" .. tostring(math.floor((1 + upgrade.per * l) * 100 + 0.5) / 100)
			end
			card(order, t("rup_" .. upgrade.id), upgrade.icon, level, upgrade.max, val(level), val(level + 1),
				Config.RebirthUpCost(level), "BuyRebirthUp", upgrade.id)
		end
	end

	renderers[upgradesW] = function()
		clear(body)
		table.clear(views)
		for id, v in tabs do
			local active = upgradesTab == id
			v.tab.BackgroundColor3 = if active then v.color:Lerp(INK, 0.71) else SURFACE
			v.tab:FindFirstChildOfClass("UIStroke").Color = if active then v.color else INK
			v.title.TextColor3 = if active then v.color else PALE
			v.title.Text = t(v.key)
		end
		local holding = make("Frame", { Size = UDim2.new(1, -4, 0, 42), LayoutOrder = 0, BackgroundColor3 = SURFACE,
			ZIndex = 22, Parent = body }, { corner(11), stroke(INK, 2) })
		hud.statBadge(if upgradesTab == "cash" then "coins" else "rebirth", { Size = UDim2.fromOffset(29, 29),
			Position = UDim2.fromOffset(7, 6), ZIndex = 23, Parent = holding })
		balanceLabel = label(holding, "", WHITE, UDim2.new(1, -52, 1, 0), UDim2.fromOffset(44, 0), 18, Enum.TextXAlignment.Left)
		currentGrid = make("Frame", { Size = UDim2.new(1, -4, 0, 0), LayoutOrder = 1,
			BackgroundTransparency = 1, ZIndex = 21, Parent = body })
		currentGridLayout = make("UIGridLayout", { CellPadding = UDim2.fromOffset(10, 11),
			SortOrder = Enum.SortOrder.LayoutOrder, Parent = currentGrid })
		if upgradesTab == "cash" then
			cashCards()
		else
			rebirthCards()
		end
		hud.layoutUpgrades()
		hud.refreshUpgradeBalance()
	end
end

---------------------------------------------------------------- Star Index (+ roll rewards)
do
	local indexTier = 1
	renderers[indexW] = function()
		local body = indexW.body
		clear(body)
		local tabRows = math.ceil(#Config.IndexTiers / 5)
		local tabs = make("Frame", { Size = UDim2.new(1, 0, 0, tabRows * 40), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 21, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(0.2, -5, 0, 34), CellPadding = UDim2.new(0, 5, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabs })
		for number, tier in Config.IndexTiers do
			local label = t("oneIn", Format.number(Stars.List[tier.first].chance)) .. "–" .. Format.number(Stars.List[tier.last].chance)
			btn(if indexTier == number then BLUE else GREY, { LayoutOrder = number, Text = label, Max = 13, ZIndex = 22, Parent = tabs }, function()
				indexTier = number
				renderers[indexW]()
			end)
		end
		local tier = Config.IndexTiers[indexTier]
		local count = tier.last - tier.first + 1
		for order, mutation in Mutations.List do
			local found = 0
			for i = tier.first, tier.last do
				if state.index[Items.key(Stars.List[i].id, mutation.id)] then
					found += 1
				end
			end
			local complete = found == count
			local claimed = state.indexClaims[indexTier .. ":" .. mutation.id] == true
			local reward = tier.luck * (Config.IndexMutationMult[mutation.id] or 1)
			local rewardStar = Stars.List[math.min(tier.last + 1, #Stars.List)]
			local r = row(body, order, 64 + 52, WHITE)
			text({ Size = UDim2.new(0.6, 0, 0, 24), Position = UDim2.new(0, 10, 0, 6), Text = Lang.mutation(lang, mutation) .. "   " .. found .. "/" .. count, FontFace = TITLE, TextColor3 = if mutation.id == "normal" then TEXT else shade(mutation.color, 0.25), TextXAlignment = Enum.TextXAlignment.Left, Max = 18, ZIndex = 22, Parent = r })
			text({ Size = UDim2.new(0.6, 0, 0, 18), Position = UDim2.new(0, 10, 0, 30), Text = t("rowReward", reward, Lang.item(lang, Items.key(rewardStar.id, mutation.id))), FontFace = BODY_SEMI, TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, Max = 13, ZIndex = 22, Parent = r })
			btn(if claimed then GREY elseif complete then MINT else GREY, { Size = UDim2.new(0.34, 0, 0, 36), Position = UDim2.new(0.64, 0, 0, 8), ZIndex = 22, Max = 15, Text = if claimed then t("claimed") else t("claim"), Parent = r }, function()
				if complete and not claimed then
					ActionEv:FireServer("ClaimIndexRow", mutation.id, indexTier)
				end
			end)
			local strip = make("Frame", { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.new(0, 8, 0, 58), BackgroundTransparency = 1, ZIndex = 22, Parent = r })
			make("UIGridLayout", { CellSize = UDim2.new(1 / count, -4, 1, 0), CellPadding = UDim2.new(0, 4, 0, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = strip })
			for i = tier.first, tier.last do
				local star = Stars.List[i]
				if state.index[Items.key(star.id, mutation.id)] then
					starIcon(star, mutation, { LayoutOrder = i, ZIndex = 23, Parent = strip })
				else
					local unknown = make("Frame", { LayoutOrder = i, BackgroundTransparency = 1, ZIndex = 23, Parent = strip }, { make("UIAspectRatioConstraint", { AspectRatio = 1 }) })
					make("TextLabel", {
						Size = UDim2.new(0.8, 0, 0.8, 0), Position = UDim2.new(0.1, 0, 0.1, 0), BackgroundColor3 = PANEL_2, Text = "?", TextScaled = true,
						FontFace = TITLE, TextColor3 = GREY, ZIndex = 24, Parent = unknown,
					}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
				end
			end
		end
	end
end

---------------------------------------------------------------- Roll Rewards: original space Toybox skin, existing server actions
do
	local body = rewardsW.body
	local palette = {
		panel = Color3.fromRGB(28, 23, 58),
		ink = Color3.fromRGB(18, 15, 41),
		violet = Color3.fromRGB(111, 76, 182),
		mint = Color3.fromRGB(88, 244, 194),
		lavender = Color3.fromRGB(216, 208, 252),
	}
	body.BackgroundColor3 = palette.panel
	rewardsW.frame.BackgroundColor3 = palette.ink
	body.ScrollBarImageColor3 = palette.lavender
	body.ScrollBarThickness = 8
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 10)

	local function label(parent, value, x, y, w, h, color, max, wrap)
		return text({ Size = UDim2.fromScale(w, h), Position = UDim2.fromScale(x, y), Text = value, FontFace = TITLE,
			TextColor3 = color, TextStrokeColor3 = palette.ink, TextStrokeTransparency = 0.55,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = wrap == true, Max = max, ZIndex = parent.ZIndex + 1, Parent = parent })
	end

	local function iconFor(milestone, holder)
		local props = { Size = UDim2.fromScale(0.9, 0.9), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), ZIndex = 24, Parent = holder }
		if milestone.item then
			local star, mutation = Items.parse(milestone.item)
			if star then
				starIcon(star, mutation, props)
				return
			end
		end
		if not uiIcon(if milestone.cash then "coins_small" else "boost_luck", props) then
			props.Text = if milestone.cash then "$" else "+"
			props.TextColor3 = if milestone.cash then GOLD else palette.mint
			props.Max = 36
			props.FontFace = TITLE
			text(props)
		end
	end

	local function card(parent, order, color, accent)
		return make("Frame", { Size = UDim2.fromScale(1, 0), LayoutOrder = order, BackgroundColor3 = color,
			ZIndex = 22, Parent = parent }, { corner(14), stroke(accent, 3),
			make("UIGradient", { Color = ColorSequence.new(WHITE, Color3.fromRGB(154, 146, 207)), Rotation = 90 }) })
	end

	-- Resize the existing hitboxes rather than rebuilding the list during a rotation.
	hud.resizeRewards = function()
		local fit = rewardsW.fit or 1
		for _, child in body:GetChildren() do
			if child:IsA("Frame") and child:GetAttribute("RewardsRow") then
				child.Size = UDim2.new(1, 0, 0, math.ceil((if child.LayoutOrder == 0 then 100 else 86) / fit))
				local action = child:FindFirstChild("ClaimMilestone")
				if action then
					action.Size = UDim2.new(0.31, 0, 0, math.ceil(48 / fit))
				end
			end
		end
	end

	renderers[rewardsW] = function()
		clear(body)
		local rolls = state.rebirthRolls or state.totalRolls
		local readyCount, target, progress = hud.policy.milestoneSummary(Config.RollMilestones, state.milestones, rolls)
		local summary = card(body, 0, palette.violet, palette.lavender)
		summary:SetAttribute("RewardsRow", true)
		label(summary, t("rollsReq", Format.number(rolls)), 0.05, 0.1, 0.9, 0.27, WHITE, 42, false)
		local hint = if readyCount > 0 then t("rewardsReady", readyCount)
			elseif target then t("moreRolls", Format.number(target - rolls)) else t("allDone")
		label(summary, hint, 0.05, 0.39, 0.9, 0.27, palette.mint, 31, true)
		local rail = make("Frame", { Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.76),
			BackgroundColor3 = palette.ink, ZIndex = 23, Parent = summary }, { corner(99) })
		make("Frame", { Size = UDim2.fromScale(progress, 1), BackgroundColor3 = palette.mint,
			ZIndex = 24, Parent = rail }, { corner(99) })

		local firstReady = true
		for i, milestone in Config.RollMilestones do
			local status = hud.policy.milestoneStatus(milestone.rolls, state.milestones[tostring(i)] == true, rolls)
			local spotlight = status == "ready" and firstReady
			if spotlight then
				firstReady = false
			end
			local tile = card(body, i, Color3.fromRGB(67, 50, 106), if spotlight then palette.mint else palette.ink)
			tile:SetAttribute("RewardsRow", true)
			local holder = make("Frame", { Size = UDim2.fromScale(0.18, 0.76), Position = UDim2.fromScale(0.016, 0.12),
				BackgroundTransparency = 1, ZIndex = 23, Parent = tile })
			iconFor(milestone, holder)
			local name = if milestone.item then Lang.item(lang, milestone.item) .. " ×" .. tostring(milestone.count or 1)
				elseif milestone.cash then t("rewardCash", Format.number(milestone.cash)) else t("rewardLuck", tostring(milestone.luck))
			label(tile, name, 0.21, 0.08, 0.44, 0.51, WHITE, 35, true)
			label(tile, t("rollsReq", Format.number(milestone.rolls)), 0.21, 0.61, 0.44, 0.26, palette.lavender, 27, false)
			if status == "ready" then
				btn(if spotlight then Color3.fromRGB(31, 125, 102) else Color3.fromRGB(69, 84, 150), {
					Name = "ClaimMilestone", Size = UDim2.new(0.31, 0, 0, 48), Position = UDim2.fromScale(0.975, 0.5),
					AnchorPoint = Vector2.new(1, 0.5), ZIndex = 24, Max = 34, Text = t("claim"), Parent = tile,
				}, function()
					ActionEv:FireServer("ClaimMilestone", i)
				end)
			else
				label(tile, t(status), 0.67, 0.26, 0.31, 0.49, palette.lavender, 23, true)
			end
		end
		hud.resizeRewards()
	end
end

---------------------------------------------------------------- Constellation book
-- one floating tooltip for the constellation stars (hover on PC, tap on phones)
local setTip = text({ Size = UDim2.new(0, 220, 0, 40), Text = "", FontFace = TITLE, TextColor3 = WHITE, BackgroundColor3 = Color3.fromRGB(20, 18, 44), BackgroundTransparency = 0.1, Visible = false, Max = 16, ZIndex = 300, Parent = gui })
corner(8).Parent = setTip
stroke(Color3.fromRGB(255, 220, 90), 2).Parent = setTip
local function showSetTip(slot: GuiObject, star)
	setTip.Text = Lang.star(lang, star) .. "  " .. t("oneIn", Format.number(star.chance))
	setTip.Position = UDim2.new(0, slot.AbsolutePosition.X - gui.AbsolutePosition.X + slot.AbsoluteSize.X / 2 - 110, 0, slot.AbsolutePosition.Y - gui.AbsolutePosition.Y - 46)
	setTip.Visible = true
end
renderers[bookW] = function()
	setTip.Visible = false
	local body = bookW.body
	clear(body)
	body.BackgroundColor3 = Color3.fromRGB(26, 24, 60)
	local hint = text({ Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 0, Text = t("setsHint"), TextColor3 = Color3.fromRGB(200, 200, 240), FontFace = BODY_SEMI, TextWrapped = true, Max = 14, ZIndex = 21, Parent = body })
	hint.TextXAlignment = Enum.TextXAlignment.Left
	-- which stars stand in the museum right now
	local placed = {}
	for _, cell in (state and state.grid) or {} do
		local star = Items.parse(cell.id)
		if star then
			placed[star.id] = true
		end
	end
	local active = {}
	for _, id in (state and state.activeSets) or {} do
		active[id] = true
	end
	for order, set in Config.ConstellationSets do
		local on = active[set.id] == true
		local card = make("Frame", { Size = UDim2.new(1, -4, 0, 118), LayoutOrder = order, BackgroundColor3 = WHITE, ZIndex = 21, Parent = body }, {
			corner(14), stroke(if on then Color3.fromRGB(255, 220, 90) else INK, if on then 4 else 2.5),
			make("UIGradient", { Color = if on then ColorSequence.new(Color3.fromRGB(90, 70, 200), Color3.fromRGB(40, 30, 110)) else ColorSequence.new(Color3.fromRGB(60, 62, 96), Color3.fromRGB(34, 36, 60)), Rotation = 90 }),
		})
		local name = text({ Size = UDim2.new(0.6, 0, 0, 30), Position = UDim2.new(0, 12, 0, 6), Text = t("set_" .. set.id), FontFace = TITLE, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Max = 22, ZIndex = 22, Parent = card })
		make("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = name })
		local bonus = text({ Size = UDim2.new(0.42, -26, 0, 30), Position = UDim2.new(0.58, 0, 0, 6), Text = (if on then t("setActive") .. "  " else "") .. t("setBonus", math.floor(set.bonus * 100 + 0.5)), FontFace = TITLE, TextColor3 = if on then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(180, 180, 210), TextXAlignment = Enum.TextXAlignment.Right, Max = 18, ZIndex = 22, Parent = card })
		make("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = bonus })
		local strip = make("Frame", { Size = UDim2.new(1, -20, 0, 70), Position = UDim2.new(0, 10, 0, 40), BackgroundTransparency = 1, ZIndex = 22, Parent = card })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center, Parent = strip })
		for k, id in set.stars do
			local star = Stars.ById[id]
			if star then
				local have = placed[id] == true
				local slot = make("TextButton", { Size = UDim2.new(0, 64, 0, 64), LayoutOrder = k, Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(20, 18, 44), BackgroundTransparency = 0.2, ZIndex = 23, Parent = strip }, {
					make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(if have then Color3.fromRGB(120, 255, 150) else Color3.fromRGB(90, 90, 120), 2.5),
				})
				local icon = starIcon(star, nil, { Size = UDim2.new(0.84, 0, 0.84, 0), Position = UDim2.new(0.08, 0, 0.08, 0), ZIndex = 24, Parent = slot })
				slot.MouseEnter:Connect(function()
					showSetTip(slot, star)
				end)
				slot.MouseLeave:Connect(function()
					setTip.Visible = false
				end)
				slot.Activated:Connect(function()
					showSetTip(slot, star)
					task.delay(2, function()
						if setTip.Text == Lang.star(lang, star) .. "  " .. t("oneIn", Format.number(star.chance)) then
							setTip.Visible = false
						end
					end)
				end)
				if not have then
					for _, d in icon:GetDescendants() do
						if d:IsA("ImageLabel") then
							d.ImageTransparency = 0.6
						elseif d:IsA("Frame") then
							d.BackgroundTransparency = math.max(d.BackgroundTransparency, 0.6)
						end
					end
				else
					text({ Size = UDim2.new(0, 22, 0, 22), Position = UDim2.new(1, -18, 1, -20), Text = "✓", FontFace = Font.fromEnum(Enum.Font.SourceSansBold), TextColor3 = Color3.fromRGB(120, 255, 150), TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 22, ZIndex = 26, Parent = slot })
				end
			end
		end
	end
end

---------------------------------------------------------------- Odds
renderers[oddsW] = function()
	local body = oddsW.body
	clear(body)
	local luck = if state then state.luck else 1
	local season = if state then state.season else nil
	local odds = Odds.exact(luck, season)
	for i = 1, #Stars.List do
		local star = Stars.List[i]
		local r = row(body, i, 40, WHITE)
		starIcon(star, nil, { Size = UDim2.new(0, 32, 0, 32), Position = UDim2.new(0, 4, 0, 4), ZIndex = 22, Parent = r })
		text({ Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.new(0, 44, 0, 0), Text = Lang.star(lang, star), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 16, ZIndex = 22, Parent = r })
		text({ Size = UDim2.new(0.45, -10, 1, 0), Position = UDim2.new(0.55, 0, 0, 0), Text = t("oneIn", Format.number(if odds[star.id] > 0 then 1 / odds[star.id] else star.chance)), TextColor3 = MUTED, FontFace = BODY_SEMI, TextXAlignment = Enum.TextXAlignment.Right, Max = 14, ZIndex = 22, Parent = r })
	end
	-- seasonal stars (only this season)
	if season then
		local seasonName = t("season_" .. Stars.Seasons[season])
		text({ Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 90, Text = t("seasonLine", seasonName, Format.time(state.seasonLeft or 0)), TextColor3 = Color3.fromRGB(200, 90, 255), FontFace = TITLE, Max = 16, ZIndex = 21, Parent = body })
		local order = 90
		for _, star in Stars.Seasonal do
			if star.season == season then
				order += 1
				local r = row(body, order, 40, Color3.fromRGB(250, 240, 255))
				starIcon(star, nil, { Size = UDim2.new(0, 32, 0, 32), Position = UDim2.new(0, 4, 0, 4), ZIndex = 22, Parent = r })
				text({ Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.new(0, 44, 0, 0), Text = Lang.star(lang, star) .. "  [" .. t("seasonTag") .. "]", FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 16, ZIndex = 22, Parent = r })
				local chance = odds[star.id] or 0
				text({ Size = UDim2.new(0.45, -10, 1, 0), Position = UDim2.new(0.55, 0, 0, 0), Text = t("oneIn", Format.number(if chance > 0 then 1 / chance else star.chance)), TextColor3 = MUTED, FontFace = BODY_SEMI, TextXAlignment = Enum.TextXAlignment.Right, Max = 14, ZIndex = 22, Parent = r })
			end
		end
	end
	text({ Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 100, Text = t("mutations"), TextColor3 = BLUE, FontFace = TITLE, Max = 16, ZIndex = 21, Parent = body })
	text({ Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 101, Text = t("mutationsInfo"), TextColor3 = MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 14, ZIndex = 21, Parent = body })
	for i, mutation in Mutations.List do
		if mutation.copies then
			local r = row(body, 101 + i, 40, WHITE)
			text({ Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.new(0, 12, 0, 0), Text = Lang.mutation(lang, mutation), FontFace = TITLE, TextColor3 = shade(mutation.color, 0.25), TextXAlignment = Enum.TextXAlignment.Left, Max = 16, ZIndex = 22, Parent = r })
			text({ Size = UDim2.new(0.6, -10, 1, 0), Position = UDim2.new(0.4, 0, 0, 0), Text = t("upgradeTo", Lang.mutation(lang, mutation), mutation.chance, mutation.mult), TextColor3 = MUTED, FontFace = BODY_SEMI, TextXAlignment = Enum.TextXAlignment.Right, Max = 14, ZIndex = 22, Parent = r })
		end
	end
end

---------------------------------------------------------------- Forge (only at the forge table)
do
	local forgeTab = "forge"
	local fuseA: string? = nil
	local fuseB: string? = nil

	local function forgeList(body)
		text({ Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 1, Text = t("forgeHint", Config.ForgeAmount), TextColor3 = MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 15, ZIndex = 21, Parent = body })
		for order, key in sortedInventory() do
			local star, mutation = Items.parse(key)
			local special = star.hybrid or star.season -- fusion / seasonal stars sit outside the forge chain
			local nextStar = if special then nil else Stars.List[star.index + 1]
			local have = state.inventory[key]
			local sub = if nextStar
				then "→ " .. Lang.item(lang, Items.key(nextStar.id, mutation.id)) .. "   " .. t("forgeHave", math.min(have, Config.ForgeAmount), Config.ForgeAmount)
				elseif star.hybrid then t("forgeHybrid")
				elseif star.season then t("forgeSeasonal")
				else t("forgeMax")
			local r = itemRow(body, order + 1, key, sub)
			if nextStar then
				local ready = have >= Config.ForgeAmount
				btn(if ready then GOLD else GREY, { Size = UDim2.new(0, 110, 0, 40), Position = UDim2.new(1, -290, 0, 9), ZIndex = 23, Max = 13,
					Text = t("forgeBtn", Format.number(Config.ForgeCost(star, nextStar))), Parent = r }, function()
					ActionEv:FireServer("Forge", key)
				end)
			end
			local nextMutation = Mutations.List[mutation.index + 1]
			if nextMutation and not star.season and not star.hybrid then
				local upgraded = Items.key(star.id, nextMutation.id)
				local ready = have >= nextMutation.copies
				btn(if ready then shade(nextMutation.color, 0.15) else GREY, { Size = UDim2.new(0, 110, 0, 40), Position = UDim2.new(1, -174, 0, 9), ZIndex = 23, Max = 13,
					Text = t("upgradeBtn", Format.number(Config.UpgradeCost(star, nextStar, nextMutation))), Parent = r }, function()
					ActionEv:FireServer("UpgradeMutation", key)
				end)
			end
		end
	end

	-- FUSION: two different stars -> a hybrid (recipes are secret until someone finds them)
	local function fuseText(parent: Instance, value: string, props)
		props.Text = value
		props.FontFace = TITLE
		props.TextColor3 = props.TextColor3 or WHITE
		props.Parent = parent
		local label = text(props)
		make("UIStroke", { Color = INK, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
		return label
	end

	local function fusionPage(body)
		local hint = text({ Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1, Text = t("fuseHint"), TextColor3 = MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 15, ZIndex = 21, Parent = body })
		hint.TextXAlignment = Enum.TextXAlignment.Left
		local bench = make("Frame", { Size = UDim2.new(1, 0, 0, 110), LayoutOrder = 2, BackgroundColor3 = Color3.fromRGB(60, 40, 110), ZIndex = 21, Parent = body }, { corner(14), stroke(INK, 3) })
		local function slot(x: number, key: string?, which: string)
			local b = make("TextButton", { Size = UDim2.new(0, 86, 0, 86), Position = UDim2.new(0, x, 0, 12), Text = if key then "" else "?", FontFace = TITLE, TextSize = 40, TextColor3 = Color3.fromRGB(170, 150, 230), BackgroundColor3 = Color3.fromRGB(36, 24, 70), ZIndex = 22, Parent = bench }, {
				make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(if key then GOLD else Color3.fromRGB(110, 90, 170), 3),
			})
			local star, mutation = Items.parse(key)
			if star then
				starIcon(star, mutation, { Size = UDim2.new(0.86, 0, 0.86, 0), Position = UDim2.new(0.07, 0, 0.07, 0), ZIndex = 23, Parent = b })
			end
			b.Activated:Connect(function() -- tap a filled slot to empty it
				if which == "a" then
					fuseA = nil
				else
					fuseB = nil
				end
				renderers[forgeW]()
			end)
		end
		slot(14, fuseA, "a")
		fuseText(bench, "+", { Size = UDim2.new(0, 40, 0, 86), Position = UDim2.new(0, 104, 0, 12), Max = 44, ZIndex = 22 })
		slot(148, fuseB, "b")
		local a, b = Items.parse(fuseA), Items.parse(fuseB)
		local known = a and b and Stars.fusion(a.id, b.id)
		local found = known and state.fusions and state.fusions[known.id]
		fuseText(bench, "=", { Size = UDim2.new(0, 40, 0, 86), Position = UDim2.new(0, 238, 0, 12), Max = 44, ZIndex = 22 })
		local result = make("Frame", { Size = UDim2.new(0, 86, 0, 86), Position = UDim2.new(0, 282, 0, 12), BackgroundColor3 = Color3.fromRGB(36, 24, 70), ZIndex = 22, Parent = bench }, {
			make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(Color3.fromRGB(200, 120, 255), 3),
		})
		if found then
			starIcon(known, nil, { Size = UDim2.new(0.86, 0, 0.86, 0), Position = UDim2.new(0.07, 0, 0.07, 0), ZIndex = 23, Parent = result })
		else
			fuseText(result, "?", { Size = UDim2.new(1, 0, 1, 0), Max = 44, ZIndex = 23 })
		end
		btn(if a and b then Color3.fromRGB(170, 90, 255) else GREY, { Size = UDim2.new(1, -400, 0, 60), Position = UDim2.new(0, 386, 0, 25), ZIndex = 22, Max = 20,
			Text = if found then t("fuseBtnCost", Format.number(Config.FusionCost(known))) else t("fuseBtn"), Parent = bench }, function()
			if fuseA and fuseB then
				ActionEv:FireServer("Fuse", fuseA, fuseB)
			end
		end)
		-- recipes already found (by you)
		local foundList = {}
		for _, hybrid in Stars.Hybrids do
			if state.fusions and state.fusions[hybrid.id] then
				table.insert(foundList, Lang.star(lang, Stars.ById[hybrid.recipe[1]]) .. " + " .. Lang.star(lang, Stars.ById[hybrid.recipe[2]]) .. " = " .. Lang.star(lang, hybrid))
			end
		end
		text({ Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 3, Text = t("fuseFound", #foundList, #Stars.Hybrids), FontFace = TITLE, TextColor3 = Color3.fromRGB(170, 90, 255), Max = 17, ZIndex = 21, Parent = body })
		for i, line in foundList do
			text({ Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 3 + i, Text = line, FontFace = BODY_SEMI, TextColor3 = TEXT, Max = 14, ZIndex = 21, Parent = body })
		end
		-- your stars: tap to put into the first empty slot
		for order, key in sortedInventory() do
			itemRow(body, 100 + order, key, t("fusePick")).Activated:Connect(function()
				if not fuseA then
					fuseA = key
				elseif not fuseB and key ~= fuseA then
					fuseB = key
				else
					fuseB = key
				end
				renderers[forgeW]()
			end)
		end
	end

	renderers[forgeW] = function()
		local body = forgeW.body
		clear(body)
		if fuseA and not ((state.inventory[fuseA] or 0) > 0) then
			fuseA = nil
		end
		if fuseB and not ((state.inventory[fuseB] or 0) > 0) then
			fuseB = nil
		end
		local tabs = make("Frame", { Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 0, BackgroundTransparency = 1, ZIndex = 21, Parent = body })
		for i, tab in { { id = "forge", key = "forgeTab", color = GOLD }, { id = "fusion", key = "fusionTab", color = Color3.fromRGB(170, 90, 255) } } do
			local b = btn(if forgeTab == tab.id then tab.color else Color3.fromRGB(110, 118, 150), { Size = UDim2.new(0.5, -4, 1, 0), Position = UDim2.new((i - 1) * 0.5, if i == 2 then 4 else 0, 0, 0), Text = t(tab.key), Max = 20, ZIndex = 22, Parent = tabs }, function()
				forgeTab = tab.id
				renderers[forgeW]()
			end)
			uiIcon(if tab.id == "fusion" then "fusion" else "forge", { Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(0, 6, 0.5, -20), ZIndex = 24, Parent = b })
		end
		if forgeTab == "fusion" then
			fusionPage(body)
		else
			forgeList(body)
		end
	end
end

---------------------------------------------------------------- Black Hole (only at the altar)
renderers[holeW] = function()
	local body = holeW.body
	clear(body)
	local cost = Config.RebirthCost(state.rebirths)
	local progress = math.clamp(state.mass / cost, 0, 1)
	text({ Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, Text = t("mass", Format.number(state.mass), Format.number(cost)), FontFace = TITLE, Max = 20, ZIndex = 21, Parent = body })
	local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 18), BackgroundColor3 = PANEL_2, LayoutOrder = 2, ZIndex = 21, Parent = body }, { corner(9), stroke(LINE, 1.5) })
	make("Frame", { Size = UDim2.new(progress, 0, 1, 0), BackgroundColor3 = LILAC, BorderSizePixel = 0, ZIndex = 22, Parent = bar }, { corner(9) })
	local lines = {
		t("holeNow", 1 + state.rebirths * Config.RebirthIncomeBonus, Config.RebirthLuck(state.rebirths)),
		t("holeNext", 1 + (state.rebirths + 1) * Config.RebirthIncomeBonus, Config.RebirthLuck(state.rebirths + 1)),
		t("holeWarn"),
	}
	for i, line in lines do
		text({ Size = UDim2.new(1, 0, 0, if i == 3 then 36 else 22), LayoutOrder = 2 + i, Text = line, TextColor3 = if i == 1 then TEXT else MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 15, ZIndex = 21, Parent = body })
	end
	local ready = progress >= 1
	btn(if ready then LILAC else GREY, { Size = UDim2.new(1, 0, 0, 48), LayoutOrder = 10, Text = if ready then t("rebirth") else t("notEnough"), ZIndex = 21, Max = 20, Parent = body }, function()
		if ready then
			ActionEv:FireServer("Rebirth")
		end
	end, "rebirth")
	text({ Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 11, Text = t("holeFeed"), TextColor3 = MUTED, FontFace = BODY_SEMI, Max = 15, ZIndex = 21, Parent = body })
	for order, key in sortedInventory() do
		local mass = Items.income(key) * Config.SellMultiplier
		local r = itemRow(body, 20 + order, key, "+" .. Format.number(mass))
		btn(LILAC, { Size = UDim2.new(0, 70, 0, 40), Position = UDim2.new(1, -212, 0, 9), ZIndex = 23, Max = 12, Text = t("feed1"), Parent = r }, function()
			ActionEv:FireServer("Feed", key, 1)
		end)
		btn(shade(LILAC, 0.15), { Size = UDim2.new(0, 70, 0, 40), Position = UDim2.new(1, -136, 0, 9), ZIndex = 23, Max = 12, Text = t("feedAll"), Parent = r }, function()
			ActionEv:FireServer("Feed", key, state.inventory[key] or 0)
		end)
	end
end

---------------------------------------------------------------- Settings + audio
local applyDayNight, applyMusic, playSfx, celebrateRebirth
do
	local function soundId(id: string?): string?
		if not id or id == "" then
			return nil
		end
		return if string.find(id, "://") then id else "rbxassetid://" .. id
	end

	local music = make("Sound", { Name = "Music", Volume = Config.Sounds.MusicVolume, Parent = SoundService })
	local musicTracks = {}
	for _, id in Config.Sounds.Music do
		local resolved = soundId(id)
		if resolved then
			table.insert(musicTracks, resolved)
		end
	end
	local trackIndex = 1
	music.Looped = #musicTracks == 1
	music.Ended:Connect(function()
		if #musicTracks > 1 then
			trackIndex = trackIndex % #musicTracks + 1
			music.SoundId = musicTracks[trackIndex]
			music:Play()
		end
	end)

	-- Day / night is a personal setting: only this player's lighting changes
	local Lighting = game:GetService("Lighting")
	local dayLook = nil
	applyDayNight = function()
		local night = state and state.settings and state.settings.night == true
		local sky = Lighting:FindFirstChildOfClass("Sky")
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
		if not dayLook then
			dayLook = {
				clock = Lighting.ClockTime, brightness = Lighting.Brightness, ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient,
				stars = sky and sky.StarCount, density = atmosphere and atmosphere.Density, atmoColor = atmosphere and atmosphere.Color,
				decay = atmosphere and atmosphere.Decay, haze = atmosphere and atmosphere.Haze, cloudColor = clouds and clouds.Color,
			}
		end
		if night then
			Lighting.ClockTime = 0
			Lighting.Brightness = 1.4
			Lighting.Ambient = Color3.fromRGB(70, 70, 110)
			Lighting.OutdoorAmbient = Color3.fromRGB(70, 75, 115)
			if sky then
				sky.StarCount = 6000
				sky.MoonAngularSize = 16
				sky.CelestialBodiesShown = true
			end
			if atmosphere then
				atmosphere.Density = 0.25
				atmosphere.Color = Color3.fromRGB(40, 45, 85)
				atmosphere.Decay = Color3.fromRGB(20, 20, 50)
				atmosphere.Haze = 0.6
			end
			if clouds then
				clouds.Color = Color3.fromRGB(90, 95, 130)
			end
		else
			Lighting.ClockTime = dayLook.clock
			Lighting.Brightness = dayLook.brightness
			Lighting.Ambient = dayLook.ambient
			Lighting.OutdoorAmbient = dayLook.outdoor
			if sky and dayLook.stars then
				sky.StarCount = dayLook.stars
			end
			if atmosphere and dayLook.density then
				atmosphere.Density = dayLook.density
				atmosphere.Color = dayLook.atmoColor
				atmosphere.Decay = dayLook.decay
				atmosphere.Haze = dayLook.haze
			end
			if clouds and dayLook.cloudColor then
				clouds.Color = dayLook.cloudColor
			end
		end
	end

	local function settingOn(name: string): boolean
		return not state or not state.settings or state.settings[name] ~= false
	end

	applyMusic = function()
		if #musicTracks == 0 then
			return
		end
		if settingOn("music") then
			if not music.IsPlaying then
				music.SoundId = musicTracks[trackIndex]
				music:Play()
			end
		else
			music:Stop()
		end
	end

	playSfx = function(id: string?, volume: number)
		local resolved = soundId(id)
		if not resolved or not settingOn("sfx") then
			return
		end
		local s = make("Sound", { SoundId = resolved, Volume = volume, Parent = SoundService })
		s:Play()
		s.Ended:Connect(function()
			s:Destroy()
		end)
		task.delay(15, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end

	renderers[settingsW] = function()
		local body = settingsW.body
		clear(body)
		-- language
		local langRow = row(body, -2, 60, WHITE)
		text({ Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.new(0, 14, 0, 0), Text = t("language"), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 22, ZIndex = 22, Parent = langRow })
		for i, code in { "en", "ru" } do
			btn(if lang == code then BLUE else GREY, {
				Size = UDim2.new(0.27, 0, 0, 42), Position = UDim2.new(0.4 + (i - 1) * 0.29, 0, 0, 9), Text = if code == "en" then "English" else "Русский", Max = 18, ZIndex = 22, Parent = langRow,
			}, function()
				ActionEv:FireServer("SetLang", code)
				setLang(code)
				renderers[settingsW]()
			end)
		end
		-- interface size: auto / PC / phone (if the auto detection gets it wrong)
		local uiRow = row(body, 0, 60, WHITE)
		uiRow.LayoutOrder = -1
		text({ Size = UDim2.new(0.34, 0, 1, 0), Position = UDim2.new(0, 14, 0, 0), Text = t("uiMode"), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 22, ZIndex = 22, Parent = uiRow })
		local currentMode = (state and state.settings and state.settings.uiMode) or "auto"
		for i, mode in { "auto", "pc", "phone" } do
			btn(if currentMode == mode then BLUE else GREY, {
				Size = UDim2.new(0.2, 0, 0, 42), Position = UDim2.new(0.36 + (i - 1) * 0.21, 0, 0, 9), Text = t("uiMode_" .. mode), Max = 16, ZIndex = 22, Parent = uiRow,
			}, function()
				if state then
					state.settings = state.settings or {}
					state.settings.uiMode = mode
					ActionEv:FireServer("SetSetting", "uiMode", mode)
					if hud.relayout then
						hud.relayout()
					end
					renderers[settingsW]()
				end
			end)
		end
		for order, name in { "music", "sfx", "rollAnim" } do
			local r = row(body, order, 60, WHITE)
			text({ Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.new(0, 14, 0, 0), Text = t(name), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 22, ZIndex = 22, Parent = r })
			local on = settingOn(name)
			btn(if on then MINT else GREY, { Size = UDim2.new(0.38, 0, 0, 42), Position = UDim2.new(0.58, 0, 0, 9), Text = if on then t("on") else t("off"), Max = 20, ZIndex = 22, Parent = r }, function()
				if state then
					state.settings = state.settings or {}
					state.settings[name] = not on
					ActionEv:FireServer("SetSetting", name, not on)
					applyMusic()
					renderers[settingsW]()
				end
			end)
		end
		local motionRow = row(body, 4, 65, WHITE)
		text({ Size = UDim2.fromScale(0.54, 1), Position = UDim2.fromScale(0.04, 0), Text = t("reduceMotion"),
			TextWrapped = true, FontFace = TITLE, Max = 20, ZIndex = 22, Parent = motionRow })
		local motionOn = state ~= nil and state.settings ~= nil and state.settings.reduceMotion == true
		local systemReduced = game:GetService("GuiService").ReducedMotionEnabled
		btn(if motionOn or systemReduced then MINT else GREY, {
			Size = UDim2.new(0.38, 0, 0, 48), Position = UDim2.new(0.58, 0, 0.5, -24),
			Text = if motionOn or systemReduced then t("on") else t("off"), Max = 18, ZIndex = 22, Parent = motionRow,
		}, function()
			if state and not systemReduced then
				state.settings = state.settings or {}
				state.settings.reduceMotion = not motionOn
				ActionEv:FireServer("SetSetting", "reduceMotion", not motionOn)
				renderers[settingsW]()
			end
		end)
		local skyRow = row(body, 5, 60, WHITE)
		text({ Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.new(0, 14, 0, 0), Text = t("skyMode"), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 22, ZIndex = 22, Parent = skyRow })
		local isNight = state and state.settings and state.settings.night == true
		for i, mode in { "day", "night" } do
			local selected = (mode == "night") == isNight
			btn(if selected then (if mode == "night" then Color3.fromRGB(60, 60, 130) else GOLD) else GREY, {
				Size = UDim2.new(0.27, 0, 0, 42), Position = UDim2.new(0.4 + (i - 1) * 0.29, 0, 0, 9), Text = t(mode), Max = 18, ZIndex = 22, Parent = skyRow,
			}, function()
				if state then
					state.settings = state.settings or {}
					state.settings.night = mode == "night"
					ActionEv:FireServer("SetSetting", "night", mode == "night")
					applyDayNight()
					renderers[settingsW]()
				end
			end)
		end

		-- from which odds the big reveal / announcements show up
		local alertRow = row(body, 6, 160, WHITE)
		text({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 14, 0, 6), Text = t("rareAlert"), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 20, ZIndex = 22, Parent = alertRow })
		local options = make("Frame", { Size = UDim2.new(1, -20, 0, 50), Position = UDim2.new(0, 10, 0, 46), BackgroundTransparency = 1, ZIndex = 22, Parent = alertRow })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), Parent = options })
		local current = (state and state.settings and state.settings.rareAlert) or 10000
		text({ Size = UDim2.new(0.42, 0, 0, 40), Position = UDim2.new(0, 14, 0, 106), Text = t("customAlert"), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 17, ZIndex = 22, Parent = alertRow })
		local custom = make("TextBox", {
			Size = UDim2.new(0.5, 0, 0, 40), Position = UDim2.new(0.46, 0, 0, 106), BackgroundColor3 = PANEL_2, Text = if current > 0 then Format.number(current) else "",
			PlaceholderText = "5M, 2.5B, 1e12", TextColor3 = TEXT, FontFace = TITLE, TextScaled = true, ClearTextOnFocus = false, ZIndex = 23, Parent = alertRow,
		}, { corner(10), stroke(INK, 2.5), pad(6), make("UITextSizeConstraint", { MaxTextSize = 18 }) })
		custom.FocusLost:Connect(function()
			local value = Format.parse(custom.Text)
			if value and value >= 1 and state then
				state.settings = state.settings or {}
				state.settings.rareAlert = value
				ActionEv:FireServer("SetSetting", "rareAlert", value)
				renderers[settingsW]()
			end
		end)
		for _, value in { 10000, 1000000, 50000000, 1000000000, 0 } do
			btn(if current == value then BLUE else GREY, {
				Size = UDim2.new(0.2, -5, 1, 0), Text = if value == 0 then t("alertOff") else t("oneIn", Format.number(value)), Max = 15, ZIndex = 23, Parent = options,
			}, function()
				if state then
					state.settings = state.settings or {}
					state.settings.rareAlert = value
					ActionEv:FireServer("SetSetting", "rareAlert", value)
					renderers[settingsW]()
				end
			end)
		end
	end

	settingsButton = iconButton("settings", "settings", Color3.fromRGB(120, 130, 160), { Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(0, 16, 0, 64), Max = 10, Parent = gui }, function()
		open(settingsW)
	end)

	-- Rebirth celebration: sound, white flash, big title, camera punch
	celebrateRebirth = function()
		playSfx(Config.Sounds.Rebirth, Config.Sounds.RebirthVolume)
		local flash = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0, ZIndex = 100, Parent = gui })
		TweenService:Create(flash, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
		local title = text({
			Size = UDim2.new(0.2, 0, 0.06, 0), Position = UDim2.new(0.5, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0.5),
			Text = t("rebirthBig"), FontFace = TITLE, TextColor3 = LILAC, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 96, ZIndex = 101, Parent = gui,
		})
		TweenService:Create(title, TweenInfo.new(0.6, Enum.EasingStyle.Back), { Size = UDim2.new(0.7, 0, 0.2, 0) }):Play()
		task.delay(2.4, function()
			TweenService:Create(title, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
		task.delay(3.4, function()
			flash:Destroy()
			title:Destroy()
		end)
		local camera = workspace.CurrentCamera
		if camera then
			local fov = camera.FieldOfView
			local punch = TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { FieldOfView = fov + 18 })
			punch:Play()
		end
	end
end

---------------------------------------------------------------- Admin panel (only shown when the server says you are admin)
local adminButton
do
	local adminW = window("admin", "center", { Size = UDim2.new(0.46, 0, 0.72, 0), Position = UDim2.new(0.27, 0, 0.14, 0) })
	local adminStar = Stars.List[#Stars.List].id
	local adminMutation = "normal"

	local function inputBox(parent: Instance, hintKey: string, defaultText: string, props)
		props.BackgroundColor3 = WHITE
		props.PlaceholderText = t(hintKey)
		props.Text = defaultText
		props.TextColor3 = TEXT
		props.FontFace = TITLE
		props.TextScaled = true
		props.ClearTextOnFocus = false
		props.ZIndex = 22
		props.Parent = parent
		return make("TextBox", props, { corner(10), stroke(INK, 2.5), pad(6), make("UITextSizeConstraint", { MaxTextSize = 18 }) })
	end

	renderers[adminW] = function()
		local body = adminW.body
		clear(body)
		local function section(order: number, titleKey: string, height: number)
			local r = row(body, order, height, WHITE)
			text({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 6), Text = t(titleKey), FontFace = TITLE, TextXAlignment = Enum.TextXAlignment.Left, Max = 19, ZIndex = 22, Parent = r })
			return r
		end
		local function amountRow(order: number, titleKey: string, action: string, default: string)
			local r = section(order, titleKey, 84)
			local box = inputBox(r, "amountHint", default, { Size = UDim2.new(0.6, 0, 0, 40), Position = UDim2.new(0, 10, 0, 36) })
			btn(MINT, { Size = UDim2.new(0.32, 0, 0, 40), Position = UDim2.new(0.66, 0, 0, 36), Text = t("give"), ZIndex = 22, Parent = r }, function()
				local value = Format.parse(box.Text)
				if value then
					ActionEv:FireServer(action, value)
				else
					box.Text = ""
				end
			end)
		end
		amountRow(1, "adminCash", "AdminCash", "1Qd")

		-- star picker: all stars as icons, mutations as buttons
		local gridRows = math.ceil(#Stars.List / 8)
		local gridHeight = gridRows * 62
		local starRow = section(2, "adminStar", 170 + gridHeight)
		local grid = make("Frame", { Size = UDim2.new(1, -20, 0, gridHeight), Position = UDim2.new(0, 10, 0, 36), BackgroundTransparency = 1, ZIndex = 22, Parent = starRow })
		make("UIGridLayout", { CellSize = UDim2.new(1 / 8, -6, 1 / gridRows, -6), CellPadding = UDim2.new(0, 6, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for _, star in Stars.List do
			local cell = make("TextButton", {
				LayoutOrder = star.index, Text = "", AutoButtonColor = true, ZIndex = 23, Parent = grid,
				BackgroundColor3 = if adminStar == star.id then Color3.fromRGB(220, 236, 255) else PANEL_2,
			}, { corner(10), stroke(if adminStar == star.id then BLUE else LINE, if adminStar == star.id then 3 else 1.5) })
			starIcon(star, Mutations.ById[adminMutation], { Size = UDim2.new(0.9, 0, 0.9, 0), Position = UDim2.new(0.05, 0, 0.05, 0), ZIndex = 24, Parent = cell })
			cell.Activated:Connect(function()
				adminStar = star.id
				renderers[adminW]()
			end)
		end
		local mutations = make("Frame", { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 0, 42 + gridHeight), BackgroundTransparency = 1, ZIndex = 22, Parent = starRow })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), Parent = mutations })
		for _, mutation in Mutations.List do
			btn(if adminMutation == mutation.id then BLUE else GREY, { Size = UDim2.new(0.19, -5, 1, 0), Text = Lang.mutation(lang, mutation), Max = 14, ZIndex = 23, Parent = mutations }, function()
				adminMutation = mutation.id
				renderers[adminW]()
			end)
		end
		local key = Items.key(adminStar, adminMutation)
		text({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 10, 0, 84 + gridHeight), Text = Lang.item(lang, key) .. "   " .. t("oneIn", Format.number(Items.chance(key))), FontFace = TITLE, TextColor3 = BLUE, Max = 17, ZIndex = 22, Parent = starRow })
		local countBox = inputBox(starRow, "countHint", "1", { Size = UDim2.new(0.6, 0, 0, 40), Position = UDim2.new(0, 10, 0, 118 + gridHeight) })
		btn(MINT, { Size = UDim2.new(0.32, 0, 0, 40), Position = UDim2.new(0.66, 0, 0, 118 + gridHeight), Text = t("give"), ZIndex = 22, Parent = starRow }, function()
			local count = Format.parse(countBox.Text)
			if count and count >= 1 then
				ActionEv:FireServer("AdminStar", key, count)
			end
		end)

		amountRow(3, "adminRolls", "AdminRolls", "1000")
		amountRow(4, "adminMass", "AdminMass", "1M")

		local events = section(5, "adminEvents", 140)
		btn(BLUE, { Size = UDim2.new(1, -20, 0, 42), Position = UDim2.new(0, 10, 0, 38), Text = t("adminShower"), ZIndex = 22, Max = 17, Parent = events }, function()
			ActionEv:FireServer("AdminShower")
		end)
		btn(LILAC, { Size = UDim2.new(1, -20, 0, 42), Position = UDim2.new(0, 10, 0, 88), Text = t("adminGlobal"), ZIndex = 22, Max = 17, Parent = events }, function()
			ActionEv:FireServer("AdminGlobalTest", key)
		end)
	end

	adminButton = iconButton("admin", "admin", Color3.fromRGB(230, 90, 90), { Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(0, 68, 0, 64), Max = 9, Visible = false, Parent = gui }, function()
		open(adminW)
	end)
end

---------------------------------------------------------------- Starfall: one private full-screen approach, impact, then the actual roll.
do
	local revealGui = make("ScreenGui", { Name = "StarfallCinematic", ResetOnSpawn = false, DisplayOrder = 90,
		ScreenInsets = Enum.ScreenInsets.None, ClipToDeviceSafeArea = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = gui.Parent })

	function hud.wantsReveal(chance: number): boolean
		local value = state and state.settings and state.settings.rareAlert
		return value ~= 0 and chance >= (value or 10000)
	end

	local function point(x, y)
		return UDim2.fromScale(x, y)
	end

	local function tween(inst, seconds, properties, ease)
		TweenService:Create(inst, TweenInfo.new(seconds, ease or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties):Play()
	end

	function hud.starfall(key: string, chance: number, tier: string, finder: string?, count: number?, cooldown: number?)
		local star, mutation = Items.parse(key)
		if not star then
			return
		end
		if hud.revealActive or hud.crateActive then
			if tier ~= "common" and (not hud.pendingReveal or chance >= hud.pendingReveal.chance) then
				hud.pendingReveal = { key = key, chance = chance, finder = finder, tier = tier, count = count }
			end
			return
		end
		hud.revealActive = true
		local style = hud.policy.starfallStyle(tier, hud.phone == true, hud.reduceMotion()
			or (state and state.settings and state.settings.rollAnim == false) == true, cooldown or 1)
		local glow = if mutation.id ~= "normal" then mutation.color else star.color
		local light = glow:Lerp(Color3.fromRGB(191, 226, 255), 0.48)
		local root = make("TextButton", { Name = "Starfall", Size = point(1, 1), BackgroundColor3 = Color3.fromRGB(4, 6, 21),
			BorderSizePixel = 0, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 200, Parent = revealGui })
		local viewport = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize else Vector2.new(960, 540)
		local short = math.max(1, math.min(viewport.X, viewport.Y))
		local function effect(parent, x, y, w, h, color, z, angle)
			return make("Frame", { Size = UDim2.fromOffset(w, h), Position = point(x, y), AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = angle or 0, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z, Parent = parent },
				{ make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end

		local sky = make("Frame", { Name = "StarfallSky", Visible = style.blackout == 0, Size = point(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 201, Parent = root },
			{ make("UIGradient", { Rotation = 122, Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(3, 5, 19)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(17, 18, 53)),
				ColorSequenceKeypoint.new(1, shade(glow, 0.83)),
			}) }) })
		for i = 1, style.stars do
			local side = if i % 9 == 0 then 4 else 2
			local dot = effect(sky, (i * 0.61803398875) % 1, (i * 0.7548776662) % 1, side, side, light, 202)
			dot.BackgroundTransparency = 0.28 + (i % 5) * 0.1
		end
		local horizon = make("Frame", { Size = point(1, 0.36), Position = point(0, 0.64), BackgroundColor3 = shade(glow, 0.68),
			BorderSizePixel = 0, ZIndex = 203, Parent = sky }, {
			make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.6) }),
		})
		local orbit = effect(horizon, 0.5, 0.62, short * 2.2, short * 0.24, light, 204, -8)
		orbit.BackgroundTransparency = 1
		stroke(shade(light, 0.55), 1.1).Parent = orbit

		local blackout = if style.blackout > 0 then make("Frame", {
			Name = "IntroBlackout", Size = point(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = 219, Parent = root,
		}) else nil

		local flightLayer = make("Frame", { Size = point(1, 1), BackgroundTransparency = 1, ZIndex = 210, Parent = root })
		local impactLayer = make("Frame", { Size = point(1, 1), BackgroundTransparency = 1, ZIndex = 215, Parent = root })
		local result = make("Frame", { Size = point(0.86, 0.67), Position = point(0.5, 0.52),
			AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 220, Visible = false, Parent = root },
			{ make("UISizeConstraint", { MaxSize = Vector2.new(680, 500) }) })

		local closed, revealed = false, false
		local skip = false
		local function dismiss()
			if closed then
				return
			end
			closed = true
			root:Destroy()
			hud.revealActive = false
			if hud.playNextCrate and hud.playNextCrate() then
				return
			end
			hud.resumeReveal()
		end
		root.Activated:Connect(function()
			if revealed then
				dismiss()
			else
				skip = true -- explicit tap skips travel, never changes the drop
			end
		end)

		local tail, rays = {}, {}
		local head, core, halo, flareH, flareV
		if style.flight > 0 then
			for i = style.trails, 1, -1 do
				local streak = effect(flightLayer, 0, 0, 0, 0, if i < 4 then light else glow, 210)
				streak.BackgroundTransparency = 0.2 + 0.64 * (i / style.trails)
				tail[i] = streak
			end
			-- Peripheral speed lines build continuously as the comet accelerates.
			for i = 1, style.trails do
				local ray = effect(flightLayer, 0, 0, 0, 0, light, 210)
				ray.BackgroundTransparency = 1
				rays[i] = ray
			end
			head = make("Frame", { Size = UDim2.fromOffset(1, 1), Position = point(0.93, -0.07),
				AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 211, Parent = flightLayer })
			halo = effect(head, 0.5, 0.5, 1, 1, glow, 211)
			halo.BackgroundTransparency = 0.73
			flareH = effect(head, 0.5, 0.5, 1, 1, light, 212, -14)
			flareH.BackgroundTransparency = 0.32
			flareV = effect(head, 0.5, 0.5, 1, 1, light, 212, 19)
			flareV.BackgroundTransparency = 0.46
			core = effect(head, 0.5, 0.5, 1, 1, light:Lerp(WHITE, 0.62), 213, 45)
		end

		task.spawn(function()
			if blackout then
				local began = os.clock()
				while not skip and not hud.reduceMotion() and os.clock() - began < style.blackout do
					-- The first 0.30 s fades the real screen; the rest stays completely black.
					local fade = math.clamp((os.clock() - began) / 0.30, 0, 1)
					blackout.BackgroundTransparency = (1 - fade)^2
					RunService.RenderStepped:Wait()
				end
				sky.Visible = true
				if not skip and not hud.reduceMotion() then
					blackout.BackgroundTransparency = 0
					tween(blackout, 0.16, { BackgroundTransparency = 1 })
					task.delay(0.18, function()
						if blackout.Parent then
							blackout:Destroy()
						end
					end)
				else
					blackout:Destroy()
				end
			end
			if style.flight > 0 then
				local start = os.clock()
				local travel = 0
				while travel < 1 and not skip and not hud.reduceMotion() do
					travel = math.min((os.clock() - start) / style.flight, 1)
					local x, y, scale = hud.policy.starfallPosition(travel)
					local w, h = root.AbsoluteSize.X, root.AbsoluteSize.Y
					local size = math.max(5, math.min(w, h) * 0.105 * scale)
					head.Position = point(x, y)
					halo.Size = UDim2.fromOffset(size * 3.9, size * 3.9)
					flareH.Size = UDim2.fromOffset(size * 4.5, math.max(2, size * 0.12))
					flareV.Size = UDim2.fromOffset(math.max(2, size * 0.11), size * 2.7)
					core.Size = UDim2.fromOffset(size, size)
					core.Rotation = 45 + travel * 220
					for i, streak in tail do
						local behind = travel - i * 0.022
						streak.Visible = behind >= 0
						if behind >= 0 then
							local a, b, subScale = hud.policy.starfallPosition(behind)
							local c, d = hud.policy.starfallPosition(behind + 0.06)
							local dx, dy = (c-a)*w, (d-b)*h
							streak.Position = point((a+c)*0.5, (b+d)*0.5)
							streak.Rotation = math.deg(math.atan2(dy, dx))
							streak.Size = UDim2.fromOffset(math.sqrt(dx*dx+dy*dy) + 2, math.max(2, size * 0.80 * subScale * (1-i/(#tail+1))))
						end
					end
					for i, ray in rays do
						local angle = i * 2.39996323
						local cx, cy = math.cos(angle), math.sin(angle)
						local p = (i * 0.13) % 0.6 + travel * 0.74
						ray.Position = point(0.55 + cx*p, 0.48 + cy*p)
						ray.Rotation = math.deg(math.atan2(cy*h, cx*w))
						ray.Size = UDim2.fromOffset(size * (0.32 + p * 1.8), if i % 4 == 0 then 2 else 1)
						ray.BackgroundTransparency = 1 - travel^2 * 0.45
					end
					if travel < 1 then
						RunService.RenderStepped:Wait()
					end
				end
			end
			flightLayer:Destroy()

			if style.flight > 0 and not skip and not hud.reduceMotion() then
				local side = math.max(1, math.min(root.AbsoluteSize.X, root.AbsoluteSize.Y))
				for i = 1, style.rings do
					local ring = effect(impactLayer, 0.5, 0.57, side * 0.06, side * 0.06, glow, 216)
					ring.BackgroundTransparency = 1
					local outline = stroke(light, math.max(1.5, 4 - i * 0.65))
					outline.Transparency = 0.09 + i * 0.12
					outline.Parent = ring
					tween(ring, 0.46 + i * 0.09, { Size = UDim2.fromOffset(side * (0.65 + i * 0.31), side * (0.65 + i * 0.31)) }, Enum.EasingStyle.Quint)
					tween(outline, 0.42 + i * 0.08, { Transparency = 1 })
				end
				if tier ~= "common" then
					-- Low-luminance arc that sweeps the display once, rather than a white flash.
					local shock = effect(impactLayer, 0.5, 0.57, side * 0.12, side * 0.025, light, 216, -9)
					shock.BackgroundTransparency = 0.54
					make("UIGradient", { Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49, 0.38), NumberSequenceKeypoint.new(1, 1),
					}), Parent = shock })
					tween(shock, 0.47, { Size = UDim2.fromOffset(viewport.X * 1.35, side * 0.07), BackgroundTransparency = 1 }, Enum.EasingStyle.Quint)
				end
				for i = 1, style.sparks do
					local angle = i * 2.39996323
					local distance = side * (0.12 + ((i*17)%19) / 58)
					local x, y = math.cos(angle)*distance, math.sin(angle)*distance
					local ray = effect(impactLayer, 0.5, 0.57, 8 + i % 14, 2 + i % 3, if i % 4 == 0 then WHITE else light, 217, math.deg(angle))
					tween(ray, 0.36 + i % 5 * 0.04, { Position = UDim2.new(0.5,x,0.57,y), Size = UDim2.fromOffset(3, 1),
						BackgroundTransparency = 1 }, Enum.EasingStyle.Quart)
				end
				if tier ~= "common" then
					playSfx(if Config.Sounds.GlobalRare ~= "" then Config.Sounds.GlobalRare else Config.Sounds.Rebirth, 0.65)
				end
				-- One pearl-white blink on the impact, with a low peak opacity and no strobe.
				local blink = make("Frame", { Name = "ImpactBlink", Size = point(1, 1),
					BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
					Active = false, ZIndex = 218, Parent = impactLayer })
				local began = os.clock()
				while not skip and not hud.reduceMotion() and os.clock() - began < style.pulse do
					blink.BackgroundTransparency = 1 - hud.policy.starfallPulse(os.clock() - began, style.pulse)
					RunService.RenderStepped:Wait()
				end
				blink:Destroy()
			end
			local function line(y, h, value, color, max)
				text({ Size = point(1, h), Position = point(0, y), Text = value, FontFace = TITLE,
					TextColor3 = color, TextWrapped = true, Max = max, ZIndex = 222, Parent = result })
			end
			line(0, 0.12, if finder then t("globalFound", finder) elseif tier == "ultra" then t("starfallLegend")
				elseif tier == "rare" then t("rareDiscovery") else t("starfall"), light, 22)
			-- This is intentionally the FIRST place the real asset / name is rendered.
			local art = starIcon(star, mutation, { Size = point(0.62, 0.48), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = point(0.5, 0.38), ZIndex = 223, Parent = result })
			line(0.62, 0.16, Lang.item(lang, key), glow:Lerp(WHITE, 0.62), 43)
			local odds = t("oneIn", Format.number(chance))
			line(0.78, 0.11, odds .. (if count and count > 1 then "  ·  " .. t("andMore", count - 1) else ""), GOLD, 21)
			if tier ~= "common" then
				btn(Color3.fromRGB(86, 65, 143), { Size = UDim2.fromOffset(134, 48), AnchorPoint = Vector2.new(0.5, 0),
					Position = point(0.5, 0.91), Text = t("close"), Max = 19, ZIndex = 225, Parent = result }, dismiss)
			end
			result.Visible = true
			revealed = true
			if style.flight > 0 and not skip and not hud.reduceMotion() then
				local scale = make("UIScale", { Scale = 0.75, Parent = art })
				tween(scale, 0.23, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			task.delay(style.hold, dismiss)
		end)
	end

	function hud.resumeReveal()
		local pending = hud.pendingReveal
		hud.pendingReveal = nil
		if pending and hud.wantsReveal(pending.chance) then
			hud.starfall(pending.key, pending.chance, pending.tier, pending.finder, pending.count)
		end
	end

	GlobalRareEv.OnClientEvent:Connect(function(finder: string, key: string, chance: number, originUserId: number?)
		if originUserId ~= player.UserId and hud.wantsReveal(chance) then
			hud.starfall(key, chance, "global", finder)
		end
	end)
end

---------------------------------------------------------------- Sprint: Shift on PC, a button on phones
do
	local sprinting = false
	local function applySpeed()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = if sprinting then Config.SprintSpeed else Config.WalkSpeed
		end
	end
	ContextActionService:BindAction("Sprint", function(_, inputState, input)
		if input.UserInputType == Enum.UserInputType.Touch then
			if inputState == Enum.UserInputState.Begin then
				sprinting = not sprinting -- tap to toggle on touch screens
			end
		else
			sprinting = inputState == Enum.UserInputState.Begin
		end
		applySpeed()
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)
	ContextActionService:SetTitle("Sprint", "RUN")
	ContextActionService:SetPosition("Sprint", UDim2.new(1, -170, 1, -170))
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		applySpeed()
	end)
end

---------------------------------------------------------------- Leaderboard tablets (scrollable top 100 drawn on the stone)
do
	local BOARD_TITLES = { rolls = "lbRolls", rebirths = "lbRebirths", cash = "lbCash", rarest = "lbRarest", likes = "lbLikes" }
	local boardGuis = {}

	local function renderBoard(board: string)
		local entry = boardGuis[board]
		local source = ReplicatedStorage:FindFirstChild("Leaderboards")
		local value = source and source:FindFirstChild(board)
		if not entry or not value then
			return
		end
		entry.title.Text = t(BOARD_TITLES[board])
		clear(entry.list)
		local ok, rows = pcall(HttpService.JSONDecode, HttpService, value.Value)
		if not ok or type(rows) ~= "table" or #rows == 0 then
			text({ Size = UDim2.new(1, 0, 0, 50), Text = t("lbEmpty"), TextColor3 = Color3.fromRGB(70, 72, 84), FontFace = TITLE, Max = 34, Parent = entry.list })
			return
		end
		local medal = { Color3.fromRGB(230, 170, 30), Color3.fromRGB(150, 160, 175), Color3.fromRGB(190, 110, 60) }
		for rank, row in rows do
			local line = make("Frame", { Size = UDim2.new(1, -12, 0, 54), LayoutOrder = rank, BackgroundColor3 = if rank % 2 == 0 then Color3.fromRGB(150, 152, 166) else Color3.fromRGB(160, 162, 176), BackgroundTransparency = 0.3, Parent = entry.list }, { corner(8) })
			text({ Size = UDim2.new(0, 70, 1, 0), Text = "#" .. rank, FontFace = TITLE, TextColor3 = medal[rank] or WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = 0.2, Max = 30, Parent = line })
			text({ Size = UDim2.new(0.48, -70, 1, 0), Position = UDim2.new(0, 72, 0, 0), Text = tostring(row.name), FontFace = TITLE, TextColor3 = WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Left, Max = 28, Parent = line })
			local shown
			if board == "rarest" then
				shown = if type(row.value) == "string" then Lang.item(lang, row.value) .. "  " .. t("oneIn", Format.number(Items.chance(row.value))) else "?"
			else
				shown = Format.number(tonumber(row.value) or 0)
			end
			text({ Size = UDim2.new(0.52, -8, 1, 0), Position = UDim2.new(0.48, 0, 0, 0), Text = shown, FontFace = TITLE, TextColor3 = Color3.fromRGB(255, 226, 130), TextStrokeColor3 = INK, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Right, Max = 26, Parent = line })
		end
	end

	task.spawn(function()
		local boards = workspace:WaitForChild("Map"):WaitForChild("Hub"):WaitForChild("Leaderboards")
		local source = ReplicatedStorage:WaitForChild("Leaderboards")
		for board in BOARD_TITLES do
			local part = boards:WaitForChild("Board_" .. board)
			local surface = make("SurfaceGui", {
				Name = "Board_" .. board, Adornee = part, Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
				CanvasSize = Vector2.new(600, 800), LightInfluence = 0, MaxDistance = 140, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui"),
			})
			local title = text({ Size = UDim2.new(1, 0, 0, 90), Position = UDim2.new(0, 0, 0, 10), Text = "", FontFace = TITLE, TextColor3 = WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 64, Parent = surface })
			make("Frame", { Size = UDim2.new(0.9, 0, 0, 4), Position = UDim2.new(0.05, 0, 0, 104), BackgroundColor3 = Color3.fromRGB(236, 196, 100), BorderSizePixel = 0, Parent = surface })
			local list = make("ScrollingFrame", {
				Size = UDim2.new(1, -20, 1, -130), Position = UDim2.new(0, 10, 0, 118), BackgroundTransparency = 1, BorderSizePixel = 0,
				CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 12, ScrollBarImageColor3 = Color3.fromRGB(236, 196, 100),
				ScrollingDirection = Enum.ScrollingDirection.Y, Parent = surface,
			}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
			boardGuis[board] = { title = title, list = list }
			local value = source:WaitForChild(board)
			value.Changed:Connect(function()
				renderBoard(board)
			end)
			renderBoard(board)
		end
	end)
end

---------------------------------------------------------------- Build mode: buy slabs and put them on your plot
local buildMode, myPlotFolder, refreshMarkers, renderBuildPanel, nearMyPlot
local setBuildMode
do
	buildMode = false
	local buildTool: string? = Config.Slabs[1].id -- slab id, "remove", or nil (nothing selected)
	local pendingRemove: string? = nil -- slab waiting for the ✓ confirmation
	local pendingPlace: string? = nil -- phones: spot waiting for the ✓ confirmation
	local hoverKey: string? = nil -- PC: spot under the mouse
	-- defined below (the panel's EXIT button needs it)
	local buildPanel = panelFrame({ Size = UDim2.new(0, 380, 0, 440), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.55, 0), Visible = false, ZIndex = 30, Parent = gui })
	hud.buildPanel = buildPanel
	buildPanel.BackgroundColor3 = Color3.fromRGB(70, 78, 108)
	buildPanel.BackgroundTransparency = 0
	local buildBottom = make("Frame", { Size = UDim2.new(0, 360, 0, 190), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), BackgroundTransparency = 1, Visible = false, ZIndex = 30, Parent = gui })
	hud.buildBottom = buildBottom
	local buildTab = "stands"

	myPlotFolder = function(): Instance?
		local map = workspace:FindFirstChild("Map")
		local plots = map and map:FindFirstChild("Plots")
		if not plots then
			return nil
		end
		for _, plot in plots:GetChildren() do
			if plot:GetAttribute("OwnerId") == player.UserId then
				return plot
			end
		end
		return nil
	end

	refreshMarkers = function()
		local plot = myPlotFolder()
		local markers = plot and plot:FindFirstChild("Markers")
		if not markers then
			return
		end
		for _, marker in markers:GetChildren() do
			if marker:IsA("BasePart") then
				local name = marker.Name
				local focused = name == pendingRemove or name == pendingPlace or name == hoverKey
				marker.Transparency = if not buildMode then 1 elseif focused then 0.3 elseif buildTool then 0.78 else 0.9
				marker.Color = if name == pendingRemove then RED
					elseif name == pendingPlace or name == hoverKey then BLUE
					elseif buildTool == "remove" then RED
					elseif buildTool then MINT
					else WHITE
			end
		end
	end

	local function inkText(parent: Instance, value: string, props)
		props.Text = value
		props.FontFace = TITLE
		props.TextColor3 = props.TextColor3 or WHITE
		props.ZIndex = props.ZIndex or 33
		props.Parent = parent
		local thick = props.Thick or 2.5
		props.Thick = nil
		local label = text(props)
		make("UIStroke", { Color = INK, Thickness = thick, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
		return label
	end

	renderBuildPanel = function()
		clear(buildPanel)
		clear(buildBottom)
		-- title above the board, hammer icon, red X on the corner
		local titleRow = make("Frame", { Size = UDim2.new(1, -60, 0, 64), Position = UDim2.new(0, -6, 0, -78), BackgroundTransparency = 1, ZIndex = 33, Parent = buildPanel })
		local hammer = uiIcon("build", { Size = UDim2.new(0, 64, 0, 64), ZIndex = 34, Parent = titleRow })
		inkText(titleRow, t("buildTitle"), { Size = UDim2.new(1, -70, 1, 0), Position = UDim2.new(0, if hammer then 66 else 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Left, Max = 42, Thick = 3.5 })
		btn(RED, { Size = UDim2.new(0, 58, 0, 58), Position = UDim2.new(1, -36, 0, -54), Text = "X", Max = 34, ZIndex = 35, Parent = buildPanel }, function()
			setBuildMode(false)
		end)
		-- tabs
		for i, tab in { { id = "stands", key = "buildTitle", color = Color3.fromRGB(70, 200, 90) }, { id = "themes", key = "theme", color = Color3.fromRGB(80, 120, 255) } } do
			local b = btn(if buildTab == tab.id then tab.color else Color3.fromRGB(110, 118, 150), {
				Size = UDim2.new(0.48, 0, 0, 48), Position = UDim2.new((i - 1) * 0.52, 0, 0, 0), Text = t("theme"), Max = 22, ZIndex = 33, Parent = buildPanel,
			}, function()
				buildTab = tab.id
				renderBuildPanel()
			end)
			if tab.id == "stands" then
				b.Text = if lang == "ru" then "ПОСТАМЕНТЫ" else "STANDS"
			end
		end
		-- tiles
		local inner = make("Frame", { Size = UDim2.new(1, 0, 1, -60), Position = UDim2.new(0, 0, 0, 58), BackgroundColor3 = Color3.fromRGB(96, 106, 140), ZIndex = 31, Parent = buildPanel }, { corner(10), stroke(INK, 2), pad(8) })
		make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 118), CellPadding = UDim2.new(0, 6, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = inner })
		local function tile(order: number, top: Color3, bottom: Color3, selected: boolean, onClick)
			local b = make("TextButton", { LayoutOrder = order, Text = "", AutoButtonColor = true, BackgroundColor3 = WHITE, ZIndex = 32, Parent = inner }, {
				corner(8), stroke(if selected then Color3.fromRGB(80, 220, 255) else INK, if selected then 4 else 2.5),
				make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 }),
			})
			b.Activated:Connect(onClick)
			return b
		end
		if buildTab == "stands" then
			for i, slab in Config.Slabs do
				local selected = buildTool == slab.id
				local b = tile(i, Color3.fromRGB(70, 90, 120), Color3.fromRGB(30, 40, 60), selected, function()
					buildTool = if buildTool == slab.id then nil else slab.id -- tap again to deselect
					pendingRemove = nil
					pendingPlace = nil
					renderBuildPanel()
					refreshMarkers()
				end)
				-- little drawing of the stand
				make("Frame", { Size = UDim2.new(0, 64, 0, 12), Position = UDim2.new(0.5, -32, 0, 58), BackgroundColor3 = slab.color:Lerp(Color3.new(0, 0, 0), 0.35), ZIndex = 33, Parent = b }, { corner(3), stroke(INK, 2) })
				make("Frame", { Size = UDim2.new(0, 46, 0, 26), Position = UDim2.new(0.5, -23, 0, 34), BackgroundColor3 = slab.color, ZIndex = 33, Parent = b }, { corner(3), stroke(INK, 2) })
				make("Frame", { Size = UDim2.new(0, 58, 0, 10), Position = UDim2.new(0.5, -29, 0, 26), BackgroundColor3 = slab.color:Lerp(Color3.new(1, 1, 1), 0.3), ZIndex = 34, Parent = b }, { corner(3), stroke(INK, 2) })
				inkText(b, "x" .. slab.mult, { Size = UDim2.new(0, 50, 0, 26), Position = UDim2.new(1, -52, 0, 2), TextXAlignment = Enum.TextXAlignment.Right, Max = 22, ZIndex = 35 })
				inkText(b, Format.number(slab.cost), { Size = UDim2.new(0.6, 0, 0, 18), Position = UDim2.new(0, 4, 0, 4), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 220, 90), Max = 15, ZIndex = 35 })
				inkText(b, t("slab_" .. slab.id), { Size = UDim2.new(1, -6, 0, 26), Position = UDim2.new(0, 3, 1, -30), Max = 16, ZIndex = 35 })
			end
		else
			for i, theme in Config.Themes do
				local current = state and state.theme == theme.id
				local b = tile(i, theme.wall, theme.wall:Lerp(Color3.new(0, 0, 0), 0.45), current, function()
					ActionEv:FireServer("SetTheme", theme.id)
				end)
				make("Frame", { Size = UDim2.new(0, 70, 0, 50), Position = UDim2.new(0.5, -35, 0, 20), BackgroundColor3 = theme.wall, BackgroundTransparency = 0.3, ZIndex = 33, Parent = b }, { corner(4), stroke(theme.trim, 4) })
				make("Frame", { Size = UDim2.new(0, 70, 0, 8), Position = UDim2.new(0.5, -35, 0, 70), BackgroundColor3 = theme.floor, ZIndex = 33, Parent = b }, { corner(2), stroke(INK, 1.5) })
				inkText(b, t("theme_" .. theme.id), { Size = UDim2.new(1, -6, 0, 26), Position = UDim2.new(0, 3, 1, -30), Max = 16, ZIndex = 35 })
			end
		end

		-- bottom centre: how many stands are built, Exit and Delete
		local spots = Config.SpotsPerFloor * ((state and state.floors) or 1)
		local built = 0
		for _ in (state and state.slabs) or {} do
			built += 1
		end
		inkText(buildBottom, built .. " / " .. spots, { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0, 0, 0, 0), Max = 56, Thick = 4 })
		local function iconAction(x: number, iconKey: string, label: string, active: boolean, onClick)
			local b = make("TextButton", { Size = UDim2.new(0, 110, 0, 110), Position = UDim2.new(0.5, x, 0, 66), BackgroundTransparency = 1, Text = "", ZIndex = 33, Parent = buildBottom })
			local icon = uiIcon(iconKey, { Size = UDim2.new(0, 88, 0, 88), Position = UDim2.new(0.5, -44, 0, 0), ZIndex = 34, Parent = b })
			if not icon then
				make("Frame", { Size = UDim2.new(0, 70, 0, 70), Position = UDim2.new(0.5, -35, 0, 6), BackgroundColor3 = if active then RED else Color3.fromRGB(110, 118, 150), ZIndex = 34, Parent = b }, { corner(14), stroke(INK, 3) })
			end
			inkText(b, label, { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 1, -36), TextColor3 = if active then Color3.fromRGB(255, 110, 110) else WHITE, Max = 30, Thick = 3, ZIndex = 35 })
			local scale = make("UIScale", { Parent = b })
			b.MouseEnter:Connect(function()
				TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.08 }):Play()
			end)
			b.MouseLeave:Connect(function()
				TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
			end)
			b.Activated:Connect(onClick)
		end
		iconAction(-120, "build", t("exitBuild"), false, function()
			setBuildMode(false)
		end)
		iconAction(10, "trash", t("removeTool"), buildTool == "remove", function()
			buildTool = if buildTool == "remove" then nil else "remove"
			pendingRemove = nil
			pendingPlace = nil
			renderBuildPanel()
			refreshMarkers()
		end)

		-- removing (and placing on phones) needs a confirmation
		local pending = pendingRemove or pendingPlace
		if pending then
			local removing = pendingRemove ~= nil
			local bar = panelFrame({ Size = UDim2.new(0, 400, 0, 58), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), ZIndex = 32, Parent = buildBottom })
			text({ Size = UDim2.new(1, -130, 1, 0), Text = t(if removing then "confirmRemove" else "confirmPlace"), FontFace = TITLE, TextColor3 = if removing then RED else BLUE, TextXAlignment = Enum.TextXAlignment.Left, Max = 18, ZIndex = 33, Parent = bar })
			btn(MINT, { Size = UDim2.new(0, 56, 1, 0), Position = UDim2.new(1, -120, 0, 0), Text = "✓", FontFace = Font.fromEnum(Enum.Font.SourceSansBold), Max = 30, ZIndex = 33, Parent = bar }, function()
				if pendingRemove then
					ActionEv:FireServer("RemoveSlab", pendingRemove)
				elseif pendingPlace and buildTool and buildTool ~= "remove" then
					ActionEv:FireServer("BuildSlab", pendingPlace, buildTool)
				end
				pendingRemove = nil
				pendingPlace = nil
				renderBuildPanel()
				refreshMarkers()
			end)
			btn(GREY, { Size = UDim2.new(0, 56, 1, 0), Position = UDim2.new(1, -58, 0, 0), Text = "X", Max = 26, ZIndex = 33, Parent = bar }, function()
				pendingRemove = nil
				pendingPlace = nil
				renderBuildPanel()
				refreshMarkers()
			end)
		end
	end

	nearMyPlot = function(): boolean
		local plot = myPlotFolder()
		local floor = plot and plot:FindFirstChild("Floor")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not floor or not root then
			return false
		end
		local offset = root.Position - floor.Position
		return Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.PlotReach
	end

	setBuildMode = function(on: boolean)
		if on and not (state and state.hasPlot) then
			showToast(t("buildNoPlot"))
			return
		end
		if on and not nearMyPlot() then
			showToast(t("farFromPlot"))
			return
		end
		if on then
			for _, w in windows do
				w.frame.Visible = false -- build mode gets the whole screen
			end
		end
		buildMode = on
		pendingRemove = nil
		pendingPlace = nil
		hoverKey = nil
		buildPanel.Visible = on
		buildBottom.Visible = on
		telescope.Visible = not on -- the roll panel makes room for the build controls
		if on then
			tutorialCard.Visible = false
		end
		if on then
			renderBuildPanel()
		end
		refreshMarkers()
	end
	onWindowOpened = function()
		if buildMode then
			setBuildMode(false)
		end
	end

	-- tap/click a marker on your plot while building
	UserInputService.InputBegan:Connect(function(input, processed)
		if not buildMode or processed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local plot = myPlotFolder()
		local markers = plot and plot:FindFirstChild("Markers")
		local camera = workspace.CurrentCamera
		if not markers or not camera then
			return
		end
		-- input positions exclude the top bar inset, ScreenPointToRay expects exactly that
		local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { markers }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		if hit and hit.Instance and buildTool then
			local key = hit.Instance.Name
			if buildTool == "remove" then
				pendingRemove = if pendingRemove == key then nil else key -- tap again to cancel
			elseif input.UserInputType == Enum.UserInputType.Touch then
				pendingPlace = if pendingPlace == key then nil else key -- phones: tap, then ✓
			else
				ActionEv:FireServer("BuildSlab", key, buildTool) -- PC: click builds right away
			end
			renderBuildPanel()
			refreshMarkers()
		end
	end)

	-- PC: the spot under the mouse lights up blue
	RunService.Heartbeat:Connect(function()
		if not buildMode or not UserInputService.MouseEnabled then
			return
		end
		local plot = myPlotFolder()
		local markers = plot and plot:FindFirstChild("Markers")
		local camera = workspace.CurrentCamera
		if not markers or not camera then
			return
		end
		local mouse = UserInputService:GetMouseLocation() -- viewport coordinates (with the top bar)
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { markers }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		local key = if hit and hit.Instance and buildTool then hit.Instance.Name else nil
		if key ~= hoverKey then
			hoverKey = key
			refreshMarkers()
		end
	end)
end

---------------------------------------------------------------- Icon buttons: bottom row + right column
local rewardsBadge, indexBadge
do
	local BUTTON = 72
	local GAP = 12
	local function buttonGroup(count: number, horizontal: boolean, props)
		props.BackgroundTransparency = 1
		props.Size = if horizontal
			then UDim2.new(0, count * BUTTON + (count - 1) * GAP, 0, BUTTON)
			else UDim2.new(0, BUTTON, 0, count * BUTTON + (count - 1) * GAP)
		local frame = make("Frame", props)
		make("UIListLayout", {
			FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame,
		})
		return frame
	end

	local dockButtons = {}
	local function addButtons(parent: Frame, entries)
		for order, entry in entries do
			local b = iconButton(entry[4], entry[1], entry[3], { Size = UDim2.new(0, BUTTON, 0, BUTTON), LayoutOrder = order, Parent = parent }, function()
				if entry[2] == "build" then
					setBuildMode(not buildMode)
				elseif entry[2] == "home" then
					ActionEv:FireServer("GoHome")
				else
					open(entry[2])
				end
			end)
			dockButtons[entry[1]] = b
		end
	end

	-- left side: roll rewards + index
	local leftColumn = buttonGroup(4, false, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.45, 0), Parent = gui })
	hud.left = leftColumn
	addButtons(leftColumn, {
		{ "rewards", rewardsW, RED, "rewards" },
		{ "index", indexW, LILAC, "index" },
		{ "constellations", bookW, Color3.fromRGB(110, 100, 255), "constellations" },
		{ "home", "home", Color3.fromRGB(90, 190, 255), "museum" },
	})
	-- right side: everything else (codes live at the bottom of the shop now)
	local rightColumn = buttonGroup(4, false, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Parent = gui })
	hud.right = rightColumn
	addButtons(rightColumn, {
		{ "shop", shopW, Color3.fromRGB(70, 200, 90), "shop" },
		{ "build", "build", Color3.fromRGB(240, 150, 60), "build" },
		{ "odds", oddsW, GOLD, "odds" },
		{ "trade", playersW, Color3.fromRGB(255, 140, 60), "trade" },
	})
	rewardsBadge = badge(dockButtons.rewards)
	indexBadge = badge(dockButtons.index)
end

---------------------------------------------------------------- Render
local function canAutoRoll(): boolean
	return state ~= nil and state.totalRolls >= Config.AutoRollUnlock
end

local function renderTelescope()
	local multi = if state then Config.RollsPerClick(state, state.passes) else 1
	rollButton.Text = if multi > 1 then t("rollN", multi) else t("roll")
	if not canAutoRoll() then
		autoRoll = false
		autoButton.Text = t("autoLocked", if state then math.min(state.totalRolls, Config.AutoRollUnlock) else 0, Config.AutoRollUnlock)
		autoButton.BackgroundColor3 = GREY
	else
		autoButton.Text = if autoRoll then t("autoOn") else t("autoOff")
		autoButton.BackgroundColor3 = if autoRoll then MINT else BLUE
	end
	rollsLine.Text = t("totalRolls", Format.number(if state then state.totalRolls else 0))
	if lastResult then
		local best = lastResult[1]
		for _, key in lastResult do
			if Items.chance(key) > Items.chance(best) then
				best = key
			end
		end
		local star = Items.parse(best)
		resultName.Text = Lang.item(lang, best)
		resultName.TextColor3 = shade(star.color, 0.25)
		resultChance.Text = t("oneIn", Format.number(Items.chance(best))) .. (if #lastResult > 1 then "   " .. t("andMore", #lastResult - 1) else "")
	end
end

-- windows are redrawn only when the data they show changed (not for every cash tick), and never while a
-- finger / mouse button is held down: rebuilding a button between press and release swallowed the click
local windowSig: { [any]: string } = {}
hud.pressGate = hud.policy.newPressGate()
do
	local function keyFor(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			return Enum.UserInputType.MouseButton1
		elseif input.UserInputType == Enum.UserInputType.Touch then
			return input
		end
		return nil
	end
	local function scheduleRedraw()
		task.delay(0.05, function()
			if render and not hud.pressGate:isHeld() then
				render()
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input)
		local key = keyFor(input)
		if key then
			hud.pressGate:begin(key)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local key = keyFor(input)
		if key and hud.pressGate:release(key) and hud.pendingRender then
			scheduleRedraw()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		if hud.pressGate:clear() and hud.pendingRender then
			scheduleRedraw()
		end
	end)
end
local function stateSignature(): string
	if not state then
		return ""
	end
	local copy = table.clone(state)
	copy.cash = nil -- changes every second, no window draws it
	copy.seasonLeft = nil
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, copy)
	return if ok then encoded else tostring(os.clock())
end

render = function(force: boolean?)
	if not state then
		return
	end
	hud.refreshUpgradeBalance()
	incomeValue.Text = "+" .. Format.number(state.income)
	luckValue.Text = "x" .. (if state.luck >= 10000 then Format.number(state.luck) else tostring(math.floor(state.luck * 100 + 0.5) / 100))
	rollsValue.Text = Format.number(state.totalRolls)
	rebirthValue.Text = tostring(state.rebirths)
	adminButton.Visible = state.isAdmin == true
	local left, fill = Config.LuckyCharge(state.luckyProgress or 0, state.passes)
	luckyFill.Size = UDim2.fromScale(fill, 1)
	luckyText.Text = t("luckyBar", Config.LuckyRoll.mult, left)
	if buildMode then
		renderBuildPanel()
	end
	renderTelescope()

	local rewardReady = false
	for i, milestone in Config.RollMilestones do
		if (state.rebirthRolls or state.totalRolls) >= milestone.rolls and not state.milestones[tostring(i)] then
			rewardReady = true
		end
	end
	rewardsBadge.Visible = rewardReady
	local rowReady = false
	for number, tier in Config.IndexTiers do
		for _, mutation in Mutations.List do
			if not state.indexClaims[number .. ":" .. mutation.id] then
				local complete = true
				for i = tier.first, tier.last do
					if not state.index[Items.key(Stars.List[i].id, mutation.id)] then
						complete = false
						break
					end
				end
				rowReady = rowReady or complete
			end
		end
	end
	indexBadge.Visible = rowReady

	if hud.pressGate:isHeld() and not force then
		hud.pendingRender = true -- redraw the windows once the click is finished
		return
	end
	hud.pendingRender = false
	local sig = stateSignature()
	for _, w in windows do
		if w.frame.Visible and renderers[w] and (force or windowSig[w] ~= sig) then
			windowSig[w] = sig
			local scroll = w.body.CanvasPosition
			local ok, err = pcall(renderers[w])
			if not ok then
				warn("[UI] window failed to render: " .. tostring(err))
			end
			task.spawn(function()
				RunService.RenderStepped:Wait() -- after the list has been laid out again
				w.body.CanvasPosition = scroll
			end)
		end
	end
end

---------------------------------------------------------------- Roll
local function doRoll()
	if rolling or hud.revealActive or hud.crateActive then
		return
	end
	rolling = true
	local result, done = nil, false
	local started = os.clock()
	task.spawn(function()
		local ok, response = pcall(RollFn.InvokeServer, RollFn)
		if ok then
			result = response
		end
		done = true
	end)
	while not done and os.clock() - started < 5 do
		task.wait(0.03)
	end
	local cooldown = if state then Config.EffectiveCooldown(state, workspace:GetServerTimeNow(), state.passes) else 1
	if type(result) == "table" and #result > 0 then
		lastResult = result
		local best = result[1]
		for _, key in result do
			if Items.chance(key) > Items.chance(best) then
				best = key
			end
		end
		local chance = Items.chance(best)
		local rare = hud.wantsReveal(chance)
		local tier = if not rare then "common" elseif chance >= Config.GlobalRareChance then "global"
			elseif chance >= Config.UltraRevealChance then "ultra" else "rare"
		local animation = not hud.reduceMotion() and not (state and state.settings and state.settings.rollAnim == false)
		-- Common auto-rolls stay quick and never repeatedly blank the screen.
		if animation and (rare or not autoRoll)
			and not hud.revealActive and not hud.crateActive then
			hud.starfall(best, chance, tier, nil, #result, cooldown)
		else
			showToast(Lang.item(lang, best) .. "  ·  " .. t("oneIn", Format.number(chance))
				.. (if #result > 1 then "  ·  " .. t("andMore", #result - 1) else ""), if rare then GOLD else nil)
		end
	end
	renderTelescope()
	task.wait(math.max(0, cooldown - (os.clock() - started)))
	rolling = false
end

-- the old panel becomes an invisible holder for the big bottom buttons
telescope.Size = UDim2.new(0, 520, 0, 210)
telescope.BackgroundTransparency = 1
for _, child in telescope:GetChildren() do
	if child:IsA("UIStroke") or child:IsA("UIGradient") then
		child:Destroy()
	elseif child:IsA("GuiObject") then
		child.Visible = false -- old title / result lines (the new overlay shows results)
	end
end
local function bigAction(x: number, size: number, iconKey: string, fallbackColor: Color3, onClick)
	local holder = make("TextButton", { Size = UDim2.new(0, size, 0, size + 30), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, x, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 5, Parent = telescope })
	local icon = (if iconKey == "upgrades" then hud.statBadge else uiIcon)(iconKey, { Size = UDim2.new(0, size, 0, size), ZIndex = 6, Parent = holder })
	if not icon then
		make("Frame", { Size = UDim2.new(0, size * 0.8, 0, size * 0.8), Position = UDim2.new(0.1, 0, 0.1, 0), BackgroundColor3 = fallbackColor, ZIndex = 6, Parent = holder }, { corner(18), stroke(INK, 4) })
	end
	if iconKey == "roll" then
		-- LihFolk's single focal action: a tactile slab beneath the game's own dice artwork.
		make("Frame", { Size = UDim2.new(1, 0, 0, 47), Position = UDim2.new(0, 0, 1, -47), Active = false,
			BackgroundColor3 = Color3.fromRGB(28, 102, 91), ZIndex = 5, Parent = holder }, { corner(15), stroke(INK, 3) })
		make("Frame", { Size = UDim2.new(1, -6, 0, 38), Position = UDim2.new(0, 3, 1, -45), Active = false,
			BackgroundColor3 = MINT, ZIndex = 6, Parent = holder }, { corner(12), make("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(215, 255, 241), Color3.fromRGB(147, 220, 202)), Rotation = 90,
		}) })
	end
	local label = text({ Size = UDim2.new(1, 40, 0, 40), Position = UDim2.new(0, -20, 1, if iconKey == "roll" then -46 else -40), Text = "", FontFace = TITLE, TextColor3 = WHITE, Max = 34, ZIndex = 7, Parent = holder })
	make("UIStroke", { Color = INK, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
	local scale = make("UIScale", { Parent = holder })
	holder.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.07 }):Play()
	end)
	holder.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	holder.Activated:Connect(function()
		scale.Scale = 0.9
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		onClick()
	end)
	return holder, label
end
local inventoryLabel = select(2, bigAction(-170, 92, "backpack", Color3.fromRGB(190, 120, 60), function()
	open(catalogueW)
end))
rollButton = select(2, bigAction(0, 128, "roll", WHITE, doRoll))
local upgradesLabel = select(2, bigAction(170, 92, "upgrades", Color3.fromRGB(80, 210, 110), function()
	open(upgradesW)
end))
bind(inventoryLabel, "inventory")
bind(upgradesLabel, "upgrades")
autoButton = btn(GREY, { Size = UDim2.new(0, 130, 0, 34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -6), Text = "", Max = 17, ZIndex = 8, Parent = telescope }, function()
	if canAutoRoll() then
		autoRoll = not autoRoll
		renderTelescope()
	end
end)

---------------------------------------------------------------- Events
do
	local firstState = true
	StateEv.OnClientEvent:Connect(function(newState)
		local previous = state
		state = newState
		if previous and newState.rebirths > previous.rebirths then
			celebrateRebirth()
		end
		if firstState or (previous and previous.settings and newState.settings and previous.settings.music ~= newState.settings.music) then
			applyMusic()
		end
		if firstState then
			task.defer(applyDayNight) -- the world's lighting is set by the server first
		end
		if firstState and hud.relayout then
			task.defer(hud.relayout) -- saved interface size
		end
		if firstState then
			firstState = false
			setLang(if state.lang == "en" or state.lang == "ru" then state.lang else autoLang)
			tutorialClosed = state.tutorialDone == true
		else
			render()
		end
	end)

	AnnounceEv.OnClientEvent:Connect(function(key: string, args, color: Color3?)
		if key == "annRolled" and type(args) == "table" and type(args[4]) == "number" and not hud.wantsReveal(args[4]) then
			return
		end
		showToast(Lang.resolve(lang, key, args), color)
	end)

	PickerEv.OnClientEvent:Connect(function(cellKey: string)
		pickerCell = cellKey
		open(pickerW, true)
	end)

	-- Forge / Black Hole windows are opened by the server when you use their prompts
end
---------------------------------------------------------------- Daily chest
local dailyButton, dailyNext, setLid
do
	dailyButton = nil
	dailyNext = function(now: number): (number, boolean)
		local daily = state.daily or { day = 0, last = 0 }
		local lost = daily.last > 0 and now - daily.last > Config.DailyStreakLoss
		local nextDay = if daily.day >= #Config.DailyRewards or lost then 1 else daily.day + 1
		return nextDay, now - daily.last >= Config.DailyCooldown
	end

	local function rewardText(reward): string
		local parts = {}
		if reward.cash then
			table.insert(parts, "+" .. Format.number(Config.DailyCash(reward.cash, state.income or 0)))
		end
		if reward.item then
			table.insert(parts, Lang.item(lang, reward.item) .. " x" .. (reward.count or 1))
		end
		if reward.boost then
			table.insert(parts, t("rewardBoost", t(if reward.boost == "luck" then "luckWord2" else "speedWord2"), reward.minutes))
		end
		return table.concat(parts, "\n")
	end

	renderers[dailyW] = function()
		local body = dailyW.body
		clear(body)
		local now = workspace:GetServerTimeNow()
		local daily = state.daily or { day = 0, last = 0 }
		local nextDay, ready = dailyNext(now)
		-- days of the current streak that were already claimed are revealed; the rest stay black
		local revealed = if nextDay == 1 and ready then 0 else daily.day
		text({ Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, Text = t("dailyHint"), TextColor3 = MUTED, FontFace = BODY_SEMI, TextWrapped = true, Max = 15, ZIndex = 21, Parent = body })
		local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 170), LayoutOrder = 2, BackgroundTransparency = 1, ZIndex = 21, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(1 / #Config.DailyRewards, -8, 1, 0), CellPadding = UDim2.new(0, 8, 0, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for day, reward in Config.DailyRewards do
			local shown = day <= revealed
			local isNext = day == nextDay
			local card = make("Frame", {
				LayoutOrder = day, ZIndex = 22, Parent = grid,
				BackgroundColor3 = if shown then WHITE else Color3.fromRGB(18, 18, 28),
			}, { corner(12), stroke(if isNext then GOLD else INK, if isNext then 4 else 2.5) })
			text({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 6), Text = t("dayN", day), FontFace = TITLE, TextColor3 = if shown then BLUE else WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = if shown then 1 else 0.3, Max = 18, ZIndex = 23, Parent = card })
			if shown then
				if reward.item then
					local star, mutation = Items.parse(reward.item)
					if star then
						starIcon(star, mutation, { Size = UDim2.new(0, 56, 0, 56), Position = UDim2.new(0.5, -28, 0, 36), ZIndex = 23, Parent = card })
					end
				else
					uiIcon(if reward.cash then "coins" else (if reward.boost == "luck" then "luck" else "rolls"), { Size = UDim2.new(0, 56, 0, 56), Position = UDim2.new(0.5, -28, 0, 36), ZIndex = 23, Parent = card })
				end
				text({ Size = UDim2.new(1, -8, 0, 54), Position = UDim2.new(0, 4, 0, 96), Text = rewardText(reward), FontFace = BODY, TextWrapped = true, Max = 14, ZIndex = 23, Parent = card })
			else
				text({ Size = UDim2.new(1, 0, 0, 80), Position = UDim2.new(0, 0, 0, 40), Text = "?", FontFace = TITLE, TextColor3 = Color3.fromRGB(90, 90, 120), Max = 60, ZIndex = 23, Parent = card })
			end
		end
		dailyButton = btn(if ready then MINT else GREY, {
			Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 3, ZIndex = 21, Max = 20,
			Text = if ready then t("dailyClaim", nextDay) else t("dailyWait", Format.time(Config.DailyCooldown - (now - daily.last))), Parent = body,
		}, function()
			local _, canClaim = dailyNext(workspace:GetServerTimeNow())
			if canClaim then
				ActionEv:FireServer("ClaimDaily")
			end
		end)
	end

	-- the chest lid swings open while you stand near it
	local lidParts = nil
	setLid = function(openLid: boolean)
		local chest = CollectionService:GetTagged("DailyChest")[1]
		local lid = chest and chest:FindFirstChild("Lid")
		if not lid then
			return
		end
		if not lidParts then
			lidParts = {}
			for _, part in { lid, lid:FindFirstChild("LidBand") } do
				if part then
					table.insert(lidParts, { part = part, base = part.CFrame })
				end
			end
			lidParts.hinge = lid.CFrame * CFrame.new(0, -lid.Size.Y / 2, lid.Size.Z / 2)
		end
		local opened = lidParts.hinge * CFrame.Angles(math.rad(75), 0, 0) * lidParts.hinge:Inverse()
		for _, info in ipairs(lidParts) do
			TweenService:Create(info.part, TweenInfo.new(0.5, Enum.EasingStyle.Back), { CFrame = if openLid then opened * info.base else info.base }):Play()
		end
	end
end

---------------------------------------------------------------- Codes
renderers[codesW] = function()
	local body = codesW.body
	clear(body)
	-- rounded frame holds a transparent text box (no square corners poking out)
	local holder = make("Frame", { Size = UDim2.new(1, -8, 0, 50), LayoutOrder = 1, BackgroundColor3 = WHITE, ZIndex = 22, Parent = body }, { corner(14), stroke(INK, 2.5) })
	local box = make("TextBox", {
		Size = UDim2.new(1, -24, 1, -12), Position = UDim2.new(0, 12, 0, 6), BackgroundTransparency = 1, PlaceholderText = t("codeHint"), Text = "",
		TextColor3 = TEXT, FontFace = TITLE, TextScaled = true, ClearTextOnFocus = false, ZIndex = 23, Parent = holder,
	}, { make("UITextSizeConstraint", { MaxTextSize = 22 }) })
	btn(MINT, { Size = UDim2.new(1, -8, 0, 50), LayoutOrder = 2, Text = t("redeem"), Max = 20, ZIndex = 22, Parent = body }, function()
		if box.Text ~= "" then
			ActionEv:FireServer("RedeemCode", box.Text)
			box.Text = ""
		end
	end)
end

---------------------------------------------------------------- Tutorial guidance (a light beam towards the goal)
local updateTutorial
do
	local guideBeam: Beam? = nil
	local guideTarget: Attachment? = nil
	local function setGuide(target: BasePart?)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not target or not root then
			if guideBeam then
				guideBeam:Destroy()
				guideBeam = nil
			end
			if guideTarget then
				guideTarget:Destroy()
				guideTarget = nil
			end
			return
		end
		if not guideBeam or not guideBeam.Attachment0 or guideBeam.Attachment0.Parent ~= root then
			if guideBeam then
				guideBeam:Destroy()
			end
			local from = Instance.new("Attachment")
			from.Parent = root
			guideBeam = make("Beam", {
				Attachment0 = from, Color = ColorSequence.new(Color3.fromRGB(255, 220, 120)), LightEmission = 1, Width0 = 1.2, Width1 = 1.2,
				FaceCamera = true, Transparency = NumberSequence.new(0.2, 0.6), Segments = 10, Parent = root,
			})
		end
		if not guideTarget or guideTarget.Parent ~= target then
			if guideTarget then
				guideTarget:Destroy()
			end
			guideTarget = Instance.new("Attachment")
			guideTarget.Parent = target
			guideBeam.Attachment1 = guideTarget
		end
	end

	updateTutorial = function()
		if not state or tutorialClosed then
			tutorialCard.Visible = false
			setGuide(nil)
			return
		end
		tutorialStep = hud.policy.tutorialStep(tutorialStep, state.totalRolls, state.hasPlot == true, next(state.grid) ~= nil)
		tutorialCard.Visible = hud.policy.showTutorial(true, buildMode, hud.windowOpen == true)
		tutorialTitle.Text = t("tutTitle", tutorialStep, TUTORIAL_STEPS)
		if tutorialStep == 4 then
			tutorialText.Text = t("tut4", Format.number(state.income))
		else
			tutorialText.Text = t("tut" .. tutorialStep)
		end
		tutorialNext.Visible = tutorialStep >= 4
		tutorialNext.Text = if tutorialStep >= TUTORIAL_STEPS then t("tutDone") else t("tutNext")
		-- guide beam
		local target = nil
		local plots = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Plots")
		if tutorialStep == 2 and plots then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local best = math.huge
			for _, plot in plots:GetChildren() do
				local post = plot:FindFirstChild("SignPost")
				if plot:GetAttribute("OwnerId") == 0 and post and root then
					local d = (post.Position - root.Position).Magnitude
					if d < best then
						best = d
						target = post
					end
				end
			end
		elseif tutorialStep == 3 then
			local mine = myPlotFolder()
			local pedestals = mine and mine:FindFirstChild("Pedestals")
			local first = pedestals and pedestals:FindFirstChildWhichIsA("Model")
			target = first and first.PrimaryPart
		end
		setGuide(if tutorialCard.Visible then target else nil)
	end

	renderers[elevatorW] = function()
		local body = elevatorW.body
		clear(body)
		for floor = 1, elevatorInfo.floors do
			local here = floor == elevatorInfo.floor
			btn(if here then GREY else BLUE, { Size = UDim2.new(1, 0, 0, 50), LayoutOrder = floor, Text = t("floorN", floor), Max = 20, ZIndex = 22, Parent = body }, function()
				if not here then
					ActionEv:FireServer("Elevator", elevatorInfo.plot, floor)
				end
				elevatorW.frame.Visible = false
			end)
		end
	end
end

---------------------------------------------------------------- Robux shop (tabs on the right, gradient cards)
local shopTab, rgbStroke, titleText
do
	shopTab = "featured"
	local rgbGradients = {}
	local RAINBOW = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 60)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(80, 255, 120)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(70, 200, 255)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(170, 90, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 70, 70)),
	})
	-- glowing rainbow outline that keeps spinning
	rgbStroke = function(target: GuiObject, thickness: number)
		local outline = make("UIStroke", { Thickness = thickness, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = target })
		local gradient = make("UIGradient", { Color = RAINBOW, Parent = outline })
		rgbGradients[gradient] = true
		return outline
	end
	RunService.RenderStepped:Connect(function(dt)
		for gradient in rgbGradients do
			if gradient.Parent then
				gradient.Rotation = (gradient.Rotation + dt * 140) % 360
			else
				rgbGradients[gradient] = nil
			end
		end
	end)

	local pendingGiftItem = nil
	local function buy(kind: string, index: number, entry)
		if kind == "pass" then
			if entry.id and entry.id ~= 0 then
				MarketplaceService:PromptGamePassPurchase(player, entry.id)
			elseif RunService:IsStudio() then
				ActionEv:FireServer("ShopTest", "pass", index)
			else
				showToast(t("notConfigured"))
			end
			return
		end
		if entry.id and entry.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, entry.id)
		elseif RunService:IsStudio() then
			ActionEv:FireServer("ShopTest", kind, index) -- free test in Studio until the product exists
		else
			showToast(t("notConfigured"))
		end
	end

	local function gradientCard(parent: Instance, props, top: Color3, bottom: Color3)
		props.BackgroundColor3 = WHITE
		props.ZIndex = props.ZIndex or 22
		props.Parent = parent
		local card = make("Frame", props, {
			corner(16), stroke(INK, 3),
			make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 }),
		})
		-- soft glow in the middle, like a spotlight behind the item
		make("Frame", { Size = UDim2.new(0.8, 0, 0.8, 0), Position = UDim2.new(0.1, 0, 0.05, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, ZIndex = card.ZIndex, Parent = card }, {
			make("UICorner", { CornerRadius = UDim.new(1, 0) }),
			make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }),
		})
		return card
	end

	titleText = function(parent: Instance, value: string, props)
		props.Text = value
		props.FontFace = TITLE
		props.TextColor3 = props.TextColor3 or WHITE
		props.TextStrokeColor3 = INK
		props.TextStrokeTransparency = 0
		props.ZIndex = props.ZIndex or 24
		props.Parent = parent
		return text(props)
	end

	-- green price button with the robux icon
	local function priceButton(parent: Instance, props, price: number, onClick, color: Color3?)
		props.Text = ""
		props.Parent = parent
		props.ZIndex = props.ZIndex or 24
		local b = btn(color or Color3.fromRGB(70, 210, 80), props, onClick)
		local row = make("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = b.ZIndex + 1, Parent = b })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		local icon = uiIcon("robux", { Size = UDim2.new(0, 28, 0, 28), LayoutOrder = 1, ZIndex = b.ZIndex + 1, Parent = row })
		make("TextLabel", {
			Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = 2,
			Text = (if icon then "" else "R$ ") .. Format.number(price), FontFace = TITLE, TextSize = 24, TextColor3 = WHITE,
			TextStrokeColor3 = INK, TextStrokeTransparency = 0, ZIndex = b.ZIndex + 1, Parent = row,
		})
		return b
	end

	-- purple gift button: pick a player, then buy for them
	local function giftButton(parent: Instance, props, kind: string, index: number, entry)
		props.Text = ""
		props.Parent = parent
		props.ZIndex = props.ZIndex or 24
		local b = btn(Color3.fromRGB(190, 80, 230), props, function()
			pendingGiftItem = { kind = kind, index = index, entry = entry }
			open(giftW, true)
		end)
		make("UIAspectRatioConstraint", { AspectRatio = 1, Parent = b })
		local icon = uiIcon("rewards", { Size = UDim2.new(1, 0, 1, 0), ZIndex = b.ZIndex + 1, Parent = b })
		if not icon then
			b.Text = "GIFT"
		end
		return b
	end

	renderers[giftW] = function()
		local body = giftW.body
		clear(body)
		local any = false
		for _, other in Players:GetPlayers() do
			if other ~= player then
				any = true
				btn(BLUE, { Size = UDim2.new(1, -8, 0, 46), Text = other.DisplayName, Max = 18, ZIndex = 22, Parent = body }, function()
					local item = pendingGiftItem
					giftW.frame.Visible = false
					if item then
						ActionEv:FireServer("SetGift", other.UserId)
						buy(item.kind, item.index, item.entry)
					end
				end)
			end
		end
		if not any then
			text({ Size = UDim2.new(1, 0, 0, 40), Text = t("giftNobody"), TextColor3 = MUTED, Max = 16, ZIndex = 22, Parent = body })
		end
	end

	local function sectionTitle(parent: Instance, order: number, key: string)
		titleText(parent, "— " .. t(key) .. " —", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order, TextColor3 = Color3.fromRGB(255, 205, 60), Max = 30, ZIndex = 22 })
	end

	-- shop frame: dark board, tab rail on the right
	shopW.frame.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
	shopW.body.Size = UDim2.new(1, -150, 1, -8)
	shopW.body.Position = UDim2.new(0, 0, 0, 8)
	local shopRail = make("Frame", { Size = UDim2.new(0, 138, 1, -12), Position = UDim2.new(1, -138, 0, 8), BackgroundTransparency = 1, ZIndex = 21, Parent = shopW.frame })
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = shopRail })
	local SHOP_TABS = {
		{ id = "featured", key = "shopFeatured", color = Color3.fromRGB(170, 90, 255), icon = "crate" },
		{ id = "passes", key = "shopPasses", color = Color3.fromRGB(255, 170, 40), icon = "crown" },
		{ id = "money", key = "shopMoney", color = Color3.fromRGB(70, 200, 90), icon = "coins" },
		{ id = "luckspeed", key = "shopLuckSpeed", color = Color3.fromRGB(70, 160, 255), icon = "luck" },
		{ id = "boosts", key = "shopBoosts", color = Color3.fromRGB(255, 100, 140), icon = "bolt" },
		{ id = "codes", key = "codes", color = Color3.fromRGB(80, 170, 240), icon = "codes" },
	}

	-- slowly spinning light rays behind the featured crate
	local spinning = {}
	RunService.RenderStepped:Connect(function(dt)
		for ray in spinning do
			if ray.Parent then
				ray.Rotation = (ray.Rotation + dt * 12) % 360
			else
				spinning[ray] = nil
			end
		end
	end)
	local function sunburst(parent: GuiObject, center: UDim2, color: Color3, z: number)
		for k = 0, 11 do
			local ray = make("Frame", {
				Size = UDim2.new(0, 46, 0, 900), AnchorPoint = Vector2.new(0.5, 0.5), Position = center, Rotation = k * 15,
				BackgroundColor3 = color, BackgroundTransparency = 0.86, BorderSizePixel = 0, ZIndex = z, Parent = parent,
			}, {
				make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }),
			})
			spinning[ray] = true
		end
	end

	local renderShopTab = {}

	renderShopTab.featured = function(body)
		sectionTitle(body, 1, "shopFeatured")
		local crate = Config.Shop.crate
		local card = gradientCard(body, { Size = UDim2.new(1, -8, 0, 330), LayoutOrder = 2, ClipsDescendants = true }, Color3.fromRGB(150, 80, 255), Color3.fromRGB(40, 20, 100))
		rgbStroke(card, 5)
		local paintedBg = Config.UiIcons.crateBg
		if paintedBg and paintedBg ~= "" then
			make("ImageLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Image = "rbxassetid://" .. paintedBg, ScaleType = Enum.ScaleType.Crop, ZIndex = 22, Parent = card }, { corner(16) })
		end
		sunburst(card, UDim2.new(0, 80, 0, 150), Color3.fromRGB(255, 230, 255), 22)
		for k = 1, 14 do -- twinkling little stars
			local dot = make("Frame", {
				Size = UDim2.new(0, 6, 0, 6), Position = UDim2.new(math.random(), 0, math.random() * 0.75, 0), Rotation = 45,
				BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 23, Parent = card,
			})
			TweenService:Create(dot, TweenInfo.new(0.6 + math.random() * 1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, math.random() * 1.5), { BackgroundTransparency = 1, Size = UDim2.new(0, 2, 0, 2) }):Play()
		end
		local badge = make("Frame", { Size = UDim2.new(0, 110, 0, 34), Position = UDim2.new(0, 14, 0, 12), Rotation = -6, BackgroundColor3 = WHITE, ZIndex = 24, Parent = card }, {
			corner(8), stroke(INK, 2.5),
		})
		CollectionService:AddTag(make("UIGradient", { Parent = badge }), "RainbowFx")
		titleText(badge, t("newBadge"), { Size = UDim2.new(1, 0, 1, 0), Max = 20, ZIndex = 25 })
		local pulse = make("UIScale", { Parent = badge })
		TweenService:Create(pulse, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.1 }):Play()
		titleText(card, t("crateName"), { Size = UDim2.new(0.6, 0, 0, 44), Position = UDim2.new(0, 134, 0, 8), TextColor3 = Color3.fromRGB(255, 225, 80), TextXAlignment = Enum.TextXAlignment.Left, Max = 36 })
		text({ Size = UDim2.new(0.6, 0, 0, 20), Position = UDim2.new(0, 136, 0, 52), Text = t("crateOdds"), FontFace = BODY, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Max = 15, ZIndex = 24, Parent = card })
		uiIcon("crate", { Size = UDim2.new(0, 150, 0, 150), Position = UDim2.new(0, 6, 0, 70), ZIndex = 24, Parent = card })
		-- odds tiles; the rarest one is big with a spinning rainbow frame
		local tiles = make("Frame", { Size = UDim2.new(1, -170, 0, 170), Position = UDim2.new(0, 160, 0, 80), BackgroundTransparency = 1, ZIndex = 23, Parent = card })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tiles })
		for i, entry in crate.odds do
			local star, mutation = Items.parse(entry.item)
			if star then
				local top = i == #crate.odds
				-- sizes follow the card width, so the top drop always fits (shop window got smaller)
				local share = if top then 0.22 else (0.76 / (#crate.odds - 1))
				local tile = make("Frame", { Size = UDim2.new(share, -8, 1, 0), LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(30, 18, 66), ZIndex = 24, Parent = tiles }, {
					corner(10), make("UIAspectRatioConstraint", { AspectRatio = 0.9, DominantAxis = Enum.DominantAxis.Width }),
				})
				if top then
					rgbStroke(tile, 4)
					titleText(tile, t("topDrop"), { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 0, -26), Max = 20, ZIndex = 26 }):FindFirstChildOfClass("UITextSizeConstraint")
					local label = tile:FindFirstChildWhichIsA("TextLabel")
					if label then
						make("UIGradient", { Color = RAINBOW, Parent = label })
					end
				else
					stroke(INK, 2.5).Parent = tile
				end
				if top then
					-- the top drop stays a mystery
					local mystery = titleText(tile, "???", { Size = UDim2.new(0.9, 0, 0.62, 0), Position = UDim2.new(0.05, 0, 0.06, 0), TextColor3 = WHITE, Max = 80, ZIndex = 26 })
					CollectionService:AddTag(make("UIGradient", { Parent = mystery }), "RainbowFx")
				else
					starIcon(star, mutation, { Size = UDim2.new(0.8, 0, 0.8, 0), Position = UDim2.new(0.1, 0, 0.02, 0), ZIndex = 25, Parent = tile })
				end
				titleText(tile, (math.floor(entry.p * 1000 + 0.5) / 10) .. "%", { Size = UDim2.new(1, -8, 0.2, 0), Position = UDim2.new(0, 4, 0.78, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if top then Color3.fromRGB(255, 225, 80) else WHITE, Max = 20, ZIndex = 26 })
			end
		end
		-- buy row: biggest pack first, like the reference
		local row = make("Frame", { Size = UDim2.new(1, -20, 0, 66), Position = UDim2.new(0, 10, 1, -74), BackgroundTransparency = 1, ZIndex = 23, Parent = card })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		for i = #crate.packs, 1, -1 do
			local pack = crate.packs[i]
			local slot = make("Frame", { Size = UDim2.new(0.24, -8, 1, 0), LayoutOrder = #crate.packs - i, BackgroundTransparency = 1, ZIndex = 23, Parent = row })
			giftButton(slot, { Size = UDim2.new(0, 44, 0, 44), Position = UDim2.new(0, 0, 0, 0) }, "crate", i, pack)
			priceButton(slot, { Size = UDim2.new(1, -50, 0, 44), Position = UDim2.new(0, 50, 0, 0), Max = 20 }, pack.price, function()
				buy("crate", i, pack)
			end, if pack.count >= 50 then Color3.fromRGB(230, 60, 60) else nil)
			titleText(slot, if pack.count == 1 then t("crate1") else t("crates", pack.count), { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 46), Max = 15 })
			if pack.oldPrice then
				local old = titleText(slot, Format.number(pack.oldPrice), { Size = UDim2.new(0, 70, 0, 18), Position = UDim2.new(0.5, -10, 0, -20), TextColor3 = Color3.fromRGB(255, 90, 90), Max = 15 })
				make("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = Color3.fromRGB(255, 70, 70), BorderSizePixel = 0, ZIndex = 27, Parent = old })
			end
		end
	end

	renderShopTab.passes = function(body)
		sectionTitle(body, 1, "shopPasses")
		local grid = make("Frame", { Size = UDim2.new(1, -8, 0, 2 * 236), LayoutOrder = 2, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -10, 0, 226), CellPadding = UDim2.new(0, 10, 0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for i, pass in Config.Passes do
			local owned = state.passes and state.passes[pass.key]
			local card = gradientCard(grid, { LayoutOrder = i }, pass.top, pass.bottom)
			titleText(card, t("pass_" .. pass.key), { Size = UDim2.new(1, -12, 0, 34), Position = UDim2.new(0, 6, 0, 8), Max = 26 })
			local holder = make("Frame", { Size = UDim2.new(0, 98, 0, 98), Position = UDim2.new(0.5, -49, 0, 42), BackgroundColor3 = Color3.fromRGB(30, 30, 50), BackgroundTransparency = 0.35, ZIndex = 23, Parent = card }, {
				make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(WHITE, 3),
			})
			uiIcon(pass.icon, { Size = UDim2.new(1.08, 0, 1.08, 0), Position = UDim2.new(-0.04, 0, -0.04, 0), ZIndex = 24, Parent = holder })
			titleText(card, t("passDesc_" .. pass.key), { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.new(0, 6, 0, 146), Max = 17 })
			if owned then
				btn(GREY, { Size = UDim2.new(0.7, 0, 0, 40), Position = UDim2.new(0.15, 0, 1, -48), Text = t("owned"), Max = 20, ZIndex = 24, Parent = card })
			else
				priceButton(card, { Size = UDim2.new(0.7, 0, 0, 40), Position = UDim2.new(0.15, 0, 1, -48), Max = 20 }, pass.price, function()
					buy("pass", i, pass)
				end)
			end
		end
	end

	renderShopTab.money = function(body)
		sectionTitle(body, 1, "shopMoney")
		local function coinCard(parent: Instance, order: number, index: number, big: boolean)
			local pack = Config.Shop.coins[index]
			local card = gradientCard(parent, { LayoutOrder = order }, Color3.fromRGB(255, 225, 90), Color3.fromRGB(245, 170, 30))
			titleText(card, t(pack.key), { Size = UDim2.new(1, -60, 0, if big then 34 else 26), Position = UDim2.new(0, 10, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Max = if big then 28 else 20 })
			uiIcon(if big then "coins_big" else "coins_small", { Size = UDim2.new(0, if big then 130 else 90, 0, if big then 130 else 90), Position = UDim2.new(0, 10, 0, if big then 46 else 40), ZIndex = 24, Parent = card })
			titleText(card, Format.number(Config.CoinPack(pack, state.income or 0)), { Size = UDim2.new(0.55, 0, 0, if big then 60 else 36), Position = UDim2.new(0.42, 0, 0, if big then 60 else 46), Max = if big then 56 else 32 })
			giftButton(card, { Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -48, 0, 8) }, "coins", index, pack)
			priceButton(card, { Size = UDim2.new(0.5, 0, 0, 40), Position = UDim2.new(0.46, 0, 1, -48), Max = 20 }, pack.price, function()
				buy("coins", index, pack)
			end)
		end
		local top = make("Frame", { Size = UDim2.new(1, -8, 0, 210), LayoutOrder = 2, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(0.5, -6, 1, 0), CellPadding = UDim2.new(0, 12, 0, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = top })
		coinCard(top, 1, 5, true)
		coinCard(top, 2, 4, true)
		local bottom = make("Frame", { Size = UDim2.new(1, -8, 0, 170), LayoutOrder = 3, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -8, 1, 0), CellPadding = UDim2.new(0, 12, 0, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bottom })
		coinCard(bottom, 1, 3, false)
		coinCard(bottom, 2, 2, false)
		coinCard(bottom, 3, 1, false)
	end

	renderShopTab.luckspeed = function(body)
		sectionTitle(body, 1, "shopLuckSpeed")
		-- "DOUBLE your X: x1 > x2" cards
		local function doubleCard(order: number, titleKey: string, now: string, after: string, list, owned: number, kind: string, top: Color3, bottom: Color3, iconKey: string)
			local card = gradientCard(body, { Size = UDim2.new(1, -8, 0, 150), LayoutOrder = order }, top, bottom)
			uiIcon(iconKey, { Size = UDim2.new(0, 110, 0, 110), Position = UDim2.new(0, 14, 0.5, -55), ZIndex = 24, Parent = card })
			titleText(card, t(titleKey), { Size = UDim2.new(0.6, 0, 0, 36), Position = UDim2.new(0.2, 0, 0, 8), Max = 30 })
			titleText(card, now, { Size = UDim2.new(0.18, 0, 0, 70), Position = UDim2.new(0.24, 0, 0, 52), Max = 64 })
			titleText(card, ">", { Size = UDim2.new(0.06, 0, 0, 50), Position = UDim2.new(0.43, 0, 0, 62), Max = 40 })
			titleText(card, after, { Size = UDim2.new(0.2, 0, 0, 70), Position = UDim2.new(0.5, 0, 0, 52), TextColor3 = Color3.fromRGB(255, 215, 60), Max = 64 })
			local nextTier = list[owned + 1]
			if nextTier then
				priceButton(card, { Size = UDim2.new(0.22, 0, 0, 56), Position = UDim2.new(0.76, 0, 0.5, -28), Max = 24 }, nextTier.price, function()
					buy(kind, owned + 1, nextTier)
				end)
			else
				btn(GREY, { Size = UDim2.new(0.22, 0, 0, 56), Position = UDim2.new(0.76, 0, 0.5, -28), Text = t("upMax"), Max = 22, ZIndex = 24, Parent = card })
			end
		end
		local luckOwned = state.robuxLuck or 0
		doubleCard(2, "doubleLuck", "x" .. (1 + luckOwned), "x" .. (2 + luckOwned), Config.Shop.luckTiers, luckOwned, "luckTier", Color3.fromRGB(110, 240, 140), Color3.fromRGB(30, 150, 80), "boost_luck")
		local speedOwned = state.robuxSpeed or 0
		doubleCard(3, "doubleSpeed", "x" .. Config.RobuxSpeedMult(speedOwned), "x" .. Config.RobuxSpeedMult(speedOwned + 1), Config.Shop.speedTiers, speedOwned, "speed", Color3.fromRGB(110, 210, 255), Color3.fromRGB(30, 110, 230), "boost_speed")
		local multiOwned = state.robuxMulti or 0
		local perClick = Config.RollsPerClick(state, state.passes)
		doubleCard(4, "permMulti", tostring(perClick), tostring(perClick + 1), Config.Shop.multiTiers, multiOwned, "multi", Color3.fromRGB(210, 150, 255), Color3.fromRGB(110, 50, 220), "pass_extraroll")
	end

	renderShopTab.boosts = function(body)
		sectionTitle(body, 1, "shopBoosts")
		local grid = make("Frame", { Size = UDim2.new(1, -8, 0, 2 * 190), LayoutOrder = 2, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(1 / 3, -10, 0, 180), CellPadding = UDim2.new(0, 10, 0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for group, info in { { kind = "luckBoost", list = Config.Shop.luckBoosts, title = "luckBoost", top = Color3.fromRGB(110, 240, 140), bottom = Color3.fromRGB(30, 150, 80), icon = "boost_luck" }, { kind = "speedBoost", list = Config.Shop.speedBoosts, title = "speedBoost", top = Color3.fromRGB(110, 210, 255), bottom = Color3.fromRGB(30, 110, 230), icon = "boost_speed" } } do
			for i, boost in info.list do
				local card = gradientCard(grid, { LayoutOrder = group * 10 + i }, info.top, info.bottom)
				titleText(card, t(info.title), { Size = UDim2.new(1, -54, 0, 28), Position = UDim2.new(0, 8, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Max = 22 })
				uiIcon(info.icon, { Size = UDim2.new(0, 70, 0, 70), Position = UDim2.new(0, 10, 0, 44), ZIndex = 24, Parent = card })
				titleText(card, t("minutes", boost.minutes), { Size = UDim2.new(0.5, 0, 0, 44), Position = UDim2.new(0.45, 0, 0, 56), Max = 34 })
				giftButton(card, { Size = UDim2.new(0, 38, 0, 38), Position = UDim2.new(1, -46, 0, 6) }, info.kind, i, boost)
				priceButton(card, { Size = UDim2.new(0.8, 0, 0, 42), Position = UDim2.new(0.1, 0, 1, -50), Max = 20 }, boost.price, function()
					buy(info.kind, i, boost)
				end)
			end
		end
	end

	local codesSection = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 22 }, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	do
		titleText(codesSection, "— " .. t("codes") .. " —", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 1, TextColor3 = Color3.fromRGB(255, 205, 60), Max = 30, ZIndex = 22 })
		local card = gradientCard(codesSection, { Size = UDim2.new(1, -8, 0, 96), LayoutOrder = 2 }, Color3.fromRGB(110, 190, 255), Color3.fromRGB(40, 90, 210))
		uiIcon("codes", { Size = UDim2.new(0, 76, 0, 76), Position = UDim2.new(0, 10, 0.5, -38), ZIndex = 24, Parent = card })
		local holder = make("Frame", { Size = UDim2.new(1, -320, 0, 54), Position = UDim2.new(0, 96, 0.5, -27), BackgroundColor3 = WHITE, ZIndex = 24, Parent = card }, { corner(14), stroke(INK, 2.5) })
		local box = make("TextBox", {
			Size = UDim2.new(1, -24, 1, -12), Position = UDim2.new(0, 12, 0, 6), BackgroundTransparency = 1, PlaceholderText = t("codeHint"), Text = "",
			TextColor3 = TEXT, FontFace = TITLE, TextScaled = true, ClearTextOnFocus = false, ZIndex = 25, Parent = holder,
		}, { make("UITextSizeConstraint", { MaxTextSize = 24 }) })
		btn(Color3.fromRGB(70, 210, 80), { Size = UDim2.new(0, 200, 0, 54), Position = UDim2.new(1, -212, 0.5, -27), Text = t("redeem"), Max = 22, ZIndex = 24, Parent = card }, function()
			if box.Text ~= "" then
				ActionEv:FireServer("RedeemCode", box.Text)
				box.Text = ""
			end
		end)
	end
	renderShopTab.codes = function(body)
		codesSection.Parent = body
	end

	-- one long column; the rail on the right just scrolls to a section
	local sections = {}
	local railButtons = {}
	local function jumpTo(id: string)
		local section = sections[id]
		local body = shopW.body
		if not section then
			return
		end
		local y = section.AbsolutePosition.Y - body.AbsolutePosition.Y + body.CanvasPosition.Y
		local maxY = math.max(0, body.AbsoluteCanvasSize.Y - body.AbsoluteWindowSize.Y)
		TweenService:Create(body, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { CanvasPosition = Vector2.new(0, math.clamp(y - 4, 0, maxY)) }):Play()
		for tabId, b in railButtons do -- highlight the pressed tab right away
			for _, entry in SHOP_TABS do
				if entry.id == tabId then
					b.BackgroundColor3 = if tabId == id then entry.color else Color3.fromRGB(90, 96, 120)
				end
			end
		end
	end
	local function highlightRail()
		local body = shopW.body
		local current = SHOP_TABS[1].id
		for _, tab in SHOP_TABS do
			local section = sections[tab.id]
			if section and section.AbsolutePosition.Y - body.AbsolutePosition.Y <= 60 then
				current = tab.id
			end
		end
		for id, b in railButtons do
			local tab = nil
			for _, entry in SHOP_TABS do
				if entry.id == id then
					tab = entry
				end
			end
			b.BackgroundColor3 = if id == current and tab then tab.color else Color3.fromRGB(90, 96, 120)
		end
	end
	shopW.body:GetPropertyChangedSignal("CanvasPosition"):Connect(highlightRail)

	renderers[shopW] = function()
		clear(shopRail)
		railButtons = {}
		for order, tab in SHOP_TABS do
			railButtons[tab.id] = btn(Color3.fromRGB(90, 96, 120), { Size = UDim2.new(1, 0, 0, 56), LayoutOrder = order, Text = t(tab.key), Max = 15, ZIndex = 22, Parent = shopRail }, function()
				jumpTo(tab.id)
			end)
		end
		local body = shopW.body
		codesSection.Parent = nil -- survives the clear (keeps what you typed)
		clear(body)
		sections = {}
		for order, tab in SHOP_TABS do
			local section = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, BackgroundTransparency = 1, ZIndex = 21, Parent = body }, {
				make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			})
			sections[tab.id] = section
			renderShopTab[tab.id](section)
		end
		-- empty space at the end: lets the last sections (codes) scroll up to the top too
		make("Frame", { Size = UDim2.new(1, 0, 0, math.max(200, shopW.body.AbsoluteSize.Y - 160)), LayoutOrder = #SHOP_TABS + 1, BackgroundTransparency = 1, Parent = body })
		highlightRail()
		if shopTab then -- opened for a specific section (e.g. from the crate ring)
			local target = shopTab
			shopTab = nil
			task.defer(function()
				RunService.RenderStepped:Wait()
				jumpTo(target)
			end)
		end
	end
end

---------------------------------------------------------------- Trading
do
	local tradeState = nil
	local tradeRequest = nil
	local tradeCountdownEnd: number? = nil
	local tradeInfoKey: string? = nil
	local tradeClosingQuietly = false
	local tradeCountdownLabel: TextLabel? = nil

	renderers[playersW] = function()
		local body = playersW.body
		clear(body)
		local any = false
		for _, other in Players:GetPlayers() do
			if other ~= player then
				any = true
				btn(Color3.fromRGB(255, 140, 60), { Size = UDim2.new(1, -8, 0, 46), Text = t("tradeSend") .. ":  " .. other.DisplayName, Max = 18, ZIndex = 22, Parent = body }, function()
					ActionEv:FireServer("TradeRequest", other.UserId)
					playersW.frame.Visible = false
				end)
			end
		end
		if not any then
			text({ Size = UDim2.new(1, 0, 0, 40), Text = t("tradeNobody"), TextColor3 = MUTED, Max = 16, ZIndex = 22, Parent = body })
		end
	end

	renderers[tradeReqW] = function()
		local body = tradeReqW.body
		clear(body)
		if not tradeRequest then
			return
		end
		text({ Size = UDim2.new(1, 0, 0, 50), Text = t("tradeRequest", tradeRequest.from), FontFace = TITLE, TextWrapped = true, Max = 20, ZIndex = 22, Parent = body })
		local row = make("Frame", { Size = UDim2.new(1, -8, 0, 50), BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		local request = tradeRequest
		btn(MINT, { Size = UDim2.new(0.48, 0, 1, 0), Text = t("accept"), Max = 18, ZIndex = 23, Parent = row }, function()
			ActionEv:FireServer("TradeRespond", request.userId, true)
			tradeReqW.frame.Visible = false
		end)
		btn(RED, { Size = UDim2.new(0.48, 0, 1, 0), Position = UDim2.new(0.52, 0, 0, 0), Text = t("decline"), Max = 18, ZIndex = 23, Parent = row }, function()
			ActionEv:FireServer("TradeRespond", request.userId, false)
			tradeReqW.frame.Visible = false
		end)
	end

	local function tradeCard(parent: Instance, order: number, key: string, count: number, onMinus, onPlus)
		local star, mutation = Items.parse(key)
		if not star then
			return
		end
		local card = make("TextButton", { LayoutOrder = order, Text = "", AutoButtonColor = true, BackgroundColor3 = if tradeInfoKey == key then Color3.fromRGB(220, 236, 255) else WHITE, ZIndex = 23, Parent = parent }, {
			corner(10), stroke(if tradeInfoKey == key then BLUE else INK, 2.5),
		})
		starIcon(star, mutation, { Size = UDim2.new(0, 64, 0, 64), Position = UDim2.new(0.5, -32, 0, 4), ZIndex = 24, Parent = card })
		text({ Size = UDim2.new(1, -6, 0, 18), Position = UDim2.new(0, 3, 0, 70), Text = Lang.item(lang, key), FontFace = TITLE, Max = 13, ZIndex = 24, Parent = card })
		text({ Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0, 3, 0, 88), Text = t("perSecShort", Format.number(Items.income(key))), FontFace = BODY, TextColor3 = MUTED, Max = 12, ZIndex = 24, Parent = card })
		titleText(card, "x" .. count, { Size = UDim2.new(0, 40, 0, 22), Position = UDim2.new(1, -44, 0, 2), Max = 18, ZIndex = 25 })
		card.Activated:Connect(function()
			tradeInfoKey = key -- full info about this star (works for the partner's stars too)
			renderers[tradeW]()
		end)
		if onMinus then
			btn(RED, { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 2, 0, 2), Text = "-", Max = 18, ZIndex = 25, Parent = card }, onMinus)
		end
		if onPlus then
			btn(MINT, { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 2, 0, 2), Text = "+", Max = 18, ZIndex = 25, Parent = card }, onPlus)
		end
	end

	renderers[tradeW] = function()
		local body = tradeW.body
		clear(body)
		if not tradeState then
			return
		end
		body.BackgroundColor3 = Color3.fromRGB(40, 44, 66)
		local function column(order: number, title: string, ready: boolean, offer, mine: boolean)
			local top = if order == 1 then Color3.fromRGB(90, 210, 110) else Color3.fromRGB(90, 160, 255)
			local col = make("Frame", { Size = UDim2.new(0.43, 0, 1, 0), Position = UDim2.new(if order == 1 then 0 else 0.57, 0, 0, 0), BackgroundColor3 = WHITE, ZIndex = 22 }, {
				corner(14), stroke(if ready then Color3.fromRGB(90, 255, 120) else INK, if ready then 5 else 3),
				make("UIGradient", { Color = ColorSequence.new(top, top:Lerp(Color3.new(0, 0, 0), 0.55)), Rotation = 90 }),
			})
			-- name plate + ready tick
			local plate = make("Frame", { Size = UDim2.new(1, -12, 0, 38), Position = UDim2.new(0, 6, 0, 6), BackgroundColor3 = Color3.fromRGB(20, 24, 40), BackgroundTransparency = 0.35, ZIndex = 23, Parent = col }, { corner(10) })
			titleText(plate, title, { Size = UDim2.new(1, -56, 1, 0), Position = UDim2.new(0, 10, 0, 0), TextXAlignment = Enum.TextXAlignment.Left, Max = 22 })
			titleText(plate, if ready then "✓" else "…", { Size = UDim2.new(0, 40, 1, 0), Position = UDim2.new(1, -44, 0, 0), FontFace = Font.fromEnum(Enum.Font.SourceSansBold), TextColor3 = if ready then Color3.fromRGB(90, 255, 120) else Color3.fromRGB(200, 200, 210), Max = 32 })
			local grid = make("Frame", { Size = UDim2.new(1, -12, 1, -54), Position = UDim2.new(0, 6, 0, 50), BackgroundTransparency = 1, ZIndex = 22, Parent = col })
			make("UIGridLayout", { CellSize = UDim2.new(0, 110, 0, 108), CellPadding = UDim2.new(0, 6, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
			local keys = {}
			for key in offer do
				table.insert(keys, key)
			end
			table.sort(keys, function(a, b)
				return Items.rank(a) > Items.rank(b)
			end)
			for i, key in keys do
				tradeCard(grid, i, key, offer[key], if mine then function()
					ActionEv:FireServer("TradeOffer", key, -1)
				end else nil, nil)
			end
			return col
		end
		local top = make("Frame", { Size = UDim2.new(1, -8, 0, 290), LayoutOrder = 1, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		column(1, t("tradeYou"), tradeState.myReady, tradeState.mine, true).Parent = top
		column(2, tradeState.partner, tradeState.theirReady, tradeState.theirs, false).Parent = top
		-- two arrows in the middle: the swap
		local middle = make("Frame", { Size = UDim2.new(0.14, 0, 1, 0), Position = UDim2.new(0.43, 0, 0, 0), BackgroundTransparency = 1, ZIndex = 23, Parent = top })
		if not uiIcon("trade", { Size = UDim2.new(1, -8, 0, 120), Position = UDim2.new(0, 4, 0.5, -60), ZIndex = 24, Parent = middle }) then
			for k, info in { { "→", Color3.fromRGB(90, 230, 110), -56 }, { "←", Color3.fromRGB(90, 170, 255), 6 } } do
				local arrow = titleText(middle, info[1], { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.new(0, 0, 0.5, info[3]), FontFace = Font.fromEnum(Enum.Font.SourceSansBold), TextColor3 = info[2], Max = 64, ZIndex = 24 })
				TweenService:Create(arrow, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.new(0, if k == 1 then 6 else -6, 0.5, info[3]) }):Play()
			end
		end

		-- info about the selected star
		local info = if tradeInfoKey and Items.parse(tradeInfoKey) then t("tradeInfo", Lang.item(lang, tradeInfoKey), Format.number(Items.chance(tradeInfoKey)), Format.number(Items.income(tradeInfoKey)), Format.number(Items.income(tradeInfoKey) * Config.SellMultiplier)) else ""
		text({ Size = UDim2.new(1, -8, 0, 26), LayoutOrder = 2, Text = info, FontFace = TITLE, TextColor3 = BLUE, Max = 17, ZIndex = 22, Parent = body })

		-- ready / countdown / cancel
		local controls = make("Frame", { Size = UDim2.new(1, -8, 0, 52), LayoutOrder = 3, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		btn(if tradeState.myReady then MINT else GREY, { Size = UDim2.new(0.3, 0, 1, 0), Text = "✓  " .. (if tradeState.myReady then t("tradeReady") else t("tradeNotReady")), FontFace = TITLE, Max = 20, ZIndex = 23, Parent = controls }, function()
			ActionEv:FireServer("TradeReady", not tradeState.myReady)
		end)
		tradeCountdownLabel = titleText(controls, "", { Size = UDim2.new(0.36, 0, 1, 0), Position = UDim2.new(0.32, 0, 0, 0), TextColor3 = GOLD, Max = 26, ZIndex = 23 })
		btn(RED, { Size = UDim2.new(0.3, 0, 1, 0), Position = UDim2.new(0.7, 0, 0, 0), Text = "X  " .. t("decline"), Max = 18, ZIndex = 23, Parent = controls }, function()
			ActionEv:FireServer("TradeCancel")
		end)

		-- your catalogue: tap + to add one
		text({ Size = UDim2.new(1, -8, 0, 22), LayoutOrder = 4, Text = t("tradeAdd"), TextColor3 = MUTED, FontFace = BODY_SEMI, Max = 15, ZIndex = 22, Parent = body })
		local inv = make("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(0, 110, 0, 108), CellPadding = UDim2.new(0, 6, 0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = inv })
		for i, key in sortedInventory() do
			local left = (state.inventory[key] or 0) - (tradeState.mine[key] or 0)
			if left > 0 then
				tradeCard(inv, i, key, left, nil, function()
					ActionEv:FireServer("TradeOffer", key, 1)
				end)
			end
		end
	end

	-- closing the trade window cancels the trade
	tradeW.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if not tradeW.frame.Visible and tradeState and not tradeClosingQuietly then
			ActionEv:FireServer("TradeCancel")
		end
	end)

	TradeEv.OnClientEvent:Connect(function(kind: string, info)
		if kind == "request" and type(info) == "table" then
			tradeRequest = info
			open(tradeReqW, true)
		elseif kind == "state" and type(info) == "table" then
			tradeState = info
			tradeCountdownEnd = if info.countdown then os.clock() + info.countdown else nil
			if tradeW.frame.Visible then
				renderers[tradeW]()
			else
				open(tradeW, true)
			end
		elseif kind == "closed" then
			tradeState = nil
			tradeCountdownEnd = nil
			tradeInfoKey = nil
			tradeClosingQuietly = true
			tradeW.frame.Visible = false
			tradeClosingQuietly = false
			if type(info) == "string" then
				showToast(t(info), if info == "tradeDone" then MINT else RED)
			end
		end
	end)

	task.spawn(function()
		while true do
			if tradeCountdownLabel and tradeCountdownLabel.Parent then
				tradeCountdownLabel.Text = if tradeCountdownEnd then t("tradeIn", math.max(0, math.ceil(tradeCountdownEnd - os.clock()))) else ""
			end
			task.wait(0.2)
		end
	end)
end

---------------------------------------------------------------- Crate results: one receipt at a time; even fifty results fit a touch-scroll panel
do
	local queue = {}

	local function showCrateResults(got)
		hud.crateActive = true
		local overlay = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 6, 24),
			BackgroundTransparency = 0.14, Text = "", AutoButtonColor = false, Active = true, ZIndex = 150, Parent = gui })
		local panel = make("Frame", { Size = UDim2.fromScale(0.93, 0.9), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(32, 25, 68), ZIndex = 151, Parent = overlay },
			{ corner(18), stroke(Color3.fromRGB(143, 111, 240), 3), make("UISizeConstraint", { MaxSize = Vector2.new(840, 620) }) })
		titleText(panel, t("crateGot"), { Size = UDim2.new(1, -20, 0, 46), Position = UDim2.fromOffset(10, 4),
			TextColor3 = GOLD, Max = 29, ZIndex = 154 })
		local scroll = make("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -112), Position = UDim2.fromOffset(12, 52),
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
			BackgroundTransparency = 1, ScrollBarImageColor3 = WHITE, ScrollBarThickness = 6, BorderSizePixel = 0, ZIndex = 152, Parent = panel },
			{ make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }) })
		local layout = make("UIGridLayout", { CellPadding = UDim2.fromOffset(8, 8),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		local function resize()
			local cols, cell = hud.policy.crateGrid(math.max(1, scroll.AbsoluteSize.X - 12), #got)
			layout.FillDirectionMaxCells = cols
			layout.CellSize = UDim2.fromOffset(cell, math.clamp(cell + 16, 86, 132))
		end
		scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
		resize()

		local best = 1
		for i = 2, #got do
			if Items.chance(got[i]) > Items.chance(got[best]) then
				best = i
			end
		end
		for i, key in got do
			local star, mutation = Items.parse(key)
			if star then
				local top = i == best
				local tile = make("Frame", { LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(60, 44, 107), ZIndex = 153, Parent = scroll },
					{ corner(10), stroke(if top then GOLD else INK, if top then 3 else 2) })
				starIcon(star, mutation, { Size = UDim2.fromScale(0.72, 0.53), AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0.04), ZIndex = 154, Parent = tile })
				text({ Size = UDim2.new(1, -8, 0.19, 0), Position = UDim2.new(0, 4, 0.57, 0),
					Text = Lang.item(lang, key), FontFace = TITLE, TextColor3 = WHITE, Max = 17, ZIndex = 154, Parent = tile })
				text({ Size = UDim2.new(1, -8, 0.16, 0), Position = UDim2.new(0, 4, 0.78, 0),
					Text = t("oneIn", Format.number(Items.chance(key))), TextColor3 = if top then GOLD else WHITE, Max = 14, ZIndex = 154, Parent = tile })
			end
		end
		if not hud.reduceMotion() then
			local scale = make("UIScale", { Scale = 0.94, Parent = panel })
			TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
		end
		playSfx(Config.Sounds.Rebirth, 0.6)
		local dismissed = false
		btn(Color3.fromRGB(87, 67, 151), { Size = UDim2.fromOffset(136, 48), AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6), Text = t("close"), Max = 20, ZIndex = 154, Parent = panel }, function()
			if dismissed then
				return
			end
			dismissed = true
			overlay:Destroy()
			hud.crateActive = false
			if not hud.playNextCrate() then
				hud.resumeReveal()
			end
		end)
	end

	function hud.playNextCrate(): boolean
		if hud.crateActive or hud.revealActive or #queue == 0 then
			return false
		end
		showCrateResults(table.remove(queue, 1))
		return true
	end

	CrateEv.OnClientEvent:Connect(function(got)
		if type(got) ~= "table" or #got == 0 then
			return
		end
		lastCrate = got
		shopW.frame.Visible = false
		table.insert(queue, got)
		hud.playNextCrate()
	end)

	OpenWindowEv.OnClientEvent:Connect(function(name: string, info)
		if name == "forge" then
			open(forgeW, true)
		elseif name == "hole" then
			open(holeW, true)
		elseif name == "elevator" and type(info) == "table" then
			elevatorInfo = info
			open(elevatorW, true)
		end
	end)

	-- Cash readout
	task.spawn(function()
		local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash")
		-- the number rolls smoothly to the new value
		local shown = Instance.new("NumberValue")
		shown.Value = cash.Value
		shown.Changed:Connect(function()
			cashValue.Text = Format.number(shown.Value)
		end)
		cash.Changed:Connect(function()
			TweenService:Create(shown, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Value = cash.Value }):Play()
		end)
		cashValue.Text = Format.number(cash.Value)
	end)
end

---------------------------------------------------------------- World text, prompts, location windows (2x a second)
do
	local function partAt(path: { string }): BasePart?
		local node: Instance? = workspace
		for _, name in path do
			node = node and node:FindFirstChild(name)
		end
		return if node and node:IsA("BasePart") then node else nil
	end

	local function distanceTo(part: BasePart?): number
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not part then
			return math.huge
		end
		return (root.Position - part.Position).Magnitude
	end

	task.spawn(function()
		while true do
			for _, label in CollectionService:GetTagged("WorldText") do
				local owner = label:GetAttribute("Owner")
				if owner ~= nil then
					label.Text = if owner ~= "" then t("signPlot", owner, Format.number(label:GetAttribute("Income") or 0)) .. "\n" .. t("likesShort", label:GetAttribute("Likes") or 0) else t("signFree")
				else
					label.Text = t(label:GetAttribute("LangKey") or "")
				end
			end
			for _, prompt in CollectionService:GetTagged("WorldPrompt") do
				prompt.ActionText = t(prompt:GetAttribute("LangKey") or "")
				local objKey = prompt:GetAttribute("ObjKey")
				prompt.ObjectText = if objKey then t(objKey) else ""
				local plotIndex = prompt:GetAttribute("Plot")
				if plotIndex then
					local plotFolder = prompt:FindFirstAncestor("Plot" .. plotIndex)
					local ownerId = plotFolder and plotFolder:GetAttribute("OwnerId") or 0
					if prompt:GetAttribute("NotOwner") then
						prompt.Enabled = ownerId ~= 0 and ownerId ~= player.UserId -- likes: only other people's museums
					else
						prompt.Enabled = ownerId == player.UserId
					end
				end
			end
			-- crate ring at spawn: walking in opens the crate shop
			local crateZone = CollectionService:GetTagged("CrateZone")[1]
			if crateZone and crateZone:IsA("BasePart") then
				local d = distanceTo(crateZone)
				if d < 9 and not crateInZone then
					crateInZone = true
					if state and not buildMode then
						shopTab = "featured"
						open(shopW, true)
					end
				elseif d > 14 and crateInZone then
					crateInZone = false
				end
			end
			-- daily chest zone
			local chest = CollectionService:GetTagged("DailyChest")[1]
			local chestBody = chest and chest:FindFirstChild("Body")
			if chestBody then
				local d = distanceTo(chestBody)
				if d < 10 and not dailyInZone then
					dailyInZone = true
					setLid(true)
					if state then
						open(dailyW, true)
					end
				elseif d > 16 and dailyInZone then
					dailyInZone = false
					setLid(false)
					dailyW.frame.Visible = false
				end
			end
			if dailyW.frame.Visible and dailyButton and state then
				local now = workspace:GetServerTimeNow()
				local _, ready = dailyNext(now)
				if not ready then
					dailyButton.Text = t("dailyWait", Format.time(Config.DailyCooldown - (now - (state.daily and state.daily.last or 0))))
				end
			end
			updateTutorial()

			if buildMode then
				if not nearMyPlot() then
					setBuildMode(false)
					showToast(t("farFromPlot"))
				else
					refreshMarkers()
				end
			end
			if isOpen(forgeW) and distanceTo(partAt({ "Map", "Forge", "ForgeTable" })) > Config.ForgeReach + 6 then
				forgeW.frame.Visible = false
			end
			if isOpen(holeW) and distanceTo(partAt({ "Map", "BlackHoleIsland", "Altar" })) > Config.AltarReach + 6 then
				holeW.frame.Visible = false
			end

			local remaining = (ReplicatedStorage:GetAttribute("ShowerEndsAt") or 0) - workspace:GetServerTimeNow()
			-- star shower + bought boosts with their timers
			local banner = {}
			if remaining > 0 then
				table.insert(banner, t("shower", Config.ShowerLuck, Format.time(remaining)))
			end
			local now = workspace:GetServerTimeNow()
			if state and (state.boostLuckUntil or 0) > now then
				table.insert(banner, t("luckActive", Format.time(state.boostLuckUntil - now)))
			end
			if state and (state.boostSpeedUntil or 0) > now then
				table.insert(banner, t("speedActive", Format.time(state.boostSpeedUntil - now)))
			end
			showerBanner.Text = table.concat(banner, "   ·   ")
			task.wait(0.5)
		end
	end)

	-- Auto roll
	task.spawn(function()
		while true do
			if autoRoll and canAutoRoll() and not rolling then
				task.spawn(doRoll)
			end
			task.wait(0.1)
		end
	end)
end

---------------------------------------------------------------- Rarest find over every player's head
do
	local headTags: { [Player]: { gui: BillboardGui, label: TextLabel, best: string? } } = {}
	task.spawn(function()
		while true do
			for _, other in Players:GetPlayers() do
				local character = other.Character
				local head = character and character:FindFirstChild("Head")
				local best = other:GetAttribute("Best")
				local tag = headTags[other]
				if head and type(best) == "string" and best ~= "" then
					if not tag or tag.gui.Adornee ~= head then
						if tag then
							tag.gui:Destroy()
						end
						local billboard = make("BillboardGui", {
							Adornee = head, Size = UDim2.new(5, 0, 0.55, 0), StudsOffset = Vector3.new(0, 2.2, 0), MaxDistance = 60,
							LightInfluence = 0, ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui"),
						})
						tag = { gui = billboard, label = text({ Size = UDim2.new(1, 0, 1, 0), Text = "", FontFace = TITLE, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 14, Parent = billboard }), best = nil }
						headTags[other] = tag
					end
					if tag.best ~= best .. lang .. tostring(other:GetAttribute("VIP")) then
						local star = Items.parse(best)
						tag.label.Text = (if other:GetAttribute("VIP") then "[VIP] " else "") .. Lang.item(lang, best) .. "  " .. t("oneIn", Format.number(Items.chance(best)))
						tag.label.TextColor3 = if star then star.color:Lerp(WHITE, 0.2) else WHITE
						tag.best = best .. lang .. tostring(other:GetAttribute("VIP"))
					end
				elseif tag then
					tag.gui:Destroy()
					headTags[other] = nil
				end
			end
			for other, tag in headTags do
				if not other.Parent then
					tag.gui:Destroy()
					headTags[other] = nil
				end
			end
			task.wait(1)
		end
	end)
end

---------------------------------------------------------------- Black Hole island: orbit + falling meteors (client-side = smooth)
do
	local orbits = {}
	local function trackOrbit(model: Instance)
		if model:IsA("Model") then
			orbits[model] = { center = model:GetAttribute("Center"), angle = math.random() * 6 }
		end
	end
	for _, model in CollectionService:GetTagged("Orbit") do
		trackOrbit(model)
	end
	CollectionService:GetInstanceAddedSignal("Orbit"):Connect(trackOrbit)
	RunService.RenderStepped:Connect(function(dt)
		for model, info in orbits do
			if model.Parent and typeof(info.center) == "Vector3" then
				info.angle += dt * 0.35
				model:PivotTo(CFrame.new(info.center) * CFrame.Angles(math.rad(12), info.angle, 0))
			else
				orbits[model] = nil
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(math.random(25, 50) / 10)
			local target = CollectionService:GetTagged("MeteorTarget")[1]
			if target and target:IsA("BasePart") and workspace.CurrentCamera and (workspace.CurrentCamera.CFrame.Position - target.Position).Magnitude < 400 then
				local a = math.random() * math.pi * 2
				local start = target.Position + Vector3.new(math.cos(a) * 110, math.random(50, 90), math.sin(a) * 110)
				local meteor = make("Part", {
					Shape = Enum.PartType.Ball, Size = Vector3.one * (2 + math.random() * 1.5), CFrame = CFrame.new(start), Anchored = true,
					CanCollide = false, CanQuery = false, CanTouch = false, Material = Enum.Material.Basalt, Color = Color3.fromRGB(60, 40, 40), Parent = workspace,
				})
				make("Fire", { Heat = 15, Size = 8, Color = Color3.fromRGB(255, 120, 40), SecondaryColor = Color3.fromRGB(255, 230, 140), Parent = meteor })
				local a0 = make("Attachment", { Position = Vector3.new(0, 1, 0), Parent = meteor })
				local a1 = make("Attachment", { Position = Vector3.new(0, -1, 0), Parent = meteor })
				make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 1.2, LightEmission = 1, FaceCamera = true, WidthScale = NumberSequence.new(1, 0),
					Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 120, 40)), Transparency = NumberSequence.new(0, 1), Parent = meteor })
				local flight = TweenService:Create(meteor, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = target.CFrame })
				flight:Play()
				flight.Completed:Connect(function()
					local burst = make("ParticleEmitter", {
						Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(176, 110, 255)),
						LightEmission = 1, Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(15, 30), SpreadAngle = Vector2.new(180, 180), Rate = 0,
						Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }), Parent = meteor,
					})
					meteor.Transparency = 1
					for _, child in meteor:GetChildren() do
						if child:IsA("Fire") then
							child.Enabled = false
						end
					end
					burst:Emit(60)
					task.delay(2, function()
						meteor:Destroy()
					end)
				end)
			end
		end
	end)
end

---------------------------------------------------------------- Spinning star models on plots
do
	local starModels: { [Model]: { base: CFrame, spin: number, phase: number } } = {}
	local function trackModel(model: Instance)
		if model:IsA("Model") then
			starModels[model] = { spin = math.rad(model:GetAttribute("Spin") or 30), phase = math.random() * 6 }
		end
	end
	for _, model in CollectionService:GetTagged("StarModel") do
		trackModel(model)
	end
	CollectionService:GetInstanceAddedSignal("StarModel"):Connect(trackModel)
	CollectionService:GetInstanceRemovedSignal("StarModel"):Connect(function(model)
		starModels[model :: Model] = nil
	end)

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local now = os.clock()
		local eye = camera.CFrame.Position
		for model, info in starModels do
			local base = model:GetAttribute("Base")
			if typeof(base) == "CFrame" and model.PrimaryPart and model.Parent and (base.Position - eye).Magnitude < 160 then
				info.base = base
				local bob = math.sin(now * 1.6 + info.phase) * 0.25
				model:PivotTo(info.base * CFrame.Angles(0, now * info.spin, 0) + Vector3.new(0, bob, 0))
			end
		end
	end)
end

---------------------------------------------------------------- Pets: little planets orbiting every player
do
	local folder = Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = workspace
	local views: { [Player]: { attr: string, models: { Model } } } = {}

	local function part(props)
		props.Anchored = true
		props.CanCollide = false
		props.CanQuery = false
		props.CanTouch = false
		props.CastShadow = false
		return make("Part", props)
	end

	-- about a third of a museum star: a glowing core in a glass shell, rings and sparkles for mutated ones
	local function petModel(key: string): Model?
		local star, mutation = Items.parse(key)
		if not star then
			return nil
		end
		local model = Instance.new("Model")
		model.Name = key
		local core = part({ Name = "Core", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Material = Enum.Material.Neon, Color = star.color, Parent = model })
		part({ Name = "Shell", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Material = Enum.Material.Glass, Color = star.color:Lerp(Color3.new(1, 1, 1), 0.35), Transparency = 0.55, Parent = model })
		make("PointLight", { Color = star.color, Range = 6, Brightness = 0.8, Parent = core })
		if mutation.index >= 2 then
			make("ParticleEmitter", {
				Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(mutation.color), LightEmission = 1,
				Rate = 6, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.5, 1.2), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.25, 0), Parent = core,
			})
		end
		if mutation.index >= 3 then -- Golden and up get a planet ring
			part({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, 2.3, 2.3), CFrame = CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(25), 0, 0), Material = Enum.Material.Neon, Color = mutation.color, Transparency = 0.25, Parent = model })
		end
		model.PrimaryPart = core
		model.Parent = folder
		return model
	end

	local function rebuild(other: Player, attr: string)
		local view = views[other]
		if view then
			for _, model in view.models do
				model:Destroy()
			end
		end
		view = { attr = attr, models = {} }
		views[other] = view
		for key in string.gmatch(attr, "[^,]+") do
			local model = petModel(key)
			if model then
				table.insert(view.models, model)
			end
		end
	end

	Players.PlayerRemoving:Connect(function(other)
		local view = views[other]
		if view then
			for _, model in view.models do
				model:Destroy()
			end
			views[other] = nil
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, other in Players:GetPlayers() do
			local attr = other:GetAttribute("Pets") or ""
			local view = views[other]
			if not view or view.attr ~= attr then
				rebuild(other, attr)
				view = views[other]
			end
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local count = #view.models
			for i, model in view.models do
				if root then
					local a = now * 1.2 + (i - 1) / count * math.pi * 2
					local pos = root.Position + Vector3.new(math.cos(a) * 3.4, 1.6 + math.sin(now * 2.2 + i) * 0.35, math.sin(a) * 3.4)
					model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, now * 2, 0))
				else
					model:PivotTo(CFrame.new(0, -500, 0))
				end
			end
		end
	end)
end

---------------------------------------------------------------- Expeditions (window opened at the launch pad)
do
	local expeditionW = window("expTitle", "center", { Size = UDim2.new(0.42, 0, 0.66, 0), Position = UDim2.new(0.29, 0, 0.16, 0) })
	if uiIcon("expedition", { Size = UDim2.new(0, 72, 0, 72), Position = UDim2.new(0, -18, 0, -86), Rotation = -8, ZIndex = 27, Parent = expeditionW.frame }) then
		expeditionW.title.Position = UDim2.new(0, 60, 0, -62)
		expeditionW.title.Size = UDim2.new(1, -136, 0, 50)
	end
	local picked: { string } = {}
	local hours = Config.Expedition.hours[1]
	local timerLabel: TextLabel? = nil
	local claimButton: TextButton? = nil

	local function tripSeconds(h: number): number
		return if RunService:IsStudio() then h * Config.Expedition.studioSecondsPerHour else h * 3600
	end

	local function title(parent: Instance, value: string, order: number, color: Color3?, size: number?)
		local label = text({ Size = UDim2.new(1, -8, 0, size or 30), LayoutOrder = order, Text = value, FontFace = TITLE, TextColor3 = color or WHITE, TextWrapped = true, Max = 20, ZIndex = 22, Parent = parent })
		make("UIStroke", { Color = INK, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = label })
		return label
	end

	local function iconRow(parent: Instance, order: number, keys: { string }, onTap)
		local strip = make("Frame", { Size = UDim2.new(1, -8, 0, 70), LayoutOrder = order, BackgroundTransparency = 1, ZIndex = 22, Parent = parent })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = strip })
		for i = 1, Config.Expedition.maxStars do
			local key = keys[i]
			local slot = make("TextButton", { Size = UDim2.new(0, 64, 0, 64), LayoutOrder = i, Text = "", AutoButtonColor = onTap ~= nil, BackgroundColor3 = Color3.fromRGB(30, 40, 80), ZIndex = 23, Parent = strip }, {
				make("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(if key then Color3.fromRGB(120, 200, 255) else Color3.fromRGB(70, 80, 120), 2.5),
			})
			local star, mutation = Items.parse(key)
			if star then
				starIcon(star, mutation, { Size = UDim2.new(0.86, 0, 0.86, 0), Position = UDim2.new(0.07, 0, 0.07, 0), ZIndex = 24, Parent = slot })
				if onTap then
					slot.Activated:Connect(function()
						onTap(i)
					end)
				end
			end
		end
	end

	renderers[expeditionW] = function()
		local body = expeditionW.body
		clear(body)
		body.BackgroundColor3 = Color3.fromRGB(24, 32, 66)
		timerLabel, claimButton = nil, nil
		local trip = state and state.expedition
		if trip then
			title(body, t("expAway"), 1, Color3.fromRGB(150, 210, 255))
			iconRow(body, 2, trip.items, nil)
			timerLabel = title(body, "", 3, GOLD, 40)
			local controls = make("Frame", { Size = UDim2.new(1, -8, 0, 54), LayoutOrder = 4, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
			claimButton = btn(GREY, { Size = UDim2.new(0.48, 0, 1, 0), Text = t("expClaim"), Max = 22, ZIndex = 23, Parent = controls }, function()
				ActionEv:FireServer("ExpeditionClaim")
			end)
			btn(RED, { Size = UDim2.new(0.48, 0, 1, 0), Position = UDim2.new(0.52, 0, 0, 0), Text = t("expCancel"), Max = 16, ZIndex = 23, Parent = controls }, function()
				ActionEv:FireServer("ExpeditionCancel")
			end)
			return
		end

		title(body, t("expHint", Config.Expedition.maxStars), 1, Color3.fromRGB(200, 215, 255), 44)
		-- how long
		local hoursRow = make("Frame", { Size = UDim2.new(1, -8, 0, 48), LayoutOrder = 2, BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		make("UIGridLayout", { CellSize = UDim2.new(1 / #Config.Expedition.hours, -6, 1, 0), CellPadding = UDim2.new(0, 6, 0, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = hoursRow })
		for i, h in Config.Expedition.hours do
			btn(if h == hours then Color3.fromRGB(80, 160, 255) else Color3.fromRGB(80, 88, 120), { LayoutOrder = i, Text = t("expHours", h), Max = 20, ZIndex = 23, Parent = hoursRow }, function()
				hours = h
				renderers[expeditionW]()
			end)
		end
		-- picked stars (tap to remove)
		title(body, t("expPick", #picked, Config.Expedition.maxStars), 3, WHITE, 26)
		iconRow(body, 4, picked, function(i)
			table.remove(picked, i)
			renderers[expeditionW]()
		end)
		local income = 0
		for _, key in picked do
			income += Items.income(key)
		end
		title(body, t("expEstimate", Format.number(math.floor(income * hours * 3600 * Config.Expedition.cashFactor))), 5, Color3.fromRGB(120, 255, 140), 26)
		btn(if #picked > 0 then Color3.fromRGB(70, 200, 90) else GREY, { Size = UDim2.new(1, -8, 0, 54), LayoutOrder = 6, Text = t("expStart"), Max = 24, ZIndex = 22, Parent = body }, function()
			if #picked > 0 then
				ActionEv:FireServer("ExpeditionStart", picked, hours)
				picked = {}
			end
		end)
		-- your stars
		local used = {}
		for _, key in picked do
			used[key] = (used[key] or 0) + 1
		end
		for order, key in sortedInventory() do
			local left = (state.inventory[key] or 0) - (used[key] or 0)
			if left > 0 then
				itemRow(body, 10 + order, key, "x" .. left .. "   " .. t("perSecShort", Format.number(Items.income(key)))).Activated:Connect(function()
					if #picked < Config.Expedition.maxStars then
						table.insert(picked, key)
						renderers[expeditionW]()
					end
				end)
			end
		end
	end

	OpenWindowEv.OnClientEvent:Connect(function(name: string)
		if name == "expedition" then
			picked = {}
			open(expeditionW, true)
		end
	end)

	-- countdown + close when walking away
	task.spawn(function()
		while true do
			task.wait(0.5)
			local trip = state and state.expedition
			if timerLabel and timerLabel.Parent and trip then
				local left = trip.start + tripSeconds(trip.hours) - workspace:GetServerTimeNow()
				timerLabel.Text = if left <= 0 then t("expReady") else t("expLeft", Format.time(math.ceil(left)))
				if claimButton then
					claimButton.BackgroundColor3 = if left <= 0 then Color3.fromRGB(70, 200, 90) else GREY
				end
			end
			if expeditionW.frame.Visible then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local pad = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Hub") and workspace.Map.Hub:FindFirstChild("LaunchPad")
				if root and pad and (root.Position - pad.Position).Magnitude > Config.Expedition.reach + 8 then
					expeditionW.frame.Visible = false
				end
			end
		end
	end)
end

---------------------------------------------------------------- Star Union portal (everyone fills it together -> x3 luck for the server)
do
	local unionW = window("unionTitle", "center", { Size = UDim2.new(0.42, 0, 0.66, 0), Position = UDim2.new(0.29, 0, 0.16, 0) })
	if uiIcon("union", { Size = UDim2.new(0, 72, 0, 72), Position = UDim2.new(0, -18, 0, -86), Rotation = -8, ZIndex = 27, Parent = unionW.frame }) then
		unionW.title.Position = UDim2.new(0, 60, 0, -62)
		unionW.title.Size = UDim2.new(1, -136, 0, 50)
	end
	local meterFill: Frame? = nil
	local meterText: TextLabel? = nil

	local function updateMeter()
		if not meterFill or not meterFill.Parent or not meterText then
			return
		end
		local now = workspace:GetServerTimeNow()
		local points = ReplicatedStorage:GetAttribute("UnionPoints") or 0
		local target = math.max(1, ReplicatedStorage:GetAttribute("UnionTarget") or 1)
		local endsAt = ReplicatedStorage:GetAttribute("UnionEndsAt") or 0
		local readyAt = ReplicatedStorage:GetAttribute("UnionReadyAt") or 0
		if now < endsAt then
			meterFill.Size = UDim2.new(1, 0, 1, 0)
			meterText.Text = t("unionActive", Config.Union.luck, Format.time(math.ceil(endsAt - now)))
		elseif now < readyAt then
			meterFill.Size = UDim2.new(0, 0, 1, 0)
			meterText.Text = t("unionResting", Format.time(math.ceil(readyAt - now)))
		else
			meterFill.Size = UDim2.new(math.clamp(points / target, 0, 1), 0, 1, 0)
			meterText.Text = points .. " / " .. target
		end
	end

	renderers[unionW] = function()
		local body = unionW.body
		clear(body)
		body.BackgroundColor3 = Color3.fromRGB(34, 22, 66)
		local hint = text({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1, Text = t("unionHint", Config.Union.luck, Format.time(Config.Union.duration)), TextColor3 = Color3.fromRGB(215, 200, 255), FontFace = BODY_SEMI, TextWrapped = true, Max = 15, ZIndex = 21, Parent = body })
		hint.TextXAlignment = Enum.TextXAlignment.Left
		local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 2, BackgroundColor3 = Color3.fromRGB(20, 12, 40), ZIndex = 21, Parent = body }, { corner(12), stroke(Color3.fromRGB(200, 130, 255), 3) })
		meterFill = make("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 22, Parent = bar }, {
			corner(12), make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 80, 255), Color3.fromRGB(255, 120, 220)) }),
		})
		meterText = text({ Size = UDim2.new(1, 0, 1, 0), Text = "", FontFace = TITLE, TextColor3 = WHITE, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Max = 20, ZIndex = 23, Parent = bar })
		updateMeter()
		-- your stars: tap = 1, ALL = every copy
		for order, key in sortedInventory() do
			local r = itemRow(body, 10 + order, key, t("unionPoints", Config.UnionPoints(Items.chance(key))))
			r.Activated:Connect(function()
				ActionEv:FireServer("UnionGive", key, 1)
			end)
			btn(Color3.fromRGB(200, 90, 230), { Size = UDim2.new(0, 70, 0, 36), Position = UDim2.new(1, -140, 0, 11), Text = t("unionAll"), Max = 15, ZIndex = 23, Parent = r }, function()
				ActionEv:FireServer("UnionGive", key, state.inventory[key] or 0)
			end)
		end
	end

	OpenWindowEv.OnClientEvent:Connect(function(name: string)
		if name == "union" then
			open(unionW, true)
		end
	end)
	for _, attr in { "UnionPoints", "UnionTarget", "UnionEndsAt", "UnionReadyAt" } do
		ReplicatedStorage:GetAttributeChangedSignal(attr):Connect(updateMeter)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			updateMeter()
			if unionW.frame.Visible then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude > 44 then
					unionW.frame.Visible = false
				end
			end
		end
	end)
end

---------------------------------------------------------------- Chat: super-rare finds (this server and every other server)
do
	local TextChatService = game:GetService("TextChatService")
	local StarterGui = game:GetService("StarterGui")
	RareChatEv.OnClientEvent:Connect(function(name: string, key: string, chance: number, sameServer: boolean)
		local star, mutation = Items.parse(key)
		if not star then
			return
		end
		local color = if mutation and mutation.id ~= "normal" then mutation.color else star.color
		local message = Lang.t(lang, if sameServer then "chatRareHere" else "chatRareGlobal", name, Lang.item(lang, key), Format.number(chance))
		-- rainbow text: every letter its own colour (red -> yellow -> green -> blue -> purple)
		local escaped = (message:gsub("[<>&]", "")) -- no markup characters inside the rainbow
		local parts, i, count = {}, 0, utf8.len(message) or 1
		for _, code in utf8.codes(escaped) do
			local ch = utf8.char(code)
			if ch == " " then
				table.insert(parts, ch)
			else
				local c = Color3.fromHSV((i / math.max(count, 1)) * 0.8 % 1, 0.85, 1)
				table.insert(parts, string.format('<font color="#%02X%02X%02X">%s</font>', math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255), ch))
			end
			i += 1
		end
		local rich = "<b>" .. table.concat(parts) .. "</b>"
		local _ = color
		local ok = pcall(function()
			local channel = TextChatService:WaitForChild("TextChannels", 5):WaitForChild("RBXGeneral", 5)
			channel:DisplaySystemMessage(rich)
		end)
		if not ok then -- legacy chat
			pcall(StarterGui.SetCore, StarterGui, "ChatMakeSystemMessage", { Text = message, Color = color, Font = Enum.Font.GothamBold })
		end
	end)
end

---------------------------------------------------------------- Phone / small screens: shrink the HUD and move pieces apart
do
	local scales = {}
	local function scaleOf(frame: GuiObject?)
		if not frame then
			return nil
		end
		if not scales[frame] then
			scales[frame] = make("UIScale", { Parent = frame })
		end
		return scales[frame]
	end
	local function hideBehindWindows()
		hud.windowOpen = false
		for _, w in windows do
			if w.frame.Visible then
				hud.windowOpen = true
				break
			end
		end
		local hide = hud.policy.hideHud(hud.phone == true, hud.windowOpen)
		for _, frame in { hud.header, hud.corner, luckyBar, hud.left, hud.right, settingsButton, telescope } do
			if frame then
				frame.Visible = not hide
			end
		end
		if hud.windowOpen then
			tutorialCard.Visible = false
		end
	end
	local function layoutHud()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local vp = if gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.Y > 0 then gui.AbsoluteSize else camera.ViewportSize
		local s = math.clamp(math.min(vp.Y / 760, vp.X / 1400), 0.45, 1)
		local phone = s < 0.8 and UserInputService.TouchEnabled
		local mode = state and state.settings and state.settings.uiMode
		if mode == "pc" then
			s, phone = 1, false
		elseif mode == "phone" then
			s, phone = math.min(s, 0.6), true
		end
		-- windows: on phones they get a bigger share of the screen, and everything inside is drawn on a
		-- desktop-sized canvas that a UIScale shrinks (so nothing inside overflows or gets cut off)
		local ws = math.clamp(s * 1.12, 0.5, 1)
		local closeSide = hud.policy.tapSide(58, ws)
		for _, w in windows do
			if not w.base then
				w.base = { Size = w.frame.Size, Position = w.frame.Position, AnchorPoint = w.frame.AnchorPoint, titleSize = w.title.Size, titlePosition = w.title.Position }
			end
			if phone then
				local sz = w.base.Size
				local width = math.clamp(sz.X.Scale * 1.5, 0.56, 0.84)
				local height, centerY = hud.policy.phoneWindow(math.max(1, vp.Y), math.clamp(sz.Y.Scale * 1.3, 0.62, 0.78), closeSide * ws)
				w.fit = ws
				w.frame.AnchorPoint = Vector2.new(0.5, 0.5)
				w.frame.Position = UDim2.fromScale(0.5, centerY)
				w.frame.Size = UDim2.new(width / ws, 0, height / ws, 0)
				w.close.Size = UDim2.fromOffset(closeSide, closeSide)
				w.close.AnchorPoint = Vector2.new(1, 1)
				w.close.Position = UDim2.new(1, 0, 0, -4)
				w.title.Position = UDim2.new(0, 4, 0, -62)
				w.title.Size = UDim2.new(1, -closeSide - 14, 0, 50)
				if w.titleIcon then
					w.titleIcon.Visible = false
				end
			else
				w.fit = 1
				w.frame.AnchorPoint = w.base.AnchorPoint
				w.frame.Position = w.base.Position
				w.frame.Size = w.base.Size
				w.close.Size = UDim2.fromOffset(58, 58)
				w.close.AnchorPoint = Vector2.zero
				w.close.Position = UDim2.new(1, -36, 0, -50)
				w.title.Position = w.base.titlePosition
				w.title.Size = w.base.titleSize
				if w.titleIcon then
					w.titleIcon.Visible = true
				end
			end
			w.scale.Scale = w.fit
		end
		hud.layoutUpgrades()
		for _, frame in { hud.header, hud.corner, hud.left, hud.right, telescope, luckyBar, tutorialCard, settingsButton, adminButton, hud.buildPanel, hud.buildBottom } do
			local scale = scaleOf(frame)
			if scale then
				scale.Scale = s
			end
		end
		luckyBar.Position = UDim2.new(0.5, 0, 0, 8 + 64 * s)
		local helpScale = if phone then math.max(s, 0.75) else s
		scaleOf(tutorialCard).Scale = helpScale
		tutorialCard.AnchorPoint = Vector2.new(if phone then 0.5 else 0, 0.5)
		tutorialCard.Position = if phone then UDim2.fromScale(0.5, 0.43) else UDim2.new(0, 16 + 88 * s, 0.42, 0)
		local dismissSize = if phone then hud.policy.tapSide(30, helpScale) else 30
		hud.tutorialClose.Size = UDim2.fromOffset(dismissSize, dismissSize)
		tutorialTitle.Size = UDim2.new(1, -dismissSize - 8, 0, 24)
		tutorialText.Size = UDim2.new(1, if phone then -dismissSize - 8 else 0, 0, 62)
		tutorialNext.Size = UDim2.fromOffset(130, if phone then hud.policy.tapSide(36, helpScale) else 36)
		settingsButton.Position = UDim2.new(0, 16, 0, if phone then 60 else 64)
		adminButton.Position = UDim2.new(0, 16 + 52 * s, 0, if phone then 60 else 64)
		if hud.left then
			hud.left.Position = UDim2.new(0, 16, if phone then 0.55 else 0.45, 0)
		end
		if hud.corner then
			if phone then
				-- the thumbstick lives bottom-left on phones: cash/rolls go to the top right instead
				hud.corner.AnchorPoint = Vector2.new(1, 0)
				hud.corner.Position = UDim2.new(1, -(28 + 72 * s), 0, 8)
			else
				hud.corner.AnchorPoint = Vector2.new(0, 1)
				hud.corner.Position = UDim2.new(0, 14, 1, -10)
			end
		end
		-- phones: the run button sits LEFT of the jump button (not under it)
		pcall(ContextActionService.SetPosition, ContextActionService, "Sprint", if phone then UDim2.new(1, -230, 1, -95) else UDim2.new(1, -170, 1, -170))
		hud.phone = phone
		hideBehindWindows()
		hud.resizeRewards()
	end
	for _, w in windows do
		w.frame:GetPropertyChangedSignal("Visible"):Connect(hideBehindWindows)
	end
	hud.relayout = layoutHud
	local viewportConnection: RBXScriptConnection? = nil
	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layoutHud)
		end
		layoutHud()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutHud)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()
end
