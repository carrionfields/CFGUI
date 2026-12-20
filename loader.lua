-- CFGUI updater (cfLoader). The skin downloads this file on every start and runs it.
-- Installs CFGUI if it is missing and updates it in place when version.txt changes.
-- No windows, no clicks: one line in the main window when it's done.

local CDN = "https://mudlet-cdn.carrionfields.net/cfgui/latest/"
local home = getMudletHomeDir()
-- Not named CFGUI.zip, so download handlers from older updaters ignore it.
local zipFile = home .. "/CFGUI-update.zip"

cfguiUpdater = cfguiUpdater or {}
local U = cfguiUpdater
U.busy = false
U.tried = U.tried or {}
CFGUI_just_updated = false
update_ready = false

-- Remove obsolete loader packages.
for _, name in ipairs({"CF_Loader", "CF_loader", "CF-loader"}) do
  if exists(name, "script") > 0 then
    disableScript(name)
    uninstallPackage(name)
  end
end

-- Close windows an older updater may already have opened this session.
for _, con in ipairs({"updateCon", "installCon"}) do
  if _G[con] and _G[con].hide then _G[con]:hide() end
end

local function trim(s)
  if not s then return nil end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function cfguiStartUpdate()
  if U.busy then return end
  U.busy = true
  downloadFile(zipFile, CDN .. "CFGUI.zip")
end

local function onDownloadDone(_, filename)
  if filename:find("version.txt", 1, true) then
    local f = io.open(filename)
    if not f then return end
    gui_versiontxt = trim(f:read("*l"))
    patchnotes = f:read("*a")
    f:close()
    if not gui_versiontxt or gui_versiontxt == "" or not GUI_version then return end
    -- Only try each version once per session, so a bad upload can't loop.
    if gui_versiontxt ~= GUI_version and not U.tried[gui_versiontxt] then
      U.tried[gui_versiontxt] = true
      cfguiStartUpdate()
    end
  elseif filename == zipFile then
    if exists("CFGUI", "script") > 0 and GUI_version == gui_versiontxt then
      U.busy = false -- another updater already installed it
      return
    end
    if exists("CFGUI", "script") > 0 then uninstallPackage("CFGUI") end
    installPackage(zipFile)
  end
end

local function onDownloadError(_, err, filename)
  if filename ~= zipFile then return end
  U.busy = false
  debugc("CFGUI update download failed: " .. tostring(err))
end

local function onInstall(_, package)
  if package ~= "CFGUI" then return end
  U.busy = false
  update_ready = false
  local version = GUI_version or gui_versiontxt or ""
  -- Older updaters print their own message during the switch to this one; don't add a second.
  tempTimer(1, function()
    if CFGUI_just_updated then return end
    CFGUI_just_updated = true
    cecho("\n<gold>Carrion Fields client updated to " .. version .. ".<reset>\n")
  end)
end

-- Named handlers replace themselves when this file is reloaded, so they never stack up.
registerNamedEventHandler("CFGUI", "updaterDownload", "sysDownloadDone", onDownloadDone)
registerNamedEventHandler("CFGUI", "updaterDownloadError", "sysDownloadError", onDownloadError)
registerNamedEventHandler("CFGUI", "updaterInstall", "sysInstall", onInstall)

-- Install or update if the skin is missing or older than version.txt. Runs shortly after
-- this file loads, which covers startup and the case where an older updater already read
-- version.txt (and may have removed the skin) before this one arrived.
tempTimer(2, function()
  -- version.txt may have arrived before this file did (1.4.3's updater never reads it).
  if not gui_versiontxt then
    local f = io.open(home .. "/version.txt")
    if f then
      gui_versiontxt = trim(f:read("*l"))
      patchnotes = f:read("*a")
      f:close()
    end
  end
  local latest = trim(gui_versiontxt)
  if exists("CFGUI", "script") == 0 then
    cfguiStartUpdate()
  elseif latest and latest ~= "" and GUI_version and latest ~= GUI_version and not U.tried[latest] then
    U.tried[latest] = true
    cfguiStartUpdate()
  end
end)

-- Names older updaters and older skins call. Older updaters still running in this
-- session reach these, so they update quietly instead of opening windows.
function updateBox() cfguiStartUpdate() end
function installWindow() end
function closeInstallCon() end
function closeUpdateCon() end
function cleanUpOldCFGUI() end
function downloadCFGUI() cfguiStartUpdate() end
function installCFGUI() cfguiStartUpdate() end
function noInstall() end
