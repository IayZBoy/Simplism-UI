# SimplismUI

SimplismUI is a client-side Roblox Luau UI library built around a straightforward hierarchy:

**Library → Window → Tab → Column → Section → Elements**

It provides animated, draggable windows, multi-column tabs, collapsible sections that can be dragged out into floating panels, a full set of settings controls, a live-switchable theme, toast and global notifications, progress bars, and an optional key-authentication screen. It works with both mouse and touch, and adapts its size, text and interactions for phones.

> **Full documentation:** see [DOCS.md](DOCS.md) for every configuration field, method, default value and behavior note.

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Elements at a Glance](#elements-at-a-glance)
- [Docking Sections](#docking-sections)
- [Theming](#theming)
- [Mobile Support](#mobile-support)
- [Notifications and Progress Bars](#notifications-and-progress-bars)
- [Documentation](#documentation)
- [Notes](#notes)

## Features

- Draggable, animated, responsive windows (or fixed-size), with show, hide, toggle and minimize controls and an optional rebindable toggle key
- Top, left, bottom or right tab bars with text-sized buttons and automatic sidebar width
- Responsive multi-column tabs, collapsible sections, and ordered elements via `ListOrder`
- **Drag-and-drop docking:** every section has a gripper bar. Drag it (PC) or hold it for one second (mobile) to undock the section into a floating panel, then drop it back anywhere, with a live drop indicator, animations, auto-scroll and optional haptics. Sections can be pinned with the `Undockable` setting
- 14 element types: buttons, sliders, toggles, **checkboxes**, labels, single and multi-select dropdowns (with search), option grids, text boxes, **multiline text areas**, keybinds, an HSV/RGB/HEX color picker, **dividers** and **inline progress bars**
- **Global progress bars** pinned to the bottom of the screen that stack, animate, and remove themselves at 100%
- **Live theming:** `Library:SetTheme()` instantly recolors every existing element, and new elements use the new theme
- Mobile-aware sizing: automatic window and text scaling on touch devices, manual `UIScale` / `TextScale` overrides, and touch-friendly hit areas
- Window-local toast notifications and global notifications
- Optional authentication / key-system UI
- Cleanup methods for every object

## Requirements

SimplismUI is intended for client-side Roblox code and should be required from a `LocalScript` or an equivalent client context.

## Installation

The repository's `source.luau` returns the `Library` table directly. Place it inside a `ModuleScript` and require it from client-side code:

```lua
local Library = require(script.Parent.SimplismUI)
```

There is no package manager or HTTP-loading API. Just require the module.

## Quick Start

```lua
local Library = require(script.Parent.SimplismUI)

local window = Library:Window({
	Title = "SimplismUI Example",
	ToggleKeybind = Enum.KeyCode.RightShift,
})

local mainTab = window:AddTab({
	Title = "Main",
	Columns = 2,
})

local generalSection = mainTab[1]:NewSection({
	Title = "General",
})

generalSection:AddLabel({
	Text = "Welcome to SimplismUI",
})

generalSection:AddToggle({
	Text = "Enabled",
	Default = true,
	Callback = function(enabled)
		print("Enabled:", enabled)
	end,
})

generalSection:AddSlider({
	Text = "Volume",
	Min = 0,
	Max = 100,
	Default = 50,
	Increment = 1,
	Callback = function(value)
		print("Volume:", value)
	end,
})

generalSection:AddButton({
	Text = "Notify",
	Callback = function()
		window:Toast({
			Text = "Button pressed",
			Type = "Success",
		})
	end,
})
```

The first tab added to a window becomes active automatically. `tab:NewSection(...)` is shorthand for `tab[1]:NewSection(...)`.

## Elements at a Glance

| Element | Method | Purpose |
| ------- | ------ | ------- |
| Button | `AddButton` | Runs a callback when pressed |
| Slider | `AddSlider` | Numeric value with min, max, increment and a text entry |
| Toggle | `AddToggle` | On/off switch |
| Checkbox | `AddCheckbox` | Independent true/false setting, for grouped options |
| Label | `AddLabel` | Static or updatable text |
| Dropdown | `AddDropdown` | Single selection, optionally searchable |
| Multi-Select Dropdown | `AddMultiSelectDropdown` | Several selections with an optional maximum |
| Option Grid | `AddOptionGrid` | Grid of selectable cells with optional icons and colors |
| TextBox | `AddTextBox` | Single-line input |
| TextArea | `AddTextArea` | Multiline input with scrolling and a character limit |
| Keybind | `AddKeybind` | Rebindable key |
| Color Picker | `AddColorPicker` | HSV/RGB/HEX picker with preset swatches |
| Divider | `AddDivider` | Horizontal separator |
| Progress Bar | `AddProgressBar` | Inline progress display with percentage or custom text |

## Docking Sections

Every undockable section shows a small **gripper bar** at the top of its header. It has an invisible hit area larger than the bar itself, so it does not need precise aiming.

- **PC:** drag the gripper to reorder the section, move it to another column, or drop it outside the window to undock it. Drag a floating section's gripper back over a column to dock it. A drop indicator shows where it will land. Nothing else on the section starts a drag, so its controls are always safe to use.
- **Mobile:** hold the gripper for one second to undock the section. A progress fill on the bar shows the hold, and you can keep dragging to place it or release to leave it floating. Dragging a floating section works from its gripper too.
- Double-click (or double-tap) a floating section's gripper to send it back where it came from.
- Set `Undockable = false` on a window or on an individual section to pin it.

```lua
local pinned = tab:NewSection({
	Title = "Pinned",
	Undockable = false,
})

local settings = tab:NewSection({ Title = "Settings" })
settings:Popout({ Size = Vector2.new(260, 220) }) -- undock from code
settings:Dock()                                   -- send it home
```

## Theming

```lua
Library:SetTheme({
	Accent = Color3.fromRGB(120, 90, 255),
	AccentHover = Color3.fromRGB(145, 120, 255),
	Background = Color3.fromRGB(20, 20, 28),
})
```

`SetTheme` recolors every existing window, section and element immediately, including floating sections, and anything created afterwards uses the new theme. Switching themes repeatedly is safe. See [DOCS.md](DOCS.md#theming) for the full palette.

## Mobile Support

- On touch devices the window fills most of the screen width, and text is enlarged slightly for readability. Both are adjustable with the `UIScale` and `TextScale` window options, or `Library:SetTextScale()`.
- Mobile docking uses the hold-to-undock gripper described above, with optional haptic (vibration) feedback. Disable it with `Haptics = false` or `Library:SetHapticsEnabled(false)`.
- Mobile vibration support through Roblox's `HapticService` depends on the device. When a device does not support it, nothing happens.

## Notifications and Progress Bars

```lua
-- Window-local toast
window:Toast({ Text = "Settings saved", Type = "Success", Position = "BottomRight" })

-- Global notification
Library:Notify({ Title = "Success", Content = "Configuration saved.", Duration = 3 })

-- Global progress bar (keep the returned object to update or cancel it)
local loading = Library:ProgressBar({ Text = "Loading UI...", Max = 100 })
loading:SetValue(60)
loading:SetText("Applying modifications...")
loading:SetValue(100) -- fades out automatically
```

## Documentation

The complete reference lives in [DOCS.md](DOCS.md):

- Library, Window, Tab and Section APIs
- Docking and floating sections
- Every UI element, with configuration tables, methods, callbacks and exposed instances
- Theming, preset colors, scaling and text size
- Toasts, global notifications and global progress bars
- Authentication UI and cleanup
- Edge cases and notes

## Notes

- Elements are managed through the variables you assign them to. Keep a reference to anything you want to update later (this includes global progress bars, which have no ID lookup).
- Callbacks run synchronously from the event or setter that triggers them.
- Initial `Default` values never invoke callbacks.
