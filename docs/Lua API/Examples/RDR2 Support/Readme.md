# RDR2 Implementation Demo

A very basic example demonstrating how the Lua API can be used to extended YLP's mod and game support. In this instance, we're adding support for RDR2 and [Terminus](https://github.com/xesdoog/Terminus).

>[!Note]
> This code relies on other dependencies. To use or modify it, please download the full [RDR2Impl](./RDR2Impl/) plugin folder.

```Lua
local requiredVersion = VersionInfo(2, 0, 1, 4)
if (not YLP.IsDebug() && YLP.GetVersion() < requiredVersion) then
	log.ferror("This plugin requires YLP v%s or newer.", requiredVersion)
	YLP.UnloadThisModule()
	return
end

local ok, ICONS = pcall(require, "icons")
if not (ok && ICONS) then
	log.warning(
		"Could not locate icon definitions table. Please download the file from YLP's repository at 'https://github.com/xesdoog/YLP/tree/main/docs/Lua%20API/shared/icons.lua' and place it in the '/Plugins/shared' directory."
	)
	ICONS = setmetatable({}, { __index = function(...) return "" end })
end

local Pair             = require("includes.Pair")
local buttonBig        = ImVec2(-1, 45)
local modPath          = Filesystem.MyRoot() / "storage" / "Terminus.dll"
local modFile          = require("includes.ModFile")
local modURL           = Pair("github.com", "/xesdoog/Terminus/releases/download/nightly/Terminus.dll")
local targetProcess    = "RDR2.exe"
local Terminus         = modFile:new(modPath, modURL, targetProcess)
local dummyAutoInject  = false
local dummyAutoUpdate  = false
local dummyInjectDelay = 0

local function DrawDownload()
	local state = Terminus:GetState()
	if (state == Enums.eModViewState.Downloading || state == Enums.eModViewState.Checking) then
		ImGui.Spinner("Please wait...")
	elseif (state == Enums.eModViewState.Idle) then
		if (ImGui.Button(ICONS.ICON_MS_DOWNLOAD .. " Download", buttonBig)) then
			Task.Run(function() Terminus:Download() end)
		end
	end
end

local function DrawMain()
	local state     = Terminus:GetState()
	dummyAutoUpdate = ImGui.Checkbox("Auto-Update", dummyAutoUpdate)
	dummyAutoInject = ImGui.Checkbox("Auto-Inject", dummyAutoInject)

	if (not dummyAutoUpdate) then
		if (state == Enums.eModViewState.PendingUpdate && ImGui.Button(ICONS.ICON_MS_UPDATE .. " Update", buttonBig)) then
			Task.Run(function() Terminus:Download() end)
		end
	end

	if (dummyAutoInject) then
		ImGui.Text("Auto-Inject Delay")
		dummyInjectDelay = ImGui.SliderInt("ms", dummyInjectDelay, 0, 6e4)
		ImGui.HelpMarker("Time in milliseconds to wait for after finding the process before injecting the DLL.")
	elseif (ImGui.Button(ICONS.ICON_MS_SYRINGE .. " Inject", buttonBig)) then
		Task.Run(function()
			if (not Process(targetProcess):IsRunning()) then
				log.fwarning("Process %s is not running.", targetProcess)
				return
			end

			YLP.InjectDll(modPath, targetProcess, false)
		end)
	end
end

YLP.RegisterGui(function()
	ImGui.TitleText("Terminus", true)

	if (Terminus:Exists()) then
		DrawMain()
	else
		DrawDownload()
	end
end)

YLP.RegisterProcessWatcher(targetProcess, function(process)
	if not (dummyAutoInject && modPath:Exists()) then
		return
	end

	Task.Sleep(dummyInjectDelay)
	YLP.InjectDll(modPath, targetProcess, false)
end)
```

## Preview

![RDR2Impl](../../../img/screenshots/lua_1.jpg)
