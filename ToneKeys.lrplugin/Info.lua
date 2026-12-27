return {
  LrSdkVersion = 13.0,
  LrSdkMinimumVersion = 10.0,
  LrToolkitIdentifier = 'local.tonekeys',
  LrPluginName = 'Tone Keys',
  LrForceInitPlugin = true,
  LrInitPlugin = 'Init.lua',
  LrShutdownPlugin = 'Stop.lua',
  LrDisablePlugin = 'Stop.lua',
  LrEnablePlugin = 'Init.lua',
  LrExportMenuItems = {
    { title = 'Start Tone Keys', file = 'StartApp.lua' },
  },
  VERSION = { major = 1, minor = 0, revision = 0 },
}
