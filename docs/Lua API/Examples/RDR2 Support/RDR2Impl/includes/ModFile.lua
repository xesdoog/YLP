Enums = Enums or {}

---@enum eModViewState
local eModViewState = {
	Idle          = 0,
	Error         = 1,
	Checking      = 2,
	Downloading   = 3,
	PendingUpdate = 4,
}; Enums.eModViewState = eModViewState


---@class ModFile
---@field private m_name string
---@field private m_path Path
---@field private m_sha_path Path
---@field private m_checksum string SHA256
---@field private m_remote_url Pair<string, string> host, path
---@field private m_state eModViewState
---@field private m_target_exe string
---@field private m_download_progress number
---@field private m_exists boolean
local ModFile   = {}
ModFile.__index = ModFile

---@param filePath Path -- DLL file full path.
---@param remoteUrl Pair<string, string>
---@param targetExe string
---@param name? string Optional custom mod name. Defaults to the filename without the extension.
function ModFile:new(filePath, remoteUrl, targetExe, name)
	local workdir = filePath:GetParent()
	if (not workdir:Exists()) then
		workdir:MakeDirs()
	end

	name           = name or filePath:GetStem()
	local exists   = filePath:Exists()
	local instance = setmetatable({
		m_path       = filePath,
		m_name       = name,
		m_sha_path   = workdir / (name .. ".sha256"),
		m_remote_url = remoteUrl,
		m_target_exe = targetExe,
		m_checksum   = "",
		m_exists     = exists,
		m_state      = eModViewState.Idle
	}, self)

	if (exists) then
		Task.Run(function() ---@diagnostic disable-next-line: invisible
			instance:ReadChecksumFromFile()
			Task.Sleep(3000)
			instance:CheckForUpdates()
		end)
	end

	return instance
end

---@nodiscard
---@return boolean
function ModFile:Exists()
	return self.m_exists
end

---@nodiscard
---@return eModViewState
function ModFile:GetState()
	return self.m_state
end

---@return string
function ModFile:GetName()
	return self.m_name
end

---@return string
function ModFile:GetTargetProcess()
	return self.m_target_exe
end

---@private
function ModFile:ReadChecksumFromFile()
	if (not self:Exists()) then
		return
	end

	local shaPath = self.m_sha_path
	if (not shaPath:Exists()) then
		self:UpdateChecksum()
		return
	end

	local f, e = shaPath:Open("r")
	if (not f) then error(e, 2) end
	self.m_checksum = f:read("l")
	print(self.m_checksum)
	f:close()
end

---@private
---@param checksum? string
function ModFile:UpdateChecksum(checksum)
	if (not self:Exists()) then
		return
	end

	local f, e = self.m_sha_path:Open("w")
	if (not f) then error(e, 2) end

	checksum = checksum or self.m_path:CalcSha256()
	f:write(checksum)
	f:flush()
	f:close()
	self.m_checksum = checksum
end

---@return string
function ModFile:GetChecksum()
	if (not self:Exists()) then
		return ""
	end

	if (#self.m_checksum == 0) then
		xpcall(function() self:ReadChecksumFromFile() end, log.error)
	end

	return self.m_checksum
end

function ModFile:CheckForUpdates()
	-- TODO: html parsing + regex

	log.finfo("[%s] Checking for updates...", self.m_name)
	Task.Sleep(2000)
	log.finfo("[%s] Current version is latest.", self.m_name)
end

function ModFile:Download()
	if (self.m_state == eModViewState.Downloading) then
		return
	end

	self.m_state = eModViewState.Downloading
	local url    = self.m_remote_url
	if (not url) then
		log.error("This ModFile instance was incorrectly setup! Missing 'URL' parameter.")
		self.m_state = eModViewState.Error
		return
	end

	local filePath = self.m_path
	if (not filePath) then
		log.error("This ModFile instance was incorrectly setup! Missing 'path' parameter.")
		self.m_state = eModViewState.Error
		return
	end

	local parentDir = filePath:GetParent()
	if (not parentDir:Exists()) then
		parentDir:MakeDirs()
	end

	log.finfo("[%s]: Starting download...", self.m_name)

	local resp    = HTTP.Get(url.first, url.second, {}, filePath)
	local exists  = filePath:Exists()
	self.m_exists = exists
	if (exists) then
		self:UpdateChecksum()
		log.finfo("[%s]: Download complete.", self.m_name)
		self.m_state = eModViewState.Idle
	else
		self.m_state = eModViewState.Error
		log.ferror("[%s]: Download failed with HTTP status: %d", self.m_name, resp.status)
	end
end

return ModFile
