fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'gf_loadscreen'
description 'Gunfight : écran de chargement SOL PVP (logo animé, barre de chargement, musique)'
version '1.0.0'

-- L'écran reste affiché jusqu'au spawn : gf_core et gf_lobby appellent
-- ShutdownLoadingScreenNui() une fois le joueur placé (voir gf_core/client.lua).
loadscreen 'html/index.html'
loadscreen_manual_shutdown 'yes'
-- Curseur visible : le curseur de volume se règle à la souris.
loadscreen_cursor 'yes'

files {
    'html/index.html',
    'html/css/style.css',
    'html/js/chargement.js',
    'html/js/app.js',
    'html/img/fond.jpg',
    'html/img/logo-base.png',
    'html/img/trefle.png',
    'html/music/theme.mp3',
    'html/fonts/saira-condensed-500.woff2',
    'html/fonts/saira-condensed-800.woff2',
    'html/fonts/gunfight-display-800-italic.woff2',
    'html/fonts/jetbrains-mono-500.woff2',
    'html/fonts/OFL-saira-condensed.txt',
    'html/fonts/OFL-jetbrains-mono.txt',
}
