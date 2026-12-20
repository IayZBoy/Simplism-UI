# SimplismUI Documentation

This is the complete reference for SimplismUI. For an overview and a quick start, see [README.md](README.md).

SimplismUI is a client-side Roblox Luau UI library built around a straightforward hierarchy:

**Library → Window → Tab → Column → Section → Elements**

## Table of Contents

- [Conventions](#conventions)
- [Library API](#library-api)
- [Windows](#windows)
  - [Configuration](#configuration)
  - [Responsive sizing](#responsive-sizing)
  - [Scaling and text size](#scaling-and-text-size)
  - [Tab bar location and button sizing](#tab-bar-location-and-button-sizing)
  - [Methods](#methods)
  - [Window toggle keybind](#window-toggle-keybind)
  - [External visibility buttons](#external-visibility-buttons)
- [Tabs](#tabs)
- [Sections](#sections)
- [Docking and Floating Sections](#docking-and-floating-sections)
- [UI Elements](#ui-elements)
  - [Button](#button)
  - [Slider](#slider)
  - [Toggle](#toggle)
  - [Checkbox](#checkbox)
  - [Label](#label)
  - [Divider](#divider)
  - [Dropdown](#dropdown)
  - [Multi-Select Dropdown](#multi-select-dropdown)
  - [Option Grid](#option-grid)
  - [TextBox](#textbox)
  - [TextArea](#textarea)
  - [Keybind](#keybind)
  - [Color Picker](#color-picker)
  - [Progress Bar (inline)](#progress-bar-inline)
- [Theming](#theming)
- [Preset Colors](#preset-colors)
- [Notifications](#notifications)
  - [Window Toasts](#window-toasts)
  - [Global Notifications](#global-notifications)
- [Global Progress Bars](#global-progress-bars)
- [Authentication UI](#authentication-ui)
- [Cleanup](#cleanup)
- [Complete Example](#complete-example)
- [Edge Cases and Notes](#edge-cases-and-notes)
- [Behavior Changes and Migration](#behavior-changes-and-migration)

## Conventions

- All UI is created from client-side code. Require the module from a `LocalScript` or equivalent.
- Every constructor takes a configuration table. Fields marked `?` are optional.
- Most objects expose a root `Frame`, type-specific Roblox instances, `SetVisible(boolean)` (which never invokes a callback), and `Destroy()`.
- The library is built around **variables**: assign every element, section, window, toast or progress bar to a variable and use that variable to update it later. There is no lookup-by-name or lookup-by-ID system.
- Callbacks run synchronously, directly from the event or setter that triggers them. A long-running callback occupies that thread.

# Library API

| Function | Parameters | Returns | Description |
| -------- | ---------- | ------- | ----------- |
| `Library:Window(config?)` | `WindowConfig?` | `WindowObject` | Creates a window |
| `Library:SetTheme(colors)` | `ThemeColors` | `nil` | Recolors all existing UI and sets the palette for new UI (see [Theming](#theming)) |
| `Library:SetPresetColors(colors)` | `{ Color3 }` | `nil` | Replaces the color picker preset swatches |
| `Library:SetTextScale(scale)` | `number` | `nil` | Resizes all text, existing and new (clamped to `0.75`-`2`) |
| `Library:GetTextScale()` | None | `number` | Current text scale |
| `Library:SetHapticsEnabled(enabled)` | `boolean` | `nil` | Turns docking vibration feedback on or off |
| `Library:GetHapticsEnabled()` | None | `boolean` | Current haptics state |
| `Library:Notify(config)` | `NotifyConfig` | `nil` | Shows a global notification |
| `Library:ProgressBar(config?)` | `GlobalProgressBarConfig?` | `GlobalProgressBarObject` | Creates a global progress bar |
| `Library:NewAuth(config?)` | `NewAuthConfig?` | `{ Close }` | Shows the authentication UI |
| `Library:Unload()` | None | `nil` | Destroys all windows, global notifications and global progress bars |
| `Library.Theme` | table | | Default toast text size and color (`TextSize`, `TextColor`) |

# Windows

```lua
local window = Library:Window({
	Title = "Settings",
})
```

`Library:Window()` also accepts no configuration table.

### Configuration

| Field            | Type                                              | Default      | Description                                            |
| ---------------- | ------------------------------------------------- | ------------ | ------------------------------------------------------ |
| `Title`          | `string?`                                         | `"Settings"` | Window title                                           |
| `TabBarLocation` | `"Top" \| "Left" \| "Bottom" \| "Right"?`         | `"Top"`      | Positions the tab bar; other values raise an assertion |
| `Size`           | `UDim2?`                                          | None         | Custom size, used when `OverrideSize` is enabled       |
| `OverrideSize`   | `boolean?`                                        | `false`      | Uses `Size` as the base size; sidebar width is still added |
| `Parent`         | `ScreenGui?`                                      | New `UUID`   | Existing `ScreenGui` to contain the window             |
| `StartVisible`   | `boolean?`                                        | `true`       | Initial open state                                     |
| `ToggleKeybind`  | `Enum.KeyCode?`                                   | None         | Adds a rebindable top-bar key that toggles the window  |
| `Undockable`     | `boolean?`                                        | `true`       | Default for whether this window's sections can be undocked. Individual sections can override it |
| `UIScale`        | `number?`                                         | Automatic    | Scales the whole window and its floating sections (`0.25`-`3`). Omit for automatic scaling |
| `TextScale`      | `number?`                                         | Automatic    | Sets the library-wide text scale (same as `Library:SetTextScale`) |
| `Haptics`        | `boolean?`                                        | `true`       | Library-wide haptic feedback toggle (same as `Library:SetHapticsEnabled`) |
| `DockToggle`     | `"Auto" \| boolean?`                              | `"Auto"`     | Legacy option kept for compatibility. It has no effect (the Dock Toggle button was replaced by the gripper) |

If no custom `Parent` is supplied, SimplismUI creates its own `ScreenGui` with a UUID as its name.

The parent container is chosen in this order:

1. `gethui()` if available
2. `CoreGui`
3. `Players.LocalPlayer.PlayerGui`

A custom `Parent` overrides this behavior.

`TextScale` and `Haptics` are library-wide settings, not per-window: the most recent value applies to every window.

### Responsive sizing

Without `OverrideSize`, the window sizes itself from the viewport, measured in UI units (the viewport divided by the window's UI scale), and updates live when the viewport changes:

| Viewport | Window size |
| -------- | ----------- |
| At least 1200 wide and 600 tall | `460 x 520` |
| Touch device (see [Scaling and text size](#scaling-and-text-size)) | 88% of the width (clamped to `240`-`760`) and 80% of the height (clamped to `240`-`520`) |
| Other small viewports (under 700 wide or under 600 tall) | Available width clamped to `240`-`760`, available height clamped to `240`-`520` (20 px and 40 px of padding are reserved) |
| Anything in between | `460 x 520`, shrunk proportionally to fit, never below `240` |

Left and right tab bars add their measured width to the window width. The total width is capped to the viewport width minus 20 pixels (and to 88% of the viewport width on touch devices), so a sidebar never pushes the window off screen. With `OverrideSize = true` the base size is `Size`, the sidebar width is still added, and the viewport cap is not applied:

```lua
local window = Library:Window({
	Title = "Custom Window",
	OverrideSize = true,
	Size = UDim2.fromOffset(600, 450),
})
```

### Scaling and text size

SimplismUI adapts to the device automatically. A viewport counts as a **touch viewport** when touch is enabled and either no mouse is present, or (on devices that also have a mouse) the viewport is under 600 tall or under 950 wide.

| Setting | Touch viewport | Other viewports |
| ------- | -------------- | --------------- |
| UI scale | `min(width / 800, height / 400)`, clamped to `0.8`-`0.95` | `min(width / 640, height / 360)`, clamped to `0.75`-`1` |
| Text scale | `1.08` | `1.15` when the viewport is under 480 tall, otherwise `1` |

- The **UI scale** scales the whole window and its floating sections. Override it with the `UIScale` window option (`0.25`-`3`). It is recalculated when the viewport changes unless you set `UIScale` yourself.
- The **text scale** multiplies every text size in the library (elements, headers, tab buttons, toasts and notifications) and is rounded to whole pixels. Unless you set it, it is chosen automatically each time a window is created. Override it with the `TextScale` window option or at any time with `Library:SetTextScale()`; existing text is resized immediately. Once you set it manually, the automatic value no longer applies.
- Both scales keep layout calculations in consistent units, so sections and floating panels always size to their content.

```lua
local window = Library:Window({
	Title = "Settings",
	TextScale = 1.2, -- larger text everywhere
	UIScale = 0.9,   -- slightly smaller window
})

Library:SetTextScale(1.4)
print(Library:GetTextScale()) -- 1.4
```

### Tab bar location and button sizing

```lua
local window = Library:Window({
	Title = "Settings",
	TabBarLocation = "Left",
	ToggleKeybind = Enum.KeyCode.RightShift,
})

window:AddTab({ Title = "Main" })
window:AddTab({ Title = "Appearance" })
```

| Location | Tab layout | Space used |
| -------- | ---------- | ---------- |
| `Top` | Horizontal, below the title bar | 40-pixel tab bar; default placement |
| `Bottom` | Horizontal, along the bottom | 40-pixel tab bar |
| `Left` | Vertical, below the title bar | Width of the widest visible tab button plus 16 pixels of horizontal padding |
| `Right` | Vertical, below the title bar | Width of the widest visible tab button plus 16 pixels of horizontal padding |

Buttons stay upright in every position and are 32 pixels high. A button's width is the title's measured text width (at the current text scale) plus 38 pixels, clamped between 38 and `100 x text scale` pixels (100 at the default text scale). Long titles truncate with an ellipsis. Buttons are separated by 4 pixels; overflowing tab lists scroll horizontally for top and bottom bars and vertically for side bars.

Side bars expand the window by their actual required width, preserving the base content width. Adding, hiding, or showing tabs recalculates the sidebar and window width from the visible buttons, and an empty sidebar adds no width. This also applies when `OverrideSize = true`.

`TabBarLocation` is a construction option; there is no public setter to relocate the bar afterwards.

### Methods

| Method                           | Parameters               | Returns       | Description                                      |
| -------------------------------- | ------------------------ | ------------- | ------------------------------------------------ |
| `AddTab(config)`                 | `TabConfig`              | `TabObject`   | Creates a tab                                    |
| `SwitchTab(tab)`                 | `TabObject`              | `nil`         | Activates a tab and deactivates the previous one, keeping `window.ActiveTab` in sync |
| `SetVisible(visible?)`           | `boolean?`               | `nil`         | Shows, hides, or toggles when omitted            |
| `GetVisible()`                   | None                     | `boolean`     | Current open state                               |
| `Toggle()`                       | None                     | `nil`         | Toggles visibility                               |
| `Minimize()`                     | None                     | `nil`         | Toggles minimized state                          |
| `AttachVisibilityButton(config)` | `VisibilityButtonConfig` | `nil`         | Connects an external button to toggle the window |
| `Toast(config?)`                 | `ToastConfig?`           | `ToastObject` | Creates a window-local toast (see [Notifications](#notifications)) |
| `Destroy()`                      | None                     | `nil`         | Destroys the window and its managed content      |

`SetVisible(false)` hides the window and preserves the object for later use; the close button in the top bar calls this rather than destroying the window. `Minimize()` shrinks the window to just its top bar; calling it again restores the full window. Floating sections (see [Docking and Floating Sections](#docking-and-floating-sections)) stay visible when the window is hidden.

Useful fields: `window.ScreenGui`, `window.ActiveTab`, `window.ContentArea`.

### Window toggle keybind

```lua
local window = Library:Window({
	Title = "Settings",
	ToggleKeybind = Enum.KeyCode.RightShift,
})
```

The current key is shown in the top bar; clicking it enters rebinding mode (keyboard only, `Escape` cancels). There is no public getter or setter for this key after construction; it can only be rebound through its top-bar UI.

### External visibility buttons

```lua
local button = Instance.new("TextButton")
button.Size = UDim2.fromOffset(120, 36)
button.Parent = window.ScreenGui

window:AttachVisibilityButton({
	Button = button,
	ShowText = "Open UI",
	HideText = "Close UI",
})
```

| Field      | Type        | Default  | Description                      |
| ---------- | ----------- | -------- | -------------------------------- |
| `Button`   | `GuiButton` | Required | External button to wire up       |
| `ShowText` | `string?`   | `"Show"` | Text while the window is hidden  |
| `HideText` | `string?`   | `"Hide"` | Text while the window is visible |

For a `TextButton`, SimplismUI updates its `Text`. For an `ImageButton`, it dims the image while the window is hidden and restores it when visible. Other `GuiButton` subclasses still toggle the window but get no built-in visual feedback.

`ShowText` and `HideText` are stored per window, not per button: attaching a second button with different text replaces the pair used for all attached `TextButton`s. There is no detach method, and the connection is not cleaned up by the window's own `Destroy()`; stop using or destroy an external button yourself if it can outlive the window.

# Tabs

```lua
local generalTab = window:AddTab({
	Title = "General",
	Columns = 3,
})
```

### Configuration

| Field            | Type      | Default | Description |
| ---------------- | --------- | ------- | ----------- |
| `Title`          | `string?` | `"Tab"` | Tab title |
| `Columns`        | `number?` | `1`     | Positive finite integer; creates this many columns |
| `MaxColumnWidth` | `UDim?`   | None    | Caps each column's width, subject to the minimum width; scale is relative to the content area width |

### Columns and responsive sizing

Use one-based indexing to choose a column. `tab:NewSection(config)` is equivalent to `tab[1]:NewSection(config)`:

```lua
local controls = generalTab:NewSection({ Title = "Controls" })
local inputs = generalTab[2]:NewSection({ Title = "Inputs" })
local selection = generalTab[3]:NewSection({ Title = "Selection" })

controls:AddToggle({ Text = "Enabled", Default = true })
inputs:AddTextBox({ Text = "Name" })
selection:AddOptionGrid({
	Text = "Mode",
	CellsInFillDirection = 3,
	Options = {
		{ Name = "Normal" },
		{ Name = "Fast" },
		{ Name = "Precise" },
	},
})
```

Columns share the tab's scroll frame and stack their own sections vertically. Their widths update when the content area or scroll viewport resizes. Available width is divided equally after subtracting 8-pixel outer padding on each side and 8-pixel gaps between columns. Each column has a minimum width of `math.max(200, contentWidth / 2.5)`, where `contentWidth` is the content area width in UI units (the on-screen width divided by the window's UI scale).

`MaxColumnWidth` resolves to `contentWidth * Scale + Offset` and caps the calculated width. The minimum takes precedence if that cap is smaller. For example, `MaxColumnWidth = UDim.new(0, 400)` limits columns to 400 pixels only when the minimum permits it.

The tab scroll frame scrolls on both axes when there are more than two columns or the combined widths, gaps and padding exceed the viewport. Otherwise it scrolls vertically only.

Valid indices run from `1` through `Columns`; indexing does not create additional columns. Each column exposes `Index`, `Frame`, `Tab`, and `NewSection(config)`. All sections remain tracked in `tab.Sections`, and `section.Tab` refers to the owning tab. There is no public column-count setter.

### Methods

| Method                | Parameters      | Returns         | Description                                    |
| --------------------- | --------------- | --------------- | ---------------------------------------------- |
| `NewSection(config)`  | `SectionConfig` | `SectionObject` | Creates a section in column 1                  |
| `SetActive(active)`   | `boolean`       | `nil`           | Changes this tab's own active/visual state only. It does not update `window.ActiveTab`; prefer `window:SwitchTab(tab)` for normal navigation |
| `SetVisible(visible)` | `boolean`       | `nil`           | Shows or hides the tab                         |
| `Destroy()`           | None            | `nil`           | Cleans up sections and managed tab connections |

The first tab added to a window becomes active automatically. Hiding the currently active tab deactivates its content but does not select another tab or clear `window.ActiveTab`, so switch away first if that matters:

```lua
window:SwitchTab(generalTab)
playerTab:SetVisible(false)
```

# Sections

```lua
local section = generalTab:NewSection({
	Title = "General Settings",
	StartCollapsed = false,
	Undockable = true,
	ListConfig = {
		Padding = UDim.new(0, 8),
	},
})
```

### Configuration

| Field            | Type                 | Default                  | Description |
| ---------------- | -------------------- | ------------------------ | ----------- |
| `Title`          | `string?`            | `"Section"`              | Section title |
| `StartCollapsed` | `boolean?`           | `false`                  | Starts the section collapsed |
| `Undockable`     | `boolean?`           | The window's `Undockable` | Whether the section can be dragged out of the window. `false` pins it and hides its gripper |
| `ListConfig`     | `{ [string]: any }?` | None                     | Raw properties applied directly to the section's `UIListLayout` (for example to change `SortOrder`, which changes how `ListOrder` behaves) |

### Methods

| Method                           | Parameters        | Returns                      | Description |
| -------------------------------- | ----------------- | ---------------------------- | ----------- |
| `SetVisible(visible)`            | `boolean`         | `nil`                        | Shows or hides the section (including while it is floating) |
| `AddButton(config)`              | `ButtonConfig`    | `ButtonElement`              | |
| `AddSlider(config)`              | `SliderConfig`    | `SliderElement`              | |
| `AddToggle(config)`              | `ToggleConfig`    | `ToggleElement`              | |
| `AddCheckbox(config)`            | `CheckboxConfig`  | `CheckboxElement`            | |
| `AddLabel(config)`               | `LabelConfig`     | `LabelElement`               | |
| `AddDivider(config?)`            | `DividerConfig?`  | `DividerElement`             | |
| `AddDropdown(config)`            | `DropdownConfig`  | `DropdownElement`            | |
| `AddMultiSelectDropdown(config)` | `MultiSelectDropdownConfig` | `MultiSelectDropdownElement` | |
| `AddOptionGrid(config)`          | `OptionGridConfig` | `OptionGridElement`         | |
| `AddTextBox(config)`             | `TextBoxConfig`   | `TextBoxElement`             | |
| `AddTextArea(config)`            | `TextAreaConfig`  | `TextAreaElement`            | |
| `AddKeybind(config)`             | `KeyInputConfig`  | `KeyInputElement`            | |
| `AddColorPicker(config)`         | `ColorPickerConfig` | `ColorPickerElement`       | |
| `AddProgressBar(config)`         | `ProgressBarConfig` | `ProgressBarElement`       | |
| `Popout(config?)`                | `PopoutConfig?`   | `nil`                        | Undocks the section into a floating panel |
| `Dock()`                         | None              | `nil`                        | Sends a floating section back to its original place |
| `TogglePopout(config?)`          | `PopoutConfig?`   | `nil`                        | Pops out if docked, docks if floating |
| `IsPoppedOut()`                  | None              | `boolean`                    | Whether the section is floating |
| `SetUndockable(undockable)`      | `boolean`         | `nil`                        | Enables or disables undocking at runtime |
| `GetUndockable()`                | None              | `boolean`                    | Current setting |
| `Destroy()`                      | None              | `nil`                        | Destroys the section and its elements |

Sections auto-resize to their content, animate when collapsed or expanded, and clip their content while collapsed. There is no public `SetCollapsed` method: the header is clicked by the user to toggle it.

Useful fields: `section.Frame`, `section.Header`, `section.ContentHolder`, `section.Gripper` (the gripper's hit area, a `TextButton`), `section.Tab`.

### Element ordering

Every element accepts `ListOrder` (default `0`), which controls layout order within the section:

```lua
section:AddLabel({ Text = "First", ListOrder = 1 })
section:AddButton({ Text = "Second", ListOrder = 2, Callback = function() end })
```

# Docking and Floating Sections

Every section can be detached from the window into a **floating panel** and docked back anywhere. All of this is driven by the **gripper**, the small bar at the top center of every undockable section's header.

### The gripper

- The visible bar is small (26 pixels wide on PC, 40 pixels wide on touch viewports). Around it is an invisible hit area of 64 x 36 pixels that also responds, so the gripper does not need pixel-perfect aiming. The hit area stays inside the header so it never blocks the section's content.
- The bar brightens to the accent color on hover (PC) and while a floating section is being dragged.
- Sections with `Undockable = false` show no gripper at all.
- Only the gripper starts a drag. The rest of a section, including its header title and arrow, behaves normally, so controls inside a section can never move it by accident. Clicking the rest of the header (outside the gripper's hit area) still collapses or expands the section.

### PC

1. Press and hold the mouse button on the gripper and move the pointer about 5 pixels to start a drag.
2. The section lifts out of its column into a floating panel under the pointer, leaving a **drop indicator** (an accent-colored "Drop here" placeholder) where the section would be placed.
3. Move over the window to choose a new position. The indicator slides to the nearest column slot, and the section's outline turns green while a valid drop target exists. Dragging near the top or bottom edge of the tab auto-scrolls it.
4. Release over the indicator to dock the section there (the panel animates into the slot). Release outside the window, or anywhere that is not a valid drop target, to leave the section floating where it is.

Dropping always targets the columns of the currently visible tab, so a floating section can be docked into a different tab than the one it came from. Moving a section to a different column or position preserves its elements and state.

### Mobile

1. Press and hold the gripper. A progress fill runs along the bar for **one second**. A light vibration confirms the press.
2. When the hold completes (a stronger vibration), the section lifts out of its column under your finger. Keep dragging to choose a place, or lift your finger to leave it floating where it is.
3. Moving your finger more than about 10 pixels before the hold completes cancels it and lets the page scroll as normal. Another finger touching or lifting does not cancel a hold in progress.
4. While you drag, scrolling is locked, the drop indicator follows your finger, and a soft tick marks each new valid drop target. Dropping onto a target docks the section with a double pulse.
5. To move a floating section, drag its gripper (no hold is needed). Double-tap the gripper to send it home.

Haptic feedback requires a device and Roblox client that support vibration through `HapticService`. It is only played for touch input, never for mouse drags, and can be disabled with `Haptics = false` or `Library:SetHapticsEnabled(false)`.

### Floating panels

A floating section is a panel above the window with its own title, gripper, and resize handles:

- Drag the **gripper strip** to move it. Double-click (or double-tap) the strip to send the section back to its original place.
- Drag the right edge, bottom edge, or bottom-right corner to resize. The minimum size is 150 x 84, and panels are kept within the screen. A panel's height follows its content until you resize it vertically. Elements always keep their natural size and spacing: stretching a panel taller leaves empty space below the content, and shrinking it makes the content scroll.
- A panel's position and size are remembered for that section for the next time it floats (until `Library:Unload()`).
- Panels stay visible when the window is hidden, scale with the window's UI scale, and render above all window content.
- Opening a color picker from a floating section dims the panel behind it and closes if you click outside.

### Programmatic control

```lua
section:Popout({
	Size = Vector2.new(260, 220),     -- or a UDim2 (resolved against the screen)
	Position = Vector2.new(60, 80),
})

section:Dock()          -- animates back to the section's original column and slot
section:TogglePopout()
print(section:IsPoppedOut())
```

| `PopoutConfig` field | Type                    | Description |
| -------------------- | ----------------------- | ----------- |
| `Size`               | `(Vector2 \| UDim2)?`   | Panel size; setting it turns off automatic height |
| `Position`           | `(Vector2 \| UDim2)?`   | Panel position on screen |

Calling `Popout()` on a section that is already floating updates its size and position and brings it to the front. `Dock()` returns the section to the column and slot it came from (or the end of that column if its neighbors have moved or been removed).

### Pinning sections with `Undockable`

```lua
local window = Library:Window({
	Title = "Settings",
	Undockable = false, -- no section can be undocked by default
})

local movable = tab:NewSection({ Title = "Movable", Undockable = true }) -- override per section
```

An undockable section cannot be dragged, reordered, or undocked from code (`Popout()` does nothing), and it has no gripper. `section:SetUndockable(false)` at runtime pins a section, and docks it first if it is currently floating. `section:SetUndockable(true)` restores the gripper.

### Legacy API

`SetDockMode`, `GetDockMode`, `ToggleDockMode` and the window `DockToggle` option belonged to the earlier Dock Toggle button. They remain only so existing scripts keep running and have no effect.

# UI Elements

All element constructors take a configuration table. Most elements expose a root `Frame`, type-specific Roblox instances, `SetVisible(boolean)` (hides or shows without invoking any callback), and `Destroy()`. Every element accepts `ListOrder` (default `0`).

### Callback timing

| Element      | User interaction | Programmatic setter                        | Initial default |
| ------------ | ---------------- | ------------------------------------------ | --------------- |
| Button       | Yes              | N/A                                        | No              |
| Slider       | Yes              | `SetValue` fires                           | No, including NaN defaults |
| Toggle       | Yes              | `SetValue` fires                           | No              |
| Checkbox     | Yes              | `SetValue` fires, only if the value changed | No             |
| Label        | None             | N/A                                        | N/A             |
| Divider      | None             | N/A                                        | N/A             |
| Dropdown     | Yes              | `SetSelectedOption` fires                  | No              |
| Multi-select | Yes              | `SetSelected` / `ClearSelected` fire       | No              |
| Option Grid  | Yes              | `SetSelectedOption` fires                  | No              |
| TextBox      | On focus loss    | `SetText` fires                            | No              |
| TextArea     | On every text change | `SetText` fires, only if the text changed | No           |
| Keybind      | Binding changes  | `SetInput` / `ClearInput` fire             | No              |
| Color picker | Color changes    | `SetColor` fires                           | No              |
| Progress bar | N/A              | `SetValue` fires, only if the value changed | No             |

## Button

```lua
local button = section:AddButton({
	Text = "Run",
	Callback = function()
		print("Run")
	end,
})

button:SetText("Run Again")
```

### Configuration

| Field       | Type          | Default    | Description                     |
| ----------- | ------------- | ---------- | ------------------------------- |
| `Text`      | `string?`     | `"Button"` | Button text                     |
| `ListOrder` | `number?`     | `0`        | Layout order                    |
| `Callback`  | `(() -> ())?` | None       | Runs when the button is pressed |

### Methods

`SetVisible(boolean)`, `SetText(string)`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `Button` (`TextButton`)

## Slider

```lua
local slider = section:AddSlider({
	Text = "Speed",
	Min = 0,
	Max = 20,
	Default = 5,
	Increment = 0.5,
	Decimals = 1,
	Callback = function(value)
		print(value)
	end,
})

slider:SetValue(7.5)
local value = slider:GetValue()
```

### Configuration

| Field       | Type                | Default                                 | Description                |
| ----------- | ------------------- | --------------------------------------- | -------------------------- |
| `Text`      | `string?`           | `"Slider"`                              | Slider title               |
| `Min`       | `number?`           | `0`                                     | Minimum                    |
| `Max`       | `number?`           | `100`                                   | Maximum (must be `> Min`)  |
| `Default`   | `number?`           | `Min`                                   | Initial value              |
| `Increment` | `number?`           | `1`                                     | Rounding increment; `0` disables rounding |
| `Decimals`  | `number?`           | `2` when `Increment < 1`, otherwise `0` | Display precision only     |
| `ListOrder` | `number?`           | `0`                                     | Layout order               |
| `Callback`  | `((number) -> ())?` | None                                    | Receives the current value |

Interactive changes and `SetValue` round to the nearest multiple of `Increment` (anchored to zero, not `Min`) and clamp to `[Min, Max]`. `Default` is used as-is at construction and is **not** passed through this rounding and clamping, so keep it within range and aligned to your increment.

Construction never invokes the slider callback, including when `Default = 0/0`.

The slider also has a numeric text entry (invalid text on focus loss reverts to the current value) and supports mouse and touch dragging, firing the callback continuously while dragging.

### Methods

`SetVisible(boolean)`, `SetValue(number)` (fires `Callback`), `GetValue()` returns `number`, `Destroy()`

## Toggle

```lua
local toggle = section:AddToggle({
	Text = "Auto Save",
	Default = false,
	Callback = function(enabled)
		print(enabled)
	end,
})

toggle:SetValue(true)
local enabled = toggle:GetValue()
```

### Configuration

| Field       | Type                 | Default    |
| ----------- | -------------------- | ---------- |
| `Text`      | `string?`            | `"Toggle"` |
| `Default`   | `boolean?`           | `false`    |
| `ListOrder` | `number?`            | `0`        |
| `Callback`  | `((boolean) -> ())?` | None       |

The initial state does not invoke the callback.

### Methods

`SetVisible(boolean)`, `SetValue(boolean)` (fires `Callback`), `GetValue()` returns `boolean`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `Label` (`TextLabel`)

## Checkbox

An independent true/false setting, drawn as a box with a check mark. Use it for related options that belong together (for example a group of graphics settings). It is visually distinct from the pill-shaped [Toggle](#toggle) and is **not** a radio button: every checkbox is independent.

```lua
local shadows = section:AddCheckbox({
	Text = "Shadows",
	Default = true,
	Callback = function(checked)
		print("Shadows:", checked)
	end,
})

shadows:SetValue(false)
print(shadows:GetValue()) -- false
```

### Configuration

| Field       | Type                 | Default      | Description |
| ----------- | -------------------- | ------------ | ----------- |
| `Text`      | `string?`            | `"Checkbox"` | Label text |
| `Default`   | `boolean?`           | `false`      | Initial state |
| `ListOrder` | `number?`            | `0`          | Layout order |
| `Callback`  | `((boolean) -> ())?` | None         | Receives the new state |

The box fill, border and check mark animate between states, and the colors follow the theme. The initial state does not invoke the callback. `SetValue` invokes it only when the state actually changes.

### Methods

`SetVisible(boolean)`, `SetText(string)`, `SetValue(boolean)`, `GetValue()` returns `boolean`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `Label` (`TextLabel`), `Box` (`Frame`)

## Label

```lua
local label = section:AddLabel({
	Text = "Status: Ready",
})

label:SetText("Status: Running")
local text = label:GetText()
```

### Configuration

| Field       | Type      | Default   |
| ----------- | --------- | --------- |
| `Text`      | `string?` | `"Label"` |
| `ListOrder` | `number?` | `0`       |

### Methods

`SetVisible(boolean)`, `SetText(string)`, `GetText()` returns `string`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `Label` (`TextLabel`)

## Divider

A lightweight horizontal separator for grouping elements inside a section. It stretches to the section's width and is not interactive. The configuration table is optional.

```lua
section:AddButton({ Text = "Enable all" })
local divider = section:AddDivider({
	Thickness = 2,
	Transparency = 0.5,
	Spacing = 6,
})
section:AddButton({ Text = "Disable all" })

divider:SetThickness(1)
```

### Configuration

| Field          | Type      | Default            | Description |
| -------------- | --------- | ------------------ | ----------- |
| `Thickness`    | `number?` | `1`                | Line thickness in pixels (minimum `1`) |
| `Transparency` | `number?` | `0`                | Line transparency, `0`-`1` |
| `Spacing`      | `number?` | `4`                | Empty space above and below the line, in pixels |
| `Color`        | `Color3?` | Theme `Border`     | Custom line color. A custom color is not recolored by `SetTheme` |
| `ListOrder`    | `number?` | `0`                | Layout order |

### Methods

`SetVisible(boolean)`, `SetThickness(number)`, `SetSpacing(number)`, `SetTransparency(number)`, `Destroy()`

### Exposed instances

`Frame` (`Frame`, the full row), `Line` (`Frame`, the visible line)

## Dropdown

```lua
local dropdown = section:AddDropdown({
	Text = "Mode",
	Options = { "Normal", "Fast", "Safe" },
	Default = "Normal",
	Searchable = true,
	Callback = function(option)
		print(option)
	end,
})

dropdown:AddOption("Custom")
dropdown:SetSelectedOption("Fast")
local selected = dropdown:GetSelected()
```

### Configuration

| Field        | Type                | Default         | Description                          |
| ------------ | ------------------- | --------------- | ------------------------------------ |
| `Text`       | `string?`           | `"Select..."`   | Placeholder when nothing is selected |
| `Options`    | `{string}`          | `{}` if omitted | Available options                    |
| `Default`    | `string?`           | None            | Initial selection                    |
| `Searchable` | `boolean?`          | `false`         | Adds a search field when open        |
| `ListOrder`  | `number?`           | `0`             | Layout order                         |
| `Callback`   | `((string) -> ())?` | None            | Receives the selected option         |

A valid `Default` initializes the selection without invoking `Callback`; an invalid one is silently ignored.

### Methods

| Method              | Parameters | Returns   | Fires callback? |
| ------------------- | ---------- | --------- | --------------- |
| `SetVisible`        | `boolean`  | `nil`     | No              |
| `AddOption`         | `string`   | `nil`     | No              |
| `RemoveOption`      | `string`   | `nil`     | No. If the removed option was selected, the selection is cleared without firing the callback |
| `SetOptions`        | `{string}` | `nil`     | No. Replaces options and clears the selection |
| `SetSelectedOption` | `string`   | `nil`     | Yes, if the option exists (silently ignored otherwise) |
| `GetSelected`       | None       | `string?` | No              |
| `Destroy`           | None       | `nil`     | N/A             |

When `Searchable = true`, matching is case-insensitive substring search; the query clears each time the dropdown opens or closes. The option list becomes scrollable once it is long.

## Multi-Select Dropdown

```lua
local dropdown = section:AddMultiSelectDropdown({
	Text = "Targets",
	Options = { "Players", "NPCs", "Objects" },
	Default = { "Players" },
	MaxSelected = 2,
	Searchable = true,
	Callback = function(selected)
		print(table.concat(selected, ", "))
	end,
})

dropdown:SetSelected({ "Players", "Objects" })
local selected = table.clone(dropdown:GetSelected())
```

### Configuration

| Field         | Type                  | Default         | Description                       |
| ------------- | --------------------- | --------------- | --------------------------------- |
| `Text`        | `string?`             | `"Select..."`   | Placeholder with no selections    |
| `Options`     | `{string}`            | `{}` if omitted | Available options                 |
| `Default`     | `{string} \| string?` | None            | Initial selection(s); invalid entries are dropped |
| `MaxSelected` | `number?`             | `math.huge`     | Maximum selected entries          |
| `Searchable`  | `boolean?`            | `false`         | Adds search                       |
| `ListOrder`   | `number?`             | `0`             | Layout order                      |
| `Callback`    | `(({string}) -> ())?` | None            | Receives the full selection table |

Selected values display joined with `", "`. The dropdown stays open when toggling a selection. A valid `Default` initializes the selections without invoking `Callback`.

Once `MaxSelected` is reached, clicking an unselected option does not add it, but the callback still fires with the unchanged selection.

### Methods

| Method          | Parameters | Returns    | Fires callback? |
| --------------- | ---------- | ---------- | --------------- |
| `SetVisible`    | `boolean`  | `nil`      | No              |
| `AddOption`     | `string`   | `nil`      | No              |
| `RemoveOption`  | `string`   | `nil`      | No              |
| `SetOptions`    | `{string}` | `nil`      | No              |
| `SetSelected`   | `{string}` | `nil`      | Yes             |
| `GetSelected`   | None       | `{string}` | No              |
| `ClearSelected` | None       | `nil`      | Yes             |
| `Destroy`       | None       | `nil`      | N/A             |

`SetSelected` replaces the whole selection: unknown values are ignored and it stops adding once `MaxSelected` is hit. It does not deduplicate its input, so pass a list of unique values.

**`GetSelected()` returns the library's actual internal table, and the callback receives that same table.** Clone it before mutating (`table.clone(dropdown:GetSelected())`). Mutating it directly bypasses `MaxSelected`, option validation, and UI updates.

## Option Grid

```lua
local optionGrid = section:AddOptionGrid({
	Text = "Sword Selector",
	CellsInFillDirection = 3,
	Options = {
		{
			Name = "Base Sword",
			Icon = "rbxassetid://1234567890",
			Color = Color3.fromRGB(60, 60, 80),
		},
		{
			Name = "Fire Sword",
			Icon = "rbxassetid://1234567891",
		},
	},
	Default = "Base Sword",
	Searchable = true,
	Callback = function(name)
		print(name)
	end,
})

optionGrid:AddOption({
	Name = "Ice Sword",
	Icon = "rbxassetid://1234567892",
})

optionGrid:AddOptions({
	{ Name = "Storm Sword", Icon = "rbxassetid://1234567893" },
	{ Name = "Shadow Sword", Icon = "rbxassetid://1234567894" },
})

optionGrid:RemoveOption("Ice Sword")
optionGrid:SetSelectedOption("Fire Sword")
local selected = optionGrid:GetSelected()
```

### Configuration

| Field                  | Type                               | Default          | Description |
| ---------------------- | ---------------------------------- | ---------------- | ----------- |
| `Text`                 | `string?`                          | `"Option Grid"`  | Title shown above the grid |
| `Options`              | `{OptionGridItem}`                 | `{}` if omitted  | Available options, each with `Name`, optional `Icon`, and optional `Color` |
| `Default`              | `string?`                          | None             | Initial selection; must match a `Name` in `Options` |
| `Searchable`           | `boolean?`                         | `false`          | Adds a search field above the grid, with the same matching as Dropdown and Multi-Select |
| `CellSizeX`            | `UDim?`                            | `UDim.new(0, 64)` | Cell width; overridden by `CellsInFillDirection` |
| `CellSizeY`            | `UDim?`                            | `UDim.new(0, 64)` without automatic sizing; otherwise matches the computed width | Cell height; an explicit value overrides automatic square sizing |
| `CellsInFillDirection` | `number?`                          | None             | Positive finite integer; automatically fits this many cells across a row and overrides `MaxCellsX` |
| `HorizontalAlignment`  | `"Left" \| "Center" \| "Right"?`   | `"Left"`         | Grid's horizontal alignment within the section |
| `VerticalAlignment`    | `"Top" \| "Center" \| "Bottom"?`   | `"Top"`          | Grid's vertical alignment within the section |
| `FillDirectionX`       | `"Left" \| "Right"?`               | `"Right"`        | Direction cells fill across a row |
| `FillDirectionY`       | `"Up" \| "Down"?`                  | `"Down"`         | Direction rows stack |
| `MaxCellsX`            | `number?`                          | None             | Maximum columns per row (see Layout below) |
| `ListOrder`            | `number?`                          | `0`              | Layout order |
| `Callback`             | `((string) -> ())?`                | None             | Receives the selected option's `Name` |

Each `Options` entry:

| Field   | Type      | Default                  | Description |
| ------- | --------- | ------------------------ | ----------- |
| `Name`  | `string`  | Required                 | Unique identifier and display text; used as the lookup key for `AddOption`, `RemoveOption` and `SetSelectedOption`, so keep values unique |
| `Icon`  | `string?` | None                     | Asset ID for the cell's image. If present, `Name` renders as a label docked to the bottom-center of the cell. If absent, `Name` renders centered in the cell instead |
| `Color` | `Color3?` | Theme `Element` color    | Cell background color. A custom color is not recolored by `SetTheme` |

A valid `Default` initializes the selection without invoking `Callback`. An unmatched `Default` logs a warning and leaves the grid with nothing selected rather than erroring.

### Layout

The grid fills horizontally. `FillDirectionX` and `FillDirectionY` select the starting corner and direction; they do not switch the layout to vertical filling.

With `CellsInFillDirection = n`, cell width is calculated as `(gridWidth - 8 - 6 * (n - 1)) / n`, with a minimum of 1 pixel. The grid has 4-pixel outer padding on each side and 6-pixel gaps. Width calculations use the scroll frame's full width (in UI units), independently of scrollbar visibility, so a scrollbar appearing cannot repeatedly shrink and enlarge square cells. Extremely narrow containers cannot fit arbitrary counts once cells reach the 1-pixel minimum.

When `CellSizeY` is omitted, automatic sizing makes cells square and updates both dimensions on resize. Provide `CellSizeY` to keep automatic widths with a custom height:

```lua
local flatGrid = section:AddOptionGrid({
	Text = "Mode",
	CellsInFillDirection = 3,
	CellSizeY = UDim.new(0, 28),
	Options = {
		{ Name = "Normal" },
		{ Name = "Fast" },
		{ Name = "Precise" },
	},
})
```

Without `CellsInFillDirection`, `CellSizeX` and `CellSizeY` supply the `UIGridLayout.CellSize` dimensions directly, including their scale and offset components. `MaxCellsX` only limits the number of cells per row; it does not stretch cells. For manually sized rectangular cells:

```lua
local customGrid = section:AddOptionGrid({
	Text = "Custom Cells",
	CellSizeX = UDim.new(0, 90),
	CellSizeY = UDim.new(0, 28),
	MaxCellsX = 3,
	Options = {
		{ Name = "One" },
		{ Name = "Two" },
		{ Name = "Three" },
	},
})
```

The expanded cell viewport is capped at 200 pixels high, with an additional 38 pixels for search when enabled. Offset-only heights use the calculated row count, gaps and outer padding; a nonzero `CellSizeY.Scale` uses the full 200-pixel viewport to give relative heights a stable reference. Content exceeding the viewport scrolls vertically. Resizing recalculates the open dropdown's height.

Automatic sizing applies to the dropdown cells, not the selected-option preview in the header. The preview continues to use the configured dimension offsets, defaulting to 64 pixels per axis.

### Methods

| Method              | Parameters         | Returns   | Fires callback? |
| ------------------- | ------------------ | --------- | --------------- |
| `SetVisible`        | `boolean`          | `nil`     | No              |
| `AddOption`         | `OptionGridItem`   | `nil`     | No              |
| `AddOptions`        | `{OptionGridItem}` | `nil`     | No. Adds many options and rebuilds the grid once; use this instead of calling `AddOption` in a loop for large batches |
| `RemoveOption`      | `string`           | `nil`     | No. If the removed option was selected, the selection clears silently |
| `SetSelectedOption` | `string`           | `nil`     | Yes, if the option exists (silently ignored otherwise) |
| `GetSelected`       | None               | `string?` | No              |
| `Destroy`           | None               | `nil`     | N/A             |

When `Searchable = true`, matching is case-insensitive substring search, the same as Dropdown.

## TextBox

```lua
local input = section:AddTextBox({
	Text = "Username",
	PlaceHolder = "Type here...",
	Callback = function(text)
		print(text)
	end,
})

input:SetText("Simplism")
local text = input:GetText()
```

### Configuration

| Field         | Type                | Default          |
| ------------- | ------------------- | ---------------- |
| `Text`        | `string?`           | `"Input"`        |
| `PlaceHolder` | `string?`           | `"Type here..."` |
| `ListOrder`   | `number?`           | `0`              |
| `Callback`    | `((string) -> ())?` | None             |

There is no field for initial input text: the input starts empty. The callback fires on focus loss (Enter is not required) and on `SetText`, but not during construction. The control widens into a two-line layout automatically if the title no longer fits alongside the input.

### Methods

`SetVisible(boolean)`, `SetText(string)`, `GetText()` returns `string`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `TextBox` (`TextBox`)

## TextArea

A proper multiline input: it wraps text, scrolls when the content is taller than the visible area, keeps the cursor in view while you type or move through the text, and can enforce a character limit.

```lua
local notes = section:AddTextArea({
	Text = "Notes",
	PlaceHolder = "Write something...",
	Default = "First line\nSecond line",
	Height = 110,
	CharacterLimit = 200,
	Callback = function(text)
		print("Length:", #text)
	end,
})

notes:SetText("Replaced text")
print(notes:GetText())
notes:SetCharacterLimit(50)
```

### Configuration

| Field            | Type                | Default            | Description |
| ---------------- | ------------------- | ------------------ | ----------- |
| `Text`           | `string?`           | `"Text Area"`      | Title shown above the input |
| `Default`        | `string?`           | `""`               | Initial text (trimmed to `CharacterLimit` if one is set) |
| `PlaceHolder`    | `string?`           | `"Type here..."`   | Placeholder text. `Placeholder` is accepted as an alias |
| `Height`         | `number?`           | `96`               | Visible height of the input area in pixels (minimum `48`) |
| `CharacterLimit` | `number?`           | None               | Maximum number of characters (a positive integer). When set, a `count/limit` counter is shown |
| `ListOrder`      | `number?`           | `0`                | Layout order |
| `Callback`       | `((string) -> ())?` | None               | Receives the current text on every change |

The text is limited by characters, not bytes, so multi-byte characters count once. Typing or pasting beyond `CharacterLimit` is trimmed to the limit. The border highlights while the input is focused. The callback fires on every text change (including `SetText` when the text differs), but not during construction.

### Methods

| Method                    | Parameters | Returns   | Description |
| ------------------------- | ---------- | --------- | ----------- |
| `SetVisible`              | `boolean`  | `nil`     | Shows or hides the element |
| `SetText`                 | `string`   | `nil`     | Replaces the text (trimmed to the limit) |
| `GetText`                 | None       | `string`  | Current text |
| `SetCharacterLimit`       | `number?`  | `nil`     | Sets or removes the limit; existing text is trimmed if it is too long |
| `GetCharacterLimit`       | None       | `number?` | Current limit |
| `Destroy`                 | None       | `nil`     | |

### Exposed instances

`Frame` (`Frame`), `TextBox` (`TextBox`)

## Keybind

```lua
local keybind = section:AddKeybind({
	Text = "Open Menu",
	Default = Enum.KeyCode.F,
	Clearable = true,
	ListenForInputEnded = false,
	Callback = function(key)
		print("Binding:", key)
	end,
	InputPressedCallback = function(key)
		print("Pressed:", key)
	end,
})

keybind:SetInput(Enum.KeyCode.G)
local key = keybind:GetInput()
```

### Configuration

| Field                  | Type                       | Default     | Description |
| ---------------------- | -------------------------- | ----------- | ----------- |
| `Text`                 | `string?`                  | `"Keybind"` | Label |
| `Default`              | `Enum.KeyCode?`            | `nil`       | Initial key |
| `ListOrder`            | `number?`                  | `0`         | Layout order |
| `Clearable`            | `boolean?`                 | `false`     | Shows a clear (`×`) button |
| `ListenForInputEnded`  | `boolean?`                 | `false`     | Capture the new key on release rather than press |
| `Callback`             | `((Enum.KeyCode?) -> ())?` | None        | Runs when the binding changes |
| `InputPressedCallback` | `((Enum.KeyCode) -> ())?`  | None        | Runs when the bound key is pressed |

The initial `Default` does not invoke `Callback`. Rebinding is keyboard-only; `Escape` cancels. `InputPressedCallback` never fires while rebinding and ignores `gameProcessed` input.

`keybind:ClearInput()` works regardless of `Clearable`: that option only controls whether the visible clear button is shown, and clearing invokes `Callback(nil)`.

### Methods

| Method                    | Parameters                  | Returns         |
| ------------------------- | --------------------------- | --------------- |
| `SetVisible`              | `boolean`                   | `nil`           |
| `SetInput`                | `Enum.KeyCode?`             | `nil`           |
| `GetInput`                | None                        | `Enum.KeyCode?` |
| `ClearInput`              | None                        | `nil`           |
| `SetInputPressedCallback` | `((Enum.KeyCode) -> ())?`   | `nil`           |
| `Destroy`                 | None                        | `nil`           |

`SetInput` and `ClearInput` fire `Callback`. `SetInputPressedCallback` replaces the pressed-key callback without invoking it.

### Exposed instances

`Frame` (`Frame`), `Button` (`TextButton`), `Label` (`TextLabel`)

## Color Picker

```lua
local picker = section:AddColorPicker({
	Text = "Accent Color",
	Default = Color3.fromRGB(88, 101, 242),
	Callback = function(color)
		print(color)
	end,
})

picker:SetColor(Color3.fromRGB(255, 100, 100))
local color = picker:GetColor()
```

### Configuration

| Field       | Type                | Default                     |
| ----------- | ------------------- | --------------------------- |
| `Text`      | `string?`           | `"Color"`                   |
| `Default`   | `Color3?`           | `Color3.fromRGB(255, 0, 0)` |
| `ListOrder` | `number?`           | `0`                         |
| `Callback`  | `((Color3) -> ())?` | None                        |

The initial default does not invoke the callback.

Opening the picker shows a saturation/value field, a hue strip, HSV/RGB/HEX text inputs, and preset swatches (see [Preset Colors](#preset-colors)). Hue accepts `0`-`360`; saturation, value, and RGB channels accept `0`-`100` and `0`-`255` respectively and are clamped. HEX accepts `RGB`, `#RGB`, `RRGGBB`, or `#RRGGBB` (case-insensitive); invalid text reverts to the current color. The callback fires on any change: dragging, valid text input, preset selection, or `SetColor`.

Only one picker panel can be open per window; opening another, or clicking outside, closes the current one. The panel positions itself near the picker element, adapts if there is not room, and scales with the window's UI scale.

### Methods

`SetVisible(boolean)`, `SetColor(Color3)`, `GetColor()` returns `Color3`, `Destroy()`

### Exposed instances

`Frame` (`Frame`), `Preview` (`Frame`), `Title` (`TextLabel`), `Window` (the owning window object)

## Progress Bar (inline)

A progress bar that lives inside a section, for smaller operations and statistics (experience, completion, the state of one task). For a prominent, screen-level loading bar, see [Global Progress Bars](#global-progress-bars); both share the same value logic and animation.

```lua
local xp = section:AddProgressBar({
	Text = "Experience",
	Max = 1000,
	Default = 250,
	Format = function(value, max)
		return string.format("%d / %d XP", value, max)
	end,
})

xp:SetValue(xp:GetValue() + 100)
print(xp:GetPercent()) -- 35
```

### Configuration

| Field            | Type                                | Default | Description |
| ---------------- | ----------------------------------- | ------- | ----------- |
| `Text`           | `string?`                           | None    | Title shown above the bar |
| `Default`        | `number?`                           | `0`     | Initial value (clamped to `0`-`Max`). `Value` is accepted as an alias |
| `Max`            | `number?`                           | `100`   | Maximum value; must be greater than `0` |
| `ShowPercentage` | `boolean?`                          | `true`  | Shows `NN%` on the right of the title row |
| `Format`         | `((number, number) -> string)?`     | None    | Receives `(value, max)` and returns the text for the right side; replaces the percentage |
| `ValueText`      | `string?`                           | None    | Fixed text for the right side; takes priority over `Format` and the percentage |
| `ListOrder`      | `number?`                           | `0`     | Layout order |
| `Callback`       | `((number) -> ())?`                 | None    | Receives the new value when `SetValue` changes it |

The bar animates smoothly whenever its value or maximum changes. The title row is shown when `Text`, `ShowPercentage`, `Format` or `ValueText` is set; without any of these the bar is a compact 26-pixel row. Invalid numbers (NaN, infinity, non-numbers) are ignored by the setters. The callback does not fire at construction.

### Methods

| Method          | Parameters | Returns  | Description |
| --------------- | ---------- | -------- | ----------- |
| `SetVisible`    | `boolean`  | `nil`    | Shows or hides the element |
| `SetValue`      | `number`   | `nil`    | Sets the value (clamped); fires `Callback` if it changed |
| `GetValue`      | None       | `number` | Current value |
| `SetMax`        | `number`   | `nil`    | Sets the maximum (must be greater than `0`); the value is clamped |
| `GetMax`        | None       | `number` | Current maximum |
| `GetPercent`    | None       | `number` | Progress from `0` to `100` |
| `SetText`       | `string`   | `nil`    | Changes the title |
| `SetValueText`  | `string?`  | `nil`    | Sets fixed right-hand text; pass `nil` to go back to `Format` or the percentage |
| `Destroy`       | None       | `nil`    | |

### Exposed instances

`Frame` (`Frame`), `Label` (`TextLabel`), `ValueLabel` (`TextLabel`), `Fill` (`Frame`)

# Theming

```lua
Library:SetTheme({
	Accent = Color3.fromRGB(120, 90, 255),
	AccentHover = Color3.fromRGB(145, 120, 255),
	Background = Color3.fromRGB(20, 20, 28),
})
```

`Library:SetTheme()` applies the new colors to **every existing element immediately**: windows, tabs, columns, sections, floating panels, element backgrounds, text, borders, strokes, buttons, inputs, dropdown lists, color pickers, toasts, notifications and global progress bars. Anything created afterwards uses the same palette. You can call it as often as you like (for example to build a theme switcher); no colors from earlier themes are left behind, and hover or selected states recolor correctly.

Only the keys you pass change, so a partial table is fine. Unknown keys and values that are not `Color3` are skipped with a warning, so one bad entry does not stop the rest of the table from applying.

Colors you pass explicitly to a single element or toast (an Option Grid cell `Color`, a Divider `Color`, a toast's `BackgroundColor`, and so on) are yours to manage and are not recolored by `SetTheme`. A few fixed colors, such as the picker's black overlays and the semantic toast type colors (`Info`, `Success`, `Warning`, `Error`), are not part of the palette.

### Theme properties

| Property             | Default                          | Primary usage                          |
| -------------------- | -------------------------------- | -------------------------------------- |
| `Background`         | `Color3.fromRGB(25, 25, 35)`     | Window and toast/progress backgrounds  |
| `TopBar`             | `Color3.fromRGB(30, 30, 45)`     | Window and auth title bars             |
| `TabBar`             | `Color3.fromRGB(22, 22, 32)`     | Tab-bar background                     |
| `TabActive`          | `Color3.fromRGB(88, 101, 242)`   | Active tabs                            |
| `TabInactive`        | `Color3.fromRGB(40, 40, 55)`     | Inactive tab controls                  |
| `TabHover`           | `Color3.fromRGB(50, 50, 70)`     | Tab and control hover states           |
| `Section`            | `Color3.fromRGB(32, 32, 48)`     | Section body                           |
| `SectionHeader`      | `Color3.fromRGB(38, 38, 56)`     | Section headers                        |
| `Element`            | `Color3.fromRGB(40, 40, 58)`     | Element surfaces                       |
| `ElementHover`       | `Color3.fromRGB(48, 48, 68)`     | Element hover and listening state      |
| `Accent`             | `Color3.fromRGB(88, 101, 242)`   | Main accent color (grippers, drop indicators, focus rings) |
| `AccentHover`        | `Color3.fromRGB(108, 121, 255)`  | Accent hover state                     |
| `Text`               | `Color3.fromRGB(220, 220, 235)`  | Primary text                           |
| `TextDim`            | `Color3.fromRGB(140, 140, 165)`  | Secondary text                         |
| `TextMuted`          | `Color3.fromRGB(90, 90, 115)`    | Placeholder and muted text, idle gripper |
| `Border`             | `Color3.fromRGB(50, 50, 70)`     | General strokes and borders            |
| `SliderTrack`        | `Color3.fromRGB(50, 50, 70)`     | Slider and progress bar tracks         |
| `SliderFill`         | `Color3.fromRGB(88, 101, 242)`   | Slider and progress bar fill           |
| `ToggleOff`          | `Color3.fromRGB(60, 60, 80)`     | Disabled toggles                       |
| `ToggleOn`           | `Color3.fromRGB(88, 101, 242)`   | Enabled toggles                        |
| `InputBg`            | `Color3.fromRGB(28, 28, 42)`     | Input backgrounds, unchecked checkboxes |
| `DropdownBg`         | `Color3.fromRGB(28, 28, 42)`     | Dropdown and picker panels             |
| `DropdownHover`      | `Color3.fromRGB(45, 45, 65)`     | Dropdown option hover                  |
| `Shadow`             | `Color3.fromRGB(0, 0, 0)`        | Window shadow                          |
| `CloseBtn`           | `Color3.fromRGB(255, 75, 75)`    | Close controls                         |
| `CloseBtnHover`      | `Color3.fromRGB(255, 100, 100)`  | Close-control hover                    |
| `NotificationBg`     | `Color3.fromRGB(32, 32, 48)`     | Toast and notification background default |
| `NotificationBorder` | `Color3.fromRGB(88, 101, 242)`   | Global notification border default     |

### Toast theme defaults

`Library.Theme` (`{ TextSize = 14, TextColor = Color3.fromRGB(220, 220, 235) }`) supplies the default text size and color for `Window:Toast()`. `SetTheme({ Text = ... })` also updates `Library.Theme.TextColor` as long as you have not changed it to something else yourself, and toasts already on screen follow the new color. `Library:Notify()` uses the `Text` and `TextDim` palette entries directly.

# Preset Colors

```lua
Library:SetPresetColors({
	Color3.fromRGB(255, 0, 0),
	Color3.fromRGB(0, 255, 0),
	Color3.fromRGB(0, 0, 255),
	Color3.fromRGB(255, 255, 255),
})
```

SimplismUI includes a default rainbow-style preset palette shown in every color picker. `SetPresetColors` replaces it (the table is stored by reference, see [Edge Cases and Notes](#edge-cases-and-notes)) and does not rebuild color pickers that already exist, so set presets before constructing pickers that should use them.

# Notifications

SimplismUI has two independent notification systems:

1. `Window:Toast()`: configurable, window-local, stacked toasts.
2. `Library:Notify()`: simpler global bottom-right notifications.

Toast and notification text sizes follow the library text scale (see [Scaling and text size](#scaling-and-text-size)).

## Window Toasts

```lua
local toast = window:Toast({
	Text = "Settings saved",
	Type = "Success",
	Position = "BottomRight",
	Duration = 4,
})
```

`Window:Toast()` may be called with no configuration table.

### Configuration

| Field              | Type              | Default                   | Description |
| ------------------ | ----------------- | ------------------------- | ----------- |
| `Text`             | `string?`         | `""`                      | Toast text (supports rich text) |
| `Duration`         | `number?`         | `5`                       | Auto-dismiss duration; `0` or negative disables auto-dismiss and the duration bar |
| `Position`         | `ToastPosition?`  | `"Bottom"`                | `Top` / `TopLeft` / `TopRight` / `Bottom` / `BottomLeft` / `BottomRight`, or a `Vector2` for a custom centered scale position |
| `Type`             | `ToastType?`      | `"Library"`               | `Library` / `Info` / `Success` / `Warning` / `Error`; sets the default border color |
| `TextSize`         | `number?`         | `Library.Theme.TextSize`  | Text size (before the text scale is applied) |
| `TextColor`        | `Color3?`         | `Library.Theme.TextColor` | Text color |
| `BackgroundColor`  | `Color3?`         | `NotificationBg`          | Background |
| `BorderColor`      | `Color3?`         | Type's default color      | Border and accent |
| `ShowDurationBar`  | `boolean?`        | `true`                    | Enables the duration bar |
| `DurationBarColor` | `Color3?`         | `BorderColor`             | Duration-bar color |
| `EntranceDuration` | `number?`         | `0.35`                    | Duration, in seconds, of the entrance animation |
| `ExitDuration`     | `number?`         | `0.3`                     | Duration, in seconds, of the exit animation |
| `Dismissible`      | `boolean?`        | `true`                    | Allow mouse and touch dismissal |
| `MaxWidth`         | `number?`         | `360`                     | Maximum width |
| `Spacing`          | `number?`         | `8`                       | Stack spacing |
| `SafeAreaPadding`  | `number?`         | `16`                      | Edge padding for named positions |
| `MaxStackSize`     | `number?`         | `8`                       | Maximum toasts stacked at once; the oldest is dropped once exceeded |
| `PauseOnHover`     | `boolean?`        | `true`                    | Hovering pauses the countdown and duration bar |

Toasts sharing a position share one stack container; the first active toast at that position effectively sets `Spacing` and `SafeAreaPadding` for the whole stack until it empties, so configure those consistently for toasts at the same position.

### Methods

| Method          | Parameters | Returns | Description |
| --------------- | ---------- | ------- | ----------- |
| `Dismiss`       | None       | `nil`   | Plays the exit animation, then removes the toast |
| `Destroy`       | None       | `nil`   | Removes it immediately |
| `ResetDuration` | None       | `nil`   | Restarts its configured duration |
| `SetText`       | `string`   | `nil`   | Updates the text and recalculates the width |

A persistent toast: `Duration = 0, Dismissible = false`, removed later with `toast:Dismiss()`.

## Global Notifications

```lua
Library:Notify({
	Title = "Success",
	Content = "Configuration saved.",
	Duration = 3,
})
```

Unlike `Window:Toast`, `Library:Notify` requires a configuration table. It uses a separate shared `NotificationUI` bottom-right container, animates in, can be dismissed by mouse or touch, auto-closes after `Duration`, and does not return a controller object. Its auto-close timer starts immediately at creation (`Window:Toast`'s starts after the entrance animation finishes), so very short durations can dismiss before the entrance and duration-bar animation has fully played.

### Configuration

| Field                     | Type      | Default                  |
| ------------------------- | --------- | ------------------------ |
| `Title`                   | `string?` | `"Notification"`         |
| `TitleTextSize`           | `number?` | `14`                     |
| `Content`                 | `string?` | `""`                     |
| `ContentTextSize`         | `number?` | `12`                     |
| `Duration`                | `number?` | `3`                      |
| `NotificationColor`       | `Color3?` | Theme `NotificationBg`   |
| `NotificationBorderColor` | `Color3?` | Theme `NotificationBorder` |
| `TitleTextColor`          | `Color3?` | Theme `Text`             |
| `ContentTextColor`        | `Color3?` | Theme `TextDim`          |
| `DurationBarColor`        | `Color3?` | `NotificationBorderColor` |

# Global Progress Bars

A global progress bar is a wide, flat bar pinned to the **bottom of the screen**, above the window and every other UI. Use it for loading operations that the user should clearly notice: loading the UI, loading its elements, applying game modifications, and similar tasks. It is created with `Library:ProgressBar()` and is not tied to a window.

```lua
local loading = Library:ProgressBar({
	Text = "Loading UI...",
	Max = 100,
	OnComplete = function()
		print("Finished")
	end,
})

loading:SetValue(25)
loading:SetText("Loading elements...")
loading:SetValue(60)
loading:SetText("Applying modifications...")
loading:SetValue(100) -- fades out on its own
```

**Keep the returned object.** Every call to `Library:ProgressBar()` creates a new bar; the variable you store it in is how you update, cancel or remove it. If a bar should only exist once, check `bar:IsActive()` before creating another.

### Configuration

| Field            | Type                            | Default        | Description |
| ---------------- | ------------------------------- | -------------- | ----------- |
| `Text`           | `string?`                       | `"Loading..."` | Label shown above the bar |
| `Default`        | `number?`                       | `0`            | Initial value (clamped to `0`-`Max`). `Value` is accepted as an alias |
| `Max`            | `number?`                       | `100`          | Maximum value; must be greater than `0` |
| `ShowPercentage` | `boolean?`                      | `true`         | Shows `NN%` on the right of the label row |
| `Format`         | `((number, number) -> string)?` | None           | Receives `(value, max)` and returns the right-hand text; replaces the percentage |
| `AutoRemove`     | `boolean?`                      | `true`         | Removes the bar automatically once it reaches `Max` |
| `LingerTime`     | `number?`                       | `0.6`          | Seconds the full bar stays visible before it fades out |
| `OnComplete`     | `(() -> ())?`                   | None           | Runs when the bar reaches `Max` (only when `AutoRemove` is enabled) |
| `OnCancel`       | `(() -> ())?`                   | None           | Runs when `Cancel()` is called |

### Appearance and behavior

- The bar sits at the bottom center of the screen, about 60% of the screen width (between 260 and 560 pixels), 54 pixels tall, with the label above the progress track. It matches the theme and follows `SetTheme()`.
- It renders above the main UI on its own `ScreenGui`.
- Several bars **stack** vertically (newest at the bottom) instead of overlapping.
- Progress changes animate smoothly. The text can be changed at any time while the operation runs.
- When the value reaches `Max` and `AutoRemove` is on, the bar runs `OnComplete`, waits for the animation to finish plus `LingerTime`, then fades out and destroys itself. If the value drops below `Max` again before it fades, the removal is cancelled.
- A bar created already at its maximum completes immediately.

### Methods

| Method          | Parameters | Returns   | Description |
| --------------- | ---------- | --------- | ----------- |
| `SetText`       | `string`   | `nil`     | Changes the label |
| `GetText`       | None       | `string`  | Current label |
| `SetValue`      | `number`   | `nil`     | Sets the value (clamped to `0`-`Max`) |
| `GetValue`      | None       | `number`  | Current value |
| `SetMax`        | `number`   | `nil`     | Sets the maximum (must be greater than `0`) |
| `GetMax`        | None       | `number`  | Current maximum |
| `GetPercent`    | None       | `number`  | Progress from `0` to `100` |
| `IsActive`      | None       | `boolean` | `true` until the bar is fading out or destroyed |
| `Remove`        | None       | `nil`     | Fades the bar out without running `OnCancel` |
| `Cancel`        | None       | `nil`     | Runs `OnCancel`, then fades the bar out |
| `Destroy`       | None       | `nil`     | Removes the bar immediately, without animation |

Value and maximum changes are ignored once a bar is fading out, and nothing works after it has been destroyed. `Library:Unload()` destroys all global progress bars.

```lua
local download = Library:ProgressBar({
	Text = "Downloading...",
	Max = 50,
	Format = function(value, max)
		return string.format("%d / %d MB", value, max)
	end,
	OnCancel = function()
		print("Download cancelled")
	end,
})

-- Later, for example from a button callback:
download:Cancel()
```

# Authentication UI

```lua
local auth = Library:NewAuth({
	Title = "Access",
	GetKey = function()
		print("Provide the key acquisition flow")
	end,
	Auth = function(key)
		return key == "example-key"
	end,
	OnSuccess = function()
		print("Authenticated")
	end,
})
```

The configuration table is optional.

### Configuration

| Field       | Type                 | Default        | Description |
| ----------- | -------------------- | -------------- | ----------- |
| `Title`     | `string?`            | `"Key System"` | UI title |
| `GetKey`    | `(() -> ())?`        | None           | Runs (via `task.spawn`) when `GET KEY` is pressed |
| `Auth`      | `((string) -> any)?` | None           | Validates the entered key; a truthy return means success. Without this, activation always fails |
| `OnSuccess` | `(() -> ())?`        | None           | Runs after successful authentication |

Pressing `ACTIVATE` calls `Auth(key)` (wrapped in `pcall`, so a thrown error counts as failure) in a spawned task; on success it shows a success state, waits briefly, then runs `OnSuccess` and closes the UI. `Auth` must be a real Luau function: a C function is rejected at construction.

Returns `{ Close = closeFunction }`. `Close()` animates the UI out and destroys it. The authentication UI is **not** tracked with normal windows, so `Library:Unload()` does not close it; call `Close()` yourself.

# Cleanup

- `element:Destroy()`: removes that element and its UI, disconnecting its own connections.
- `section:Destroy()`: destroys its tracked elements, connections and frame, and removes its floating panel if it is undocked.
- `window:Destroy()`: destroys tracked tabs and sections, window-local toasts, floating panels and connections; cancels any drag in progress; closes any open color picker. If SimplismUI created the window's `ScreenGui`, that `ScreenGui` is destroyed too; if you supplied your own via `Parent`, it is preserved.
- `bar:Destroy()`: removes a global progress bar immediately. Global progress bars are independent of windows, so `window:Destroy()` does not remove them.
- `Library:Unload()`: destroys every tracked window, the global `NotificationUI`, all global progress bars and their screen, stops any haptic vibration, clears the active-window list and remembered floating-panel positions, and resets preset colors to SimplismUI's defaults. It does **not** reset theme colors set via `SetTheme`, does **not** reset `Library.Theme`, the text scale or the haptics setting, and does **not** close authentication UI (use its `Close()`).

# Complete Example

```lua
local Library = require(script.Parent.SimplismUI)

local window = Library:Window({
	Title = "SimplismUI",
	TabBarLocation = "Left",
	ToggleKeybind = Enum.KeyCode.RightShift,
})

local mainTab = window:AddTab({ Title = "Main", Columns = 3 })
local section = mainTab[1]:NewSection({ Title = "Settings" })
local selection = mainTab[2]:NewSection({ Title = "Selection" })
local actions = mainTab[3]:NewSection({ Title = "Actions" })
local pinned = mainTab[3]:NewSection({ Title = "Pinned", Undockable = false })

local statusLabel = section:AddLabel({ Text = "Status: Ready" })

section:AddToggle({
	Text = "Enabled",
	Default = false,
	Callback = function(enabled)
		statusLabel:SetText(enabled and "Status: Enabled" or "Status: Disabled")
	end,
})

section:AddCheckbox({
	Text = "Shadows",
	Default = true,
	Callback = function(checked)
		print("Shadows:", checked)
	end,
})

section:AddDivider()

section:AddSlider({
	Text = "Power",
	Min = 0,
	Max = 100,
	Default = 50,
	Increment = 5,
	Callback = function(value)
		print("Power:", value)
	end,
})

local xp = section:AddProgressBar({
	Text = "Experience",
	Max = 1000,
	Default = 250,
})

selection:AddDropdown({
	Text = "Mode",
	Options = { "Normal", "Fast", "Precise" },
	Searchable = true,
	Callback = function(mode)
		print("Mode:", mode)
	end,
})

selection:AddOptionGrid({
	Text = "Profile",
	CellsInFillDirection = 3,
	CellSizeY = UDim.new(0, 28),
	Options = {
		{ Name = "One" },
		{ Name = "Two" },
		{ Name = "Three" },
	},
	Callback = function(name)
		print("Profile:", name)
	end,
})

selection:AddTextArea({
	Text = "Notes",
	Height = 90,
	CharacterLimit = 200,
})

actions:AddButton({
	Text = "Save",
	Callback = function()
		window:Toast({
			Text = "Settings saved",
			Type = "Success",
			Position = "BottomRight",
		})
		xp:SetValue(xp:GetValue() + 100)
	end,
})

actions:AddButton({
	Text = "Load profile",
	Callback = function()
		local loading = Library:ProgressBar({ Text = "Loading profile..." })
		task.spawn(function()
			for i = 1, 10 do
				loading:SetValue(i * 10)
				task.wait(0.1)
			end
		end)
	end,
})

pinned:AddLabel({ Text = "This section cannot be undocked." })

-- Drag (PC) or hold (mobile) a section's gripper to undock it, or do it from code:
actions:Popout({ Size = Vector2.new(260, 200) })
```

# Edge Cases and Notes

**Silent defaults.** Dropdown, multi-select dropdown, Option Grid, Checkbox, TextArea, Toggle, Keybind and Color Picker defaults initialize their state without invoking `Callback`. Slider defaults are also silent, including `Default = 0/0` (NaN). User interactions and callback-firing programmatic setters retain their documented behavior; explicitly invoke your application logic if it must run once for initial values.

**Slider `NaN`.** Explicitly setting a slider to NaN (`slider:SetValue(0/0)`) puts it in a special state: `GetValue()` returns NaN, the display shows `"nan"`, and the callback receives NaN. This is only reachable by deliberately passing NaN.

**Multi-select internal table.** `GetSelected()` returns the library's live internal table (the callback gets the same reference). Clone it before mutating externally.

**Preset table ownership.** `SetPresetColors` stores your table by reference, and `Library:Unload()` clears and repopulates the active preset table with defaults, which mutates your table if you passed it directly. Pass `table.clone(myPresets)` if you need to keep your own copy independent.

**Color picker switching quickly.** Opening a new picker while another is closing can occasionally leave the shared dimming overlay hidden while the new picker is still open; the picker itself still works normally.

**Duplicate option strings.** Dropdown options and Option Grid names are used as internal lookup keys. Keep them unique, especially when using search, multi-select, or dynamic option changes.

**`AddOption` in a loop is O(n²).** Each `AddOption` call on an Option Grid rebuilds the entire grid (destroying and recreating every existing cell), so adding options one at a time in a loop costs quadratic time as the list grows. Use `AddOptions` to add many options in one rebuild.

**Haptics depend on the device.** Vibration is played through Roblox's `HapticService` using the touch input device. Support varies by device and Roblox client; some devices report no support but still vibrate, so SimplismUI does not check for support before trying. If the device ignores the request, nothing happens and no error occurs. Haptics are only played for touch input.

**Global progress bar `OnComplete` and `AutoRemove`.** `OnComplete` runs as part of automatic removal, so a bar created with `AutoRemove = false` stays on screen at its maximum and never runs `OnComplete`; remove it yourself with `Remove()`.

**Text scale is library-wide.** `TextScale` and `Library:SetTextScale()` affect all windows. Text created with an explicit size (such as toast and notification text sizes) is multiplied by the current text scale at creation, so toasts that are already visible keep the size they were created with.

**Floating panels remember layout.** A section's last floating position and size are kept for the next time it is undocked, until `Library:Unload()`.

**Pressing the gripper quickly after a drag.** For a fraction of a second after a drag ends, the gripper and header ignore new presses, which prevents accidental collapses or immediate re-drags when your finger or cursor lands on the same spot.

# Behavior Changes and Migration

These notes are for scripts written against earlier versions of the library.

| Area | Earlier behavior | Current behavior |
| ---- | ---------------- | ---------------- |
| `Library:SetTheme()` | Only applied to elements created afterwards | Recolors every existing element immediately, and new elements use the new theme. Invalid values are skipped with a warning |
| Detaching sections | A popout button on the section header and a dock button on the floating panel | Drag-and-drop with the gripper (hold on mobile), with a drop indicator and animations. `Section:Popout()`, `Dock()`, `TogglePopout()` and `IsPoppedOut()` still work |
| Mobile docking | A per-section Dock Toggle button and a docking mode | Hold the gripper for one second. `SetDockMode`, `GetDockMode`, `ToggleDockMode` and the window `DockToggle` option remain as no-ops so old scripts keep running |
| Window size on small screens | Fixed ideal size, shrunk proportionally | Touch-aware sizing that uses most of the screen width, plus automatic UI scale and text scale (see [Scaling and text size](#scaling-and-text-size)) |
| Option Grid `CellSize` | `CellSize = UDim2.new(...)` | No longer supported. Replace `CellSize = UDim2.new(xScale, xOffset, yScale, yOffset)` with `CellSizeX = UDim.new(xScale, xOffset)` and `CellSizeY = UDim.new(yScale, yOffset)`. Omit `CellSizeY` when using `CellsInFillDirection` for automatic squares |
| Toast exit animation | Documented default of `0.25` seconds | `ExitDuration` defaults to `0.3` seconds |
