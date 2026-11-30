pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property color adaptiveTint: "#E5E5EA"
    property bool hasWallpaperTint: false

    readonly property string pyScript: "
import os, json
try:
    from PIL import Image
    has_pil = True
except ImportError:
    has_pil = False

candidates = [
    os.path.expanduser('~/.config/modex/wallpaper'),
    os.path.expanduser('~/.cache/swww/wallpaper'),
    os.path.expanduser('~/.cache/swww/eDP-1'),
    os.path.expanduser('~/.cache/swww/HDMI-A-1'),
    os.path.expanduser('~/Pictures/Wallpapers'),
]

wp = None
for c in candidates:
    if os.path.isdir(c):
        files = [os.path.join(c, f) for f in os.listdir(c) if f.lower().endswith(('.png', '.jpg', '.jpeg', '.webp'))]
        if files:
            wp = sorted(files, key=os.path.getmtime)[-1]
            break
    elif os.path.isfile(c):
        wp = c
        break

if not wp:
    # check swww query
    import subprocess
    try:
        res = subprocess.run(['swww', 'query'], capture_output=True, text=True, timeout=1)
        if res.returncode == 0 and res.stdout:
            for line in res.stdout.splitlines():
                if 'image:' in line:
                    p = line.split('image:')[1].strip()
                    if os.path.isfile(p):
                        wp = p
                        break
    except Exception:
        pass

if wp and has_pil:
    try:
        img = Image.open(wp).convert('RGB')
        img.thumbnail((64, 64))
        pixels = list(img.getdata())
        r = sum(p[0] for p in pixels) // len(pixels)
        g = sum(p[1] for p in pixels) // len(pixels)
        b = sum(p[2] for p in pixels) // len(pixels)
        # boost brightness/saturation slightly or return hex
        print(json.dumps({'color': f'#{r:02x}{g:02x}{b:02x}', 'found': True}))
    except Exception:
        print(json.dumps({'color': '#E5E5EA', 'found': False}))
else:
    print(json.dumps({'color': '#E5E5EA', 'found': False}))
"

    function refresh() {
        wpProc.running = true;
    }

    Component.onCompleted: {
        refresh();
    }

    Process {
        id: wpProc
        command: ["python3", "-c", root.pyScript]
        stdout: SplitParser {
            onRead: data => {
                try {
                    const obj = JSON.parse(data.trim());
                    if (obj.color) {
                        root.adaptiveTint = obj.color;
                        root.hasWallpaperTint = obj.found;
                    }
                } catch (e) {}
            }
        }
    }
}
