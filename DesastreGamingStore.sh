#!/bin/bash
# Desastre Gaming Store (version grafica). Copiar en ports. Requiere PortMaster y WiFi.
DIR="$(cd "$(dirname "$0")" && pwd)"

# Actualizacion automatica: baja la ultima version publicada en GitHub
UPDATE_URL="https://raw.githubusercontent.com/llabrapablo-prog/Desastre-Gaming-Store/main/DesastreGamingStore.sh"
if [ -z "$DGS_UPDATED" ]; then
  new="$DIR/.dgs_new"
  get() { curl -fsSL --connect-timeout 8 --max-time 20 "$@" "$UPDATE_URL" -o "$new"; }
  # Solo reemplaza si el archivo llego completo y sin errores de sintaxis
  if { get || get --doh-url https://1.1.1.1/dns-query; } &&
     [ "$(tail -n 1 "$new")" = "# FIN" ] && bash -n "$new" && ! cmp -s "$new" "$0"; then
    mv "$new" "$0" && DGS_UPDATED=1 exec bash "$0"
  fi
  rm -f "$new"
fi

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
for c in /opt/system/Tools/PortMaster /opt/tools/PortMaster \
         "$XDG_DATA_HOME/PortMaster" "$DIR/PortMaster"; do
  [ -f "$c/control.txt" ] && controlfolder="$c" && break
done
exec > "$DIR/desastre_log.txt" 2>&1
[ -z "$controlfolder" ] && echo "Falta PortMaster" && exit 1
source "$controlfolder/control.txt"
get_controls
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
export PYSDL2_DLL_PATH=/usr/lib
export PMDIR="$controlfolder"

python3 - "$(dirname "$DIR")" <<'PY'
import os, re, sys, glob, subprocess, textwrap, zipfile, shutil, tarfile
pm, roms = os.environ["PMDIR"], sys.argv[1]
sys.path[:0] = [pm + "/exlibs", pm + "/pylibs"]
import sdl2, sdl2.sdlttf as ttf

URL = "https://raw.githubusercontent.com/llabrapablo-prog/Desastre-Gaming-Store/main/catalogo.txt"
CURL = ["curl", "-fsSL", "--proto", "=https", "--proto-redir", "=https", "--connect-timeout", "10"]

sdl2.SDL_Init(sdl2.SDL_INIT_VIDEO | sdl2.SDL_INIT_GAMECONTROLLER)
ttf.TTF_Init()
sdl2.SDL_SetHint(b"SDL_RENDER_SCALE_QUALITY", b"1")  # suaviza las imagenes
win = sdl2.SDL_CreateWindow(b"Desastre", 0, 0, 640, 480, sdl2.SDL_WINDOW_FULLSCREEN_DESKTOP)
ren = sdl2.SDL_CreateRenderer(win, -1, 0)
sdl2.SDL_RenderSetLogicalSize(ren, 640, 480)
# Letra lisa: NotoSans de PortMaster o DejaVu del sistema (evita las tipo pixel)
try:
    with tarfile.open(pm + "/pylibs/resources/NotoSans.tar.xz") as t:
        for m in t.getmembers():
            if m.isfile() and m.name.endswith("NotoSans-Regular.ttf"):
                open("/tmp/dgs_font.ttf", "wb").write(t.extractfile(m).read())
except (OSError, tarfile.TarError) as e:
    print("Sin NotoSans comprimida:", e)
fonts = (glob.glob("/tmp/dgs_font.ttf") +
         sorted(glob.glob(pm + "/**/*.ttf", recursive=True) +
                glob.glob("/usr/share/fonts/**/*.ttf", recursive=True) +
                glob.glob("/usr/bin/emulationstation/resources/**/*.ttf", recursive=True),
                key=lambda f: ("Peaberry" in f or "pixel" in f.lower(),
                               not any(n in f for n in ("NotoSans-Regular", "DejaVuSans.", "opensans")))))
print("Fuente:", fonts[:1])
font = ttf.TTF_OpenFont(fonts[0].encode(), 24)
pads = [sdl2.SDL_GameControllerOpen(i) for i in range(sdl2.SDL_NumJoysticks())
        if sdl2.SDL_IsGameController(i)]

LIME, TXT, MUTED = (166, 255, 0), (242, 245, 238), (167, 176, 160)
BG, CARD, BORDER = (17, 19, 21), (27, 32, 35), (52, 59, 52)
covers = {}

def text(t, x, y, color=TXT):
    if not t:
        return
    s = ttf.TTF_RenderUTF8_Blended(font, t[:52].encode(), sdl2.SDL_Color(*color))
    tx = sdl2.SDL_CreateTextureFromSurface(ren, s)
    r = sdl2.SDL_Rect(x, y, min(s.contents.w, 636 - x), s.contents.h)
    sdl2.SDL_RenderCopy(ren, tx, None, r)
    sdl2.SDL_DestroyTexture(tx)
    sdl2.SDL_FreeSurface(s)

def box(x, y, w, h, color):
    sdl2.SDL_SetRenderDrawColor(ren, *color, 255)
    sdl2.SDL_RenderFillRect(ren, sdl2.SDL_Rect(x, y, w, h))

def cover(g, x, y, w, h):
    if g[2] in covers:
        sdl2.SDL_RenderCopy(ren, covers[g[2]], None, sdl2.SDL_Rect(x, y, w, h))
    else:
        box(x, y, w, h, BORDER)
        text(g[1].upper(), x + 12, y + h // 2 - 14, LIME)

def draw(message, games=(), sel=0, detail=False):
    box(0, 0, 640, 480, BG)
    text("1DSAS3 GAMING", 24, 14, LIME)
    text("Juegos, ports y mucho caos.", 24, 46, MUTED)
    box(24, 80, 592, 2, BORDER)
    if detail and games:
        g = games[sel]
        cover(g, 24, 100, 240, 150)
        text(g[0][:24], 284, 100)
        text("Consola: " + g[1].upper(), 284, 140, MUTED)
        text("Licencia: " + g[3], 284, 174, MUTED)
        text("SOBRE EL JUEGO", 24, 272, LIME)
        about = g[5] if len(g) > 5 else ""
        for n, line in enumerate(textwrap.wrap(about, 46)[:3]):
            text(line, 24, 306 + n * 30)
    else:
        first = sel // 6 * 6
        for n, g in enumerate(games[first:first + 6]):
            x, y = 24 + n % 3 * 200, 94 + n // 3 * 160
            if first + n == sel:
                box(x - 4, y - 4, 200, 156, LIME)
            box(x, y, 192, 148, CARD)
            cover(g, x + 6, y + 6, 180, 104)
            text(g[0][:15], x + 8, y + 114)
    box(0, 434, 640, 46, CARD)
    text(message, 24, 442, LIME)
    sdl2.SDL_RenderPresent(ren)

def button():
    e, found = sdl2.SDL_Event(), None
    while sdl2.SDL_PollEvent(e):
        if e.type == sdl2.SDL_CONTROLLERBUTTONDOWN:
            found = e.cbutton.button
        elif e.type == sdl2.SDL_QUIT:
            found = sdl2.SDL_CONTROLLER_BUTTON_B
    sdl2.SDL_Delay(30)
    return found

def run(args, message, games, sel):
    # Si el DNS de la red falla (error 6), reintenta con el DNS de Cloudflare
    for extra in ([], ["--doh-url", "https://1.1.1.1/dns-query"]):
        p = subprocess.Popen(args[:1] + extra + args[1:])
        while p.poll() is None:
            button()
            draw(message, games, sel)
        print("curl termino con", p.returncode, "DNS alternativo" if extra else "DNS normal", flush=True)
        if p.returncode != 6:
            break
    return p.returncode == 0

def load():
    if not run(CURL + [URL, "-o", "/tmp/catalogo.txt"], "Cargando catalogo...", [], 0):
        return [], "Sin conexion. A: reintentar  B: salir"
    games = []
    for line in open("/tmp/catalogo.txt", encoding="utf-8-sig"):
        p = line.strip().split("|")
        if (len(p) >= 5 and not p[0].startswith("#")
                and re.fullmatch(r"[a-z0-9]+", p[1])
                and re.fullmatch(r"[A-Za-z0-9_-][A-Za-z0-9._ -]*", p[2])
                and re.match(r"MIT|GPL|CC0|CC-BY|Zlib|Freeware-autorizado|Permiso-autor", p[3])
                and re.match(r"https://(github\.com|raw\.githubusercontent\.com)/", p[4])):
            games.append(p)
    # Portadas opcionales (columna 7) en BMP: SDL las abre sin librerias extra
    for i, g in enumerate(games):
        if len(g) > 6 and re.match(r"https://(github\.com|raw\.githubusercontent\.com)/", g[6]):
            f = "/tmp/portada%d.bmp" % i
            if run(CURL + [g[6], "-o", f], "Cargando portadas...", [], 0):
                surf = sdl2.SDL_LoadBMP(f.encode())
                if surf:
                    covers[g[2]] = sdl2.SDL_CreateTextureFromSurface(ren, surf)
                    sdl2.SDL_FreeSurface(surf)
                else:
                    print("Portada no valida (debe ser BMP):", g[6])
    return games, "A: ver ficha  B: salir" if games else "Catalogo vacio. B: salir"

def unzip(path, dest):
    tops = []
    try:
        with zipfile.ZipFile(path) as z:
            names = z.namelist()
            # Nada de rutas que salgan de la carpeta ni de pisar archivos existentes
            if any(n.startswith("/") or ".." in n.split("/") for n in names):
                return "ZIP no seguro"
            new = sorted({n.split("/")[0] for n in names})
            if any(os.path.exists(os.path.join(dest, t)) for t in new):
                return "Ya existe un archivo con ese nombre"
            if sum(i.file_size for i in z.infolist()) >= shutil.disk_usage(dest).free:
                return "No hay espacio suficiente"
            tops = new
            z.extractall(dest)
        return None
    except (OSError, zipfile.BadZipFile, RuntimeError) as e:
        print("Error al descomprimir:", e)
        for t in tops:
            f = os.path.join(dest, t)
            shutil.rmtree(f, ignore_errors=True) if os.path.isdir(f) else os.path.exists(f) and os.remove(f)
        return "Fallo la descompresion"

games, message = load()
sel, detail = 0, False
MOVE = {sdl2.SDL_CONTROLLER_BUTTON_DPAD_LEFT: -1, sdl2.SDL_CONTROLLER_BUTTON_DPAD_RIGHT: 1,
        sdl2.SDL_CONTROLLER_BUTTON_DPAD_UP: -3, sdl2.SDL_CONTROLLER_BUTTON_DPAD_DOWN: 3}
while True:
    draw(message, games, sel, detail)
    b = button()
    if b == sdl2.SDL_CONTROLLER_BUTTON_B:
        if not detail:
            break
        detail, message = False, "A: ver ficha  B: salir"
    elif b in MOVE and games and not detail:
        sel = (sel + MOVE[b]) % len(games)
    elif b == sdl2.SDL_CONTROLLER_BUTTON_A:
        if not games:
            games, message = load()
            continue
        if not detail:
            detail, message = True, "A: descargar  B: volver"
            continue
        name, system, file, lic, url = games[sel][:5]
        dest = os.path.join(roms, system)
        final, part = os.path.join(dest, file), os.path.join(dest, ".descarga.part")
        is_zip = file.lower().endswith(".zip")
        if is_zip:
            final = os.path.join(dest, ".instalado_" + file)
        if not os.path.isdir(dest):
            message = "No existe la carpeta " + system
        elif os.path.exists(final):
            message = "Ya tenes este juego.  B: volver"
        else:
            message = "Descargando..."
            draw(message, games, sel, detail)
            if run(CURL + [url, "-o", part], message, [], 0):
                error = None
                if is_zip:
                    draw("Descomprimiendo...", games, sel, detail)
                    error = unzip(part, dest)
                    os.remove(part)
                    if not error:
                        open(final, "w").close()
                else:
                    os.replace(part, final)
                message = error or "Listo. Reinicia EmulationStation"
            else:
                message = "Fallo la descarga.  B: volver"
sdl2.SDL_Quit()
PY
# FIN
