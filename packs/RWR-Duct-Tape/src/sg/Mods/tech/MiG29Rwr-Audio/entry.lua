declare_plugin('MiG29RwrAudioResources', {
 installed=true,dirName=current_mod_path,displayName='MiG-29 Standalone RWR Audio',version='2.6',state='installed',
 info='Local NATO RWR audio resources for the MiG-29 standalone RWR.'})
mount_vfs_sound_path(current_mod_path..'/Sounds')
plugin_done()
