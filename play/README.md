# Play Sky Shards

1. Get this folder: on GitHub choose the branch, then **Code > Download ZIP**, and unpack it. (Or `git pull`.)
2. Double-click **PLAY.bat**. The first time it joins the pieces and unpacks the game into `play/SkyShards`; then it starts.
   Windows may say "Windows protected your PC", because the game is not signed: "More info", then "Run anyway".

Needs Windows 10 or 11 (64 bit), about 1.5 GB of space, and Vulkan or OpenGL 3.3. No internet, no installation.
**Too slow?** Esc > Graphics > a lower preset. **Controls:** F1. More: `SkyShards/README.txt`.

To go on with the home from another PC, copy `home.json` from `%APPDATA%\Godot\app_userdata\Sky Shards` to the same folder,
and the folder `homes` too if there is more than one.

Made by `tools/make_game.py` and `tools/share_game.py`.
