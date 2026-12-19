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
- Drag the right edge, bottom edge, or bottom-right corner to resize. The minimum size is 150 x 84, and panels are kept within the screen. A panel's height follows its content until you resize it vertically.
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
