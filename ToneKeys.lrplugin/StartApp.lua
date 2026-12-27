local LrPathUtils = import 'LrPathUtils'
local LrTasks = import 'LrTasks'

LrTasks.startAsyncTask(function()
  local app = LrPathUtils.child(_PLUGIN.path, 'Tone Keys.app')
  LrTasks.execute("/usr/bin/open -g '" .. app:gsub("'", "'\\''") .. "'")
end)
