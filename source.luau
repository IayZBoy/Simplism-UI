-- Services
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

-- Instances
local player = Players.LocalPlayer
local playerGui = (gethui and gethui()) or game:GetService("CoreGui") or player:WaitForChild("PlayerGui")

-- Common variables
local UD2_N = UDim2.new
local C3_FRGB = Color3.fromRGB

local Library = {}

local DOCK_TAP_SLOP = 10
local DOCK_MOUSE_SLOP = 5

local HapticService = nil
pcall(function()
	HapticService = game:GetService("HapticService")
end)

local HapticState = { Enabled = true, Sequence = 0, LastSelect = 0 }

-- Each pulse is { delay, duration, intensity }. Mobile vibration support differs between
-- devices, so playback never checks IsVibrationSupported and every call is wrapped in pcall.
local HAPTIC_PATTERNS = {
	Grab = { { 0, 0.03, 0.4 } },
	Tick = { { 0, 0.02, 0.3 } },
	Select = { { 0, 0.015, 0.25 } },
	Undock = { { 0, 0.09, 1 } },
	Dock = { { 0, 0.04, 0.7 }, { 0.07, 0.05, 0.9 } },
}

local function SetHapticMotor(intensity)
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Touch, Enum.VibrationMotor.Large, intensity)
	end)
end

local function PlayHaptic(name)
	if not HapticState.Enabled or not HapticService or not UserInputService.TouchEnabled then
		return
	end
	local pattern = HAPTIC_PATTERNS[name]
	if not pattern then
		return
	end
	if name == "Select" then
		local now = os.clock()
		if now - HapticState.LastSelect < 0.08 then
			return
		end
		HapticState.LastSelect = now
	end
	for _, pulse in pattern do
		local delay, duration, intensity = pulse[1], pulse[2], pulse[3]
		local function pulseOn()
			HapticState.Sequence += 1
			local id = HapticState.Sequence
			SetHapticMotor(intensity)
			task.delay(duration, function()
				if HapticState.Sequence == id then
					SetHapticMotor(0)
				end
			end)
		end
		if delay <= 0 then
			pulseOn()
		else
			task.delay(delay, pulseOn)
		end
	end
end

local ActiveWindows = {}
local GlobalMaidList = {}
local PopoutMemory = setmetatable({}, { __mode = "k" })
local SectionOrder = 0
local NotifyGui

local COLORS = {
	Background = Color3.fromRGB(25, 25, 35),
	TopBar = Color3.fromRGB(30, 30, 45),
	TabBar = Color3.fromRGB(22, 22, 32),
	TabActive = Color3.fromRGB(88, 101, 242),
	TabInactive = Color3.fromRGB(40, 40, 55),
	TabHover = Color3.fromRGB(50, 50, 70),
	Section = Color3.fromRGB(32, 32, 48),
	SectionHeader = Color3.fromRGB(38, 38, 56),
	Element = Color3.fromRGB(40, 40, 58),
	ElementHover = Color3.fromRGB(48, 48, 68),
	Accent = Color3.fromRGB(88, 101, 242),
	AccentHover = Color3.fromRGB(108, 121, 255),
	Text = Color3.fromRGB(220, 220, 235),
	TextDim = Color3.fromRGB(140, 140, 165),
	TextMuted = Color3.fromRGB(90, 90, 115),
	Border = Color3.fromRGB(50, 50, 70),
	SliderTrack = Color3.fromRGB(50, 50, 70),
	SliderFill = Color3.fromRGB(88, 101, 242),
	ToggleOff = Color3.fromRGB(60, 60, 80),
	ToggleOn = Color3.fromRGB(88, 101, 242),
	InputBg = Color3.fromRGB(28, 28, 42),
	DropdownBg = Color3.fromRGB(28, 28, 42),
	DropdownHover = Color3.fromRGB(45, 45, 65),
	Shadow = Color3.fromRGB(0, 0, 0),
	CloseBtn = Color3.fromRGB(255, 75, 75),
	CloseBtnHover = Color3.fromRGB(255, 100, 100),
	NotificationBg = Color3.fromRGB(32, 32, 48),
	NotificationBorder = Color3.fromRGB(88, 101, 242),
}

local PRESET_COLORS = {
	Color3.fromRGB(255, 0, 0),
	Color3.fromRGB(255, 85, 0),
	Color3.fromRGB(255, 170, 0),
	Color3.fromRGB(255, 255, 0),
	Color3.fromRGB(170, 255, 0),
	Color3.fromRGB(85, 255, 0),
	Color3.fromRGB(0, 255, 0),
	Color3.fromRGB(0, 255, 85),
	Color3.fromRGB(0, 255, 170),
	Color3.fromRGB(0, 255, 255),
	Color3.fromRGB(0, 170, 255),
	Color3.fromRGB(0, 85, 255),
	Color3.fromRGB(0, 0, 255),
	Color3.fromRGB(85, 0, 255),
	Color3.fromRGB(170, 0, 255),
	Color3.fromRGB(255, 0, 255),
	Color3.fromRGB(255, 0, 170),
	Color3.fromRGB(255, 0, 85),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(190, 190, 190),
	Color3.fromRGB(128, 128, 128),
	Color3.fromRGB(64, 64, 64),
	Color3.fromRGB(32, 32, 32),
	Color3.fromRGB(0, 0, 0),
}

local Maid = {}
Maid.__index = Maid

local ButtonElement = {}
ButtonElement.__index = ButtonElement

local SliderElement = {}
SliderElement.__index = SliderElement

local ToggleElement = {}
ToggleElement.__index = ToggleElement

local LabelElement = {}
LabelElement.__index = LabelElement

local DropdownElement = {}
DropdownElement.__index = DropdownElement

local MultiSelectDropdownElement = {}
MultiSelectDropdownElement.__index = MultiSelectDropdownElement

local OptionGridElement = {}
OptionGridElement.__index = OptionGridElement

local TextBoxElement = {}
TextBoxElement.__index = TextBoxElement

local KeyInputElement = {}
KeyInputElement.__index = KeyInputElement

local ColorPickerElement = {}
ColorPickerElement.__index = ColorPickerElement

local CheckboxElement = {}
CheckboxElement.__index = CheckboxElement

local TextAreaElement = {}
TextAreaElement.__index = TextAreaElement

local DividerElement = {}
DividerElement.__index = DividerElement

local ProgressBarElement = {}
ProgressBarElement.__index = ProgressBarElement

local GlobalProgressBar = {}
GlobalProgressBar.__index = GlobalProgressBar

local Section = {}
Section.__index = Section

local Tab = {}
Tab.__index = Tab

local Window = {}
Window.__index = Window

local Popout = {}
Popout.__index = Popout

local Toast = {}
Toast.__index = Toast

local TOAST_TYPE_COLOR_KEY = {
	Library = "Accent",
	Info = C3_FRGB(64, 145, 255),
	Success = C3_FRGB(70, 200, 120),
	Warning = C3_FRGB(255, 170, 60),
	Error = C3_FRGB(255, 80, 80),
}

-- Preset layout table: how each preset stack anchors, grows, and slides.
local PRESET_LAYOUT = {
	Top = {
		AnchorPoint = Vector2.new(0.5, 0),
		PositionFn = function(pad) return UD2_N(0.5, 0, 0, pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SlideAxis = "Y",
		SlideFrom = -1, -- comes from above (negative Y offset)
	},
	TopLeft = {
		AnchorPoint = Vector2.new(0, 0),
		PositionFn = function(pad) return UD2_N(0, pad, 0, pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SlideAxis = "Y",
		SlideFrom = -1,
	},
	TopRight = {
		AnchorPoint = Vector2.new(1, 0),
		PositionFn = function(pad) return UD2_N(1, -pad, 0, pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SlideAxis = "Y",
		SlideFrom = -1,
	},
	Bottom = {
		AnchorPoint = Vector2.new(0.5, 1),
		PositionFn = function(pad) return UD2_N(0.5, 0, 1, -pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SlideAxis = "Y",
		SlideFrom = 1, -- comes from below (positive Y offset)
	},
	BottomLeft = {
		AnchorPoint = Vector2.new(0, 1),
		PositionFn = function(pad) return UD2_N(0, pad, 1, -pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SlideAxis = "Y",
		SlideFrom = 1,
	},
	BottomRight = {
		AnchorPoint = Vector2.new(1, 1),
		PositionFn = function(pad) return UD2_N(1, -pad, 1, -pad) end,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SlideAxis = "Y",
		SlideFrom = 1,
	},
}

Library.Theme = {
	TextSize = 14,
	TextColor = COLORS.Text,
}

type ThemeColors = {
	Background: Color3?,
	TopBar: Color3?,
	TabBar: Color3?,
	TabActive: Color3?,
	TabInactive: Color3?,
	TabHover: Color3?,
	Section: Color3?,
	SectionHeader: Color3?,
	Element: Color3?,
	ElementHover: Color3?,
	Accent: Color3?,
	AccentHover: Color3?,
	Text: Color3?,
	TextDim: Color3?,
	TextMuted: Color3?,
	Border: Color3?,
	SliderTrack: Color3?,
	SliderFill: Color3?,
	ToggleOff: Color3?,
	ToggleOn: Color3?,
	InputBg: Color3?,
	DropdownBg: Color3?,
	DropdownHover: Color3?,
	Shadow: Color3?,
	CloseBtn: Color3?,
	CloseBtnHover: Color3?,
	NotificationBg: Color3?,
	NotificationBorder: Color3?,
}

type SectionConfig = {
	Title: string?,
	StartCollapsed: boolean?,
	Undockable: boolean?,
	ListConfig: { [string]: any }?,
}

type ButtonConfig = {
	Text: string?,
	ListOrder: number?,
	Callback: (() -> ())?,
}

type ButtonElement = {
	Frame: Frame,
	Button: TextButton,
	SetVisible: (self: ButtonElement, visible: boolean) -> (),
	SetText: (self: ButtonElement, text: string) -> (),
	Destroy: (self: ButtonElement) -> (),
}

type SliderConfig = {
	Text: string?,
	Min: number?,
	Max: number?,
	Default: number?,
	Increment: number?,
	Decimals: number?,
	ListOrder: number?,
	Callback: ((number) -> ())?,
}

type SliderElement = {
	Frame: Frame,
	SetVisible: (self: SliderElement, visible: boolean) -> (),
	SetValue: (self: SliderElement, num: number) -> (),
	GetValue: (self: SliderElement) -> number,
	Destroy: (self: SliderElement) -> (),
}

type ToggleConfig = {
	Text: string?,
	Default: boolean?,
	ListOrder: number?,
	Callback: ((boolean) -> ())?,
}

type ToggleElement = {
	Frame: Frame,
	Label: TextLabel,
	SetVisible: (self: ToggleElement, visible: boolean) -> (),
	SetValue: (self: ToggleElement, val: boolean) -> (),
	GetValue: (self: ToggleElement) -> boolean,
	Destroy: (self: ToggleElement) -> (),
}

type LabelConfig = {
	Text: string?,
	ListOrder: number?,
}

type LabelElement = {
	Frame: Frame,
	Label: TextLabel,
	SetVisible: (self: LabelElement, visible: boolean) -> (),
	SetText: (self: LabelElement, text: string) -> (),
	GetText: (self: LabelElement) -> string,
	Destroy: (self: LabelElement) -> (),
}

type DropdownConfig = {
	Text: string?,
	Options: { string },
	Default: string?,
	Searchable: boolean?,
	ListOrder: number?,
	Callback: ((string) -> ())?,
}

type DropdownElement = {
	Frame: Frame,
	Label: TextLabel,
	SetVisible: (self: DropdownElement, visible: boolean) -> (),
	AddOption: (self: DropdownElement, option: string) -> (),
	RemoveOption: (self: DropdownElement, option: string) -> (),
	SetOptions: (self: DropdownElement, list: { string }) -> (),
	SetSelectedOption: (self: DropdownElement, option: string) -> (),
	GetSelected: (self: DropdownElement) -> string?,
	Destroy: (self: DropdownElement) -> (),
}

type MultiSelectDropdownConfig = {
	Text: string?,
	Options: { string },
	Default: ({ string } | string)?,
	MaxSelected: number?,
	Searchable: boolean?,
	ListOrder: number?,
	Callback: (({ string }) -> ())?,
}

type MultiSelectDropdownElement = {
	Frame: Frame,
	Label: TextLabel,
	SetVisible: (self: MultiSelectDropdownElement, visible: boolean) -> (),
	AddOption: (self: MultiSelectDropdownElement, option: string) -> (),
	RemoveOption: (self: MultiSelectDropdownElement, option: string) -> (),
	SetOptions: (self: MultiSelectDropdownElement, list: { string }) -> (),
	SetSelected: (self: MultiSelectDropdownElement, list: { string }) -> (),
	GetSelected: (self: MultiSelectDropdownElement) -> { string },
	ClearSelected: (self: MultiSelectDropdownElement) -> (),
	Destroy: (self: MultiSelectDropdownElement) -> (),
}

type OptionGridItem = {
	Name: string,
	Icon: string?,
	Color: Color3?,
}

type OptionGridConfig = {
	Text: string?,
	Options: { OptionGridItem }?,
	Default: string?,
	Searchable: boolean?,
	CellSizeX: UDim?,
	CellSizeY: UDim?,
	CellsInFillDirection: number?,
	HorizontalAlignment: string?,
	VerticalAlignment: string?,
	FillDirectionX: string?,
	FillDirectionY: string?,
	MaxCellsX: number?,
	ListOrder: number?,
	Callback: ((string) -> ())?,
}

type OptionGridElement = {
	Frame: Frame,
	SetVisible: (self: OptionGridElement, visible: boolean) -> (),
	AddOption: (self: OptionGridElement, option: OptionGridItem) -> (),
	AddOptions: (self: OptionGridElement, options: { OptionGridItem }) -> (),
	RemoveOption: (self: OptionGridElement, name: string) -> (),
	SetSelectedOption: (self: OptionGridElement, name: string) -> (),
	GetSelected: (self: OptionGridElement) -> string?,
	Destroy: (self: OptionGridElement) -> (),
}

type TextBoxConfig = {
	Text: string?,
	PlaceHolder: string?,
	ListOrder: number?,
	Callback: ((string) -> ())?,
}

type TextBoxElement = {
	Frame: Frame,
	TextBox: TextBox,
	SetVisible: (self: TextBoxElement, visible: boolean) -> (),
	SetText: (self: TextBoxElement, text: string) -> (),
	GetText: (self: TextBoxElement) -> string,
	Destroy: (self: TextBoxElement) -> (),
}

type KeyInputConfig = {
	Text: string?,
	Default: Enum.KeyCode?,
	ListOrder: number?,
	Clearable: boolean?,
	ListenForInputEnded: boolean?,
	Callback: ((Enum.KeyCode?) -> ())?,
	InputPressedCallback: ((Enum.KeyCode) -> ())?,
}

type KeyInputElement = {
	Frame: Frame,
	Button: TextButton,
	Label: TextLabel,
	_CurrentKey: Enum.KeyCode?,
	ListenForInputEnded: boolean,
	Clearable: boolean,
	SetVisible: (self: KeyInputElement, visible: boolean) -> (),
	SetInput: (self: KeyInputElement, key: Enum.KeyCode?) -> (),
	GetInput: (self: KeyInputElement) -> Enum.KeyCode?,
	ClearInput: (self: KeyInputElement) -> (),
	SetInputPressedCallback: (self: KeyInputElement, callback: ((Enum.KeyCode) -> ())?) -> (),
	Destroy: (self: KeyInputElement) -> (),
}

type ColorPickerConfig = {
	Text: string?,
	Default: Color3?,
	ListOrder: number?,
	Callback: ((Color3) -> ())?,
}

type ColorPickerElement = {
	Frame: Frame,
	Preview: Frame,
	Title: TextLabel,
	Window: any,
	SetVisible: (self: ColorPickerElement, visible: boolean) -> (),
	SetColor: (self: ColorPickerElement, color: Color3) -> (),
	GetColor: (self: ColorPickerElement) -> Color3,
	_Close: (self: ColorPickerElement) -> (),
	Destroy: (self: ColorPickerElement) -> (),
}

type CheckboxConfig = {
	Text: string?,
	Default: boolean?,
	ListOrder: number?,
	Callback: ((boolean) -> ())?,
}

type CheckboxElement = {
	Frame: Frame,
	Label: TextLabel,
	Box: Frame,
	SetVisible: (self: CheckboxElement, visible: boolean) -> (),
	SetText: (self: CheckboxElement, text: string) -> (),
	SetValue: (self: CheckboxElement, value: boolean) -> (),
	GetValue: (self: CheckboxElement) -> boolean,
	Destroy: (self: CheckboxElement) -> (),
}

type TextAreaConfig = {
	Text: string?,
	Default: string?,
	PlaceHolder: string?,
	Height: number?,
	CharacterLimit: number?,
	ListOrder: number?,
	Callback: ((string) -> ())?,
}

type TextAreaElement = {
	Frame: Frame,
	TextBox: TextBox,
	SetVisible: (self: TextAreaElement, visible: boolean) -> (),
	SetText: (self: TextAreaElement, text: string) -> (),
	GetText: (self: TextAreaElement) -> string,
	SetCharacterLimit: (self: TextAreaElement, limit: number?) -> (),
	GetCharacterLimit: (self: TextAreaElement) -> number?,
	Destroy: (self: TextAreaElement) -> (),
}

type DividerConfig = {
	Thickness: number?,
	Transparency: number?,
	Spacing: number?,
	Color: Color3?,
	ListOrder: number?,
}

type DividerElement = {
	Frame: Frame,
	Line: Frame,
	SetVisible: (self: DividerElement, visible: boolean) -> (),
	SetThickness: (self: DividerElement, thickness: number) -> (),
	SetSpacing: (self: DividerElement, spacing: number) -> (),
	SetTransparency: (self: DividerElement, transparency: number) -> (),
	Destroy: (self: DividerElement) -> (),
}

type ProgressBarConfig = {
	Text: string?,
	Default: number?,
	Value: number?,
	Max: number?,
	ShowPercentage: boolean?,
	Format: ((number, number) -> string)?,
	ValueText: string?,
	ListOrder: number?,
	Callback: ((number) -> ())?,
}

type ProgressBarElement = {
	Frame: Frame,
	Label: TextLabel,
	ValueLabel: TextLabel,
	Fill: Frame,
	SetVisible: (self: ProgressBarElement, visible: boolean) -> (),
	SetValue: (self: ProgressBarElement, value: number) -> (),
	GetValue: (self: ProgressBarElement) -> number,
	SetMax: (self: ProgressBarElement, max: number) -> (),
	GetMax: (self: ProgressBarElement) -> number,
	GetPercent: (self: ProgressBarElement) -> number,
	SetText: (self: ProgressBarElement, text: string) -> (),
	SetValueText: (self: ProgressBarElement, text: string?) -> (),
	Destroy: (self: ProgressBarElement) -> (),
}

export type GlobalProgressBarConfig = {
	Text: string?,
	Default: number?,
	Value: number?,
	Max: number?,
	ShowPercentage: boolean?,
	Format: ((number, number) -> string)?,
	AutoRemove: boolean?,
	LingerTime: number?,
	OnComplete: (() -> ())?,
	OnCancel: (() -> ())?,
}

export type GlobalProgressBarObject = {
	SetText: (self: GlobalProgressBarObject, text: string) -> (),
	GetText: (self: GlobalProgressBarObject) -> string,
	SetValue: (self: GlobalProgressBarObject, value: number) -> (),
	GetValue: (self: GlobalProgressBarObject) -> number,
	SetMax: (self: GlobalProgressBarObject, max: number) -> (),
	GetMax: (self: GlobalProgressBarObject) -> number,
	GetPercent: (self: GlobalProgressBarObject) -> number,
	IsActive: (self: GlobalProgressBarObject) -> boolean,
	Remove: (self: GlobalProgressBarObject) -> (),
	Cancel: (self: GlobalProgressBarObject) -> (),
	Destroy: (self: GlobalProgressBarObject) -> (),
}

type TabConfig = {
	Title: string?,
	Columns: number?,
	MaxColumnWidth: UDim?,
}

type PopoutConfig = {
	Size: (Vector2 | UDim2)?,
	Position: (Vector2 | UDim2)?,
}

type SectionObject = {
	Title: string,
	Visible: boolean,
	Collapsed: boolean,
	Frame: Frame,
	Header: TextButton,
	ContentHolder: Frame,
	Elements: { any },
	Tab: any,
	Window: any,
	SetVisible: (self: SectionObject, visible: boolean) -> (),
	Popout: (self: SectionObject, config: PopoutConfig?) -> (),
	Dock: (self: SectionObject) -> (),
	TogglePopout: (self: SectionObject, config: PopoutConfig?) -> (),
	IsPoppedOut: (self: SectionObject) -> boolean,
	SetDockMode: (self: SectionObject, active: boolean) -> (),
	GetDockMode: (self: SectionObject) -> boolean,
	ToggleDockMode: (self: SectionObject) -> (),
	SetUndockable: (self: SectionObject, undockable: boolean) -> (),
	GetUndockable: (self: SectionObject) -> boolean,
	AddButton: (self: SectionObject, config: ButtonConfig) -> ButtonElement,
	AddSlider: (self: SectionObject, config: SliderConfig) -> SliderElement,
	AddToggle: (self: SectionObject, config: ToggleConfig) -> ToggleElement,
	AddLabel: (self: SectionObject, config: LabelConfig) -> LabelElement,
	AddDropdown: (self: SectionObject, config: DropdownConfig) -> DropdownElement,
	AddMultiSelectDropdown: (self: SectionObject, config: MultiSelectDropdownConfig) -> MultiSelectDropdownElement,
	AddOptionGrid: (self: SectionObject, config: OptionGridConfig) -> OptionGridElement,
	AddTextBox: (self: SectionObject, config: TextBoxConfig) -> TextBoxElement,
	AddColorPicker: (self: SectionObject, config: ColorPickerConfig) -> ColorPickerElement,
	AddKeybind: (self: SectionObject, config: KeyInputConfig) -> KeyInputElement,
	AddCheckbox: (self: SectionObject, config: CheckboxConfig) -> CheckboxElement,
	AddTextArea: (self: SectionObject, config: TextAreaConfig) -> TextAreaElement,
	AddDivider: (self: SectionObject, config: DividerConfig?) -> DividerElement,
	AddProgressBar: (self: SectionObject, config: ProgressBarConfig) -> ProgressBarElement,
}

type ColumnObject = {
	Index: number,
	Frame: Frame,
	Tab: any,
	NewSection: (self: ColumnObject, config: SectionConfig) -> SectionObject,
}

type TabObject = {
	[number]: ColumnObject,
	Columns: number,
	MaxColumnWidth: UDim?,
	Title: string,
	Active: boolean,
	Visible: boolean,
	Button: TextButton,
	ButtonLabel: TextLabel,
	ContentCanvas: CanvasGroup,
	ScrollFrame: ScrollingFrame,
	Sections: { SectionObject },
	Window: any,
	NewSection: (self: TabObject, config: SectionConfig) -> SectionObject,
	SetActive: (self: TabObject, active: boolean) -> (),
	SetVisible: (self: TabObject, visible: boolean) -> (),
}

type VisibilityButtonConfig = {
	Button: GuiButton,
	ShowText: string?,
	HideText: string?,
}

type WindowConfig = {
	TabBarLocation: ("Top" | "Left" | "Bottom" | "Right")?,
	Title: string?,
	Size: UDim2?,
	OverrideSize: boolean?,
	Parent: ScreenGui?,
	StartVisible: boolean?,
	ToggleKeybind: Enum.KeyCode?,
	DockToggle: ("Auto" | boolean)?,
	UIScale: number?,
	TextScale: number?,
	Haptics: boolean?,
	Undockable: boolean?,
}

type WindowObject = {
	TabBarLocation: string,
	Title: string,
	Size: UDim2,
	IsOpen: boolean,
	IsMinimized: boolean,
	Tabs: { TabObject },
	ActiveTab: TabObject?,
	MainFrame: CanvasGroup,
	MainFrameStroke: UIStroke,
	ScreenGui: ScreenGui,
	TopBar: Frame,
	TitleLabel: TextLabel,
	TabBar: Frame,
	TabScroller: ScrollingFrame,
	TabHolder: Frame,
	ContentArea: Frame,
	ColorPickerShadow: Frame,
	ShowText: string,
	HideText: string,
	AddTab: (self: WindowObject, config: TabConfig) -> TabObject,
	SwitchTab: (self: WindowObject, tab: TabObject) -> (),
	SetVisible: (self: WindowObject, visible: boolean?) -> (),
	Toggle: (self: WindowObject) -> (),
	Minimize: (self: WindowObject) -> (),
	AttachVisibilityButton: (self: WindowObject, config: VisibilityButtonConfig) -> (),
	Toast: (self: WindowObject, config: ToastConfig) -> ToastObject,
	Destroy: (self: WindowObject) -> (),
}

type NotifyConfig = {
	Title: string?,
	TitleTextSize: number?,
	Content: string?,
	ContentTextSize: number?,
	Duration: number?,
	NotificationColor: Color3?,
	NotificationBorderColor: Color3?,
	TitleTextColor: Color3?,
	ContentTextColor: Color3?,
	DurationBarColor: Color3?,
}

type NewAuthConfig = {
	Title: string?,
	GetKey: (() -> ())?,
	Auth: ((string) -> any)?,
	OnSuccess: (() -> ())?,
}

export type ToastPosition = "Top" | "TopLeft" | "TopRight" | "Bottom" | "BottomLeft" | "BottomRight" | Vector2
export type ToastType = "Library" | "Info" | "Success" | "Warning" | "Error"

export type ToastConfig = {
	Text: string?,
	Duration: number?,
	Position: ToastPosition?,
	Type: ToastType?,

	TextSize: number?,
	TextColor: Color3?,
	BackgroundColor: Color3?,
	BorderColor: Color3?,

	ShowDurationBar: boolean?,
	DurationBarColor: Color3?,

	Dismissible: boolean?,

	MaxWidth: number?,
	Spacing: number?,
	SafeAreaPadding: number?,
	EntranceDuration: number?,
	ExitDuration: number?,
	MaxStackSize: number?,
	PauseOnHover: boolean?,
}

export type ToastObject = {
	Dismiss: (self: ToastObject) -> (),
	Destroy: (self: ToastObject) -> (),
	ResetDuration: (self: ToastObject) -> (),
	SetText: (self: ToastObject, Text: string) -> (),
}

-- Functions
local function GetCameraViewport()
	local Camera = workspace.CurrentCamera

	repeat
		task.wait()
		Camera = workspace.CurrentCamera
	until Camera and Camera.ViewportSize.Magnitude > 100

	return Camera.ViewportSize
end

local function IsTouchViewport(viewport)
	if not UserInputService.TouchEnabled then
		return false
	end
	if not UserInputService.MouseEnabled then
		return true
	end
	viewport = viewport or (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
	return viewport.Y < 600 or viewport.X < 950
end

local function ComputeUIScale(viewport)
	if IsTouchViewport(viewport) then
		return math.clamp(math.min(viewport.X / 800, viewport.Y / 400), 0.8, 0.95)
	end
	return math.clamp(math.min(viewport.X / 640, viewport.Y / 360), 0.75, 1)
end

local function ComputeTextScale(viewport)
	if IsTouchViewport(viewport) then
		return 1.08
	end
	if viewport.Y < 480 then
		return 1.15
	end
	return 1
end

local function CalculateWindowSize(scale)
	scale = scale or 1
	local screenSize = GetCameraViewport() / scale
	local idealWidth = 460
	local idealHeight = 520

	local paddingX = 20
	local paddingY = 40

	local availableWidth = screenSize.X - paddingX
	local availableHeight = screenSize.Y - paddingY

	if screenSize.X >= 1200 and screenSize.Y >= 600 then
		return UD2_N(0, idealWidth, 0, idealHeight)
	end

	if IsTouchViewport(screenSize) then
		local touchWidth = math.clamp(math.floor(screenSize.X * 0.88), 240, 760)
		local touchHeight = math.clamp(math.floor(screenSize.Y * 0.8), 240, idealHeight)
		return UD2_N(0, touchWidth, 0, touchHeight)
	end

	if screenSize.Y < 600 or screenSize.X < 700 then
		return UD2_N(
			0,
			math.clamp(availableWidth, 240, 760),
			0,
			math.clamp(availableHeight, 240, idealHeight)
		)
	end

	local fit = math.min(
		1,
		availableWidth / idealWidth,
		availableHeight / idealHeight
	)

	local width = math.max(math.floor(idealWidth * fit), 240)
	local height = math.max(math.floor(idealHeight * fit), 240)

	width = math.clamp(width, 240, math.max(availableWidth, 240))
	height = math.clamp(height, 240, math.max(availableHeight, 240))

	return UD2_N(0, width, 0, height)
end

local ThemeToken = {}
ThemeToken.__index = ThemeToken

local ThemeTokens = {}
for key in COLORS do
	ThemeTokens[key] = setmetatable({ Key = key }, ThemeToken)
end
local T = ThemeTokens

local ThemeBindings = setmetatable({}, { __mode = "k" })
local ThemeTweens = {}

local function IsThemeToken(value)
	return type(value) == "table" and getmetatable(value) == ThemeToken
end

local function BindTheme(inst, prop, key)
	local bindings = ThemeBindings[inst]
	if not bindings then
		bindings = {}
		ThemeBindings[inst] = bindings
	end
	bindings[prop] = key
end

local function UnbindTheme(inst, prop)
	local bindings = ThemeBindings[inst]
	if bindings then
		bindings[prop] = nil
		if next(bindings) == nil then
			ThemeBindings[inst] = nil
		end
	end
end

local function Paint(inst, prop, value)
	if IsThemeToken(value) then
		inst[prop] = COLORS[value.Key]
		BindTheme(inst, prop, value.Key)
	else
		inst[prop] = value
		UnbindTheme(inst, prop)
	end
end

local SizeToken = {}
SizeToken.__index = SizeToken
local TextScaleState = { Value = 1, Manual = false }
local TextBases = setmetatable({}, { __mode = "k" })

local function Sz(base)
	return setmetatable({ Base = base }, SizeToken)
end

local function IsSizeToken(value)
	return type(value) == "table" and getmetatable(value) == SizeToken
end

local function ScaleText(size)
	return math.max(8, math.floor(size * TextScaleState.Value + 0.5))
end

local function ApplyTextScale()
	for inst, base in TextBases do
		pcall(function()
			inst.TextSize = ScaleText(base)
		end)
	end
end

local function Create(className, props, children)
	local inst = Instance.new(className)
	for k, v in (props or {}) do
		if IsThemeToken(v) then
			inst[k] = COLORS[v.Key]
			BindTheme(inst, k, v.Key)
		elseif IsSizeToken(v) then
			inst[k] = ScaleText(v.Base)
			TextBases[inst] = v.Base
		else
			inst[k] = v
		end
	end
	for _, child in (children or {}) do
		child.Parent = inst
	end
	return inst
end

local function Tween(obj, duration, props, style, direction)
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
	local resolved = props
	local themed = false
	for k, v in props do
		if IsThemeToken(v) then
			if not themed then
				resolved = table.clone(props)
				themed = true
			end
			resolved[k] = COLORS[v.Key]
			BindTheme(obj, k, v.Key)
		elseif typeof(v) == "Color3" then
			UnbindTheme(obj, k)
		end
	end
	local t = TweenService:Create(obj, info, resolved)
	if themed then
		ThemeTweens[t] = { Object = obj, Props = resolved }
		t.Completed:Once(function()
			ThemeTweens[t] = nil
		end)
	end
	t:Play()
	return t
end

local function ApplyTheme()
	for tween, info in table.clone(ThemeTweens) do
		tween:Cancel()
		for prop, value in info.Props do
			if typeof(value) ~= "Color3" then
				pcall(function()
					info.Object[prop] = value
				end)
			end
		end
	end
	for inst, bindings in ThemeBindings do
		for prop, key in bindings do
			local color = COLORS[key]
			if color then
				pcall(function()
					inst[prop] = color
				end)
			end
		end
	end
end

local function AddCorner(parent, radius)
	return Create("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = parent })
end

local function AddStroke(parent, color, thickness)
	return Create("UIStroke", { Color = color or T.Border, Thickness = thickness or 1, Parent = parent })
end

local function AddPadding(parent, all)
	local padding = all or 8
	return Create("UIPadding", {
		PaddingTop = UDim.new(0, padding),
		PaddingBottom = UDim.new(0, padding),
		PaddingLeft = UDim.new(0, padding),
		PaddingRight = UDim.new(0, padding),
		Parent = parent,
	})
end

local function AddListLayout(parent, padding, direction, sortOrder)
	return Create("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = sortOrder or Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

local function Clamp01(n)
	return math.clamp(n, 0, 1)
end

local function Lerp(a, b, t)
	return a + (b - a) * t
end

local function RoundTo(value, increment)
	if increment == 0 then return value end
	return math.floor(value / increment + 0.5) * increment
end

local function Color3ToHex(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function HexToColor3(hex)
	hex = hex:gsub("#", "")
	if #hex == 3 then
		hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
	end
	if #hex ~= 6 then return nil end
	local r = tonumber(hex:sub(1, 2), 16)
	local g = tonumber(hex:sub(3, 4), 16)
	local b = tonumber(hex:sub(5, 6), 16)
	if not r or not g or not b then return nil end
	return C3_FRGB(r, g, b)
end

local function Color3ToHSV(c)
	return c:ToHSV()
end

local function HSVToColor3(h, s, v)
	return Color3.fromHSV(h, s, v)
end

local function FormatNumber(value, decimals)
	decimals = decimals or 2
	if math.floor(value) == value then
		return tostring(value)
	end
	return string.format("%." .. decimals .. "f", value)
end

local function MeasureKeyWidth(text, minWidth, maxWidth, fontSize, horizontalPadding)
	fontSize = ScaleText(fontSize or 12)
	horizontalPadding = horizontalPadding or 24
	minWidth = minWidth or 50
	maxWidth = maxWidth or 140
	local ok, size = pcall(function()
		return TextService:GetTextSize(
			text or "None",
			fontSize,
			Enum.Font.GothamBold,
			Vector2.new(1000, 100)
		)
	end)
	local textWidth = ok and size.X or (#(text or "None") * (fontSize * 0.6))
	local width = math.ceil(textWidth + horizontalPadding)
	return math.clamp(width, minWidth, maxWidth)
end

local function uuid()
	local rng = Random.new()
	local bytes = table.create(16)

	for i = 1, 16 do
		bytes[i] = rng:NextInteger(0, 255)
	end

	bytes[7] = bit32.bor(bit32.band(bytes[7], 0x0F), 0x40)
	bytes[9] = bit32.bor(bit32.band(bytes[9], 0x3F), 0x80)

	local hex = table.create(16)

	for i = 1, 16 do
		hex[i] = string.format("%02x", bytes[i])
	end

	return table.concat(hex, "", 1, 4)
		.. "-" .. table.concat(hex, "", 5, 6)
		.. "-" .. table.concat(hex, "", 7, 8)
		.. "-" .. table.concat(hex, "", 9, 10)
		.. "-" .. table.concat(hex, "", 11, 16)
end

function Maid.new()
	return setmetatable({ _list = {} }, Maid)
end

function Maid:Add(item)
	table.insert(self._list, item)
	return item
end

function Maid:AddList(items)
	for _, item in (items or {}) do
		self:Add(item)
	end
end

function Maid:Destroy()
	for _, item in self._list do
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif typeof(item) == "function" then
			local ok = pcall(item)
			if not ok then
			end
		elseif typeof(item) == "table" and item.Disconnect then
			item:Disconnect()
		end
	end
	table.clear(self._list)
end

function ButtonElement.new(section, config: ButtonConfig): ButtonElement
	config = config or {}
	local self = setmetatable({}, ButtonElement)
	self._maid = Maid.new()

	local frame = section:_CreateElementFrame(config, 36, "Button")
	Paint(frame, "BackgroundColor3", T.Accent)

	local btn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Button",
		TextColor3 = C3_FRGB(255, 255, 255),
		TextSize = Sz(14),
		Font = Enum.Font.GothamBold,
		Parent = frame,
	})
	AddCorner(btn, 8)

	self._maid:Add(btn.MouseEnter:Connect(function()
		Tween(frame, 0.2, { BackgroundColor3 = T.AccentHover })
	end))
	self._maid:Add(btn.MouseLeave:Connect(function()
		Tween(frame, 0.2, { BackgroundColor3 = T.Accent })
	end))
	local deferredPress = nil
	self._maid:Add(btn.MouseButton1Down:Connect(function(x, y)
		Tween(frame, 0.1, { Size = UD2_N(1, -4, 0, 34) })
		if section.DockMode then
			deferredPress = Vector2.new(x or 0, y or 0)
			return
		end
		if config.Callback then
			config.Callback()
		end
	end))
	self._maid:Add(btn.MouseButton1Up:Connect(function(x, y)
		Tween(frame, 0.1, { Size = UD2_N(1, 0, 0, 36) })
		if deferredPress then
			local moved = (Vector2.new(x or 0, y or 0) - deferredPress).Magnitude
			deferredPress = nil
			if moved < DOCK_TAP_SLOP and not section:_IsDockSuppressed() and config.Callback then
				config.Callback()
			end
		end
	end))


	self.Frame = frame
	self.Button = btn
	return self
end

function ButtonElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function ButtonElement:SetText(text: string)
	self.Button.Text = text
end

function ButtonElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function SliderElement.new(section, config: SliderConfig): SliderElement
	config = config or {}
	local self = setmetatable({}, SliderElement)
	self._maid = Maid.new()

	local min = config.Min or 0
	local max = config.Max or 100
	local default = config.Default
	if default == nil then
		default = min
	end
	local defaultIsNaN = default ~= default
	if defaultIsNaN then
		default = min
	end
	local increment = config.Increment or 1
	local decimals = config.Decimals or (increment < 1 and 2 or 0)
	local currentValue = default
	local dragging = false

	local frame = section:_CreateElementFrame(config, 50, "Slider")
	AddPadding(frame, 8)

	local topRow = Create("Frame", {
		Size = UD2_N(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Parent = frame,
	})

	Create("TextLabel", {
		Size = UD2_N(0.6, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Slider",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = topRow,
	})

	local valueInputHolder = Create("Frame", {
		Size = UD2_N(0.35, 0, 1, 0),
		Position = UD2_N(0.65, 0, 0, 0),
		BackgroundColor3 = T.InputBg,
		BorderSizePixel = 0,
		Parent = topRow,
	})
	AddCorner(valueInputHolder, 4)
	AddStroke(valueInputHolder, T.Border, 1)

	local valueInput = Create("TextBox", {
		Size = UD2_N(1, -8, 1, 0),
		Position = UD2_N(0, 4, 0, 0),
		BackgroundTransparency = 1,
		Text = FormatNumber(currentValue, decimals),
		TextColor3 = T.Accent,
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Right,
		ClearTextOnFocus = false,
		Parent = valueInputHolder,
	})

	local stroke = valueInputHolder:FindFirstChildOfClass("UIStroke")

	local trackHolder = Create("Frame", {
		Size = UD2_N(1, 0, 0, 8),
		Position = UD2_N(0, 0, 0, 28),
		BackgroundColor3 = T.SliderTrack,
		BorderSizePixel = 0,
		Parent = frame,
	})
	AddCorner(trackHolder, 4)

	local fillBar = Create("Frame", {
		Size = UD2_N((default - min) / (max - min), 0, 1, 0),
		BackgroundColor3 = T.SliderFill,
		BorderSizePixel = 0,
		Parent = trackHolder,
	})
	AddCorner(fillBar, 4)

	local knob = Create("Frame", {
		Size = UD2_N(0, 16, 0, 16),
		Position = UD2_N((default - min) / (max - min), -8, 0.5, -8),
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = trackHolder,
	})
	AddCorner(knob, 8)

	Create("Frame", {
		Size = UD2_N(1, 4, 1, 4),
		Position = UD2_N(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = T.Accent,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = knob,
	})
	AddCorner(knob:FindFirstChild("Frame"), 10)

	local isNaNState = false

	local function updateSlider(ratio)
		isNaNState = false
		ratio = Clamp01(ratio)
		local raw = Lerp(min, max, ratio)
		local rounded = RoundTo(raw, increment)
		rounded = math.clamp(rounded, min, max)
		currentValue = rounded
		local actualRatio = (rounded - min) / (max - min)
		Tween(fillBar, 0.08, { Size = UD2_N(actualRatio, 0, 1, 0) }, Enum.EasingStyle.Linear)
		Tween(knob, 0.08, { Size = UD2_N(0, 16, 0, 16), Position = UD2_N(actualRatio, -8, 0.5, -8) }, Enum.EasingStyle.Linear)
		valueInput.Text = FormatNumber(rounded, decimals)
		if config.Callback then
			config.Callback(rounded)
		end
	end

	local function setNaN()
		isNaNState = true
		currentValue = 0 / 0
		Tween(fillBar, 0.08, { Size = UD2_N(1, 0, 1, 0) }, Enum.EasingStyle.Linear)
		Tween(knob, 0.08, { Size = UD2_N(1, 0, 0, 16), Position = UD2_N(0, 0, 0.5, -8) }, Enum.EasingStyle.Linear)
		valueInput.Text = "nan"
	end

	if defaultIsNaN then
		setNaN()
	end

	self._maid:Add(valueInput.Focused:Connect(function()
		if stroke then Tween(stroke, 0.2, { Color = T.Accent }) end
	end))

	self._maid:Add(valueInput.FocusLost:Connect(function()
		if stroke then Tween(stroke, 0.2, { Color = T.Border }) end
		local num = tonumber(valueInput.Text)
		if num ~= num then
			setNaN()
		elseif num then
			num = math.clamp(num, min, max)
			num = RoundTo(num, increment)
			local ratio = (num - min) / (max - min)
			updateSlider(ratio)
		else
			if isNaNState then
				valueInput.Text = "nan"
			else
				valueInput.Text = FormatNumber(currentValue, decimals)
			end
		end
	end))

	local deferredTap = nil
	self._maid:Add(trackHolder.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if section.DockMode then
				deferredTap = Vector2.new(input.Position.X, input.Position.Y)
				return
			end
			dragging = true
			local ratio = Clamp01((input.Position.X - trackHolder.AbsolutePosition.X) / trackHolder.AbsoluteSize.X)
			updateSlider(ratio)
		end
	end))

	self._maid:Add(knob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if section.DockMode then
				deferredTap = Vector2.new(input.Position.X, input.Position.Y)
				return
			end
			dragging = true
		end
	end))

	self._maid:Add(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local ratio = Clamp01((input.Position.X - trackHolder.AbsolutePosition.X) / trackHolder.AbsoluteSize.X)
			updateSlider(ratio)
		end
	end))

	self._maid:Add(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			if deferredTap then
				local moved = (Vector2.new(input.Position.X, input.Position.Y) - deferredTap).Magnitude
				deferredTap = nil
				if moved < DOCK_TAP_SLOP and not section:_IsDockSuppressed() then
					updateSlider(Clamp01((input.Position.X - trackHolder.AbsolutePosition.X) / trackHolder.AbsoluteSize.X))
				end
			end
		end
	end))


	self.Frame = frame
	self._updateSlider = updateSlider
	self._setNaN = setNaN
	self._min = min
	self._max = max
	self._increment = increment
	self._currentValue = function() return currentValue end
	self._decimals = decimals
	self._configText = config.Text
	self._configCallback = config.Callback
	return self
end

function SliderElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function SliderElement:SetValue(num: number)
	if type(num) ~= "number" then return end
	if num ~= num then
		self._setNaN()
		return
	end
	num = math.clamp(num, self._min, self._max)
	num = RoundTo(num, self._increment)
	local ratio = (num - self._min) / (self._max - self._min)
	self._updateSlider(ratio)
end

function SliderElement:GetValue(): number
	return self._currentValue()
end

function SliderElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function ToggleElement.new(section, config: ToggleConfig): ToggleElement
	config = config or {}
	local self = setmetatable({}, ToggleElement)
	self._maid = Maid.new()

	local toggled = config.Default or false
	local frame = section:_CreateElementFrame(config, 36, "Toggle")
	local Padding = AddPadding(frame, 0)

	local label = Create("TextLabel", {
		Size = UD2_N(1, -56, 1, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Toggle",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})

	local toggleBg = Create("Frame", {
		Size = UD2_N(0, 40, 0, 22),
		Position = UD2_N(1, -47, 0.5, -11),
		BackgroundColor3 = toggled and T.ToggleOn or T.ToggleOff,
		BorderSizePixel = 0,
		Parent = frame,
	})
	AddCorner(toggleBg, 11)

	local toggleCircle = Create("Frame", {
		Size = UD2_N(0, 16, 0, 16),
		Position = toggled and UD2_N(0, 21, 0.5, -8) or UD2_N(0, 3, 0.5, -8),
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BorderSizePixel = 0,
		Parent = toggleBg,
	})
	AddCorner(toggleCircle, 8)

	local btn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		Parent = frame,
	})

	Padding.PaddingLeft = UDim.new(0, 12)

	local function setState(val, noCallback)
		toggled = not not val
		if toggled then
			Tween(toggleBg, 0.3, { BackgroundColor3 = T.ToggleOn })
			Tween(toggleCircle, 0.3, { Position = UD2_N(0, 21, 0.5, -8) })
		else
			Tween(toggleBg, 0.3, { BackgroundColor3 = T.ToggleOff })
			Tween(toggleCircle, 0.3, { Position = UD2_N(0, 3, 0.5, -8) })
		end
		if config.Callback and not noCallback then
			config.Callback(toggled)
		end
	end

	self._maid:Add(btn.MouseButton1Click:Connect(function()
		setState(not toggled)
	end))


	self.Frame = frame
	self.Label = label
	self._setState = setState
	self._getToggled = function() return toggled end
	return self
end

function ToggleElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function ToggleElement:SetValue(val: boolean)
	self._setState(val)
end

function ToggleElement:GetValue(): boolean
	return self._getToggled()
end

function ToggleElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function LabelElement.new(section, config: LabelConfig): LabelElement
	config = config or {}
	local self = setmetatable({}, LabelElement)
	self._maid = Maid.new()

	local frame = section:_CreateElementFrame(config, 28, "Label")
	frame.BackgroundTransparency = 1

	local txt = Create("TextLabel", {
		Size = UD2_N(1, -16, 1, 0),
		Position = UD2_N(0, 8, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Label",
		TextColor3 = T.TextDim,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})


	self.Frame = frame
	self.Label = txt
	return self
end

function LabelElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function LabelElement:SetText(text: string)
	self.Label.Text = text
end

function LabelElement:GetText(): string
	return self.Label.Text
end

function LabelElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function DropdownElement.new(section, config: DropdownConfig): DropdownElement
	config = config or {}
	local self = setmetatable({}, DropdownElement)
	self._maid = Maid.new()

	local options = {}
	for _, v in (config.Options or {}) do
		table.insert(options, v)
	end
	local selected = nil
	local isOpen = false
	local searchable = config.Searchable ~= nil and config.Searchable or false
	local searchQuery = ""

	local frame = Create("Frame", {
		Name = "Dropdown",
		Size = UD2_N(1, 0, 0, 36),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		LayoutOrder = config.ListOrder or 0,
		ClipsDescendants = false,
		Parent = section.ContentHolder,
	})
	AddCorner(frame, 8)

	local mainBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Text = "",
		Parent = frame,
	})

	local label = Create("TextLabel", {
		Size = UD2_N(1, -40, 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Select...",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = mainBtn,
	})

	local arrow = Create("TextLabel", {
		Size = UD2_N(0, 20, 0, 20),
		Position = UD2_N(1, -30, 0.5, -10),
		BackgroundTransparency = 1,
		Text = "▼",
		TextColor3 = T.TextDim,
		TextSize = Sz(18),
		Font = Enum.Font.GothamBold,
		Parent = mainBtn,
	})

	local dropFrame = Create("Frame", {
		Name = "DropFrame",
		Size = UD2_N(1, 0, 0, 0),
		Position = UD2_N(0, 0, 0, 38),
		BackgroundColor3 = T.DropdownBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 10,
		Visible = false,
		Parent = frame,
	})
	AddCorner(dropFrame, 8)
	local dropStroke = AddStroke(dropFrame, T.Border, 1)
	dropStroke.Transparency = 1

	local searchBox
	if searchable then
		local searchHolder = Create("Frame", {
			Size = UD2_N(1, -8, 0, 30),
			Position = UD2_N(0, 4, 0, 4),
			BackgroundColor3 = T.InputBg,
			BorderSizePixel = 0,
			ZIndex = 11,
			Parent = dropFrame,
		})
		AddCorner(searchHolder, 6)
		AddStroke(searchHolder, T.Border, 1)

		searchBox = Create("TextBox", {
			Size = UD2_N(1, -12, 1, 0),
			Position = UD2_N(0, 6, 0, 0),
			BackgroundTransparency = 1,
			Text = "",
			PlaceholderText = "Search...",
			PlaceholderColor3 = T.TextMuted,
			TextColor3 = T.Text,
			TextSize = Sz(12),
			Font = Enum.Font.GothamMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 12,
			Parent = searchHolder,
		})
	end

	local dropScroll = Create("ScrollingFrame", {
		Size = searchable and UD2_N(1, 0, 1, -38) or UD2_N(1, 0, 1, 0),
		Position = searchable and UD2_N(0, 0, 0, 38) or UD2_N(0, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = dropFrame,
	})

	local dropList = Create("Frame", {
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = dropScroll,
	})
	AddPadding(dropList, 4)
	AddListLayout(dropList, 2)

	local optionButtons = {}

	local function filterOptions()
		local visibleCount = 0
		for _, btn in (optionButtons) do
			local optText = btn.Text:lower()
			if searchQuery == "" or optText:find(searchQuery:lower(), 1, true) then
				btn.Visible = true
				visibleCount = visibleCount + 1
			else
				btn.Visible = false
			end
		end
		return visibleCount
	end

	local function rebuildList()
		for _, child in (dropList:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		optionButtons = {}
		for _, opt in (options) do
			local optBtn = Create("TextButton", {
				Size = UD2_N(1, 0, 0, 30),
				BackgroundColor3 = T.DropdownBg,
				BorderSizePixel = 0,
				Text = opt,
				TextColor3 = T.Text,
				TextSize = Sz(13),
				Font = Enum.Font.GothamMedium,
				AutoButtonColor = false,
				ZIndex = 11,
				Parent = dropList,
			})
			AddCorner(optBtn, 6)
			optionButtons[opt] = optBtn

			optBtn.MouseEnter:Connect(function()
				Tween(optBtn, 0.15, { BackgroundColor3 = T.DropdownHover })
			end)
			optBtn.MouseLeave:Connect(function()
				Tween(optBtn, 0.15, { BackgroundColor3 = T.DropdownBg })
			end)
			optBtn.MouseButton1Click:Connect(function()
				selected = opt
				label.Text = opt
				Paint(label, "TextColor3", T.Accent)
				isOpen = false
				if searchable then
					searchBox.Text = ""
					searchQuery = ""
				end
				Tween(frame, 0.25, { Size = UD2_N(1, 0, 0, 36) })
				Tween(dropFrame, 0.25, { Size = UD2_N(1, 0, 0, 0) })
				Tween(dropStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				Tween(arrow, 0.25, { Rotation = 0 })
				task.delay(0.25, function()
					dropFrame.Visible = false
				end)
				if config.Callback then
					config.Callback(opt)
				end
			end)
		end
		filterOptions()
	end

	rebuildList()

	if searchable and searchBox then
		self._maid:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			searchQuery = searchBox.Text
			filterOptions()
		end))
	end

	self._maid:Add(mainBtn.MouseButton1Click:Connect(function()
		isOpen = not isOpen
		if isOpen then
			if searchable then
				searchBox.Text = ""
				searchQuery = ""
				filterOptions()
			end
			local visibleCount = 0
			for _, btn in (optionButtons) do
				if btn.Visible then
					visibleCount = visibleCount + 1
				end
			end
			local listHeight = math.min(visibleCount * 32 + 8, 200)
			local baseHeight = searchable and 38 or 0
			local totalHeight = baseHeight + listHeight
			dropFrame.Visible = true
			dropFrame.Size = UD2_N(1, 0, 0, 0)
			dropStroke.Transparency = 1
			Tween(frame, 0.3, { Size = UD2_N(1, 0, 0, 36 + totalHeight + 2) })
			Tween(dropFrame, 0.3, { Size = UD2_N(1, 0, 0, totalHeight) })
			Tween(dropStroke, 0.3, { Transparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			Tween(arrow, 0.3, { Rotation = 180 })
			if searchable then
				task.wait(0.1)
				searchBox:CaptureFocus()
			end
		else
			if searchable then
				searchBox.Text = ""
				searchQuery = ""
			end
			Tween(frame, 0.25, { Size = UD2_N(1, 0, 0, 36) })
			Tween(dropFrame, 0.25, { Size = UD2_N(1, 0, 0, 0) })
			Tween(dropStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Tween(arrow, 0.25, { Rotation = 0 })
			task.delay(0.25, function()
				dropFrame.Visible = false
			end)
		end
	end))


	self.Frame = frame
	self.Label = label
	self._options = options
	self._getSelected = function() return selected end
	self._setSelected = function(opt)
		selected = opt
		label.Text = opt
		Paint(label, "TextColor3", T.Accent)
	end
	self._clearSelected = function()
		selected = nil
		label.Text = config.Text or "Select..."
		Paint(label, "TextColor3", T.Text)
	end
	self._rebuildList = rebuildList
	self._configText = config.Text
	self._configCallback = config.Callback

	return self
end

function DropdownElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function DropdownElement:AddOption(option: string)
	if not option then return end
	table.insert(self._options, option)
	self._rebuildList()
end

function DropdownElement:RemoveOption(option: string)
	for i, v in (self._options) do
		if v == option then
			table.remove(self._options, i)
			break
		end
	end
	if self._getSelected() == option then
		self._clearSelected()
	end
	self._rebuildList()
end

function DropdownElement:SetOptions(list: { string })
	table.clear(self._options)
	for _, v in (list or {}) do
		table.insert(self._options, v)
	end
	self._clearSelected()
	self._rebuildList()
end

function DropdownElement:SetSelectedOption(option: string)
	for _, v in (self._options) do
		if v == option then
			self._setSelected(option)
			if self._configCallback then
				self._configCallback(option)
			end
			return
		end
	end
end

function DropdownElement:GetSelected(): string?
	return self._getSelected()
end

function DropdownElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function MultiSelectDropdownElement.new(section, config: MultiSelectDropdownConfig): MultiSelectDropdownElement
	config = config or {}
	local self = setmetatable({}, MultiSelectDropdownElement)
	self._maid = Maid.new()

	local options = {}
	for _, v in (config.Options or {}) do
		table.insert(options, v)
	end
	local selected = {}
	local isOpen = false
	local maxSelected = config.MaxSelected or math.huge
	local searchable = config.Searchable ~= nil and config.Searchable or false
	local searchQuery = ""

	local frame = Create("Frame", {
		Name = "MultiSelectDropdown",
		Size = UD2_N(1, 0, 0, 36),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		LayoutOrder = config.ListOrder or 0,
		ClipsDescendants = false,
		Parent = section.ContentHolder,
	})
	AddCorner(frame, 8)

	local mainBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Text = "",
		Parent = frame,
	})

	local label = Create("TextLabel", {
		Size = UD2_N(1, -40, 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Select...",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = mainBtn,
	})

	local arrow = Create("TextLabel", {
		Size = UD2_N(0, 20, 0, 20),
		Position = UD2_N(1, -30, 0.5, -10),
		BackgroundTransparency = 1,
		Text = "▼",
		TextColor3 = T.TextDim,
		TextSize = Sz(18),
		Font = Enum.Font.GothamBold,
		Parent = mainBtn,
	})

	local dropFrame = Create("Frame", {
		Name = "DropFrame",
		Size = UD2_N(1, 0, 0, 0),
		Position = UD2_N(0, 0, 0, 38),
		BackgroundColor3 = T.DropdownBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 10,
		Visible = false,
		Parent = frame,
	})
	AddCorner(dropFrame, 8)
	local dropStroke = AddStroke(dropFrame, T.Border, 1)
	dropStroke.Transparency = 1

	local searchBox
	if searchable then
		local searchHolder = Create("Frame", {
			Size = UD2_N(1, -8, 0, 30),
			Position = UD2_N(0, 4, 0, 4),
			BackgroundColor3 = T.InputBg,
			BorderSizePixel = 0,
			ZIndex = 11,
			Parent = dropFrame,
		})
		AddCorner(searchHolder, 6)
		AddStroke(searchHolder, T.Border, 1)

		searchBox = Create("TextBox", {
			Size = UD2_N(1, -12, 1, 0),
			Position = UD2_N(0, 6, 0, 0),
			BackgroundTransparency = 1,
			Text = "",
			PlaceholderText = "Search...",
			PlaceholderColor3 = T.TextMuted,
			TextColor3 = T.Text,
			TextSize = Sz(12),
			Font = Enum.Font.GothamMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 12,
			Parent = searchHolder,
		})
	end

	local dropScroll = Create("ScrollingFrame", {
		Size = searchable and UD2_N(1, 0, 1, -38) or UD2_N(1, 0, 1, 0),
		Position = searchable and UD2_N(0, 0, 0, 38) or UD2_N(0, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = dropFrame,
	})

	local dropList = Create("Frame", {
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = dropScroll,
	})
	AddPadding(dropList, 4)
	AddListLayout(dropList, 2)

	local optionButtons = {}
	local checkboxes = {}

	local function updateLabel()
		if #selected == 0 then
			label.Text = config.Text or "Select..."
			Paint(label, "TextColor3", T.Text)
		else
			label.Text = table.concat(selected, ", ")
			Paint(label, "TextColor3", T.Accent)
		end
	end

	local function isSelected(opt)
		for _, v in (selected) do
			if v == opt then return true end
		end
		return false
	end

	local function filterOptions()
		local visibleCount = 0
		for opt, btn in (optionButtons) do
			local optText = opt:lower()
			if searchQuery == "" or optText:find(searchQuery:lower(), 1, true) then
				btn.Visible = true
				visibleCount = visibleCount + 1
			else
				btn.Visible = false
			end
		end
		return visibleCount
	end

	local function rebuildList()
		for _, child in (dropList:GetChildren()) do
			if child:IsA("Frame") and child.Name == "OptionRow" then
				child:Destroy()
			end
		end
		optionButtons = {}
		checkboxes = {}

		for _, opt in (options) do
			local optRow = Create("Frame", {
				Name = "OptionRow",
				Size = UD2_N(1, 0, 0, 30),
				BackgroundColor3 = T.DropdownBg,
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = dropList,
			})
			AddCorner(optRow, 6)

			local checkbox = Create("Frame", {
				Size = UD2_N(0, 18, 0, 18),
				Position = UD2_N(0, 8, 0.5, -9),
				BackgroundColor3 = isSelected(opt) and T.ToggleOn or T.ToggleOff,
				BorderSizePixel = 0,
				ZIndex = 12,
				Parent = optRow,
			})
			AddCorner(checkbox, 4)
			checkboxes[opt] = checkbox

			local checkmark = Create("TextLabel", {
				Size = UD2_N(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Text = isSelected(opt) and "✓" or "",
				TextColor3 = C3_FRGB(255, 255, 255),
				TextSize = Sz(14),
				Font = Enum.Font.GothamBold,
				ZIndex = 13,
				Parent = checkbox,
			})

			local optLabel = Create("TextLabel", {
				Size = UD2_N(1, -38, 1, 0),
				Position = UD2_N(0, 32, 0, 0),
				BackgroundTransparency = 1,
				Text = opt,
				TextColor3 = T.Text,
				TextSize = Sz(13),
				Font = Enum.Font.GothamMedium,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
				Parent = optRow,
			})
			optLabel.Text = opt
			optionButtons[opt] = optRow

			local optBtn = Create("TextButton", {
				Size = UD2_N(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 12,
				Parent = optRow,
			})

			optBtn.MouseEnter:Connect(function()
				Tween(optRow, 0.15, { BackgroundColor3 = T.DropdownHover })
			end)
			optBtn.MouseLeave:Connect(function()
				Tween(optRow, 0.15, { BackgroundColor3 = T.DropdownBg })
			end)
			optBtn.MouseButton1Click:Connect(function()
				local alreadySelected = isSelected(opt)
				if alreadySelected then
					for i, v in (selected) do
						if v == opt then
							table.remove(selected, i)
							break
						end
					end
					Tween(checkbox, 0.2, { BackgroundColor3 = T.ToggleOff })
					checkmark.Text = ""
				else
					if #selected < maxSelected then
						table.insert(selected, opt)
						Tween(checkbox, 0.2, { BackgroundColor3 = T.ToggleOn })
						checkmark.Text = "✓"
					end
				end
				updateLabel()
				if config.Callback then
					config.Callback(selected)
				end
			end)
		end
		filterOptions()
	end

	rebuildList()

	if searchable and searchBox then
		self._maid:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			searchQuery = searchBox.Text
			filterOptions()
		end))
	end

	self._maid:Add(mainBtn.MouseButton1Click:Connect(function()
		isOpen = not isOpen
		if isOpen then
			if searchable then
				searchBox.Text = ""
				searchQuery = ""
				filterOptions()
			end
			local visibleCount = 0
			for _, btn in (optionButtons) do
				if btn.Visible then
					visibleCount = visibleCount + 1
				end
			end
			local listHeight = math.min(visibleCount * 32 + 8, 200)
			local baseHeight = searchable and 38 or 0
			local totalHeight = baseHeight + listHeight
			dropFrame.Visible = true
			dropFrame.Size = UD2_N(1, 0, 0, 0)
			dropStroke.Transparency = 1
			Tween(frame, 0.3, { Size = UD2_N(1, 0, 0, 36 + totalHeight + 2) })
			Tween(dropFrame, 0.3, { Size = UD2_N(1, 0, 0, totalHeight) })
			Tween(dropStroke, 0.3, { Transparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			Tween(arrow, 0.3, { Rotation = 180 })
			if searchable then
				task.wait(0.1)
				searchBox:CaptureFocus()
			end
		else
			if searchable then
				searchBox.Text = ""
				searchQuery = ""
			end
			Tween(frame, 0.25, { Size = UD2_N(1, 0, 0, 36) })
			Tween(dropFrame, 0.25, { Size = UD2_N(1, 0, 0, 0) })
			Tween(dropStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			Tween(arrow, 0.25, { Rotation = 0 })
			task.delay(0.25, function()
				dropFrame.Visible = false
			end)
		end
	end))


	self.Frame = frame
	self.Label = label
	self._options = options
	self._selected = selected
	self._maxSelected = maxSelected
	self._updateLabel = updateLabel
	self._rebuildList = rebuildList
	self._isSelected = isSelected
	self._configText = config.Text
	self._configCallback = config.Callback

	return self
end

function MultiSelectDropdownElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function MultiSelectDropdownElement:AddOption(option: string)
	if not option then return end
	table.insert(self._options, option)
	self._rebuildList()
end

function MultiSelectDropdownElement:RemoveOption(option: string)
	for i, v in (self._options) do
		if v == option then
			table.remove(self._options, i)
			break
		end
	end
	for i, v in (self._selected) do
		if v == option then
			table.remove(self._selected, i)
			break
		end
	end
	self._updateLabel()
	self._rebuildList()
end

function MultiSelectDropdownElement:SetOptions(list: { string })
	table.clear(self._options)
	for _, v in (list or {}) do
		table.insert(self._options, v)
	end
	table.clear(self._selected)
	self._updateLabel()
	self._rebuildList()
end

function MultiSelectDropdownElement:SetSelected(list: { string })
	table.clear(self._selected)
	for _, v in (list or {}) do
		if #self._selected < self._maxSelected then
			for _, opt in (self._options) do
				if opt == v then
					table.insert(self._selected, v)
					break
				end
			end
		end
	end
	self._updateLabel()
	self._rebuildList()
	if self._configCallback then
		self._configCallback(self._selected)
	end
end

function MultiSelectDropdownElement:GetSelected(): { string }
	return self._selected
end

function MultiSelectDropdownElement:ClearSelected()
	table.clear(self._selected)
	self._updateLabel()
	self._rebuildList()
	if self._configCallback then
		self._configCallback(self._selected)
	end
end

function MultiSelectDropdownElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function OptionGridElement.new(section, config: OptionGridConfig): OptionGridElement
	config = config or {}
	local cellsInFillDirection = config.CellsInFillDirection
	assert(cellsInFillDirection == nil or (type(cellsInFillDirection) == "number" and cellsInFillDirection >= 1 and cellsInFillDirection < math.huge and cellsInFillDirection % 1 == 0), "CellsInFillDirection must be a positive finite integer")
	local self = setmetatable({}, OptionGridElement)
	self._maid = Maid.new()

	local options = {}
	for _, v in (config.Options or {}) do
		table.insert(options, v)
	end
	local optionByName = {}
	local selected = nil
	local isOpen = false
	local searchable = config.Searchable ~= nil and config.Searchable or false
	local searchQuery = ""

	assert(config.CellSizeX == nil or typeof(config.CellSizeX) == "UDim", "CellSizeX must be a UDim")
	assert(config.CellSizeY == nil or typeof(config.CellSizeY) == "UDim", "CellSizeY must be a UDim")
	local cellSizeX = config.CellSizeX or UDim.new(0, 64)
	local cellSizeY = config.CellSizeY or UDim.new(0, 64)
	local cellSize = UD2_N(cellSizeX.Scale, cellSizeX.Offset, cellSizeY.Scale, cellSizeY.Offset)
	local previewSize = cellSize
	local maxCellsX = cellsInFillDirection or config.MaxCellsX

	local hAlignMap = {
		Left = Enum.HorizontalAlignment.Left,
		Center = Enum.HorizontalAlignment.Center,
		Right = Enum.HorizontalAlignment.Right,
	}
	local vAlignMap = {
		Top = Enum.VerticalAlignment.Top,
		Center = Enum.VerticalAlignment.Center,
		Bottom = Enum.VerticalAlignment.Bottom,
	}
	local horizontalAlignment = hAlignMap[config.HorizontalAlignment] or Enum.HorizontalAlignment.Left
	local verticalAlignment = vAlignMap[config.VerticalAlignment] or Enum.VerticalAlignment.Top

	local fillFromRight = config.FillDirectionX == "Left"
	local fillFromBottom = config.FillDirectionY == "Up"
	local startCorner
	if fillFromBottom and fillFromRight then
		startCorner = Enum.StartCorner.BottomRight
	elseif fillFromBottom then
		startCorner = Enum.StartCorner.BottomLeft
	elseif fillFromRight then
		startCorner = Enum.StartCorner.TopRight
	else
		startCorner = Enum.StartCorner.TopLeft
	end

	local previewPadding = 6
	local previewWidth = previewSize.X.Offset
	local previewHeight = previewSize.Y.Offset
	local headerHeight = math.max(36, previewHeight + previewPadding * 2)

	local frame = Create("Frame", {
		Name = "OptionGrid",
		Size = UD2_N(1, 0, 0, headerHeight),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		LayoutOrder = config.ListOrder or 0,
		ClipsDescendants = false,
		Parent = section.ContentHolder,
	})
	AddCorner(frame, 8)

	local mainBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 0, headerHeight),
		BackgroundTransparency = 1,
		Text = "",
		Parent = frame,
	})

	local label = Create("TextLabel", {
		Size = UD2_N(1, -(previewWidth + 32), 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Option Grid",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = mainBtn,
	})

	local previewCell = Create("Frame", {
		Name = "PreviewCell",
		Size = UD2_N(0, previewWidth, 0, previewHeight),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UD2_N(1, -8, 0.5, 0),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = mainBtn,
	})
	AddCorner(previewCell, 6)
	local previewStroke = AddStroke(previewCell, T.Border, 1)



	local previewIcon = Create("ImageLabel", {
		Size = UD2_N(1, -8, 1, -18),
		Position = UD2_N(0.5, 0, 0, 4),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Image = "",
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		Parent = previewCell,
	})

	local previewLabel = Create("TextLabel", {
		Size = UD2_N(1, -6, 1, -4),
		Position = UD2_N(0.5, 0, 1, -2),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Text = "None",
		TextColor3 = T.TextMuted,
		TextSize = Sz(11),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = previewCell,
	})

	local dropFrame = Create("Frame", {
		Name = "DropFrame",
		Size = UD2_N(1, 0, 0, 0),
		Position = UD2_N(0, 0, 0, headerHeight + 2),
		BackgroundColor3 = T.DropdownBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 10,
		Visible = false,
		Parent = frame,
	})
	AddCorner(dropFrame, 8)
	local dropStroke = AddStroke(dropFrame, T.Border, 1)
	dropStroke.Transparency = 1

	local searchBox
	if searchable then
		local searchHolder = Create("Frame", {
			Size = UD2_N(1, -8, 0, 30),
			Position = UD2_N(0, 4, 0, 4),
			BackgroundColor3 = T.InputBg,
			BorderSizePixel = 0,
			ZIndex = 11,
			Parent = dropFrame,
		})
		AddCorner(searchHolder, 6)
		AddStroke(searchHolder, T.Border, 1)

		searchBox = Create("TextBox", {
			Size = UD2_N(1, -12, 1, 0),
			Position = UD2_N(0, 6, 0, 0),
			BackgroundTransparency = 1,
			Text = "",
			PlaceholderText = "Search...",
			PlaceholderColor3 = T.TextMuted,
			TextColor3 = T.Text,
			TextSize = Sz(12),
			Font = Enum.Font.GothamMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 12,
			Parent = searchHolder,
		})
	end

	local gridScroll = Create("ScrollingFrame", {
		Size = searchable and UD2_N(1, 0, 1, -38) or UD2_N(1, 0, 1, 0),
		Position = searchable and UD2_N(0, 0, 0, 38) or UD2_N(0, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 10,
		Parent = dropFrame,
	})
	AddPadding(gridScroll, 4)

	local gridLayout = Create("UIGridLayout", {
		CellSize = cellSize,
		CellPadding = UD2_N(0, 6, 0, 6),
		FillDirection = Enum.FillDirection.Horizontal,
		FillDirectionMaxCells = maxCellsX or 0,
		HorizontalAlignment = horizontalAlignment,
		VerticalAlignment = verticalAlignment,
		SortOrder = Enum.SortOrder.LayoutOrder,
		StartCorner = startCorner,
		Parent = gridScroll,
	})

	local cells = {}
	local MAX_OPEN_HEIGHT = 200
	local lastGridWidth = -1
	local resizeOpenGrid

	local function updateCellSize()
		local width = gridScroll.AbsoluteSize.X / section.Window.UIScaleValue
		if width == lastGridWidth then return end
		lastGridWidth = width
		if cellsInFillDirection then
			local availableWidth = math.max(0, width - 8)
			local cellWidth = math.max(1, (availableWidth - 6 * (cellsInFillDirection - 1)) / cellsInFillDirection)
			local height = config.CellSizeY or UDim.new(0, cellWidth)
			cellSize = UD2_N(0, cellWidth, height.Scale, height.Offset)
			gridLayout.CellSize = cellSize
		end
		if isOpen and resizeOpenGrid then
			resizeOpenGrid()
		end
	end

	local function getOpenHeight()
		local visibleCount = 0
		for _, cell in cells do
			if cell.Visible then
				visibleCount = visibleCount + 1
			end
		end
		local width = math.max(0, gridScroll.AbsoluteSize.X / section.Window.UIScaleValue - 8)
		local resolvedWidth = math.max(1, width * cellSize.X.Scale + cellSize.X.Offset)
		local columns = cellsInFillDirection or math.max(1, math.floor((width + 6) / (resolvedWidth + 6)))
		if maxCellsX and maxCellsX > 0 then
			columns = math.min(columns, maxCellsX)
		end
		local rows = math.max(1, math.ceil(visibleCount / columns))
		local contentHeight = rows * cellSize.Y.Offset + math.max(0, rows - 1) * 6 + 8
		if cellSize.Y.Scale ~= 0 then
			contentHeight = MAX_OPEN_HEIGHT
		end
		return (searchable and 38 or 0) + math.clamp(math.ceil(contentHeight), 8, MAX_OPEN_HEIGHT)
	end

	resizeOpenGrid = function()
		local totalHeight = getOpenHeight()
		Tween(frame, 0.3, { Size = UD2_N(1, 0, 0, headerHeight + totalHeight + 2) })
		Tween(dropFrame, 0.3, { Size = UD2_N(1, 0, 0, totalHeight) })
	end

	self._maid:Add(gridScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateCellSize))
	updateCellSize()

	local function isSelected(name)
		return selected == name
	end

	local function cellBaseColor(opt)
		return opt.Color or T.Element
	end

	local function refreshCellSelection(name)
		if not name then return end

		local cell = cells[name]
		local opt = optionByName[name]
		if not cell or not opt then return end

		local stroke = cell:FindFirstChildOfClass("UIStroke")
		local nowSelected = isSelected(name)
		if stroke then
			Tween(stroke, 0.15, { Color = nowSelected and T.Accent or T.Border, Thickness = nowSelected and 2 or 1 })
		end
		Tween(cell, 0.15, { BackgroundColor3 = cellBaseColor(opt) })
	end

	local function refreshSelectionVisuals(previousSelected)
		if previousSelected and previousSelected ~= selected then
			refreshCellSelection(previousSelected)
		end
		if selected then
			refreshCellSelection(selected)
		end
	end

	local function updatePreview()
		if selected then
			local opt = optionByName[selected]
			if opt then
				previewLabel.Text = opt.Icon and "" or opt.Name
				previewLabel.Visible = opt.Icon == nil
				previewIcon.Image = opt.Icon or ""
				previewIcon.Visible = opt.Icon ~= nil
				Paint(previewCell, "BackgroundColor3", opt.Color or T.Element)
				return
			end
		end
		previewLabel.Text = "None"
		previewLabel.Visible = true
		Paint(previewLabel, "TextColor3", T.TextMuted)
		previewIcon.Visible = false
		Paint(previewCell, "BackgroundColor3", T.Element)
	end

	local function filterOptions()
		local visibleCount = 0
		for name, cell in (cells) do
			if searchQuery == "" or name:lower():find(searchQuery:lower(), 1, true) then
				cell.Visible = true
				visibleCount = visibleCount + 1
			else
				cell.Visible = false
			end
		end
		return visibleCount
	end

	local function closeGrid()
		isOpen = false
		if searchable then
			searchBox.Text = ""
			searchQuery = ""
		end
		Tween(frame, 0.25, { Size = UD2_N(1, 0, 0, headerHeight) })
		Tween(dropFrame, 0.25, { Size = UD2_N(1, 0, 0, 0) })
		Tween(dropStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.25, function()
			if not isOpen then
				dropFrame.Visible = false
			end
		end)
	end

	local function rebuildGrid()
		table.clear(optionByName)
		for _, opt in (options) do
			optionByName[opt.Name] = opt
		end

		for _, child in (gridScroll:GetChildren()) do
			if child:IsA("Frame") and child.Name == "OptionCell" then
				child:Destroy()
			end
		end
		cells = {}

		for _, opt in (options) do
			local cell = Create("Frame", {
				Name = "OptionCell",
				BackgroundColor3 = cellBaseColor(opt),
				BorderSizePixel = 0,
				ZIndex = 11,
				Parent = gridScroll,
			})
			AddCorner(cell, 5)
			AddStroke(cell, isSelected(opt.Name) and T.Accent or T.Border, isSelected(opt.Name) and 2 or 1)

			if opt.Icon then
				Create("ImageLabel", {
					Size = UD2_N(1, -12, 1, -24),
					Position = UD2_N(0.5, 0, 0, 6),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundTransparency = 1,
					Image = opt.Icon,
					ScaleType = Enum.ScaleType.Fit,
					ZIndex = 12,
					Parent = cell,
				})
				Create("TextLabel", {
					Size = UD2_N(1, -8, 0, 16),
					Position = UD2_N(0.5, 0, 1, -18),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundTransparency = 1,
					Text = opt.Name,
					TextColor3 = T.Text,
					TextSize = Sz(11),
					Font = Enum.Font.GothamMedium,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 12,
					Parent = cell,
				})
			else
				Create("TextLabel", {
					Size = UD2_N(1, -8, 1, -8),
					Position = UD2_N(0.5, 0, 0.5, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = opt.Name,
					TextColor3 = T.Text,
					TextSize = Sz(12),
					Font = Enum.Font.GothamMedium,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					ZIndex = 12,
					Parent = cell,
				})
			end

			local btn = Create("TextButton", {
				Size = UD2_N(1, 0, 1, 0),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 13,
				Parent = cell,
			})

			btn.MouseEnter:Connect(function()
				if not isSelected(opt.Name) then
					Tween(cell, 0.15, { BackgroundColor3 = T.ElementHover })
				end
			end)
			btn.MouseLeave:Connect(function()
				if not isSelected(opt.Name) then
					Tween(cell, 0.15, { BackgroundColor3 = cellBaseColor(opt) })
				end
			end)
			btn.MouseButton1Click:Connect(function()
				local previousSelected = selected
				selected = opt.Name
				refreshSelectionVisuals(previousSelected)
				updatePreview()
				closeGrid()
				if config.Callback then
					config.Callback(opt.Name)
				end
			end)

			cells[opt.Name] = cell
		end
		filterOptions()
	end

	rebuildGrid()
	updatePreview()

	if searchable and searchBox then
		self._maid:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			searchQuery = searchBox.Text
			if isOpen then
				filterOptions()
			end
		end))
	end

	self._maid:Add(mainBtn.MouseButton1Click:Connect(function()
		isOpen = not isOpen
		if isOpen then
			if searchable then
				searchBox.Text = ""
				searchQuery = ""
				filterOptions()
			end

			updateCellSize()
			local totalHeight = getOpenHeight()

			dropFrame.Visible = true
			dropFrame.Size = UD2_N(1, 0, 0, 0)
			dropStroke.Transparency = 1
			Tween(frame, 0.3, { Size = UD2_N(1, 0, 0, headerHeight + totalHeight + 2) })
			Tween(dropFrame, 0.3, { Size = UD2_N(1, 0, 0, totalHeight) })
			Tween(dropStroke, 0.3, { Transparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if searchable then
				task.wait(0.1)
				searchBox:CaptureFocus()
			end
		else
			closeGrid()
		end
	end))

	self.Frame = frame
	self._options = options
	self._optionByName = optionByName
	self._getSelected = function() return selected end
	self._setSelected = function(name)
		local previousSelected = selected
		selected = name
		refreshSelectionVisuals(previousSelected)
		updatePreview()
	end
	self._clearSelected = function()
		local previousSelected = selected
		selected = nil
		refreshSelectionVisuals(previousSelected)
		updatePreview()
	end
	self._rebuildGrid = function()
		rebuildGrid()
		updatePreview()
	end
	self._configText = config.Text
	self._configCallback = config.Callback

	return self
end

function OptionGridElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function OptionGridElement:AddOption(option: OptionGridItem)
	if not option or not option.Name then return end
	table.insert(self._options, option)
	self._rebuildGrid()
end

function OptionGridElement:AddOptions(options: { OptionGridItem })
	for _, option in (options) do
		if option and option.Name then
			table.insert(self._options, option)
		end
	end
	self._rebuildGrid()
end

function OptionGridElement:RemoveOption(name: string)
	for i, v in (self._options) do
		if v.Name == name then
			table.remove(self._options, i)
			break
		end
	end
	if self._getSelected() == name then
		self._clearSelected()
	end
	self._rebuildGrid()
end

function OptionGridElement:SetSelectedOption(name: string)
	if not self._optionByName[name] then return end

	self._setSelected(name)
	if self._configCallback then
		self._configCallback(name)
	end
end

function OptionGridElement:GetSelected(): string?
	return self._getSelected()
end

function OptionGridElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function TextBoxElement.new(section, config: TextBoxConfig): TextBoxElement
	config = config or {}
	local self = setmetatable({}, TextBoxElement)
	self._maid = Maid.new()

	local COMPACT_HEIGHT = 36
	local EXPANDED_HEIGHT = 66
	local isExpanded = false

	local frame = section:_CreateElementFrame(config, COMPACT_HEIGHT, "TextBox")
	AddPadding(frame, 12)

	local titleLabel = Create("TextLabel", {
		Name = "TitleLabel",
		Size = UD2_N(0.4, 0, 1, 0),
		Position = UD2_N(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Input",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.None,
		Parent = frame,
	})

	local inputHolder = Create("Frame", {
		Name = "InputHolder",
		AnchorPoint = Vector2.new(1, 0),
		Size = UD2_N(0.55, 0, 0, 26),
		Position = UD2_N(1, 7, 0.5, -13),
		BackgroundColor3 = T.InputBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = frame,
	})
	AddCorner(inputHolder, 6)
	AddStroke(inputHolder, T.Border, 1)

	local textBox = Create("TextBox", {
		Size = UD2_N(1, -12, 1, 0),
		Position = UD2_N(0, 6, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = config.PlaceHolder or "Type here...",
		PlaceholderColor3 = T.TextMuted,
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = inputHolder,
	})

	local stroke = inputHolder:FindFirstChildOfClass("UIStroke")

	local function applyCompact(instant)
		isExpanded = false
		local dur = instant and 0 or 0.25
		if instant then
			frame.Size = UD2_N(1, 0, 0, COMPACT_HEIGHT)
			titleLabel.Size = UD2_N(0.4, 0, 1, 0)
			titleLabel.Position = UD2_N(0, 0, 0, 0)
			inputHolder.AnchorPoint = Vector2.new(1, 0)
			inputHolder.Size = UD2_N(0.55, 0, 0, 26)
			inputHolder.Position = UD2_N(1, 7, 0.5, -13)
		else
			Tween(frame, dur, { Size = UD2_N(1, 0, 0, COMPACT_HEIGHT) })
			Tween(titleLabel, dur, { Size = UD2_N(0.4, 0, 1, 0), Position = UD2_N(0, 0, 0, 0) })
			Tween(inputHolder, dur, { Size = UD2_N(0.55, 0, 0, 26), Position = UD2_N(1, 7, 0.5, -13) })
			task.delay(dur, function()
				if not isExpanded then
					inputHolder.AnchorPoint = Vector2.new(1, 0)
				end
			end)
		end
	end

	local function applyExpanded(instant)
		isExpanded = true
		inputHolder.AnchorPoint = Vector2.new(0, 0)
		local dur = instant and 0 or 0.25
		if instant then
			frame.Size = UD2_N(1, 0, 0, EXPANDED_HEIGHT)
			titleLabel.Size = UD2_N(1, 0, 0, 20)
			titleLabel.Position = UD2_N(0, 0, 0, 0)
			inputHolder.Size = UD2_N(1, 0, 0, 26)
			inputHolder.Position = UD2_N(0, 0, 0, 28)
		else
			Tween(frame, dur, { Size = UD2_N(1, 0, 0, EXPANDED_HEIGHT) })
			Tween(titleLabel, dur, { Size = UD2_N(1, 0, 0, 20), Position = UD2_N(0, 0, 0, 0) })
			Tween(inputHolder, dur, { Size = UD2_N(1, 0, 0, 26), Position = UD2_N(0, 0, 0, 28) })
		end
	end

	local function checkOverflow()
		local labelWidth = titleLabel.AbsoluteSize.X
		if labelWidth <= 0 then return end
		local textWidth = titleLabel.TextBounds.X
		local overflow = textWidth > labelWidth + 1
		if overflow and not isExpanded then
			applyExpanded(false)
		elseif not overflow and isExpanded then
			applyCompact(false)
		end
	end

	self._maid:Add(titleLabel:GetPropertyChangedSignal("TextBounds"):Connect(checkOverflow))
	self._maid:Add(titleLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(checkOverflow))

	task.defer(function()
		checkOverflow()
	end)

	self._maid:Add(textBox.Focused:Connect(function()
		if stroke then Tween(stroke, 0.2, { Color = T.Accent }) end
	end))

	self._maid:Add(textBox.FocusLost:Connect(function()
		if stroke then Tween(stroke, 0.2, { Color = T.Border }) end
		if config.Callback then
			config.Callback(textBox.Text)
		end
	end))


	self.Frame = frame
	self.TextBox = textBox
	self._configCallback = config.Callback
	return self
end

function TextBoxElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function TextBoxElement:SetText(text: string)
	self.TextBox.Text = text
	if self._configCallback then
		self._configCallback(text)
	end
end

function TextBoxElement:GetText(): string
	return self.TextBox.Text
end

function TextBoxElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function KeyInputElement.new(section, config: KeyInputConfig): KeyInputElement
	config = config or {}
	local self = setmetatable({}, KeyInputElement)
	self._maid = Maid.new()

	self._currentKey = config.Default or nil
	self.ListenForInputEnded = config.ListenForInputEnded ~= nil and config.ListenForInputEnded or false
	self.Clearable = config.Clearable ~= nil and config.Clearable or false
	self._inputPressedCallback = config.InputPressedCallback

	local listening = false

	local frame = section:_CreateElementFrame(config, 36, "KeyInput")
	local padding = AddPadding(frame, 0)

	local label = Create("TextLabel", {
		Size = UD2_N(1, -96, 1, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Keybind",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = frame,
	})

	padding.PaddingLeft = UDim.new(0, 12)

	local clearBtnWidth = self.Clearable and 20 or 0
	local rightMargin = 6

	local keyBtnHolder = Create("Frame", {
		Size = UD2_N(0, MeasureKeyWidth(self._currentKey and self._currentKey.Name or "None"), 0, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UD2_N(1, -(rightMargin + clearBtnWidth), 0.5, 0),
		BackgroundColor3 = T.InputBg,
		BorderSizePixel = 0,
		Parent = frame,
	})
	AddCorner(keyBtnHolder, 6)
	local keyBtnStroke = AddStroke(keyBtnHolder, T.Border, 1)

	local keyBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = self._currentKey and self._currentKey.Name or "None",
		TextColor3 = self._currentKey and T.Accent or T.TextMuted,
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		AutoButtonColor = false,
		Parent = keyBtnHolder,
	})
	AddCorner(keyBtn, 6)

	local function updateKeyWidth(key)
		local displayText = key and key.Name or "None"
		local newWidth = MeasureKeyWidth(displayText)
		Tween(keyBtnHolder, 0.15, { Size = UD2_N(0, newWidth, 0, 24) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end

	local function setKeyDisplay(key)
		keyBtn.Text = key and key.Name or "None"
		Paint(keyBtn, "TextColor3", key and T.Accent or T.TextMuted)
		updateKeyWidth(key)
	end

	local function stopListening()
		listening = false
		setKeyDisplay(self._currentKey)
		Tween(keyBtnHolder, 0.2, { BackgroundColor3 = T.InputBg })
		Tween(keyBtnStroke, 0.2, { Color = T.Border })
	end

	local function startListening()
		listening = true
		keyBtn.Text = "..."
		Paint(keyBtn, "TextColor3", T.Text)
		Tween(keyBtnHolder, 0.2, { BackgroundColor3 = T.ElementHover })
		Tween(keyBtnStroke, 0.2, { Color = T.Accent })
	end

	self._maid:Add(keyBtn.MouseButton1Click:Connect(function()
		if listening then
			stopListening()
		else
			startListening()
		end
	end))

	local eventName = self.ListenForInputEnded and "InputEnded" or "InputBegan"

	self._maid:Add(UserInputService[eventName]:Connect(function(input, gameProcessed)
		if not listening then return end

		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

		local key = input.KeyCode
		if key == Enum.KeyCode.Escape then
			stopListening()
			return
		end

		if key == Enum.KeyCode.Unknown then return end

		self._currentKey = key
		listening = false
		stopListening()
		if config.Callback then
			config.Callback(self._currentKey)
		end
	end))

	self._maid:Add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if listening then return end
		if gameProcessed then return end
		if not self._currentKey then return end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if input.KeyCode ~= self._currentKey then return end

		if self._inputPressedCallback then
			self._inputPressedCallback(self._currentKey)
		end
	end))

	if self.Clearable then
		local clearBtn = Create("TextButton", {
			Size = UD2_N(0, 18, 0, 18),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UD2_N(1, -rightMargin, 0.5, 0),
			BackgroundTransparency = 1,
			Text = "×",
			TextColor3 = T.TextMuted,
			TextSize = Sz(16),
			Font = Enum.Font.GothamBold,
			Parent = frame,
		})

		self._maid:Add(clearBtn.MouseEnter:Connect(function()
			Paint(clearBtn, "TextColor3", T.Text)
		end))
		self._maid:Add(clearBtn.MouseLeave:Connect(function()
			Paint(clearBtn, "TextColor3", T.TextMuted)
		end))
		self._maid:Add(clearBtn.MouseButton1Click:Connect(function()
			self._currentKey = nil
			if listening then
				stopListening()
			else
				setKeyDisplay(nil)
			end
			if config.Callback then
				config.Callback(nil)
			end
		end))
	end


	self.Frame = frame
	self.Button = keyBtn
	self.Label = label
	self._setKeyDisplay = setKeyDisplay
	self._configCallback = config.Callback
	return self
end

function KeyInputElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function KeyInputElement:SetInputPressedCallback(callback: ((Enum.KeyCode) -> ())?)
	self._inputPressedCallback = callback
end

function KeyInputElement:SetInput(key: Enum.KeyCode?)
	self._currentKey = key
	self._setKeyDisplay(key)
	if self._configCallback then
		self._configCallback(key)
	end
end

function KeyInputElement:GetInput(): Enum.KeyCode?
	return self._currentKey
end

function KeyInputElement:ClearInput()
	self._currentKey = nil
	self._setKeyDisplay(nil)
	if self._configCallback then
		self._configCallback(nil)
	end
end

function KeyInputElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function ColorPickerElement.new(section, config: ColorPickerConfig): ColorPickerElement
	config = config or {}
	local self = setmetatable({}, ColorPickerElement)
	self._maid = Maid.new()

	local defaultColor = config.Default or C3_FRGB(255, 0, 0)
	local h, s, v = Color3ToHSV(defaultColor)
	local currentColor = defaultColor
	local pickerOpen = false
	local svDragging = false
	local hueDragging = false

	local frame = Create("Frame", {
		Name = "ColorPicker",
		Size = UD2_N(1, 0, 0, 36),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		LayoutOrder = config.ListOrder or 0,
		ClipsDescendants = false,
		Parent = section.ContentHolder,
	})
	AddCorner(frame, 8)

	local mainRow = Create("TextButton", {
		Size = UD2_N(1, 0, 0, 36),
		BackgroundTransparency = 1,
		Text = "",
		Parent = frame,
	})

	local title = Create("TextLabel", {
		Size = UD2_N(1, -56, 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Color",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = mainRow,
	})

	local preview = Create("Frame", {
		Size = UD2_N(0, 28, 0, 20),
		Position = UD2_N(1, -37, 0.5, -10),
		BackgroundColor3 = currentColor,
		BorderSizePixel = 0,
		Parent = mainRow,
	})
	AddCorner(preview, 6)
	AddStroke(preview, T.Border, 1)

	local pickerPanel = Create("Frame", {
		Name = "PickerPanel",
		Size = UD2_N(0, 0, 0, 0),
		Position = UD2_N(0, 0, 0, 0),
		BackgroundColor3 = T.DropdownBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1001,
		Visible = false,
		Parent = section.Window.ScreenGui,
	})
	AddCorner(pickerPanel, 10)
	local pickerScale = Create("UIScale", { Scale = section.Window.UIScaleValue, Parent = pickerPanel })
	local pickerStroke = AddStroke(pickerPanel, T.Border, 1)
	pickerStroke.Transparency = 1

	local pickerContent = Create("Frame", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 1002,
		Parent = pickerPanel,
	})
	AddPadding(pickerContent, 10)

	local svBox = Create("Frame", {
		Name = "SVBox",
		Size = UD2_N(1, -30, 0, 140),
		BackgroundColor3 = HSVToColor3(h, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 1003,
		Parent = pickerContent,
	})
	AddCorner(svBox, 6)

	local satOverlay = Create("Frame", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 1004,
		Parent = svBox,
	})
	AddCorner(satOverlay, 6)
	AddStroke(satOverlay, T.Border, 1)

	Create("UIGradient", {
		Color = ColorSequence.new(C3_FRGB(255, 255, 255), C3_FRGB(255, 255, 255)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 0,
		Parent = satOverlay,
	})

	local valOverlay = Create("Frame", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundColor3 = C3_FRGB(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 1005,
		Parent = svBox,
	})
	AddCorner(valOverlay, 6)

	Create("UIGradient", {
		Color = ColorSequence.new(C3_FRGB(0, 0, 0), C3_FRGB(0, 0, 0)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Rotation = 90,
		Parent = valOverlay,
	})

	local svCursor = Create("Frame", {
		Size = UD2_N(0, 14, 0, 14),
		Position = UD2_N(s, -7, 1 - v, -7),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1007,
		Parent = svBox,
	})
	local svCursorInner = Create("Frame", {
		Size = UD2_N(0, 10, 0, 10),
		Position = UD2_N(0.5, -5, 0.5, -5),
		BackgroundColor3 = currentColor,
		BorderSizePixel = 0,
		ZIndex = 1008,
		Parent = svCursor,
	})
	AddCorner(svCursorInner, 5)
	AddStroke(svCursorInner, C3_FRGB(255, 255, 255), 2)

	local svInput = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 1006,
		Parent = svBox,
	})

	local hueBar = Create("Frame", {
		Name = "HueBar",
		Size = UD2_N(0, 18, 0, 140),
		Position = UD2_N(1, -18, 0, 0),
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 1003,
		Parent = pickerContent,
	})
	AddCorner(hueBar, 6)

	Create("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C3_FRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.167, C3_FRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.333, C3_FRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.5, C3_FRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.667, C3_FRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.833, C3_FRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1, C3_FRGB(255, 0, 0)),
		}),
		Rotation = 90,
		Parent = hueBar,
	})

	local hueCursor = Create("Frame", {
		Size = UD2_N(1, 4, 0, 6),
		Position = UD2_N(0, -2, h, -3),
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 1005,
		Parent = hueBar,
	})
	AddCorner(hueCursor, 3)
	AddStroke(hueCursor, C3_FRGB(40, 40, 40), 1)

	local hueInput = Create("TextButton", {
		Size = UD2_N(1, 6, 1, 0),
		Position = UD2_N(0, -3, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 1004,
		Parent = hueBar,
	})

	local inputsFrame = Create("Frame", {
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UD2_N(0, 0, 0, 148),
		BackgroundTransparency = 1,
		ZIndex = 1003,
		Parent = pickerContent,
	})
	AddListLayout(inputsFrame, 6)

	local function makeInputRow(labelText, fields, yOrder)
		local row = Create("Frame", {
			Size = UD2_N(1, 0, 0, 24),
			BackgroundTransparency = 1,
			LayoutOrder = yOrder or 0,
			ZIndex = 1003,
			Parent = inputsFrame,
		})
		Create("TextLabel", {
			Size = UD2_N(0, 42, 1, 0),
			BackgroundTransparency = 1,
			Text = labelText,
			TextColor3 = T.TextDim,
			TextSize = Sz(11),
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 1003,
			Parent = row,
		})

		local fieldsHolder = Create("Frame", {
			Size = UD2_N(1, -46, 1, 0),
			Position = UD2_N(0, 46, 0, 0),
			BackgroundTransparency = 1,
			ZIndex = 1003,
			Parent = row,
		})

		local boxes = {}
		local count = #fields
		local spacing = 2
		for i, field in (fields) do
			local w = 1 / count
			local holder = Create("Frame", {
				Size = UD2_N(w, i < count and -spacing or 0, 1, 0),
				Position = UD2_N((i - 1) * w, 0, 0, 0),
				BackgroundColor3 = T.InputBg,
				BorderSizePixel = 0,
				ZIndex = 1003,
				Parent = fieldsHolder,
			})
			AddCorner(holder, 4)
			local tb = Create("TextBox", {
				Size = UD2_N(1, -4, 1, 0),
				Position = UD2_N(0.5, 0, 0, 0),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 0,
				BackgroundColor3 = T.InputBg,
				Text = field.Default or "",
				PlaceholderText = field.Placeholder or "",
				PlaceholderColor3 = T.TextMuted,
				TextColor3 = T.Text,
				TextSize = Sz(11),
				Font = Enum.Font.GothamMedium,
				ClearTextOnFocus = true,
				ZIndex = 1004,
				Parent = holder,
			})
			Create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = tb })
			Create("UIStroke", {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = T.Border,
				Parent = tb,
			})
			boxes[field.Name] = tb
		end
		return boxes
	end

	local hsvBoxes = makeInputRow("HSV", {
		{ Name = "H", Default = tostring(math.floor(h * 360)), Placeholder = "H" },
		{ Name = "S", Default = tostring(math.floor(s * 100)), Placeholder = "S" },
		{ Name = "V", Default = tostring(math.floor(v * 100)), Placeholder = "V" },
	}, 1)

	local rgbBoxes = makeInputRow("RGB", {
		{ Name = "R", Default = tostring(math.floor(currentColor.R * 255)), Placeholder = "R" },
		{ Name = "G", Default = tostring(math.floor(currentColor.G * 255)), Placeholder = "G" },
		{ Name = "B", Default = tostring(math.floor(currentColor.B * 255)), Placeholder = "B" },
	}, 2)

	local hexBoxes = makeInputRow("HEX", {
		{ Name = "Hex", Default = Color3ToHex(currentColor), Placeholder = "#FFFFFF" },
	}, 3)

	local presetsFrame = Create("Frame", {
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UD2_N(0, 0, 0, 248),
		BackgroundTransparency = 1,
		ZIndex = 1003,
		Parent = pickerContent,
	})

	Create("TextLabel", {
		Size = UD2_N(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = "Presets",
		TextColor3 = T.TextDim,
		TextSize = Sz(11),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 1003,
		LayoutOrder = 0,
		Parent = presetsFrame,
	})

	local presetsGrid = Create("Frame", {
		Size = UD2_N(1, 0, 0, 44),
		Position = UD2_N(0, 0, 0, 18),
		BackgroundTransparency = 1,
		ZIndex = 1003,
		Parent = presetsFrame,
	})

	Create("UIGridLayout", {
		CellSize = UD2_N(0, 18, 0, 18),
		CellPadding = UD2_N(0, 4, 0, 4),
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = presetsGrid,
	})

	local function updateAllInputs()
		hsvBoxes.H.Text = tostring(math.floor(h * 360))
		hsvBoxes.S.Text = tostring(math.floor(s * 100))
		hsvBoxes.V.Text = tostring(math.floor(v * 100))
		rgbBoxes.R.Text = tostring(math.floor(currentColor.R * 255))
		rgbBoxes.G.Text = tostring(math.floor(currentColor.G * 255))
		rgbBoxes.B.Text = tostring(math.floor(currentColor.B * 255))
		hexBoxes.Hex.Text = Color3ToHex(currentColor)
	end

	local function applyColor()
		currentColor = HSVToColor3(h, s, v)
		preview.BackgroundColor3 = currentColor
		svBox.BackgroundColor3 = HSVToColor3(h, 1, 1)
		svCursor.Position = UD2_N(s, -7, 1 - v, -7)
		svCursorInner.BackgroundColor3 = currentColor
		hueCursor.Position = UD2_N(0, -2, h, -3)
		updateAllInputs()
		if config.Callback then
			config.Callback(currentColor)
		end
	end

	for i, presetColor in (PRESET_COLORS) do
		local pBtn = Create("TextButton", {
			Size = UD2_N(0, 18, 0, 18),
			BackgroundColor3 = presetColor,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			ZIndex = 1004,
			Parent = presetsGrid,
		})
		AddCorner(pBtn, 4)
		pBtn.MouseButton1Click:Connect(function()
			h, s, v = Color3ToHSV(presetColor)
			applyColor()
		end)
	end

	self._maid:Add(svInput.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			svDragging = true
			s = Clamp01((input.Position.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X)
			v = 1 - Clamp01((input.Position.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y)
			applyColor()
		end
	end))

	self._maid:Add(hueInput.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			hueDragging = true
			h = Clamp01((input.Position.Y - hueBar.AbsolutePosition.Y) / hueBar.AbsoluteSize.Y)
			applyColor()
		end
	end))

	self._maid:Add(UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if svDragging then
				s = Clamp01((input.Position.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X)
				v = 1 - Clamp01((input.Position.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y)
				applyColor()
			end
			if hueDragging then
				h = Clamp01((input.Position.Y - hueBar.AbsolutePosition.Y) / hueBar.AbsoluteSize.Y)
				applyColor()
			end
		end
	end))

	self._maid:Add(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			svDragging = false
			hueDragging = false
		end
	end))

	self._maid:Add(hsvBoxes.H.FocusLost:Connect(function()
		local val = tonumber(hsvBoxes.H.Text)
		if val then h = Clamp01(val / 360); applyColor() else updateAllInputs() end
	end))
	self._maid:Add(hsvBoxes.S.FocusLost:Connect(function()
		local val = tonumber(hsvBoxes.S.Text)
		if val then s = Clamp01(val / 100); applyColor() else updateAllInputs() end
	end))
	self._maid:Add(hsvBoxes.V.FocusLost:Connect(function()
		local val = tonumber(hsvBoxes.V.Text)
		if val then v = Clamp01(val / 100); applyColor() else updateAllInputs() end
	end))
	self._maid:Add(rgbBoxes.R.FocusLost:Connect(function()
		local rr = tonumber(rgbBoxes.R.Text)
		if rr then
			local c = C3_FRGB(math.clamp(rr, 0, 255), currentColor.G * 255, currentColor.B * 255)
			h, s, v = Color3ToHSV(c)
			applyColor()
		else updateAllInputs() end
	end))
	self._maid:Add(rgbBoxes.G.FocusLost:Connect(function()
		local gg = tonumber(rgbBoxes.G.Text)
		if gg then
			local c = C3_FRGB(currentColor.R * 255, math.clamp(gg, 0, 255), currentColor.B * 255)
			h, s, v = Color3ToHSV(c)
			applyColor()
		else updateAllInputs() end
	end))
	self._maid:Add(rgbBoxes.B.FocusLost:Connect(function()
		local bb = tonumber(rgbBoxes.B.Text)
		if bb then
			local c = C3_FRGB(currentColor.R * 255, currentColor.G * 255, math.clamp(bb, 0, 255))
			h, s, v = Color3ToHSV(c)
			applyColor()
		else updateAllInputs() end
	end))
	self._maid:Add(hexBoxes.Hex.FocusLost:Connect(function()
		local c = HexToColor3(hexBoxes.Hex.Text)
		if c then
			h, s, v = Color3ToHSV(c)
			applyColor()
		else updateAllInputs() end
	end))

	local function calculatePickerPosition()
		local screenSize = section.Window.ScreenGui.AbsoluteSize
		pickerScale.Scale = section.Window.UIScaleValue
		local pickerSize = Vector2.new(280, 330) * section.Window.UIScaleValue
		local btnPos = mainRow.AbsolutePosition
		local btnSize = mainRow.AbsoluteSize
		local preferredX = btnPos.X + (btnSize.X / 2) - (pickerSize.X / 2)
		local preferredY = btnPos.Y + btnSize.Y + 8
		local maxX = math.max(10, screenSize.X - pickerSize.X - 10)
		local maxY = math.max(10, screenSize.Y - pickerSize.Y - 10)
		local finalX = math.clamp(preferredX, 10, maxX)
		local finalY = preferredY
		if finalY + pickerSize.Y > screenSize.Y - 10 then
			finalY = btnPos.Y - pickerSize.Y - 8
		end
		if finalY < 10 then
			finalY = (screenSize.Y - pickerSize.Y) / 2
			finalX = (screenSize.X - pickerSize.X) / 2
		end
		finalX = math.clamp(finalX, 10, maxX)
		finalY = math.clamp(finalY, 10, maxY)
		return UD2_N(0, finalX, 0, finalY)
	end

	local window = section.Window

	self._maid:Add(mainRow.MouseButton1Click:Connect(function()
		pickerOpen = not pickerOpen
		if pickerOpen then
			if window._currentColorPicker and window._currentColorPicker ~= self then
				window._currentColorPicker:_Close()
			end
			window._currentColorPicker = self
			local shadow = window:_GetPickerShadow(section)
			shadow.Visible = true
			Tween(shadow, 0.35, { BackgroundTransparency = 0.5 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			local targetPos = calculatePickerPosition()
			pickerPanel.Position = targetPos
			pickerPanel.Visible = true
			pickerStroke.Transparency = 1
			Tween(pickerPanel, 0.35, { Size = UD2_N(0, 280, 0, 330) })
			Tween(pickerStroke, 0.35, { Transparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		else
			if window._currentColorPicker == self then
				window._currentColorPicker = nil
			end
			local shadow = window:_GetPickerShadow(section)
			Tween(shadow, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			task.delay(0.25, function()
				shadow.Visible = false
			end)
			Tween(pickerPanel, 0.25, { Size = UD2_N(0, 0, 0, 0) })
			Tween(pickerStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.25, function()
				pickerPanel.Visible = false
			end)
		end
	end))

	self._maid:Add(UserInputService.InputBegan:Connect(function(input)
		if pickerOpen and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			local mousePos = input.Position
			local panelPos = pickerPanel.AbsolutePosition
			local panelSize = pickerPanel.AbsoluteSize
			local inPanel = mousePos.X >= panelPos.X and mousePos.X <= panelPos.X + panelSize.X
				and mousePos.Y >= panelPos.Y and mousePos.Y <= panelPos.Y + panelSize.Y
			local btnPos = mainRow.AbsolutePosition
			local btnSize = mainRow.AbsoluteSize
			local inButton = mousePos.X >= btnPos.X and mousePos.X <= btnPos.X + btnSize.X
				and mousePos.Y >= btnPos.Y and mousePos.Y <= btnPos.Y + btnSize.Y
			if not inPanel and not inButton then
				self:_Close()
			end
		end
	end))


	self.Frame = frame
	self.Preview = preview
	self.Title = title
	self.Window = window
	self._section = section
	self._pickerPanel = pickerPanel
	self._pickerStroke = pickerStroke
	self._pickerOpen = function() return pickerOpen end
	self._setPickerOpen = function(val) pickerOpen = val end
	self._getColor = function() return currentColor end
	self._configText = config.Text
	self._configCallback = config.Callback
	self._setHSV = function(nh, ns, nv)
		h = nh
		s = ns
		v = nv
		applyColor()
	end
	return self
end

function ColorPickerElement:_Close()
	if not self._pickerOpen() then return end
	self._setPickerOpen(false)

	if self.Window and self.Window._currentColorPicker == self then
		self.Window._currentColorPicker = nil
	end

	local shadow = self.Window:_GetPickerShadow(self._section)
	Tween(shadow, 0.25, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	task.delay(0.25, function()
		shadow.Visible = false
	end)

	Tween(self._pickerPanel, 0.25, { Size = UD2_N(0, 0, 0, 0) })
	Tween(self._pickerStroke, 0.25, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.25, function()
		self._pickerPanel.Visible = false
	end)
end

function ColorPickerElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function ColorPickerElement:SetColor(color: Color3)
	if type(color) ~= "userdata" then return end
	local nh, ns, nv = Color3ToHSV(color)
	self._setHSV(nh, ns, nv)
end

function ColorPickerElement:GetColor(): Color3
	return self._getColor()
end

function ColorPickerElement:Destroy()
	self:_Close()
	self._maid:Destroy()
	if self._pickerPanel and self._pickerPanel.Parent then
		self._pickerPanel:Destroy()
	end
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

local function ToProgressNumber(value, fallback)
	local number = tonumber(value)
	if number == nil or number ~= number or number == math.huge or number == -math.huge then
		return fallback
	end
	return number
end

local function BuildProgressCore(parent, config)
	local core = {}
	local max = ToProgressNumber(config.Max, 100)
	if max <= 0 then
		max = 100
	end
	local value = math.clamp(ToProgressNumber(config.Value, 0), 0, max)
	local corner = config.Corner or 5

	local track = Create("Frame", {
		Name = "ProgressTrack",
		Size = config.Size,
		Position = config.Position,
		AnchorPoint = config.AnchorPoint or Vector2.new(0, 0),
		BackgroundColor3 = T.SliderTrack,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	AddCorner(track, corner)
	local fill = Create("Frame", {
		Name = "ProgressFill",
		Size = UD2_N(value / max, 0, 1, 0),
		BackgroundColor3 = T.SliderFill,
		BorderSizePixel = 0,
		Parent = track,
	})
	AddCorner(fill, corner)

	local activeTween = nil
	local function render(instant)
		if activeTween then
			activeTween:Cancel()
			activeTween = nil
		end
		local size = UD2_N(value / max, 0, 1, 0)
		if instant then
			fill.Size = size
		else
			activeTween = Tween(fill, 0.35, { Size = size })
		end
	end

	core.Track = track
	core.Fill = fill
	function core.GetValue()
		return value
	end
	function core.GetMax()
		return max
	end
	function core.GetRatio()
		return value / max
	end
	function core.SetValue(newValue, instant)
		local number = ToProgressNumber(newValue, nil)
		if number == nil then
			return false
		end
		number = math.clamp(number, 0, max)
		local changed = number ~= value
		value = number
		render(instant)
		return changed
	end
	function core.SetMax(newMax)
		local number = ToProgressNumber(newMax, nil)
		if number == nil or number <= 0 then
			return false
		end
		max = number
		value = math.clamp(value, 0, max)
		render(false)
		return true
	end
	function core.Destroy()
		if activeTween then
			activeTween:Cancel()
			activeTween = nil
		end
		if track.Parent then
			track:Destroy()
		end
	end
	return core
end

local function FormatProgressText(core, showPercentage, format, valueText)
	if valueText ~= nil then
		return tostring(valueText)
	end
	if format then
		local ok, result = pcall(format, core.GetValue(), core.GetMax())
		return ok and tostring(result) or ""
	end
	if showPercentage then
		return string.format("%d%%", math.floor(core.GetRatio() * 100 + 0.5))
	end
	return ""
end

function CheckboxElement.new(section, config: CheckboxConfig): CheckboxElement
	config = config or {}
	local self = setmetatable({}, CheckboxElement)
	self._maid = Maid.new()

	local checked = not not config.Default
	local frame = section:_CreateElementFrame(config, 36, "Checkbox")

	local box = Create("Frame", {
		Name = "Box",
		Size = UD2_N(0, 20, 0, 20),
		Position = UD2_N(0, 10, 0.5, -10),
		BackgroundColor3 = checked and T.Accent or T.InputBg,
		BorderSizePixel = 0,
		Parent = frame,
	})
	AddCorner(box, 5)
	local boxStroke = AddStroke(box, checked and T.Accent or T.Border, 2)

	local shortBar = Create("Frame", {
		Name = "CheckShort",
		Size = checked and UD2_N(0, 2, 0, 6) or UD2_N(0, 2, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UD2_N(0, 7, 0, 12),
		Rotation = -45,
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BackgroundTransparency = checked and 0 or 1,
		BorderSizePixel = 0,
		Parent = box,
	})
	AddCorner(shortBar, 1)
	local longBar = Create("Frame", {
		Name = "CheckLong",
		Size = checked and UD2_N(0, 2, 0, 11) or UD2_N(0, 2, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UD2_N(0, 12, 0, 10),
		Rotation = 43,
		BackgroundColor3 = C3_FRGB(255, 255, 255),
		BackgroundTransparency = checked and 0 or 1,
		BorderSizePixel = 0,
		Parent = box,
	})
	AddCorner(longBar, 1)

	local label = Create("TextLabel", {
		Size = UD2_N(1, -48, 1, 0),
		Position = UD2_N(0, 40, 0, 0),
		BackgroundTransparency = 1,
		Text = config.Text or "Checkbox",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})

	local btn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Parent = frame,
	})

	local function setState(value, noCallback)
		local newValue = not not value
		local changed = newValue ~= checked
		checked = newValue
		if checked then
			Tween(box, 0.2, { BackgroundColor3 = T.Accent })
			Tween(boxStroke, 0.2, { Color = T.Accent })
			Tween(shortBar, 0.2, { Size = UD2_N(0, 2, 0, 6), BackgroundTransparency = 0 }, Enum.EasingStyle.Back)
			Tween(longBar, 0.25, { Size = UD2_N(0, 2, 0, 11), BackgroundTransparency = 0 }, Enum.EasingStyle.Back)
		else
			Tween(box, 0.2, { BackgroundColor3 = T.InputBg })
			Tween(boxStroke, 0.2, { Color = T.Border })
			Tween(shortBar, 0.15, { Size = UD2_N(0, 2, 0, 0), BackgroundTransparency = 1 })
			Tween(longBar, 0.15, { Size = UD2_N(0, 2, 0, 0), BackgroundTransparency = 1 })
		end
		if changed and config.Callback and not noCallback then
			config.Callback(checked)
		end
	end

	self._maid:Add(btn.MouseEnter:Connect(function()
		Tween(frame, 0.15, { BackgroundColor3 = T.ElementHover })
	end))
	self._maid:Add(btn.MouseLeave:Connect(function()
		Tween(frame, 0.15, { BackgroundColor3 = T.Element })
	end))
	self._maid:Add(btn.MouseButton1Click:Connect(function()
		if section:_IsDockSuppressed() then
			return
		end
		setState(not checked)
	end))

	self.Frame = frame
	self.Label = label
	self.Box = box
	self._setState = setState
	self._getChecked = function()
		return checked
	end
	return self
end

function CheckboxElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function CheckboxElement:SetText(text: string)
	self.Label.Text = tostring(text)
end

function CheckboxElement:SetValue(value: boolean)
	self._setState(value)
end

function CheckboxElement:GetValue(): boolean
	return self._getChecked()
end

function CheckboxElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function TextAreaElement.new(section, config: TextAreaConfig): TextAreaElement
	config = config or {}
	local self = setmetatable({}, TextAreaElement)
	self._maid = Maid.new()

	local TEXT_SIZE = 13
	local FONT = Enum.Font.GothamMedium
	local areaHeight = math.max(ToProgressNumber(config.Height, 96), 48)
	local limit = ToProgressNumber(config.CharacterLimit, nil)
	if limit ~= nil then
		limit = math.floor(limit)
		if limit < 1 then
			limit = nil
		end
	end

	local frame = section:_CreateElementFrame(config, areaHeight + 40, "TextArea")

	Create("TextLabel", {
		Name = "TitleLabel",
		Size = UD2_N(1, -84, 0, 20),
		Position = UD2_N(0, 12, 0, 8),
		BackgroundTransparency = 1,
		Text = config.Text or "Text Area",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})

	local counterLabel = Create("TextLabel", {
		Name = "Counter",
		Size = UD2_N(0, 76, 0, 20),
		AnchorPoint = Vector2.new(1, 0),
		Position = UD2_N(1, -12, 0, 8),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = T.TextDim,
		TextSize = Sz(11),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = limit ~= nil,
		Parent = frame,
	})

	local inputHolder = Create("Frame", {
		Name = "InputHolder",
		Size = UD2_N(1, -24, 0, areaHeight),
		Position = UD2_N(0, 12, 0, 30),
		BackgroundColor3 = T.InputBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = frame,
	})
	AddCorner(inputHolder, 6)
	local stroke = AddStroke(inputHolder, T.Border, 1)

	local scroll = Create("ScrollingFrame", {
		Name = "TextScroll",
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = inputHolder,
	})
	AddPadding(scroll, 6)

	local textBox = Create("TextBox", {
		Name = "TextBox",
		Size = UD2_N(1, -6, 0, areaHeight - 12),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = config.PlaceHolder or config.Placeholder or "Type here...",
		PlaceholderColor3 = T.TextMuted,
		TextColor3 = T.Text,
		TextSize = Sz(TEXT_SIZE),
		Font = FONT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		MultiLine = true,
		ClearTextOnFocus = false,
		Parent = scroll,
	})

	local function textLength(text)
		return utf8.len(text) or #text
	end

	local function clampText(text)
		if limit and textLength(text) > limit then
			local cut = utf8.offset(text, limit + 1)
			if cut then
				return text:sub(1, cut - 1)
			end
			return text:sub(1, limit)
		end
		return text
	end

	local function updateCounter()
		if limit then
			counterLabel.Text = textLength(textBox.Text) .. "/" .. limit
		end
	end

	local function followCaret()
		local cursor = textBox.CursorPosition
		if cursor == nil or cursor < 1 then
			return
		end
		local width = textBox.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local textSize = textBox.TextSize
		local lineHeight = textSize + 4
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(textBox.Text:sub(1, cursor - 1), textSize, FONT, Vector2.new(width, 100000))
		end)
		if not ok then
			return
		end
		local caretBottom = math.max(bounds.Y, lineHeight) + 6
		local viewHeight = scroll.AbsoluteWindowSize.Y
		local top = scroll.CanvasPosition.Y
		if caretBottom > top + viewHeight then
			scroll.CanvasPosition = Vector2.new(0, caretBottom - viewHeight + 4)
		elseif caretBottom - lineHeight < top then
			scroll.CanvasPosition = Vector2.new(0, math.max(0, caretBottom - lineHeight - 4))
		end
	end

	local lastText = ""
	local internal = false
	local function handleChange()
		if internal then
			return
		end
		local text = textBox.Text
		local clamped = clampText(text)
		if clamped ~= text then
			internal = true
			textBox.Text = clamped
			internal = false
			textBox.CursorPosition = #clamped + 1
		end
		updateCounter()
		if clamped ~= lastText then
			lastText = clamped
			if config.Callback then
				config.Callback(clamped)
			end
		end
		task.defer(followCaret)
	end

	self._maid:Add(textBox:GetPropertyChangedSignal("Text"):Connect(handleChange))
	self._maid:Add(textBox:GetPropertyChangedSignal("CursorPosition"):Connect(function()
		task.defer(followCaret)
	end))
	self._maid:Add(textBox.Focused:Connect(function()
		Tween(stroke, 0.2, { Color = T.Accent })
	end))
	self._maid:Add(textBox.FocusLost:Connect(function()
		Tween(stroke, 0.2, { Color = T.Border })
	end))

	local initial = clampText(tostring(config.Default or ""))
	internal = true
	textBox.Text = initial
	internal = false
	lastText = initial
	updateCounter()

	self.Frame = frame
	self.TextBox = textBox
	self._setLimit = function(newLimit)
		local number = ToProgressNumber(newLimit, nil)
		if number ~= nil then
			number = math.floor(number)
		end
		if number ~= nil and number < 1 then
			number = nil
		end
		limit = number
		counterLabel.Visible = limit ~= nil
		handleChange()
		updateCounter()
	end
	self._getLimit = function()
		return limit
	end
	self._clamp = clampText
	return self
end

function TextAreaElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function TextAreaElement:SetText(text: string)
	self.TextBox.Text = self._clamp(tostring(text or ""))
end

function TextAreaElement:GetText(): string
	return self.TextBox.Text
end

function TextAreaElement:SetCharacterLimit(limit: number?)
	self._setLimit(limit)
end

function TextAreaElement:GetCharacterLimit(): number?
	return self._getLimit()
end

function TextAreaElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function DividerElement.new(section, config: DividerConfig): DividerElement
	config = config or {}
	local self = setmetatable({}, DividerElement)
	self._maid = Maid.new()

	local thickness = math.max(ToProgressNumber(config.Thickness, 1), 1)
	local spacing = math.max(ToProgressNumber(config.Spacing, 4), 0)
	local transparency = math.clamp(ToProgressNumber(config.Transparency, 0), 0, 1)

	local frame = Create("Frame", {
		Name = "Divider",
		Size = UD2_N(1, 0, 0, thickness + spacing * 2),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = config.ListOrder or 0,
		Parent = section.ContentHolder,
	})
	local line = Create("Frame", {
		Name = "Line",
		Size = UD2_N(1, 0, 0, thickness),
		Position = UD2_N(0, 0, 0, spacing),
		BackgroundColor3 = config.Color or T.Border,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		Parent = frame,
	})

	local function resize()
		frame.Size = UD2_N(1, 0, 0, thickness + spacing * 2)
		line.Size = UD2_N(1, 0, 0, thickness)
		line.Position = UD2_N(0, 0, 0, spacing)
	end

	self.Frame = frame
	self.Line = line
	self._setThickness = function(value)
		thickness = math.max(ToProgressNumber(value, thickness), 1)
		resize()
	end
	self._setSpacing = function(value)
		spacing = math.max(ToProgressNumber(value, spacing), 0)
		resize()
	end
	return self
end

function DividerElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function DividerElement:SetThickness(thickness: number)
	self._setThickness(thickness)
end

function DividerElement:SetSpacing(spacing: number)
	self._setSpacing(spacing)
end

function DividerElement:SetTransparency(transparency: number)
	self.Line.BackgroundTransparency = math.clamp(ToProgressNumber(transparency, 0), 0, 1)
end

function DividerElement:Destroy()
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

function ProgressBarElement.new(section, config: ProgressBarConfig): ProgressBarElement
	config = config or {}
	local self = setmetatable({}, ProgressBarElement)
	self._maid = Maid.new()

	local showPercentage = config.ShowPercentage ~= false
	local format = type(config.Format) == "function" and config.Format or nil
	local valueText = config.ValueText
	local hasHeader = (config.Text ~= nil and config.Text ~= "") or showPercentage or format ~= nil or valueText ~= nil

	local frame = section:_CreateElementFrame(config, hasHeader and 46 or 26, "ProgressBar")

	local label = Create("TextLabel", {
		Name = "TitleLabel",
		Size = UD2_N(1, -84, 0, 20),
		Position = UD2_N(0, 12, 0, 6),
		BackgroundTransparency = 1,
		Text = config.Text or "",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Visible = hasHeader,
		Parent = frame,
	})
	local valueLabel = Create("TextLabel", {
		Name = "ValueLabel",
		Size = UD2_N(0, 76, 0, 20),
		AnchorPoint = Vector2.new(1, 0),
		Position = UD2_N(1, -12, 0, 6),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = T.Accent,
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = hasHeader,
		Parent = frame,
	})

	local initial = config.Default
	if initial == nil then
		initial = config.Value
	end
	local core = BuildProgressCore(frame, {
		Max = config.Max,
		Value = initial,
		Size = UD2_N(1, -24, 0, 10),
		Position = UD2_N(0, 12, 0, hasHeader and 28 or 8),
		Corner = 5,
	})

	local function refresh()
		valueLabel.Text = FormatProgressText(core, showPercentage, format, valueText)
	end
	refresh()

	local function ensureHeader()
		if hasHeader then
			return
		end
		hasHeader = true
		frame.Size = UD2_N(1, 0, 0, 46)
		core.Track.Position = UD2_N(0, 12, 0, 28)
		label.Visible = true
		valueLabel.Visible = true
	end

	self.Frame = frame
	self.Label = label
	self.ValueLabel = valueLabel
	self.Fill = core.Fill
	self._core = core
	self._refresh = refresh
	self._ensureHeader = ensureHeader
	self._config = config
	self._setValueText = function(text)
		valueText = text
		if text ~= nil then
			ensureHeader()
		end
		refresh()
	end
	return self
end

function ProgressBarElement:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function ProgressBarElement:SetValue(value: number)
	local core = self._core
	local changed = core.SetValue(value)
	self._refresh()
	if changed and self._config.Callback then
		self._config.Callback(core.GetValue())
	end
end

function ProgressBarElement:GetValue(): number
	return self._core.GetValue()
end

function ProgressBarElement:SetMax(max: number)
	if self._core.SetMax(max) then
		self._refresh()
	end
end

function ProgressBarElement:GetMax(): number
	return self._core.GetMax()
end

function ProgressBarElement:GetPercent(): number
	return self._core.GetRatio() * 100
end

function ProgressBarElement:SetText(text: string)
	self._ensureHeader()
	self.Label.Text = tostring(text)
end

function ProgressBarElement:SetValueText(text: string?)
	self._setValueText(text)
end

function ProgressBarElement:Destroy()
	self._maid:Destroy()
	self._core.Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

local GlobalProgressState = { Gui = nil, Container = nil, Bars = {} }
local GLOBAL_PROGRESS_HEIGHT = 54

local function EnsureProgressContainer()
	local state = GlobalProgressState
	if state.Gui and state.Gui.Parent and state.Container and state.Container.Parent then
		return state.Container
	end
	state.Gui = Create("ScreenGui", {
		Name = uuid(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	local container = Create("Frame", {
		Name = "ProgressContainer",
		Size = UD2_N(0.6, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UD2_N(0.5, 0, 1, -20),
		BackgroundTransparency = 1,
		ZIndex = 2500,
		Parent = state.Gui,
	})
	Create("UISizeConstraint", {
		MinSize = Vector2.new(260, 0),
		MaxSize = Vector2.new(560, math.huge),
		Parent = container,
	})
	local layout = AddListLayout(container, 8, Enum.FillDirection.Vertical, Enum.SortOrder.LayoutOrder)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	state.Container = container
	return container
end

local GlobalProgressOrder = 0

function GlobalProgressBar.new(config: GlobalProgressBarConfig)
	config = config or {}
	local self = setmetatable({}, GlobalProgressBar)
	self.State = "Active"
	self._finishToken = 0
	self._autoRemove = config.AutoRemove ~= false
	self._linger = math.max(ToProgressNumber(config.LingerTime, 0.6), 0)
	self._onComplete = config.OnComplete
	self._onCancel = config.OnCancel
	self._showPercentage = config.ShowPercentage ~= false
	self._format = type(config.Format) == "function" and config.Format or nil

	local container = EnsureProgressContainer()
	GlobalProgressOrder += 1

	local holder = Create("Frame", {
		Name = "ProgressHolder",
		Size = UD2_N(1, 0, 0, GLOBAL_PROGRESS_HEIGHT),
		BackgroundTransparency = 1,
		LayoutOrder = GlobalProgressOrder,
		Parent = container,
	})
	local card = Create("CanvasGroup", {
		Name = "ProgressCard",
		Size = UD2_N(1, 0, 1, 0),
		Position = UD2_N(0, 0, 0, 18),
		BackgroundColor3 = T.Background,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = holder,
	})
	AddCorner(card, 10)
	AddStroke(card, T.Border, 1)

	local label = Create("TextLabel", {
		Name = "TextLabel",
		Size = UD2_N(1, -88, 0, 20),
		Position = UD2_N(0, 14, 0, 8),
		BackgroundTransparency = 1,
		Text = config.Text or "Loading...",
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	local valueLabel = Create("TextLabel", {
		Name = "ValueLabel",
		Size = UD2_N(0, 76, 0, 20),
		AnchorPoint = Vector2.new(1, 0),
		Position = UD2_N(1, -14, 0, 8),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = T.Accent,
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})
	local initial = config.Default
	if initial == nil then
		initial = config.Value
	end
	local core = BuildProgressCore(card, {
		Max = config.Max,
		Value = initial,
		Size = UD2_N(1, -28, 0, 10),
		Position = UD2_N(0, 14, 1, -22),
		Corner = 5,
	})

	self.Holder = holder
	self.Card = card
	self.Label = label
	self.ValueLabel = valueLabel
	self._core = core

	GlobalProgressState.Bars[self] = true

	self:_Refresh()
	Tween(card, 0.35, { GroupTransparency = 0, Position = UD2_N(0, 0, 0, 0) }, Enum.EasingStyle.Quint)
	self:_CheckComplete()
	return self
end

function GlobalProgressBar:_Refresh()
	self.ValueLabel.Text = FormatProgressText(self._core, self._showPercentage, self._format, nil)
end

function GlobalProgressBar:_Unregister()
	GlobalProgressState.Bars[self] = nil
end

function GlobalProgressBar:_CheckComplete()
	if self.State == "Finishing" and self._core.GetValue() < self._core.GetMax() then
		self.State = "Active"
		self._finishToken += 1
		return
	end
	if self.State ~= "Active" or self._core.GetValue() < self._core.GetMax() then
		return
	end
	if not self._autoRemove then
		return
	end
	self.State = "Finishing"
	self._finishToken += 1
	local token = self._finishToken
	if self._onComplete then
		task.spawn(self._onComplete)
	end
	task.delay(0.35 + self._linger, function()
		if self.State == "Finishing" and self._finishToken == token then
			self:_Dismiss()
		end
	end)
end

function GlobalProgressBar:_Dismiss()
	if self.State == "Removing" or self.State == "Destroyed" then
		return
	end
	self.State = "Removing"
	self:_Unregister()
	local holder = self.Holder
	local card = self.Card
	if not holder.Parent then
		return
	end
	Tween(card, 0.3, { GroupTransparency = 1, Position = UD2_N(0, 0, 0, 18) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.delay(0.2, function()
		if self.State == "Removing" and holder.Parent then
			Tween(holder, 0.2, { Size = UD2_N(1, 0, 0, 0) })
		end
	end)
	task.delay(0.45, function()
		if self.State == "Removing" then
			self:Destroy()
		end
	end)
end

function GlobalProgressBar:SetText(text: string)
	if self.State == "Destroyed" then
		return
	end
	self.Label.Text = tostring(text)
end

function GlobalProgressBar:GetText(): string
	return self.Label.Text
end

function GlobalProgressBar:SetValue(value: number)
	if self.State == "Destroyed" or self.State == "Removing" then
		return
	end
	self._core.SetValue(value)
	self:_Refresh()
	self:_CheckComplete()
end

function GlobalProgressBar:GetValue(): number
	return self._core.GetValue()
end

function GlobalProgressBar:SetMax(max: number)
	if self.State == "Destroyed" or self.State == "Removing" then
		return
	end
	if self._core.SetMax(max) then
		self:_Refresh()
		self:_CheckComplete()
	end
end

function GlobalProgressBar:GetMax(): number
	return self._core.GetMax()
end

function GlobalProgressBar:GetPercent(): number
	return self._core.GetRatio() * 100
end

function GlobalProgressBar:IsActive(): boolean
	return self.State == "Active" or self.State == "Finishing"
end

function GlobalProgressBar:Remove()
	if self.State == "Active" or self.State == "Finishing" then
		self:_Dismiss()
	end
end

function GlobalProgressBar:Cancel()
	if self.State == "Active" or self.State == "Finishing" then
		if self._onCancel then
			task.spawn(self._onCancel)
		end
		self:_Dismiss()
	end
end

function GlobalProgressBar:Destroy()
	if self.State == "Destroyed" then
		return
	end
	self.State = "Destroyed"
	self:_Unregister()
	self._core.Destroy()
	if self.Holder and self.Holder.Parent then
		self.Holder:Destroy()
	end
end

local GRIPPER_HOLD_TIME = 1
local GRIPPER_HIT_WIDTH = 64
local GRIPPER_HIT_HEIGHT = 36
local GRIPPER_BAR_WIDTH = 26
local GRIPPER_BAR_HEIGHT = 3

local function CreateGripper(parent, maid, config)
	config = config or {}
	local zIndex = config.ZIndex or 3
	local hit = Create("TextButton", {
		Name = config.Name or "Gripper",
		Size = config.Size or UD2_N(0, GRIPPER_HIT_WIDTH, 0, GRIPPER_HIT_HEIGHT),
		AnchorPoint = config.AnchorPoint or Vector2.new(0.5, 0),
		Position = config.Position,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = zIndex,
		Visible = config.Visible ~= false,
		Parent = parent,
	})
	-- Compact horizontal bar grip, matching the original section grip bar.
	-- Touch viewports get a wider bar so it stays easy to see and grab on mobile.
	local touch = IsTouchViewport(workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize)
	local barWidth
	if touch then
		barWidth = config.MobileBarWidth or 40
	else
		barWidth = config.DesktopBarWidth or GRIPPER_BAR_WIDTH
	end
	local barHeight = touch and math.max(GRIPPER_BAR_HEIGHT + 1, 4) or GRIPPER_BAR_HEIGHT
	local visual = Create("Frame", {
		Name = "GripVisual",
		Size = UD2_N(0, barWidth, 0, barHeight),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UD2_N(0.5, 0, 0, config.BarOffsetY or 5),
		BackgroundColor3 = T.TextMuted,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = zIndex + 1,
		Parent = hit,
	})
	AddCorner(visual, 2)
	local progress = Create("Frame", {
		Name = "HoldProgress",
		Size = UD2_N(0, 0, 1, 0),
		BackgroundColor3 = T.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = zIndex + 2,
		Parent = visual,
	})
	AddCorner(progress, 2)

	local active = false
	local holding = false
	local hovered = false
	local function refresh()
		local lit = active or (hovered and not holding)
		Tween(visual, 0.15, { BackgroundColor3 = lit and T.Accent or T.TextMuted })
	end
	refresh()

	local progressTween = nil
	local function StartHold(duration)
		holding = true
		refresh()
		if progressTween then
			progressTween:Cancel()
		end
		progress.Size = UD2_N(0, 0, 1, 0)
		progressTween = TweenService:Create(
			progress,
			TweenInfo.new(duration or GRIPPER_HOLD_TIME, Enum.EasingStyle.Linear),
			{ Size = UD2_N(1, 0, 1, 0) }
		)
		progressTween:Play()
		return progressTween
	end
	local function StopHold()
		if progressTween then
			progressTween:Cancel()
			progressTween = nil
		end
		holding = false
		Tween(progress, 0.15, { Size = UD2_N(0, 0, 1, 0) })
		refresh()
	end
	local function SetActive(value)
		active = not not value
		refresh()
	end

	if maid then
		maid:Add(hit.MouseEnter:Connect(function()
			hovered = true
			refresh()
		end))
		maid:Add(hit.MouseLeave:Connect(function()
			hovered = false
			refresh()
		end))
	end

	return {
		Hit = hit,
		Visual = visual,
		Progress = progress,
		StartHold = StartHold,
		StopHold = StopHold,
		SetActive = SetActive,
		Refresh = refresh,
	}
end

function Section.new(tab, config: SectionConfig, parent: Frame?): SectionObject
	config = config or {}
	local self = setmetatable({}, Section)
	self._maid = Maid.new()
	self.Tab = tab
	self.Window = tab.Window
	self.Title = config.Title or "Section"
	self.Visible = true
	self.Elements = {}
	self._popout = nil
	self.DockMode = false
	if config.Undockable ~= nil then
		self.Undockable = not not config.Undockable
	else
		self.Undockable = self.Window.Undockable
	end
	self.Column = nil
	self._home = nil
	self._docking = false
	self._dockSuppressUntil = 0
	SectionOrder += 1

	self.Frame = Create("Frame", {
		Name = "Section_" .. self.Title,
		LayoutOrder = SectionOrder,
		Size = UD2_N(1, 0, 0, 36),
		BackgroundColor3 = T.Section,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent or tab.ScrollFrame,
	})
	AddCorner(self.Frame, 10)
	self.Stroke = AddStroke(self.Frame, T.Border, 1)

	self.Header = Create("TextButton", {
		Name = "Header",
		Size = UD2_N(1, 0, 0, 36),
		BackgroundColor3 = T.SectionHeader,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Parent = self.Frame,
	})
	AddCorner(self.Header, 10)

	self.HeaderLabel = Create("TextLabel", {
		Size = UD2_N(1, -84, 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = self.Title,
		TextColor3 = T.Text,
		TextSize = Sz(14),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = self.Header,
	})

	self.Arrow = Create("TextLabel", {
		Size = UD2_N(0, 20, 0, 20),
		Position = UD2_N(1, -30, 0.5, -10),
		BackgroundTransparency = 1,
		Text = "▼",
		TextColor3 = T.TextDim,
		TextSize = Sz(18),
		Font = Enum.Font.GothamBold,
		Parent = self.Header,
	})

	local gripper = CreateGripper(self.Frame, self._maid, {
		Name = "Gripper",
		Size = UD2_N(0, GRIPPER_HIT_WIDTH, 0, GRIPPER_HIT_HEIGHT),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UD2_N(0.5, 0, 0, 0),
		BarOffsetY = 5,
		ZIndex = 4,
		Visible = self.Undockable,
	})
	self.Gripper = gripper.Hit
	self._gripper = gripper
	self._holdInput = nil
	self._holdOrigin = nil

	local function cancelGripperHold()
		if self._holdInput then
			self._holdInput = nil
			self._holdOrigin = nil
			gripper.StopHold()
		end
	end

	self._maid:Add(self.Gripper.InputBegan:Connect(function(input)
		if self:_IsDockSuppressed() or not self.Undockable or self._popout then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch then
			if self._holdInput then
				return
			end
			self._holdInput = input
			self._holdOrigin = Vector2.new(input.Position.X, input.Position.Y)
			gripper.StartHold(GRIPPER_HOLD_TIME)
			PlayHaptic("Grab")
			task.delay(GRIPPER_HOLD_TIME, function()
				if self._holdInput ~= input or not self.Undockable or self._popout or not self.Frame.Parent then
					return
				end
				self._holdInput = nil
				self._holdOrigin = nil
				gripper.StopHold()
				PlayHaptic("Undock")
				if not self.Window:_StartHeldDrag(self, input) then
					self:Popout()
				end
			end)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			self.Window:_DockPress(self, input, "Gripper")
		end
	end))
	self._maid:Add(UserInputService.InputChanged:Connect(function(input)
		if self._holdInput and input == self._holdInput then
			local moved = (Vector2.new(input.Position.X, input.Position.Y) - self._holdOrigin).Magnitude
			if moved > DOCK_TAP_SLOP then
				cancelGripperHold()
			end
		end
	end))
	self._maid:Add(UserInputService.InputEnded:Connect(function(input)
		if self._holdInput and input == self._holdInput then
			cancelGripperHold()
		end
	end))

	self.ContentHolder = Create("Frame", {
		Name = "ContentHolder",
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UD2_N(0, 0, 0, 36),
		BackgroundTransparency = 1,
		Parent = self.Frame,
	})
	AddPadding(self.ContentHolder, 8)
	local ListLayout = AddListLayout(self.ContentHolder, 6)
	if config.ListConfig then
		for prop, value in config.ListConfig do
			ListLayout[prop] = value
		end
	end

	local activeTween = nil

	local function setCollapsed(collapsed, instant)
		self.Collapsed = collapsed
		task.defer(function()
			local contentHeight = self.ContentHolder.AbsoluteSize.Y / self.Window.UIScaleValue
			local targetHeight = 36 + (collapsed and 0 or contentHeight)
			if activeTween then
				activeTween:Cancel()
			end
			Tween(self.Arrow, 0.3, { Rotation = collapsed and -90 or 0 })
			if instant then
				self.Frame.Size = UD2_N(1, 0, 0, targetHeight)
			else
				activeTween = Tween(
					self.Frame,
					0.35,
					{ Size = UD2_N(1, 0, 0, targetHeight) },
					Enum.EasingStyle.Quint,
					Enum.EasingDirection.Out
				)
			end
		end)
	end

	self._maid:Add(self.ContentHolder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not self.Collapsed and not self._popout then
			self.Frame.Size = UD2_N(1, 0, 0, 36 + self.ContentHolder.AbsoluteSize.Y / self.Window.UIScaleValue)
		end
	end))

	self.Collapsed = config.StartCollapsed ~= nil and config.StartCollapsed or false
	setCollapsed(self.Collapsed, true)

	self._maid:Add(self.Header.MouseButton1Click:Connect(function()
		if self:_IsDockSuppressed() then
			return
		end
		setCollapsed(not self.Collapsed, false)
	end))

	return self
end

function Section:SetVisible(visible: boolean)
	self.Visible = visible
	if self._popout then
		self._popout:SetVisible(visible)
	else
		self.Frame.Visible = visible
	end
end

function Section:Popout(config: PopoutConfig?)
	if not self.Frame or not self.Frame.Parent or not self.Undockable then
		return
	end
	if self._holdInput then
		self._holdInput = nil
		self._holdOrigin = nil
		self._gripper.StopHold()
	end
	local existing = self._popout
	if existing then
		if config then
			existing:Configure(config)
		end
		existing:BringToFront()
		return
	end
	Popout.new(self, config)
end

function Section:Dock()
	if self._popout then
		self.Window:_DockHome(self)
	end
end

function Section:_IsDockSuppressed(): boolean
	return os.clock() < self._dockSuppressUntil
end

function Section:_UpdateDockWidgets()
	if self.Gripper then
		self.Gripper.Visible = self.Undockable and not self._popout
	end
end

function Section:SetUndockable(undockable: boolean)
	undockable = not not undockable
	if self.Undockable == undockable then
		return
	end
	self.Undockable = undockable
	if not undockable then
		self:SetDockMode(false)
		self.Window:_ForgetSection(self)
		if self._popout then
			self:Dock()
		end
	end
	self:_UpdateDockWidgets()
end

function Section:GetUndockable(): boolean
	return self.Undockable
end

function Section:_RefreshDock()
	self:_UpdateDockWidgets()
	Tween(self.Stroke, 0.15, { Color = T.Border, Thickness = 1 })
	local popout = self._popout
	if popout then
		popout:_RefreshDock()
	end
end

function Section:SetDockMode(active: boolean)
	-- Legacy API: docking mode was replaced by the gripper. Kept as a no-op.
	self.DockMode = false
end

function Section:GetDockMode(): boolean
	return false
end

function Section:ToggleDockMode()
	-- Legacy API: no-op. Hold the gripper on touch or drag it with a mouse.
end

function Section:TogglePopout(config: PopoutConfig?)
	if self._popout then
		self:Dock()
	else
		self:Popout(config)
	end
end

function Section:IsPoppedOut(): boolean
	return self._popout ~= nil
end

function Section:_CreateElementFrame(config, height, ElementType)
	local frame = Create("Frame", {
		Name = ElementType or "Element",
		Size = UD2_N(1, 0, 0, height or 36),
		BackgroundColor3 = T.Element,
		BorderSizePixel = 0,
		LayoutOrder = config and config.ListOrder or 0,
		Parent = self.ContentHolder,
	})
	AddCorner(frame, 8)
	return frame
end

function Section:AddButton(config: ButtonConfig): ButtonElement
	config = config or {}
	local element = ButtonElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddSlider(config: SliderConfig): SliderElement
	config = config or {}
	local element = SliderElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddToggle(config: ToggleConfig): ToggleElement
	config = config or {}
	local element = ToggleElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddLabel(config: LabelConfig): LabelElement
	config = config or {}
	local element = LabelElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddDropdown(config: DropdownConfig): DropdownElement
	config = config or {}
	local element = DropdownElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddMultiSelectDropdown(config: MultiSelectDropdownConfig): MultiSelectDropdownElement
	config = config or {}
	local element = MultiSelectDropdownElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddOptionGrid(config: OptionGridConfig): OptionGridElement
	config = config or {}
	local element = OptionGridElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddTextBox(config: TextBoxConfig): TextBoxElement
	config = config or {}
	local element = TextBoxElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddColorPicker(config: ColorPickerConfig): ColorPickerElement
	config = config or {}
	local element = ColorPickerElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddKeybind(config: KeyInputConfig): KeyInputElement
	config = config or {}
	local element = KeyInputElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddCheckbox(config: CheckboxConfig): CheckboxElement
	config = config or {}
	local element = CheckboxElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddTextArea(config: TextAreaConfig): TextAreaElement
	config = config or {}
	local element = TextAreaElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddDivider(config: DividerConfig?): DividerElement
	config = config or {}
	local element = DividerElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:AddProgressBar(config: ProgressBarConfig): ProgressBarElement
	config = config or {}
	local element = ProgressBarElement.new(self, config)
	table.insert(self.Elements, element)
	return element
end

function Section:Destroy()
	self.DockMode = false
	self.Window:_ForgetSection(self)
	for _, element in self.Elements do
		if element.Destroy then
			element:Destroy()
		end
	end
	if self._popout then
		self._popout:Destroy(false)
	end
	self._maid:Destroy()
	if self.Frame and self.Frame.Parent then
		self.Frame:Destroy()
	end
end

local POPOUT_MIN_WIDTH = 150
local POPOUT_MIN_HEIGHT = 84
local POPOUT_TOP_INSET = 36
local POPOUT_BOTTOM_INSET = 20
local POPOUT_SIDE_INSET = 12
local POPOUT_CORNER = 10
local POPOUT_DOUBLE_CLICK = 0.35

local function GetScreenSize(window)
	local size = window.ScreenGui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		local camera = workspace.CurrentCamera
		size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	end
	return size
end

local function GetViewportSize(window)
	return GetScreenSize(window) / window.UIScaleValue
end

local function ResolveVector2(value, basis)
	if typeof(value) == "Vector2" then
		return value
	end
	if typeof(value) == "UDim2" then
		return Vector2.new(value.X.Scale * basis.X + value.X.Offset, value.Y.Scale * basis.Y + value.Y.Offset)
	end
	return nil
end

local function IsPrimaryInput(input)
	local inputType = input.UserInputType
	return inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch
end

function Popout.new(section, config)
	config = config or {}
	local window = section.Window
	local layer = window:_GetPopoutLayer()
	local self = setmetatable({}, Popout)
	local maid = Maid.new()
	self.Section = section
	self.Window = window
	self.Layer = layer
	self.Content = section.ContentHolder
	self._maid = maid
	self._lastClick = 0
	self._hover = nil
	self._interaction = nil
	self._destroyed = false

	for _, element in section.Elements do
		if element._pickerOpen and element._pickerOpen() then
			element:_Close()
		end
	end

	local viewport = GetViewportSize(window)
	window:_RecordHome(section)
	local saved = (not config._Lift) and PopoutMemory[section] or nil
	local scale = window.UIScaleValue
	local docked = section.Frame.AbsoluteSize / scale
	local width = docked.X > 0 and docked.X or 240
	local height = nil
	local autoHeight = true
	if saved then
		width = saved.W
		height = saved.H
		autoHeight = saved.AutoHeight
	end
	local sizeOverride = ResolveVector2(config.Size, viewport)
	if sizeOverride then
		width = sizeOverride.X
		height = sizeOverride.Y
		autoHeight = false
	end
	if not height then
		height = POPOUT_TOP_INSET + POPOUT_BOTTOM_INSET + math.max(self.Content.AbsoluteSize.Y / scale, 36)
	end
	self.AutoHeight = autoHeight

	local x, y
	local positionOverride = ResolveVector2(config.Position, viewport)
	if positionOverride then
		x, y = positionOverride.X, positionOverride.Y
	elseif saved then
		x, y = saved.X, saved.Y
	elseif section.Tab.Active and window.IsOpen then
		local origin = (section.Frame.AbsolutePosition - layer.Frame.AbsolutePosition) / scale
		x, y = origin.X + 14, origin.Y + 14
	else
		x = (viewport.X - width) / 2 + #layer.Popouts * 24
		y = (viewport.Y - height) / 2 + #layer.Popouts * 24
	end

	layer.TopZ += 1
	local frame = Create("Frame", {
		Name = "Popout_" .. section.Title,
		Size = UD2_N(0, width, 0, height),
		Position = UD2_N(0, x, 0, y),
		BackgroundColor3 = T.Section,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = layer.TopZ,
		Visible = section.Visible,
		Parent = layer.Frame,
	})
	maid:Add(frame)
	AddCorner(frame, POPOUT_CORNER)
	self.Stroke = AddStroke(frame, T.Border, 1)
	self.Frame = frame
	self._resizeHits = {}
	self._dragging = false
	self._validDrop = false

	self.Scroll = Create("ScrollingFrame", {
		Name = "PopoutScroll",
		Size = UD2_N(1, -POPOUT_SIDE_INSET * 2, 1, -(POPOUT_TOP_INSET + POPOUT_BOTTOM_INSET)),
		Position = UD2_N(0, POPOUT_SIDE_INSET, 0, POPOUT_TOP_INSET),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = frame,
	})

	self.PickerShadow = Create("Frame", {
		Name = "PickerShadow",
		Size = UD2_N(1, 0, 1, 0),
		BackgroundColor3 = C3_FRGB(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 50,
		Visible = false,
		Parent = frame,
	})
	AddCorner(self.PickerShadow, POPOUT_CORNER)
	local shadowButton = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 51,
		Parent = self.PickerShadow,
	})
	maid:Add(shadowButton.MouseButton1Click:Connect(function()
		if window._currentColorPicker then
			window._currentColorPicker:_Close()
		end
	end))

	local dragGrip = CreateGripper(frame, maid, {
		Name = "DragHit",
		Size = UD2_N(0, GRIPPER_HIT_WIDTH, 0, POPOUT_TOP_INSET),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UD2_N(0.5, 0, 0, 0),
		DesktopBarWidth = 32,
		MobileBarWidth = 44,
		BarOffsetY = 8,
		ZIndex = 4,
	})
	self._gripper = dragGrip
	maid:Add(dragGrip.Hit.MouseEnter:Connect(function()
		self._hover = "Drag"
		self:_Paint()
	end))
	maid:Add(dragGrip.Hit.MouseLeave:Connect(function()
		if self._hover == "Drag" then
			self._hover = nil
			self:_Paint()
		end
	end))
	maid:Add(dragGrip.Hit.InputBegan:Connect(function(input)
		if IsPrimaryInput(input) then
			self:_OnPress("Drag", input)
		end
	end))

	local resizeAnchor = Create("Frame", {
		Name = "ResizeIndicators",
		Size = UD2_N(0, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 1),
		Position = UD2_N(1, -POPOUT_CORNER, 1, -POPOUT_CORNER),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = frame,
	})
	local vBar = Create("Frame", {
		Name = "ResizeWidthIndicator",
		Size = UD2_N(0, 3, 0, 16),
		Position = UD2_N(0, 4, 0, -19),
		BackgroundColor3 = T.TextMuted,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = resizeAnchor,
	})
	-- Outer end rounded, inner end (toward the corner arc) sharp.
	Create("UICorner", {
		TopLeftRadius = UDim.new(0, 2),
		TopRightRadius = UDim.new(0, 2),
		BottomLeftRadius = UDim.new(0, 0),
		BottomRightRadius = UDim.new(0, 0),
		Parent = vBar,
	})
	local hBar = Create("Frame", {
		Name = "ResizeHeightIndicator",
		Size = UD2_N(0, 16, 0, 3),
		Position = UD2_N(0, -19, 0, 4),
		BackgroundColor3 = T.TextMuted,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = resizeAnchor,
	})
	-- Outer end rounded, inner end (toward the corner arc) sharp.
	Create("UICorner", {
		TopLeftRadius = UDim.new(0, 2),
		BottomLeftRadius = UDim.new(0, 2),
		TopRightRadius = UDim.new(0, 0),
		BottomRightRadius = UDim.new(0, 0),
		Parent = hBar,
	})
	-- Original clipped quarter-circle arc, with sharp flat ends.
	local cornerArc = Create("Frame", {
		Name = "ResizeCornerIndicator",
		Size = UD2_N(0, 8, 0, 8),
		Position = UD2_N(0, -1, 0, -1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = resizeAnchor,
	})
	local arcCircle = Create("Frame", {
		Name = "ResizeArc",
		Size = UD2_N(0, 10, 0, 10),
		Position = UD2_N(0, -5, 0, -5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = cornerArc,
	})
	AddCorner(arcCircle, 5)
	local arcStroke = AddStroke(arcCircle, T.TextMuted, 3)

	self._indicators = {
		Drag = function(color)
			-- The gripper paints its own hover and active states with theme tokens.
		end,
		ResizeX = function(color)
			Paint(vBar, "BackgroundColor3", color)
		end,
		ResizeY = function(color)
			Paint(hBar, "BackgroundColor3", color)
		end,
		ResizeXY = function(color)
			Paint(arcStroke, "Color", color)
		end,
	}

	Create("TextLabel", {
		Name = "PopoutTitle",
		Size = UD2_N(0.5, -28, 0, POPOUT_TOP_INSET),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = section.Title,
		TextColor3 = T.TextDim,
		TextSize = Sz(11),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		Parent = frame,
	})

	local function makeHit(name, kind, size, anchor, position)
		local hit = Create("TextButton", {
			Name = name,
			Size = size,
			AnchorPoint = anchor,
			Position = position,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 4,
			Parent = frame,
		})
		maid:Add(hit.MouseEnter:Connect(function()
			self._hover = kind
			self:_Paint()
		end))
		maid:Add(hit.MouseLeave:Connect(function()
			if self._hover == kind then
				self._hover = nil
				self:_Paint()
			end
		end))
		maid:Add(hit.InputBegan:Connect(function(input)
			if IsPrimaryInput(input) then
				self:_OnPress(kind, input)
			end
		end))
		if kind ~= "Drag" then
			table.insert(self._resizeHits, hit)
		end
		return hit
	end

	makeHit("ResizeWidthHit", "ResizeX", UD2_N(0, 12, 0, 36), Vector2.new(1, 1), UD2_N(1, 0, 1, -20))
	makeHit("ResizeHeightHit", "ResizeY", UD2_N(0, 36, 0, 12), Vector2.new(1, 1), UD2_N(1, -20, 1, 0))
	makeHit("ResizeCornerHit", "ResizeXY", UD2_N(0, 20, 0, 20), Vector2.new(1, 1), UD2_N(1, 0, 1, 0))

	local content = self.Content
	local padding = content:FindFirstChildOfClass("UIPadding")
	local list = content:FindFirstChildOfClass("UIListLayout")
	self._padding = padding
	self._list = list
	self._restore = {
		Parent = content.Parent,
		Position = content.Position,
		Size = content.Size,
		AutomaticSize = content.AutomaticSize,
		Padding = padding and {
			Top = padding.PaddingTop,
			Bottom = padding.PaddingBottom,
			Left = padding.PaddingLeft,
			Right = padding.PaddingRight,
		},
		ListPadding = list and list.Padding,
		ListVerticalFlex = list and list.VerticalFlex or nil,
	}
	content.Parent = self.Scroll
	content.Position = UD2_N(0, 0, 0, 0)
	content.AutomaticSize = Enum.AutomaticSize.None
	if list then
		list.VerticalFlex = Enum.UIFlexAlignment.None
	end

	section._popout = self
	section.Frame.Visible = false
	table.insert(layer.Popouts, self)
	self:_Apply(x, y, width, height)
	self:_Paint()
	self:_RefreshDock()
	section:_UpdateDockWidgets()

	local function refreshContentLayout()
		self:_UpdateContentLayout()
	end
	local function watchElement(child)
		if child:IsA("GuiObject") then
			maid:Add(child:GetPropertyChangedSignal("Size"):Connect(refreshContentLayout))
			maid:Add(child:GetPropertyChangedSignal("Visible"):Connect(refreshContentLayout))
			maid:Add(child:GetPropertyChangedSignal("LayoutOrder"):Connect(refreshContentLayout))
		end
	end
	for _, child in ipairs(content:GetChildren()) do
		watchElement(child)
	end
	maid:Add(content.ChildAdded:Connect(function(child)
		watchElement(child)
		refreshContentLayout()
	end))
	maid:Add(content.ChildRemoved:Connect(refreshContentLayout))

	return self
end

function Popout:_MeasureNaturalHeight()
	local content = self.Content
	local padding = self._padding
	local list = self._list
	local total = 0
	if padding then
		total += padding.PaddingTop.Offset + padding.PaddingBottom.Offset
	end
	local gap = list and list.Padding.Offset or 0
	local viewportHeight = math.max(self.H - POPOUT_TOP_INSET - POPOUT_BOTTOM_INSET, 0)
	local count = 0
	for _, child in ipairs(content:GetChildren()) do
		if child:IsA("GuiObject") and child.Visible then
			if count > 0 then
				total += gap
			end
			local ySize = child.Size.Y
			local height = ySize.Offset
			if ySize.Scale ~= 0 then
				height += ySize.Scale * viewportHeight
			end
			total += height
			count += 1
		end
	end
	return math.max(total, 0)
end

function Popout:_UpdateContentLayout()
	if self._destroyed or self._animating or not self.Frame or not self.Content then
		return
	end
	local viewport = GetViewportSize(self.Window)
	local natural = self:_MeasureNaturalHeight()
	self._naturalHeight = natural
	if self.AutoHeight then
		local desired = POPOUT_TOP_INSET + POPOUT_BOTTOM_INSET + natural
		local available = math.max(viewport.Y - self.Y, POPOUT_MIN_HEIGHT)
		local targetHeight = math.min(desired, available)
		if math.abs(targetHeight - self.H) >= 0.5 then
			self._updatingLayout = true
			self:_Apply(self.X, self.Y, self.W, targetHeight)
			self._updatingLayout = false
		end
	end
	local viewportHeight = math.max(self.H - POPOUT_TOP_INSET - POPOUT_BOTTOM_INSET, 0)
	local displayHeight = math.max(natural, viewportHeight)
	self.Content.Size = UD2_N(1, 0, 0, displayHeight)
	if self._list then
		if displayHeight > natural + 0.5 then
			self._list.VerticalFlex = Enum.UIFlexAlignment.SpaceBetween
		else
			self._list.VerticalFlex = Enum.UIFlexAlignment.None
		end
	end
end

function Popout:_Apply(x, y, w, h)
	local viewport = GetViewportSize(self.Window)
	w = math.clamp(math.floor(w + 0.5), math.min(POPOUT_MIN_WIDTH, viewport.X), viewport.X)
	h = math.clamp(math.floor(h + 0.5), math.min(POPOUT_MIN_HEIGHT, viewport.Y), viewport.Y)
	x = math.clamp(math.floor(x + 0.5), 0, math.max(0, viewport.X - w))
	y = math.clamp(math.floor(y + 0.5), 0, math.max(0, viewport.Y - h))
	self.X, self.Y, self.W, self.H = x, y, w, h
	self.Frame.Position = UD2_N(0, x, 0, y)
	self.Frame.Size = UD2_N(0, w, 0, h)
	if not self._updatingLayout then
		self:_UpdateContentLayout()
	end
end

function Popout:_FitHeight()
	self:_UpdateContentLayout()
end

function Popout:_Remember()
	PopoutMemory[self.Section] = {
		X = self.X,
		Y = self.Y,
		W = self.W,
		H = self.H,
		AutoHeight = self.AutoHeight,
	}
end

function Popout:_Paint()
	local active = self._interaction and self._interaction.Kind or self._hover
	for kind, paint in self._indicators do
		paint(kind == active and T.Accent or T.TextMuted)
	end
end

function Popout:BringToFront()
	local layer = self.Layer
	if self.Frame.ZIndex == layer.TopZ then
		return
	end
	layer.TopZ += 1
	self.Frame.ZIndex = layer.TopZ
end

function Popout:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function Popout:_RefreshStroke()
	local section = self.Section
	local active = self._dragging
	local color = T.Border
	if self._dragging and self._validDrop then
		color = C3_FRGB(70, 200, 120)
	elseif active then
		color = T.Accent
	end
	Tween(self.Stroke, 0.15, { Color = color, Thickness = active and 2 or 1 })
end

function Popout:_RefreshDock()
	self:_RefreshStroke()
end

function Popout:SetDragging(dragging: boolean, validDrop: boolean?)
	self._dragging = dragging
	self._validDrop = dragging and validDrop == true
	if self._gripper then
		self._gripper.SetActive(dragging)
	end
	self:_RefreshStroke()
end

function Popout:Configure(config)
	local viewport = GetViewportSize(self.Window)
	local size = ResolveVector2(config.Size, viewport)
	local position = ResolveVector2(config.Position, viewport)
	if size then
		self.AutoHeight = false
	end
	self:_Apply(
		position and position.X or self.X,
		position and position.Y or self.Y,
		size and size.X or self.W,
		size and size.Y or self.H
	)
	self:_Remember()
end

function Popout:_OnPress(kind, input)
	if self._interaction or self._destroyed then
		return
	end
	if kind == "Drag" then
		local now = os.clock()
		if now - self._lastClick <= POPOUT_DOUBLE_CLICK then
			self._lastClick = 0
			self.Window:_DockHome(self.Section, input.UserInputType == Enum.UserInputType.Touch)
			return
		end
		self._lastClick = now
		self:BringToFront()
		self.Window:_DockPress(self.Section, input, "Handle")
		return
	end
	self:BringToFront()
	if kind == "ResizeY" or kind == "ResizeXY" then
		self.AutoHeight = false
	end

	local origin = Vector2.new(input.Position.X, input.Position.Y)
	local startX, startY, startW, startH = self.X, self.Y, self.W, self.H
	local interaction = { Kind = kind, Moved = false, Connections = {} }
	self._interaction = interaction

	interaction.Connections[1] = UserInputService.InputChanged:Connect(function(changed)
		local inputType = changed.UserInputType
		if inputType ~= Enum.UserInputType.MouseMovement and inputType ~= Enum.UserInputType.Touch then
			return
		end
		local delta = (Vector2.new(changed.Position.X, changed.Position.Y) - origin) / self.Window.UIScaleValue
		if delta.Magnitude > 4 then
			interaction.Moved = true
		end
		if kind == "Drag" then
			self:_Apply(startX + delta.X, startY + delta.Y, startW, startH)
			return
		end
		local viewport = GetViewportSize(self.Window)
		local minW = math.min(POPOUT_MIN_WIDTH, viewport.X)
		local minH = math.min(POPOUT_MIN_HEIGHT, viewport.Y)
		local w, h = startW, startH
		if kind ~= "ResizeY" then
			w = math.clamp(startW + delta.X, minW, math.max(minW, viewport.X - startX))
		end
		if kind ~= "ResizeX" then
			h = math.clamp(startH + delta.Y, minH, math.max(minH, viewport.Y - startY))
		end
		self:_Apply(startX, startY, w, h)
	end)
	interaction.Connections[2] = UserInputService.InputEnded:Connect(function(ended)
		if IsPrimaryInput(ended) then
			self:_EndInteraction()
		end
	end)
	self:_Paint()
end

function Popout:_EndInteraction()
	local interaction = self._interaction
	if not interaction then
		return
	end
	self._interaction = nil
	for _, connection in interaction.Connections do
		connection:Disconnect()
	end
	if interaction.Moved then
		self._lastClick = 0
	end
	self:_Remember()
	self:_Paint()
end

function Popout:Destroy(restore: boolean?)
	if self._destroyed then
		return
	end
	local section = self.Section
	for _, element in section.Elements do
		if element._pickerOpen and element._pickerOpen() then
			element:_Close()
		end
	end
	self:_EndInteraction()
	self._destroyed = true
	self:_Remember()

	local popouts = self.Layer.Popouts
	local index = table.find(popouts, self)
	if index then
		table.remove(popouts, index)
	end

	section._popout = nil

	if restore then
		local content = self.Content
		local original = self._restore
		content.Parent = original.Parent
		content.Position = original.Position
		content.AutomaticSize = original.AutomaticSize or Enum.AutomaticSize.None
		content.Size = original.Size
		if self._padding and original.Padding then
			self._padding.PaddingTop = original.Padding.Top
			self._padding.PaddingBottom = original.Padding.Bottom
			self._padding.PaddingLeft = original.Padding.Left
			self._padding.PaddingRight = original.Padding.Right
		end
		if self._list then
			if original.ListPadding then
				self._list.Padding = original.ListPadding
			end
			self._list.VerticalFlex = original.ListVerticalFlex or Enum.UIFlexAlignment.None
		end
		section.Frame.Visible = section.Visible
		section:_UpdateDockWidgets()
	end

	self._maid:Destroy()
end

local function NewColumnSection(column: ColumnObject, config: SectionConfig): SectionObject
	config = config or {}
	local tab = column.Tab
	local section = Section.new(tab, config, column.Frame)
	section.Column = column
	table.insert(tab.Sections, section)
	return section
end

function Tab.new(window, config: TabConfig): TabObject
	config = config or {}
	local columnCount = config.Columns or 1
	assert(type(columnCount) == "number" and columnCount >= 1 and columnCount < math.huge and columnCount % 1 == 0, "Columns must be a positive finite integer")
	assert(config.MaxColumnWidth == nil or typeof(config.MaxColumnWidth) == "UDim", "MaxColumnWidth must be a UDim")
	local self = setmetatable({}, Tab)
	self._maid = Maid.new()
	self.Window = window
	self.Title = config.Title or "Tab"
	self.Columns = columnCount
	self.MaxColumnWidth = config.MaxColumnWidth
	self.Sections = {}
	self.Active = false
	self.Visible = true

	local buttonWidth = math.clamp(TextService:GetTextSize(self.Title, ScaleText(13), Enum.Font.GothamBold, Vector2.new(100000, 32)).X + 38, 38, math.floor(100 * TextScaleState.Value))

	self.Button = Create("TextButton", {
		Name = "Tab_" .. self.Title,
		Size = UD2_N(0, buttonWidth, 0, 32),
		BackgroundColor3 = T.TabInactive,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Parent = window.TabHolder,
	})
	AddCorner(self.Button, 6)


	self.ButtonLabel = Create("TextLabel", {
		Size = UD2_N(1, -28, 1, 0),
		Position = UD2_N(0, 14, 0, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Text = self.Title,
		TextColor3 = T.TextDim,
		TextSize = Sz(13),
		Font = Enum.Font.GothamBold,
		Parent = self.Button,
	})

	self.ContentCanvas = Create("CanvasGroup", {
		Name = "TabCanvas_" .. self.Title,
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
		Parent = window.ContentArea,
	})

	self.ScrollFrame = Create("ScrollingFrame", {
		Name = "TabScroll_" .. self.Title,
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = T.Accent,
		CanvasSize = UD2_N(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = self.ContentCanvas,
	})
	AddPadding(self.ScrollFrame, 8)
	AddListLayout(self.ScrollFrame, 8, Enum.FillDirection.Horizontal)

	for index = 1, columnCount do
		local frame = Create("Frame", {
			Name = "Column_" .. index,
			Size = UD2_N(0, 200, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = self.ScrollFrame,
		})
		AddListLayout(frame, 8)
		self[index] = {
			Index = index,
			Frame = frame,
			Tab = self,
			NewSection = NewColumnSection,
		}
	end

	local function updateColumns()
		local contentWidth = window.ContentArea.AbsoluteSize.X / window.UIScaleValue
		local viewportWidth = self.ScrollFrame.AbsoluteWindowSize.X / window.UIScaleValue
		local minimumWidth = math.max(200, contentWidth / 2.5)
		local availableWidth = math.max(0, viewportWidth - 16)
		local columnWidth = math.max(minimumWidth, (availableWidth - 8 * (columnCount - 1)) / columnCount)
		local maximumWidth = self.MaxColumnWidth
		if maximumWidth then
			columnWidth = math.max(minimumWidth, math.min(columnWidth, contentWidth * maximumWidth.Scale + maximumWidth.Offset))
		end
		for index = 1, columnCount do
			self[index].Frame.Size = UD2_N(0, columnWidth, 0, 0)
		end
		local totalWidth = columnWidth * columnCount + 8 * (columnCount - 1) + 16
		local horizontal = columnCount > 2 or totalWidth > viewportWidth + 0.01
		self.ScrollFrame.AutomaticCanvasSize = horizontal and Enum.AutomaticSize.XY or Enum.AutomaticSize.Y
		self.ScrollFrame.ScrollingDirection = horizontal and Enum.ScrollingDirection.XY or Enum.ScrollingDirection.Y
		if not horizontal and self.ScrollFrame.CanvasPosition.X ~= 0 then
			self.ScrollFrame.CanvasPosition = Vector2.new(0, self.ScrollFrame.CanvasPosition.Y)
		end
	end

	self._maid:Add(window.ContentArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateColumns))
	self._maid:Add(self.ScrollFrame:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateColumns))
	updateColumns()

	self._maid:Add(self.Button.MouseEnter:Connect(function()
		if not self.Active then
			Tween(self.Button, 0.2, { BackgroundColor3 = T.TabHover })
		end
	end))

	self._maid:Add(self.Button.MouseLeave:Connect(function()
		if not self.Active then
			Tween(self.Button, 0.2, { BackgroundColor3 = T.TabInactive })
		end
	end))

	self._maid:Add(self.Button.MouseButton1Click:Connect(function()
		window:SwitchTab(self)
	end))

	return self
end

function Tab:NewSection(config: SectionConfig): SectionObject
	config = config or {}
	return self[1]:NewSection(config)
end

function Tab:SetActive(active: boolean)
	self.Active = active
	if active then
		Tween(self.Button, 0.3, { BackgroundColor3 = T.TabActive })
		Tween(self.ButtonLabel, 0.3, { TextColor3 = C3_FRGB(255, 255, 255) })
		self.ContentCanvas.Visible = true
		self.ContentCanvas.GroupTransparency = 1
		Tween(self.ContentCanvas, 0.35, { GroupTransparency = 0 })
	else
		Tween(self.Button, 0.3, { BackgroundColor3 = T.TabInactive })
		Tween(self.ButtonLabel, 0.3, { TextColor3 = T.TextDim })
		local canvas = self.ContentCanvas
		Tween(canvas, 0.2, { GroupTransparency = 1 })
		task.delay(0.2, function()
			if not self.Active then
				canvas.Visible = false
			end
		end)
	end
end

function Tab:SetVisible(visible: boolean)
	self.Visible = visible
	self.Button.Visible = visible
	self.Window:_UpdateTabBarWidth()
	if not visible then
		if self.Active then
			self:SetActive(false)
		end
	end
	self.ContentCanvas.Visible = visible and self.ContentCanvas.Visible or false
end

function Tab:Destroy()
	for _, section in self.Sections do
		section:Destroy()
	end
	self._maid:Destroy()
end

function Window.new(config: WindowConfig): WindowObject
	config = config or {}
	local self = setmetatable({}, Window)
	self._maid = Maid.new()
	self.Title = config.Title or "SimplismUI"
	self.TabBarLocation = config.TabBarLocation or "Top"
	assert(self.TabBarLocation == "Top" or self.TabBarLocation == "Left" or self.TabBarLocation == "Bottom" or self.TabBarLocation == "Right", "TabBarLocation must be Top, Left, Bottom, or Right")
	local verticalTabs = self.TabBarLocation == "Left" or self.TabBarLocation == "Right"
	self._verticalTabs = verticalTabs
	self._tabBarWidth = 0
	local function accommodateTabBar(size)
		self._baseSize = size
		local width = size.X.Offset + (verticalTabs and self._tabBarWidth or 0)
		if not config.OverrideSize and size.X.Scale == 0 then
			local viewport = GetCameraViewport()
			local viewportWidth = viewport.X / self.UIScaleValue
			local maxWidth = viewportWidth - 20
			if IsTouchViewport(viewport) then
				maxWidth = math.min(maxWidth, viewportWidth * 0.88)
			end
			width = math.min(width, math.max(maxWidth, 240))
		end
		return UD2_N(size.X.Scale, width, size.Y.Scale, size.Y.Offset)
	end
	self._accommodate = accommodateTabBar

	local cameraViewport = GetCameraViewport()
	if config.Haptics ~= nil then
		HapticState.Enabled = not not config.Haptics
	end
	if config.TextScale ~= nil then
		Library:SetTextScale(config.TextScale)
	elseif not TextScaleState.Manual then
		TextScaleState.Value = ComputeTextScale(cameraViewport)
		ApplyTextScale()
	end
	self._autoScale = config.UIScale == nil
	if config.UIScale ~= nil then
		self.UIScaleValue = math.clamp(tonumber(config.UIScale) or 1, 0.25, 3)
	else
		self.UIScaleValue = ComputeUIScale(cameraViewport)
	end

	if config.OverrideSize then
		self.Size = accommodateTabBar(config.Size)
		self._maid:Add(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_RefreshScale()
		end))
	else
		self.Size = accommodateTabBar(CalculateWindowSize(self.UIScaleValue))
		self._maid:Add(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:_RefreshScale()
			self.Size = accommodateTabBar(CalculateWindowSize(self.UIScaleValue))
			if self.IsOpen and (self.MainFrame and self.MainFrame:IsA("GuiObject")) then
				if self.IsMinimized then
					Tween(self.MainFrame, 0.3, { Size = UD2_N(self.Size.X.Scale, self.Size.X.Offset, 0, 40) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
				else
					Tween(self.MainFrame, 0.3, { Size = self.Size }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
				end
			end
		end))
	end

	assert(config.DockToggle == nil or config.DockToggle == "Auto" or type(config.DockToggle) == "boolean", "DockToggle must be \"Auto\" or a boolean")
	self.Undockable = config.Undockable ~= false
	if config.DockToggle == nil then
		self.DockToggleMode = "Auto"
	else
		self.DockToggleMode = config.DockToggle
	end

	self.Parent = config.Parent or nil
	self.Tabs = {}
	self.ActiveTab = nil
	self._visibilityButtons = {}
	self._currentColorPicker = nil
	self.IsMinimized = false
	self._toastStacks = {}

	local startVisible = true
	if config.StartVisible ~= nil then
		startVisible = not not config.StartVisible
	end
	self.IsOpen = startVisible

	if not self.Parent then
		self.ScreenGui = Create("ScreenGui", {
			Name = uuid(),
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = playerGui,
		})
	else
		self.ScreenGui = self.Parent
	end

	self.MainFrame = Create("CanvasGroup", {
		Name = "MainFrame",
		Size = self.Size,
		Position = UD2_N(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = T.Background,
		BorderSizePixel = 0,
		GroupTransparency = 0,
		ClipsDescendants = true,
		Active = true,
		Parent = self.ScreenGui,
	})
	AddCorner(self.MainFrame, 12)
	self._uiScale = Create("UIScale", { Scale = self.UIScaleValue, Parent = self.MainFrame })

	self.MainFrameStroke = AddStroke(self.MainFrame, T.Border, 1)
	self.MainFrameStroke.Transparency = startVisible and 0 or 1

	Create("Frame", {
		Name = "Shadow",
		Size = UD2_N(1, 30, 1, 30),
		Position = UD2_N(0.5, 0, 0.5, 5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = T.Shadow,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = self.MainFrame,
	})
	AddCorner(self.MainFrame:FindFirstChild("Shadow"), 16)

	self.TopBar = Create("Frame", {
		Name = "TopBar",
		Size = UD2_N(1, 0, 0, 40),
		BackgroundColor3 = T.TopBar,
		BorderSizePixel = 0,
		Parent = self.MainFrame,
	})
	AddCorner(self.TopBar, 12)

	Create("Frame", {
		Size = UD2_N(1, 0, 0, 12),
		Position = UD2_N(0, 0, 1, -12),
		BackgroundColor3 = T.TopBar,
		BorderSizePixel = 0,
		Parent = self.TopBar,
	})

	self.TitleLabel = Create("TextLabel", {
		Size = UD2_N(1, -90, 1, 0),
		Position = UD2_N(0, 14, 0, 0),
		BackgroundTransparency = 1,
		Text = self.Title,
		TextColor3 = T.Text,
		TextSize = Sz(16),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = self.TopBar,
	})

	local closeBtn = Create("TextButton", {
		Size = UD2_N(0, 28, 0, 28),
		Position = UD2_N(1, -36, 0.5, -14),
		BackgroundColor3 = T.CloseBtn,
		BorderSizePixel = 0,
		Text = "×",
		TextColor3 = C3_FRGB(255, 255, 255),
		TextSize = Sz(24),
		Font = Enum.Font.GothamBold,
		AutoButtonColor = false,
		Parent = self.TopBar,
	})
	AddCorner(closeBtn, 6)

	closeBtn.MouseEnter:Connect(function()
		Tween(closeBtn, 0.15, { BackgroundColor3 = T.CloseBtnHover })
	end)
	closeBtn.MouseLeave:Connect(function()
		Tween(closeBtn, 0.15, { BackgroundColor3 = T.CloseBtn })
	end)
	closeBtn.MouseButton1Click:Connect(function()
		self:SetVisible(false)
	end)

	local minimizeBtn = Create("TextButton", {
		Size = UD2_N(0, 28, 0, 28),
		Position = UD2_N(1, -68, 0.5, -14),
		BackgroundColor3 = T.TabInactive,
		BorderSizePixel = 0,
		Text = "-",
		TextColor3 = T.Text,
		TextSize = Sz(20),
		Font = Enum.Font.GothamBold,
		AutoButtonColor = false,
		Parent = self.TopBar,
	})
	AddCorner(minimizeBtn, 6)

	minimizeBtn.MouseEnter:Connect(function()
		Tween(minimizeBtn, 0.15, { BackgroundColor3 = T.TabHover })
	end)
	minimizeBtn.MouseLeave:Connect(function()
		Tween(minimizeBtn, 0.15, { BackgroundColor3 = T.TabInactive })
	end)
	minimizeBtn.MouseButton1Click:Connect(function()
		self:Minimize()
	end)

	self._toggleKeybindHolder = nil
	self._toggleKeybindBtn = nil
	self._toggleKeybind = nil
	if config.ToggleKeybind then
		local initialKey = config.ToggleKeybind
		local listeningForBind = false

		local holderWidth = MeasureKeyWidth(initialKey.Name, 40, 110, 12, 20)

		local toggleHolder = Create("Frame", {
			Name = "ToggleKeybindHolder",
			Size = UD2_N(0, holderWidth, 0, 24),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UD2_N(1, -76, 0.5, 0),
			BackgroundColor3 = T.InputBg,
			BorderSizePixel = 0,
			Parent = self.TopBar,
		})
		AddCorner(toggleHolder, 6)
		local toggleStroke = AddStroke(toggleHolder, T.Border, 1)

		local toggleBtn = Create("TextButton", {
			Size = UD2_N(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = initialKey.Name,
			TextColor3 = T.Accent,
			TextSize = Sz(12),
			Font = Enum.Font.GothamBold,
			AutoButtonColor = false,
			Parent = toggleHolder,
		})
		AddCorner(toggleBtn, 6)

		local function updateToggleWidth(key)
			local newWidth = MeasureKeyWidth(key and key.Name or "None", 40, 110, 12, 20)
			Tween(toggleHolder, 0.15, { Size = UD2_N(0, newWidth, 0, 24) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end

		local function setToggleDisplay(key)
			toggleBtn.Text = key and key.Name or "None"
			Paint(toggleBtn, "TextColor3", key and T.Accent or T.TextMuted)
			updateToggleWidth(key)
		end

		local function stopListeningForBind()
			listeningForBind = false
			setToggleDisplay(self._toggleKeybind)
			Tween(toggleHolder, 0.2, { BackgroundColor3 = T.InputBg })
			Tween(toggleStroke, 0.2, { Color = T.Border })
		end

		local function startListeningForBind()
			listeningForBind = true
			toggleBtn.Text = "..."
			Paint(toggleBtn, "TextColor3", T.Text)
			Tween(toggleHolder, 0.2, { BackgroundColor3 = T.ElementHover })
			Tween(toggleStroke, 0.2, { Color = T.Accent })
		end

		self._maid:Add(toggleBtn.MouseButton1Click:Connect(function()
			if listeningForBind then
				stopListeningForBind()
			else
				startListeningForBind()
			end
		end))

		self._maid:Add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if listeningForBind then
				if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
				local key = input.KeyCode
				if key == Enum.KeyCode.Escape then
					stopListeningForBind()
					return
				end
				if key == Enum.KeyCode.Unknown then return end
				self._toggleKeybind = key
				listeningForBind = false
				stopListeningForBind()
				return
			end

			if gameProcessed then return end
			if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
			if not self._toggleKeybind then return end
			if input.KeyCode ~= self._toggleKeybind then return end
			self:SetVisible(not self:GetVisible())
		end))

		self._toggleKeybind = initialKey
		self._toggleKeybindHolder = toggleHolder
		self._toggleKeybindBtn = toggleBtn
		self._setToggleKeybindDisplay = setToggleDisplay
	end

	self.TabBar = Create("Frame", {
		Name = "TabBar",
		Size = verticalTabs and UD2_N(0, self._tabBarWidth, 1, -40) or UD2_N(1, 0, 0, 40),
		Position = self.TabBarLocation == "Right" and UD2_N(1, -self._tabBarWidth, 0, 40)
			or self.TabBarLocation == "Bottom" and UD2_N(0, 0, 1, -40)
			or UD2_N(0, 0, 0, 40),
		BackgroundColor3 = T.TabBar,
		BorderSizePixel = 0,
		Parent = self.MainFrame,
	})

	self.TabScroller = Create("ScrollingFrame", {
		Size = UD2_N(1, -16, 1, -8),
		Position = UD2_N(0, 8, 0, 4),
		BackgroundTransparency = 1,
		Parent = self.TabBar,
		ScrollingDirection = verticalTabs and Enum.ScrollingDirection.Y or Enum.ScrollingDirection.X,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollBarImageColor3 = T.Accent,
		ClipsDescendants = true,
		AutomaticCanvasSize = verticalTabs and Enum.AutomaticSize.Y or Enum.AutomaticSize.X,
		CanvasSize = UD2_N(0, 0, 0, 0),
	})

	self.TabHolder = Create("Frame", {
		Size = verticalTabs and UD2_N(1, 0, 0, 0) or UD2_N(0, 0, 1, 0),
		AutomaticSize = verticalTabs and Enum.AutomaticSize.Y or Enum.AutomaticSize.X,
		Position = UD2_N(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Parent = self.TabScroller,
	})
	AddListLayout(self.TabHolder, 4, verticalTabs and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal)

	self.ContentArea = Create("Frame", {
		Name = "ContentArea",
		Size = verticalTabs and UD2_N(1, -self._tabBarWidth, 1, -40) or UD2_N(1, 0, 1, -80),
		Position = self.TabBarLocation == "Left" and UD2_N(0, self._tabBarWidth, 0, 40)
			or self.TabBarLocation == "Top" and UD2_N(0, 0, 0, 80)
			or UD2_N(0, 0, 0, 40),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = self.MainFrame,
	})

	self.ToastLayer = Create("Frame", {
		Name = "ToastLayer",
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 5000,
		Parent = self.ContentArea,
	})

	self.ColorPickerShadow = Create("Frame", {
		Name = "ColorPickerShadow",
		Size = UD2_N(1, 0, 1, 0),
		BackgroundColor3 = C3_FRGB(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1000,
		Visible = false,
		Parent = self.MainFrame,
	})
	AddCorner(self.ColorPickerShadow, 12)

	local shadowBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 1000,
		Parent = self.ColorPickerShadow,
	})

	shadowBtn.MouseButton1Click:Connect(function()
		if self._currentColorPicker then
			self._currentColorPicker:_Close()
		end
	end)

	local dragging = false
	local dragStart = nil
	local startPos = nil

	self._maid:Add(self.TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = self.MainFrame.Position
		end
	end))

	self._maid:Add(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			self.MainFrame.Position = UD2_N(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))

	self._maid:Add(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	self._minimizeBtn = minimizeBtn
	self:_InitDocking()

	if startVisible then
		self.MainFrame.Size = UD2_N(0, 0, 0, 0)
		self.MainFrame.GroupTransparency = 1
		Tween(self.MainFrame, 0.5, { Size = self.Size, GroupTransparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	else
		self.MainFrame.Size = UD2_N(0, 0, 0, 0)
		self.MainFrame.GroupTransparency = 1
	end

	table.insert(ActiveWindows, self)

	return self
end

function Window:Minimize()
	if self.IsMinimized then
		self.IsMinimized = false
		self._minimizeBtn.Text = "-"
		Tween(self.MainFrame, 0.4, { Size = self.Size }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	else
		self.IsMinimized = true
		self._minimizeBtn.Text = "+"
		Tween(self.MainFrame, 0.35, { Size = UD2_N(self.Size.X.Scale, self.Size.X.Offset, 0, 40) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	end
end

function Window:Destroy()
	self:_CancelDrag()
	for record in table.clone(self._dropIndicators) do
		self:_CloseIndicator(record, true)
	end
	if self._currentColorPicker then
		self._currentColorPicker:_Close()
	end
	if self._toggleKeybindHolder and self._toggleKeybindHolder.Parent then
		self._toggleKeybindHolder:Destroy()
	end
	for _, tab in self.Tabs do
		tab:Destroy()
	end
	self:_DestroyPopoutLayer()
	self:_DestroyAllToasts()
	self._maid:Destroy()
	if not self.Parent and self.ScreenGui and self.ScreenGui.Parent then
		self.ScreenGui:Destroy()
	elseif self.MainFrame and self.MainFrame.Parent then
		self.MainFrame:Destroy()
	end
	for i, w in (ActiveWindows) do
		if w == self then
			table.remove(ActiveWindows, i)
			break
		end
	end
end

function Window:_RefreshScale()
	if not self._autoScale then
		return
	end
	self:_SetScale(ComputeUIScale(GetCameraViewport()))
end

function Window:_SetScale(scale: number)
	if scale == self.UIScaleValue then
		return
	end
	self.UIScaleValue = scale
	if self._uiScale then
		self._uiScale.Scale = scale
	end
	local layer = self._popoutLayer
	if layer then
		layer.Frame.Size = UD2_N(1 / scale, 0, 1 / scale, 0)
		layer.Scale.Scale = scale
		for _, popout in table.clone(layer.Popouts) do
			popout:_Apply(popout.X, popout.Y, popout.W, popout.H)
		end
	end
end

function Window:_GetPopoutLayer()
	local existing = self._popoutLayer
	if existing then
		return existing
	end
	local maid = Maid.new()
	local scale = self.UIScaleValue
	local frame = Create("Frame", {
		Name = "PopoutLayer",
		Size = UD2_N(1 / scale, 0, 1 / scale, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 900,
		Parent = self.ScreenGui,
	})
	maid:Add(frame)
	local layerScale = Create("UIScale", { Scale = scale, Parent = frame })
	local layer = { Frame = frame, Scale = layerScale, Maid = maid, Popouts = {}, TopZ = 0 }

	maid:Add(self.ScreenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, popout in table.clone(layer.Popouts) do
			popout:_Apply(popout.X, popout.Y, popout.W, popout.H)
		end
	end))

	maid:Add(UserInputService.InputBegan:Connect(function(input)
		if #layer.Popouts == 0 or not IsPrimaryInput(input) then
			return
		end
		local point
		if input.UserInputType == Enum.UserInputType.Touch then
			local inset = GuiService:GetGuiInset()
			point = Vector2.new(input.Position.X + inset.X, input.Position.Y + inset.Y)
		else
			point = UserInputService:GetMouseLocation()
		end
		local hit = nil
		local hitZ = -math.huge
		for _, popout in layer.Popouts do
			local popoutFrame = popout.Frame
			if popoutFrame.Visible and popoutFrame.ZIndex > hitZ then
				local position = popoutFrame.AbsolutePosition
				local size = popoutFrame.AbsoluteSize
				if point.X >= position.X and point.X <= position.X + size.X
					and point.Y >= position.Y and point.Y <= position.Y + size.Y then
					hit = popout
					hitZ = popoutFrame.ZIndex
				end
			end
		end
		if hit then
			hit:BringToFront()
		end
	end))

	self._popoutLayer = layer
	return layer
end

function Window:_DestroyPopoutLayer()
	local layer = self._popoutLayer
	if not layer then
		return
	end
	self._popoutLayer = nil
	for _, popout in table.clone(layer.Popouts) do
		popout:Destroy(false)
	end
	layer.Maid:Destroy()
end

local function GetPointerPosition(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		local inset = GuiService:GetGuiInset()
		return Vector2.new(input.Position.X + inset.X, input.Position.Y + inset.Y)
	end
	return UserInputService:GetMouseLocation()
end

local function PointInGui(point, gui)
	if not gui or not gui.Parent then
		return false
	end
	local position = gui.AbsolutePosition
	local size = gui.AbsoluteSize
	return point.X >= position.X and point.X <= position.X + size.X
		and point.Y >= position.Y and point.Y <= position.Y + size.Y
end

local function GetColumnSections(tab, column, exclude)
	local entries = {}
	for index, other in tab.Sections do
		if other ~= exclude and other.Column == column and not other._popout and other.Frame.Parent == column.Frame then
			table.insert(entries, { Section = other, Order = other.Frame.LayoutOrder, Index = index })
		end
	end
	table.sort(entries, function(a, b)
		if a.Order ~= b.Order then
			return a.Order < b.Order
		end
		return a.Index < b.Index
	end)
	local list = table.create(#entries)
	for index, entry in entries do
		list[index] = entry.Section
	end
	return list
end

local function NormalizeColumn(tab, column, exclude)
	for index, other in GetColumnSections(tab, column, exclude) do
		other.Frame.LayoutOrder = index * 1000
	end
end

local function IsDockableTabOpen(window)
	if not window.IsOpen or window.IsMinimized then
		return false
	end
	local tab = window.ActiveTab
	return tab ~= nil and tab.Visible
end

function Window:_InitDocking()
	self._dockSections = {}
	self._dropIndicators = {}
	self._pending = nil
	self._drag = nil
	self._frozen = {}
	self._touchInput = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local maid = self._maid

	maid:Add(UserInputService.LastInputTypeChanged:Connect(function(lastType)
		local isTouch = nil
		if lastType == Enum.UserInputType.Touch then
			isTouch = true
		elseif lastType == Enum.UserInputType.MouseMovement
			or lastType == Enum.UserInputType.MouseButton1
			or lastType == Enum.UserInputType.MouseButton2
			or lastType == Enum.UserInputType.MouseWheel
			or lastType == Enum.UserInputType.Keyboard then
			isTouch = false
		end
		if isTouch ~= nil and isTouch ~= self._touchInput then
			self._touchInput = isTouch
			self:_UpdateDockToggles()
		end
	end))

	maid:Add(UserInputService.InputChanged:Connect(function(input)
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseMovement and inputType ~= Enum.UserInputType.Touch then
			return
		end
		local pending = self._pending
		if pending then
			if pending.Touch and input ~= pending.Input then
				return
			end
			local pointer = GetPointerPosition(input)
			if (pointer - pending.Origin).Magnitude >= pending.Threshold then
				self._pending = nil
				self:_StartDrag(pending, pointer)
			end
			return
		end
		local drag = self._drag
		if drag then
			if drag.Touch and input ~= drag.Input then
				return
			end
			self:_UpdateDrag(GetPointerPosition(input))
		end
	end))

	maid:Add(UserInputService.InputEnded:Connect(function(input)
		if not IsPrimaryInput(input) then
			return
		end
		local isTouch = input.UserInputType == Enum.UserInputType.Touch
		local pending = self._pending
		if pending and pending.Touch == isTouch and (not isTouch or input == pending.Input) then
			self:_EndPending()
		end
		local drag = self._drag
		if drag and drag.Touch == isTouch and (not isTouch or input == drag.Input) then
			self:_EndDrag()
		end
	end))
end

function Window:_ShouldShowDockToggle(): boolean
	return false
end

function Window:_UpdateDockToggles()
	for _, tab in self.Tabs do
		for _, section in tab.Sections do
			if section.Gripper and section.Gripper.Parent then
				section:_UpdateDockWidgets()
			end
		end
	end
end

function Window:_SetSectionDockMode(section, active: boolean)
	self._dockSections[section] = nil
end

function Window:_ForgetSection(section)
	if not self._dockSections then
		return
	end
	self._dockSections[section] = nil
	if self._pending and self._pending.Section == section then
		self:_EndPending()
	end
	if self._drag and self._drag.Section == section then
		self:_CancelDrag()
	end
end

function Window:_RecordHome(section)
	local column = section.Column
	if not column then
		section._home = nil
		return
	end
	local order = section.Frame.LayoutOrder
	local before = nil
	local beforeOrder = nil
	for _, other in section.Tab.Sections do
		if other ~= section and other.Column == column and not other._popout and other.Frame.Visible then
			local otherOrder = other.Frame.LayoutOrder
			if otherOrder > order and (not beforeOrder or otherOrder < beforeOrder) then
				before = other
				beforeOrder = otherOrder
			end
		end
	end
	section._home = { Tab = section.Tab, Column = column, Before = before }
end

function Window:_FreezeScroll(gui)
	if gui and gui.Parent and gui.ScrollingEnabled then
		gui.ScrollingEnabled = false
		table.insert(self._frozen, gui)
	end
end

function Window:_UnfreezeScroll()
	for _, gui in self._frozen do
		if gui.Parent then
			gui.ScrollingEnabled = true
		end
	end
	table.clear(self._frozen)
end

function Window:_DockPress(section, input, source)
	if self._pending or self._drag or section._docking or not section.Undockable then
		return
	end
	if source ~= "Gripper" and source ~= "Handle" then
		return
	end
	local isTouch = input.UserInputType == Enum.UserInputType.Touch
	self._pending = {
		Section = section,
		Input = input,
		Origin = GetPointerPosition(input),
		Source = source,
		Touch = isTouch,
		Threshold = isTouch and DOCK_TAP_SLOP or DOCK_MOUSE_SLOP,
	}
	section._dockSuppressUntil = 0
	if isTouch then
		self:_FreezeScroll(section.Tab.ScrollFrame)
		if section._popout then
			self:_FreezeScroll(section._popout.Scroll)
		end
	end
end

function Window:_StartHeldDrag(section, input)
	if self._pending or self._drag or section._docking or not section.Undockable or section._popout then
		return false
	end
	if not section.Frame.Parent or input.UserInputType ~= Enum.UserInputType.Touch then
		return false
	end
	local pointer = GetPointerPosition(input)
	local pending = {
		Section = section,
		Input = input,
		Origin = pointer,
		Source = "Gripper",
		Touch = true,
		Threshold = 0,
		Held = true,
	}
	section._dockSuppressUntil = 0
	self:_FreezeScroll(section.Tab.ScrollFrame)
	self:_StartDrag(pending, pointer)
	if not self._drag then
		self:_UnfreezeScroll()
		return false
	end
	return true
end

function Window:_EndPending()
	self._pending = nil
	self:_UnfreezeScroll()
end

function Window:_OpenIndicator(column, order: number, height: number, instant: boolean)
	local frame = Create("Frame", {
		Name = "DropIndicator",
		Size = UD2_N(1, 0, 0, instant and height or 0),
		BackgroundColor3 = T.Accent,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ClipsDescendants = true,
		Parent = column.Frame,
	})
	AddCorner(frame, 10)
	local stroke = AddStroke(frame, T.Accent, 2)
	stroke.Transparency = instant and 0.25 or 1
	Create("TextLabel", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "Drop here",
		TextColor3 = T.Accent,
		TextSize = Sz(12),
		Font = Enum.Font.GothamMedium,
		Parent = frame,
	})
	if not instant then
		Tween(frame, 0.2, { Size = UD2_N(1, 0, 0, height) })
		Tween(stroke, 0.2, { Transparency = 0.25 })
	end
	local record = { Frame = frame, Stroke = stroke, Height = height, Closed = false }
	self._dropIndicators[record] = true
	return record
end

function Window:_CloseIndicator(record, instant: boolean?)
	if not record or record.Closed then
		return
	end
	record.Closed = true
	self._dropIndicators[record] = nil
	local frame = record.Frame
	if instant or not frame.Parent then
		frame:Destroy()
		return
	end
	Tween(frame, 0.18, { Size = UD2_N(1, 0, 0, 0) })
	Tween(record.Stroke, 0.18, { Transparency = 1 })
	task.delay(0.22, function()
		frame:Destroy()
	end)
end

function Window:_IndicatorOrder(tab, column, section, before)
	if before then
		return before.Frame.LayoutOrder - 1
	end
	local list = GetColumnSections(tab, column, section)
	local last = list[#list]
	return last and (last.Frame.LayoutOrder + 1) or 1
end

function Window:_ResolveDropTarget(pointer, drag)
	if not IsDockableTabOpen(self) then
		return nil
	end
	local tab = self.ActiveTab
	local section = drag.Section
	if not PointInGui(pointer, tab.ScrollFrame) then
		return nil
	end
	local layer = self._popoutLayer
	if layer then
		for _, popout in layer.Popouts do
			if popout ~= drag.Popout and popout.Frame.Visible and PointInGui(pointer, popout.Frame) then
				return nil
			end
		end
	end

	local column = nil
	local bestDistance = math.huge
	for index = 1, tab.Columns do
		local candidate = tab[index]
		local position = candidate.Frame.AbsolutePosition.X
		local width = candidate.Frame.AbsoluteSize.X
		local distance = 0
		if pointer.X < position then
			distance = position - pointer.X
		elseif pointer.X > position + width then
			distance = pointer.X - (position + width)
		end
		if distance < bestDistance then
			bestDistance = distance
			column = candidate
		end
	end
	if not column then
		return nil
	end

	local gaps = {}
	for _, child in column.Frame:GetChildren() do
		if child.Name == "DropIndicator" then
			table.insert(gaps, { Order = child.LayoutOrder, Size = child.AbsoluteSize.Y + 8 * self.UIScaleValue })
		end
	end
	local before = nil
	for _, other in GetColumnSections(tab, column, section) do
		local frame = other.Frame
		if frame.Visible then
			local mid = frame.AbsolutePosition.Y + frame.AbsoluteSize.Y / 2
			for _, gap in gaps do
				if gap.Order < frame.LayoutOrder then
					mid -= gap.Size
				end
			end
			if mid > pointer.Y then
				before = other
				break
			end
		end
	end
	return { Tab = tab, Column = column, Before = before }
end

function Window:_SetDropTarget(drag, target)
	local current = drag.Target
	if current == nil and target == nil then
		return
	end
	if current and target and current.Column == target.Column and current.Before == target.Before then
		return
	end
	if drag.Indicator then
		self:_CloseIndicator(drag.Indicator)
		drag.Indicator = nil
	end
	drag.Target = target
	if target and drag.Touch then
		PlayHaptic("Select")
	end
	if target then
		if not drag.Normalized[target.Column] then
			drag.Normalized[target.Column] = true
			NormalizeColumn(target.Tab, target.Column, drag.Section)
		end
		local order = self:_IndicatorOrder(target.Tab, target.Column, drag.Section, target.Before)
		drag.Indicator = self:_OpenIndicator(target.Column, order, drag.Height, false)
	end
	drag.Popout:SetDragging(true, target ~= nil)
end

function Window:_StartDrag(pending, pointer)
	local section = pending.Section
	if section._docking or not section.Frame.Parent then
		self:_UnfreezeScroll()
		return
	end
	local layer = self:_GetPopoutLayer()
	local drag = {
		Section = section,
		Input = pending.Input,
		Touch = pending.Touch,
		Held = pending.Held == true,
		Moved = false,
		StartPointer = pointer,
		Normalized = {},
		LastPointer = pointer,
		Target = nil,
		Indicator = nil,
	}
	local popout = section._popout
	if not popout then
		local frame = section.Frame
		local tab = section.Tab
		local column = section.Column
		NormalizeColumn(tab, column, nil)
		drag.Normalized[column] = true
		local relative = (frame.AbsolutePosition - layer.Frame.AbsolutePosition) / self.UIScaleValue
		local height = frame.AbsoluteSize.Y / self.UIScaleValue
		drag.Height = height
		section:SetDockMode(false)
		popout = Popout.new(section, { Position = relative, _Lift = true })
		drag.Indicator = self:_OpenIndicator(column, frame.LayoutOrder, height, true)
		drag.Target = { Tab = tab, Column = column, Before = section._home and section._home.Before or nil }
	else
		drag.Height = math.max(section.Frame.Size.Y.Offset, 36)
	end
	drag.Popout = popout
	popout:BringToFront()
	popout._lastClick = 0
	self:_FreezeScroll(popout.Scroll)

	local origin = layer.Frame.AbsolutePosition
	local pointerLocal = (pointer - origin) / self.UIScaleValue
	drag.Grab = Vector2.new(
		math.clamp(pointerLocal.X - popout.X, 0, popout.W),
		math.clamp(pointerLocal.Y - popout.Y, 0, popout.H)
	)
	drag.Sink = Create("TextButton", {
		Name = "DragSink",
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 60,
		Parent = popout.Frame,
	})
	popout:SetDragging(true, drag.Target ~= nil)
	section._dockSuppressUntil = math.huge

	drag.Heartbeat = RunService.Heartbeat:Connect(function(dt)
		local tab = self.ActiveTab
		if not tab or not IsDockableTabOpen(self) then
			return
		end
		local scroll = tab.ScrollFrame
		local position = scroll.AbsolutePosition
		local size = scroll.AbsoluteSize
		local last = drag.LastPointer
		if last.X < position.X or last.X > position.X + size.X then
			return
		end
		local edge = 40
		local direction = 0
		if last.Y < position.Y + edge and last.Y > position.Y - 60 then
			direction = -(1 - math.clamp((last.Y - position.Y) / edge, 0, 1))
		elseif last.Y > position.Y + size.Y - edge and last.Y < position.Y + size.Y + 60 then
			direction = 1 - math.clamp((position.Y + size.Y - last.Y) / edge, 0, 1)
		end
		if direction == 0 then
			return
		end
		local maxY = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
		local nextY = math.clamp(scroll.CanvasPosition.Y + direction * 700 * dt, 0, maxY)
		if nextY ~= scroll.CanvasPosition.Y then
			scroll.CanvasPosition = Vector2.new(scroll.CanvasPosition.X, nextY)
			self:_SetDropTarget(drag, self:_ResolveDropTarget(drag.LastPointer, drag))
		end
	end)

	self._drag = drag
	if drag.Touch and not drag.Held then
		PlayHaptic("Tick")
	end
	self:_UpdateDrag(pointer)
end

function Window:_UpdateDrag(pointer)
	local drag = self._drag
	if not drag then
		return
	end
	local popout = drag.Popout
	if popout._destroyed then
		self:_CancelDrag()
		return
	end
	drag.LastPointer = pointer
	if not drag.Moved and (pointer - drag.StartPointer).Magnitude > DOCK_TAP_SLOP then
		drag.Moved = true
	end
	local origin = popout.Layer.Frame.AbsolutePosition
	local position = (pointer - origin) / self.UIScaleValue - drag.Grab
	popout:_Apply(position.X, position.Y, popout.W, popout.H)
	self:_SetDropTarget(drag, self:_ResolveDropTarget(pointer, drag))
end

function Window:_FinishDragVisuals(drag)
	if drag.Heartbeat then
		drag.Heartbeat:Disconnect()
		drag.Heartbeat = nil
	end
	if drag.Sink then
		drag.Sink:Destroy()
		drag.Sink = nil
	end
	self:_UnfreezeScroll()
end

function Window:_EndDrag()
	local drag = self._drag
	if not drag then
		return
	end
	self._drag = nil
	local section = drag.Section
	local popout = drag.Popout
	self:_FinishDragVisuals(drag)
	section._dockSuppressUntil = os.clock() + 0.3
	if popout._destroyed then
		self:_CloseIndicator(drag.Indicator, true)
		return
	end
	local target = drag.Target
	if drag.Held and not drag.Moved then
		target = nil
	end
	if target and drag.Indicator then
		self:_CompleteDock(section, popout, target, drag.Indicator, drag.Touch)
	else
		if drag.Touch and not drag.Held then
			PlayHaptic("Tick")
		end
		self:_CloseIndicator(drag.Indicator)
		popout:SetDragging(false)
		popout:_Remember()
	end
end

function Window:_CancelDrag()
	local pending = self._pending
	if pending then
		self:_EndPending()
	end
	local drag = self._drag
	if not drag then
		return
	end
	self._drag = nil
	self:_FinishDragVisuals(drag)
	self:_CloseIndicator(drag.Indicator, true)
	drag.Section._dockSuppressUntil = 0
	if not drag.Popout._destroyed then
		drag.Popout:SetDragging(false)
	end
end

function Window:_DockNow(section, tab, column, before)
	local list = GetColumnSections(tab, column, section)
	local insertAt = #list + 1
	if before then
		local index = table.find(list, before)
		if index then
			insertAt = index
		end
	end
	table.insert(list, insertAt, section)
	if section.Tab ~= tab then
		local previous = table.find(section.Tab.Sections, section)
		if previous then
			table.remove(section.Tab.Sections, previous)
		end
		table.insert(tab.Sections, section)
		section.Tab = tab
	end
	section.Column = column
	section.Frame.Parent = column.Frame
	for index, other in list do
		other.Frame.LayoutOrder = index
	end
	SectionOrder = math.max(SectionOrder, #list)
end

function Window:_CompleteDock(section, popout, target, record, haptic)
	section._docking = true
	popout._animating = true

	local function finish()
		section._docking = false
		popout._animating = false
		local column = target.Column
		if popout._destroyed or not section.Frame.Parent then
			self:_CloseIndicator(record, true)
			return
		end
		if not column.Frame.Parent then
			self:_CloseIndicator(record)
			popout:SetDragging(false)
			popout:_Remember()
			return
		end
		local before = target.Before
		if before and (before._popout or before.Column ~= column or before.Frame.Parent ~= column.Frame) then
			before = nil
		end
		popout:Destroy(true)
		self:_DockNow(section, target.Tab, column, before)
		self:_CloseIndicator(record, true)
		section:SetDockMode(false)
		section:_RefreshDock()
		if haptic then
			PlayHaptic("Dock")
		end
	end

	if record and record.Frame.Parent and popout.Frame.Parent and IsDockableTabOpen(self) then
		local scale = self.UIScaleValue
		local origin = popout.Layer.Frame.AbsolutePosition
		local position = (record.Frame.AbsolutePosition - origin) / scale
		Tween(popout.Frame, 0.2, {
			Position = UD2_N(0, position.X, 0, position.Y),
			Size = UD2_N(0, record.Frame.AbsoluteSize.X / scale, 0, record.Height),
		})
		task.delay(0.2, finish)
	else
		finish()
	end
end

function Window:_DockHome(section, haptic)
	local popout = section._popout
	if not popout or section._docking or (self._drag and self._drag.Section == section) then
		return
	end
	local home = section._home
	local tab = section.Tab
	local column = section.Column
	local before = nil
	if home and home.Column.Frame.Parent and table.find(self.Tabs, home.Tab) then
		tab = home.Tab
		column = home.Column
		before = home.Before
	end
	if not column or not column.Frame.Parent then
		return
	end
	if before and (before._popout or before.Column ~= column or before.Frame.Parent ~= column.Frame) then
		before = nil
	end
	local record = nil
	if IsDockableTabOpen(self) and tab == self.ActiveTab then
		NormalizeColumn(tab, column, section)
		local order = self:_IndicatorOrder(tab, column, section, before)
		record = self:_OpenIndicator(column, order, math.max(section.Frame.Size.Y.Offset, 36), false)
		popout:BringToFront()
	end
	self:_CompleteDock(section, popout, { Tab = tab, Column = column, Before = before }, record, haptic)
end

function Window:_GetPickerShadow(section)
	local popout = section and section._popout
	if popout and popout.PickerShadow and popout.PickerShadow.Parent then
		return popout.PickerShadow
	end
	return self.ColorPickerShadow
end

function Window:_UpdateTabBarWidth()
	if not self._verticalTabs then return end
	local width = 0
	for _, tab in self.Tabs do
		if tab.Visible then
			width = math.max(width, tab.Button.Size.X.Offset + 16)
		end
	end
	if width == self._tabBarWidth then return end
	self._tabBarWidth = width
	self.TabBar.Size = UD2_N(0, width, 1, -40)
	self.TabBar.Position = self.TabBarLocation == "Right" and UD2_N(1, -width, 0, 40) or UD2_N(0, 0, 0, 40)
	self.ContentArea.Size = UD2_N(1, -width, 1, -40)
	self.ContentArea.Position = self.TabBarLocation == "Left" and UD2_N(0, width, 0, 40) or UD2_N(0, 0, 0, 40)
	self.Size = self._accommodate(self._baseSize)
	if self.IsOpen then
		Tween(self.MainFrame, 0.3, {
			Size = self.IsMinimized and UD2_N(self.Size.X.Scale, self.Size.X.Offset, 0, 40) or self.Size,
		})
	end
end

function Window:AddTab(config: TabConfig): TabObject
	config = config or {}
	local tab = Tab.new(self, config)
	table.insert(self.Tabs, tab)
	self:_UpdateTabBarWidth()
	if #self.Tabs == 1 then
		self:SwitchTab(tab)
	end
	return tab
end

function Window:SwitchTab(newTab: TabObject)
	if self.ActiveTab == newTab then return end
	if self.ActiveTab then
		self.ActiveTab:SetActive(false)
	end
	self.ActiveTab = newTab
	newTab:SetActive(true)
end

function Window:SetVisible(visible: boolean?)
	if visible == nil then visible = not self.IsOpen end
	if visible == self.IsOpen then return end
	self.IsOpen = visible
	for _, btn in (self._visibilityButtons or {}) do
		if btn and btn.Parent then
			if btn:IsA("TextButton") then
				btn.Text = self.IsOpen and self.HideText or self.ShowText
			elseif btn:IsA("ImageButton") then
				if btn:GetAttribute("OriginalImageTransparency") == nil then
					btn:SetAttribute("OriginalImageTransparency", btn.ImageTransparency)
				end
				btn.ImageTransparency = self.IsOpen and btn:GetAttribute("OriginalImageTransparency") or 0.5
			end
		end
	end
	if self.IsOpen then
		local targetSize = self.IsMinimized and UD2_N(self.Size.X.Scale, self.Size.X.Offset, 0, 40) or self.Size
		Tween(self.MainFrame, 0.5, { Size = targetSize, GroupTransparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		Tween(self.MainFrameStroke, 0.4, { Transparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	else
		if self.IsMinimized then
			self.IsMinimized = false
			self._minimizeBtn.Text = "-"
		end
		Tween(self.MainFrame, 0.4, { Size = UD2_N(0, 0, 0, 0), GroupTransparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		Tween(self.MainFrameStroke, 0.4, { Transparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
end

function Window:Toggle()
	self:SetVisible(not self.IsOpen)
end

function Window:GetVisible(): boolean
	return self.IsOpen
end

function Window:AttachVisibilityButton(config: VisibilityButtonConfig)
	config = config or {}
	local button = config.Button
	self.ShowText = config.ShowText or "Show"
	self.HideText = config.HideText or "Hide"
	if not button then return end
	table.insert(self._visibilityButtons, button)
	if button:IsA("TextButton") then
		button.Text = self.IsOpen and self.HideText or self.ShowText
	elseif button:IsA("ImageButton") then
		if button:GetAttribute("OriginalImageTransparency") == nil then
			button:SetAttribute("OriginalImageTransparency", button.ImageTransparency)
		end
		button.ImageTransparency = self.IsOpen and button:GetAttribute("OriginalImageTransparency") or 0.5
	end
	button.MouseButton1Click:Connect(function()
		self:SetVisible(not self.IsOpen)
	end)
end

-- ==========================================================================
-- Toast Notification System
-- ==========================================================================

local function GetToastTypeColor(toastType)
	local value = TOAST_TYPE_COLOR_KEY[toastType or "Library"]
	if value == "Accent" then
		return T.Accent
	end
	return value or T.Accent
end

local function MeasureToastWidth(text, textSize, maxContentWidth)
	local ok, size = pcall(function()
		return TextService:GetTextSize(
			text or "",
			textSize,
			Enum.Font.GothamMedium,
			Vector2.new(maxContentWidth, math.huge)
		)
	end)
	local textWidth = ok and size.X or (#(text or "") * (textSize * 0.55))
	return math.clamp(math.ceil(textWidth), 1, maxContentWidth)
end

local function GetToastStackKey(position)
	if typeof(position) == "Vector2" then
		return string.format("vec:%.4f,%.4f", position.X, position.Y), true
	end
	return tostring(position), false
end

-- Gets (or lazily creates) the container/state for a given stack on a window.
local function GetOrCreateToastStack(window, position, safeAreaPadding, spacing)
	local key, isVector = GetToastStackKey(position)
	local stack = window._toastStacks[key]
	if stack then
		return stack
	end

	local container
	if isVector then
		container = Create("Frame", {
			Name = "ToastStack_" .. key,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UD2_N(position.X, 0, position.Y, 0),
			Size = UD2_N(0, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Parent = window.ToastLayer,
		})
		local list = AddListLayout(container, spacing, Enum.FillDirection.Vertical, Enum.SortOrder.LayoutOrder)
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
	else
		local layout = PRESET_LAYOUT[position]
		container = Create("Frame", {
			Name = "ToastStack_" .. tostring(position),
			AnchorPoint = layout.AnchorPoint,
			Position = layout.PositionFn(safeAreaPadding),
			Size = UD2_N(0, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Parent = window.ToastLayer,
		})
		local list = AddListLayout(container, spacing, Enum.FillDirection.Vertical, Enum.SortOrder.LayoutOrder)
		list.HorizontalAlignment = layout.HorizontalAlignment
		list.VerticalAlignment = layout.VerticalAlignment
	end

	stack = {
		Container = container,
		Position = position,
		IsVector = isVector,
		Order = {}, -- ordered list of toast objects, oldest first
		NextLayoutOrder = 0,
	}
	window._toastStacks[key] = stack
	return stack
end

local function RemoveFromStack(stack, toast)
	for i, t in (stack.Order) do
		if t == toast then
			table.remove(stack.Order, i)
			break
		end
	end
end

function Toast.new(window, config: ToastConfig)
	config = config or {}

	local self = setmetatable({}, Toast)
	self._maid = Maid.new()
	self._window = window
	self._state = "entering" -- entering | idle | paused | dismissing | destroyed

	local text = config.Text or ""
	local duration = config.Duration or 5
	local position = config.Position or "Bottom"
	local toastType = config.Type or "Library"

	local textSize = ScaleText(config.TextSize or Library.Theme.TextSize)
	local textColor = config.TextColor or (Library.Theme.TextColor == COLORS.Text and T.Text or Library.Theme.TextColor)
	local typeColor = GetToastTypeColor(toastType)
	local backgroundColor = config.BackgroundColor or T.NotificationBg
	local borderColor = config.BorderColor or typeColor
	local showDurationBar = config.ShowDurationBar
	if showDurationBar == nil then
		showDurationBar = true
	end
	local durationBarColor = config.DurationBarColor or borderColor
	local dismissible = config.Dismissible
	if dismissible == nil then
		dismissible = true
	end

	local maxWidth = config.MaxWidth or 360
	local spacing = config.Spacing or 8
	local safeAreaPadding = config.SafeAreaPadding or 16
	local entranceDuration = config.EntranceDuration or 0.35
	local exitDuration = config.ExitDuration or 0.3
	local maxStackSize = config.MaxStackSize or 8
	local pauseOnHover = config.PauseOnHover
	if pauseOnHover == nil then
		pauseOnHover = true
	end

	self._duration = duration
	self._entranceDuration = entranceDuration
	self._exitDuration = exitDuration
	self._pauseOnHover = pauseOnHover
	self._dismissible = dismissible
	self._showDurationBar = showDurationBar and duration > 0

	local stack = GetOrCreateToastStack(window, position, safeAreaPadding, spacing)
	self._stack = stack
	self._stackKey = select(1, GetToastStackKey(position))

	-- Reserve our spot in the stack first, then evict any overflow. Inserting
	-- ourselves before evicting guarantees the stack is never seen as empty
	-- mid-construction, which would otherwise tear down the shared container
	-- we're about to parent into.
	table.insert(stack.Order, self)
	stack.NextLayoutOrder += 1
	self._layoutOrder = stack.NextLayoutOrder

	while #stack.Order > maxStackSize do
		local oldest = stack.Order[1]
		if oldest and oldest ~= self then
			oldest:Destroy()
		else
			break
		end
	end

	local horizontalPadding = 20 -- 10px AddPadding on each side
	local minToastWidth = 60
	local maxContentWidth = math.max(1, maxWidth - horizontalPadding)
	local contentWidth = MeasureToastWidth(text, textSize, maxContentWidth)
	local toastWidth = math.clamp(contentWidth + horizontalPadding, minToastWidth, maxWidth)

	local frame = Create("CanvasGroup", {
		Name = "Toast",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UD2_N(0, toastWidth, 0, 0),
		BackgroundColor3 = backgroundColor,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		LayoutOrder = self._layoutOrder,
		ZIndex = 100 + self._layoutOrder,
		ClipsDescendants = false,
		Parent = stack.Container,
	})
	AddCorner(frame, 10)
	AddStroke(frame, borderColor, 1.5)
	self._maid:Add(frame)
	self.Frame = frame
	self._maxWidth = maxWidth
	self._horizontalPadding = horizontalPadding
	self._minToastWidth = minToastWidth
	self._textSize = textSize

	local contentFrame = Create("Frame", {
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = frame,
	})
	AddPadding(contentFrame, 10)

	local label = Create("TextLabel", {
		Name = "ToastText",
		Size = UD2_N(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = text,
		RichText = true,
		TextWrapped = true,
		TextColor3 = textColor,
		TextSize = textSize,
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = contentFrame,
	})
	self.Label = label

	local durationBar
	if self._showDurationBar then
		durationBar = Create("Frame", {
			Name = "DurationBar",
			Size = UD2_N(1, 0, 0, 3),
			Position = UD2_N(0, 0, 1, -3),
			BackgroundColor3 = durationBarColor,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = frame,
		})
		AddCorner(durationBar, 10)
	end
	self._durationBar = durationBar

	-- click-to-dismiss
	if dismissible then
		self._maid:Add(frame.InputBegan:Connect(function(input)
			if self._state ~= "entering" and self._state ~= "idle" and self._state ~= "paused" then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				self:Dismiss()
			end
		end))
	end

	-- hover pause
	if pauseOnHover then
		self._maid:Add(frame.MouseEnter:Connect(function()
			self:_Pause()
		end))
		self._maid:Add(frame.MouseLeave:Connect(function()
			self:_Resume()
		end))
	end

	self:_PlayEntrance()

	return self
end

function Toast:_EdgeOffset()
	local stack = self._stack
	if stack.IsVector then
		return Vector2.new(0, 0)
	end
	local layout = PRESET_LAYOUT[stack.Position]
	if layout.SlideAxis == "Y" then
		return Vector2.new(0, layout.SlideFrom * 40)
	end
	return Vector2.new(0, 0)
end

function Toast:_PlayEntrance()
	local frame = self.Frame
	local offset = self:_EdgeOffset()

	frame.Position = UD2_N(0, offset.X, 0, offset.Y)
	frame.GroupTransparency = 1

	local entranceTween = Tween(frame, self._entranceDuration, {
		Position = UD2_N(0, 0, 0, 0),
		GroupTransparency = 0,
	}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	self._entranceTween = entranceTween

	self._entranceToken = task.delay(self._entranceDuration, function()
		self._entranceToken = nil
		if self._state ~= "entering" then
			return
		end
		self._state = "idle"
		self:_StartDurationTimer()
	end)
	self._maid:Add(function()
		if self._entranceToken then
			pcall(task.cancel, self._entranceToken)
			self._entranceToken = nil
		end
	end)
end

function Toast:_StartDurationTimer()
	if self._duration <= 0 then
		return
	end
	self._remaining = self._duration
	self._timerStartedAt = os.clock()

	if self._durationBar then
		self._durationBar.Size = UD2_N(1, 0, 0, 3)
		self._durationBarTween = Tween(self._durationBar, self._remaining, {
			Size = UD2_N(0, 0, 0, 3),
		}, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	end

	self._durationToken = task.delay(self._remaining, function()
		self._durationToken = nil
		if self._state == "idle" then
			self:Dismiss()
		end
	end)
end

function Toast:_CancelDurationTimer()
	if self._durationToken then
		local ok = pcall(task.cancel, self._durationToken)
		if not ok then
			-- thread already running/finished (e.g. cancelling from within
			-- its own expiry callback) -- safe to ignore
		end
		self._durationToken = nil
	end
	if self._durationBarTween then
		self._durationBarTween:Cancel()
		self._durationBarTween = nil
	end
end

function Toast:_Pause()
	if self._state ~= "idle" or not self._pauseOnHover or self._duration <= 0 then
		return
	end
	local elapsed = os.clock() - (self._timerStartedAt or os.clock())
	self._remaining = math.max(0, (self._remaining or self._duration) - elapsed)
	self:_CancelDurationTimer()
	self._state = "paused"

	if self._durationBar then
		-- freeze the bar at its current visual width
		local currentWidth = self._durationBar.AbsoluteSize.X
		self._durationBar.Size = UD2_N(0, currentWidth, 0, 3)
	end
end

function Toast:_Resume()
	if self._state ~= "paused" then
		return
	end
	self._state = "idle"
	self._timerStartedAt = os.clock()

	if self._durationBar and self._remaining and self._remaining > 0 then
		self._durationBarTween = Tween(self._durationBar, self._remaining, {
			Size = UD2_N(0, 0, 0, 3),
		}, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	end

	self._durationToken = task.delay(self._remaining or self._duration, function()
		self._durationToken = nil
		if self._state == "idle" then
			self:Dismiss()
		end
	end)
end

function Toast:ResetDuration()
	if self._state == "destroyed" or self._state == "dismissing" then
		return
	end
	self:_CancelDurationTimer()
	if self._state == "entering" then
		-- will restart naturally once the entrance animation completes
		return
	end
	if self._state == "paused" then
		-- stay paused (still hovered); just reset the remaining time so
		-- the timer restarts fresh from the beginning once the pointer leaves
		self._remaining = self._duration
		if self._durationBar then
			self._durationBar.Size = UD2_N(1, 0, 0, 3)
		end
		return
	end
	self._state = "idle"
	self:_StartDurationTimer()
end

function Toast:SetText(text: string)
	if self._state == "destroyed" or self._state == "dismissing" then
		return
	end
	text = text or ""
	self.Label.Text = text

	local maxContentWidth = math.max(1, self._maxWidth - self._horizontalPadding)
	local contentWidth = MeasureToastWidth(text, self._textSize, maxContentWidth)
	local toastWidth = math.clamp(contentWidth + self._horizontalPadding, self._minToastWidth, self._maxWidth)
	self.Frame.Size = UD2_N(0, toastWidth, 0, 0)
end

function Toast:_Cleanup()
	local stack = self._stack
	if stack then
		RemoveFromStack(stack, self)
		if #stack.Order == 0 then
			local key = self._stackKey
			local window = self._window
			if window and window._toastStacks[key] == stack then
				window._toastStacks[key] = nil
			end
			task.defer(function()
				if stack.Container and stack.Container.Parent then
					stack.Container:Destroy()
				end
			end)
		end
	end
	self._maid:Destroy()
end

function Toast:Dismiss()
	if self._state == "destroyed" or self._state == "dismissing" then
		return
	end
	self._state = "dismissing"

	if self._entranceTween then
		self._entranceTween:Cancel()
	end
	self:_CancelDurationTimer()

	local offset = self:_EdgeOffset()
	Tween(self.Frame, self._exitDuration, {
		Position = UD2_N(0, offset.X, 0, offset.Y),
		GroupTransparency = 1,
	}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

	task.delay(self._exitDuration, function()
		if self._state == "destroyed" then
			return
		end
		self._state = "destroyed"
		self:_Cleanup()
	end)
end

function Toast:Destroy()
	if self._state == "destroyed" then
		return
	end
	self._state = "destroyed"
	self:_Cleanup()
end

function Window:_DestroyAllToasts()
	for _, stack in (self._toastStacks) do
		local order = table.clone(stack.Order)
		for _, toast in (order) do
			toast:Destroy()
		end
		if stack.Container and stack.Container.Parent then
			stack.Container:Destroy()
		end
	end
	table.clear(self._toastStacks)
end

function Window:Toast(config: ToastConfig): ToastObject
	config = config or {}
	return Toast.new(self, config or {})
end

function Library:Window(config: WindowConfig): WindowObject
	config = config or {}
	return Window.new(config or {})
end

function Library:Notify(config: NotifyConfig)
	config = config or {}
	local notifGui = NotifyGui
	if not notifGui or not notifGui.Parent then
		notifGui = Create("ScreenGui", {
			Name = uuid(),
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = playerGui,
		})
		NotifyGui = notifGui
		local container = Create("Frame", {
			Name = "NotificationContainer",
			Size = UD2_N(0, 320, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UD2_N(1, -10, 1, -10),
			AnchorPoint = Vector2.new(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2000,
			Parent = notifGui,
		})
		AddListLayout(container, 8, Enum.FillDirection.Vertical, Enum.SortOrder.LayoutOrder)
		container.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	end
	local container = notifGui:FindFirstChild("NotificationContainer")
	local title = config.Title or "Notification"
	local titleSize = ScaleText(config.TitleTextSize or 14)
	local content = config.Content or ""
	local contentSize = ScaleText(config.ContentTextSize or 12)
	local duration = config.Duration or 3
	local hasContent = content ~= ""
	local notifHeight = hasContent and 70 or 50
	local notificationColor = config.NotificationColor or T.NotificationBg
	local notificationBorderColor = config.NotificationBorderColor or T.NotificationBorder
	local titleTextColor = config.TitleTextColor or T.Text
	local contentTextColor = config.ContentTextColor or T.TextDim
	local durationBarColor = config.DurationBarColor or notificationBorderColor or T.Accent or C3_FRGB(88, 101, 242)

	local notif = Create("CanvasGroup", {
		Name = "Notification",
		Size = UD2_N(1, 0, 0, 0),
		BackgroundColor3 = notificationColor,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		LayoutOrder = 1,
		Parent = container,
	})
	AddCorner(notif, 10)
	AddStroke(notif, notificationBorderColor, 2)

	local contentFrame = Create("Frame", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Parent = notif,
	})
	AddPadding(contentFrame, 12)

	Create("TextLabel", {
		Size = UD2_N(1, 0, 0, titleSize + 4),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = titleTextColor,
		TextSize = titleSize,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = contentFrame,
	})

	if hasContent then
		Create("TextLabel", {
			Size = UD2_N(1, 0, 1, -(titleSize + 8)),
			Position = UD2_N(0, 0, 0, titleSize + 4),
			BackgroundTransparency = 1,
			Text = content,
			TextColor3 = contentTextColor,
			TextSize = contentSize,
			Font = Enum.Font.GothamMedium,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			Parent = contentFrame,
		})
	end

	local durationBar = Create("Frame", {
		Name = "DurationBar",
		Size = UD2_N(1, 0, 0, 3),
		Position = UD2_N(0, 0, 1, -3),
		BackgroundColor3 = durationBarColor,
		BorderSizePixel = 0,
		Parent = notif,
	})
	AddCorner(durationBar, 10)

	Tween(notif, 0.4, { Size = UD2_N(1, 0, 0, notifHeight), GroupTransparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	task.delay(0.4, function()
		Tween(durationBar, duration, { Size = UD2_N(0, 0, 0, 3) }, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	end)

	local function shrinkNotification()
		Tween(notif, 0.3, { Size = UD2_N(1, 0, 0, 0), GroupTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(0.3, function()
			notif:Destroy()
		end)
	end

	notif.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			shrinkNotification()
		end
	end)

	task.delay(duration, shrinkNotification)
end

function Library:SetHapticsEnabled(enabled: boolean)
	HapticState.Enabled = not not enabled
end

function Library:GetHapticsEnabled(): boolean
	return HapticState.Enabled
end

function Library:SetTextScale(scale: number)
	local number = tonumber(scale)
	if number == nil or number ~= number then
		warn("Invalid text scale")
		return
	end
	TextScaleState.Manual = true
	TextScaleState.Value = math.clamp(number, 0.75, 2)
	ApplyTextScale()
end

function Library:GetTextScale(): number
	return TextScaleState.Value
end

function Library:ProgressBar(config: GlobalProgressBarConfig): GlobalProgressBarObject
	return GlobalProgressBar.new(config or {})
end

function Library:NewAuth(config: NewAuthConfig)
	config = config or {}
	local title = config.Title or "Key System"
	local getKey = config.GetKey
	local authFn = config.Auth
	local onSuccess = config.OnSuccess

	if authFn then
		local ok = pcall(function()
			if debug.info(authFn, "s") == "[C]" then
				error("native")
			end
		end)
		if not ok then
			warn("[NewAuth] Auth function must not be a C function.")
			return
		end
	end

	local authGui = Create("ScreenGui", {
		Name = "AuthUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})

	local overlay = Create("Frame", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundColor3 = C3_FRGB(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = authGui,
	})

	local cardW, cardH = 360, 192

	local card = Create("CanvasGroup", {
		Name = "AuthCard",
		Size = UD2_N(0, cardW, 0, 0),
		Position = UD2_N(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = T.Background,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 10,
		Parent = authGui,
	})
	AddCorner(card, 12)
	AddStroke(card, T.Border, 1)

	Create("ImageLabel", {
		Name = "Shadow",
		Size = UD2_N(1, 40, 1, 40),
		Position = UD2_N(0.5, 0, 0.5, 6),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Image = "rbxassetid://6015897843",
		ImageColor3 = C3_FRGB(0, 0, 0),
		ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450),
		Parent = card,
	})

	local topBar = Create("Frame", {
		Name = "TopBar",
		Size = UD2_N(1, 0, 0, 44),
		BackgroundColor3 = T.TopBar,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = card,
	})
	AddCorner(topBar, 12)
	Create("Frame", {
		Size = UD2_N(1, 0, 0, 12),
		Position = UD2_N(0, 0, 1, -12),
		BackgroundColor3 = T.TopBar,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = topBar,
	})

	local titleLabel = Create("TextLabel", {
		Size = UD2_N(1, -52, 1, 0),
		Position = UD2_N(0, 12, 0, 0),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = T.Text,
		TextSize = Sz(14),
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 12,
		Parent = topBar,
	})
	Create("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.75, 0.15),
			NumberSequenceKeypoint.new(1, 0.5),
		}),
		Parent = titleLabel,
	})

	local closeBtn = Create("TextButton", {
		Size = UD2_N(0, 26, 0, 26),
		Position = UD2_N(1, -36, 0.5, -13),
		BackgroundColor3 = T.CloseBtn,
		BorderSizePixel = 0,
		Text = "×",
		TextColor3 = C3_FRGB(255, 255, 255),
		TextSize = Sz(20),
		Font = Enum.Font.GothamBold,
		AutoButtonColor = false,
		ZIndex = 12,
		Parent = topBar,
	})
	AddCorner(closeBtn, 6)

	closeBtn.MouseEnter:Connect(function()
		Tween(closeBtn, 0.15, { BackgroundColor3 = T.CloseBtnHover })
	end)
	closeBtn.MouseLeave:Connect(function()
		Tween(closeBtn, 0.15, { BackgroundColor3 = T.CloseBtn })
	end)

	local sep = Create("Frame", {
		Size = UD2_N(1, -24, 0, 1),
		Position = UD2_N(0, 12, 0, 57),
		BackgroundColor3 = T.Border,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = card,
	})
	AddCorner(sep, 1)
	Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.08, 0),
			NumberSequenceKeypoint.new(0.92, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = sep,
	})

	Create("TextLabel", {
		Size = UD2_N(1, -24, 0, 20),
		Position = UD2_N(0.5, 0, 0, 65),
		BackgroundTransparency = 1,
		Text = "Enter your license key below to continue.",
		TextColor3 = T.TextMuted,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		ZIndex = 11,
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 0),
	})

	local inputHolder = Create("Frame", {
		Name = "InputHolder",
		Size = UD2_N(1, -24, 0, 36),
		Position = UD2_N(0, 12, 0, 96),
		BackgroundColor3 = T.InputBg,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = card,
		ClipsDescendants = true,
	})
	AddCorner(inputHolder, 8)
	local inputStroke = AddStroke(inputHolder, T.Border, 1)

	local keyInput = Create("TextBox", {
		Size = UD2_N(1, -20, 1, 0),
		Position = UD2_N(0, 10, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = "Paste or type your key here...",
		PlaceholderColor3 = T.TextMuted,
		TextColor3 = T.Text,
		TextSize = Sz(13),
		Font = Enum.Font.GothamMedium,
		ClearTextOnFocus = false,
		ZIndex = 12,
		Parent = inputHolder,
	})

	local inputFocused = false
	keyInput.Focused:Connect(function()
		inputFocused = true
		Tween(inputStroke, 0.2, { Color = T.Accent })
	end)
	keyInput.FocusLost:Connect(function()
		inputFocused = false
		Tween(inputStroke, 0.2, { Color = T.Border })
	end)

	local btnY = 144
	local btnH = 36
	local gap = 8

	local getKeyFrame = Create("Frame", {
		Size = UD2_N(0, 0, 0, btnH),
		Position = UD2_N(0, 12, 0, btnY),
		BackgroundColor3 = T.TabInactive,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = card,
	})
	AddCorner(getKeyFrame, 8)
	AddStroke(getKeyFrame, T.Border, 1)

	local getKeyBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "GET KEY",
		TextColor3 = T.TextDim,
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		ZIndex = 12,
		Parent = getKeyFrame,
	})
	AddCorner(getKeyBtn, 8)

	local activateFrame = Create("Frame", {
		Size = UD2_N(0, 0, 0, btnH),
		Position = UD2_N(0, 12, 0, btnY),
		BackgroundColor3 = T.Accent,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = card,
	})
	AddCorner(activateFrame, 8)

	local activateBtn = Create("TextButton", {
		Size = UD2_N(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "ACTIVATE",
		TextColor3 = C3_FRGB(255, 255, 255),
		TextSize = Sz(12),
		Font = Enum.Font.GothamBold,
		ZIndex = 12,
		Parent = activateFrame,
	})
	AddCorner(activateBtn, 8)

	local function layoutButtons()
		local totalW = cardW - 24
		local getW = math.floor(totalW * 0.42)
		local actW = totalW - getW - gap
		getKeyFrame.Size = UD2_N(0, getW, 0, btnH)
		getKeyFrame.Position = UD2_N(0, 12, 0, btnY)
		activateFrame.Size = UD2_N(0, actW, 0, btnH)
		activateFrame.Position = UD2_N(0, 12 + getW + gap, 0, btnY)
	end
	layoutButtons()

	local statusLabel = Create("TextLabel", {
		Size = UD2_N(1, -24, 0, 16),
		Position = UD2_N(0, 12, 0, btnY + btnH + 12),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = C3_FRGB(255, 85, 85),
		TextSize = Sz(11),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 11,
		Parent = card,
	})

	local successEvent = Instance.new("BindableEvent")
	local authed = false
	local activating = false
	local errorToken = 0

	local function setStatus(text, isError)
		Paint(statusLabel, "TextColor3", isError and C3_FRGB(255, 85, 85) or C3_FRGB(85, 220, 130))
		statusLabel.Text = text
	end

	local function shakeCard()
		local steps = { 8, -12, 9, -7, 4, -2, 0 }
		local shakeInfo = TweenInfo.new(0.055, Enum.EasingStyle.Linear)
		task.spawn(function()
			for _, offset in (steps) do
				TweenService:Create(card, shakeInfo, {
					Position = UD2_N(0.5, offset, 0.5, 0),
				}):Play()
				task.wait(0.058)
			end
			card.Position = UD2_N(0.5, 0, 0.5, 0)
		end)
	end

	local function closeAuth()
		Tween(overlay, 0.35, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint)
		Tween(card, 0.4, { Size = UD2_N(0, cardW, 0, 0), GroupTransparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.45, function()
			authGui:Destroy()
		end)
	end

	closeBtn.MouseButton1Click:Connect(function()
		closeAuth()
	end)

	getKeyBtn.MouseEnter:Connect(function()
		Tween(getKeyFrame, 0.2, { BackgroundColor3 = T.TabHover })
		Tween(getKeyBtn, 0.2, { TextColor3 = T.Text })
	end)
	getKeyBtn.MouseLeave:Connect(function()
		Tween(getKeyFrame, 0.2, { BackgroundColor3 = T.TabInactive })
		Tween(getKeyBtn, 0.2, { TextColor3 = T.TextDim })
	end)
	getKeyBtn.MouseButton1Down:Connect(function()
		Tween(getKeyFrame, 0.1, { Size = UD2_N(0, math.floor((cardW - 24) * 0.42) - 2, 0, btnH - 2) })
	end)
	getKeyBtn.MouseButton1Up:Connect(function()
		Tween(getKeyFrame, 0.1, { Size = UD2_N(0, math.floor((cardW - 24) * 0.42), 0, btnH) })
	end)
	getKeyBtn.MouseButton1Click:Connect(function()
		if getKey then
			task.spawn(getKey)
		end
	end)

	activateBtn.MouseEnter:Connect(function()
		Tween(activateFrame, 0.2, { BackgroundColor3 = T.AccentHover })
	end)
	activateBtn.MouseLeave:Connect(function()
		if not authed then
			Tween(activateFrame, 0.2, { BackgroundColor3 = T.Accent })
		end
	end)
	activateBtn.MouseButton1Down:Connect(function()
		local totalW = cardW - 24
		local actW = totalW - math.floor(totalW * 0.42) - gap
		Tween(activateFrame, 0.1, { Size = UD2_N(0, actW - 2, 0, btnH - 2) })
	end)
	activateBtn.MouseButton1Up:Connect(function()
		local totalW = cardW - 24
		local actW = totalW - math.floor(totalW * 0.42) - gap
		Tween(activateFrame, 0.1, { Size = UD2_N(0, actW, 0, btnH) })
	end)

	activateBtn.MouseButton1Click:Connect(function()
		if authed or activating then
			return
		end
		activating = true
		local inputText = keyInput.Text
		activateBtn.Text = "..."
		setStatus("", false)

		task.spawn(function()
			local ok, result = pcall(function()
				return authFn and authFn(inputText)
			end)

			if ok and result then
				authed = true
				activateBtn.Text = "✓"
				setStatus("Key accepted! Loading...", false)
				Tween(activateFrame, 0.3, { BackgroundColor3 = C3_FRGB(72, 199, 116) })
				Tween(inputStroke, 0.3, { Color = C3_FRGB(72, 199, 116) })
				keyInput.TextSize = 16
				keyInput.Text = string.rep("*", 20)

				task.wait(0.5)

				if onSuccess then
					task.spawn(onSuccess)
				end

				successEvent:Fire()
				closeAuth()
			else
				activateBtn.Text = "ACTIVATE"
				setStatus("Invalid key. Please try again.", true)
				errorToken += 1
				local myToken = errorToken
				Tween(inputStroke, 0.2, { Color = C3_FRGB(255, 75, 75) })
				task.delay(0.75, function()
					if myToken == errorToken and not inputFocused then
						Tween(inputStroke, 0.2, { Color = T.Border })
					end
				end)
				shakeCard()
				activating = false
			end
		end)
	end)

	task.defer(function()
		Tween(overlay, 0.6, { BackgroundTransparency = 0.55 }, Enum.EasingStyle.Quint)
	end)

	Tween(card, 0.5, { Size = UD2_N(0, cardW, 0, cardH), GroupTransparency = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	return {
		Close = closeAuth,
	}
end

function Library:SetTheme(Colors: ThemeColors)
	if not Colors then
		warn("No theme provided")
		return
	end
	if typeof(Colors) ~= "table" then
		warn("Invalid theme format")
		return
	end
	local previousText = COLORS.Text
	for key, value in Colors do
		if COLORS[key] == nil then
			warn("Unknown color key:", key)
		elseif typeof(value) ~= "Color3" then
			warn("Invalid color for key:", key)
		else
			COLORS[key] = value
		end
	end
	if Library.Theme.TextColor == previousText then
		Library.Theme.TextColor = COLORS.Text
	end
	ApplyTheme()
end

function Library:SetPresetColors(Colors: { Color3 })
	if not Colors then
		warn("No preset colors provided")
		return
	end
	if typeof(Colors) ~= "table" then
		warn("Invalid preset colors format")
		return
	end
	PRESET_COLORS = Colors
end

function Library:Unload()
	local windows = table.clone(ActiveWindows)
	for _, window in (windows) do
		local ok, err = pcall(function()
			window:Destroy()
		end)
		if not ok then
			warn("[Library:Unload] Failed to destroy a window:", err)
		end
	end
	table.clear(ActiveWindows)
	table.clear(PopoutMemory)

	if HapticService then
		SetHapticMotor(0)
	end
	for bar in table.clone(GlobalProgressState.Bars) do
		bar:Destroy()
	end
	if GlobalProgressState.Gui then
		GlobalProgressState.Gui:Destroy()
	end
	GlobalProgressState.Gui = nil
	GlobalProgressState.Container = nil

	for _, item in (GlobalMaidList) do
		if typeof(item) == "RBXScriptConnection" then
			item:Disconnect()
		elseif typeof(item) == "Instance" then
			item:Destroy()
		elseif typeof(item) == "function" then
			pcall(item)
		end
	end
	table.clear(GlobalMaidList)

	local ok = pcall(function()
		if playerGui then
			if NotifyGui then
				NotifyGui:Destroy()
				NotifyGui = nil
			end
		end
	end)

	table.clear(PRESET_COLORS)
	for _, defaultColor in ({
		Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 85, 0), Color3.fromRGB(255, 170, 0),
		Color3.fromRGB(255, 255, 0), Color3.fromRGB(170, 255, 0), Color3.fromRGB(85, 255, 0),
		Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 255, 85), Color3.fromRGB(0, 255, 170),
		Color3.fromRGB(0, 255, 255), Color3.fromRGB(0, 170, 255), Color3.fromRGB(0, 85, 255),
		Color3.fromRGB(0, 0, 255), Color3.fromRGB(85, 0, 255), Color3.fromRGB(170, 0, 255),
		Color3.fromRGB(255, 0, 255), Color3.fromRGB(255, 0, 170), Color3.fromRGB(255, 0, 85),
		Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190), Color3.fromRGB(128, 128, 128),
		Color3.fromRGB(64, 64, 64), Color3.fromRGB(32, 32, 32), Color3.fromRGB(0, 0, 0),
		}) do
		table.insert(PRESET_COLORS, defaultColor)
	end
end

return Library
